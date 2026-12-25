local ADDON_NAME, NS = ...
if type(NS) ~= "table" then
    NS = {}
end

local PREFIX = NS.PREFIX or "ZTRDIR"
local MAX_PACKET_LEN = NS.MAX_PACKET_LEN or 200
local SEND_QUEUE_INTERVAL = NS.SEND_QUEUE_INTERVAL or 0.35
local REQ_DEBOUNCE_WINDOW = NS.REQ_DEBOUNCE_WINDOW or 120
local DREQ_DEBOUNCE_WINDOW = NS.DREQ_DEBOUNCE_WINDOW or 60
local SENDER_DEBOUNCE_WINDOW = NS.SENDER_DEBOUNCE_WINDOW or 60
local MAX_RELAY_CRAFTERS = NS.MAX_RELAY_CRAFTERS or 25
local MAX_SEND_QUEUE = NS.MAX_SEND_QUEUE or 120
local ACTIVE_PEER_TTL = 1200

local prefixRegistered = false
local channelFiltersInstalled = false
local heartbeatTicker = nil
local heartbeatTimerHandle = nil
local loginDreqTimerHandle = nil
local sendQueueTicker = nil
local sendQueue = {}
local sendQueueKeys = {}
local lastReqSentAt = 0
local lastDreqSentAt = 0
local requestedHashByPeer = {}
local spotChunkBuffers = {}
local signedSpotChunkBuffers = {}
local lastSpotRelayByPeer = {}
local lastSpotRelayVerByPeer = {}
local activePeersSeen = {}
local lastIncomingDreqBySender = {}
local lastIncomingReqBySender = {}
local lastIncomingNeedBySender = {}
local pendingDirectoryReplies = {}
local guildRelayedSpotVersion = {}
local pendingGuildSpotRelay = nil
local latestSeenVersion = nil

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

local function printSyncMsg(text)
    if type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[ZT-realm-dir]|r " .. tostring(text))
    elseif type(print) == "function" then
        print("[ZT-realm-dir] " .. tostring(text))
    end
end

local function parseSemVer(v)
    if type(v) ~= "string" then
        return nil
    end
    local cleaned = trim(v):gsub("^[vV]", "")
    local maj, min, pat = cleaned:match("^(%d+)%.(%d+)%.(%d+)$")
    if not maj then
        maj, min = cleaned:match("^(%d+)%.(%d+)$")
        pat = "0"
    end
    if not maj then
        return nil
    end
    local n1, n2, n3 = tonumber(maj), tonumber(min), tonumber(pat)
    return n1, n2, n3, string.format("%d.%d.%d", n1, n2, n3)
end

function NS.CompareSemVer(a, b)
    local a1, a2, a3 = parseSemVer(a)
    local b1, b2, b3 = parseSemVer(b)
    if not a1 or not b1 then
        return 0
    end
    if a1 ~= b1 then return (a1 > b1) and 1 or -1 end
    if a2 ~= b2 then return (a2 > b2) and 1 or -1 end
    if a3 ~= b3 then return (a3 > b3) and 1 or -1 end
    return 0
end

function NS.GetLatestSeenVersion()
    return latestSeenVersion or NS.VERSION or "0.8.0"
end

function NS.HasUpdateAvailable()
    if not latestSeenVersion then
        return false
    end
    return NS.CompareSemVer(latestSeenVersion, NS.VERSION or "0.8.0") > 0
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
    if type(shard.signedSpotBlob) ~= "table" then
        shard.signedSpotBlob = nil
    end
    if type(shard.snapshotMeta) ~= "table" then
        shard.snapshotMeta = { version = 0 }
    elseif type(shard.snapshotMeta.version) ~= "number" then
        shard.snapshotMeta.version = 0
    end
    if type(shard.adminTips) ~= "table" then
        shard.adminTips = {}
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
    if type(ZTRealmDirCharDB) ~= "table" then
        ZTRealmDirCharDB = {}
    end
    if type(ZTRealmDirCharDB.professions) ~= "table" then
        ZTRealmDirCharDB.professions = {}
    end
    if type(ZTRealmDirCharDB.linkedRecipes) ~= "table" then
        ZTRealmDirCharDB.linkedRecipes = {}
    end
    if type(ZTRealmDirCharDB.catalogHash) ~= "string" then
        ZTRealmDirCharDB.catalogHash = ""
    end
    if type(ZTRealmDirCharDB.catalogRev) ~= "number" then
        ZTRealmDirCharDB.catalogRev = 0
    end
    if type(ZTRealmDirCharDB.lastFullScan) ~= "number" then
        ZTRealmDirCharDB.lastFullScan = 0
    end
    if type(ZTRealmDirCharDB.tips) ~= "table" then
        ZTRealmDirCharDB.tips = {}
    end
    if type(ZTRealmDirCharDB.pendingTipReports) ~= "table" then
        ZTRealmDirCharDB.pendingTipReports = {}
    end
    if type(ZTRealmDirCharDB.nextTipId) ~= "number" or ZTRealmDirCharDB.nextTipId < 1 then
        ZTRealmDirCharDB.nextTipId = 1
    end
    if type(ZTRealmDirCharDB.createdByRecipe) ~= "table" then
        ZTRealmDirCharDB.createdByRecipe = {}
    end
    if type(ZTRealmDirCharDB.craftedLog) ~= "table" then
        ZTRealmDirCharDB.craftedLog = {}
    end
    return ZTRealmDirCharDB
end

function NS.GetActiveShard(shardKey)
    if type(ZTRealmDirDB) ~= "table" then
        ZTRealmDirDB = {}
    end
    if type(ZTRealmDirDB.shards) ~= "table" then
        ZTRealmDirDB.shards = {}
    end
    local key = shardKey or (NS.GetShardKey and NS.GetShardKey()) or "normal:horde"
    local shard = ZTRealmDirDB.shards[key]
    if type(shard) ~= "table" then
        shard = {}
        ZTRealmDirDB.shards[key] = shard
    end
    return ensureShardStructure(shard, key), key
end

function NS.EnsureDB()
    if type(ZTRealmDirDB) ~= "table" then
        ZTRealmDirDB = {}
    end
    if type(ZTRealmDirDB.shards) ~= "table" then
        ZTRealmDirDB.shards = {}
    end
    if type(ZTRealmDirDB.exportedSnapshots) ~= "table" then
        ZTRealmDirDB.exportedSnapshots = {}
    end
    if type(ZTRealmDirDB.settings) ~= "table" then
        ZTRealmDirDB.settings = {}
    end
    if ZTRealmDirDB.settings.autoJoinChannel == nil then
        ZTRealmDirDB.settings.autoJoinChannel = true
    end
    if ZTRealmDirDB.settings.parseTradeChat == nil then
        ZTRealmDirDB.settings.parseTradeChat = true
    end
    if ZTRealmDirDB.settings.enableAuctionator == nil then
        ZTRealmDirDB.settings.enableAuctionator = true
    end
    if ZTRealmDirDB.settings.showAuctionatorPrices == nil then
        ZTRealmDirDB.settings.showAuctionatorPrices = true
    end
    if ZTRealmDirDB.settings.shoppingListPrefix == nil then
        ZTRealmDirDB.settings.shoppingListPrefix = "ZT-realm-dir: "
    end
    if ZTRealmDirDB.settings.enableTooltips == nil then
        ZTRealmDirDB.settings.enableTooltips = true
    end
    if ZTRealmDirDB.settings.showMinimap == nil then
        ZTRealmDirDB.settings.showMinimap = true
    end

    NS.EnsureCharDB()
    NS.GetActiveShard()
    return ZTRealmDirDB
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

local function scheduleCancellableTimer(delaySeconds, callback)
    local handle = {
        cancelled = false,
        delay = delaySeconds,
        timer = nil,
    }
    local function wrapped()
        if handle.cancelled then
            return
        end
        callback()
    end
    if type(C_Timer) == "table" then
        if type(C_Timer.NewTimer) == "function" then
            handle.timer = C_Timer.NewTimer(delaySeconds, wrapped)
        elseif type(C_Timer.After) == "function" then
            handle.timer = C_Timer.After(delaySeconds, wrapped)
        end
    end
    return handle
end

local function cancelTimerHandle(handle)
    if type(handle) ~= "table" then
        return
    end
    handle.cancelled = true
    if type(handle.timer) == "table" and type(handle.timer.Cancel) == "function" then
        pcall(handle.timer.Cancel, handle.timer)
    end
end

local function isHighPriorityPayload(payload)
    if type(payload) ~= "string" then
        return false
    end
    if payload == "BYE:" then
        return true
    end
    if payload:sub(1, 3) == "HB:" then
        return true
    end
    if payload:sub(1, 7) == "DCLAIM:" then
        return true
    end
    return false
end

local function reindexSendQueueKeys()
    sendQueueKeys = {}
    for i = 1, #sendQueue do
        sendQueueKeys[sendQueue[i].key] = i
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

    local highPrio = isHighPriorityPayload(payload)
    local maxQ = NS.MAX_SEND_QUEUE or MAX_SEND_QUEUE
    if #sendQueue >= maxQ then
        if not highPrio then
            -- Gracefully shed excess low-priority relay packets when saturated
            return false
        end
        local evictIdx = nil
        for i = #sendQueue, 1, -1 do
            if not isHighPriorityPayload(sendQueue[i].payload) then
                evictIdx = i
                break
            end
        end
        if evictIdx then
            table.remove(sendQueue, evictIdx)
            reindexSendQueueKeys()
        else
            table.remove(sendQueue, 1)
            reindexSendQueueKeys()
        end
    end

    local item = {
        key = key,
        payload = payload,
        chatType = chatType,
        target = target,
    }
    if payload:sub(1, 7) == "DCLAIM:" then
        table.insert(sendQueue, 1, item)
        reindexSendQueueKeys()
    else
        local idx = #sendQueue + 1
        sendQueue[idx] = item
        sendQueueKeys[key] = idx
    end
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
        if type(IsInRaid) == "function" and IsInRaid() then
            if enqueueSingle(payload, "RAID", nil, dedupeKey) then
                queuedAny = true
            end
        elseif type(IsInGroup) == "function" and IsInGroup() then
            if enqueueSingle(payload, "PARTY", nil, dedupeKey) then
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
    lastDreqSentAt = 0
    requestedHashByPeer = {}
    spotChunkBuffers = {}
    signedSpotChunkBuffers = {}
    lastSpotRelayByPeer = {}
    lastSpotRelayVerByPeer = {}
    activePeersSeen = {}
    lastIncomingDreqBySender = {}
    lastIncomingReqBySender = {}
    lastIncomingNeedBySender = {}
    for k, entry in pairs(pendingDirectoryReplies) do
        cancelTimerHandle(entry.timer)
        pendingDirectoryReplies[k] = nil
    end
    guildRelayedSpotVersion = {}
    if pendingGuildSpotRelay then
        cancelTimerHandle(pendingGuildSpotRelay.timer)
        pendingGuildSpotRelay = nil
    end
    if heartbeatTimerHandle then
        cancelTimerHandle(heartbeatTimerHandle)
        heartbeatTimerHandle = nil
    end
    if loginDreqTimerHandle then
        cancelTimerHandle(loginDreqTimerHandle)
        loginDreqTimerHandle = nil
    end
    channelFiltersInstalled = false
    latestSeenVersion = nil
    NS.lastScanSummary = nil
    if type(NS.ResetTipsRuntime) == "function" then
        NS.ResetTipsRuntime()
    end
end

-- Legacy alias that routes through the rate-limited queue
function NS.SendPacket(payload, dedupeKey)
    return NS.EnqueuePacket(payload, "BROADCAST", nil, dedupeKey)
end

function NS.ShouldSuppressChannelMessage(channelName)
    if type(channelName) ~= "string" or channelName == "" then
        return false
    end
    local target = (NS.CUSTOM_CHANNEL_NAME or "ZTRealmDir"):lower()
    local cleaned = trim(channelName):lower()
    if cleaned == target then
        return true
    end
    local afterNum = cleaned:match("^%d+%.%s*(.+)$")
    if afterNum and afterNum == target then
        return true
    end
    return false
end

local function directoryChannelEventFilter(_, _, _, _, _, channelString, _, _, _, _, channelBaseName)
    if NS.ShouldSuppressChannelMessage(channelBaseName) or NS.ShouldSuppressChannelMessage(channelString) then
        return true
    end
    return false
end

function NS.SilenceDirectoryChannel()
    local chName = NS.CUSTOM_CHANNEL_NAME or "ZTRealmDir"
    if type(ChatFrame_RemoveChannel) == "function" then
        local numWindows = tonumber(NUM_CHAT_WINDOWS) or 10
        for i = 1, numWindows do
            local cf = _G["ChatFrame" .. tostring(i)]
            if cf then
                pcall(ChatFrame_RemoveChannel, cf, chName)
            end
        end
    end
    if not channelFiltersInstalled and type(ChatFrame_AddMessageEventFilter) == "function" then
        local filterEvents = {
            "CHAT_MSG_CHANNEL_JOIN",
            "CHAT_MSG_CHANNEL_LEAVE",
            "CHAT_MSG_CHANNEL_NOTICE",
            "CHAT_MSG_CHANNEL_NOTICE_USER",
        }
        for i = 1, #filterEvents do
            pcall(ChatFrame_AddMessageEventFilter, filterEvents[i], directoryChannelEventFilter)
        end
        channelFiltersInstalled = true
    end
    return true
end

function NS.JoinDirectoryChannel()
    if type(GetChannelName) == "function" then
        local existingId = GetChannelName(NS.CUSTOM_CHANNEL_NAME)
        if type(existingId) == "number" and existingId > 0 then
            NS.SilenceDirectoryChannel()
            return existingId, true
        end
    end

    if type(JoinTemporaryChannel) == "function" then
        JoinTemporaryChannel(NS.CUSTOM_CHANNEL_NAME)
    elseif type(JoinChannelByName) == "function" then
        JoinChannelByName(NS.CUSTOM_CHANNEL_NAME)
    else
        NS.SilenceDirectoryChannel()
        return nil, false
    end

    NS.SilenceDirectoryChannel()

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

    local function isKnownSpellID(spellID)
        if not spellID then
            return true
        end
        local checked = false
        local known = false
        if type(C_SpellBook) == "table" and type(C_SpellBook.IsSpellKnown) == "function" then
            local okK, resK = pcall(C_SpellBook.IsSpellKnown, spellID)
            if okK then
                checked = true
                if resK == true then
                    known = true
                end
            end
        end
        if type(IsPlayerSpell) == "function" then
            local okK, resK = pcall(IsPlayerSpell, spellID)
            if okK then
                checked = true
                if resK == true then
                    known = true
                end
            end
        end
        if (not checked) and type(IsSpellKnown) == "function" then
            local okK, resK = pcall(IsSpellKnown, spellID)
            if okK then
                checked = true
                if resK == true then
                    known = true
                end
            end
        end
        if checked then
            return known
        end
        return true
    end

    -- 1. GetProfessions() + GetProfessionInfo(idx) (if present)
    pcall(function()
        if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
            local p1, p2, arch, fish, cook, firstAid = GetProfessions()
            local slots = { p1, p2, arch, fish, cook, firstAid }
            for s = 1, 6 do
                local idx = slots[s]
                if idx then
                    local okI, profName, _, skillRank, skillMaxRank = pcall(GetProfessionInfo, idx)
                    if okI then
                        recordProfession(profName, skillRank, skillMaxRank)
                    end
                end
            end
        end
    end)

    -- 2. Classic / WoW: Forever GetNumSkillLines() + GetSkillLineInfo(i)
    --    Temporarily expand any collapsed skill headers (then restore) so hidden professions are always read.
    pcall(function()
        if type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
            local expandedHeaders = {}
            local expandedAny = false

            if type(ExpandSkillHeader) == "function" then
                local initialCount = tonumber(GetNumSkillLines()) or 0
                for i = initialCount, 1, -1 do
                    local okL, skillName, isHeader, isExpanded = pcall(GetSkillLineInfo, i)
                    if okL then
                        local headerFlag = (isHeader == true or isHeader == 1)
                        local expandedFlag = (isExpanded == true or isExpanded == 1)
                        if headerFlag and not expandedFlag then
                            local okE = pcall(ExpandSkillHeader, i)
                            if okE and type(skillName) == "string" and skillName ~= "" then
                                expandedHeaders[skillName] = true
                                expandedAny = true
                            end
                        end
                    end
                end
            end

            local numSkills = tonumber(GetNumSkillLines()) or 0
            for i = 1, numSkills do
                local okL, skillName, isHeader, _, skillRank, _, _, skillMaxRank = pcall(GetSkillLineInfo, i)
                if okL then
                    local headerFlag = (isHeader == true or isHeader == 1)
                    if skillName and not headerFlag then
                        recordProfession(skillName, skillRank, skillMaxRank)
                    end
                end
            end

            if expandedAny and type(CollapseSkillHeader) == "function" then
                local currentCount = tonumber(GetNumSkillLines()) or 0
                for i = currentCount, 1, -1 do
                    local okL, skillName, isHeader, isExpanded = pcall(GetSkillLineInfo, i)
                    if okL then
                        local headerFlag = (isHeader == true or isHeader == 1)
                        local expandedFlag = (isExpanded == true or isExpanded == 1)
                        if headerFlag and expandedFlag and type(skillName) == "string" and expandedHeaders[skillName] then
                            pcall(CollapseSkillHeader, i)
                        end
                    end
                end
            end
        end
    end)

    -- 3a. Modern C_SpellBook API (Dragonflight / Classic 1.15+ / WoW: Forever 1.60.1)
    pcall(function()
        if type(C_SpellBook) == "table"
            and type(C_SpellBook.GetNumSpellBookSkillLines) == "function"
            and type(C_SpellBook.GetSpellBookSkillLineInfo) == "function"
        then
            local bank = (type(Enum) == "table"
                and type(Enum.SpellBookSpellBank) == "table"
                and Enum.SpellBookSpellBank.Player) or 0
            local numLines = tonumber(C_SpellBook.GetNumSpellBookSkillLines()) or 0
            for lineIdx = 1, numLines do
                local okInfo, info = pcall(C_SpellBook.GetSpellBookSkillLineInfo, lineIdx)
                if okInfo and type(info) == "table" then
                    local offset = tonumber(info.itemIndexOffset or info.offset) or 0
                    local count = tonumber(info.numSpellBookItems or info.numSlots) or 0
                    for slot = offset + 1, offset + count do
                        local spellName = nil
                        if type(C_SpellBook.GetSpellBookItemName) == "function" then
                            local okN, sName = pcall(C_SpellBook.GetSpellBookItemName, slot, bank)
                            if okN and type(sName) == "string" and sName ~= "" then
                                spellName = sName
                            end
                        end
                        if (not spellName) and type(C_SpellBook.GetSpellBookItemInfo) == "function" then
                            local okS, sInfo = pcall(C_SpellBook.GetSpellBookItemInfo, slot, bank)
                            if okS and type(sInfo) == "table" and type(sInfo.name) == "string" and sInfo.name ~= "" then
                                spellName = sInfo.name
                            end
                        end
                        if spellName then
                            recordProfession(spellName, 0, 0)
                        end
                    end
                end
            end
        end
    end)

    -- 3b. Legacy Spellbook scan fallback across tabs
    pcall(function()
        local bookType = BOOKTYPE_SPELL or "spell"
        if type(GetNumSpellTabs) == "function" and type(GetSpellTabInfo) == "function" then
            local getBookName = (type(GetSpellBookItemName) == "function" and GetSpellBookItemName)
                or (type(GetSpellName) == "function" and GetSpellName)
                or nil
            if getBookName then
                local numTabs = tonumber(GetNumSpellTabs()) or 0
                for t = 1, numTabs do
                    local okT, _, _, offset, numSlots = pcall(GetSpellTabInfo, t)
                    if okT then
                        local startIdx = (tonumber(offset) or 0) + 1
                        local count = tonumber(numSlots) or 0
                        for slot = startIdx, startIdx + count - 1 do
                            local okN, spellName = pcall(getBookName, slot, bookType)
                            if okN and type(spellName) == "string" and spellName ~= "" then
                                recordProfession(spellName, 0, 0)
                            end
                        end
                    end
                end
            end
        end
    end)

    -- 3c. Direct spell lookup fallback: modern C_Spell.GetSpellInfo + legacy GetSpellInfo
    pcall(function()
        if type(NS.PROFESSIONS) ~= "table" then
            return
        end
        local hasModernSpell = (type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function")
        local hasLegacySpell = (type(GetSpellInfo) == "function")
        if not hasModernSpell and not hasLegacySpell then
            return
        end
        for i = 1, #NS.PROFESSIONS do
            local profName = NS.PROFESSIONS[i]
            if not byName[profName] then
                local foundName, foundID = nil, nil
                if hasModernSpell then
                    local okM, info = pcall(C_Spell.GetSpellInfo, profName)
                    if okM and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
                        foundName = info.name
                        foundID = info.spellID
                    end
                end
                if (not foundName) and hasLegacySpell then
                    local okL, sName, _, _, _, _, _, sID = pcall(GetSpellInfo, profName)
                    if okL and type(sName) == "string" and sName ~= "" then
                        foundName = sName
                        foundID = sID
                    end
                end
                if foundName and isKnownSpellID(foundID) then
                    recordProfession(profName, 0, 0)
                end
            end
        end
    end)

    -- 4. Cached non-gathering professions already scanned in ZTRealmDirCharDB.professions
    pcall(function()
        if type(ZTRealmDirCharDB) == "table" and type(ZTRealmDirCharDB.professions) == "table" then
            for profName, profData in pairs(ZTRealmDirCharDB.professions) do
                if type(profData) == "table" then
                    recordProfession(profName, profData.rank or 0, profData.maxRank or 0)
                end
            end
        end
    end)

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
                local rItemID = tonumber(r.itemID) or 0
                if rItemID <= 0 and type(NS.GetCatalogReagentItemID) == "function" then
                    rItemID = tonumber(NS.GetCatalogReagentItemID(name)) or 0
                end
                local lk = name:lower()
                if byLower[lk] then
                    byLower[lk].count = byLower[lk].count + count
                    if (not byLower[lk].itemID or byLower[lk].itemID <= 0) and rItemID > 0 then
                        byLower[lk].itemID = rItemID
                    end
                else
                    local entry = {
                        name = name,
                        count = count,
                        itemID = (rItemID > 0) and rItemID or nil,
                    }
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
    local resolvedReqLevel = (cat and cat.reqLevel) or nil
    local resolvedEffectiveLevel = (cat and cat.effectiveLevel) or nil
    local resolvedQuality = (cat and cat.quality) or nil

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
            reqLevel = resolvedReqLevel,
            effectiveLevel = resolvedEffectiveLevel,
            quality = resolvedQuality,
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
        elseif type(existing.reagents) == "table" and #existing.reagents > 0 then
            existing.reagents = normalizeReagentsList(existing.reagents)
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
        if existing.reqLevel == nil and resolvedReqLevel ~= nil then
            existing.reqLevel = resolvedReqLevel
        end
        if existing.effectiveLevel == nil and resolvedEffectiveLevel ~= nil then
            existing.effectiveLevel = resolvedEffectiveLevel
        end
        if existing.quality == nil and resolvedQuality ~= nil then
            existing.quality = resolvedQuality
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
    rec.localOnly = nil
    rec.tradeExpired = nil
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

    local payload = string.format("HB:%d:%.4f:%.4f:%s:%d:%s", mapID, x, y, hash or "", rev, tostring(NS.VERSION or "0.8.0"))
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
    if type(IsInRaid) == "function" and IsInRaid() then
        rawSendAddonMessage(payload, "RAID")
        sent = true
    elseif type(IsInGroup) == "function" and IsInGroup() then
        rawSendAddonMessage(payload, "PARTY")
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
-- Reagent-Aware Profession Scanning (Classic TradeSkill, Craft & C_TradeSkillUI)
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
        local mats = normalizeReagentsList(item.reagents)
        local cat = getCatalogBackfill(item.name)
        if #mats == 0 and cat and type(cat.reagents) == "table" and #cat.reagents > 0 then
            mats = normalizeReagentsList(cat.reagents)
        end
        profRecipesMap[item.name] = {
            name = item.name,
            profession = normProf,
            link = item.link or (prev and prev.link),
            reagents = mats,
            spellID = item.spellID or (prev and prev.spellID) or (cat and cat.spellID) or nil,
            itemID = item.itemID or (prev and prev.itemID) or (cat and cat.itemID) or nil,
            addedAt = (prev and prev.addedAt and prev.addedAt > 0) and prev.addedAt or now,
        }
    end

    charDB.professions[normProf] = {
        recipes = profRecipesMap,
        scannedAt = now,
    }
    charDB.lastFullScan = now

    local _, newHash = NS.HydrateLocalCatalogToShard()
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()
    if me then
        local rec = ensureCrafterRecord(me)
        rec.profession = normProf
        rec.professions[normProf] = true
    end

    local scanSummary = string.format("Scanned %s: %d recipes", tostring(normProf), #scannedRecipes)
    NS.lastScanSummary = scanSummary

    if not forceBroadcast and newHash == oldHash then
        -- Zero spam on repeated profession window opens!
        if type(NS.RefreshMyProfessionButtons) == "function" then
            NS.RefreshMyProfessionButtons()
        end
        notifyUpdated()
        return 0, #scannedRecipes, normProf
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
    NS.EnqueuePacket(string.format("HB:%d:%.4f:%.4f:%s:%d:%s", mapID, x, y, newHash, charDB.catalogRev, tostring(NS.VERSION or "0.8.0")), "BROADCAST", nil, "HB")

    printSyncMsg(scanSummary)
    if type(NS.RefreshMyProfessionButtons) == "function" then
        NS.RefreshMyProfessionButtons()
    end
    notifyUpdated()
    return queued, #scannedRecipes, normProf
end

function NS.ScanTradeSkill(forceBroadcast)
    if type(GetNumTradeSkills) ~= "function" or type(GetTradeSkillInfo) ~= "function" then
        return 0, 0
    end

    local okNum, rawNum = pcall(GetNumTradeSkills)
    local numSkills = (okNum and tonumber(rawNum)) or 0
    if numSkills <= 0 then
        return 0, 0
    end

    local profName = "TradeSkill"
    if type(GetTradeSkillLine) == "function" then
        local okLine, lineName = pcall(GetTradeSkillLine)
        if okLine and type(lineName) == "string" and lineName ~= "" and lineName ~= "UNKNOWN" then
            profName = lineName
        end
    end

    local recipes = {}
    local seen = {}
    for i = 1, numSkills do
        local okInfo, skillName, skillType = pcall(GetTradeSkillInfo, i)
        if okInfo and type(skillName) == "string" and skillName ~= "" and skillType ~= "header" and skillType ~= "subheader" then
            local clean = sanitizeRecipeName(skillName)
            if clean ~= "" and not seen[clean] then
                seen[clean] = true
                local link
                if type(GetTradeSkillRecipeLink) == "function" then
                    local okRL, rl = pcall(GetTradeSkillRecipeLink, i)
                    if okRL then link = rl end
                end
                if (not link or link == "") and type(GetTradeSkillItemLink) == "function" then
                    local okIL, il = pcall(GetTradeSkillItemLink, i)
                    if okIL then link = il end
                end

                local reagents = {}
                if type(GetTradeSkillNumReagents) == "function" and type(GetTradeSkillReagentInfo) == "function" then
                    local okNR, nr = pcall(GetTradeSkillNumReagents, i)
                    local numReagents = (okNR and tonumber(nr)) or 0
                    for j = 1, numReagents do
                        local okRI, rName, _, rCount = pcall(GetTradeSkillReagentInfo, i, j)
                        if okRI and type(rName) == "string" and rName ~= "" then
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
        return 0, 0
    end
    return commitScannedProfession(profName, recipes, forceBroadcast)
end

local function resolveItemNameByID(itemID)
    if not itemID then
        return nil
    end
    if type(C_Item) == "table" and type(C_Item.GetItemNameByID) == "function" then
        local okN, name = pcall(C_Item.GetItemNameByID, itemID)
        if okN and type(name) == "string" and name ~= "" then
            return name
        end
    end
    if type(GetItemInfo) == "function" then
        local okI, name = pcall(GetItemInfo, itemID)
        if okI and type(name) == "string" and name ~= "" then
            return name
        end
    end
    return nil
end

function NS.ScanModernTradeSkill(forceBroadcast)
    if type(C_TradeSkillUI) ~= "table" then
        return 0, 0
    end
    if type(C_TradeSkillUI.IsTradeSkillReady) == "function" then
        local okR, ready = pcall(C_TradeSkillUI.IsTradeSkillReady)
        if not okR or not ready then
            return 0, 0
        end
    end
    if type(C_TradeSkillUI.GetAllRecipeIDs) ~= "function" or type(C_TradeSkillUI.GetRecipeInfo) ~= "function" then
        return 0, 0
    end

    local okIDs, recipeIDs = pcall(C_TradeSkillUI.GetAllRecipeIDs)
    if not okIDs or type(recipeIDs) ~= "table" or #recipeIDs == 0 then
        return 0, 0
    end

    local profName = ""
    if type(C_TradeSkillUI.GetBaseProfessionInfo) == "function" then
        local okP, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
        if okP and type(info) == "table" then
            local candidate = info.professionName or info.name or ""
            if type(candidate) == "string" and candidate ~= "" and candidate ~= "UNKNOWN" then
                profName = candidate
            end
        end
    end
    if profName == "" and type(C_TradeSkillUI.GetChildProfessionInfo) == "function" then
        local okP, info = pcall(C_TradeSkillUI.GetChildProfessionInfo)
        if okP and type(info) == "table" then
            local candidate = info.parentProfessionName or info.professionName or info.name or ""
            if type(candidate) == "string" and candidate ~= "" and candidate ~= "UNKNOWN" then
                profName = candidate
            end
        end
    end
    if profName == "" and type(C_TradeSkillUI.GetTradeSkillLine) == "function" then
        local okL, _, lineName = pcall(C_TradeSkillUI.GetTradeSkillLine)
        if okL and type(lineName) == "string" and lineName ~= "" and lineName ~= "UNKNOWN" then
            profName = lineName
        end
    end
    if profName == "" then
        profName = "TradeSkill"
    end

    local recipes = {}
    local seen = {}
    for i = 1, #recipeIDs do
        local recipeID = recipeIDs[i]
        local okInfo, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
        if okInfo and type(info) == "table" and info.learned == true and type(info.name) == "string" and info.name ~= "" then
            local clean = sanitizeRecipeName(info.name)
            if clean ~= "" and not seen[clean] then
                seen[clean] = true
                local link = info.hyperlink
                if (not link or link == "") and type(C_TradeSkillUI.GetRecipeLink) == "function" then
                    local okRL, rl = pcall(C_TradeSkillUI.GetRecipeLink, recipeID)
                    if okRL and type(rl) == "string" and rl ~= "" then
                        link = rl
                    end
                end

                local reagents = {}
                local outputItemID = info.outputItemID
                if type(C_TradeSkillUI.GetRecipeSchematic) == "function" then
                    local okS, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
                    if okS and type(schematic) == "table" then
                        if not outputItemID and schematic.outputItemID then
                            outputItemID = schematic.outputItemID
                        end
                        if type(schematic.reagentSlotSchematics) == "table" then
                            for s = 1, #schematic.reagentSlotSchematics do
                                local slot = schematic.reagentSlotSchematics[s]
                                if type(slot) == "table" and type(slot.reagents) == "table" and #slot.reagents > 0 then
                                    local r0 = slot.reagents[1]
                                    local rName = nil
                                    if type(r0) == "table" then
                                        if type(r0.name) == "string" and r0.name ~= "" then
                                            rName = r0.name
                                        elseif r0.itemID then
                                            rName = resolveItemNameByID(r0.itemID)
                                        end
                                    end
                                    if type(rName) == "string" and rName ~= "" then
                                        reagents[#reagents + 1] = {
                                            name = sanitizeReagentName(rName),
                                            count = math.max(1, tonumber(slot.quantityRequired) or 1),
                                        }
                                    end
                                end
                            end
                        end
                    end
                end

                recipes[#recipes + 1] = {
                    name = clean,
                    link = link,
                    reagents = reagents,
                    spellID = recipeID,
                    itemID = outputItemID,
                }
            end
        end
    end

    if #recipes == 0 then
        return 0, 0
    end
    return commitScannedProfession(profName, recipes, forceBroadcast)
end

function NS.ScanCraft(forceBroadcast)
    if type(GetNumCrafts) ~= "function" or type(GetCraftInfo) ~= "function" then
        return 0, 0
    end

    local okNum, rawNum = pcall(GetNumCrafts)
    local numCrafts = (okNum and tonumber(rawNum)) or 0
    if numCrafts <= 0 then
        return 0, 0
    end

    local profName = "Enchanting"
    if type(GetCraftDisplaySkillLine) == "function" then
        local okLine, lineName = pcall(GetCraftDisplaySkillLine)
        if okLine and type(lineName) == "string" and lineName ~= "" and lineName ~= "UNKNOWN" then
            profName = lineName
        end
    end

    local recipes = {}
    local seen = {}
    for i = 1, numCrafts do
        local okInfo, craftName, craftSubSpellName, craftType = pcall(GetCraftInfo, i)
        if okInfo and type(craftName) == "string" and craftName ~= ""
            and craftType ~= "header"
            and craftType ~= "subheader"
            and craftSubSpellName ~= "header"
        then
            local clean = sanitizeRecipeName(craftName)
            if clean ~= "" and not seen[clean] then
                seen[clean] = true
                local link
                if type(GetCraftRecipeLink) == "function" then
                    local okRL, rl = pcall(GetCraftRecipeLink, i)
                    if okRL then link = rl end
                end
                if (not link or link == "") and type(GetCraftItemLink) == "function" then
                    local okIL, il = pcall(GetCraftItemLink, i)
                    if okIL then link = il end
                end

                local reagents = {}
                if type(GetCraftNumReagents) == "function" and type(GetCraftReagentInfo) == "function" then
                    local okNR, nr = pcall(GetCraftNumReagents, i)
                    local numReagents = (okNR and tonumber(nr)) or 0
                    for j = 1, numReagents do
                        local okRI, rName, _, rCount = pcall(GetCraftReagentInfo, i, j)
                        if okRI and type(rName) == "string" and rName ~= "" then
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
        return 0, 0
    end
    return commitScannedProfession(profName, recipes, forceBroadcast)
end

local function scanActiveTradeSkill(forceBroadcast)
    local q1, c1 = NS.ScanTradeSkill(forceBroadcast)
    if (c1 or 0) > 0 then
        return q1, c1
    end
    local q2, c2 = NS.ScanModernTradeSkill(forceBroadcast)
    return q2, c2
end

function NS.ScanOpenProfession(forceBroadcast)
    local queued = 0
    local scanned = 0
    local q1, c1 = scanActiveTradeSkill(forceBroadcast)
    queued = queued + (q1 or 0)
    scanned = scanned + (c1 or 0)
    local q2, c2 = NS.ScanCraft(forceBroadcast)
    queued = queued + (q2 or 0)
    scanned = scanned + (c2 or 0)
    return queued, scanned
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
    NS.EnqueuePacket(string.format("HB:%d:%.4f:%.4f:%s:%d:%s", mapID, x, y, newHash, charDB.catalogRev, tostring(NS.VERSION or "0.8.0")), "BROADCAST", nil, "HB")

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
    NS.EnqueuePacket(string.format("HB:%d:%.4f:%.4f:%s:%d:%s", mapID, x, y, newHash, charDB.catalogRev, tostring(NS.VERSION or "0.8.0")), "BROADCAST", nil, "HB")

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
    local updated = 0

    -- Persistent & user-locked Trade crafters: NEVER delete source == "trade" records!
    -- Mark expired entries offline (tradeExpired = true) while preserving their full record locally.
    for _, rec in pairs(shard.crafters) do
        if type(rec) == "table" and rec.source == "trade" then
            rec.localOnly = true
            local age = currentTime - (rec.tradeSeen or 0)
            if age > NS.TRADE_WINDOW then
                if rec.online ~= false or rec.tradeExpired ~= true then
                    rec.online = false
                    rec.tradeExpired = true
                    updated = updated + 1
                end
            end
        end
    end

    if type(shard.signedSpotBlob) == "table" then
        local bExp = tonumber(shard.signedSpotBlob.expires) or 0
        if bExp > 0 and bExp <= currentTime then
            shard.signedSpotBlob = nil
            updated = updated + 1
        end
    end

    if updated > 0 then
        notifyUpdated()
    end
    return updated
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
    rec.localOnly = true
    rec.tradeSeen = currentTime
    rec.tradeExpired = nil
    rec.online = true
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

    if type(shard.signedSpotBlob) == "table" then
        local bExp = tonumber(shard.signedSpotBlob.expires) or 0
        if bExp > 0 and bExp <= currentTime then
            shard.signedSpotBlob = nil
            pruned = pruned + 1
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
        return false, "Unauthorized: local player is not a ZT-realm-dir admin for this shard."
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
        return false, "Unauthorized: local player is not a ZT-realm-dir admin for this shard."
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
        return false, "Unauthorized: local player is not a ZT-realm-dir admin for this shard."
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
        return false, "Unauthorized: local player is not a ZT-realm-dir admin for this shard."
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
        shard.signedSpotBlob = nil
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
-- NIST SP 800-208 Post-Quantum Signed Spotlights & 24/7 Zero-Trust Peer Relay
-- (Protects Spotlights ONLY; recipes/heartbeats/Trade remain unencumbered)
-- ============================================================================

local MAX_SIGNED_SPOT_CHUNKS = 64

function NS.BuildSignedSpotlightPackets(version, expires, sigB64, entriesStr)
    local ver = tonumber(version)
    local exp = tonumber(expires) or 0
    if not ver or ver <= 0 then
        return nil, "invalid_version"
    end
    local sig = trim(tostring(sigB64 or ""))
    if sig == "" then
        return nil, "missing_signature"
    end
    local body = tostring(exp) .. "|" .. sig .. "|" .. tostring(entriesStr or "")
    local headerReserve = #("SPOTSC:" .. tostring(ver) .. "|64|64|")
    local maxPayload = MAX_PACKET_LEN - headerReserve
    if maxPayload < 20 then
        return nil, "packet_limit_too_small"
    end

    local chunks = {}
    local pos = 1
    local bodyLen = #body
    while pos <= bodyLen do
        chunks[#chunks + 1] = body:sub(pos, pos + maxPayload - 1)
        pos = pos + maxPayload
    end

    local total = #chunks
    if total == 0 or total > MAX_SIGNED_SPOT_CHUNKS then
        return nil, "too_many_chunks"
    end

    local packets = {}
    for i = 1, total do
        local pkt = string.format("SPOTSC:%d|%d|%d|%s", ver, i, total, chunks[i])
        if #pkt > MAX_PACKET_LEN then
            return nil, "packet_exceeds_limit"
        end
        packets[i] = pkt
    end
    return packets
end

function NS.ApplySignedSpotlightBlob(blobStr, broadcastNow, now, pubKeyHexOverride)
    if type(blobStr) ~= "string" then
        return false, "invalid_blob"
    end
    local cleaned = trim(blobStr)
    if cleaned == "" then
        return false, "empty_blob"
    end

    local verStr, expStr, sigB64, entriesStr = cleaned:match("^(%d+)|(%d+)|([^|]+)|(.*)$")
    if not verStr then
        return false, "malformed_blob"
    end

    local ver = tonumber(verStr)
    local expires = tonumber(expStr)
    sigB64 = trim(sigB64)
    if not ver or ver <= 0 then
        return false, "invalid_version"
    end
    if not expires or expires < 0 then
        return false, "invalid_expires"
    end

    local shard, shardKey = NS.GetActiveShard()
    local currentTime = now or nowTime()
    if ver <= (shard.spotVersion or 0) then
        return false, "stale_version"
    end
    if expires > 0 and expires <= currentTime then
        return false, "expired"
    end

    if type(NS.VerifySignedSpotlight) ~= "function" then
        return false, "crypto_unavailable"
    end
    local ok, leafOrErr = NS.VerifySignedSpotlight(shardKey, ver, expires, entriesStr, sigB64, pubKeyHexOverride)
    if not ok then
        return false, leafOrErr or "invalid_signature"
    end

    shard.spotlights = NS.ParseStructuredSpotlights(entriesStr, currentTime)
    shard.spotVersion = ver
    shard.signedSpotBlob = {
        shard = shardKey,
        version = ver,
        expires = expires,
        entries = entriesStr,
        sigB64 = sigB64,
        verifiedPQC = true,
        leafQ = leafOrErr,
    }

    local pktCount = 0
    if broadcastNow then
        local packets = NS.BuildSignedSpotlightPackets(ver, expires, sigB64, entriesStr)
        if type(packets) == "table" then
            pktCount = #packets
            for i = 1, pktCount do
                NS.EnqueuePacket(packets[i], "BROADCAST", nil, "SPOTSC:" .. tostring(ver) .. ":" .. tostring(i))
            end
            if type(IsInGuild) == "function" and IsInGuild() then
                local curRelayed = guildRelayedSpotVersion[shardKey] or 0
                if ver > curRelayed then
                    guildRelayedSpotVersion[shardKey] = ver
                end
            end
        end
    end

    notifyUpdated()
    return true, ver, pktCount
end

function NS.RelaySignedSpotlightToPeer(targetPlayer, peerSpotVer, now)
    local normTarget = NS.NormalizeName and NS.NormalizeName(targetPlayer)
    if not normTarget then
        return false, "invalid_target"
    end
    local shard, shardKey = NS.GetActiveShard()
    local blob = shard.signedSpotBlob
    if type(blob) ~= "table" or blob.verifiedPQC ~= true then
        return false, "no_signed_blob"
    end
    if blob.shard ~= shardKey then
        return false, "shard_mismatch"
    end

    local currentTime = now or nowTime()
    local blobVer = tonumber(blob.version) or 0
    local blobExp = tonumber(blob.expires) or 0
    if blobVer <= (tonumber(peerSpotVer) or 0) then
        return false, "peer_up_to_date"
    end
    if blobExp > 0 and blobExp <= currentTime then
        shard.signedSpotBlob = nil
        return false, "expired"
    end

    local lastAt = lastSpotRelayByPeer[normTarget] or 0
    local lastVer = lastSpotRelayVerByPeer[normTarget] or 0
    if lastVer == blobVer and (currentTime - lastAt) < REQ_DEBOUNCE_WINDOW then
        return false, "debounced"
    end

    local packets, err = NS.BuildSignedSpotlightPackets(blobVer, blobExp, blob.sigB64, blob.entries)
    if not packets then
        return false, err or "packet_build_failed"
    end

    lastSpotRelayByPeer[normTarget] = currentTime
    lastSpotRelayVerByPeer[normTarget] = blobVer
    for i = 1, #packets do
        NS.EnqueuePacket(packets[i], "WHISPER", targetPlayer, "SPOTSC:" .. tostring(blobVer) .. ":" .. tostring(i))
    end
    return true, #packets
end

-- ============================================================================
-- v0.8.0 Scalable P2P Anti-Noise Engine:
-- Base62 Catalog Codec, Adaptive Heartbeats, Trickle DREQ/DCLAIM, Cross-Guild Relay
-- ============================================================================

local BASE62_ALPHABET = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
local BASE62_ENC = {}
local BASE62_DEC = {}
for i = 1, 62 do
    local ch = BASE62_ALPHABET:sub(i, i)
    BASE62_ENC[i - 1] = ch
    BASE62_DEC[string.byte(ch)] = i - 1
end

function NS.EncodeCatalogIds(idList)
    if type(idList) ~= "table" then
        return ""
    end
    local out = {}
    local seen = {}
    for i = 1, #idList do
        local n = tonumber(idList[i])
        if n then
            local id = math.floor(n)
            if id == n and id >= 1 and id <= 3843 and not seen[id] then
                seen[id] = true
                local hi = math.floor(id / 62)
                local lo = id % 62
                out[#out + 1] = BASE62_ENC[hi] .. BASE62_ENC[lo]
            end
        end
    end
    return table.concat(out)
end

function NS.DecodeCatalogIds(str)
    local out = {}
    if type(str) ~= "string" or #str < 2 then
        return out
    end
    local len = #str
    local i = 1
    while i + 1 <= len do
        local hi = BASE62_DEC[string.byte(str, i)]
        local lo = BASE62_DEC[string.byte(str, i + 1)]
        if hi ~= nil and lo ~= nil then
            local id = hi * 62 + lo
            if id >= 1 and id <= 3843 then
                out[#out + 1] = id
            end
        end
        i = i + 2
    end
    return out
end

function NS.BuildCompactCrafterPackets(crafterNorm, crafterData)
    local packets = {}
    if type(crafterNorm) ~= "string" or type(crafterData) ~= "table" or type(crafterData.recipes) ~= "table" then
        return packets
    end
    -- Strictly lock Trade-discovered crafters to the local user (NEVER relay over P2P!)
    if crafterData.source == "trade" or crafterData.localOnly == true then
        return packets
    end
    local cleanCrafter = (NS.NormalizeName and NS.NormalizeName(crafterNorm)) or trim(crafterNorm):lower()
    cleanCrafter = cleanCrafter:gsub("[|\r\n]", "")
    if cleanCrafter == "" then
        return packets
    end

    local lastSeen = math.max(0, math.floor(tonumber(crafterData.lastSeen) or 0))
    local catalogIds = {}
    local seenIds = {}
    local customNames = {}
    local seenCustom = {}

    for rName, known in pairs(crafterData.recipes) do
        if known then
            local catId = (type(NS.GetCatalogIdByName) == "function") and NS.GetCatalogIdByName(rName) or nil
            if catId and catId >= 1 and catId <= 3843 then
                if not seenIds[catId] then
                    seenIds[catId] = true
                    catalogIds[#catalogIds + 1] = catId
                end
            else
                local cleanName = sanitizeRecipeName(rName)
                if cleanName ~= "" and not seenCustom[cleanName] then
                    seenCustom[cleanName] = true
                    customNames[#customNames + 1] = cleanName
                end
            end
        end
    end

    table.sort(catalogIds)
    table.sort(customNames)

    -- 1. Pack catalog recipe IDs into compact CREC:<crafterNorm>|<lastSeen>|<base62Ids> (<= 200B each)
    if #catalogIds > 0 then
        local crecHeader = "CREC:" .. cleanCrafter .. "|" .. tostring(lastSeen) .. "|"
        local avail = MAX_PACKET_LEN - #crecHeader
        local maxIdsPerPacket = math.floor(avail / 2)
        if maxIdsPerPacket >= 1 then
            local pos = 1
            local total = #catalogIds
            while pos <= total do
                local slice = {}
                local endPos = math.min(total, pos + maxIdsPerPacket - 1)
                for idx = pos, endPos do
                    slice[#slice + 1] = catalogIds[idx]
                end
                local encoded = NS.EncodeCatalogIds(slice)
                if encoded ~= "" then
                    packets[#packets + 1] = crecHeader .. encoded
                end
                pos = endPos + 1
            end
        end
    end

    -- 2. Fallback for rare non-catalog custom recipes: CRECN:<crafterNorm>|<lastSeen>|<r1>|<r2> (<= 200B each)
    if #customNames > 0 then
        local crecnHeader = "CRECN:" .. cleanCrafter .. "|" .. tostring(lastSeen) .. "|"
        local maxBodyLen = MAX_PACKET_LEN - #crecnHeader
        if maxBodyLen >= 8 then
            local current = ""
            for i = 1, #customNames do
                local item = customNames[i]
                if #item > maxBodyLen then
                    item = item:sub(1, maxBodyLen)
                end
                if current == "" then
                    current = item
                elseif (#current + 1 + #item) <= maxBodyLen then
                    current = current .. "|" .. item
                else
                    packets[#packets + 1] = crecnHeader .. current
                    current = item
                end
            end
            if current ~= "" then
                packets[#packets + 1] = crecnHeader .. current
            end
        end
    end

    return packets
end

local function recordActivePeer(normSender, now)
    if type(normSender) ~= "string" or normSender == "" then
        return
    end
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()
    if me and normSender == me then
        return
    end
    activePeersSeen[normSender] = now or nowTime()
end

function NS.GetActivePeerCount(now)
    local currentTime = now or nowTime()
    local count = 0
    for peer, ts in pairs(activePeersSeen) do
        if (currentTime - ts) > ACTIVE_PEER_TTL then
            activePeersSeen[peer] = nil
        else
            count = count + 1
        end
    end
    return count
end

function NS.GetAdaptiveHeartbeatInterval(peerCount, now)
    local n = tonumber(peerCount)
    if n == nil then
        n = NS.GetActivePeerCount(now)
    end
    if n >= 250 then
        return 900
    elseif n >= 50 then
        return 600
    end
    return NS.HEARTBEAT_INTERVAL or 300
end

function NS.GetEffectiveOnlineWindow(peerCount, now)
    local interval = NS.GetAdaptiveHeartbeatInterval(peerCount, now)
    local baseWindow = NS.ONLINE_WINDOW or 600
    return math.max(baseWindow, math.floor(interval * 2.2))
end

local function countShardCraftersWithRecipes(shard)
    if type(shard) ~= "table" or type(shard.crafters) ~= "table" then
        return 0
    end
    local count = 0
    for _, rec in pairs(shard.crafters) do
        if type(rec) == "table"
            and rec.source ~= "trade"
            and rec.localOnly ~= true
            and hasAnyKey(rec.recipes)
        then
            count = count + 1
        end
    end
    return count
end

local function hasValidUnexpiredSignedSpot(shard, shardKey, peerSpotVer, now)
    if type(shard) ~= "table" then
        return false
    end
    local blob = shard.signedSpotBlob
    if type(blob) ~= "table" or blob.verifiedPQC ~= true then
        return false
    end
    if blob.shard ~= shardKey then
        return false
    end
    local blobVer = tonumber(blob.version) or 0
    if blobVer <= (tonumber(peerSpotVer) or 0) then
        return false
    end
    local blobExp = tonumber(blob.expires) or 0
    local currentTime = now or nowTime()
    if blobExp > 0 and blobExp <= currentTime then
        return false
    end
    return true
end

function NS.SendDirectorySyncRequest(force)
    local shard = NS.GetActiveShard()
    local now = nowTime()
    if not force and lastDreqSentAt > 0 and (now - lastDreqSentAt) < DREQ_DEBOUNCE_WINDOW then
        return false, nil
    end
    lastDreqSentAt = now
    local myCrafterCount = countShardCraftersWithRecipes(shard)
    local mySpotVer = tonumber(shard.spotVersion) or 0
    local payload = string.format("DREQ:%d:%d", myCrafterCount, mySpotVer)
    NS.EnqueuePacket(payload, "BROADCAST", nil, "DREQ")
    return true, payload
end

function NS.GetPendingDirectoryReplyCount()
    local count = 0
    for _ in pairs(pendingDirectoryReplies) do
        count = count + 1
    end
    return count
end

function NS.ExecutePendingDirectoryReply(normSender)
    if type(normSender) ~= "string" or normSender == "" then
        return false, "invalid_target"
    end
    local key = pendingDirectoryReplies[normSender] and normSender
        or (NS.NormalizeName and NS.NormalizeName(normSender))
        or normSender:lower()
    local entry = pendingDirectoryReplies[key]
    if not entry then
        return false, "no_pending_reply"
    end

    pendingDirectoryReplies[key] = nil
    cancelTimerHandle(entry.timer)

    local shard, shardKey = NS.GetActiveShard()
    local now = nowTime()
    local queuedCount = 0

    -- 1. Broadcast ONE tiny DCLAIM:<targetNorm> to suppress all other peers
    local claimPayload = "DCLAIM:" .. entry.targetNorm
    if #claimPayload <= MAX_PACKET_LEN then
        if NS.EnqueuePacket(claimPayload, "BROADCAST", nil, "DCLAIM:" .. entry.targetNorm) then
            queuedCount = queuedCount + 1
        end
    end

    -- 2. Whisper verified unexpired NIST PQC SPOTSC: chunks if newer than peerSpotVer
    if hasValidUnexpiredSignedSpot(shard, shardKey, entry.peerSpotVer, now) then
        local okSpot, spotPkts = NS.RelaySignedSpotlightToPeer(entry.target, entry.peerSpotVer, now)
        if okSpot and type(spotPkts) == "number" then
            queuedCount = queuedCount + spotPkts
        end
    end

    -- 3. Whisper compact CREC:/CRECN: packets for up to MAX_RELAY_CRAFTERS freshest crafters
    --    (strictly skipping Trade / localOnly crafters; including offline verified addon crafters like Player A)
    local candidates = {}
    for cNorm, rec in pairs(shard.crafters or {}) do
        if cNorm ~= entry.targetNorm
            and type(rec) == "table"
            and rec.source ~= "trade"
            and rec.localOnly ~= true
            and hasAnyKey(rec.recipes)
        then
            candidates[#candidates + 1] = {
                norm = cNorm,
                rec = rec,
                freshness = tonumber(rec.lastSeen) or 0,
            }
        end
    end
    table.sort(candidates, function(a, b)
        if a.freshness ~= b.freshness then
            return a.freshness > b.freshness
        end
        return a.norm < b.norm
    end)

    local maxCrafters = NS.MAX_RELAY_CRAFTERS or MAX_RELAY_CRAFTERS
    local limit = math.min(maxCrafters, #candidates)
    local maxQ = NS.MAX_SEND_QUEUE or MAX_SEND_QUEUE
    for i = 1, limit do
        if NS.GetSendQueueLength() >= maxQ then
            break
        end
        local cand = candidates[i]
        local cPkts = NS.BuildCompactCrafterPackets(cand.norm, cand.rec)
        for j = 1, #cPkts do
            if NS.EnqueuePacket(cPkts[j], "WHISPER", entry.target, "CREC:" .. cand.norm .. ":" .. tostring(j)) then
                queuedCount = queuedCount + 1
            else
                break
            end
        end
    end

    return true, queuedCount
end

local function scheduleDirectoryReply(rawSender, normSender, peerCrafterCount, peerSpotVer, localCrafterCount, now)
    local existing = pendingDirectoryReplies[normSender]
    if existing then
        cancelTimerHandle(existing.timer)
        pendingDirectoryReplies[normSender] = nil
    end

    local isAdmin = (NS.IsLocalAdmin and NS.IsLocalAdmin()) == true
    local delay
    if isAdmin then
        delay = 1.5 + math.random() * 1.0
    else
        local advantage = math.min(2.5, math.max(0, (localCrafterCount - peerCrafterCount)) * 0.08)
        local minDelay = math.max(1.5, 4.0 - advantage)
        local maxDelay = math.min(7.0, math.max(minDelay + 1.5, 7.0 - advantage))
        delay = minDelay + math.random() * (maxDelay - minDelay)
    end

    local entry = {
        target = rawSender,
        targetNorm = normSender,
        peerCrafterCount = peerCrafterCount,
        peerSpotVer = peerSpotVer,
        delay = delay,
        scheduledAt = now or nowTime(),
        timer = nil,
    }
    pendingDirectoryReplies[normSender] = entry
    entry.timer = scheduleCancellableTimer(delay, function()
        NS.ExecutePendingDirectoryReply(normSender)
    end)
    return entry
end

local function scheduleGuildSpotRelay(shardKey, ver, now)
    if pendingGuildSpotRelay then
        if pendingGuildSpotRelay.shardKey == shardKey and pendingGuildSpotRelay.version >= ver then
            return pendingGuildSpotRelay
        end
        cancelTimerHandle(pendingGuildSpotRelay.timer)
        pendingGuildSpotRelay = nil
    end
    local delay = 2.0 + math.random() * 4.0
    local entry = {
        shardKey = shardKey,
        version = ver,
        delay = delay,
        scheduledAt = now or nowTime(),
        timer = nil,
    }
    pendingGuildSpotRelay = entry
    entry.timer = scheduleCancellableTimer(delay, function()
        NS.ExecutePendingGuildSpotRelay()
    end)
    return entry
end

function NS.GetPendingGuildSpotRelay()
    return pendingGuildSpotRelay
end

function NS.ExecutePendingGuildSpotRelay()
    local entry = pendingGuildSpotRelay
    if not entry then
        return false, "no_pending_guild_relay"
    end
    pendingGuildSpotRelay = nil
    cancelTimerHandle(entry.timer)

    if type(IsInGuild) ~= "function" or not IsInGuild() then
        return false, "not_in_guild"
    end
    local shard, shardKey = NS.GetActiveShard(entry.shardKey)
    if (guildRelayedSpotVersion[shardKey] or 0) >= entry.version then
        return false, "already_relayed"
    end

    local blob = shard.signedSpotBlob
    if type(blob) ~= "table" or blob.verifiedPQC ~= true or blob.shard ~= shardKey then
        return false, "no_signed_blob"
    end
    local blobVer = tonumber(blob.version) or 0
    local blobExp = tonumber(blob.expires) or 0
    local now = nowTime()
    if blobVer < entry.version then
        return false, "stale_blob"
    end
    if blobExp > 0 and blobExp <= now then
        shard.signedSpotBlob = nil
        return false, "expired"
    end

    local packets, err = NS.BuildSignedSpotlightPackets(blobVer, blobExp, blob.sigB64, blob.entries)
    if not packets then
        return false, err or "packet_build_failed"
    end

    guildRelayedSpotVersion[shardKey] = blobVer
    local queued = 0
    for i = 1, #packets do
        if NS.EnqueuePacket(packets[i], "GUILD", nil, "GSPOTSC:" .. tostring(blobVer) .. ":" .. tostring(i)) then
            queued = queued + 1
        end
    end
    return true, queued
end

-- ============================================================================
-- Incoming Addon Message Handler
-- ============================================================================

local function applyIncomingSpotlights(shard, ver, bodyStr, now)
    shard.spotVersion = ver
    shard.signedSpotBlob = nil
    shard.spotlights = NS.ParseStructuredSpotlights(bodyStr, now)
    notifyUpdated()
    return true
end

function NS.HandleAddonMessage(prefix, message, channel, sender, pubKeyHexOverride)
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

    local shard, shardKey = NS.GetActiveShard()
    local now = nowTime()
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()

    -- 1. Heartbeat: HB:<mapID>:<x>:<y>:<catalogHash>:<rev>[:<version>] (or legacy 3-field HB:<mapID>:<x>:<y>)
    local mapStr, xStr, yStr, hashStr, revStr, verStr =
        message:match("^HB:(%-?%d+):([%d%.%-]+):([%d%.%-]+):([^:]*):(%d+):([%w%.%-]+)$")
    if not mapStr then
        mapStr, xStr, yStr, hashStr, revStr =
            message:match("^HB:(%-?%d+):([%d%.%-]+):([%d%.%-]+):([^:]*):(%d+)$")
        verStr = nil
    end
    if not mapStr then
        mapStr, xStr, yStr = message:match("^HB:(%-?%d+):([%d%.%-]+):([%d%.%-]+)$")
        hashStr = ""
        revStr = "0"
        verStr = nil
    end
    if mapStr then
        recordActivePeer(normSender, now)
        if verStr and verStr ~= "" then
            local _, _, _, canonVer = parseSemVer(verStr)
            if canonVer and NS.CompareSemVer(canonVer, NS.VERSION or "0.8.0") > 0 then
                if (not latestSeenVersion) or NS.CompareSemVer(canonVer, latestSeenVersion) > 0 then
                    latestSeenVersion = canonVer
                end
            end
        end
        local rec = ensureCrafterRecord(normSender)
        local prevHash = rec.catalogHash or ""
        rec.source = "addon"
        rec.localOnly = nil
        rec.tradeExpired = nil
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

        if NS.IsAdmin and NS.IsAdmin(sender) and type(NS.OnShardAdminSeen) == "function" then
            NS.OnShardAdminSeen(sender)
        end

        notifyUpdated()
        return true
    end

    -- 2. Logout: BYE:
    if message == "BYE:" then
        activePeersSeen[normSender] = nil
        local rec = shard.crafters[normSender]
        if type(rec) == "table" then
            rec.online = false
            rec.lastLogout = now
            notifyUpdated()
        end
        if NS.IsAdmin and NS.IsAdmin(sender) and type(NS.OnShardAdminOffline) == "function" then
            NS.OnShardAdminOffline(sender)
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
        local lastNeed = lastIncomingNeedBySender[normSender] or 0
        if lastNeed > 0 and (now - lastNeed) < SENDER_DEBOUNCE_WINDOW then
            return true
        end
        lastIncomingNeedBySender[normSender] = now
        local catalog = NS.GetLocalCatalog()
        if hasAnyKey(catalog) then
            queueCatalogEntries(catalog, "WHISPER", sender)
        end
        return true
    end

    -- 4. Spotlight request: REQ:<peerSpotVersion>
    local peerSpotVerStr = message:match("^REQ:(%d+)$")
    if peerSpotVerStr then
        if NS.IsAdmin and NS.IsAdmin(sender) and type(NS.OnShardAdminSeen) == "function" then
            NS.OnShardAdminSeen(sender)
        end
        local peerSpotVer = tonumber(peerSpotVerStr) or 0
        if normSender ~= me then
            local lastReq = lastIncomingReqBySender[normSender] or 0
            if lastReq > 0 and (now - lastReq) < SENDER_DEBOUNCE_WINDOW then
                return true
            end
            lastIncomingReqBySender[normSender] = now
            -- Zero-Trust 24/7 Peer Relay: ANY online peer holding an unexpired
            -- NIST PQC verified Spotlight blob can safely whisper SPOTSC: chunks.
            local relayed = NS.RelaySignedSpotlightToPeer(sender, peerSpotVer, now)
            if relayed then
                return true
            end
            if not NS.REQUIRE_SIGNED_SPOTLIGHTS and NS.IsLocalAdmin and NS.IsLocalAdmin() and (shard.spotVersion or 0) > peerSpotVer then
                NS.BroadcastAllSpotlights("WHISPER", sender)
                return true
            end
        end
        return true
    end

    -- 4b. Transitive Directory Sync Request (Trickle Backoff): DREQ:<peerCrafterCount>:<peerSpotVer>
    local dreqCrafterStr, dreqSpotStr = message:match("^DREQ:(%d+):(%d+)$")
    if dreqCrafterStr then
        recordActivePeer(normSender, now)
        if normSender == me then
            return true
        end
        local lastDreq = lastIncomingDreqBySender[normSender] or 0
        if lastDreq > 0 and (now - lastDreq) < SENDER_DEBOUNCE_WINDOW then
            return true
        end
        lastIncomingDreqBySender[normSender] = now

        local peerCrafterCount = tonumber(dreqCrafterStr) or 0
        local peerSpotVer = tonumber(dreqSpotStr) or 0
        local localCrafterCount = countShardCraftersWithRecipes(shard)
        local hasMoreCrafters = (localCrafterCount > peerCrafterCount)
        local hasNewerSpot = hasValidUnexpiredSignedSpot(shard, shardKey, peerSpotVer, now)

        if hasMoreCrafters or hasNewerSpot then
            scheduleDirectoryReply(sender, normSender, peerCrafterCount, peerSpotVer, localCrafterCount, now)
        end
        return true
    end

    -- 4c. Trickle Storm Suppression Claim: DCLAIM:<targetNorm>
    local claimTargetRaw = message:match("^DCLAIM:(.+)$")
    if claimTargetRaw then
        local normClaim = (NS.NormalizeName and NS.NormalizeName(claimTargetRaw)) or trim(claimTargetRaw):lower()
        if normSender ~= me and normClaim and pendingDirectoryReplies[normClaim] then
            local pending = pendingDirectoryReplies[normClaim]
            pendingDirectoryReplies[normClaim] = nil
            cancelTimerHandle(pending.timer)
        end
        return true
    end

    -- 4d. Compact Base62 Relayed Crafter Catalog: CREC:<crafterNorm>|<lastSeen>|<base62Ids>
    local crecTargetRaw, crecTsStr, crecB62 = message:match("^CREC:([^|]+)|(%d+)|([%w]+)$")
    if crecTargetRaw and crecB62 then
        recordActivePeer(normSender, now)
        local targetCrafter = NS.NormalizeName(crecTargetRaw)
        if not targetCrafter then
            return false
        end
        if me and targetCrafter == me then
            return true
        end
        local ids = NS.DecodeCatalogIds(crecB62)
        if #ids == 0 then
            return false
        end

        local relayedLastSeen = math.max(0, tonumber(crecTsStr) or 0)
        local existing = shard.crafters[targetCrafter]
        local existingLastSeen = (type(existing) == "table" and tonumber(existing.lastSeen)) or 0
        -- Anti-clobber guard: never overwrite fresher crafter state with stale relayed data
        if type(existing) == "table" and existingLastSeen > relayedLastSeen and existingLastSeen > 0 then
            return true
        end

        local effectiveWindow = NS.GetEffectiveOnlineWindow(nil, now)
        local existingFreshOnline = (type(existing) == "table")
            and (existing.online == true)
            and existingLastSeen > 0
            and ((now - existingLastSeen) <= effectiveWindow)

        local rec = ensureCrafterRecord(targetCrafter)
        rec.source = "addon"
        rec.localOnly = nil
        rec.tradeExpired = nil
        rec.online = existingFreshOnline and true or false
        if relayedLastSeen > (rec.lastSeen or 0) then
            rec.lastSeen = relayedLastSeen
        end

        local addedAt = (relayedLastSeen > 0) and relayedLastSeen or now
        for i = 1, #ids do
            local cat = NS.GetCatalogRecipeById and NS.GetCatalogRecipeById(ids[i])
            if cat and type(cat.name) == "string" and cat.name ~= "" then
                rec.recipes[cat.name] = true
                local rEntry = upsertShardRecipe(shard, cat.name, cat.profession, nil, cat.reagents, addedAt, cat.spellID, cat.itemID)
                if rEntry and rEntry.profession and rEntry.profession ~= "" then
                    rec.professions[rEntry.profession] = true
                    if not rec.profession or rec.profession == "" then
                        rec.profession = rEntry.profession
                    end
                end
            end
        end

        notifyUpdated()
        return true
    end

    -- 4e. Compact Relayed Custom Non-Catalog Recipes: CRECN:<crafterNorm>|<lastSeen>|<r1>|<r2>
    local crecnTargetRaw, crecnTsStr, crecnList = message:match("^CRECN:([^|]+)|(%d+)|(.+)$")
    if crecnTargetRaw and crecnList then
        recordActivePeer(normSender, now)
        local targetCrafter = NS.NormalizeName(crecnTargetRaw)
        if not targetCrafter then
            return false
        end
        if me and targetCrafter == me then
            return true
        end

        local relayedLastSeen = math.max(0, tonumber(crecnTsStr) or 0)
        local existing = shard.crafters[targetCrafter]
        local existingLastSeen = (type(existing) == "table" and tonumber(existing.lastSeen)) or 0
        if type(existing) == "table" and existingLastSeen > relayedLastSeen and existingLastSeen > 0 then
            return true
        end

        local effectiveWindow = NS.GetEffectiveOnlineWindow(nil, now)
        local existingFreshOnline = (type(existing) == "table")
            and (existing.online == true)
            and existingLastSeen > 0
            and ((now - existingLastSeen) <= effectiveWindow)

        local rec = ensureCrafterRecord(targetCrafter)
        rec.source = "addon"
        rec.localOnly = nil
        rec.tradeExpired = nil
        rec.online = existingFreshOnline and true or false
        if relayedLastSeen > (rec.lastSeen or 0) then
            rec.lastSeen = relayedLastSeen
        end

        local addedAt = (relayedLastSeen > 0) and relayedLastSeen or now
        for rName in crecnList:gmatch("[^|]+") do
            local clean = sanitizeRecipeName(rName)
            if clean ~= "" then
                rec.recipes[clean] = true
                local rEntry = upsertShardRecipe(shard, clean, nil, nil, nil, addedAt)
                if rEntry and rEntry.profession and rEntry.profession ~= "" then
                    rec.professions[rEntry.profession] = true
                    if not rec.profession or rec.profession == "" then
                        rec.profession = rEntry.profession
                    end
                end
            end
        end

        notifyUpdated()
        return true
    end

    -- 5. Recipes: REC:<prof>^<r1>|<r2>... or legacy REC:<r1>|<r2>...
    local recBody = message:match("^REC:(.+)$")
    if recBody then
        recordActivePeer(normSender, now)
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

    -- 7. Single-packet Structured Spotlights (unsigned admin): SPOT:<ver>|<body...>
    local verStr, entriesStr = message:match("^SPOT:(%d+)|(.*)$")
    if verStr then
        if NS.REQUIRE_SIGNED_SPOTLIGHTS then
            return false
        end
        if not NS.IsAdmin or not NS.IsAdmin(sender) then
            return false
        end
        if type(NS.OnShardAdminSeen) == "function" then
            NS.OnShardAdminSeen(sender)
        end
        local ver = tonumber(verStr)
        if not ver or ver <= (shard.spotVersion or 0) then
            return false
        end
        return applyIncomingSpotlights(shard, ver, entriesStr, now)
    end

    -- 8. Multi-packet Structured Spotlights (unsigned admin): SPOTC:<ver>:<idx>:<total>|<chunk>
    local cVerStr, cIdxStr, cTotStr, cBody = message:match("^SPOTC:(%d+):(%d+):(%d+)|(.*)$")
    if cVerStr then
        if NS.REQUIRE_SIGNED_SPOTLIGHTS then
            return false
        end
        if not NS.IsAdmin or not NS.IsAdmin(sender) then
            return false
        end
        if type(NS.OnShardAdminSeen) == "function" then
            NS.OnShardAdminSeen(sender)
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

    -- 8b. Chunked NIST PQC Signed Spotlights (Zero-Trust Peer Relay): SPOTSC:<ver>|<idx>|<total>|<chunk>
    -- Accepted from ANY peer (no IsAdmin check) ONLY if NIST SP 800-208 LMS signature verifies.
    local scVerStr, scIdxStr, scTotStr, scBody = message:match("^SPOTSC:(%d+)|(%d+)|(%d+)|(.*)$")
    if scVerStr then
        local ver = tonumber(scVerStr)
        local idx = tonumber(scIdxStr)
        local total = tonumber(scTotStr)
        if not ver or not idx or not total or idx < 1 or idx > total or total > MAX_SIGNED_SPOT_CHUNKS then
            return false
        end

        -- Cross-Guild Epidemic Relay Suppression: if ANY guildmate already sends
        -- SPOTSC:<ver>|... over GUILD, mark this version relayed & cancel our pending timer!
        if channel == "GUILD" and normSender ~= me then
            local curRelayed = guildRelayedSpotVersion[shardKey] or 0
            if ver > curRelayed then
                guildRelayedSpotVersion[shardKey] = ver
            end
            if pendingGuildSpotRelay and pendingGuildSpotRelay.shardKey == shardKey and pendingGuildSpotRelay.version <= ver then
                cancelTimerHandle(pendingGuildSpotRelay.timer)
                pendingGuildSpotRelay = nil
            end
        end

        if ver <= (shard.spotVersion or 0) then
            return false
        end

        local bufKey = normSender .. ":" .. tostring(ver)
        local buf = signedSpotChunkBuffers[bufKey]
        if not buf or buf.total ~= total then
            buf = { total = total, received = 0, parts = {} }
            signedSpotChunkBuffers[bufKey] = buf
        end
        if not buf.parts[idx] then
            buf.received = buf.received + 1
        end
        buf.parts[idx] = scBody

        if buf.received >= buf.total then
            local full = {}
            for i = 1, buf.total do
                full[i] = buf.parts[i] or ""
            end
            signedSpotChunkBuffers[bufKey] = nil
            local blobStr = tostring(ver) .. "|" .. table.concat(full)
            local ok = NS.ApplySignedSpotlightBlob(blobStr, false, now, pubKeyHexOverride)
            if ok == true and channel ~= "GUILD" and type(IsInGuild) == "function" and IsInGuild() then
                local relayedVer = guildRelayedSpotVersion[shardKey] or 0
                if ver > relayedVer then
                    scheduleGuildSpotRelay(shardKey, ver, now)
                end
            end
            return ok == true
        end
        return true
    end

    -- 9. Private Admin-Only Tip Telemetry: TIP:<tipId>|<ts>|<kind>|<viaFlag>|<copper>|<recipeName>
    if message:sub(1, 4) == "TIP:" then
        if type(NS.HandleIncomingTipPacket) == "function" then
            local ok = NS.HandleIncomingTipPacket(message:sub(5), sender, channel)
            return ok == true
        end
        return false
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
    local catalog, catalogHash = NS.HydrateLocalCatalogToShard()
    local cachedRecipeCount = 0
    for _ in pairs(catalog or {}) do
        cachedRecipeCount = cachedRecipeCount + 1
    end

    NS.PruneExpiredTradeCrafters()
    NS.PruneExpiredSpotlights()
    NS.ReconcileGuildRoster()
    NS.SendHeartbeat()
    NS.SendSpotlightRequest(true)
    NS.SendDirectorySyncRequest(false)
    if type(NS.RefreshMyProfessionButtons) == "function" then
        NS.RefreshMyProfessionButtons()
    end
    notifyUpdated()

    local statusText
    if cachedRecipeCount > 0 then
        statusText = string.format("Synced (%d recipes)", cachedRecipeCount)
    else
        statusText = "Synced - open a prof to scan"
    end

    return {
        shardKey = shardKey,
        scannedPackets = scannedPackets,
        cachedRecipeCount = cachedRecipeCount,
        lastScanSummary = NS.lastScanSummary,
        statusText = statusText,
        catalogHash = catalogHash,
        queueLength = NS.GetSendQueueLength(),
    }
end

local function startHeartbeatTicker()
    if heartbeatTimerHandle then
        return
    end
    local interval = NS.GetAdaptiveHeartbeatInterval()
    local jitter = math.random() * math.min(30, math.floor(interval * 0.1))
    heartbeatTimerHandle = scheduleCancellableTimer(interval + jitter, function()
        heartbeatTimerHandle = nil
        NS.PruneExpiredTradeCrafters()
        NS.PruneExpiredSpotlights()
        NS.ReconcileGuildRoster()
        NS.SendHeartbeat()
        startHeartbeatTicker()
    end)
end

local function safeRegisterEvent(frame, eventName)
    if frame and type(frame.RegisterEvent) == "function" then
        pcall(frame.RegisterEvent, frame, eventName)
    end
end

local eventFrame = CreateFrame("Frame")
safeRegisterEvent(eventFrame, "ADDON_LOADED")
safeRegisterEvent(eventFrame, "PLAYER_ENTERING_WORLD")
safeRegisterEvent(eventFrame, "PLAYER_LOGOUT")
safeRegisterEvent(eventFrame, "GUILD_ROSTER_UPDATE")
safeRegisterEvent(eventFrame, "CHAT_MSG_ADDON")
safeRegisterEvent(eventFrame, "TRADE_SKILL_SHOW")
safeRegisterEvent(eventFrame, "TRADE_SKILL_UPDATE")
safeRegisterEvent(eventFrame, "TRADE_SKILL_DATA_SOURCE_CHANGED")
safeRegisterEvent(eventFrame, "CRAFT_SHOW")
safeRegisterEvent(eventFrame, "CRAFT_UPDATE")
safeRegisterEvent(eventFrame, "CHAT_MSG_CHANNEL")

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
        if type(ZTRealmDirSnapshot) == "table" and type(NS.ImportSignedSnapshot) == "function" then
            NS.ImportSignedSnapshot(ZTRealmDirSnapshot)
        end

        if db.settings.autoJoinChannel and shard.settings.autoJoinChannel then
            NS.JoinDirectoryChannel()
        end
        NS.SilenceDirectoryChannel()
        NS.HydrateLocalCatalogToShard()
        NS.PruneExpiredTradeCrafters()
        NS.PruneExpiredSpotlights()
        NS.ReconcileGuildRoster()
        NS.SendHeartbeat()
        NS.SendSpotlightRequest(false)
        if loginDreqTimerHandle then
            cancelTimerHandle(loginDreqTimerHandle)
            loginDreqTimerHandle = nil
        end
        if type(C_Timer) == "table" and (type(C_Timer.NewTimer) == "function" or type(C_Timer.After) == "function") then
            loginDreqTimerHandle = scheduleCancellableTimer(2.5, function()
                loginDreqTimerHandle = nil
                NS.SendDirectorySyncRequest(false)
            end)
        else
            NS.SendDirectorySyncRequest(false)
        end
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
        scanActiveTradeSkill(false)
        if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
            C_Timer.After(0.25, function()
                scanActiveTradeSkill(false)
            end)
        end
    elseif event == "TRADE_SKILL_UPDATE" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        scanActiveTradeSkill(false)
    elseif event == "CRAFT_SHOW" then
        NS.ScanCraft(false)
        if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
            C_Timer.After(0.25, function()
                NS.ScanCraft(false)
            end)
        end
    elseif event == "CRAFT_UPDATE" then
        NS.ScanCraft(false)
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
