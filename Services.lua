local _, NS = ...
if type(NS) ~= "table" then NS = {} end

local trim, nowTime, MAX_PACKET_LEN = NS.Trim, NS.Now, NS.MAX_PACKET_LEN or 200

-- Lucide Sky-Blue & Gold 64x64 RGBA TGA Icons & Curated 1-Click Service Presets
local ICON_BASE = NS.LUCIDE_ICON_BASE or "Interface\\AddOns\\zt-yellow-pages\\Media\\Icons\\"
NS.SERVICE_ICONS = {
    All = ICON_BASE .. "layout-grid",
    ["Dungeons & Raids"] = ICON_BASE .. "castle",
    ["Travel & Water"] = ICON_BASE .. "compass",
    ["Keys & Lockpicking"] = ICON_BASE .. "key-round",
    Cooldowns = ICON_BASE .. "hourglass",
    ["Quests & Escorts"] = ICON_BASE .. "scroll-text",
}
NS.SERVICE_ROLE_COLORS = { All = "94a3b8", Tank = "38bdf8", Healer = "22c55e", DPS = "f59e0b" }

local ROLE_TO_CODE = { All = "A", Tank = "T", Healer = "H", DPS = "D" }
local CODE_TO_ROLE = { A = "All", T = "Tank", H = "Healer", D = "DPS" }

NS.SERVICE_PRESETS = {
    ["Dungeons & Raids"] = { "Tank for Hire", "Healer for Hire", "DPS for Hire", "DM North Library/Tribute", "Raid Fill (MC/BWL/Ony/ZG)", "Dungeon Boost / Carry" },
    ["Travel & Water"] = { "Portal: Orgrimmar / Stormwind", "Portal: Ironforge / Undercity", "Summon: DM North / BRM", "Summon: Booty Bay / Silithus", "Conjured Crystal Water (55)", "Water 55 + Food Bundle" },
    ["Keys & Lockpicking"] = { "UBRS Key (Seal of Ascension)", "Scholomance Skeleton Key", "ZF Mallet", "DM North / Crescent Key", "BRD Shadowforge / Mara Scepter", "Lockpicking 300 (Boxes & Doors)" },
    Cooldowns = { "Arcanite Bar Transmute CD", "Mooncloth CD", "Salt Shaker / Deeprock Salt CD" },
    ["Quests & Escorts"] = { "Warlock Dreadsteed Ritual", "Paladin Charger Ritual", "Onyxia / BWL Attunement", "Elite Quest Help", "Hardcore Safe Escort", "PvP Zone Bodyguard" },
}

NS.SERVICE_CATEGORY_OPTIONS = {
    ["Dungeons & Raids"] = {
        optionKind = "role",
        optionLabel = "Role:",
        options = { "All", "Tank", "Healer", "DPS" },
        placeholder = "e.g. Full T2 Prot, fast Strat Live / Scholo",
        titlePlaceholder = "e.g. Tank for Hire, DM North Library/Tribute",
    },
    ["Travel & Water"] = {
        optionKind = "tag",
        optionLabel = "Type:",
        options = { "All", "Portal", "Summon", "Water" },
        placeholder = "e.g. 3/3 clickers at DMN, or Org bank",
        titlePlaceholder = "e.g. Portal: Orgrimmar, Summon: DMN, Water (55)",
    },
    ["Keys & Lockpicking"] = {
        optionKind = "tag",
        optionLabel = "Type:",
        options = { "All", "Key", "Lockpicking" },
        placeholder = "e.g. At UBRS door, or Org bank LP 300",
        titlePlaceholder = "e.g. UBRS Key, Scholo Key, Lockpicking 300",
    },
    Cooldowns = {
        optionKind = "tag",
        optionLabel = "Ready:",
        options = { "Ready Now", "Scheduled" },
        placeholder = "e.g. Your mats, ready now in Org",
        titlePlaceholder = "e.g. Arcanite Bar Transmute CD, Mooncloth CD",
    },
    ["Quests & Escorts"] = {
        optionKind = "role",
        optionLabel = "Role:",
        options = { "All", "Tank", "Healer", "DPS" },
        placeholder = "e.g. 60 Prot/Healer, safe HC clear",
        titlePlaceholder = "e.g. Dreadsteed Ritual, Elite Quest, HC Escort",
    },
}

local svcInsertSeq = 0
local function nextSeq()
    svcInsertSeq = svcInsertSeq + 1
    return svcInsertSeq
end

local function sanitizeField(val, maxLen)
    local s = trim(tostring(val or "")):gsub("[|~^;\r\n]", " "):gsub("%s+", " ")
    return (maxLen and #s > maxLen) and trim(s:sub(1, maxLen)) or s
end

local function notifyUpdated(shard)
    if shard and NS.TouchShardData then NS.TouchShardData(shard) end
    if NS.OnDataUpdated then NS.OnDataUpdated() end
end

local function hasAnyItems(tbl)
    if type(tbl) ~= "table" then return false end
    for _, v in pairs(tbl) do if type(v) == "table" then return true end end
    return false
end

local function splitFields(str, sep)
    local out, pos = {}, 1
    while true do
        local idx = str:find(sep, pos, true)
        if not idx then out[#out + 1] = str:sub(pos); break end
        out[#out + 1] = str:sub(pos, idx - 1); pos = idx + #sep
    end
    return out
end

function NS.GetServicePresets(category)
    local norm = NS.NormalizeServiceCategory(category)
    return (norm and NS.SERVICE_PRESETS[norm]) or {}
end

function NS.GetServiceCategoryOptions(category)
    local norm = NS.NormalizeServiceCategory(category)
    return (norm and NS.SERVICE_CATEGORY_OPTIONS[norm]) or NS.SERVICE_CATEGORY_OPTIONS["Dungeons & Raids"]
end

function NS.InferServiceTagFromTitle(category, title)
    local norm = NS.NormalizeServiceCategory(category)
    local opts = NS.GetServiceCategoryOptions(norm)
    if opts.optionKind ~= "tag" then return nil end
    local l = trim(tostring(title or "")):lower()
    if norm == "Travel & Water" then
        if l:find("portal", 1, true) then return "Portal" end
        if l:find("summon", 1, true) then return "Summon" end
        if l:find("water", 1, true) then return "Water" end
        return "All"
    elseif norm == "Keys & Lockpicking" then
        if l:find("lockpick", 1, true) then return "Lockpicking" end
        if l:find("key", 1, true) or l:find("mallet", 1, true) or l:find("seal", 1, true) or l:find("scepter", 1, true) then return "Key" end
        return "All"
    elseif norm == "Cooldowns" then
        return "Ready Now"
    end
    return opts.options and opts.options[1] or "All"
end

function NS.EnforceProviderServiceLimit(shard, normProvider, now)
    if type(shard) ~= "table" or type(shard.services) ~= "table" or type(normProvider) ~= "string" or normProvider == "" then return 0 end
    local rec = shard.services[normProvider]
    if type(rec) ~= "table" or type(rec.items) ~= "table" then return 0 end

    local limit = (type(NS.GetPlayerServiceLimit) == "function" and NS.GetPlayerServiceLimit(normProvider, now))
        or (NS.DEFAULT_MAX_SERVICE_LISTINGS or 1)
    limit = math.max(1, math.floor(tonumber(limit) or 1))

    local list = {}
    for k, it in pairs(rec.items) do
        if type(it) == "table" then
            list[#list + 1] = { key = k, item = it, updatedAt = tonumber(it.updatedAt) or 0, seq = tonumber(it._seq) or 0, id = tostring(it.id or k) }
        end
    end
    if #list <= limit then return 0 end

    table.sort(list, function(a, b)
        if a.updatedAt ~= b.updatedAt then return a.updatedAt > b.updatedAt end
        if a.seq ~= b.seq then return a.seq > b.seq end
        return a.id < b.id
    end)

    local pruned = 0
    for i = limit + 1, #list do
        rec.items[list[i].key] = nil
        pruned = pruned + 1
    end
    if not hasAnyItems(rec.items) then shard.services[normProvider] = nil end
    return pruned
end

function NS.EnforceAllServiceLimits(shard, now)
    local s = type(shard) == "table" and shard or NS.EnsureServicesDB()
    if type(s) ~= "table" or type(s.services) ~= "table" then return 0 end
    local totalPruned, keys = 0, {}
    for provNorm in pairs(s.services) do keys[#keys + 1] = provNorm end
    for i = 1, #keys do
        totalPruned = totalPruned + NS.EnforceProviderServiceLimit(s, keys[i], now)
    end
    if totalPruned > 0 and NS.TouchShardData then NS.TouchShardData(s) end
    return totalPruned
end

function NS.InferServiceRoleFromTitle(title)
    local l = trim(tostring(title or "")):lower()
    if l:find("tank", 1, true) then return "Tank" end
    if l:find("healer", 1, true) or l:find("heal", 1, true) then return "Healer" end
    return l:find("dps", 1, true) and "DPS" or "All"
end

function NS.MakeServiceId(category, title)
    local normCat, cleanTitle = NS.NormalizeServiceCategory(category), sanitizeField(title, 64)
    return (normCat and cleanTitle ~= "") and (normCat:lower() .. ":" .. cleanTitle:lower()) or nil
end

-- Persistence & Local Character Hydration
function NS.EnsureServicesDB(shardKey)
    if NS.EnsureDB then NS.EnsureDB() end
    local shard = NS.GetActiveShard and NS.GetActiveShard(shardKey) or { services = {} }
    if type(shard.services) ~= "table" then shard.services = {} end
    local charDB = NS.EnsureCharDB and NS.EnsureCharDB() or (type(ZTYellowPagesCharDB) == "table" and ZTYellowPagesCharDB or {})
    ZTYellowPagesCharDB = charDB
    if type(charDB.myServices) ~= "table" then charDB.myServices = {} end
    return shard, charDB
end

function NS.HydrateLocalServicesToShard()
    local shard, charDB = NS.EnsureServicesDB()
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    if not me then return 0 end

    local items, count = {}, 0
    for rawKey, svc in pairs(charDB.myServices) do
        if type(svc) == "table" then
            local normCat, cleanTitle = NS.NormalizeServiceCategory(svc.category), sanitizeField(svc.title, 64)
            if normCat and cleanTitle ~= "" then
                local id = NS.MakeServiceId(normCat, cleanTitle)
                local entry = {
                    id = id, category = normCat, title = cleanTitle, role = NS.NormalizeServiceRole(svc.role),
                    fee = sanitizeField(svc.fee, 24), note = sanitizeField(svc.note, 80), updatedAt = tonumber(svc.updatedAt) or nowTime(),
                    _seq = tonumber(svc._seq) or nextSeq(),
                }
                items[id] = entry
                if rawKey ~= id then charDB.myServices[rawKey] = nil; charDB.myServices[id] = entry end
                count = count + 1
            end
        end
    end

    if count > 0 then
        local mapID, x, y = 0, 0, 0
        if NS.GetPlayerLocation then mapID, x, y = NS.GetPlayerLocation() end
        local ex = shard.services[me]
        shard.services[me] = {
            name = me, zoneID = mapID, x = x, y = y, zoneName = type(ex) == "table" and ex.zoneName or nil,
            lastSeen = nowTime(), online = true, items = items,
        }
        NS.EnforceProviderServiceLimit(shard, me, nowTime())
        count = 0
        local curRec = shard.services[me]
        if type(curRec) == "table" and type(curRec.items) == "table" then
            for _, v in pairs(curRec.items) do if type(v) == "table" then count = count + 1 end end
        end
    else
        shard.services[me] = nil
    end

    if NS.TouchShardData then NS.TouchShardData(shard) end
    return count
end

function NS.GetMyServices()
    local _, charDB = NS.EnsureServicesDB()
    local list = {}
    for _, svc in pairs(charDB.myServices) do
        if type(svc) == "table" and type(svc.title) == "string" and svc.title ~= "" then list[#list + 1] = svc end
    end
    table.sort(list, function(a, b)
        if a.category ~= b.category then return tostring(a.category or "") < tostring(b.category or "") end
        return tostring(a.title or "") < tostring(b.title or "")
    end)
    return list
end

-- Compact P2P Wire Codec (SVC: & SVCD:, strictly <= 200 bytes)
function NS.BuildServicePacket(providerNorm, lastSeen, item)
    if type(providerNorm) ~= "string" or type(item) ~= "table" then return nil end
    local normProv = ((NS.NormalizeName and NS.NormalizeName(providerNorm)) or trim(providerNorm):lower()):gsub("[|\r\n]", "")
    local catIdx = NS.GetServiceCategoryIndex(item.category)
    local title = sanitizeField(item.title, 64)
    if normProv == "" or not catIdx or title == "" then return nil end

    local roleCode = ROLE_TO_CODE[NS.NormalizeServiceRole(item.role)] or "A"
    local ts = math.max(0, math.floor(tonumber(lastSeen) or nowTime()))
    local fee, note = sanitizeField(item.fee, 24), sanitizeField(item.note, 80)
    local prefix = string.format("SVC:%s|%d|%d~%s~", normProv, ts, catIdx, roleCode)
    local budget = MAX_PACKET_LEN - #prefix - 2
    if budget < 4 then return nil end

    if (#title + #fee + #note) > budget then
        local rem = math.max(0, budget - #title - #fee)
        note = rem > 0 and trim(note:sub(1, rem)) or ""
    end
    if (#title + #fee + #note) > budget then
        local rem = math.max(0, budget - #title)
        fee = rem > 0 and trim(fee:sub(1, rem)) or ""
    end
    if (#title + #fee + #note) > budget then title = trim(title:sub(1, math.max(1, budget))) end
    if title == "" then return nil end

    local pkt = prefix .. title .. "~" .. fee .. "~" .. note
    return #pkt <= MAX_PACKET_LEN and pkt or pkt:sub(1, MAX_PACKET_LEN)
end

function NS.BuildServiceDeletePacket(providerNorm, serviceId)
    if type(providerNorm) ~= "string" or type(serviceId) ~= "string" then return nil end
    local normProv = ((NS.NormalizeName and NS.NormalizeName(providerNorm)) or trim(providerNorm):lower()):gsub("[|\r\n]", "")
    local cleanId = trim(serviceId):gsub("[|\r\n]", "")
    if normProv == "" or cleanId == "" then return nil end
    local prefix = "SVCD:" .. normProv .. "|"
    local avail = MAX_PACKET_LEN - #prefix
    if avail < 1 then return nil end
    return prefix .. (#cleanId > avail and cleanId:sub(1, avail) or cleanId)
end

-- Local CRUD (Add / Remove My Service + Broadcast)
function NS.AddMyService(category, title, role, fee, note)
    local shard, charDB = NS.EnsureServicesDB()
    local normCat, cleanTitle = NS.NormalizeServiceCategory(category), sanitizeField(title, 64)
    if not normCat then return false, "Invalid service category." end
    if cleanTitle == "" then return false, "Service title is required." end

    local id, now = NS.MakeServiceId(normCat, cleanTitle), nowTime()
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    if charDB.myServices[id] == nil then
        local currentCount = 0
        for _, svc in pairs(charDB.myServices) do
            if type(svc) == "table" and type(svc.title) == "string" and svc.title ~= "" then
                currentCount = currentCount + 1
            end
        end
        local limit = (me and type(NS.GetPlayerServiceLimit) == "function" and NS.GetPlayerServiceLimit(me, now))
            or (NS.DEFAULT_MAX_SERVICE_LISTINGS or 1)
        if currentCount >= limit then
            local adminKey = type(NS.GetPrimaryShardAdmin) == "function" and NS.GetPrimaryShardAdmin() or nil
            return false, "limit_reached", { current = currentCount, limit = limit, admin = adminKey }
        end
    end
    local item = {
        id = id, category = normCat, title = cleanTitle, role = NS.NormalizeServiceRole(role),
        fee = sanitizeField(fee, 24), note = sanitizeField(note, 80), updatedAt = now, _seq = nextSeq(),
    }
    charDB.myServices[id] = item
    NS.HydrateLocalServicesToShard()

    if me and NS.EnqueuePacket then
        local pkt = NS.BuildServicePacket(me, now, item)
        if pkt then NS.EnqueuePacket(pkt, "BROADCAST", nil, "SVC:" .. me .. ":" .. id) end
    end
    notifyUpdated(shard)
    return true, item
end

function NS.RemoveMyService(idOrTitle)
    local shard, charDB = NS.EnsureServicesDB()
    local target = trim(tostring(idOrTitle or ""))
    if target == "" then return false, "not_found" end

    local foundKey = charDB.myServices[target] and target or nil
    if not foundKey then
        local tl = target:lower()
        for k, v in pairs(charDB.myServices) do
            if k:lower() == tl or (type(v) == "table" and type(v.title) == "string" and v.title:lower() == tl) then
                foundKey = k; break
            end
        end
    end
    if not foundKey then return false, "not_found" end

    local removed = charDB.myServices[foundKey]
    charDB.myServices[foundKey] = nil
    NS.HydrateLocalServicesToShard()

    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    if me and NS.EnqueuePacket then
        local pkt = NS.BuildServiceDeletePacket(me, foundKey)
        if pkt then NS.EnqueuePacket(pkt, "BROADCAST", nil, "SVCD:" .. me .. ":" .. foundKey) end
    end
    notifyUpdated(shard)
    return true, removed
end

-- P2P Handlers, Presence Sync & Scalable Relay
function NS.SyncServicePresence(normName, online, lastSeen, zoneID, x, y, zoneName)
    if type(normName) ~= "string" or normName == "" then return false end
    local rec = NS.EnsureServicesDB().services[normName]
    if type(rec) ~= "table" then return false end

    local changed = false
    if online ~= nil and rec.online ~= (online == true) then rec.online, changed = (online == true), true end
    if online == false then
        rec.lastLogout = tonumber(lastSeen) or nowTime()
    elseif tonumber(lastSeen) and tonumber(lastSeen) > (tonumber(rec.lastSeen) or 0) then
        rec.lastSeen, changed = tonumber(lastSeen), true
    end
    if tonumber(zoneID) and tonumber(zoneID) > 0 then
        rec.zoneID = tonumber(zoneID)
        if tonumber(x) then rec.x = tonumber(x) end
        if tonumber(y) then rec.y = tonumber(y) end
    end
    if type(zoneName) == "string" and zoneName ~= "" then rec.zoneName = zoneName end
    return changed
end

function NS.HandleServicePacket(body, sender)
    if type(body) ~= "string" or type(sender) ~= "string" then return false end
    local provRaw, tsStr, rest = body:match("^([^|]+)|(%d+)|(.+)$")
    if not provRaw then return false end

    local f = splitFields(rest, "~")
    local cat, role = NS.GetServiceCategoryByIndex(tonumber(f[1])), CODE_TO_ROLE[f[2] or "A"] or "All"
    local title, fee, note = sanitizeField(f[3], 64), sanitizeField(f[4], 24), sanitizeField(f[5], 80)
    if not cat or title == "" then return false end

    local provNorm = NS.NormalizeName and NS.NormalizeName(provRaw) or nil
    local normSender = NS.NormalizeName and NS.NormalizeName(sender) or nil
    if not provNorm or not normSender then return false end
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    if me and provNorm == me then return true end

    local shard, now = NS.EnsureServicesDB(), nowTime()
    local isDirect, relayedTs = (provNorm == normSender), math.max(0, tonumber(tsStr) or 0)
    local ex, exCr = shard.services[provNorm], shard.crafters and shard.crafters[provNorm] or nil
    if (not isDirect) and type(ex) == "table" and (tonumber(ex.lastSeen) or 0) > relayedTs and (tonumber(ex.lastSeen) or 0) > 0 then
        return true
    end

    local win = (type(NS.GetEffectiveOnlineWindow) == "function" and NS.GetEffectiveOnlineWindow(nil, now)) or (NS.ONLINE_WINDOW or 600)
    local freshOnline = isDirect
        or (type(ex) == "table" and ex.online == true and (tonumber(ex.lastSeen) or 0) > 0 and (now - ex.lastSeen) <= win)
        or (type(exCr) == "table" and exCr.source ~= "trade" and exCr.online == true and (tonumber(exCr.lastSeen) or 0) > 0 and (now - exCr.lastSeen) <= win)

    if type(ex) ~= "table" then
        ex = { name = provNorm, zoneID = 0, x = 0, y = 0, lastSeen = 0, online = false, items = {} }
        shard.services[provNorm] = ex
    elseif type(ex.items) ~= "table" then ex.items = {} end

    ex.online = freshOnline
    if isDirect then ex.lastSeen = now
    elseif relayedTs > (tonumber(ex.lastSeen) or 0) then ex.lastSeen = relayedTs end

    if type(exCr) == "table" and exCr.source ~= "trade" then
        if (tonumber(ex.zoneID) or 0) == 0 and (tonumber(exCr.zoneID) or 0) > 0 then
            ex.zoneID, ex.x, ex.y = exCr.zoneID, exCr.x or 0, exCr.y or 0
        end
        if (not ex.zoneName or ex.zoneName == "") and type(exCr.zoneName) == "string" and exCr.zoneName ~= "" then ex.zoneName = exCr.zoneName end
    end

    local id = NS.MakeServiceId(cat, title)
    ex.items[id] = { id = id, category = cat, title = title, role = role, fee = fee, note = note, updatedAt = isDirect and now or (relayedTs > 0 and relayedTs or now), _seq = nextSeq() }
    NS.EnforceProviderServiceLimit(shard, provNorm, now)
    notifyUpdated(shard)
    return true
end

function NS.HandleServiceDeletePacket(body, sender)
    if type(body) ~= "string" or type(sender) ~= "string" then return false end
    local provRaw, svcId = body:match("^([^|]+)|(.+)$")
    if not provRaw or trim(svcId) == "" then return false end

    local provNorm = NS.NormalizeName and NS.NormalizeName(provRaw) or nil
    local normSender = NS.NormalizeName and NS.NormalizeName(sender) or nil
    if not provNorm or not normSender then return false end
    if provNorm ~= normSender then return false, "unauthorized_delete" end

    local shard = NS.EnsureServicesDB()
    local rec = shard.services[provNorm]
    if type(rec) ~= "table" or type(rec.items) ~= "table" then return true end

    local cleanId = trim(svcId)
    if rec.items[cleanId] then rec.items[cleanId] = nil
    else
        local tl = cleanId:lower()
        for k, v in pairs(rec.items) do
            if k:lower() == tl or (type(v) == "table" and type(v.title) == "string" and v.title:lower() == tl) then
                rec.items[k] = nil; break
            end
        end
    end
    if not hasAnyItems(rec.items) then shard.services[provNorm] = nil end
    notifyUpdated(shard)
    return true
end

function NS.BroadcastMyServices(targetChatType, targetPlayer)
    local shard = NS.EnsureServicesDB()
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    if not me or not NS.EnqueuePacket then return 0 end
    local queued, now = 0, nowTime()
    NS.EnforceProviderServiceLimit(shard, me, now)
    local rec = shard.services and shard.services[me]
    local items = {}
    if type(rec) == "table" and type(rec.items) == "table" then
        for _, svc in pairs(rec.items) do
            if type(svc) == "table" and type(svc.title) == "string" and svc.title ~= "" then items[#items + 1] = svc end
        end
        table.sort(items, function(a, b) return tostring(a.id or "") < tostring(b.id or "") end)
    end
    for _, svc in ipairs(items) do
        local pkt = NS.BuildServicePacket(me, now, svc)
        if pkt and NS.EnqueuePacket(pkt, targetChatType or "BROADCAST", targetPlayer, "SVC:" .. me .. ":" .. svc.id) then queued = queued + 1 end
    end
    return queued
end

function NS.CountShardServiceProviders(shard)
    local count = 0
    for _, rec in pairs((type(shard) == "table" and shard.services) or {}) do
        if type(rec) == "table" and hasAnyItems(rec.items) then count = count + 1 end
    end
    return count
end

function NS.EnqueueServicesRelay(targetPlayer, maxProviders)
    if type(targetPlayer) ~= "string" or trim(targetPlayer) == "" or not NS.EnqueuePacket then return 0 end
    local shard = NS.EnsureServicesDB()
    local targetNorm = (NS.NormalizeName and NS.NormalizeName(targetPlayer)) or trim(targetPlayer):lower()

    local candidates = {}
    for provNorm, rec in pairs(shard.services or {}) do
        if provNorm ~= targetNorm and type(rec) == "table" and hasAnyItems(rec.items) then
            candidates[#candidates + 1] = { norm = provNorm, rec = rec, freshness = tonumber(rec.lastSeen) or 0 }
        end
    end
    table.sort(candidates, function(a, b) if a.freshness ~= b.freshness then return a.freshness > b.freshness end; return a.norm < b.norm end)

    local limit, maxQ, queued = tonumber(maxProviders) or NS.MAX_RELAY_CRAFTERS or 25, NS.MAX_SEND_QUEUE or 120, 0
    for i = 1, math.min(limit, #candidates) do
        if NS.GetSendQueueLength and NS.GetSendQueueLength() >= maxQ then break end
        local cand, itemList = candidates[i], {}
        for _, it in pairs(cand.rec.items) do if type(it) == "table" then itemList[#itemList + 1] = it end end
        table.sort(itemList, function(a, b) return tostring(a.id or "") < tostring(b.id or "") end)
        for _, it in ipairs(itemList) do
            if NS.GetSendQueueLength and NS.GetSendQueueLength() >= maxQ then break end
            local pkt = NS.BuildServicePacket(cand.norm, cand.freshness, it)
            if pkt and NS.EnqueuePacket(pkt, "WHISPER", targetPlayer, "RSVC:" .. cand.norm .. ":" .. tostring(it.id or "")) then queued = queued + 1
            else break end
        end
    end
    return queued
end

-- Query, Ranking & Whisper Engine
local function resolveProviderPresence(provRec, crafterRec, now)
    local lastSeen, online = tonumber(provRec and provRec.lastSeen) or 0, (type(provRec) == "table" and provRec.online == true)
    local zoneID, x, y = tonumber(provRec and provRec.zoneID) or 0, tonumber(provRec and provRec.x) or 0, tonumber(provRec and provRec.y) or 0
    local zoneName = type(provRec) == "table" and provRec.zoneName or nil

    if type(crafterRec) == "table" and crafterRec.source ~= "trade" then
        local cSeen, cLogout = tonumber(crafterRec.lastSeen) or 0, tonumber(crafterRec.lastLogout) or 0
        if crafterRec.online == false and (cLogout >= lastSeen or cSeen >= lastSeen) then online = false
        elseif crafterRec.online == true and cSeen > lastSeen then online, lastSeen = true, cSeen end
        if (tonumber(crafterRec.zoneID) or 0) > 0 then zoneID, x, y = tonumber(crafterRec.zoneID), tonumber(crafterRec.x) or 0, tonumber(crafterRec.y) or 0 end
        if type(crafterRec.zoneName) == "string" and crafterRec.zoneName ~= "" then zoneName = crafterRec.zoneName end
    end

    local win = (type(NS.GetEffectiveOnlineWindow) == "function" and NS.GetEffectiveOnlineWindow(nil, now)) or (NS.ONLINE_WINDOW or 600)
    local isOnline = online and lastSeen > 0 and (now - lastSeen) <= win
    return isOnline and "online" or "offline", isOnline and 1 or 3, { zoneID = zoneID, x = x, y = y, zoneName = zoneName }
end

function NS.QueryServices(opts)
    opts = type(opts) == "table" and opts or {}
    local shard, now = NS.EnsureServicesDB(), opts.now or nowTime()
    if NS.PruneExpiredSpotlights then NS.PruneExpiredSpotlights(now) end

    local catFilter = nil
    if type(opts.category) == "string" and trim(opts.category) ~= "" and trim(opts.category):lower() ~= "all" then
        catFilter = NS.NormalizeServiceCategory(opts.category)
        if not catFilter then return { services = {}, totalServices = 0, onlineCount = 0, category = nil, role = "All" } end
    end
    local roleFilter, onlineOnly, sortMode = NS.NormalizeServiceRole(opts.role), (opts.onlineOnly == true), opts.sortMode or "online_first"
    local q = trim(tostring(opts.query or "")):lower()
    local pMap, pX, pY = 0, 0, 0
    if NS.GetPlayerLocation then pMap, pX, pY = NS.GetPlayerLocation() end

    local rows, onlineCount = {}, 0
    for provNorm, provRec in pairs(shard.services or {}) do
        if type(provRec) == "table" and type(provRec.items) == "table" then
            local status, statusRank, locRec = resolveProviderPresence(provRec, shard.crafters and shard.crafters[provNorm] or nil, now)
            local isOnline = (status == "online")
            if (not onlineOnly) or isOnline then
                local displayName = (NS.FormatDisplayName and NS.FormatDisplayName(provNorm)) or provNorm
                local sameZone, dist, locText = false, math.huge, "Unknown Zone"
                if NS.GetCrafterLocationInfo then sameZone, dist, locText = NS.GetCrafterLocationInfo(locRec, pMap, pX, pY) end
                local finalLoc = isOnline and locText or "Offline"

                for svcId, item in pairs(provRec.items) do
                    if type(item) == "table" and type(item.title) == "string" and item.title ~= "" then
                        local normCat, normRole = NS.NormalizeServiceCategory(item.category) or item.category, NS.NormalizeServiceRole(item.role)
                        if (not catFilter or normCat == catFilter) and (roleFilter == "All" or normRole == roleFilter) then
                            local feeStr, noteStr = tostring(item.fee or ""), tostring(item.note or "")
                            local matchesQuery = (q == "") or item.title:lower():find(q, 1, true)
                                or tostring(normCat or ""):lower():find(q, 1, true) or provNorm:lower():find(q, 1, true)
                                or displayName:lower():find(q, 1, true) or normRole:lower():find(q, 1, true)
                                or feeStr:lower():find(q, 1, true) or noteStr:lower():find(q, 1, true) or finalLoc:lower():find(q, 1, true)
                            if matchesQuery then
                                local isSpot, spotEnt = false, nil
                                if NS.IsCrafterSpotlighted then isSpot, spotEnt = NS.IsCrafterSpotlighted(provNorm, normCat, now) end
                                local isPref, prefEnt = false, nil
                                if NS.GetPreferredEntry then isPref, prefEnt = NS.GetPreferredEntry(provNorm, { normCat, "*" }, now) end
                                if isOnline then onlineCount = onlineCount + 1 end
                                rows[#rows + 1] = {
                                    id = item.id or svcId, provider = provNorm, name = provNorm, displayName = displayName,
                                    category = normCat, title = item.title, role = normRole, fee = feeStr, note = noteStr,
                                    updatedAt = tonumber(item.updatedAt) or 0, status = status, statusRank = statusRank,
                                    isOnline = isOnline, isOffline = not isOnline, canWhisper = isOnline,
                                    isSpotlight = isSpot, spotlight = spotEnt,
                                    isPreferred = isPref == true,
                                    preferredRank = (isPref and prefEnt and tonumber(prefEnt.rank)) or 99,
                                    preferredNote = (isPref and prefEnt and type(prefEnt.note) == "string") and prefEnt.note or "",
                                    preferred = prefEnt,
                                    sameZone = sameZone, distance = dist, locationText = finalLoc,
                                }
                            end
                        end
                    end
                end
            end
        end
    end

    table.sort(rows, function(a, b)
        if a.isOffline ~= b.isOffline then return not a.isOffline end
        if sortMode == "alpha" then if a.title ~= b.title then return a.title < b.title end; return a.displayName < b.displayName end
        if sortMode ~= "closest" then
            if a.isSpotlight ~= b.isSpotlight then return a.isSpotlight end
            if a.isPreferred ~= b.isPreferred then return a.isPreferred end
            if a.isPreferred and b.isPreferred and (a.preferredRank or 99) ~= (b.preferredRank or 99) then
                return (a.preferredRank or 99) < (b.preferredRank or 99)
            end
        end
        if a.sameZone ~= b.sameZone then return a.sameZone end
        if a.distance ~= b.distance then return a.distance < b.distance end
        if a.title ~= b.title then return a.title < b.title end
        return a.displayName < b.displayName
    end)

    return { services = rows, totalServices = #rows, onlineCount = onlineCount, category = catFilter, role = roleFilter }
end

function NS.BuildServiceWhisperText(providerName, serviceTitle, opts)
    opts = type(opts) == "table" and opts or {}
    local target = (type(NS.FormatWhisperTarget) == "function" and NS.FormatWhisperTarget(providerName)) or tostring(providerName or "")
    local zone = (type(opts.location) == "string" and trim(opts.location) ~= "" and trim(opts.location)) or (opts.location ~= false and NS.GetPlayerZoneName and NS.GetPlayerZoneName()) or nil
    local locPart = zone and (" in " .. zone) or ""
    local title = (type(serviceTitle) == "string" and trim(serviceTitle) ~= "") and trim(serviceTitle) or nil
    if not title then
        return string.format("/w %s [via zt-yp] Looking for a service%s, are you available?", target, locPart)
    end
    return string.format("/w %s [via zt-yp] Looking for %s%s, are you available?", target, title, locPart)
end

function NS.PrefillServiceWhisper(providerName, serviceTitle, opts)
    local text = NS.BuildServiceWhisperText(providerName, serviceTitle, opts)
    if type(ChatFrame_OpenChat) == "function" then ChatFrame_OpenChat(text)
    elseif type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.editBox) == "table" then
        local eb = DEFAULT_CHAT_FRAME.editBox
        if type(eb.Show) == "function" then eb:Show() end
        if type(eb.SetText) == "function" then eb:SetText(text) end
        if type(eb.SetFocus) == "function" then eb:SetFocus() end
    end
    return text
end

function NS.BuildServiceContactAdminWhisper(shardKey)
    local adminKey = type(NS.GetPrimaryShardAdmin) == "function" and NS.GetPrimaryShardAdmin(shardKey) or nil
    local target = (adminKey and type(NS.FormatWhisperTarget) == "function" and NS.FormatWhisperTarget(adminKey)) or tostring(adminKey or "Admin")
    return string.format("/w %s Hey, I'd like to unlock 1+ service listings (or Preferred/Spotlight) on ZT Yellow Pages", target)
end

function NS.PrefillAdminContactWhisper(shardKey)
    local text = NS.BuildServiceContactAdminWhisper(shardKey)
    if type(ChatFrame_OpenChat) == "function" then ChatFrame_OpenChat(text)
    elseif type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.editBox) == "table" then
        local eb = DEFAULT_CHAT_FRAME.editBox
        if type(eb.Show) == "function" then eb:Show() end
        if type(eb.SetText) == "function" then eb:SetText(text) end
        if type(eb.SetFocus) == "function" then eb:SetFocus() end
    end
    return text
end

return NS
