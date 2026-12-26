local ADDON_NAME, NS = ...
if type(NS) ~= "table" then NS = {} end

local trim, nowTime = NS.Trim, NS.Now
local MAX_PENDING_TIP_REPORTS, MAX_CRAFTED_LOG = 100, 500
local TRADE_SESSION_WINDOW, WHISPER_WINDOW, MAIL_PARTNER_WINDOW = 600, 900, 86400
local RECENT_CRAFT_WINDOW, CLOSED_TRADE_GRACE, TRADE_ENCHANT_SLOT = 600, 3, 7

local SPIKE_KEYWORDS = {
    "shield spike", "spike", "weapon chain", "iron counterweight", "counterweight",
    "mithril spurs", "spurs", "armor kit", "scope", "sharpening stone", "weightstone",
    "wizard oil", "mana oil", "leg armor", "spellthread", "patch",
}
local VALID_KINDS = { craft = true, enchant = true, spike = true }

local activeTrade, lastClosedTrade = nil, nil
local partnerSessions, recentWhisperCustomers, recentCraftPartners, recentCraftedItems = {}, {}, {}, {}
local knownOnlineAdmin, knownOnlineAdminNorm, knownOnlineAdminSeenAt = nil, nil, 0
local spellIdCatalogIndex, mailHookInstalled = nil, false

local function notifyUpdated() if NS.OnDataUpdated then NS.OnDataUpdated() end end
local function sanitizeText(s) return trim(trim(tostring(s or "")):gsub("[|\r\n]", " ")) end
local function clearOnlineAdmin() knownOnlineAdmin, knownOnlineAdminNorm, knownOnlineAdminSeenAt = nil, nil, 0 end

local function extractNameFromLink(text)
    local inside = type(text) == "string" and text:match("|h%[([^%]]+)%]|h") or nil
    return (inside and trim(inside) ~= "") and trim(inside) or nil
end

-- Per-Character Storage & Runtime Reset
function NS.EnsureTipDB()
    if NS.EnsureCharDB then NS.EnsureCharDB() end
    if type(ZTYellowPagesCharDB) ~= "table" then ZTYellowPagesCharDB = {} end
    local db = ZTYellowPagesCharDB
    for _, k in ipairs({ "tips", "pendingTipReports", "createdByRecipe", "craftedLog" }) do
        if type(db[k]) ~= "table" then db[k] = {} end
    end
    if type(db.nextTipId) ~= "number" or db.nextTipId < 1 then
        local maxId = 0
        for i = 1, #db.tips do
            local tid = tonumber(db.tips[i] and db.tips[i].id) or 0
            if tid > maxId then maxId = tid end
        end
        db.nextTipId = maxId + 1
    end
    return db
end

function NS.ResetTipsRuntime()
    activeTrade, lastClosedTrade = nil, nil
    partnerSessions, recentWhisperCustomers, recentCraftPartners, recentCraftedItems = {}, {}, {}, {}
    clearOnlineAdmin()
end

-- Recipe Classification, Catalog Resolution & Cache Pruning
local function getSpellIdIndex()
    if spellIdCatalogIndex then return spellIdCatalogIndex end
    spellIdCatalogIndex = {}
    if NS.BuildCatalogIndex then NS.BuildCatalogIndex() end
    for i = 1, #(type(NS.RecipeCatalogList) == "table" and NS.RecipeCatalogList or {}) do
        local rec = NS.RecipeCatalogList[i]
        local sid = type(rec) == "table" and tonumber(rec.spellID) or 0
        if sid > 0 and not spellIdCatalogIndex[sid] then spellIdCatalogIndex[sid] = rec end
    end
    return spellIdCatalogIndex
end

local function matchesSpikeKeyword(lowerName)
    for i = 1, #SPIKE_KEYWORDS do
        if lowerName:find(SPIKE_KEYWORDS[i], 1, true) then return true end
    end
    return false
end

function NS.ClassifyTipKind(name)
    local clean = trim(tostring(name or ""))
    if clean == "" then return "craft" end
    local lower = clean:lower()
    if lower:sub(1, 8) == "enchant " then return "enchant" end
    local cat = NS.GetCatalogRecipe and NS.GetCatalogRecipe(clean) or nil
    if type(cat) == "table" and cat.profession == "Enchanting" and not matchesSpikeKeyword(lower) then return "enchant" end
    return matchesSpikeKeyword(lower) and "spike" or "craft"
end

local function isKnownCraftOrService(name, spellID)
    local clean = trim(tostring(name or ""))
    if clean ~= "" then
        local cat = NS.GetLocalCatalog and NS.GetLocalCatalog() or nil
        if type(cat) == "table" then
            if cat[clean] then return true, clean end
            local lc = clean:lower()
            for rName in pairs(cat) do
                if type(rName) == "string" and rName:lower() == lc then return true, rName end
            end
        end
        local catRec = NS.GetCatalogRecipe and NS.GetCatalogRecipe(clean) or nil
        if type(catRec) == "table" and type(catRec.name) == "string" then return true, catRec.name end
        local lower = clean:lower()
        if lower:sub(1, 8) == "enchant " or matchesSpikeKeyword(lower) then return true, clean end
    end
    local sid = tonumber(spellID) or 0
    local rec = sid > 0 and getSpellIdIndex()[sid] or nil
    if type(rec) == "table" and type(rec.name) == "string" then return true, rec.name end
    return false, nil
end

local function pruneRuntimeCaches(now)
    local t = now or nowTime()
    for tbl, win in pairs({ [partnerSessions] = TRADE_SESSION_WINDOW, [recentWhisperCustomers] = WHISPER_WINDOW, [recentCraftPartners] = MAIL_PARTNER_WINDOW }) do
        for k, v in pairs(tbl) do if type(v) ~= "table" or (t - (tonumber(v.ts) or 0)) > win then tbl[k] = nil end end
    end
    local kept = {}
    for i = 1, #recentCraftedItems do
        local c = recentCraftedItems[i]
        if type(c) == "table" and (t - (tonumber(c.ts) or 0)) <= RECENT_CRAFT_WINDOW then kept[#kept + 1] = c end
    end
    recentCraftedItems = kept
end

local function matchRecentCraft(recipeName, now, consume)
    if type(recipeName) ~= "string" or recipeName == "" then return false end
    local targetLower, t = recipeName:lower(), now or nowTime()
    for i = #recentCraftedItems, 1, -1 do
        local c = recentCraftedItems[i]
        if type(c) == "table" and (not consume or not c.matched)
            and (t - (tonumber(c.ts) or 0)) <= RECENT_CRAFT_WINDOW
            and type(c.name) == "string" and c.name:lower() == targetLower
        then
            if consume then c.matched = true end
            return true
        end
    end
    return false
end

-- Creations Persistence (createdByRecipe & craftedLog)
local function ensureCreatedRecord(charDB, recipeName, kind)
    local clean = sanitizeText(recipeName)
    if clean == "" then return nil end
    local rec = charDB.createdByRecipe[clean]
    if type(rec) ~= "table" then
        rec = { name = clean, kind = VALID_KINDS[kind] and kind or NS.ClassifyTipKind(clean), count = 0, tippedCount = 0, totalTipCopper = 0, lastCraftedAt = 0, lastTippedAt = 0 }
        charDB.createdByRecipe[clean] = rec
    elseif VALID_KINDS[kind] then rec.kind = kind
    elseif not VALID_KINDS[rec.kind] then rec.kind = NS.ClassifyTipKind(clean) end
    return rec
end

local function recordCreationBump(charDB, rec, ts, kind, recipe, source)
    rec.count = (tonumber(rec.count) or 0) + 1
    if ts > (tonumber(rec.lastCraftedAt) or 0) then rec.lastCraftedAt = ts end
    charDB.craftedLog[#charDB.craftedLog + 1] = { ts = ts, kind = kind, recipe = recipe, source = source }
    while #charDB.craftedLog > MAX_CRAFTED_LOG do table.remove(charDB.craftedLog, 1) end
end

function NS.RecordCraftedItem(recipeName, kind, ts, source)
    local charDB, clean = NS.EnsureTipDB(), sanitizeText(recipeName)
    if clean == "" then return nil end
    local t, resolvedKind, src = tonumber(ts) or nowTime(), VALID_KINDS[kind] and kind or NS.ClassifyTipKind(clean), tostring(source or "spellcast")
    local rec = ensureCreatedRecord(charDB, clean, resolvedKind)
    recordCreationBump(charDB, rec, t, resolvedKind, clean, src)
    if src == "spellcast" then recentCraftedItems[#recentCraftedItems + 1] = { name = clean, kind = resolvedKind, ts = t, matched = false } end
    notifyUpdated()
    return rec
end

function NS.GetLocalCraftedSummary()
    local charDB = NS.EnsureTipDB()
    local recipes, totalCreated, totalTipped, totalTipCopper = {}, 0, 0, 0
    for rName, rec in pairs(charDB.createdByRecipe or {}) do
        if type(rec) == "table" then
            local cnt, tCnt, tCop = math.max(0, tonumber(rec.count) or 0), math.max(0, tonumber(rec.tippedCount) or 0), math.max(0, tonumber(rec.totalTipCopper) or 0)
            if cnt > 0 or tCnt > 0 then
                totalCreated, totalTipped, totalTipCopper = totalCreated + cnt, totalTipped + tCnt, totalTipCopper + tCop
                recipes[#recipes + 1] = {
                    name = rec.name or rName, kind = VALID_KINDS[rec.kind] and rec.kind or NS.ClassifyTipKind(rec.name or rName),
                    count = cnt, tippedCount = tCnt, totalTipCopper = tCop,
                    avgTipCopper = tCnt > 0 and math.floor((tCop / tCnt) + 0.5) or 0,
                    lastCraftedAt = tonumber(rec.lastCraftedAt) or 0, lastTippedAt = tonumber(rec.lastTippedAt) or 0,
                }
            end
        end
    end
    table.sort(recipes, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        if a.totalTipCopper ~= b.totalTipCopper then return a.totalTipCopper > b.totalTipCopper end
        return a.name < b.name
    end)
    local recent, log = {}, charDB.craftedLog or {}
    for i = #log, 1, -1 do recent[#recent + 1] = log[i] end
    return { totalCreated = totalCreated, totalTipped = totalTipped, totalTipCopper = totalTipCopper, recipes = recipes, recent = recent }
end

-- Private Admin-Only Whisper Telemetry (TIP: Protocol - NEVER Broadcast!)
function NS.FormatTipPacket(tipEntry)
    local maxLen = NS.MAX_PACKET_LEN or 200
    local recipe = sanitizeText(tipEntry.recipe or "Craft")
    if recipe == "" then recipe = "Craft" end
    local header = string.format("TIP:%d|%d|%s|%s|%d|",
        math.max(1, math.floor(tonumber(tipEntry.id) or 1)),
        math.max(0, math.floor(tonumber(tipEntry.ts) or nowTime())),
        VALID_KINDS[tipEntry.kind] and tipEntry.kind or NS.ClassifyTipKind(tipEntry.recipe),
        tipEntry.viaProfDir and "1" or "0",
        math.max(1, math.floor(tonumber(tipEntry.tipCopper) or 0)))
    local avail = maxLen - #header
    return avail >= 1 and (header .. (#recipe > avail and recipe:sub(1, avail) or recipe)) or nil
end

local function storeAdminTipRecord(crafterNorm, crafterName, tipId, ts, kind, viaProfDir, tipCopper, recipe)
    if not NS.IsLocalAdmin() then return false, "not_admin" end
    if not NS.GetActiveShard then return false, "db_unavailable" end
    local shard = NS.GetActiveShard()
    if type(shard.adminTips) ~= "table" then shard.adminTips = {} end
    local key = tostring(crafterNorm) .. ":" .. tostring(tipId)
    shard.adminTips[key] = {
        id = tipId, crafterNorm = crafterNorm,
        crafterName = crafterName or NS.FormatDisplayName(crafterNorm) or crafterNorm,
        ts = ts, kind = VALID_KINDS[kind] and kind or NS.ClassifyTipKind(recipe),
        viaProfDir = (viaProfDir == true), tipCopper = tipCopper, recipe = sanitizeText(recipe),
    }
    return true, key
end

function NS.FlushPendingTipReports(adminTarget)
    local charDB = NS.EnsureTipDB()
    local pending = charDB.pendingTipReports
    if #pending == 0 then return 0 end

    if NS.IsLocalAdmin() then
        local me = NS.GetLocalPlayerKey()
        if me then
            local disp, recorded = NS.FormatDisplayName(me) or me, 0
            while #pending > 0 do
                local item = table.remove(pending, 1)
                if type(item) == "table" and (tonumber(item.tipCopper) or 0) > 0 then
                    storeAdminTipRecord(me, disp, tonumber(item.id) or 0, tonumber(item.ts) or nowTime(),
                        item.kind, item.viaProfDir == true, math.floor(tonumber(item.tipCopper) or 0), item.recipe or "Craft")
                    recorded = recorded + 1
                end
            end
            if recorded > 0 then notifyUpdated() end
            return recorded
        end
    end

    if type(adminTarget) ~= "string" or trim(adminTarget) == "" then return 0, "no_admin_target" end
    if not NS.IsAdmin(adminTarget) then return 0, "target_not_admin" end
    if not NS.EnqueuePacket then return 0, "queue_unavailable" end

    local queued, remaining, maxLen = 0, {}, NS.MAX_PACKET_LEN or 200
    for i = 1, #pending do
        local item = pending[i]
        if type(item) == "table" and (tonumber(item.tipCopper) or 0) > 0 then
            local payload = NS.FormatTipPacket(item)
            if payload and #payload <= maxLen then
                if NS.EnqueuePacket(payload, "WHISPER", adminTarget, "TIP:" .. tostring(item.id)) then queued = queued + 1
                else remaining[#remaining + 1] = item end
            end
        end
    end
    charDB.pendingTipReports = remaining
    return queued
end

function NS.OnShardAdminSeen(sender)
    if type(sender) ~= "string" or trim(sender) == "" or not NS.IsAdmin(sender) then return false end
    local norm, me = NS.NormalizeName(sender), NS.GetLocalPlayerKey()
    if not norm or (me and norm == me) then return false end
    knownOnlineAdmin, knownOnlineAdminNorm, knownOnlineAdminSeenAt = sender, norm, nowTime()
    if #NS.EnsureTipDB().pendingTipReports > 0 then NS.FlushPendingTipReports(sender) end
    return true
end

function NS.OnShardAdminOffline(sender)
    local norm = type(sender) == "string" and NS.NormalizeName(sender) or nil
    if norm and knownOnlineAdminNorm and norm == knownOnlineAdminNorm then clearOnlineAdmin(); return true end
    return false
end

function NS.GetKnownOnlineAdmin()
    if not knownOnlineAdmin then return nil end
    if (nowTime() - knownOnlineAdminSeenAt) > (NS.ONLINE_WINDOW or 600) or not NS.IsAdmin(knownOnlineAdmin) then
        clearOnlineAdmin(); return nil
    end
    return knownOnlineAdmin
end

function NS.HandleIncomingTipPacket(body, sender)
    if not NS.IsLocalAdmin() then return false, "not_admin" end
    if type(body) ~= "string" or type(sender) ~= "string" then return false, "invalid_payload" end
    local tipIdStr, tsStr, kind, viaStr, copperStr, recipeName = body:match("^(%d+)|(%d+)|([^|]+)|([01])|(%d+)|(.*)$")
    if not tipIdStr then return false, "malformed_tip" end
    local tipId, ts, copper, cleanRecipe = tonumber(tipIdStr), tonumber(tsStr) or nowTime(), tonumber(copperStr), sanitizeText(recipeName)
    if not tipId or tipId <= 0 or not copper or copper <= 0 or cleanRecipe == "" then return false, "invalid_values" end
    local crafterNorm = NS.NormalizeName(sender)
    if not crafterNorm then return false, "invalid_sender" end
    local ok, key = storeAdminTipRecord(crafterNorm, NS.FormatDisplayName(crafterNorm) or trim(sender),
        tipId, ts, VALID_KINDS[kind] and kind or NS.ClassifyTipKind(cleanRecipe), viaStr == "1", math.floor(copper), cleanRecipe)
    if ok then notifyUpdated(); return true, key end
    return false, key
end

-- Local Tip Recording, Deletion & Shared Aggregation Engine
function NS.RecordTip(entry)
    if type(entry) ~= "table" then return nil, "invalid_entry" end
    local copper = math.floor(tonumber(entry.tipCopper) or 0)
    if copper <= 0 then return nil, "non_positive_tip" end

    local charDB, t = NS.EnsureTipDB(), tonumber(entry.ts) or nowTime()
    local recipe = sanitizeText(entry.recipe or "")
    if recipe == "" then recipe = "Crafting Tip" end
    local kind = VALID_KINDS[entry.kind] and entry.kind or NS.ClassifyTipKind(recipe)
    local customer, via, source = sanitizeText(entry.customer or ""), (entry.viaProfDir == true), tostring(entry.source or "trade")

    local tipId = charDB.nextTipId
    charDB.nextTipId = tipId + 1
    local saved = { id = tipId, ts = t, kind = kind, recipe = recipe, customer = customer, tipCopper = copper, viaProfDir = via, source = source }
    charDB.tips[#charDB.tips + 1] = saved

    local createdRec = ensureCreatedRecord(charDB, recipe, kind)
    if createdRec then
        if not entry.alreadyCountedCreation then recordCreationBump(charDB, createdRec, t, kind, recipe, source) end
        createdRec.tippedCount = (tonumber(createdRec.tippedCount) or 0) + 1
        createdRec.totalTipCopper = (tonumber(createdRec.totalTipCopper) or 0) + copper
        if t > (tonumber(createdRec.lastTippedAt) or 0) then createdRec.lastTippedAt = t end
    end

    local cNorm = customer ~= "" and NS.NormalizeName(customer) or nil
    if cNorm then recentCraftPartners[cNorm] = { recipe = recipe, viaProfDir = via, ts = t } end

    if NS.IsLocalAdmin() then
        local me = NS.GetLocalPlayerKey()
        if me then storeAdminTipRecord(me, NS.FormatDisplayName(me) or me, tipId, t, kind, via, copper, recipe) end
    else
        local pending = charDB.pendingTipReports
        pending[#pending + 1] = { id = tipId, ts = t, kind = kind, viaProfDir = via, tipCopper = copper, recipe = recipe }
        while #pending > MAX_PENDING_TIP_REPORTS do table.remove(pending, 1) end
        local onlineAdmin = NS.GetKnownOnlineAdmin()
        if onlineAdmin then NS.FlushPendingTipReports(onlineAdmin) end
    end
    notifyUpdated()
    return saved
end

function NS.DeleteLocalTip(tipId)
    local targetId = tonumber(tipId)
    if not targetId then return false end
    local charDB, removed = NS.EnsureTipDB(), nil
    for i = #charDB.tips, 1, -1 do
        if tonumber(charDB.tips[i] and charDB.tips[i].id) == targetId then removed = table.remove(charDB.tips, i); break end
    end
    if not removed then return false end
    for i = #charDB.pendingTipReports, 1, -1 do
        if tonumber(charDB.pendingTipReports[i] and charDB.pendingTipReports[i].id) == targetId then table.remove(charDB.pendingTipReports, i) end
    end
    local rec = type(removed.recipe) == "string" and charDB.createdByRecipe[removed.recipe] or nil
    if type(rec) == "table" then
        rec.tippedCount = math.max(0, (tonumber(rec.tippedCount) or 0) - 1)
        rec.totalTipCopper = math.max(0, (tonumber(rec.totalTipCopper) or 0) - (tonumber(removed.tipCopper) or 0))
    end
    if NS.IsLocalAdmin() and NS.GetActiveShard then
        local me, shard = NS.GetLocalPlayerKey(), NS.GetActiveShard()
        if me and shard and type(shard.adminTips) == "table" then shard.adminTips[me .. ":" .. targetId] = nil end
    end
    notifyUpdated()
    return true, removed
end

local function sortAggByValue(keyField)
    return function(a, b)
        if a.totalCopper ~= b.totalCopper then return a.totalCopper > b.totalCopper end
        if a.count ~= b.count then return a.count > b.count end
        return a[keyField] < b[keyField]
    end
end

local function aggregateTipRecords(records, now, includeCrafters)
    local t = tonumber(now) or nowTime()
    local todayCopper, weekCopper, allTimeCopper, totalCount, viaCopper, viaCount = 0, 0, 0, 0, 0, 0
    local byKind = { craft = { count = 0, copper = 0 }, enchant = { count = 0, copper = 0 }, spike = { count = 0, copper = 0 } }
    local recipeAgg, crafterAgg, recent = {}, {}, {}

    local function visit(e)
        if type(e) ~= "table" then return end
        local cop, age = math.max(0, tonumber(e.tipCopper) or 0), t - (tonumber(e.ts) or 0)
        local kind = VALID_KINDS[e.kind] and e.kind or NS.ClassifyTipKind(e.recipe)
        totalCount, allTimeCopper = totalCount + 1, allTimeCopper + cop
        if age >= 0 and age <= 86400 then todayCopper = todayCopper + cop end
        if age >= 0 and age <= 604800 then weekCopper = weekCopper + cop end
        if e.viaProfDir == true then viaCount, viaCopper = viaCount + 1, viaCopper + cop end
        byKind[kind].count, byKind[kind].copper = byKind[kind].count + 1, byKind[kind].copper + cop

        local rName = (type(e.recipe) == "string" and e.recipe ~= "") and e.recipe or "Crafting Tip"
        local ra = recipeAgg[rName] or { recipe = rName, kind = kind, count = 0, totalCopper = 0 }
        recipeAgg[rName] = ra
        ra.count, ra.totalCopper = ra.count + 1, ra.totalCopper + cop

        if includeCrafters then
            local cNorm = tostring(e.crafterNorm or "unknown")
            local ca = crafterAgg[cNorm]
            if not ca then
                local cName = (type(e.crafterName) == "string" and e.crafterName ~= "") and e.crafterName or (NS.FormatDisplayName(cNorm) or cNorm)
                ca = { crafterNorm = cNorm, name = cName, count = 0, totalCopper = 0 }
                crafterAgg[cNorm] = ca
            end
            ca.count, ca.totalCopper = ca.count + 1, ca.totalCopper + cop
        end
        recent[#recent + 1] = e
    end

    if includeCrafters then for _, e in pairs(records or {}) do visit(e) end
    else local list = records or {}; for i = #list, 1, -1 do visit(list[i]) end end

    local topRecipes = {}
    for _, ra in pairs(recipeAgg) do
        ra.avgCopper = ra.count > 0 and math.floor((ra.totalCopper / ra.count) + 0.5) or 0
        topRecipes[#topRecipes + 1] = ra
    end
    table.sort(topRecipes, sortAggByValue("recipe"))

    local summary = {
        todayCopper = todayCopper, weekCopper = weekCopper, allTimeCopper = allTimeCopper,
        totalCount = totalCount, viaProfDirCopper = viaCopper, viaProfDirCount = viaCount,
        byKind = byKind, topRecipes = topRecipes, recent = recent,
    }
    if includeCrafters then
        local topCrafters = {}
        for _, ca in pairs(crafterAgg) do
            ca.avgCopper = ca.count > 0 and math.floor((ca.totalCopper / ca.count) + 0.5) or 0
            topCrafters[#topCrafters + 1] = ca
        end
        table.sort(topCrafters, sortAggByValue("name"))
        table.sort(recent, function(a, b)
            local ats, bts = tonumber(a.ts) or 0, tonumber(b.ts) or 0
            if ats ~= bts then return ats > bts end
            local aid, bid = tonumber(a.id) or 0, tonumber(b.id) or 0
            if aid ~= bid then return aid > bid end
            return tostring(a.crafterNorm or "") < tostring(b.crafterNorm or "")
        end)
        summary.uniqueCrafters, summary.topCrafters = #topCrafters, topCrafters
        summary.viaProfDirPct = allTimeCopper > 0 and math.floor(((viaCopper / allTimeCopper) * 100) + 0.5) or 0
    end
    return summary
end

function NS.GetLocalTipSummary(now) return aggregateTipRecords(NS.EnsureTipDB().tips, now, false) end

function NS.GetAdminTipSummary(now)
    if not NS.IsLocalAdmin() then return nil, "unauthorized" end
    if not NS.GetActiveShard then return nil, "db_unavailable" end
    local shard = NS.GetActiveShard()
    return aggregateTipRecords(type(shard.adminTips) == "table" and shard.adminTips or {}, now, true)
end

local function hasYellowPagesTag(lowerText)
    return lowerText:find("[via zt-yp]", 1, true) ~= nil
        or lowerText:find("(via zt-yellowpages)", 1, true) ~= nil
        or lowerText:find("(via yellow pages)", 1, true) ~= nil
        or lowerText:find("(via zt-realm-dir)", 1, true) ~= nil
        or lowerText:find("(via profdir)", 1, true) ~= nil
end

-- Whisper Attribution, Trade & Spellcast Tracking
local function findRecipeMentionInText(text)
    if type(text) ~= "string" or trim(text) == "" then return nil end
    local linked = extractNameFromLink(text)
    if linked then local ok, canon = isKnownCraftOrService(linked); if ok then return canon end end

    -- New [via zt-yp] templates (recipe, stock purchase & service)
    local ypBody = text:match("%[[Vv]ia%s+[Zz][Tt]%-[Yy][Pp]%]%s*[Ll]ooking%s+to%s+buy%s+(.-)%s+from%s+your%s+stock")
        or text:match("%[[Vv]ia%s+[Zz][Tt]%-[Yy][Pp]%]%s*[Ll]ooking%s+for%s+(.-)%s*,")
    if ypBody and trim(ypBody) ~= "" then
        local clean = trim(ypBody)
        clean = trim(clean:gsub("%s+in%s+[^,]+$", ""))
        clean = trim(clean:gsub("%s*%(have%s+mats%)%s*$", ""))
        local ok, canon = isKnownCraftOrService(clean)
        if ok then return canon end
        local cl = clean:lower()
        if cl ~= "" and cl ~= "a crafter" and cl ~= "a service" then return clean end
    end

    local tmpl = text:match("[Cc]raft%s+(.-)%s*%([Vv]ia%s+[Zz][Tt]%-[Yy]ellow[Pp]ages%)")
        or text:match("[Cc]raft%s+(.-)%s*%([Vv]ia%s+[Yy]ellow%s+[Pp]ages%)")
        or text:match("[Cc]raft%s+(.-)%s*%([Vv]ia%s+[Zz][Tt]%-[Rr]ealm%-[Dd]ir%)")
        or text:match("[Cc]raft%s+(.-)%s*%([Vv]ia%s+[Pp]rof[Dd]ir%)")
    if tmpl and trim(tmpl) ~= "" then
        local clean = trim(tmpl)
        local ok, canon = isKnownCraftOrService(clean)
        if ok then return canon end
        if clean:lower() ~= "an item" then return clean end
    end
    local svcTmpl = text:match("[Ii]nterested%s+in%s+your%s+(.-)%s+service%s*%([Vv]ia%s+[Zz][Tt]%-[Yy]ellow[Pp]ages%)")
        or text:match("[Ii]nterested%s+in%s+your%s+(.-)%s+service%s*%([Vv]ia%s+[Yy]ellow%s+[Pp]ages%)")
        or text:match("[Ii]nterested%s+in%s+your%s+(.-)%s+service%s*%([Vv]ia%s+[Zz][Tt]%-[Rr]ealm%-[Dd]ir%)")
        or text:match("[Ii]nterested%s+in%s+your%s+(.-)%s+service%s*%([Vv]ia%s+[Pp]rof[Dd]ir%)")
    if svcTmpl and trim(svcTmpl) ~= "" then
        local clean = trim(svcTmpl)
        if clean:lower() ~= "listed" then return clean end
    end

    local lowerText, best, bestLen = text:lower(), nil, 0
    for rName in pairs((NS.GetLocalCatalog and NS.GetLocalCatalog()) or {}) do
        if type(rName) == "string" and #rName >= 4 and #rName > bestLen and lowerText:find(rName:lower(), 1, true) then
            best, bestLen = rName, #rName
        end
    end
    if best then return best end

    if hasYellowPagesTag(lowerText)
        or lowerText:find("craft", 1, true) or lowerText:find("enchant", 1, true) or lowerText:find("spike", 1, true)
    then
        if NS.BuildCatalogIndex then NS.BuildCatalogIndex() end
        for i = 1, #(type(NS.RecipeCatalogList) == "table" and NS.RecipeCatalogList or {}) do
            local rName = type(NS.RecipeCatalogList[i]) == "table" and NS.RecipeCatalogList[i].name
            if type(rName) == "string" and #rName >= 5 and #rName > bestLen and lowerText:find(rName:lower(), 1, true) then
                best, bestLen = rName, #rName
            end
        end
    end
    return best
end

function NS.OnIncomingWhisper(msg, sender)
    if type(msg) ~= "string" or type(sender) ~= "string" then return false end
    local normSender = NS.NormalizeName(sender)
    if not normSender then return false end
    local now = nowTime()
    pruneRuntimeCaches(now)

    local lowerMsg = msg:lower()
    local hasVia = hasYellowPagesTag(lowerMsg)
    local recipe = findRecipeMentionInText(msg)
    if not (hasVia or recipe) then return false end

    local ex = recentWhisperCustomers[normSender]
    local info = { recipe = recipe or (ex and ex.recipe) or nil, viaProfDir = hasVia or (ex and ex.viaProfDir == true) or false, ts = now }
    recentWhisperCustomers[normSender] = info
    recentCraftPartners[normSender] = { recipe = info.recipe, viaProfDir = info.viaProfDir, ts = now }
    return true
end

local function getTradePartnerName()
    local name, realm
    if type(UnitName) == "function" then
        local ok, n, r = pcall(UnitName, "NPC")
        if ok and type(n) == "string" and trim(n) ~= "" then name, realm = n, r end
    end
    if (not name or name == "") and type(TradeFrameRecipientNameText) == "table" and type(TradeFrameRecipientNameText.GetText) == "function" then
        local ok, txt = pcall(TradeFrameRecipientNameText.GetText, TradeFrameRecipientNameText)
        if ok and type(txt) == "string" and trim(txt) ~= "" then name = trim(txt) end
    end
    if not name or name == "" then return nil, nil end
    local full = (realm and realm ~= "") and (name .. "-" .. realm) or name
    return name, NS.NormalizeName(full) or full:lower()
end

local function readTradeSlots(infoFn, linkFn)
    local items = {}
    if type(infoFn) ~= "function" then return items end
    for slot = 1, 6 do
        local ok, name, _, qty = pcall(infoFn, slot)
        local link
        if type(linkFn) == "function" then local okL, l = pcall(linkFn, slot); if okL and type(l) == "string" then link = l end end
        local itemName = (ok and type(name) == "string" and trim(name) ~= "") and trim(name) or extractNameFromLink(link)
        if itemName then items[slot] = { name = itemName, link = link, qty = tonumber(qty) or 1 } end
    end
    return items
end

local function snapshotTradeState(trade)
    if type(trade) ~= "table" then return end
    if not trade.partnerNorm then trade.partner, trade.partnerNorm = getTradePartnerName() end
    if type(GetPlayerTradeMoney) == "function" then local ok, v = pcall(GetPlayerTradeMoney); if ok and type(v) == "number" then trade.myGold = math.max(0, math.floor(v)) end end
    if type(GetTargetTradeMoney) == "function" then local ok, v = pcall(GetTargetTradeMoney); if ok and type(v) == "number" then trade.targetGold = math.max(0, math.floor(v)) end end
    trade.myItems = readTradeSlots(GetTradePlayerItemInfo, GetTradePlayerItemLink)
    trade.targetItems = readTradeSlots(GetTradeTargetItemInfo, GetTradeTargetItemLink)

    if type(GetTradeTargetItemInfo) == "function" then
        local ok7, name7, _, _, _, _, ench7 = pcall(GetTradeTargetItemInfo, TRADE_ENCHANT_SLOT)
        local link7
        if type(GetTradeTargetItemLink) == "function" then local okL, l = pcall(GetTradeTargetItemLink, TRADE_ENCHANT_SLOT); if okL and type(l) == "string" then link7 = l end end
        if ok7 and type(name7) == "string" and trim(name7) ~= "" then
            local clean7, cleanEnch7 = trim(name7), (type(ench7) == "string") and trim(ench7) or ""
            if trade.slot7Item ~= clean7 then
                trade.slot7Item, trade.slot7Link, trade.slot7InitialEnchant = clean7, link7, cleanEnch7
            end
            trade.slot7CurrentEnchant = cleanEnch7
        else
            trade.slot7Item, trade.slot7Link, trade.slot7InitialEnchant, trade.slot7CurrentEnchant = nil, nil, nil, nil
        end
    end
end

local function findHandedCraftedItem(myItems, now)
    for pass = 1, 2 do
        for slot = 1, 6 do
            local item = type(myItems) == "table" and myItems[slot]
            if type(item) == "table" and type(item.name) == "string" and item.name ~= "" then
                if pass == 1 and matchRecentCraft(item.name, now, false) then return item.name, NS.ClassifyTipKind(item.name) end
                if pass == 2 then
                    local ok, canon = isKnownCraftOrService(item.name)
                    if ok then return canon or item.name, NS.ClassifyTipKind(canon or item.name) end
                end
            end
        end
    end
    return nil, nil
end

local function commitCompletedTrade(trade)
    if type(trade) ~= "table" or trade.completed then return false end
    trade.completed = true
    local now = nowTime()
    pruneRuntimeCaches(now)

    local pNorm = trade.partnerNorm
    local pDisp = trade.partner or (pNorm and NS.FormatDisplayName(pNorm)) or ""
    local whisperInfo = pNorm and recentWhisperCustomers[pNorm] or nil
    local via = (whisperInfo and whisperInfo.viaProfDir == true) or false
    local myGold, targetGold = tonumber(trade.myGold) or 0, tonumber(trade.targetGold) or 0
    local hasTargetItems = next(trade.targetItems or {}) ~= nil

    local function recordTradeTip(kind, recipe, copper, combinedVia, alreadyCounted)
        NS.RecordTip({ ts = now, kind = kind, recipe = recipe, customer = pDisp, tipCopper = copper, viaProfDir = combinedVia, source = "trade", alreadyCountedCreation = alreadyCounted })
        if pNorm then recentWhisperCustomers[pNorm] = nil end
        return true
    end

    -- Signal 1: Slot 7 enchant or spike/chain/kit applied during trade
    local s7Rec, s7Kind
    if type(trade.appliedSpell) == "string" and trade.appliedSpell ~= "" then
        s7Rec, s7Kind = trade.appliedSpell, trade.appliedKind or NS.ClassifyTipKind(trade.appliedSpell)
    elseif type(trade.slot7CurrentEnchant) == "string" and trade.slot7CurrentEnchant ~= "" and trade.slot7CurrentEnchant ~= (trade.slot7InitialEnchant or "") then
        s7Rec, s7Kind = trade.slot7CurrentEnchant, NS.ClassifyTipKind(trade.slot7CurrentEnchant)
    end
    if s7Rec then
        if pNorm then partnerSessions[pNorm] = nil end
        if targetGold > 0 and myGold == 0 then return recordTradeTip(s7Kind, s7Rec, targetGold, via, false) end
        if targetGold == 0 and myGold == 0 then
            NS.RecordCraftedItem(s7Rec, s7Kind, now, "trade")
            if pNorm then recentCraftPartners[pNorm] = { recipe = s7Rec, viaProfDir = via, ts = now } end
            return true
        end
        return false
    end

    -- Signal 2: Crafted item handed over in slots 1..6
    local handedRec, handedKind = findHandedCraftedItem(trade.myItems, now)
    if handedRec then
        local counted = matchRecentCraft(handedRec, now, true)
        local session = pNorm and partnerSessions[pNorm] or nil
        if pNorm then partnerSessions[pNorm] = nil end
        local combinedVia = via or (session and session.viaProfDir == true) or false
        if targetGold > 0 and myGold == 0 then return recordTradeTip(handedKind, handedRec, targetGold, combinedVia, counted) end
        if targetGold == 0 and myGold == 0 and session and (tonumber(session.upfrontTipCopper) or 0) > 0 then
            return recordTradeTip(handedKind, handedRec, session.upfrontTipCopper, combinedVia, counted)
        end
        if targetGold == 0 and myGold == 0 then
            if not counted then NS.RecordCraftedItem(handedRec, handedKind, now, "trade") end
            if pNorm then recentCraftPartners[pNorm] = { recipe = handedRec, viaProfDir = via, ts = now } end
            return true
        end
        return false
    end

    -- Trade 1 of 2-trade session: customer handed mats (+ optional upfront tip)
    if hasTargetItems and myGold == 0 and pNorm then
        partnerSessions[pNorm] = { upfrontTipCopper = targetGold > 0 and targetGold or 0, receivedMats = true, viaProfDir = via, whisperRecipe = whisperInfo and whisperInfo.recipe or nil, ts = now }
        return true
    end

    -- Signal 3: No items, positive tip + whisper attribution (strict false-positive guard otherwise)
    if (not hasTargetItems) and targetGold > 0 and myGold == 0 and whisperInfo then
        local r = whisperInfo.recipe or "Crafting Tip"
        return recordTradeTip(NS.ClassifyTipKind(r), r, targetGold, via, false)
    end
    return false
end

local function resolveSpellCastArgs(unit, a2, a3, _, a5)
    if unit ~= "player" then return nil, nil end
    local sid = (type(a3) == "number" and a3 > 0 and a3) or (type(a5) == "number" and a5 > 0 and a5) or nil
    local sName = (type(a2) == "string" and a2 ~= "" and not a2:match("^Cast%-")) and trim(a2) or nil
    if (not sName or sName == "") and sid then
        if type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function" then
            local ok, info = pcall(C_Spell.GetSpellInfo, sid)
            if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then sName = trim(info.name) end
        end
        if (not sName or sName == "") and type(GetSpellInfo) == "function" then
            local ok, n = pcall(GetSpellInfo, sid); if ok and type(n) == "string" and n ~= "" then sName = trim(n) end
        end
        if (not sName or sName == "") and getSpellIdIndex()[sid] then sName = getSpellIdIndex()[sid].name end
    end
    return sName, sid
end

-- Mail / CoD Tip Tracking & Event Frame
function NS.RecordMailTip(arg1, subject, moneyCopper, isCOD, now)
    local senderName, mailSubject, copper, codFlag, explicitRecipe, explicitVia
    local t = tonumber(now) or nowTime()
    if type(arg1) == "number" then
        if type(GetInboxHeaderInfo) ~= "function" then return nil, "no_inbox_api" end
        local ok, _, _, s, sub, money, codAmt = pcall(GetInboxHeaderInfo, arg1)
        if not ok then return nil, "inbox_read_failed" end
        senderName, mailSubject, copper = s, sub, math.floor(tonumber(money) or 0)
        codFlag = (tonumber(codAmt) or 0) > 0
    elseif type(arg1) == "table" then
        senderName, mailSubject, copper, codFlag = arg1.sender or arg1.customer, arg1.subject, math.floor(tonumber(arg1.money or arg1.tipCopper) or 0), arg1.isCOD == true
        explicitRecipe, explicitVia, t = arg1.recipe, arg1.viaProfDir, tonumber(arg1.ts) or t
    elseif type(arg1) == "string" then
        senderName, mailSubject, copper, codFlag = arg1, subject, math.floor(tonumber(moneyCopper) or 0), isCOD == true
    else return nil, "invalid_args" end

    if copper <= 0 then return nil, "no_money" end
    local sL, subL = trim(tostring(senderName or "")):lower(), trim(tostring(mailSubject or "")):lower()
    if sL == "auction house" or sL:find("auction house", 1, true) or subL:sub(1, 8) == "auction " then return nil, "auction_house_ignored" end
    if subL:find("cod payment", 1, true) or subL:sub(1, 4) == "cod:" then codFlag = true end

    pruneRuntimeCaches(t)
    local sNorm = (type(senderName) == "string" and senderName ~= "") and NS.NormalizeName(senderName) or nil
    local partnerInfo = sNorm and (recentWhisperCustomers[sNorm] or recentCraftPartners[sNorm]) or nil
    if not (codFlag or partnerInfo or explicitRecipe) then return nil, "unverified_mail" end

    local stripped = trim(tostring(mailSubject or "")):gsub("^[Cc][Oo][Dd]%s+[Pp]ayment:%s*", ""):gsub("^[Cc][Oo][Dd]:%s*", "")
    stripped = trim(stripped)
    local subRecipe
    if stripped ~= "" then
        local ok, canon = isKnownCraftOrService(stripped)
        subRecipe = ok and (canon or stripped) or findRecipeMentionInText(stripped) or stripped
    end
    local recipeName = explicitRecipe or subRecipe or (partnerInfo and partnerInfo.recipe) or "Mailed Craft Tip"
    return NS.RecordTip({
        ts = t, kind = NS.ClassifyTipKind(recipeName), recipe = recipeName, customer = senderName or "",
        tipCopper = copper, viaProfDir = (explicitVia == true) or (partnerInfo and partnerInfo.viaProfDir == true) or false,
        source = "mail", alreadyCountedCreation = matchRecentCraft(recipeName, t, true),
    })
end

function NS.OnTakeInboxMoney(index) return type(index) == "number" and NS.RecordMailTip(index) or nil end

function NS.InstallMailHook()
    if mailHookInstalled then return true end
    if type(hooksecurefunc) == "function" and type(TakeInboxMoney) == "function" then
        if pcall(hooksecurefunc, "TakeInboxMoney", function(i) NS.OnTakeInboxMoney(i) end) then mailHookInstalled = true; return true end
    elseif type(TakeInboxMoney) == "function" then
        local orig = TakeInboxMoney
        TakeInboxMoney = function(i, ...) NS.OnTakeInboxMoney(i); return orig(i, ...) end
        mailHookInstalled = true; return true
    end
    return false
end

local function onTradeUpdate() if activeTrade then snapshotTradeState(activeTrade) end end
local TIP_EVENTS = {
    TRADE_SHOW = function()
        local pName, pNorm = getTradePartnerName()
        activeTrade = { partner = pName, partnerNorm = pNorm, startedAt = nowTime(), myGold = 0, targetGold = 0, myItems = {}, targetItems = {}, playerAccepted = false, targetAccepted = false, completed = false }
        snapshotTradeState(activeTrade)
    end,
    TRADE_MONEY_CHANGED = onTradeUpdate, TRADE_PLAYER_ITEM_CHANGED = onTradeUpdate, TRADE_TARGET_ITEM_CHANGED = onTradeUpdate,
    TRADE_ACCEPT_UPDATE = function(pA, tA)
        if activeTrade then activeTrade.playerAccepted, activeTrade.targetAccepted = (pA == 1 or pA == true), (tA == 1 or tA == true); snapshotTradeState(activeTrade) end
    end,
    TRADE_CLOSED = function()
        if activeTrade then if not activeTrade.completed then activeTrade.closedAt = nowTime(); lastClosedTrade = activeTrade end; activeTrade = nil end
    end,
    UI_INFO_MESSAGE = function(a1, a2)
        local msg = type(a2) == "string" and a2 or (type(a1) == "string" and a1 or "")
        local completeStr = (type(ERR_TRADE_COMPLETE) == "string" and ERR_TRADE_COMPLETE ~= "") and ERR_TRADE_COMPLETE or "Trade complete."
        if msg ~= completeStr and msg ~= "Trade complete." then return end
        local target = activeTrade or (lastClosedTrade and (nowTime() - (tonumber(lastClosedTrade.closedAt) or 0)) <= CLOSED_TRADE_GRACE and lastClosedTrade) or nil
        if target then commitCompletedTrade(target); if target == lastClosedTrade then lastClosedTrade = nil end end
    end,
    UNIT_SPELLCAST_SUCCEEDED = function(...)
        local sName, sID = resolveSpellCastArgs(...)
        if not (sName or sID) then return end
        local ok, canon = isKnownCraftOrService(sName, sID)
        if ok and canon then
            local kind = NS.ClassifyTipKind(canon)
            if activeTrade and (kind == "enchant" or kind == "spike" or activeTrade.slot7Item ~= nil) then
                activeTrade.appliedSpell, activeTrade.appliedKind = canon, kind
            else NS.RecordCraftedItem(canon, kind, nowTime(), "spellcast") end
        end
    end,
    CHAT_MSG_WHISPER = function(msg, sender) NS.OnIncomingWhisper(msg, sender) end,
    MAIL_SHOW = function() NS.InstallMailHook() end, MAIL_INBOX_UPDATE = function() NS.InstallMailHook() end,
}

local tipFrame = CreateFrame("Frame")
for ev in pairs(TIP_EVENTS) do NS.SafeRegisterEvent(tipFrame, ev) end
tipFrame:SetScript("OnEvent", function(_, event, ...) local fn = TIP_EVENTS[event]; if fn then fn(...) end end)
NS.InstallMailHook()
NS.TipEventFrame = tipFrame
return NS
