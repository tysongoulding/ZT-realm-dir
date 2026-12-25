local ADDON_NAME, NS = ...
if type(NS) ~= "table" then
    NS = {}
end

local PREFIX = NS.PREFIX or "PROFDIR"
local MAX_PACKET_LEN = NS.MAX_PACKET_LEN or 200
local SEND_QUEUE_INTERVAL = NS.SEND_QUEUE_INTERVAL or 0.35
local REQ_DEBOUNCE_WINDOW = NS.REQ_DEBOUNCE_WINDOW or 120

local prefixRegistered = false
local heartbeatTicker = nil
local sendQueueTicker = nil
local sendQueue = {}
local sendQueueKeys = {}
local lastReqSentAt = 0
local requestedHashByPeer = {}
local spotChunkBuffers = {}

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

local function sanitizeWireText(str, forbidPattern)
    local cleaned = trim(tostring(str or ""))
    cleaned = cleaned:gsub("[\r\n]", " ")
    if forbidPattern then
        cleaned = cleaned:gsub(forbidPattern, "-")
    end
    return cleaned
end

local function sanitizeRecipeName(name)
    local cleaned = trim(tostring(name or ""))
    cleaned = cleaned:gsub("[|%^\r\n~;]", "-")
    return cleaned
end

local function sanitizeReagentName(name)
    local cleaned = trim(tostring(name or ""))
    cleaned = cleaned:gsub("[|%^\r\n~*;]", "-")
    return cleaned
end

local function hasAnyKey(tbl)
    if type(tbl) ~= "table" then
        return false
    end
    for _, v in pairs(tbl) do
        if v then
            return true
        end
    end
    return false
end

-- ============================================================================
-- Sharded SavedVariables & Per-Character DB
-- ============================================================================

local function ensureShardStructure(shard, shardKey)
    shard.shardKey = shardKey
    if type(shard.crafters) ~= "table" then
        shard.crafters = {}
    end
    if type(shard.recipes) ~= "table" then
        shard.recipes = {}
    end
    if type(shard.spotVersion) ~= "number" then
        shard.spotVersion = 0
    end
    if type(shard.spotlights) ~= "table" then
        shard.spotlights = {}
    end
    if type(shard.spotlights.main) ~= "table" then
        shard.spotlights.main = {}
    end
    if type(shard.spotlights.byProfession) ~= "table" then
        shard.spotlights.byProfession = {}
    end
    if type(shard.spotlights.newRecipes) ~= "table" then
        shard.spotlights.newRecipes = {}
    end
    if type(shard.snapshotMeta) ~= "table" then
        shard.snapshotMeta = { version = 0 }
    elseif type(shard.snapshotMeta.version) ~= "number" then
        shard.snapshotMeta.version = 0
    end
    if type(shard.settings) ~= "table" then
        shard.settings = {}
    end
    if shard.settings.autoJoinChannel == nil then
        shard.settings.autoJoinChannel = true
    end
    if shard.settings.parseTradeChat == nil then
        shard.settings.parseTradeChat = true
    end
    return shard
end

function NS.EnsureCharDB()
    if type(ProfDirCharDB) ~= "table" then
        ProfDirCharDB = {}
    end
    if type(ProfDirCharDB.professions) ~= "table" then
        ProfDirCharDB.professions = {}
    end
    if type(ProfDirCharDB.linkedRecipes) ~= "table" then
        ProfDirCharDB.linkedRecipes = {}
    end
    if type(ProfDirCharDB.catalogHash) ~= "string" then
        ProfDirCharDB.catalogHash = ""
    end
    if type(ProfDirCharDB.catalogRev) ~= "number" then
        ProfDirCharDB.catalogRev = 0
    end
    if type(ProfDirCharDB.lastFullScan) ~= "number" then
        ProfDirCharDB.lastFullScan = 0
    end
    return ProfDirCharDB
end

function NS.GetActiveShard(shardKey)
    if type(ProfDirDB) ~= "table" then
        ProfDirDB = {}
    end
    if type(ProfDirDB.shards) ~= "table" then
        ProfDirDB.shards = {}
    end
    local key = shardKey or (NS.GetShardKey and NS.GetShardKey()) or "normal:horde"
    local shard = ProfDirDB.shards[key]
    if type(shard) ~= "table" then
        shard = {}
        ProfDirDB.shards[key] = shard
    end
    return ensureShardStructure(shard, key), key
end

function NS.EnsureDB()
    if type(ProfDirDB) ~= "table" then
        ProfDirDB = {}
    end
    if type(ProfDirDB.shards) ~= "table" then
        ProfDirDB.shards = {}
    end
    if type(ProfDirDB.exportedSnapshots) ~= "table" then
        ProfDirDB.exportedSnapshots = {}
    end
    if type(ProfDirDB.settings) ~= "table" then
        ProfDirDB.settings = {}
    end
    if ProfDirDB.settings.autoJoinChannel == nil then
        ProfDirDB.settings.autoJoinChannel = true
    end
    if ProfDirDB.settings.parseTradeChat == nil then
        ProfDirDB.settings.parseTradeChat = true
    end

    NS.EnsureCharDB()
    NS.GetActiveShard()
    return ProfDirDB
end

-- ============================================================================
-- Addon Prefix, Channel & Rate-Limited Outbound Queue
-- ============================================================================

local function registerPrefix()
    if prefixRegistered then
        return true
    end
    if type(C_ChatInfo) == "table" and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        prefixRegistered = true
        return true
    elseif type(RegisterAddonMessagePrefix) == "function" then
        RegisterAddonMessagePrefix(PREFIX)
        prefixRegistered = true
        return true
    end
    return false
end

local function rawSendAddonMessage(payload, chatType, target)
    if type(payload) ~= "string" or payload == "" then
        return false
    end
    if #payload > MAX_PACKET_LEN then
        payload = payload:sub(1, MAX_PACKET_LEN)
    end
    registerPrefix()
    if type(C_ChatInfo) == "table" and type(C_ChatInfo.SendAddonMessage) == "function" then
        return C_ChatInfo.SendAddonMessage(PREFIX, payload, chatType, target)
    elseif type(SendAddonMessage) == "function" then
        return SendAddonMessage(PREFIX, payload, chatType, target)
    end
    return false
end

local function ensureQueueTicker()
    if sendQueueTicker then
        return
    end
    if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        sendQueueTicker = C_Timer.NewTicker(SEND_QUEUE_INTERVAL, function()
            NS.ProcessSendQueueOnce()
        end)
    end
end

local function enqueueSingle(payload, chatType, target, dedupeKey)
    if type(payload) ~= "string" or payload == "" then
        return false
    end
    if #payload > MAX_PACKET_LEN then
        return false
    end
    local key = tostring(chatType) .. ":" .. tostring(target or "") .. ":" .. tostring(dedupeKey or payload)
    local existingIdx = sendQueueKeys[key]
    if existingIdx and sendQueue[existingIdx] then
        sendQueue[existingIdx].payload = payload
        return true
    end

    local idx = #sendQueue + 1
    sendQueue[idx] = {
        key = key,
        payload = payload,
        chatType = chatType,
        target = target,
    }
    sendQueueKeys[key] = idx
    ensureQueueTicker()
    return true
end

function NS.EnqueuePacket(payload, chatType, target, dedupeKey)
    if type(payload) ~= "string" or payload == "" then
        return false
    end
    if #payload > MAX_PACKET_LEN then
        return false
    end

    if not chatType or chatType == "BROADCAST" then
        local queuedAny = false
        if type(IsInGuild) == "function" and IsInGuild() then
            if enqueueSingle(payload, "GUILD", nil, dedupeKey) then
                queuedAny = true
            end
        end
        if type(GetChannelName) == "function" then
            local channelId = GetChannelName(NS.CUSTOM_CHANNEL_NAME)
            if type(channelId) == "number" and channelId > 0 then
                if enqueueSingle(payload, "CHANNEL", channelId, dedupeKey) then
                    queuedAny = true
                end
            end
        end
        return queuedAny
    end

    return enqueueSingle(payload, chatType, target, dedupeKey)
end

function NS.ProcessSendQueueOnce()
    if #sendQueue == 0 then
        return false
    end
    local item = table.remove(sendQueue, 1)
    sendQueueKeys[item.key] = nil
    -- Re-index remaining queue keys
    for i = 1, #sendQueue do
        sendQueueKeys[sendQueue[i].key] = i
    end
    rawSendAddonMessage(item.payload, item.chatType, item.target)
    return true
end

function NS.FlushSendQueue(maxCount)
    local sent = 0
    local limit = tonumber(maxCount) or math.huge
    while #sendQueue > 0 and sent < limit do
        if NS.ProcessSendQueueOnce() then
            sent = sent + 1
        else
            break
        end
    end
    return sent
end

function NS.GetSendQueueLength()
    return #sendQueue
end

function NS.ClearSendQueue()
    sendQueue = {}
    sendQueueKeys = {}
end

function NS.ResetSyncRuntime()
    sendQueue = {}
    sendQueueKeys = {}
    lastReqSentAt = 0
    requestedHashByPeer = {}
    spotChunkBuffers = {}
end

-- Legacy alias that routes through the rate-limited queue
function NS.SendPacket(payload, dedupeKey)
    return NS.EnqueuePacket(payload, "BROADCAST", nil, dedupeKey)
end

function NS.JoinDirectoryChannel()
    if type(GetChannelName) == "function" then
        local existingId = GetChannelName(NS.CUSTOM_CHANNEL_NAME)
        if type(existingId) == "number" and existingId > 0 then
            return existingId, true
        end
    end

    if type(JoinTemporaryChannel) == "function" then
        JoinTemporaryChannel(NS.CUSTOM_CHANNEL_NAME)
    elseif type(JoinChannelByName) == "function" then
        JoinChannelByName(NS.CUSTOM_CHANNEL_NAME)
    else
        return nil, false
    end

    if type(GetChannelName) == "function" then
        local channelId = GetChannelName(NS.CUSTOM_CHANNEL_NAME)
        if type(channelId) == "number" and channelId > 0 then
            return channelId, true
        end
    end
    return nil, true
end

function NS.GetPlayerLocation()
    local mapID = 0
    local x, y = 0, 0
    if type(C_Map) == "table" and type(C_Map.GetBestMapForUnit) == "function" then
        mapID = C_Map.GetBestMapForUnit("player") or 0
        if mapID > 0 and type(C_Map.GetPlayerMapPosition) == "function" then
            local pos = C_Map.GetPlayerMapPosition(mapID, "player")
            if pos then
                if type(pos.GetXY) == "function" then
                    local px, py = pos:GetXY()
                    x = px or 0
                    y = py or 0
                else
                    x = pos.x or 0
                    y = pos.y or 0
                end
            end
        end
    end
    return mapID, x, y
end

local CRAFTING_PROF_INDEX = {}
if type(NS.PROFESSIONS) == "table" then
    for i = 1, #NS.PROFESSIONS do
        CRAFTING_PROF_INDEX[NS.PROFESSIONS[i]:lower()] = NS.PROFESSIONS[i]
    end
end

function NS.GetPlayerCraftingProfessions()
    local byName = {}

    local function recordProfession(rawName, skillRank, skillMaxRank)
        if type(rawName) ~= "string" then
            return
        end
        local cleaned = trim(rawName)
        if cleaned == "" then
            return
        end
        local canonical = CRAFTING_PROF_INDEX[cleaned:lower()]
        if not canonical then
            -- Strictly restrict to NS.PROFESSIONS (excludes Mining, Herbalism,
            -- Skinning, Fishing, First Aid, Lockpicking, Poisons, etc.)
            return
        end
        local rankNum = tonumber(skillRank) or 0
        local maxRankNum = tonumber(skillMaxRank) or 0
        if rankNum < 0 then rankNum = 0 end
        if maxRankNum < 0 then maxRankNum = 0 end

        local existing = byName[canonical]
        if not existing then
            byName[canonical] = {
                name = canonical,
                rank = rankNum,
                maxRank = maxRankNum,
            }
        else
            if rankNum > existing.rank then
                existing.rank = rankNum
            end
            if maxRankNum > existing.maxRank then
                existing.maxRank = maxRankNum
            end
        end
    end

    -- 1. GetProfessions() + GetProfessionInfo(idx) (if present)
    if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
        local p1, p2, arch, fish, cook, firstAid = GetProfessions()
        local slots = { p1, p2, arch, fish, cook, firstAid }
        for s = 1, 6 do
            local idx = slots[s]
            if idx then
                local profName, _, skillRank, skillMaxRank = GetProfessionInfo(idx)
                recordProfession(profName, skillRank, skillMaxRank)
            end
        end
    end

    -- 2. Classic / WoW: Forever standard GetNumSkillLines() + GetSkillLineInfo(i)
    if type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
        local numSkills = tonumber(GetNumSkillLines()) or 0
        for i = 1, numSkills do
            local skillName, isHeader, _, skillRank, _, _, skillMaxRank = GetSkillLineInfo(i)
            local headerFlag = (isHeader == true or isHeader == 1)
            if skillName and not headerFlag then
                recordProfession(skillName, skillRank, skillMaxRank)
            end
        end
    end

    -- 3a. Spellbook scan fallback across tabs (handles collapsed skill headers)
    local bookType = BOOKTYPE_SPELL or "spell"
    if type(GetNumSpellTabs) == "function" and type(GetSpellTabInfo) == "function" then
        local getBookName = (type(GetSpellBookItemName) == "function" and GetSpellBookItemName)
            or (type(GetSpellName) == "function" and GetSpellName)
            or nil
        if getBookName then
            local numTabs = tonumber(GetNumSpellTabs()) or 0
            for t = 1, numTabs do
                local _, _, offset, numSlots = GetSpellTabInfo(t)
                local startIdx = (tonumber(offset) or 0) + 1
                local count = tonumber(numSlots) or 0
                for slot = startIdx, startIdx + count - 1 do
                    local spellName = getBookName(slot, bookType)
                    if type(spellName) == "string" and spellName ~= "" then
                        recordProfession(spellName, 0, 0)
                    end
                end
            end
        end
    end

    -- 3b. Direct spell lookup fallback (GetSpellInfo + IsPlayerSpell)
    if type(GetSpellInfo) == "function" and type(NS.PROFESSIONS) == "table" then
        for i = 1, #NS.PROFESSIONS do
            local profName = NS.PROFESSIONS[i]
            if not byName[profName] then
                local sName, _, _, _, _, _, sID = GetSpellInfo(profName)
                if type(sName) == "string" and sName ~= "" then
                    local known = true
                    if sID and type(IsPlayerSpell) == "function" then
                        known = (IsPlayerSpell(sID) == true)
                    end
                    if known then
                        recordProfession(profName, 0, 0)
                    end
                end
            end
        end
    end

    -- Deduplicated array sorted in canonical NS.PROFESSIONS order
    local result = {}
    if type(NS.PROFESSIONS) == "table" then
        for i = 1, #NS.PROFESSIONS do
            local entry = byName[NS.PROFESSIONS[i]]
            if entry then
                result[#result + 1] = entry
            end
        end
    end
    return result
end

-- ============================================================================
-- Shard Crafter & Recipe Helpers + Reagent Parsing
-- ============================================================================

local function ensureCrafterRecord(normName, shardKey)
    local shard = NS.GetActiveShard(shardKey)
    local rec = shard.crafters[normName]
    if type(rec) ~= "table" then
        rec = {
            recipes = {},
            professions = {},
        }
        shard.crafters[normName] = rec
    else
        if type(rec.recipes) ~= "table" then
            rec.recipes = {}
        end
        if type(rec.professions) ~= "table" then
            rec.professions = {}
        end
    end
    return rec, shard
end

local function normalizeReagentsList(reagents)
    local out = {}
    local byLower = {}
    if type(reagents) ~= "table" then
        return out
    end
    for i = 1, #reagents do
        local r = reagents[i]
        if type(r) == "table" and type(r.name) == "string" then
            local name = sanitizeReagentName(r.name)
            local count = math.max(1, math.floor(tonumber(r.count) or 1))
            if name ~= "" then
                local lk = name:lower()
                if byLower[lk] then
                    byLower[lk].count = byLower[lk].count + count
                else
                    local entry = { name = name, count = count }
                    byLower[lk] = entry
                    out[#out + 1] = entry
                end
            end
        end
    end
    return out
end

function NS.ParseReagentsText(text)
    if type(text) == "table" then
        return normalizeReagentsList(text)
    end
    if type(text) ~= "string" or trim(text) == "" then
        return {}
    end

    local rawList = {}
    for segment in text:gmatch("[^,;]+") do
        local item = trim(segment)
        if item ~= "" then
            local name, count
            -- "2x Righteous Orb" or "2 x Righteous Orb"
            local c1, n1 = item:match("^(%d+)%s*[xX]%s+(.+)$")
            if c1 and n1 then
                count = tonumber(c1)
                name = n1
            else
                -- "Arcanite Bar x12" or "Arcanite Bar x 12"
                local n2, c2 = item:match("^(.+)%s+[xX]%s*(%d+)$")
                if n2 and c2 then
                    name = n2
                    count = tonumber(c2)
                else
                    -- "Arcanite Bar (12)"
                    local n3, c3 = item:match("^(.+)%s+%((%d+)%)$")
                    if n3 and c3 then
                        name = n3
                        count = tonumber(c3)
                    else
                        -- "4 Large Brilliant Shard"
                        local c4, n4 = item:match("^(%d+)%s+(.+)$")
                        if c4 and n4 then
                            count = tonumber(c4)
                            name = n4
                        else
                            name = item
                            count = 1
                        end
                    end
                end
            end

            name = sanitizeReagentName(name)
            if name ~= "" then
                rawList[#rawList + 1] = {
                    name = name,
                    count = math.max(1, math.floor(count or 1)),
                }
            end
        end
    end

    return normalizeReagentsList(rawList)
end

function NS.ExtractLinkInfo(input)
    if type(input) ~= "string" then
        return "", nil, nil
    end
    local cleaned = trim(input)
    if cleaned == "" then
        return "", nil, nil
    end

    local linkType, linkName = cleaned:match("|H(%a+):[^|]+|h%[([^%]]+)%]|h")
    if linkType and linkName then
        return sanitizeRecipeName(linkName), cleaned, linkType:lower()
    end

    -- Also strip plain color codes if pasted without hyperlink
    local plain = cleaned:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local bracketed = plain:match("^%[([^%]]+)%]$")
    if bracketed then
        return sanitizeRecipeName(bracketed), nil, nil
    end

    return sanitizeRecipeName(plain), nil, nil
end

local function getCatalogBackfill(recipeName)
    if type(NS.GetCatalogRecipe) == "function" then
        return NS.GetCatalogRecipe(recipeName)
    end
    return nil
end

local function upsertShardRecipe(shard, recipeName, profession, link, reagents, addedAt, spellID, itemID)
    local clean = sanitizeRecipeName(recipeName)
    if clean == "" then
        return nil
    end
    local cat = getCatalogBackfill(clean)
    local explicitProf = (NS.NormalizeProfession and NS.NormalizeProfession(profession)) or trim(profession or "")
    local normProf = explicitProf
    if normProf == "" and cat and type(cat.profession) == "string" and cat.profession ~= "" then
        normProf = cat.profession
    end
    local explicitMats = normalizeReagentsList(reagents)
    local catMats = (cat and type(cat.reagents) == "table" and #cat.reagents > 0) and normalizeReagentsList(cat.reagents) or {}
    local resolvedSpellID = spellID or (cat and cat.spellID) or nil
    local resolvedItemID = itemID or (cat and cat.itemID) or nil
    local resolvedMinSkill = (cat and cat.minSkill) or nil

    local existing = shard.recipes[clean]
    local now = addedAt or nowTime()
    if type(existing) ~= "table" then
        existing = {
            name = clean,
            profession = normProf or "",
            link = link,
            reagents = (#explicitMats > 0) and explicitMats or catMats,
            spellID = resolvedSpellID,
            itemID = resolvedItemID,
            minSkill = resolvedMinSkill,
            addedAt = now,
        }
        shard.recipes[clean] = existing
    else
        if explicitProf ~= "" then
            existing.profession = explicitProf
        elseif (not existing.profession or existing.profession == "") and normProf ~= "" then
            existing.profession = normProf
        end
        if link and link ~= "" then
            existing.link = link
        end
        if #explicitMats > 0 then
            existing.reagents = explicitMats
        elseif (type(existing.reagents) ~= "table" or #existing.reagents == 0) and #catMats > 0 then
            existing.reagents = catMats
        end
        if spellID then
            existing.spellID = spellID
        elseif not existing.spellID and resolvedSpellID then
            existing.spellID = resolvedSpellID
        end
        if itemID then
            existing.itemID = itemID
        elseif not existing.itemID and resolvedItemID then
            existing.itemID = resolvedItemID
        end
        if not existing.minSkill and resolvedMinSkill then
            existing.minSkill = resolvedMinSkill
        end
        if not existing.addedAt or existing.addedAt == 0 then
            existing.addedAt = now
        end
    end
    return existing
end

-- ============================================================================
-- Local Character Catalog, Hashing & Hydration
-- ============================================================================

function NS.GetLocalCatalog()
    local charDB = NS.EnsureCharDB()
    local catalog = {}

    for profName, profData in pairs(charDB.professions or {}) do
        if type(profData) == "table" and type(profData.recipes) == "table" then
            for rName, rEntry in pairs(profData.recipes) do
                if type(rEntry) == "table" then
                    local clean = sanitizeRecipeName(rEntry.name or rName)
                    if clean ~= "" then
                        catalog[clean] = {
                            name = clean,
                            profession = (NS.NormalizeProfession and NS.NormalizeProfession(rEntry.profession or profName)) or profName,
                            link = rEntry.link,
                            reagents = normalizeReagentsList(rEntry.reagents),
                            spellID = rEntry.spellID,
                            itemID = rEntry.itemID,
                            addedAt = tonumber(rEntry.addedAt) or 0,
                        }
                    end
                end
            end
        end
    end

    for rName, rEntry in pairs(charDB.linkedRecipes or {}) do
        if type(rEntry) == "table" then
            local clean = sanitizeRecipeName(rEntry.name or rName)
            if clean ~= "" then
                local existing = catalog[clean]
                local mats = normalizeReagentsList(rEntry.reagents)
                if existing then
                    if #mats > 0 then
                        existing.reagents = mats
                    end
                    if rEntry.link and rEntry.link ~= "" then
                        existing.link = rEntry.link
                    end
                    if rEntry.profession and rEntry.profession ~= "" then
                        existing.profession = (NS.NormalizeProfession and NS.NormalizeProfession(rEntry.profession)) or rEntry.profession
                    end
                    if rEntry.spellID and not existing.spellID then
                        existing.spellID = rEntry.spellID
                    end
                    if rEntry.itemID and not existing.itemID then
                        existing.itemID = rEntry.itemID
                    end
                else
                    catalog[clean] = {
                        name = clean,
                        profession = (NS.NormalizeProfession and NS.NormalizeProfession(rEntry.profession)) or rEntry.profession or "",
                        link = rEntry.link,
                        reagents = mats,
                        spellID = rEntry.spellID,
                        itemID = rEntry.itemID,
                        addedAt = tonumber(rEntry.addedAt) or 0,
                    }
                end
            end
        end
    end

    return catalog
end

function NS.ComputeCatalogHash(catalog)
    if type(catalog) ~= "table" then
        return ""
    end
    local names = {}
    for rName, entry in pairs(catalog) do
        if type(entry) == "table" then
            names[#names + 1] = rName
        end
    end
    if #names == 0 then
        return ""
    end
    table.sort(names)

    local parts = {}
    for i = 1, #names do
        local name = names[i]
        local entry = catalog[name]
        local mats = normalizeReagentsList(entry.reagents)
        table.sort(mats, function(a, b)
            if a.name ~= b.name then
                return a.name < b.name
            end
            return a.count < b.count
        end)
        local mParts = {}
        for j = 1, #mats do
            mParts[#mParts + 1] = mats[j].name .. "*" .. tostring(mats[j].count)
        end
        parts[#parts + 1] = name .. "|" .. tostring(entry.profession or "") .. "|" .. table.concat(mParts, "~")
    end

    return NS.HashString(table.concat(parts, ";"))
end

function NS.HydrateLocalCatalogToShard()
    NS.EnsureDB()
    local charDB = NS.EnsureCharDB()
    local catalog = NS.GetLocalCatalog()
    local hash = NS.ComputeCatalogHash(catalog)
    charDB.catalogHash = hash

    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()
    if not me then
        return catalog, hash
    end

    local rec, shard = ensureCrafterRecord(me)
    local mapID, x, y = NS.GetPlayerLocation()
    local now = nowTime()

    rec.source = "addon"
    rec.online = true
    rec.zoneID = mapID
    rec.x = x
    rec.y = y
    rec.lastSeen = now
    rec.catalogHash = hash
    rec.catalogRev = charDB.catalogRev or 0
    rec.recipes = {}
    rec.professions = {}

    local primaryProf = rec.profession
    for rName, entry in pairs(catalog) do
        rec.recipes[rName] = true
        if entry.profession and entry.profession ~= "" then
            rec.professions[entry.profession] = true
            if not primaryProf or primaryProf == "" then
                primaryProf = entry.profession
            end
        end
        upsertShardRecipe(shard, rName, entry.profession, entry.link, entry.reagents, entry.addedAt, entry.spellID, entry.itemID)
    end
    if primaryProf and primaryProf ~= "" then
        rec.profession = primaryProf
    end

    return catalog, hash
end

-- ============================================================================
-- Packet Builders (all strictly <= MAX_PACKET_LEN = 200 bytes)
-- ============================================================================

function NS.BuildRecipePackets(recipeList, profession)
    local packets = {}
    local profClean = sanitizeRecipeName(profession or "")
    local header = profClean ~= "" and ("REC:" .. profClean .. "^") or "REC:"
    local maxBodyLen = MAX_PACKET_LEN - #header
    if maxBodyLen < 16 then
        header = "REC:"
        maxBodyLen = MAX_PACKET_LEN - #header
    end

    local current = ""
    for i = 1, #recipeList do
        local item = sanitizeRecipeName(recipeList[i])
        if item ~= "" then
            if #item > maxBodyLen then
                item = item:sub(1, maxBodyLen)
            end
            if current == "" then
                current = item
            elseif (#current + 1 + #item) <= maxBodyLen then
                current = current .. "|" .. item
            else
                packets[#packets + 1] = header .. current
                current = item
            end
        end
    end

    if current ~= "" then
        packets[#packets + 1] = header .. current
    end

    return packets
end

function NS.BuildReagentPackets(recipeName, reagents)
    local packets = {}
    local rClean = sanitizeRecipeName(recipeName)
    local list = normalizeReagentsList(reagents)
    if rClean == "" or #list == 0 then
        return packets
    end

    local firstPrefix = "MAT:" .. rClean .. "^"
    local contPrefix = "MAT+:" .. rClean .. "^"
    if #contPrefix >= MAX_PACKET_LEN - 8 then
        local maxName = MAX_PACKET_LEN - 20
        rClean = rClean:sub(1, math.max(1, maxName))
        firstPrefix = "MAT:" .. rClean .. "^"
        contPrefix = "MAT+:" .. rClean .. "^"
    end

    local isFirst = true
    local prefix = firstPrefix
    local maxBody = MAX_PACKET_LEN - #prefix
    local current = ""

    for i = 1, #list do
        local token = sanitizeReagentName(list[i].name) .. "*" .. tostring(list[i].count)
        if #token > maxBody then
            token = token:sub(1, maxBody)
        end
        if current == "" then
            current = token
        elseif (#current + 1 + #token) <= maxBody then
            current = current .. "~" .. token
        else
            packets[#packets + 1] = prefix .. current
            isFirst = false
            prefix = contPrefix
            maxBody = MAX_PACKET_LEN - #prefix
            current = token
        end
    end

    if current ~= "" then
        packets[#packets + 1] = prefix .. current
    end

    return packets
end

local function queueCatalogEntries(entriesMap, chatType, target)
    -- Group recipe names by profession for compact REC: packets
    local byProf = {}
    local profOrder = {}
    local matList = {}

    local rNames = {}
    for rName in pairs(entriesMap) do
        rNames[#rNames + 1] = rName
    end
    table.sort(rNames)

    for i = 1, #rNames do
        local rName = rNames[i]
        local entry = entriesMap[rName]
        if type(entry) == "table" then
            local prof = entry.profession or ""
            if not byProf[prof] then
                byProf[prof] = {}
                profOrder[#profOrder + 1] = prof
            end
            byProf[prof][#byProf[prof] + 1] = rName
            if type(entry.reagents) == "table" and #entry.reagents > 0 then
                matList[#matList + 1] = { name = rName, reagents = entry.reagents }
            end
        end
    end
    table.sort(profOrder)

    local count = 0
    for i = 1, #profOrder do
        local prof = profOrder[i]
        local recPackets = NS.BuildRecipePackets(byProf[prof], prof)
        for j = 1, #recPackets do
            if NS.EnqueuePacket(recPackets[j], chatType, target) then
                count = count + 1
            end
        end
    end

    for i = 1, #matList do
        local mPackets = NS.BuildReagentPackets(matList[i].name, matList[i].reagents)
        for j = 1, #mPackets do
            if NS.EnqueuePacket(mPackets[j], chatType, target) then
                count = count + 1
            end
        end
    end

    return count
end

-- ============================================================================
-- Heartbeat, Logout & Sync Requests
-- ============================================================================

function NS.SendHeartbeat(immediate)
    NS.EnsureDB()
    local charDB = NS.EnsureCharDB()
    local _, hash = NS.HydrateLocalCatalogToShard()
    local mapID, x, y = NS.GetPlayerLocation()
    local rev = charDB.catalogRev or 0

    local payload = string.format("HB:%d:%.4f:%.4f:%s:%d", mapID, x, y, hash or "", rev)
    NS.EnqueuePacket(payload, "BROADCAST", nil, "HB")
    if immediate then
        NS.FlushSendQueue()
    end
    notifyUpdated()
    return payload
end

function NS.SendLogout()
    NS.EnsureDB()
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()
    if me then
        local rec = ensureCrafterRecord(me)
        rec.online = false
        rec.lastLogout = nowTime()
    end
    local payload = "BYE:"
    -- Send immediately on logout before WoW closes the session
    local sent = false
    if type(IsInGuild) == "function" and IsInGuild() then
        rawSendAddonMessage(payload, "GUILD")
        sent = true
    end
    if type(GetChannelName) == "function" then
        local channelId = GetChannelName(NS.CUSTOM_CHANNEL_NAME)
        if type(channelId) == "number" and channelId > 0 then
            rawSendAddonMessage(payload, "CHANNEL", channelId)
            sent = true
        end
    end
    return sent
end

function NS.SendSpotlightRequest(force)
    local shard = NS.GetActiveShard()
    local now = nowTime()
    if not force and lastReqSentAt > 0 and (now - lastReqSentAt) < REQ_DEBOUNCE_WINDOW then
        return false, nil
    end
    lastReqSentAt = now
    local payload = string.format("REQ:%d", tonumber(shard.spotVersion) or 0)
    NS.EnqueuePacket(payload, "BROADCAST", nil, "REQ")
    return true, payload
end

-- ============================================================================
-- Reagent-Aware Profession Scanning (TRADE_SKILL_SHOW & CRAFT_SHOW)
-- ============================================================================

local function commitScannedProfession(profName, scannedRecipes, forceBroadcast)
    NS.EnsureDB()
    local charDB = NS.EnsureCharDB()
    local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or profName
    local oldCatalog = NS.GetLocalCatalog()
    local oldHash = charDB.catalogHash or NS.ComputeCatalogHash(oldCatalog)

    local now = nowTime()
    local profRecipesMap = {}
    for i = 1, #scannedRecipes do
        local item = scannedRecipes[i]
        local prev = oldCatalog[item.name]
        profRecipesMap[item.name] = {
            name = item.name,
            profession = normProf,
            link = item.link or (prev and prev.link),
            reagents = normalizeReagentsList(item.reagents),
            addedAt = (prev and prev.addedAt and prev.addedAt > 0) and prev.addedAt or now,
        }
    end

    charDB.professions[normProf] = {
        recipes = profRecipesMap,
        scannedAt = now,
    }
    charDB.lastFullScan = now

    local newCatalog, newHash = NS.HydrateLocalCatalogToShard()
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()
    if me then
        local rec = ensureCrafterRecord(me)
        rec.profession = normProf
        rec.professions[normProf] = true
    end

    if not forceBroadcast and newHash == oldHash then
        -- Zero spam on repeated profession window opens!
        notifyUpdated()
        return 0
    end

    charDB.catalogRev = (charDB.catalogRev or 0) + 1
    charDB.catalogHash = newHash
    if me then
        local rec = ensureCrafterRecord(me)
        rec.catalogHash = newHash
        rec.catalogRev = charDB.catalogRev
    end

    -- Compute delta of only newly added or modified recipes
    local changed = {}
    for rName, entry in pairs(profRecipesMap) do
        local oldEntry = oldCatalog[rName]
        local isChanged = forceBroadcast or (oldEntry == nil)
        if not isChanged then
            local oldKey = NS.ComputeCatalogHash({ [rName] = oldEntry })
            local newKey = NS.ComputeCatalogHash({ [rName] = entry })
            if oldKey ~= newKey then
                isChanged = true
            end
        end
        if isChanged then
            changed[rName] = entry
        end
    end

    local queued = queueCatalogEntries(changed, "BROADCAST", nil)
    -- Also push updated HB with new hash
    local mapID, x, y = NS.GetPlayerLocation()
    NS.EnqueuePacket(string.format("HB:%d:%.4f:%.4f:%s:%d", mapID, x, y, newHash, charDB.catalogRev), "BROADCAST", nil, "HB")

    notifyUpdated()
    return queued
end

function NS.ScanTradeSkill(forceBroadcast)
    if type(GetNumTradeSkills) ~= "function" or type(GetTradeSkillInfo) ~= "function" then
        return 0
    end

    local numSkills = GetNumTradeSkills() or 0
    if numSkills <= 0 then
        return 0
    end

    local profName = "TradeSkill"
    if type(GetTradeSkillLine) == "function" then
        local lineName = GetTradeSkillLine()
        if type(lineName) == "string" and lineName ~= "" and lineName ~= "UNKNOWN" then
            profName = lineName
        end
    end

    local recipes = {}
    local seen = {}
    for i = 1, numSkills do
        local skillName, skillType = GetTradeSkillInfo(i)
        if type(skillName) == "string" and skillName ~= "" and skillType ~= "header" and skillType ~= "subheader" then
            local clean = sanitizeRecipeName(skillName)
            if clean ~= "" and not seen[clean] then
                seen[clean] = true
                local link
                if type(GetTradeSkillRecipeLink) == "function" then
                    link = GetTradeSkillRecipeLink(i)
                end
                if (not link or link == "") and type(GetTradeSkillItemLink) == "function" then
                    link = GetTradeSkillItemLink(i)
                end

                local reagents = {}
                if type(GetTradeSkillNumReagents) == "function" and type(GetTradeSkillReagentInfo) == "function" then
                    local numReagents = GetTradeSkillNumReagents(i) or 0
                    for j = 1, numReagents do
                        local rName, _, rCount = GetTradeSkillReagentInfo(i, j)
                        if type(rName) == "string" and rName ~= "" then
                            reagents[#reagents + 1] = {
                                name = sanitizeReagentName(rName),
                                count = math.max(1, tonumber(rCount) or 1),
                            }
                        end
                    end
                end

                recipes[#recipes + 1] = {
                    name = clean,
                    link = link,
                    reagents = reagents,
                }
            end
        end
    end

    if #recipes == 0 then
        return 0
    end
    return commitScannedProfession(profName, recipes, forceBroadcast)
end

function NS.ScanCraft(forceBroadcast)
    if type(GetNumCrafts) ~= "function" or type(GetCraftInfo) ~= "function" then
        return 0
    end

    local numCrafts = GetNumCrafts() or 0
    if numCrafts <= 0 then
        return 0
    end

    local profName = "Enchanting"
    if type(GetCraftDisplaySkillLine) == "function" then
        local lineName = GetCraftDisplaySkillLine()
        if type(lineName) == "string" and lineName ~= "" and lineName ~= "UNKNOWN" then
            profName = lineName
        end
    end

    local recipes = {}
    local seen = {}
    for i = 1, numCrafts do
        local craftName, craftSubSpellName, craftType = GetCraftInfo(i)
        if type(craftName) == "string" and craftName ~= ""
            and craftType ~= "header"
            and craftType ~= "subheader"
            and craftSubSpellName ~= "header"
        then
            local clean = sanitizeRecipeName(craftName)
            if clean ~= "" and not seen[clean] then
                seen[clean] = true
                local link
                if type(GetCraftRecipeLink) == "function" then
                    link = GetCraftRecipeLink(i)
                end
                if (not link or link == "") and type(GetCraftItemLink) == "function" then
                    link = GetCraftItemLink(i)
                end

                local reagents = {}
                if type(GetCraftNumReagents) == "function" and type(GetCraftReagentInfo) == "function" then
                    local numReagents = GetCraftNumReagents(i) or 0
                    for j = 1, numReagents do
                        local rName, _, rCount = GetCraftReagentInfo(i, j)
                        if type(rName) == "string" and rName ~= "" then
                            reagents[#reagents + 1] = {
                                name = sanitizeReagentName(rName),
                                count = math.max(1, tonumber(rCount) or 1),
                            }
                        end
                    end
                end

                recipes[#recipes + 1] = {
                    name = clean,
                    link = link,
                    reagents = reagents,
                }
            end
        end
    end

    if #recipes == 0 then
        return 0
    end
    return commitScannedProfession(profName, recipes, forceBroadcast)
end

function NS.ScanOpenProfession(forceBroadcast)
    local queued = 0
    queued = queued + NS.ScanTradeSkill(forceBroadcast)
    queued = queued + NS.ScanCraft(forceBroadcast)
    return queued
end

-- ============================================================================
-- Manual / Shift-Click Recipe Linking
-- ============================================================================

function NS.LinkRecipe(recipeInput, profession, reagentsInput)
    NS.EnsureDB()
    local charDB = NS.EnsureCharDB()

    local cleanName, rawLink, linkType = NS.ExtractLinkInfo(recipeInput)
    if cleanName == "" then
        return false, "Invalid recipe name or link."
    end

    local cat = getCatalogBackfill(cleanName)
    local normProf = NS.NormalizeProfession and NS.NormalizeProfession(profession)
    if not normProf or normProf == "" then
        if cat and type(cat.profession) == "string" and cat.profession ~= "" then
            normProf = cat.profession
        elseif linkType == "enchant" then
            normProf = "Enchanting"
        else
            local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()
            local shard = NS.GetActiveShard()
            local existingCrafter = me and shard.crafters[me]
            if existingCrafter and type(existingCrafter.profession) == "string" and existingCrafter.profession ~= "" then
                normProf = existingCrafter.profession
            else
                normProf = "Blacksmithing"
            end
        end
    end

    local reagents = NS.ParseReagentsText(reagentsInput)
    local now = nowTime()
    local existing = charDB.linkedRecipes[cleanName]
    local finalReagents = (#reagents > 0) and reagents or ((existing and existing.reagents) or {})
    if #finalReagents == 0 and cat and type(cat.reagents) == "table" and #cat.reagents > 0 then
        finalReagents = normalizeReagentsList(cat.reagents)
    end
    local entry = {
        name = cleanName,
        profession = normProf,
        link = rawLink or (existing and existing.link),
        reagents = finalReagents,
        spellID = (existing and existing.spellID) or (cat and cat.spellID) or nil,
        itemID = (existing and existing.itemID) or (cat and cat.itemID) or nil,
        addedAt = (existing and existing.addedAt and existing.addedAt > 0) and existing.addedAt or now,
    }

    charDB.linkedRecipes[cleanName] = entry
    charDB.catalogRev = (charDB.catalogRev or 0) + 1
    local _, newHash = NS.HydrateLocalCatalogToShard()
    charDB.catalogHash = newHash

    -- Push compact delta for this recipe + updated HB
    queueCatalogEntries({ [cleanName] = entry }, "BROADCAST", nil)
    local mapID, x, y = NS.GetPlayerLocation()
    NS.EnqueuePacket(string.format("HB:%d:%.4f:%.4f:%s:%d", mapID, x, y, newHash, charDB.catalogRev), "BROADCAST", nil, "HB")

    notifyUpdated()
    return true, entry
end

function NS.UnlinkRecipe(recipeKey)
    NS.EnsureDB()
    local charDB = NS.EnsureCharDB()
    local target = trim(tostring(recipeKey or ""))
    if target == "" then
        return false, "not_found"
    end

    local foundKey = nil
    if charDB.linkedRecipes[target] then
        foundKey = target
    else
        local targetLower = target:lower()
        for k in pairs(charDB.linkedRecipes) do
            if k:lower() == targetLower then
                foundKey = k
                break
            end
        end
    end

    if not foundKey then
        return false, "not_found"
    end

    charDB.linkedRecipes[foundKey] = nil
    charDB.catalogRev = (charDB.catalogRev or 0) + 1
    local _, newHash = NS.HydrateLocalCatalogToShard()
    charDB.catalogHash = newHash

    local mapID, x, y = NS.GetPlayerLocation()
    NS.EnqueuePacket(string.format("HB:%d:%.4f:%.4f:%s:%d", mapID, x, y, newHash, charDB.catalogRev), "BROADCAST", nil, "HB")

    notifyUpdated()
    return true, foundKey
end

-- ============================================================================
-- Guild Roster Online/Offline Reconciliation
-- ============================================================================

function NS.ReconcileGuildRoster(now)
    if type(GetNumGuildMembers) ~= "function" or type(GetGuildRosterInfo) ~= "function" then
        return 0
    end
    local shard = NS.GetActiveShard()
    local numMembers = GetNumGuildMembers() or 0
    local currentTime = now or nowTime()
    local updated = 0

    for i = 1, numMembers do
        local fullName, _, _, _, _, zone, _, _, isOnline = GetGuildRosterInfo(i)
        if type(fullName) == "string" and fullName ~= "" then
            local norm = NS.NormalizeName and NS.NormalizeName(fullName)
            if norm and type(shard.crafters[norm]) == "table" then
                local rec = shard.crafters[norm]
                local prevOnline = rec.online
                if isOnline then
                    rec.online = true
                    rec.lastSeen = currentTime
                    if type(zone) == "string" and zone ~= "" then
                        rec.zoneName = zone
                    end
                else
                    rec.online = false
                end
                if prevOnline ~= rec.online then
                    updated = updated + 1
                end
            end
        end
    end

    if updated > 0 then
        notifyUpdated()
    end
    return updated
end

-- ============================================================================
-- Passive Trade Chat Parsing (Shard-Scoped)
-- ============================================================================

local TRADE_EXACT_KEYWORDS = {
    "lfw",
    "making",
    "free",
    "tip",
    "tips",
    "fee",
    "mats",
    "can make",
    "linked",
    "procs",
    "proc",
}

local TRADE_PREFIX_KEYWORDS = {
    "craft",
    "enchant",
}

local function stripLinksAndColors(msg)
    local stripped = msg:gsub("|c%x%x%x%x%x%x%x%x", "")
    stripped = stripped:gsub("|r", "")
    stripped = stripped:gsub("|H[^|]+|h%[[^%]]+%]|h", " ")
    stripped = stripped:gsub("|H[^|]+|h", " ")
    stripped = stripped:gsub("|h", " ")
    return stripped
end

local function hasCraftingIntent(msg)
    local plain = stripLinksAndColors(msg):lower()
    local padded = " " .. plain:gsub("[^%a%d]+", " ") .. " "

    for i = 1, #TRADE_EXACT_KEYWORDS do
        local kw = TRADE_EXACT_KEYWORDS[i]
        if padded:find(" " .. kw .. " ", 1, true) then
            return true
        end
    end

    for i = 1, #TRADE_PREFIX_KEYWORDS do
        local kw = TRADE_PREFIX_KEYWORDS[i]
        if padded:find(" " .. kw, 1, true) then
            return true
        end
    end

    return false
end

local function extractCraftLinks(msg)
    local results = {}
    local seen = {}
    for linkType, linkBody, linkName in msg:gmatch("|H(%a+):([^|]+)|h%[([^%]]+)%]|h") do
        local lt = linkType:lower()
        if lt == "item" or lt == "enchant" or lt == "spell" then
            local clean = sanitizeRecipeName(linkName)
            if clean ~= "" and not seen[clean] then
                seen[clean] = true
                results[#results + 1] = {
                    name = clean,
                    linkType = lt,
                    link = "|H" .. linkType .. ":" .. linkBody .. "|h[" .. linkName .. "]|h",
                }
            end
        end
    end
    return results
end

function NS.PruneExpiredTradeCrafters(now)
    local shard = NS.GetActiveShard()
    local currentTime = now or nowTime()
    local pruned = 0

    for normName, rec in pairs(shard.crafters) do
        if type(rec) == "table" and rec.source == "trade" then
            local age = currentTime - (rec.tradeSeen or 0)
            if age > NS.TRADE_WINDOW then
                shard.crafters[normName] = nil
                pruned = pruned + 1
            end
        end
    end

    if pruned > 0 then
        notifyUpdated()
    end
    return pruned
end

function NS.ParseTradeMessage(msg, sender, channelName, now)
    local db = NS.EnsureDB()
    local shard = NS.GetActiveShard()
    if not db.settings.parseTradeChat or not shard.settings.parseTradeChat then
        return false
    end
    if type(msg) ~= "string" or type(sender) ~= "string" or type(channelName) ~= "string" then
        return false
    end
    if not channelName:lower():find("trade", 1, true) then
        return false
    end
    if not hasCraftingIntent(msg) then
        return false
    end

    local links = extractCraftLinks(msg)
    if #links == 0 then
        return false
    end

    local normSender = NS.NormalizeName(sender)
    if not normSender then
        return false
    end

    local currentTime = now or nowTime()
    local existing = shard.crafters[normSender]

    if type(existing) == "table" and existing.source == "addon" then
        if type(existing.recipes) ~= "table" then
            existing.recipes = {}
        end
        local added = false
        for i = 1, #links do
            local rName = links[i].name
            if not existing.recipes[rName] then
                existing.recipes[rName] = true
                added = true
            end
            local cat = getCatalogBackfill(rName)
            local profGuess = (cat and cat.profession) or (links[i].linkType == "enchant" and "Enchanting") or existing.profession
            upsertShardRecipe(shard, rName, profGuess, links[i].link, nil, currentTime, cat and cat.spellID, cat and cat.itemID)
        end
        if added then
            notifyUpdated()
        end
        return true
    end

    local rec = ensureCrafterRecord(normSender)
    rec.source = "trade"
    rec.tradeSeen = currentTime
    for i = 1, #links do
        local rName = links[i].name
        rec.recipes[rName] = true
        local cat = getCatalogBackfill(rName)
        local profGuess = (cat and cat.profession) or (links[i].linkType == "enchant" and "Enchanting") or ""
        local rEntry = upsertShardRecipe(shard, rName, profGuess, links[i].link, nil, currentTime, cat and cat.spellID, cat and cat.itemID)
        if rEntry and rEntry.profession and rEntry.profession ~= "" then
            rec.professions[rEntry.profession] = true
            if not rec.profession or rec.profession == "" then
                rec.profession = rEntry.profession
            end
        end
    end

    notifyUpdated()
    return true
end

-- ============================================================================
-- Structured Spotlights (Main #1-#3, Per-Profession, New Recipes)
-- ============================================================================

local function sanitizeSpotField(val)
    local cleaned = trim(tostring(val or ""))
    cleaned = cleaned:gsub("[~;|^\r\n]", " ")
    return cleaned
end

local function parseTopRecipes(val)
    local out = {}
    if type(val) == "table" then
        for i = 1, #val do
            local s = sanitizeSpotField(val[i])
            if s ~= "" then
                out[#out + 1] = s
            end
        end
    elseif type(val) == "string" then
        for part in val:gmatch("[^,]+") do
            local s = sanitizeSpotField(part)
            if s ~= "" then
                out[#out + 1] = s
            end
        end
    end
    return out
end

function NS.SerializeStructuredSpotlights(spotlights)
    if type(spotlights) ~= "table" then
        return ""
    end
    local parts = {}

    if type(spotlights.main) == "table" then
        for slot = 1, 3 do
            local e = spotlights.main[slot]
            if type(e) == "table" and (e.player or e.norm) then
                local topStr = table.concat(parseTopRecipes(e.topRecipes), ",")
                parts[#parts + 1] = table.concat({
                    "M" .. tostring(slot),
                    sanitizeSpotField(e.player or e.norm),
                    sanitizeSpotField(e.profession or ""),
                    sanitizeSpotField(topStr),
                    sanitizeSpotField(e.note or ""),
                    tostring(tonumber(e.expires) or 0),
                }, "~")
            end
        end
    end

    if type(spotlights.byProfession) == "table" then
        local pKeys = {}
        for k in pairs(spotlights.byProfession) do
            pKeys[#pKeys + 1] = k
        end
        table.sort(pKeys)
        for i = 1, #pKeys do
            local prof = pKeys[i]
            local e = spotlights.byProfession[prof]
            if type(e) == "table" and (e.player or e.norm) then
                parts[#parts + 1] = table.concat({
                    "P",
                    sanitizeSpotField(prof),
                    sanitizeSpotField(e.player or e.norm),
                    sanitizeSpotField(e.note or ""),
                    tostring(tonumber(e.expires) or 0),
                }, "~")
            end
        end
    end

    if type(spotlights.newRecipes) == "table" then
        for i = 1, #spotlights.newRecipes do
            local e = spotlights.newRecipes[i]
            if type(e) == "table" and type(e.name) == "string" and trim(e.name) ~= "" then
                parts[#parts + 1] = table.concat({
                    "N",
                    sanitizeSpotField(e.name),
                    sanitizeSpotField(e.profession or ""),
                    tostring(tonumber(e.addedAt) or 0),
                }, "~")
            end
        end
    end

    return table.concat(parts, ";")
end

local function splitFields(str, sep)
    local fields = {}
    local start = 1
    while true do
        local idx = str:find(sep, start, true)
        if not idx then
            fields[#fields + 1] = str:sub(start)
            break
        end
        fields[#fields + 1] = str:sub(start, idx - 1)
        start = idx + #sep
    end
    return fields
end

function NS.ParseStructuredSpotlights(rawStr, now)
    local out = {
        main = {},
        byProfession = {},
        newRecipes = {},
    }
    if type(rawStr) ~= "string" or trim(rawStr) == "" then
        return out
    end

    local currentTime = now or nowTime()
    local records = splitFields(rawStr, ";")
    for i = 1, #records do
        local rec = trim(records[i])
        if rec ~= "" then
            local f = splitFields(rec, "~")
            local kind = f[1] or ""
            local slotNum = kind:match("^M([123])$")
            if slotNum then
                local slot = tonumber(slotNum)
                local player = trim(f[2] or "")
                local prof = (NS.NormalizeProfession and NS.NormalizeProfession(f[3] or "")) or trim(f[3] or "")
                local topRecipes = parseTopRecipes(f[4] or "")
                local note = trim(f[5] or "")
                local expires = tonumber(f[6]) or 0
                local norm = NS.NormalizeName and NS.NormalizeName(player)
                if norm and (expires == 0 or expires > currentTime) then
                    out.main[slot] = {
                        player = player,
                        norm = norm,
                        profession = prof,
                        topRecipes = topRecipes,
                        note = note,
                        expires = expires,
                    }
                end
            elseif kind == "P" then
                local prof = (NS.NormalizeProfession and NS.NormalizeProfession(f[2] or "")) or trim(f[2] or "")
                local player = trim(f[3] or "")
                local note = trim(f[4] or "")
                local expires = tonumber(f[5]) or 0
                local norm = NS.NormalizeName and NS.NormalizeName(player)
                if prof ~= "" and norm and (expires == 0 or expires > currentTime) then
                    out.byProfession[prof] = {
                        player = player,
                        norm = norm,
                        profession = prof,
                        note = note,
                        expires = expires,
                    }
                end
            elseif kind == "N" then
                local name = sanitizeRecipeName(f[2] or "")
                local prof = (NS.NormalizeProfession and NS.NormalizeProfession(f[3] or "")) or trim(f[3] or "")
                local addedAt = tonumber(f[4]) or currentTime
                if name ~= "" then
                    out.newRecipes[#out.newRecipes + 1] = {
                        name = name,
                        profession = prof,
                        addedAt = addedAt,
                    }
                end
            end
        end
    end

    return out
end

function NS.BuildSpotlightPackets(version, serialized)
    local ver = tonumber(version) or 0
    local body = tostring(serialized or "")
    local single = string.format("SPOT:%d|%s", ver, body)
    if #single <= MAX_PACKET_LEN then
        return { single }
    end

    local chunks = {}
    -- Estimate overhead for "SPOTC:<ver>:<idx>:<total>|"
    local maxPayload = MAX_PACKET_LEN - (#("SPOTC:" .. tostring(ver) .. ":99:99|"))
    if maxPayload < 20 then
        maxPayload = 20
    end

    local pos = 1
    while pos <= #body do
        chunks[#chunks + 1] = body:sub(pos, pos + maxPayload - 1)
        pos = pos + maxPayload
    end

    local total = #chunks
    local packets = {}
    for i = 1, total do
        packets[#packets + 1] = string.format("SPOTC:%d:%d:%d|%s", ver, i, total, chunks[i])
    end
    return packets
end

function NS.PruneExpiredSpotlights(now)
    local shard = NS.GetActiveShard()
    local currentTime = now or nowTime()
    local pruned = 0

    for slot = 1, 3 do
        local e = shard.spotlights.main[slot]
        if type(e) == "table" then
            local exp = tonumber(e.expires) or 0
            if exp > 0 and exp <= currentTime then
                shard.spotlights.main[slot] = nil
                pruned = pruned + 1
            end
        end
    end

    for prof, e in pairs(shard.spotlights.byProfession) do
        if type(e) == "table" then
            local exp = tonumber(e.expires) or 0
            if exp > 0 and exp <= currentTime then
                shard.spotlights.byProfession[prof] = nil
                pruned = pruned + 1
            end
        end
    end

    if pruned > 0 then
        notifyUpdated()
    end
    return pruned
end

function NS.GetActiveMainSpotlights(now)
    local shard = NS.GetActiveShard()
    local currentTime = now or nowTime()
    local out = {}
    for slot = 1, 3 do
        local e = shard.spotlights.main[slot]
        if type(e) == "table" and (e.norm or e.player) then
            local exp = tonumber(e.expires) or 0
            if exp > 0 and exp <= currentTime then
                shard.spotlights.main[slot] = nil
            else
                out[slot] = e
            end
        end
    end
    return out
end

function NS.GetActiveProfessionSpotlight(prof, now)
    local shard = NS.GetActiveShard()
    local currentTime = now or nowTime()
    if type(prof) ~= "string" or trim(prof) == "" then
        return nil
    end

    local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(prof)) or trim(prof)
    local entry = shard.spotlights.byProfession[normProf]
    if not entry then
        local lower = normProf:lower()
        for k, v in pairs(shard.spotlights.byProfession) do
            if tostring(k):lower() == lower then
                entry = v
                normProf = k
                break
            end
        end
    end

    if type(entry) ~= "table" then
        return nil
    end
    local exp = tonumber(entry.expires) or 0
    if exp > 0 and exp <= currentTime then
        shard.spotlights.byProfession[normProf] = nil
        return nil
    end
    return entry
end

function NS.GetNewRecipesSpotlight(limit, now)
    local shard = NS.GetActiveShard()
    local maxItems = tonumber(limit) or 5
    local results = {}

    if type(shard.spotlights.newRecipes) == "table" and #shard.spotlights.newRecipes > 0 then
        for i = 1, math.min(maxItems, #shard.spotlights.newRecipes) do
            local e = shard.spotlights.newRecipes[i]
            if type(e) == "table" and type(e.name) == "string" and e.name ~= "" then
                results[#results + 1] = {
                    name = e.name,
                    profession = e.profession or "",
                    addedAt = tonumber(e.addedAt) or 0,
                    curated = true,
                }
            end
        end
        if #results > 0 then
            return results
        end
    end

    -- Fallback: shard's most recently added recipes
    local all = {}
    for rName, rData in pairs(shard.recipes or {}) do
        if type(rData) == "table" then
            all[#all + 1] = {
                name = rData.name or rName,
                profession = rData.profession or "",
                addedAt = tonumber(rData.addedAt) or 0,
                curated = false,
            }
        end
    end
    table.sort(all, function(a, b)
        if a.addedAt ~= b.addedAt then
            return a.addedAt > b.addedAt
        end
        return a.name < b.name
    end)

    for i = 1, math.min(maxItems, #all) do
        results[#results + 1] = all[i]
    end
    return results
end

function NS.IsCrafterSpotlighted(name, prof, now)
    local norm = NS.NormalizeName and NS.NormalizeName(name)
    if not norm then
        return false, nil
    end
    local currentTime = now or nowTime()

    local mains = NS.GetActiveMainSpotlights(currentTime)
    for slot = 1, 3 do
        local e = mains[slot]
        if e and (e.norm == norm or (NS.NormalizeName(e.player) == norm)) then
            return true, e
        end
    end

    if type(prof) == "string" and trim(prof) ~= "" then
        local pSpot = NS.GetActiveProfessionSpotlight(prof, currentTime)
        if pSpot and (pSpot.norm == norm or (NS.NormalizeName(pSpot.player) == norm)) then
            return true, pSpot
        end
    else
        local shard = NS.GetActiveShard()
        for pName in pairs(shard.spotlights.byProfession or {}) do
            local pSpot = NS.GetActiveProfessionSpotlight(pName, currentTime)
            if pSpot and (pSpot.norm == norm or (NS.NormalizeName(pSpot.player) == norm)) then
                return true, pSpot
            end
        end
    end

    return false, nil
end

function NS.SetMainSpotlight(slot, entry)
    if not NS.IsLocalAdmin or not NS.IsLocalAdmin() then
        return false, "Unauthorized: local player is not a ProfDir admin for this shard."
    end
    local s = tonumber(slot)
    if s ~= 1 and s ~= 2 and s ~= 3 then
        return false, "Main spotlight slot must be 1, 2, or 3."
    end
    local shard = NS.GetActiveShard()
    if entry == nil then
        shard.spotlights.main[s] = nil
        notifyUpdated()
        return true
    end
    if type(entry) ~= "table" or type(entry.player) ~= "string" or trim(entry.player) == "" then
        return false, "Main spotlight entry requires a valid player name."
    end
    local norm = NS.NormalizeName(entry.player)
    if not norm then
        return false, "Invalid player name."
    end
    shard.spotlights.main[s] = {
        player = trim(entry.player),
        norm = norm,
        profession = (NS.NormalizeProfession and NS.NormalizeProfession(entry.profession)) or trim(entry.profession or ""),
        topRecipes = parseTopRecipes(entry.topRecipes),
        note = sanitizeSpotField(entry.note or ""),
        expires = tonumber(entry.expires) or 0,
    }
    notifyUpdated()
    return true, shard.spotlights.main[s]
end

function NS.SetProfessionSpotlight(prof, entry)
    if not NS.IsLocalAdmin or not NS.IsLocalAdmin() then
        return false, "Unauthorized: local player is not a ProfDir admin for this shard."
    end
    local normProf = NS.NormalizeProfession and NS.NormalizeProfession(prof)
    if not normProf or normProf == "" then
        return false, "Valid profession required."
    end
    local shard = NS.GetActiveShard()
    if entry == nil then
        shard.spotlights.byProfession[normProf] = nil
        notifyUpdated()
        return true
    end
    if type(entry) ~= "table" or type(entry.player) ~= "string" or trim(entry.player) == "" then
        return false, "Profession spotlight entry requires a valid player name."
    end
    local norm = NS.NormalizeName(entry.player)
    if not norm then
        return false, "Invalid player name."
    end
    shard.spotlights.byProfession[normProf] = {
        player = trim(entry.player),
        norm = norm,
        profession = normProf,
        note = sanitizeSpotField(entry.note or ""),
        expires = tonumber(entry.expires) or 0,
    }
    notifyUpdated()
    return true, shard.spotlights.byProfession[normProf]
end

function NS.SetNewRecipesSpotlight(list)
    if not NS.IsLocalAdmin or not NS.IsLocalAdmin() then
        return false, "Unauthorized: local player is not a ProfDir admin for this shard."
    end
    local shard = NS.GetActiveShard()
    local normalized = {}
    local now = nowTime()
    if type(list) == "table" then
        for i = 1, #list do
            local item = list[i]
            if type(item) == "string" then
                local clean = sanitizeRecipeName(item)
                if clean ~= "" then
                    local existing = shard.recipes[clean]
                    normalized[#normalized + 1] = {
                        name = clean,
                        profession = (existing and existing.profession) or "",
                        addedAt = now,
                    }
                end
            elseif type(item) == "table" and type(item.name) == "string" then
                local clean = sanitizeRecipeName(item.name)
                if clean ~= "" then
                    normalized[#normalized + 1] = {
                        name = clean,
                        profession = (NS.NormalizeProfession and NS.NormalizeProfession(item.profession)) or trim(item.profession or ""),
                        addedAt = tonumber(item.addedAt) or now,
                    }
                end
            end
        end
    end
    shard.spotlights.newRecipes = normalized
    notifyUpdated()
    return true, normalized
end

function NS.BroadcastAllSpotlights(targetChatType, targetPlayer)
    if not NS.IsLocalAdmin or not NS.IsLocalAdmin() then
        return false, "Unauthorized: local player is not a ProfDir admin for this shard."
    end
    local shard = NS.GetActiveShard()
    NS.PruneExpiredSpotlights()

    local ver = (shard.spotVersion or 0) + 1
    if targetChatType == "WHISPER" then
        -- Answering a peer REQ: resend current committed version without bumping
        ver = shard.spotVersion or 0
        if ver <= 0 then
            return false, "No spotlights to send."
        end
    else
        shard.spotVersion = ver
    end

    local serialized = NS.SerializeStructuredSpotlights(shard.spotlights)
    local packets = NS.BuildSpotlightPackets(ver, serialized)
    for i = 1, #packets do
        NS.EnqueuePacket(packets[i], targetChatType or "BROADCAST", targetPlayer, "SPOT:" .. tostring(ver) .. ":" .. tostring(i))
    end

    notifyUpdated()
    return true, ver, #packets
end

-- ============================================================================
-- Incoming Addon Message Handler
-- ============================================================================

local function applyIncomingSpotlights(shard, ver, bodyStr, now)
    shard.spotVersion = ver
    shard.spotlights = NS.ParseStructuredSpotlights(bodyStr, now)
    notifyUpdated()
    return true
end

function NS.HandleAddonMessage(prefix, message, channel, sender)
    if prefix ~= PREFIX then
        return false
    end
    if type(message) ~= "string" or type(sender) ~= "string" then
        return false
    end

    local normSender = NS.NormalizeName(sender)
    if not normSender then
        return false
    end

    local shard = NS.GetActiveShard()
    local now = nowTime()
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()

    -- 1. Heartbeat: HB:<mapID>:<x>:<y>:<catalogHash>:<rev> (or legacy 3-field HB:<mapID>:<x>:<y>)
    local mapStr, xStr, yStr, hashStr, revStr = message:match("^HB:(%-?%d+):([%d%.%-]+):([%d%.%-]+):([^:]*):(%d+)$")
    if not mapStr then
        mapStr, xStr, yStr = message:match("^HB:(%-?%d+):([%d%.%-]+):([%d%.%-]+)$")
        hashStr = ""
        revStr = "0"
    end
    if mapStr then
        local rec = ensureCrafterRecord(normSender)
        local prevHash = rec.catalogHash or ""
        rec.source = "addon"
        rec.online = true
        rec.zoneID = tonumber(mapStr) or 0
        rec.x = tonumber(xStr) or 0
        rec.y = tonumber(yStr) or 0
        rec.lastSeen = now
        rec.catalogRev = tonumber(revStr) or rec.catalogRev or 0

        local incomingHash = trim(hashStr or "")
        if incomingHash ~= "" then
            rec.advertisedHash = incomingHash
            if normSender ~= me then
                local needsSync = (prevHash ~= incomingHash) or (not hasAnyKey(rec.recipes))
                if needsSync and requestedHashByPeer[normSender] ~= incomingHash then
                    requestedHashByPeer[normSender] = incomingHash
                    NS.EnqueuePacket("NEED:" .. normSender, "WHISPER", sender, "NEED:" .. normSender .. ":" .. incomingHash)
                end
            end
        end

        notifyUpdated()
        return true
    end

    -- 2. Logout: BYE:
    if message == "BYE:" then
        local rec = shard.crafters[normSender]
        if type(rec) == "table" then
            rec.online = false
            rec.lastLogout = now
            notifyUpdated()
        end
        return true
    end

    -- 3. Targeted catalog pull: NEED:<normName>
    local needTarget = message:match("^NEED:(.+)$")
    if needTarget then
        local normTarget = NS.NormalizeName(needTarget)
        if not me or (normTarget and normTarget ~= me) then
            return false
        end
        local catalog = NS.GetLocalCatalog()
        if hasAnyKey(catalog) then
            queueCatalogEntries(catalog, "WHISPER", sender)
        end
        return true
    end

    -- 4. Spotlight request: REQ:<peerSpotVersion>
    local peerSpotVerStr = message:match("^REQ:(%d+)$")
    if peerSpotVerStr then
        local peerSpotVer = tonumber(peerSpotVerStr) or 0
        if NS.IsLocalAdmin and NS.IsLocalAdmin() and (shard.spotVersion or 0) > peerSpotVer and normSender ~= me then
            NS.BroadcastAllSpotlights("WHISPER", sender)
            return true
        end
        return true
    end

    -- 5. Recipes: REC:<prof>^<r1>|<r2>... or legacy REC:<r1>|<r2>...
    local recBody = message:match("^REC:(.+)$")
    if recBody then
        local rec = ensureCrafterRecord(normSender)
        rec.source = "addon"
        rec.online = true
        rec.lastSeen = now

        local profPart, listPart = recBody:match("^([^%^]*)%^(.+)$")
        local prof = nil
        if profPart and listPart then
            prof = (NS.NormalizeProfession and NS.NormalizeProfession(profPart)) or trim(profPart)
            recBody = listPart
            if prof and prof ~= "" then
                rec.professions[prof] = true
                if not rec.profession or rec.profession == "" then
                    rec.profession = prof
                end
            end
        end

        for rName in recBody:gmatch("[^|]+") do
            local clean = sanitizeRecipeName(rName)
            if clean ~= "" then
                rec.recipes[clean] = true
                local rEntry = upsertShardRecipe(shard, clean, prof, nil, nil, now)
                if rEntry and rEntry.profession and rEntry.profession ~= "" then
                    rec.professions[rEntry.profession] = true
                    if not rec.profession or rec.profession == "" then
                        rec.profession = rEntry.profession
                    end
                end
            end
        end

        if rec.advertisedHash and rec.advertisedHash ~= "" then
            rec.catalogHash = rec.advertisedHash
        end

        notifyUpdated()
        return true
    end

    -- 6. Reagents: MAT:<recipe>^<m1>*<c1>~... or continuation MAT+:<recipe>^...
    local isAppend = false
    local matRecipe, matBody = message:match("^MAT%+:([^%^]+)%^(.+)$")
    if matRecipe then
        isAppend = true
    else
        matRecipe, matBody = message:match("^MAT:([^%^]+)%^(.+)$")
    end
    if matRecipe and matBody then
        local cleanRecipe = sanitizeRecipeName(matRecipe)
        if cleanRecipe ~= "" then
            local incoming = {}
            for pairStr in matBody:gmatch("[^~]+") do
                local mName, mCount = pairStr:match("^([^%*]+)%*(%d+)$")
                if mName and mCount then
                    incoming[#incoming + 1] = {
                        name = sanitizeReagentName(mName),
                        count = math.max(1, tonumber(mCount) or 1),
                    }
                end
            end

            local rEntry = upsertShardRecipe(shard, cleanRecipe, nil, nil, nil, now)
            if rEntry then
                if isAppend and type(rEntry.reagents) == "table" then
                    local merged = {}
                    local seen = {}
                    for i = 1, #rEntry.reagents do
                        local m = rEntry.reagents[i]
                        merged[#merged + 1] = m
                        seen[m.name:lower()] = true
                    end
                    for i = 1, #incoming do
                        if not seen[incoming[i].name:lower()] then
                            merged[#merged + 1] = incoming[i]
                            seen[incoming[i].name:lower()] = true
                        end
                    end
                    rEntry.reagents = merged
                else
                    rEntry.reagents = normalizeReagentsList(incoming)
                end
            end
            notifyUpdated()
            return true
        end
    end

    -- 7. Single-packet Structured Spotlights: SPOT:<ver>|<body...>
    local verStr, entriesStr = message:match("^SPOT:(%d+)|(.*)$")
    if verStr then
        if not NS.IsAdmin or not NS.IsAdmin(sender) then
            return false
        end
        local ver = tonumber(verStr)
        if not ver or ver <= (shard.spotVersion or 0) then
            return false
        end
        return applyIncomingSpotlights(shard, ver, entriesStr, now)
    end

    -- 8. Multi-packet Structured Spotlights: SPOTC:<ver>:<idx>:<total>|<chunk>
    local cVerStr, cIdxStr, cTotStr, cBody = message:match("^SPOTC:(%d+):(%d+):(%d+)|(.*)$")
    if cVerStr then
        if not NS.IsAdmin or not NS.IsAdmin(sender) then
            return false
        end
        local ver = tonumber(cVerStr)
        local idx = tonumber(cIdxStr)
        local total = tonumber(cTotStr)
        if not ver or not idx or not total or idx < 1 or idx > total or total > 50 then
            return false
        end
        if ver <= (shard.spotVersion or 0) then
            return false
        end

        local bufKey = normSender .. ":" .. tostring(ver)
        local buf = spotChunkBuffers[bufKey]
        if not buf or buf.total ~= total then
            buf = { total = total, received = 0, parts = {} }
            spotChunkBuffers[bufKey] = buf
        end
        if not buf.parts[idx] then
            buf.received = buf.received + 1
        end
        buf.parts[idx] = cBody

        if buf.received >= buf.total then
            local full = {}
            for i = 1, buf.total do
                full[i] = buf.parts[i] or ""
            end
            spotChunkBuffers[bufKey] = nil
            return applyIncomingSpotlights(shard, ver, table.concat(full), now)
        end
        return true
    end

    return false
end

-- ============================================================================
-- Manual Sync Trigger & Lifecycle Events
-- ============================================================================

function NS.TriggerManualSync()
    local db = NS.EnsureDB()
    local shard, shardKey = NS.GetActiveShard()
    registerPrefix()
    if db.settings.autoJoinChannel and shard.settings.autoJoinChannel then
        NS.JoinDirectoryChannel()
    end

    local scannedPackets = NS.ScanOpenProfession(false)
    local _, catalogHash = NS.HydrateLocalCatalogToShard()
    NS.PruneExpiredTradeCrafters()
    NS.PruneExpiredSpotlights()
    NS.ReconcileGuildRoster()
    NS.SendHeartbeat()
    NS.SendSpotlightRequest(true)
    notifyUpdated()

    return {
        shardKey = shardKey,
        scannedPackets = scannedPackets,
        catalogHash = catalogHash,
        queueLength = NS.GetSendQueueLength(),
    }
end

local function startHeartbeatTicker()
    if heartbeatTicker then
        return
    end
    if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        heartbeatTicker = C_Timer.NewTicker(NS.HEARTBEAT_INTERVAL, function()
            NS.PruneExpiredTradeCrafters()
            NS.PruneExpiredSpotlights()
            NS.ReconcileGuildRoster()
            NS.SendHeartbeat()
        end)
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:RegisterEvent("GUILD_ROSTER_UPDATE")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")
eventFrame:RegisterEvent("TRADE_SKILL_SHOW")
eventFrame:RegisterEvent("CRAFT_SHOW")
eventFrame:RegisterEvent("CHAT_MSG_CHANNEL")

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local loadedName = ...
        if loadedName == NS.ADDON_NAME then
            NS.EnsureDB()
            registerPrefix()
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        local db = NS.EnsureDB()
        local shard = NS.GetActiveShard()
        registerPrefix()

        -- Tier-2 external companion/API signed snapshot import (if present)
        if type(ProfDirSnapshot) == "table" and type(NS.ImportSignedSnapshot) == "function" then
            NS.ImportSignedSnapshot(ProfDirSnapshot)
        end

        if db.settings.autoJoinChannel and shard.settings.autoJoinChannel then
            NS.JoinDirectoryChannel()
        end
        NS.HydrateLocalCatalogToShard()
        NS.PruneExpiredTradeCrafters()
        NS.PruneExpiredSpotlights()
        NS.ReconcileGuildRoster()
        NS.SendHeartbeat()
        NS.SendSpotlightRequest(false)
        startHeartbeatTicker()
        if type(NS.RefreshMyProfessionButtons) == "function" then
            NS.RefreshMyProfessionButtons()
        end
    elseif event == "PLAYER_LOGOUT" then
        NS.SendLogout()
    elseif event == "GUILD_ROSTER_UPDATE" then
        NS.ReconcileGuildRoster()
    elseif event == "CHAT_MSG_ADDON" then
        local prefix, message, channel, sender = ...
        NS.HandleAddonMessage(prefix, message, channel, sender)
    elseif event == "TRADE_SKILL_SHOW" then
        NS.ScanTradeSkill()
    elseif event == "CRAFT_SHOW" then
        NS.ScanCraft()
    elseif event == "CHAT_MSG_CHANNEL" then
        local msg, sender, _, channelName, _, _, _, _, channelBaseName = ...
        local targetChannel = channelBaseName
        if type(targetChannel) ~= "string" or targetChannel == "" then
            targetChannel = channelName
        end
        NS.ParseTradeMessage(msg, sender, targetChannel)
    end
end)

NS.SyncFrame = eventFrame
return NS
