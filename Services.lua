local _, NS = ...
if type(NS) ~= "table" then NS = {} end

local trim, nowTime, MAX_PACKET_LEN = NS.Trim, NS.Now, NS.MAX_PACKET_LEN or 200

-- Real WoW Classic/Forever Icons & Curated 1-Click Service Presets
NS.SERVICE_ICONS = {
    All = "Interface\\Icons\\INV_Misc_GroupLooking",
    Dungeons = "Interface\\Icons\\INV_Helmet_06",
    Raids = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
    Portals = "Interface\\Icons\\Spell_Arcane_PortalOrgrimmar",
    ["Water (55)"] = "Interface\\Icons\\INV_Drink_18",
    Summons = "Interface\\Icons\\Spell_Shadow_Twilight",
    Keys = "Interface\\Icons\\INV_Misc_Key_14",
    Lockpicking = "Interface\\Icons\\Spell_Nature_MoonKey",
    ["World Buffs"] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings",
    ["Quests & Mounts"] = "Interface\\Icons\\Ability_Mount_Dreadsteed",
    ["Boosts & Carries"] = "Interface\\Icons\\Spell_Holy_FlashHeal",
    Cooldowns = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    ["Escorts & Guard"] = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
}
NS.SERVICE_ROLE_COLORS = { All = "94a3b8", Tank = "38bdf8", Healer = "22c55e", DPS = "f59e0b" }

local ROLE_TO_CODE = { All = "A", Tank = "T", Healer = "H", DPS = "D" }
local CODE_TO_ROLE = { A = "All", T = "Tank", H = "Healer", D = "DPS" }

NS.SERVICE_PRESETS = {
    Dungeons = { "Tank for Hire", "Healer for Hire", "DPS for Hire", "DM North Library/Tribute", "Strat Live Orb Run", "Scholomance", "BRD Arena/Emperor" },
    Raids = { "Raid Tank for Hire", "Raid Healer for Hire", "Raid DPS for Hire", "Molten Core", "BWL / Onyxia", "ZG / AQ20", "Barrow Deeps / Hyjal" },
    Portals = { "Portal: Orgrimmar", "Portal: Stormwind", "Portal: Ironforge", "Portal: Undercity", "Portal: Thunder Bluff", "Portal: Darnassus" },
    ["Water (55)"] = { "Conjured Crystal Water (55)", "Conjured Cinnamon Roll (55)", "Water 55 + Food Bundle" },
    Summons = { "Summon: DM North", "Summon: Felwood Songflower", "Summon: Booty Bay (ZG)", "Summon: Blackrock Mountain", "Summon: Silithus", "Summon: Winterspring", "Summon: Kargath / LHC" },
    Keys = { "UBRS Key (Seal of Ascension)", "Scholomance Skeleton Key", "ZF Mallet", "DM North / Crescent Key", "BRD Shadowforge Key", "Maraudon Scepter", "Onyxia / MC Douse" },
    Lockpicking = { "Lockpicking 300 (Eternium/Thorium)", "Dungeon Door Unlock (Scholo/BRD/DM)", "Heavy Junkbox Opening" },
    ["World Buffs"] = { "DMN Tribute Buffs (Cleared ID)", "Songflower Timer + Summon", "MC Aqual Quintessence Douse", "Onyxia / Rend / ZG Drop" },
    ["Quests & Mounts"] = { "Warlock Dreadsteed Ritual", "Paladin Charger Ritual", "Onyxia / BWL Attunement", "Elite Quest Help" },
    ["Boosts & Carries"] = { "Maraudon 1-Pull Boost", "SM Cath / Armory Boost", "ZF Graveyard Boost", "Stratholme / ZG Boost", "Stockades Boost" },
    Cooldowns = { "Arcanite Bar Transmute CD", "Mooncloth CD", "Salt Shaker / Deeprock Salt CD" },
    ["Escorts & Guard"] = { "Hardcore Safe Escort", "PvP Zone Bodyguard", "Gurubashi Arena Chest Guard" },
}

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
    local charDB = NS.EnsureCharDB and NS.EnsureCharDB() or (type(ZTRealmDirCharDB) == "table" and ZTRealmDirCharDB or {})
    ZTRealmDirCharDB = charDB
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
    local item = {
        id = id, category = normCat, title = cleanTitle, role = NS.NormalizeServiceRole(role),
        fee = sanitizeField(fee, 24), note = sanitizeField(note, 80), updatedAt = now,
    }
    charDB.myServices[id] = item
    NS.HydrateLocalServicesToShard()

    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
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
    ex.items[id] = { id = id, category = cat, title = title, role = role, fee = fee, note = note, updatedAt = isDirect and now or (relayedTs > 0 and relayedTs or now) }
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
    NS.EnsureServicesDB()
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    if not me or not NS.EnqueuePacket then return 0 end
    local queued, now = 0, nowTime()
    for _, svc in ipairs(NS.GetMyServices()) do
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
                                if isOnline then onlineCount = onlineCount + 1 end
                                rows[#rows + 1] = {
                                    id = item.id or svcId, provider = provNorm, name = provNorm, displayName = displayName,
                                    category = normCat, title = item.title, role = normRole, fee = feeStr, note = noteStr,
                                    updatedAt = tonumber(item.updatedAt) or 0, status = status, statusRank = statusRank,
                                    isOnline = isOnline, isOffline = not isOnline, canWhisper = isOnline,
                                    isSpotlight = isSpot, spotlight = spotEnt, sameZone = sameZone, distance = dist, locationText = finalLoc,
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
        if sortMode ~= "closest" and a.isSpotlight ~= b.isSpotlight then return a.isSpotlight end
        if a.sameZone ~= b.sameZone then return a.sameZone end
        if a.distance ~= b.distance then return a.distance < b.distance end
        if a.title ~= b.title then return a.title < b.title end
        return a.displayName < b.displayName
    end)

    return { services = rows, totalServices = #rows, onlineCount = onlineCount, category = catFilter, role = roleFilter }
end

function NS.BuildServiceWhisperText(providerName, serviceTitle)
    local target = (type(NS.FormatWhisperTarget) == "function" and NS.FormatWhisperTarget(providerName)) or tostring(providerName or "")
    local title = (type(serviceTitle) == "string" and trim(serviceTitle) ~= "") and trim(serviceTitle) or "listed"
    return string.format("/w %s Hey, interested in your %s service (via ZT-realm-dir)", target, title)
end

function NS.PrefillServiceWhisper(providerName, serviceTitle)
    local text = NS.BuildServiceWhisperText(providerName, serviceTitle)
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
