local ADDON_NAME, NS = ...
if type(NS) ~= "table" then
    NS = {}
end

local MAX_PENDING_TIP_REPORTS = 100
local MAX_CRAFTED_LOG = 500
local TRADE_SESSION_WINDOW = 600   -- 10 minutes rolling window per partner
local WHISPER_WINDOW = 900         -- 15 minutes attribution window
local MAIL_PARTNER_WINDOW = 86400  -- 24 hours mail partner window
local RECENT_CRAFT_WINDOW = 600    -- 10 minutes recent craft matching window
local CLOSED_TRADE_GRACE = 3       -- 3 seconds grace if TRADE_CLOSED fires before UI_INFO_MESSAGE
local TRADE_ENCHANT_SLOT = 7

local SPIKE_KEYWORDS = {
    "shield spike",
    "spike",
    "weapon chain",
    "iron counterweight",
    "counterweight",
    "mithril spurs",
    "spurs",
    "armor kit",
    "scope",
    "sharpening stone",
    "weightstone",
    "wizard oil",
    "mana oil",
    "leg armor",
    "spellthread",
    "patch",
}

local VALID_KINDS = {
    craft = true,
    enchant = true,
    spike = true,
}

-- Ephemeral runtime state (never persisted directly; reset by NS.ResetTipsRuntime)
local activeTrade = nil
local lastClosedTrade = nil
local partnerSessions = {}         -- [normPartner] = { upfrontTipCopper, receivedMats, viaProfDir, whisperRecipe, ts }
local recentWhisperCustomers = {}  -- [normPartner] = { recipe, viaProfDir, ts }
local recentCraftPartners = {}     -- [normPartner] = { recipe, viaProfDir, ts }
local recentCraftedItems = {}      -- array of { name, kind, ts, matched }
local knownOnlineAdmin = nil       -- raw sender string of a verified online shard admin
local knownOnlineAdminNorm = nil
local knownOnlineAdminSeenAt = 0
local spellIdCatalogIndex = nil
local mailHookInstalled = false

local function trim(str)
    if NS.Trim then
        return NS.Trim(str)
    end
    if type(str) ~= "string" then
        return ""
    end
    return (str:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function nowTime()
    if NS.Now then
        return NS.Now()
    end
    if type(time) == "function" then
        return time()
    end
    return 0
end

local function notifyUpdated()
    if type(NS.OnDataUpdated) == "function" then
        NS.OnDataUpdated()
    end
end

local function sanitizeTipText(str)
    local cleaned = trim(tostring(str or ""))
    cleaned = cleaned:gsub("[|\r\n]", " ")
    return trim(cleaned)
end

local function extractNameFromLink(text)
    if type(text) ~= "string" then
        return nil
    end
    local inside = text:match("|h%[([^%]]+)%]|h")
    if inside and trim(inside) ~= "" then
        return trim(inside)
    end
    return nil
end

-- ============================================================================
-- Per-Character Storage Initialization (ZTRealmDirCharDB)
-- ============================================================================

function NS.EnsureTipDB()
    if type(NS.EnsureCharDB) == "function" then
        NS.EnsureCharDB()
    end
    if type(ZTRealmDirCharDB) ~= "table" then
        ZTRealmDirCharDB = {}
    end
    if type(ZTRealmDirCharDB.tips) ~= "table" then
        ZTRealmDirCharDB.tips = {}
    end
    if type(ZTRealmDirCharDB.pendingTipReports) ~= "table" then
        ZTRealmDirCharDB.pendingTipReports = {}
    end
    if type(ZTRealmDirCharDB.nextTipId) ~= "number" or ZTRealmDirCharDB.nextTipId < 1 then
        local maxId = 0
        for i = 1, #ZTRealmDirCharDB.tips do
            local tid = tonumber(ZTRealmDirCharDB.tips[i] and ZTRealmDirCharDB.tips[i].id) or 0
            if tid > maxId then
                maxId = tid
            end
        end
        ZTRealmDirCharDB.nextTipId = maxId + 1
    end
    if type(ZTRealmDirCharDB.createdByRecipe) ~= "table" then
        ZTRealmDirCharDB.createdByRecipe = {}
    end
    if type(ZTRealmDirCharDB.craftedLog) ~= "table" then
        ZTRealmDirCharDB.craftedLog = {}
    end
    return ZTRealmDirCharDB
end

function NS.ResetTipsRuntime()
    activeTrade = nil
    lastClosedTrade = nil
    partnerSessions = {}
    recentWhisperCustomers = {}
    recentCraftPartners = {}
    recentCraftedItems = {}
    knownOnlineAdmin = nil
    knownOnlineAdminNorm = nil
    knownOnlineAdminSeenAt = 0
end

-- ============================================================================
-- Spell / Recipe Classification & Catalog Resolution
-- ============================================================================

local function getSpellIdCatalogIndex()
    if spellIdCatalogIndex then
        return spellIdCatalogIndex
    end
    spellIdCatalogIndex = {}
    if type(NS.BuildCatalogIndex) == "function" then
        NS.BuildCatalogIndex()
    end
    if type(NS.RecipeCatalogList) == "table" then
        for i = 1, #NS.RecipeCatalogList do
            local rec = NS.RecipeCatalogList[i]
            if type(rec) == "table" then
                local sid = tonumber(rec.spellID) or 0
                if sid > 0 and not spellIdCatalogIndex[sid] then
                    spellIdCatalogIndex[sid] = rec
                end
            end
        end
    end
    return spellIdCatalogIndex
end

local function matchesSpikeKeyword(lowerName)
    for i = 1, #SPIKE_KEYWORDS do
        if lowerName:find(SPIKE_KEYWORDS[i], 1, true) then
            return true
        end
    end
    return false
end

function NS.ClassifyTipKind(name)
    local clean = trim(tostring(name or ""))
    if clean == "" then
        return "craft"
    end
    local lower = clean:lower()

    if lower:sub(1, 8) == "enchant " then
        return "enchant"
    end
    if type(NS.GetCatalogRecipe) == "function" then
        local cat = NS.GetCatalogRecipe(clean)
        if type(cat) == "table" and cat.profession == "Enchanting" then
            -- Still let wizard oil / mana oil classify as spike/kit if applicable
            if not matchesSpikeKeyword(lower) then
                return "enchant"
            end
        end
    end
    if matchesSpikeKeyword(lower) then
        return "spike"
    end
    return "craft"
end

local function isInLocalCatalog(name)
    if type(name) ~= "string" or name == "" then
        return false, nil
    end
    local lower = name:lower()
    if type(NS.GetLocalCatalog) == "function" then
        local cat = NS.GetLocalCatalog()
        if type(cat) == "table" then
            if cat[name] then
                return true, name
            end
            for rName in pairs(cat) do
                if type(rName) == "string" and rName:lower() == lower then
                    return true, rName
                end
            end
        end
    end
    return false, nil
end

local function isKnownCraftOrService(name, spellID)
    local clean = trim(tostring(name or ""))
    if clean ~= "" then
        local inLocal, canonicalLocal = isInLocalCatalog(clean)
        if inLocal then
            return true, canonicalLocal
        end
        if type(NS.GetCatalogRecipe) == "function" then
            local catRec = NS.GetCatalogRecipe(clean)
            if type(catRec) == "table" and type(catRec.name) == "string" then
                return true, catRec.name
            end
        end
        local lower = clean:lower()
        if lower:sub(1, 8) == "enchant " or matchesSpikeKeyword(lower) then
            return true, clean
        end
    end

    local sid = tonumber(spellID) or 0
    if sid > 0 then
        local idx = getSpellIdCatalogIndex()
        local rec = idx[sid]
        if type(rec) == "table" and type(rec.name) == "string" then
            return true, rec.name
        end
    end

    return false, nil
end

local function pruneRuntimeCaches(now)
    local t = now or nowTime()
    for k, s in pairs(partnerSessions) do
        if type(s) ~= "table" or (t - (tonumber(s.ts) or 0)) > TRADE_SESSION_WINDOW then
            partnerSessions[k] = nil
        end
    end
    for k, w in pairs(recentWhisperCustomers) do
        if type(w) ~= "table" or (t - (tonumber(w.ts) or 0)) > WHISPER_WINDOW then
            recentWhisperCustomers[k] = nil
        end
    end
    for k, p in pairs(recentCraftPartners) do
        if type(p) ~= "table" or (t - (tonumber(p.ts) or 0)) > MAIL_PARTNER_WINDOW then
            recentCraftPartners[k] = nil
        end
    end
    local kept = {}
    for i = 1, #recentCraftedItems do
        local c = recentCraftedItems[i]
        if type(c) == "table" and (t - (tonumber(c.ts) or 0)) <= RECENT_CRAFT_WINDOW then
            kept[#kept + 1] = c
        end
    end
    recentCraftedItems = kept
end

local function consumeRecentCraft(recipeName, now)
    if type(recipeName) ~= "string" or recipeName == "" then
        return false
    end
    local targetLower = recipeName:lower()
    local t = now or nowTime()
    for i = #recentCraftedItems, 1, -1 do
        local c = recentCraftedItems[i]
        if type(c) == "table" and not c.matched
            and (t - (tonumber(c.ts) or 0)) <= RECENT_CRAFT_WINDOW
            and type(c.name) == "string" and c.name:lower() == targetLower
        then
            c.matched = true
            return true
        end
    end
    return false
end

local function hasRecentCraftForName(recipeName, now)
    if type(recipeName) ~= "string" or recipeName == "" then
        return false
    end
    local targetLower = recipeName:lower()
    local t = now or nowTime()
    for i = #recentCraftedItems, 1, -1 do
        local c = recentCraftedItems[i]
        if type(c) == "table" and (t - (tonumber(c.ts) or 0)) <= RECENT_CRAFT_WINDOW
            and type(c.name) == "string" and c.name:lower() == targetLower
        then
            return true
        end
    end
    return false
end

-- ============================================================================
-- Creations Persistence (ZTRealmDirCharDB.createdByRecipe & craftedLog)
-- ============================================================================

local function ensureCreatedRecord(charDB, recipeName, kind)
    local clean = sanitizeTipText(recipeName)
    if clean == "" then
        return nil
    end
    local rec = charDB.createdByRecipe[clean]
    if type(rec) ~= "table" then
        rec = {
            name = clean,
            kind = VALID_KINDS[kind] and kind or NS.ClassifyTipKind(clean),
            count = 0,
            tippedCount = 0,
            totalTipCopper = 0,
            lastCraftedAt = 0,
            lastTippedAt = 0,
        }
        charDB.createdByRecipe[clean] = rec
    else
        if VALID_KINDS[kind] then
            rec.kind = kind
        elseif not VALID_KINDS[rec.kind] then
            rec.kind = NS.ClassifyTipKind(clean)
        end
    end
    return rec
end

function NS.RecordCraftedItem(recipeName, kind, ts, source)
    local charDB = NS.EnsureTipDB()
    local clean = sanitizeTipText(recipeName)
    if clean == "" then
        return nil
    end
    local t = tonumber(ts) or nowTime()
    local resolvedKind = VALID_KINDS[kind] and kind or NS.ClassifyTipKind(clean)
    local src = tostring(source or "spellcast")

    local rec = ensureCreatedRecord(charDB, clean, resolvedKind)
    rec.count = (tonumber(rec.count) or 0) + 1
    if t > (tonumber(rec.lastCraftedAt) or 0) then
        rec.lastCraftedAt = t
    end

    charDB.craftedLog[#charDB.craftedLog + 1] = {
        ts = t,
        kind = resolvedKind,
        recipe = clean,
        source = src,
    }
    while #charDB.craftedLog > MAX_CRAFTED_LOG do
        table.remove(charDB.craftedLog, 1)
    end

    if src == "spellcast" then
        recentCraftedItems[#recentCraftedItems + 1] = {
            name = clean,
            kind = resolvedKind,
            ts = t,
            matched = false,
        }
    end

    notifyUpdated()
    return rec
end

function NS.GetLocalCraftedSummary()
    local charDB = NS.EnsureTipDB()
    local recipes = {}
    local totalCreated = 0
    local totalTipped = 0
    local totalTipCopper = 0

    for rName, rec in pairs(charDB.createdByRecipe or {}) do
        if type(rec) == "table" then
            local cnt = math.max(0, tonumber(rec.count) or 0)
            local tCnt = math.max(0, tonumber(rec.tippedCount) or 0)
            local tCop = math.max(0, tonumber(rec.totalTipCopper) or 0)
            if cnt > 0 or tCnt > 0 then
                totalCreated = totalCreated + cnt
                totalTipped = totalTipped + tCnt
                totalTipCopper = totalTipCopper + tCop
                recipes[#recipes + 1] = {
                    name = rec.name or rName,
                    kind = VALID_KINDS[rec.kind] and rec.kind or NS.ClassifyTipKind(rec.name or rName),
                    count = cnt,
                    tippedCount = tCnt,
                    totalTipCopper = tCop,
                    avgTipCopper = (tCnt > 0) and math.floor((tCop / tCnt) + 0.5) or 0,
                    lastCraftedAt = tonumber(rec.lastCraftedAt) or 0,
                    lastTippedAt = tonumber(rec.lastTippedAt) or 0,
                }
            end
        end
    end

    table.sort(recipes, function(a, b)
        if a.count ~= b.count then
            return a.count > b.count
        end
        if a.totalTipCopper ~= b.totalTipCopper then
            return a.totalTipCopper > b.totalTipCopper
        end
        return a.name < b.name
    end)

    local recent = {}
    local log = charDB.craftedLog or {}
    for i = #log, 1, -1 do
        recent[#recent + 1] = log[i]
    end

    return {
        totalCreated = totalCreated,
        totalTipped = totalTipped,
        totalTipCopper = totalTipCopper,
        recipes = recipes,
        recent = recent,
    }
end

-- ============================================================================
-- Private Admin-Only Whisper Telemetry (TIP: Protocol - NEVER Broadcast!)
-- ============================================================================

local function formatTipPacket(tipEntry)
    local maxLen = NS.MAX_PACKET_LEN or 200
    local tid = math.max(1, math.floor(tonumber(tipEntry.id) or 1))
    local ts = math.max(0, math.floor(tonumber(tipEntry.ts) or nowTime()))
    local kind = VALID_KINDS[tipEntry.kind] and tipEntry.kind or NS.ClassifyTipKind(tipEntry.recipe)
    local viaFlag = tipEntry.viaProfDir and "1" or "0"
    local copper = math.max(1, math.floor(tonumber(tipEntry.tipCopper) or 0))
    local recipe = sanitizeTipText(tipEntry.recipe or "Craft")
    if recipe == "" then
        recipe = "Craft"
    end

    local header = string.format("TIP:%d|%d|%s|%s|%d|", tid, ts, kind, viaFlag, copper)
    local avail = maxLen - #header
    if avail < 1 then
        return nil
    end
    if #recipe > avail then
        recipe = recipe:sub(1, avail)
    end
    return header .. recipe
end

NS.FormatTipPacket = formatTipPacket

local function storeAdminTipRecord(crafterNorm, crafterName, tipId, ts, kind, viaProfDir, tipCopper, recipe)
    if not (NS.IsLocalAdmin and NS.IsLocalAdmin()) then
        return false, "not_admin"
    end
    if not NS.GetActiveShard then
        return false, "db_unavailable"
    end
    local shard = NS.GetActiveShard()
    if type(shard.adminTips) ~= "table" then
        shard.adminTips = {}
    end
    local key = tostring(crafterNorm) .. ":" .. tostring(tipId)
    shard.adminTips[key] = {
        id = tipId,
        crafterNorm = crafterNorm,
        crafterName = crafterName or (NS.FormatDisplayName and NS.FormatDisplayName(crafterNorm)) or crafterNorm,
        ts = ts,
        kind = VALID_KINDS[kind] and kind or NS.ClassifyTipKind(recipe),
        viaProfDir = (viaProfDir == true),
        tipCopper = tipCopper,
        recipe = sanitizeTipText(recipe),
    }
    return true, key
end

function NS.FlushPendingTipReports(adminTarget)
    local charDB = NS.EnsureTipDB()
    local pending = charDB.pendingTipReports
    if type(pending) ~= "table" or #pending == 0 then
        return 0
    end

    -- Local shard admin records directly into local adminTips without self-whisper
    if NS.IsLocalAdmin and NS.IsLocalAdmin() then
        local me = (NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()) or nil
        if me then
            local myDisplay = (NS.FormatDisplayName and NS.FormatDisplayName(me)) or me
            local recorded = 0
            while #pending > 0 do
                local item = table.remove(pending, 1)
                if type(item) == "table" and (tonumber(item.tipCopper) or 0) > 0 then
                    storeAdminTipRecord(
                        me,
                        myDisplay,
                        tonumber(item.id) or 0,
                        tonumber(item.ts) or nowTime(),
                        item.kind,
                        item.viaProfDir == true,
                        math.floor(tonumber(item.tipCopper) or 0),
                        item.recipe or "Craft"
                    )
                    recorded = recorded + 1
                end
            end
            if recorded > 0 then
                notifyUpdated()
            end
            return recorded
        end
    end

    -- PRIVACY INVARIANT: ONLY whisper to a strictly verified shard admin!
    if type(adminTarget) ~= "string" or trim(adminTarget) == "" then
        return 0, "no_admin_target"
    end
    if not NS.IsAdmin or not NS.IsAdmin(adminTarget) then
        return 0, "target_not_admin"
    end
    if type(NS.EnqueuePacket) ~= "function" then
        return 0, "queue_unavailable"
    end

    local queued = 0
    local remaining = {}
    for i = 1, #pending do
        local item = pending[i]
        if type(item) == "table" and (tonumber(item.tipCopper) or 0) > 0 then
            local payload = formatTipPacket(item)
            if payload and #payload <= (NS.MAX_PACKET_LEN or 200) then
                local dedupeKey = "TIP:" .. tostring(item.id)
                -- STRICTLY WHISPER ONLY - NEVER GUILD OR CHANNEL!
                local ok = NS.EnqueuePacket(payload, "WHISPER", adminTarget, dedupeKey)
                if ok then
                    queued = queued + 1
                else
                    remaining[#remaining + 1] = item
                end
            end
        end
    end
    charDB.pendingTipReports = remaining
    return queued
end

function NS.OnShardAdminSeen(sender)
    if type(sender) ~= "string" or trim(sender) == "" then
        return false
    end
    if not NS.IsAdmin or not NS.IsAdmin(sender) then
        return false
    end
    local norm = NS.NormalizeName and NS.NormalizeName(sender)
    if not norm then
        return false
    end
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()
    if me and norm == me then
        return false
    end

    knownOnlineAdmin = sender
    knownOnlineAdminNorm = norm
    knownOnlineAdminSeenAt = nowTime()

    local charDB = NS.EnsureTipDB()
    if #charDB.pendingTipReports > 0 then
        NS.FlushPendingTipReports(sender)
    end
    return true
end

function NS.OnShardAdminOffline(sender)
    if type(sender) ~= "string" then
        return false
    end
    local norm = NS.NormalizeName and NS.NormalizeName(sender)
    if norm and knownOnlineAdminNorm and norm == knownOnlineAdminNorm then
        knownOnlineAdmin = nil
        knownOnlineAdminNorm = nil
        knownOnlineAdminSeenAt = 0
        return true
    end
    return false
end

function NS.GetKnownOnlineAdmin()
    if not knownOnlineAdmin then
        return nil
    end
    local onlineWin = NS.ONLINE_WINDOW or 600
    if (nowTime() - (knownOnlineAdminSeenAt or 0)) > onlineWin then
        knownOnlineAdmin = nil
        knownOnlineAdminNorm = nil
        knownOnlineAdminSeenAt = 0
        return nil
    end
    if not NS.IsAdmin or not NS.IsAdmin(knownOnlineAdmin) then
        knownOnlineAdmin = nil
        knownOnlineAdminNorm = nil
        knownOnlineAdminSeenAt = 0
        return nil
    end
    return knownOnlineAdmin
end

function NS.HandleIncomingTipPacket(body, sender, channel)
    if not (NS.IsLocalAdmin and NS.IsLocalAdmin()) then
        return false, "not_admin"
    end
    if type(body) ~= "string" or type(sender) ~= "string" then
        return false, "invalid_payload"
    end

    local tipIdStr, tsStr, kind, viaStr, copperStr, recipeName =
        body:match("^(%d+)|(%d+)|([^|]+)|([01])|(%d+)|(.*)$")
    if not tipIdStr then
        return false, "malformed_tip"
    end

    local tipId = tonumber(tipIdStr)
    local ts = tonumber(tsStr) or nowTime()
    local copper = tonumber(copperStr)
    local cleanRecipe = sanitizeTipText(recipeName)
    if not tipId or tipId <= 0 or not copper or copper <= 0 or cleanRecipe == "" then
        return false, "invalid_values"
    end

    local crafterNorm = NS.NormalizeName and NS.NormalizeName(sender)
    if not crafterNorm then
        return false, "invalid_sender"
    end
    local crafterName = (NS.FormatDisplayName and NS.FormatDisplayName(crafterNorm)) or trim(sender)
    local resolvedKind = VALID_KINDS[kind] and kind or NS.ClassifyTipKind(cleanRecipe)

    local ok, key = storeAdminTipRecord(
        crafterNorm,
        crafterName,
        tipId,
        ts,
        resolvedKind,
        (viaStr == "1"),
        math.floor(copper),
        cleanRecipe
    )
    if ok then
        notifyUpdated()
        return true, key
    end
    return false, key
end

-- ============================================================================
-- Local Tip Recording, Deletion & Summaries
-- ============================================================================

function NS.RecordTip(entry)
    if type(entry) ~= "table" then
        return nil, "invalid_entry"
    end
    local copper = math.floor(tonumber(entry.tipCopper) or 0)
    if copper <= 0 then
        return nil, "non_positive_tip"
    end

    local charDB = NS.EnsureTipDB()
    local t = tonumber(entry.ts) or nowTime()
    local recipe = sanitizeTipText(entry.recipe or "")
    if recipe == "" then
        recipe = "Crafting Tip"
    end
    local kind = VALID_KINDS[entry.kind] and entry.kind or NS.ClassifyTipKind(recipe)
    local customer = sanitizeTipText(entry.customer or "")
    local viaProfDir = (entry.viaProfDir == true)
    local source = tostring(entry.source or "trade")

    local tipId = charDB.nextTipId
    charDB.nextTipId = tipId + 1

    local saved = {
        id = tipId,
        ts = t,
        kind = kind,
        recipe = recipe,
        customer = customer,
        tipCopper = copper,
        viaProfDir = viaProfDir,
        source = source,
    }
    charDB.tips[#charDB.tips + 1] = saved

    -- Update per-character createdByRecipe & craftedLog stats
    local createdRec = ensureCreatedRecord(charDB, recipe, kind)
    if createdRec then
        if not entry.alreadyCountedCreation then
            createdRec.count = (tonumber(createdRec.count) or 0) + 1
            if t > (tonumber(createdRec.lastCraftedAt) or 0) then
                createdRec.lastCraftedAt = t
            end
            charDB.craftedLog[#charDB.craftedLog + 1] = {
                ts = t,
                kind = kind,
                recipe = recipe,
                source = source,
            }
            while #charDB.craftedLog > MAX_CRAFTED_LOG do
                table.remove(charDB.craftedLog, 1)
            end
        end
        createdRec.tippedCount = (tonumber(createdRec.tippedCount) or 0) + 1
        createdRec.totalTipCopper = (tonumber(createdRec.totalTipCopper) or 0) + copper
        if t > (tonumber(createdRec.lastTippedAt) or 0) then
            createdRec.lastTippedAt = t
        end
    end

    -- Track recent partner for 24h mail tip attribution
    if customer ~= "" and NS.NormalizeName then
        local cNorm = NS.NormalizeName(customer)
        if cNorm then
            recentCraftPartners[cNorm] = {
                recipe = recipe,
                viaProfDir = viaProfDir,
                ts = t,
            }
        end
    end

    -- Private Admin-Only Telemetry:
    -- Local shard admin stores directly into local shard.adminTips;
    -- Regular users enqueue into bounded FIFO outbox & whisper ONLY to verified online admin.
    if NS.IsLocalAdmin and NS.IsLocalAdmin() then
        local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()
        if me then
            local myDisplay = (NS.FormatDisplayName and NS.FormatDisplayName(me)) or me
            storeAdminTipRecord(me, myDisplay, tipId, t, kind, viaProfDir, copper, recipe)
        end
    else
        local pending = charDB.pendingTipReports
        pending[#pending + 1] = {
            id = tipId,
            ts = t,
            kind = kind,
            viaProfDir = viaProfDir,
            tipCopper = copper,
            recipe = recipe,
        }
        while #pending > MAX_PENDING_TIP_REPORTS do
            table.remove(pending, 1)
        end

        local onlineAdmin = NS.GetKnownOnlineAdmin()
        if onlineAdmin then
            NS.FlushPendingTipReports(onlineAdmin)
        end
    end

    notifyUpdated()
    return saved
end

function NS.DeleteLocalTip(tipId)
    local targetId = tonumber(tipId)
    if not targetId then
        return false
    end
    local charDB = NS.EnsureTipDB()
    local tips = charDB.tips
    local removed = nil
    for i = #tips, 1, -1 do
        if tonumber(tips[i] and tips[i].id) == targetId then
            removed = table.remove(tips, i)
            break
        end
    end
    if not removed then
        return false
    end

    -- Also remove from pending outbox if still unsent
    local pending = charDB.pendingTipReports
    for i = #pending, 1, -1 do
        if tonumber(pending[i] and pending[i].id) == targetId then
            table.remove(pending, i)
        end
    end

    -- Reconcile per-recipe tip totals in createdByRecipe
    local rName = removed.recipe
    if type(rName) == "string" and type(charDB.createdByRecipe[rName]) == "table" then
        local rec = charDB.createdByRecipe[rName]
        rec.tippedCount = math.max(0, (tonumber(rec.tippedCount) or 0) - 1)
        rec.totalTipCopper = math.max(0, (tonumber(rec.totalTipCopper) or 0) - (tonumber(removed.tipCopper) or 0))
    end

    -- If local player is shard admin, also remove self-recorded entry from local adminTips
    if NS.IsLocalAdmin and NS.IsLocalAdmin() and NS.GetActiveShard and NS.GetLocalPlayerKey then
        local me = NS.GetLocalPlayerKey()
        local shard = NS.GetActiveShard()
        if me and shard and type(shard.adminTips) == "table" then
            shard.adminTips[me .. ":" .. tostring(targetId)] = nil
        end
    end

    notifyUpdated()
    return true, removed
end

function NS.GetLocalTipSummary(now)
    local charDB = NS.EnsureTipDB()
    local t = tonumber(now) or nowTime()
    local todayCopper = 0
    local weekCopper = 0
    local allTimeCopper = 0
    local totalCount = 0
    local viaProfDirCopper = 0
    local viaProfDirCount = 0

    local byKind = {
        craft   = { count = 0, copper = 0 },
        enchant = { count = 0, copper = 0 },
        spike   = { count = 0, copper = 0 },
    }
    local recipeAgg = {}
    local recent = {}

    local tips = charDB.tips or {}
    for i = #tips, 1, -1 do
        local e = tips[i]
        if type(e) == "table" then
            local cop = math.max(0, tonumber(e.tipCopper) or 0)
            local ts = tonumber(e.ts) or 0
            local age = t - ts
            local kind = VALID_KINDS[e.kind] and e.kind or NS.ClassifyTipKind(e.recipe)

            totalCount = totalCount + 1
            allTimeCopper = allTimeCopper + cop
            if age >= 0 and age <= 86400 then
                todayCopper = todayCopper + cop
            end
            if age >= 0 and age <= 604800 then
                weekCopper = weekCopper + cop
            end
            if e.viaProfDir == true then
                viaProfDirCount = viaProfDirCount + 1
                viaProfDirCopper = viaProfDirCopper + cop
            end

            byKind[kind].count = byKind[kind].count + 1
            byKind[kind].copper = byKind[kind].copper + cop

            local rName = (type(e.recipe) == "string" and e.recipe ~= "") and e.recipe or "Crafting Tip"
            local ra = recipeAgg[rName]
            if not ra then
                ra = {
                    recipe = rName,
                    kind = kind,
                    count = 0,
                    totalCopper = 0,
                }
                recipeAgg[rName] = ra
            end
            ra.count = ra.count + 1
            ra.totalCopper = ra.totalCopper + cop

            recent[#recent + 1] = e
        end
    end

    local topRecipes = {}
    for _, ra in pairs(recipeAgg) do
        ra.avgCopper = (ra.count > 0) and math.floor((ra.totalCopper / ra.count) + 0.5) or 0
        topRecipes[#topRecipes + 1] = ra
    end
    table.sort(topRecipes, function(a, b)
        if a.totalCopper ~= b.totalCopper then
            return a.totalCopper > b.totalCopper
        end
        if a.count ~= b.count then
            return a.count > b.count
        end
        return a.recipe < b.recipe
    end)

    return {
        todayCopper = todayCopper,
        weekCopper = weekCopper,
        allTimeCopper = allTimeCopper,
        totalCount = totalCount,
        viaProfDirCopper = viaProfDirCopper,
        viaProfDirCount = viaProfDirCount,
        byKind = byKind,
        topRecipes = topRecipes,
        recent = recent,
    }
end

function NS.GetAdminTipSummary(now)
    if not (NS.IsLocalAdmin and NS.IsLocalAdmin()) then
        return nil, "unauthorized"
    end
    if not NS.GetActiveShard then
        return nil, "db_unavailable"
    end

    local shard = NS.GetActiveShard()
    local adminTips = (type(shard.adminTips) == "table") and shard.adminTips or {}
    local t = tonumber(now) or nowTime()

    local todayCopper = 0
    local weekCopper = 0
    local allTimeCopper = 0
    local totalCount = 0
    local viaProfDirCopper = 0
    local viaProfDirCount = 0

    local byKind = {
        craft   = { count = 0, copper = 0 },
        enchant = { count = 0, copper = 0 },
        spike   = { count = 0, copper = 0 },
    }
    local crafterAgg = {}
    local recipeAgg = {}
    local recent = {}

    for _, e in pairs(adminTips) do
        if type(e) == "table" then
            local cop = math.max(0, tonumber(e.tipCopper) or 0)
            local ts = tonumber(e.ts) or 0
            local age = t - ts
            local kind = VALID_KINDS[e.kind] and e.kind or NS.ClassifyTipKind(e.recipe)

            totalCount = totalCount + 1
            allTimeCopper = allTimeCopper + cop
            if age >= 0 and age <= 86400 then
                todayCopper = todayCopper + cop
            end
            if age >= 0 and age <= 604800 then
                weekCopper = weekCopper + cop
            end
            if e.viaProfDir == true then
                viaProfDirCount = viaProfDirCount + 1
                viaProfDirCopper = viaProfDirCopper + cop
            end

            byKind[kind].count = byKind[kind].count + 1
            byKind[kind].copper = byKind[kind].copper + cop

            local cNorm = tostring(e.crafterNorm or "unknown")
            local cName = (type(e.crafterName) == "string" and e.crafterName ~= "") and e.crafterName
                or ((NS.FormatDisplayName and NS.FormatDisplayName(cNorm)) or cNorm)
            local ca = crafterAgg[cNorm]
            if not ca then
                ca = {
                    crafterNorm = cNorm,
                    name = cName,
                    count = 0,
                    totalCopper = 0,
                }
                crafterAgg[cNorm] = ca
            end
            ca.count = ca.count + 1
            ca.totalCopper = ca.totalCopper + cop

            local rName = (type(e.recipe) == "string" and e.recipe ~= "") and e.recipe or "Crafting Tip"
            local ra = recipeAgg[rName]
            if not ra then
                ra = {
                    recipe = rName,
                    kind = kind,
                    count = 0,
                    totalCopper = 0,
                }
                recipeAgg[rName] = ra
            end
            ra.count = ra.count + 1
            ra.totalCopper = ra.totalCopper + cop

            recent[#recent + 1] = e
        end
    end

    local topCrafters = {}
    local uniqueCrafters = 0
    for _, ca in pairs(crafterAgg) do
        uniqueCrafters = uniqueCrafters + 1
        ca.avgCopper = (ca.count > 0) and math.floor((ca.totalCopper / ca.count) + 0.5) or 0
        topCrafters[#topCrafters + 1] = ca
    end
    table.sort(topCrafters, function(a, b)
        if a.totalCopper ~= b.totalCopper then
            return a.totalCopper > b.totalCopper
        end
        if a.count ~= b.count then
            return a.count > b.count
        end
        return a.name < b.name
    end)

    local topRecipes = {}
    for _, ra in pairs(recipeAgg) do
        ra.avgCopper = (ra.count > 0) and math.floor((ra.totalCopper / ra.count) + 0.5) or 0
        topRecipes[#topRecipes + 1] = ra
    end
    table.sort(topRecipes, function(a, b)
        if a.totalCopper ~= b.totalCopper then
            return a.totalCopper > b.totalCopper
        end
        if a.count ~= b.count then
            return a.count > b.count
        end
        return a.recipe < b.recipe
    end)

    table.sort(recent, function(a, b)
        local ats = tonumber(a.ts) or 0
        local bts = tonumber(b.ts) or 0
        if ats ~= bts then
            return ats > bts
        end
        local aid = tonumber(a.id) or 0
        local bid = tonumber(b.id) or 0
        if aid ~= bid then
            return aid > bid
        end
        return tostring(a.crafterNorm or "") < tostring(b.crafterNorm or "")
    end)

    local viaPct = (allTimeCopper > 0) and math.floor(((viaProfDirCopper / allTimeCopper) * 100) + 0.5) or 0

    return {
        todayCopper = todayCopper,
        weekCopper = weekCopper,
        allTimeCopper = allTimeCopper,
        totalCount = totalCount,
        uniqueCrafters = uniqueCrafters,
        viaProfDirCopper = viaProfDirCopper,
        viaProfDirCount = viaProfDirCount,
        viaProfDirPct = viaPct,
        byKind = byKind,
        topCrafters = topCrafters,
        topRecipes = topRecipes,
        recent = recent,
    }
end

-- ============================================================================
-- Whisper Attribution (CHAT_MSG_WHISPER)
-- ============================================================================

local function findRecipeMentionInText(text)
    if type(text) ~= "string" or trim(text) == "" then
        return nil
    end

    -- 1. Embedded hyperlink
    local linked = extractNameFromLink(text)
    if linked then
        local ok, canon = isKnownCraftOrService(linked)
        if ok then
            return canon
        end
    end

    -- 2. Standard ZT-realm-dir (and legacy ProfDir) whisper template
    local templateMatch = text:match("[Cc]raft%s+(.-)%s*%([Vv]ia%s+[Zz][Tt]%-[Rr]ealm%-[Dd]ir%)")
        or text:match("[Cc]raft%s+(.-)%s*%([Vv]ia%s+[Pp]rof[Dd]ir%)")
    if templateMatch and trim(templateMatch) ~= "" then
        local clean = trim(templateMatch)
        local ok, canon = isKnownCraftOrService(clean)
        if ok then
            return canon
        end
        if clean:lower() ~= "an item" then
            return clean
        end
    end

    -- 3. Match against player's local catalog (prefer longest match)
    local lowerText = text:lower()
    local bestMatch = nil
    local bestLen = 0
    if type(NS.GetLocalCatalog) == "function" then
        local cat = NS.GetLocalCatalog()
        if type(cat) == "table" then
            for rName in pairs(cat) do
                if type(rName) == "string" and #rName >= 4 and #rName > bestLen then
                    if lowerText:find(rName:lower(), 1, true) then
                        bestMatch = rName
                        bestLen = #rName
                    end
                end
            end
        end
    end
    if bestMatch then
        return bestMatch
    end

    -- 4. Fallback scan of full recipe catalog only when whisper mentions ZT-realm-dir/ProfDir or "craft"/"enchant"
    if lowerText:find("(via zt-realm-dir)", 1, true)
        or lowerText:find("(via profdir)", 1, true)
        or lowerText:find("craft", 1, true)
        or lowerText:find("enchant", 1, true)
        or lowerText:find("spike", 1, true)
    then
        if type(NS.BuildCatalogIndex) == "function" then
            NS.BuildCatalogIndex()
        end
        if type(NS.RecipeCatalogList) == "table" then
            for i = 1, #NS.RecipeCatalogList do
                local rec = NS.RecipeCatalogList[i]
                if type(rec) == "table" and type(rec.name) == "string" and #rec.name >= 5 and #rec.name > bestLen then
                    if lowerText:find(rec.name:lower(), 1, true) then
                        bestMatch = rec.name
                        bestLen = #rec.name
                    end
                end
            end
        end
    end
    return bestMatch
end

function NS.OnIncomingWhisper(msg, sender)
    if type(msg) ~= "string" or type(sender) ~= "string" then
        return false
    end
    local normSender = NS.NormalizeName and NS.NormalizeName(sender)
    if not normSender then
        return false
    end
    local now = nowTime()
    pruneRuntimeCaches(now)

    local lowerMsg = msg:lower()
    local hasViaProfDir = (lowerMsg:find("(via zt-realm-dir)", 1, true) ~= nil)
        or (lowerMsg:find("(via profdir)", 1, true) ~= nil)
    local recipe = findRecipeMentionInText(msg)

    if hasViaProfDir or recipe then
        local existing = recentWhisperCustomers[normSender]
        recentWhisperCustomers[normSender] = {
            recipe = recipe or (existing and existing.recipe) or nil,
            viaProfDir = hasViaProfDir or (existing and existing.viaProfDir == true) or false,
            ts = now,
        }
        recentCraftPartners[normSender] = {
            recipe = recentWhisperCustomers[normSender].recipe,
            viaProfDir = recentWhisperCustomers[normSender].viaProfDir,
            ts = now,
        }
        return true
    end
    return false
end

-- ============================================================================
-- Trade Window & Spellcast Tracking
-- ============================================================================

local function getTradePartnerName()
    local name, realm
    if type(UnitName) == "function" then
        local ok, n, r = pcall(UnitName, "NPC")
        if ok and type(n) == "string" and trim(n) ~= "" then
            name, realm = n, r
        end
    end
    if (not name or name == "") and type(TradeFrameRecipientNameText) == "table"
        and type(TradeFrameRecipientNameText.GetText) == "function"
    then
        local ok, txt = pcall(TradeFrameRecipientNameText.GetText, TradeFrameRecipientNameText)
        if ok and type(txt) == "string" and trim(txt) ~= "" then
            name = trim(txt)
        end
    end
    if not name or name == "" then
        return nil, nil
    end
    if realm and realm ~= "" then
        local full = name .. "-" .. realm
        return name, (NS.NormalizeName and NS.NormalizeName(full)) or full:lower()
    end
    return name, (NS.NormalizeName and NS.NormalizeName(name)) or name:lower()
end

local function snapshotTradeState(trade)
    if type(trade) ~= "table" then
        return
    end
    if not trade.partnerNorm then
        local pName, pNorm = getTradePartnerName()
        if pNorm then
            trade.partner = pName
            trade.partnerNorm = pNorm
        end
    end

    if type(GetPlayerTradeMoney) == "function" then
        local ok, val = pcall(GetPlayerTradeMoney)
        if ok and type(val) == "number" then
            trade.myGold = math.max(0, math.floor(val))
        end
    end
    if type(GetTargetTradeMoney) == "function" then
        local ok, val = pcall(GetTargetTradeMoney)
        if ok and type(val) == "number" then
            trade.targetGold = math.max(0, math.floor(val))
        end
    end

    -- Player's slots 1..6 (items handed over by crafter)
    trade.myItems = {}
    if type(GetTradePlayerItemInfo) == "function" then
        for slot = 1, 6 do
            local ok, name, _, qty = pcall(GetTradePlayerItemInfo, slot)
            local link = nil
            if type(GetTradePlayerItemLink) == "function" then
                local okL, l = pcall(GetTradePlayerItemLink, slot)
                if okL and type(l) == "string" then
                    link = l
                end
            end
            if ok and type(name) == "string" and trim(name) ~= "" then
                trade.myItems[slot] = {
                    name = trim(name),
                    link = link,
                    qty = tonumber(qty) or 1,
                }
            elseif link then
                local extracted = extractNameFromLink(link)
                if extracted then
                    trade.myItems[slot] = {
                        name = extracted,
                        link = link,
                        qty = tonumber(qty) or 1,
                    }
                end
            end
        end
    end

    -- Partner's slots 1..6 (mats or items given by customer)
    trade.targetItems = {}
    if type(GetTradeTargetItemInfo) == "function" then
        for slot = 1, 6 do
            local ok, name, _, qty = pcall(GetTradeTargetItemInfo, slot)
            local link = nil
            if type(GetTradeTargetItemLink) == "function" then
                local okL, l = pcall(GetTradeTargetItemLink, slot)
                if okL and type(l) == "string" then
                    link = l
                end
            end
            if ok and type(name) == "string" and trim(name) ~= "" then
                trade.targetItems[slot] = {
                    name = trim(name),
                    link = link,
                    qty = tonumber(qty) or 1,
                }
            elseif link then
                local extracted = extractNameFromLink(link)
                if extracted then
                    trade.targetItems[slot] = {
                        name = extracted,
                        link = link,
                        qty = tonumber(qty) or 1,
                    }
                end
            end
        end

        -- Slot 7 (TRADE_ENCHANT_SLOT): Enchants & Spikes/Chains/Counterweights/Spurs/Armor Kits
        local ok7, name7, _, _, _, _, ench7 = pcall(GetTradeTargetItemInfo, TRADE_ENCHANT_SLOT)
        local link7 = nil
        if type(GetTradeTargetItemLink) == "function" then
            local okL7, l7 = pcall(GetTradeTargetItemLink, TRADE_ENCHANT_SLOT)
            if okL7 and type(l7) == "string" then
                link7 = l7
            end
        end
        if ok7 and type(name7) == "string" and trim(name7) ~= "" then
            local cleanName7 = trim(name7)
            local cleanEnch7 = (type(ench7) == "string") and trim(ench7) or ""
            if trade.slot7Item ~= cleanName7 then
                trade.slot7Item = cleanName7
                trade.slot7Link = link7
                trade.slot7InitialEnchant = cleanEnch7
            end
            trade.slot7CurrentEnchant = cleanEnch7
        else
            trade.slot7Item = nil
            trade.slot7Link = nil
            trade.slot7InitialEnchant = nil
            trade.slot7CurrentEnchant = nil
        end
    end
end

local function findHandedCraftedItem(myItems, now)
    if type(myItems) ~= "table" then
        return nil, nil
    end
    -- Prefer items recently crafted by this character
    for slot = 1, 6 do
        local item = myItems[slot]
        if type(item) == "table" and type(item.name) == "string" and item.name ~= "" then
            if hasRecentCraftForName(item.name, now) then
                return item.name, NS.ClassifyTipKind(item.name)
            end
        end
    end
    -- Next check local catalog / WoW: Forever catalog / spike keywords
    for slot = 1, 6 do
        local item = myItems[slot]
        if type(item) == "table" and type(item.name) == "string" and item.name ~= "" then
            local ok, canon = isKnownCraftOrService(item.name)
            if ok then
                return canon or item.name, NS.ClassifyTipKind(canon or item.name)
            end
        end
    end
    return nil, nil
end

local function countTableEntries(tbl)
    if type(tbl) ~= "table" then
        return 0
    end
    local n = 0
    for _ in pairs(tbl) do
        n = n + 1
    end
    return n
end

local function commitCompletedTrade(trade)
    if type(trade) ~= "table" or trade.completed then
        return false
    end
    trade.completed = true

    local now = nowTime()
    pruneRuntimeCaches(now)

    local partnerNorm = trade.partnerNorm
    local partnerDisplay = trade.partner or (partnerNorm and NS.FormatDisplayName and NS.FormatDisplayName(partnerNorm)) or ""
    local whisperInfo = partnerNorm and recentWhisperCustomers[partnerNorm] or nil
    local viaProfDir = (whisperInfo and whisperInfo.viaProfDir == true) or false

    local myGold = tonumber(trade.myGold) or 0
    local targetGold = tonumber(trade.targetGold) or 0
    local hasTargetItems = (countTableEntries(trade.targetItems) > 0)

    -- Signal 1: Slot 7 enchant or spike/chain/kit applied during trade
    local slot7Recipe = nil
    local slot7Kind = nil
    if type(trade.appliedSpell) == "string" and trade.appliedSpell ~= "" then
        slot7Recipe = trade.appliedSpell
        slot7Kind = trade.appliedKind or NS.ClassifyTipKind(slot7Recipe)
    elseif type(trade.slot7CurrentEnchant) == "string" and trade.slot7CurrentEnchant ~= ""
        and trade.slot7CurrentEnchant ~= (trade.slot7InitialEnchant or "")
    then
        slot7Recipe = trade.slot7CurrentEnchant
        slot7Kind = NS.ClassifyTipKind(slot7Recipe)
    end

    if slot7Recipe then
        if partnerNorm then
            partnerSessions[partnerNorm] = nil
        end
        if targetGold > 0 and myGold == 0 then
            NS.RecordTip({
                ts = now,
                kind = slot7Kind,
                recipe = slot7Recipe,
                customer = partnerDisplay,
                tipCopper = targetGold,
                viaProfDir = viaProfDir,
                source = "trade",
                alreadyCountedCreation = false,
            })
            if partnerNorm then
                recentWhisperCustomers[partnerNorm] = nil
            end
            return true
        elseif targetGold == 0 and myGold == 0 then
            -- Zero-tip / free enchant or spike applied in trade: still track creation!
            NS.RecordCraftedItem(slot7Recipe, slot7Kind, now, "trade")
            if partnerNorm then
                recentCraftPartners[partnerNorm] = {
                    recipe = slot7Recipe,
                    viaProfDir = viaProfDir,
                    ts = now,
                }
            end
            return true
        end
        return false
    end

    -- Signal 2: Crafted item handed over in slots 1..6
    local handedRecipe, handedKind = findHandedCraftedItem(trade.myItems, now)
    if handedRecipe then
        local alreadyCounted = consumeRecentCraft(handedRecipe, now)
        local session = partnerNorm and partnerSessions[partnerNorm] or nil
        if partnerNorm then
            partnerSessions[partnerNorm] = nil
        end

        if targetGold > 0 and myGold == 0 then
            -- Case A (Tip on delivery after Trade 1 mats) or Case C (Direct single trade)
            local combinedVia = viaProfDir or (session and session.viaProfDir == true) or false
            NS.RecordTip({
                ts = now,
                kind = handedKind,
                recipe = handedRecipe,
                customer = partnerDisplay,
                tipCopper = targetGold,
                viaProfDir = combinedVia,
                source = "trade",
                alreadyCountedCreation = alreadyCounted,
            })
            if partnerNorm then
                recentWhisperCustomers[partnerNorm] = nil
            end
            return true
        elseif targetGold == 0 and myGold == 0 and session and (tonumber(session.upfrontTipCopper) or 0) > 0 then
            -- Case B (Tip upfront in Trade 1 -> crafted item delivered in Trade 2)
            local combinedVia = viaProfDir or (session.viaProfDir == true)
            NS.RecordTip({
                ts = now,
                kind = handedKind,
                recipe = handedRecipe,
                customer = partnerDisplay,
                tipCopper = session.upfrontTipCopper,
                viaProfDir = combinedVia,
                source = "trade",
                alreadyCountedCreation = alreadyCounted,
            })
            if partnerNorm then
                recentWhisperCustomers[partnerNorm] = nil
            end
            return true
        elseif targetGold == 0 and myGold == 0 then
            -- Free delivery of crafted item (no tip)
            if not alreadyCounted then
                NS.RecordCraftedItem(handedRecipe, handedKind, now, "trade")
            end
            if partnerNorm then
                recentCraftPartners[partnerNorm] = {
                    recipe = handedRecipe,
                    viaProfDir = viaProfDir,
                    ts = now,
                }
            end
            return true
        end
        return false
    end

    -- Trade 1 of a 2-trade session: customer handed over mats (with optional upfront tip)
    if hasTargetItems and myGold == 0 and partnerNorm then
        partnerSessions[partnerNorm] = {
            upfrontTipCopper = (targetGold > 0) and targetGold or 0,
            receivedMats = true,
            viaProfDir = viaProfDir,
            whisperRecipe = whisperInfo and whisperInfo.recipe or nil,
            ts = now,
        }
        return true
    end

    -- Signal 3: No items/mats exchanged, positive tip received, AND partner whispered (via ProfDir) or known recipe within 15m
    if (not hasTargetItems) and targetGold > 0 and myGold == 0 and whisperInfo then
        local recName = whisperInfo.recipe or "Crafting Tip"
        NS.RecordTip({
            ts = now,
            kind = NS.ClassifyTipKind(recName),
            recipe = recName,
            customer = partnerDisplay,
            tipCopper = targetGold,
            viaProfDir = viaProfDir,
            source = "trade",
            alreadyCountedCreation = false,
        })
        if partnerNorm then
            recentWhisperCustomers[partnerNorm] = nil
        end
        return true
    end

    -- STRICT FALSE-POSITIVE GUARD: plain gold trade with no verified crafting signal is ignored!
    return false
end

local function resolveSpellCastArgs(...)
    local unit, a2, a3, a4, a5 = ...
    if unit ~= "player" then
        return nil, nil
    end

    local spellName = nil
    local spellID = nil

    -- Modern signature: (unit, castGUID, spellID)
    if type(a3) == "number" and a3 > 0 then
        spellID = a3
    elseif type(a5) == "number" and a5 > 0 then
        spellID = a5
    end

    if type(a2) == "string" and a2 ~= "" and not a2:match("^Cast%-") then
        spellName = trim(a2)
    end

    if (not spellName or spellName == "") and spellID then
        if type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function" then
            local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
            if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
                spellName = trim(info.name)
            end
        end
        if (not spellName or spellName == "") and type(GetSpellInfo) == "function" then
            local ok, n = pcall(GetSpellInfo, spellID)
            if ok and type(n) == "string" and n ~= "" then
                spellName = trim(n)
            end
        end
        if (not spellName or spellName == "") then
            local idx = getSpellIdCatalogIndex()
            if idx[spellID] and idx[spellID].name then
                spellName = idx[spellID].name
            end
        end
    end

    return spellName, spellID
end

-- ============================================================================
-- Mail / CoD Tip Tracking (NS.RecordMailTip + TakeInboxMoney hook)
-- ============================================================================

local function isAuctionHouseMail(sender, subject)
    local sLower = trim(tostring(sender or "")):lower()
    if sLower == "auction house" or sLower:find("auction house", 1, true) then
        return true
    end
    local subLower = trim(tostring(subject or "")):lower()
    if subLower:sub(1, 8) == "auction " then
        return true
    end
    return false
end

local function extractRecipeFromMailSubject(subject)
    local sub = trim(tostring(subject or ""))
    if sub == "" then
        return nil
    end
    local stripped = sub:gsub("^[Cc][Oo][Dd]%s+[Pp]ayment:%s*", "")
    stripped = stripped:gsub("^[Cc][Oo][Dd]:%s*", "")
    stripped = trim(stripped)
    if stripped ~= "" then
        local ok, canon = isKnownCraftOrService(stripped)
        if ok then
            return canon or stripped
        end
        local mentioned = findRecipeMentionInText(stripped)
        if mentioned then
            return mentioned
        end
        return stripped
    end
    return nil
end

function NS.RecordMailTip(arg1, subject, moneyCopper, isCOD, now)
    local senderName = nil
    local mailSubject = nil
    local copper = 0
    local codFlag = false
    local explicitRecipe = nil
    local explicitVia = nil
    local t = tonumber(now) or nowTime()

    if type(arg1) == "number" then
        if type(GetInboxHeaderInfo) ~= "function" then
            return nil, "no_inbox_api"
        end
        local ok, _, _, s, sub, money, codAmt = pcall(GetInboxHeaderInfo, arg1)
        if not ok then
            return nil, "inbox_read_failed"
        end
        senderName = s
        mailSubject = sub
        copper = math.floor(tonumber(money) or 0)
        local subL = tostring(sub or ""):lower()
        codFlag = (tonumber(codAmt) or 0) > 0
            or (subL:find("cod payment", 1, true) ~= nil)
            or (subL:sub(1, 4) == "cod:")
    elseif type(arg1) == "table" then
        senderName = arg1.sender or arg1.customer
        mailSubject = arg1.subject
        copper = math.floor(tonumber(arg1.money or arg1.tipCopper) or 0)
        codFlag = (arg1.isCOD == true)
        explicitRecipe = arg1.recipe
        explicitVia = arg1.viaProfDir
        t = tonumber(arg1.ts) or t
    elseif type(arg1) == "string" then
        senderName = arg1
        mailSubject = subject
        copper = math.floor(tonumber(moneyCopper) or 0)
        codFlag = (isCOD == true)
    else
        return nil, "invalid_args"
    end

    if copper <= 0 then
        return nil, "no_money"
    end
    if isAuctionHouseMail(senderName, mailSubject) then
        return nil, "auction_house_ignored"
    end

    pruneRuntimeCaches(t)
    local senderNorm = (type(senderName) == "string" and senderName ~= "" and NS.NormalizeName)
        and NS.NormalizeName(senderName) or nil
    local partnerInfo = senderNorm and (recentWhisperCustomers[senderNorm] or recentCraftPartners[senderNorm]) or nil

    local subLower = tostring(mailSubject or ""):lower()
    if (not codFlag) and (subLower:find("cod payment", 1, true) or subLower:sub(1, 4) == "cod:") then
        codFlag = true
    end

    if (not codFlag) and (not partnerInfo) and (not explicitRecipe) then
        return nil, "unverified_mail"
    end

    local recipeName = explicitRecipe
        or extractRecipeFromMailSubject(mailSubject)
        or (partnerInfo and partnerInfo.recipe)
        or "Mailed Craft Tip"

    local viaProfDir = (explicitVia == true) or (partnerInfo and partnerInfo.viaProfDir == true) or false
    local alreadyCounted = consumeRecentCraft(recipeName, t)

    return NS.RecordTip({
        ts = t,
        kind = NS.ClassifyTipKind(recipeName),
        recipe = recipeName,
        customer = senderName or "",
        tipCopper = copper,
        viaProfDir = viaProfDir,
        source = "mail",
        alreadyCountedCreation = alreadyCounted,
    })
end

function NS.OnTakeInboxMoney(index)
    if type(index) ~= "number" then
        return nil
    end
    return NS.RecordMailTip(index)
end

function NS.InstallMailHook()
    if mailHookInstalled then
        return true
    end
    if type(hooksecurefunc) == "function" and type(TakeInboxMoney) == "function" then
        local ok = pcall(hooksecurefunc, "TakeInboxMoney", function(index)
            NS.OnTakeInboxMoney(index)
        end)
        if ok then
            mailHookInstalled = true
            return true
        end
    elseif type(TakeInboxMoney) == "function" then
        local orig = TakeInboxMoney
        TakeInboxMoney = function(index, ...)
            NS.OnTakeInboxMoney(index)
            return orig(index, ...)
        end
        mailHookInstalled = true
        return true
    end
    return false
end

-- ============================================================================
-- Dedicated Event Frame (NS.TipEventFrame, pcall-guarded)
-- ============================================================================

local function safeRegisterEvent(frame, eventName)
    if frame and type(frame.RegisterEvent) == "function" then
        pcall(frame.RegisterEvent, frame, eventName)
    end
end

local tipFrame = CreateFrame("Frame")
local TIP_EVENTS = {
    "TRADE_SHOW",
    "TRADE_MONEY_CHANGED",
    "TRADE_PLAYER_ITEM_CHANGED",
    "TRADE_TARGET_ITEM_CHANGED",
    "TRADE_ACCEPT_UPDATE",
    "TRADE_CLOSED",
    "UI_INFO_MESSAGE",
    "UNIT_SPELLCAST_SUCCEEDED",
    "CHAT_MSG_WHISPER",
    "MAIL_SHOW",
    "MAIL_INBOX_UPDATE",
}
for i = 1, #TIP_EVENTS do
    safeRegisterEvent(tipFrame, TIP_EVENTS[i])
end

tipFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "TRADE_SHOW" then
        local pName, pNorm = getTradePartnerName()
        activeTrade = {
            partner = pName,
            partnerNorm = pNorm,
            startedAt = nowTime(),
            myGold = 0,
            targetGold = 0,
            myItems = {},
            targetItems = {},
            slot7Item = nil,
            slot7Link = nil,
            slot7InitialEnchant = nil,
            slot7CurrentEnchant = nil,
            appliedSpell = nil,
            appliedKind = nil,
            playerAccepted = false,
            targetAccepted = false,
            completed = false,
        }
        snapshotTradeState(activeTrade)
    elseif event == "TRADE_MONEY_CHANGED"
        or event == "TRADE_PLAYER_ITEM_CHANGED"
        or event == "TRADE_TARGET_ITEM_CHANGED"
    then
        if activeTrade then
            snapshotTradeState(activeTrade)
        end
    elseif event == "TRADE_ACCEPT_UPDATE" then
        local pAcc, tAcc = ...
        if activeTrade then
            activeTrade.playerAccepted = (pAcc == 1 or pAcc == true)
            activeTrade.targetAccepted = (tAcc == 1 or tAcc == true)
            snapshotTradeState(activeTrade)
        end
    elseif event == "TRADE_CLOSED" then
        if activeTrade then
            if not activeTrade.completed then
                activeTrade.closedAt = nowTime()
                lastClosedTrade = activeTrade
            end
            activeTrade = nil
        end
    elseif event == "UI_INFO_MESSAGE" then
        local a1, a2 = ...
        local msg = (type(a2) == "string") and a2 or ((type(a1) == "string") and a1 or "")
        local completeStr = (type(ERR_TRADE_COMPLETE) == "string" and ERR_TRADE_COMPLETE ~= "")
            and ERR_TRADE_COMPLETE or "Trade complete."
        if msg == completeStr or msg == "Trade complete." then
            local targetTrade = activeTrade
            if (not targetTrade) and lastClosedTrade then
                local closedAge = nowTime() - (tonumber(lastClosedTrade.closedAt) or 0)
                if closedAge <= CLOSED_TRADE_GRACE then
                    targetTrade = lastClosedTrade
                end
            end
            if targetTrade then
                commitCompletedTrade(targetTrade)
                if targetTrade == lastClosedTrade then
                    lastClosedTrade = nil
                end
            end
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local spellName, spellID = resolveSpellCastArgs(...)
        if spellName or spellID then
            local okKnown, canonName = isKnownCraftOrService(spellName, spellID)
            if okKnown and canonName then
                local kind = NS.ClassifyTipKind(canonName)
                if activeTrade and (kind == "enchant" or kind == "spike" or activeTrade.slot7Item ~= nil) then
                    activeTrade.appliedSpell = canonName
                    activeTrade.appliedKind = kind
                else
                    NS.RecordCraftedItem(canonName, kind, nowTime(), "spellcast")
                end
            end
        end
    elseif event == "CHAT_MSG_WHISPER" then
        local msg, sender = ...
        NS.OnIncomingWhisper(msg, sender)
    elseif event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" then
        NS.InstallMailHook()
    end
end)

NS.InstallMailHook()
NS.TipEventFrame = tipFrame

return NS
