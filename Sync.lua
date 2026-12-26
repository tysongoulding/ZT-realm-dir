local ADDON_NAME, NS = ...
if type(NS) ~= "table" then NS = {} end

local trim, nowTime = NS.Trim, NS.Now
local PREFIX = NS.PREFIX or "ZTYELP"
local MAX_PACKET_LEN = NS.MAX_PACKET_LEN or 200
local SEND_QUEUE_INTERVAL = NS.SEND_QUEUE_INTERVAL or 0.35
local REQ_DEBOUNCE_WINDOW = NS.REQ_DEBOUNCE_WINDOW or 120
local DREQ_DEBOUNCE_WINDOW = NS.DREQ_DEBOUNCE_WINDOW or 60
local SENDER_DEBOUNCE_WINDOW = NS.SENDER_DEBOUNCE_WINDOW or 60
local MAX_RELAY_CRAFTERS = NS.MAX_RELAY_CRAFTERS or 25
local MAX_SEND_QUEUE = NS.MAX_SEND_QUEUE or 120
local MAX_SIGNED_SPOT_CHUNKS, ACTIVE_PEER_TTL, CHUNK_STALE_TTL = 64, 1200, 60

local prefixRegistered, channelFiltersInstalled = false, false
local heartbeatTimerHandle, loginDreqTimerHandle, sendQueueTicker = nil, nil, nil
local sendQueue, sendQueueKeys = {}, {}
local lastReqSentAt, lastDreqSentAt = 0, 0
local requestedHashByPeer, spotChunkBuffers, signedSpotChunkBuffers, profLinkChunkBuffers = {}, {}, {}, {}
local lastSpotRelayByPeer, lastSpotRelayVerByPeer, activePeersSeen = {}, {}, {}
local lastIncomingDreqBySender, lastIncomingReqBySender, lastIncomingNeedBySender = {}, {}, {}
local pendingDirectoryReplies, guildRelayedSpotVersion, pendingGuildSpotRelay = {}, {}, nil
local latestSeenVersion = nil

function NS.TouchShardData(shard)
    if type(shard) ~= "table" then return 0 end
    shard.dataRev = (tonumber(shard.dataRev) or 0) + 1
    return shard.dataRev
end

local function notifyUpdated(shard)
    if shard then NS.TouchShardData(shard) end
    if NS.OnDataUpdated then NS.OnDataUpdated() end
end

local function printSyncMsg(text)
    if type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[ZT Yellow Pages]|r " .. tostring(text))
    elseif type(print) == "function" then print("[ZT Yellow Pages] " .. tostring(text)) end
end

local function parseSemVer(v)
    if type(v) ~= "string" then return nil end
    local c = trim(v):gsub("^[vV]", "")
    local a, b, p = c:match("^(%d+)%.(%d+)%.(%d+)$")
    if not a then a, b = c:match("^(%d+)%.(%d+)$"); p = "0" end
    if not a then return nil end
    local n1, n2, n3 = tonumber(a), tonumber(b), tonumber(p)
    return n1, n2, n3, string.format("%d.%d.%d", n1, n2, n3)
end

function NS.CompareSemVer(a, b)
    local a1, a2, a3 = parseSemVer(a)
    local b1, b2, b3 = parseSemVer(b)
    if not a1 or not b1 then return 0 end
    if a1 ~= b1 then return a1 > b1 and 1 or -1 end
    if a2 ~= b2 then return a2 > b2 and 1 or -1 end
    if a3 ~= b3 then return a3 > b3 and 1 or -1 end
    return 0
end

function NS.GetLatestSeenVersion() return latestSeenVersion or NS.VERSION or "1.4.0" end
function NS.HasUpdateAvailable() return latestSeenVersion ~= nil and NS.CompareSemVer(latestSeenVersion, NS.VERSION or "1.4.0") > 0 end

local function sanitizeRecipeName(n) return trim(tostring(n or "")):gsub("[|%^\r\n~;]", "-") end
local function sanitizeReagentName(n) return trim(tostring(n or "")):gsub("[|%^\r\n~*;]", "-") end
local function sanitizeSpotField(v) return trim(tostring(v or "")):gsub("[~;|^\r\n]", " ") end
local function isExpired(exp, t) local e = tonumber(exp) or 0; return e > 0 and e <= t end
local function hasAnyKey(tbl) if type(tbl) ~= "table" then return false end; for _, v in pairs(tbl) do if v then return true end end; return false end

local function splitFields(str, sep)
    local out, pos = {}, 1
    while true do
        local idx = str:find(sep, pos, true)
        if not idx then out[#out + 1] = str:sub(pos); break end
        out[#out + 1] = str:sub(pos, idx - 1)
        pos = idx + #sep
    end
    return out
end

local function checkDebounce(map, key, now, window)
    local last = map[key] or 0
    if last > 0 and (now - last) < window then return true end
    map[key] = now
    return false
end

-- Sharded SavedVariables & Per-Character DB
local DEFAULT_DB_SETTINGS = {
    autoJoinChannel = true, parseTradeChat = true, enableAuctionator = true,
    showAuctionatorPrices = true, shoppingListPrefix = "ZT Yellow Pages: ",
    enableTooltips = true, showMinimap = true, tourCompleted = false,
}

local function ensureTables(tbl, keys)
    for i = 1, #keys do if type(tbl[keys[i]]) ~= "table" then tbl[keys[i]] = {} end end
end

local function ensureShardStructure(shard, shardKey)
    shard.shardKey = shardKey
    ensureTables(shard, { "crafters", "recipes", "services", "spotlights", "adminTips", "settings" })
    ensureTables(shard.spotlights, { "main", "byProfession", "newRecipes", "preferred", "serviceSlots" })
    if type(shard.spotVersion) ~= "number" then shard.spotVersion = 0 end
    if type(shard.dataRev) ~= "number" then shard.dataRev = 0 end
    if type(shard.signedSpotBlob) ~= "table" then shard.signedSpotBlob = nil end
    if type(shard.snapshotMeta) ~= "table" then shard.snapshotMeta = { version = 0 }
    elseif type(shard.snapshotMeta.version) ~= "number" then shard.snapshotMeta.version = 0 end
    if shard.settings.autoJoinChannel == nil then shard.settings.autoJoinChannel = true end
    if shard.settings.parseTradeChat == nil then shard.settings.parseTradeChat = true end
    return shard
end

function NS.EnsureCharDB()
    if type(ZTYellowPagesCharDB) ~= "table" then ZTYellowPagesCharDB = {} end
    local c = ZTYellowPagesCharDB
    ensureTables(c, { "professions", "linkedRecipes", "myServices", "tips", "pendingTipReports", "createdByRecipe", "craftedLog" })
    if type(c.catalogHash) ~= "string" then c.catalogHash = "" end
    if type(c.catalogRev) ~= "number" then c.catalogRev = 0 end
    if type(c.lastFullScan) ~= "number" then c.lastFullScan = 0 end
    if type(c.nextTipId) ~= "number" or c.nextTipId < 1 then c.nextTipId = 1 end
    return c
end

function NS.GetActiveShard(shardKey)
    if type(ZTYellowPagesDB) ~= "table" then ZTYellowPagesDB = {} end
    if type(ZTYellowPagesDB.shards) ~= "table" then ZTYellowPagesDB.shards = {} end
    local key = shardKey or NS.GetShardKey()
    if type(ZTYellowPagesDB.shards[key]) ~= "table" then ZTYellowPagesDB.shards[key] = {} end
    return ensureShardStructure(ZTYellowPagesDB.shards[key], key), key
end

function NS.EnsureDB()
    if type(ZTYellowPagesDB) ~= "table" then ZTYellowPagesDB = {} end
    ensureTables(ZTYellowPagesDB, { "shards", "exportedSnapshots", "settings" })
    for k, v in pairs(DEFAULT_DB_SETTINGS) do if ZTYellowPagesDB.settings[k] == nil then ZTYellowPagesDB.settings[k] = v end end
    NS.EnsureCharDB(); NS.GetActiveShard()
    return ZTYellowPagesDB
end

-- Addon Prefix, Timers, Channel & Rate-Limited Outbound Queue
local function registerPrefix()
    if prefixRegistered then return true end
    local fn = (type(C_ChatInfo) == "table" and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
    if type(fn) == "function" then fn(PREFIX); prefixRegistered = true; return true end
    return false
end

local function rawSendAddonMessage(payload, chatType, target)
    if type(payload) ~= "string" or payload == "" then return false end
    if #payload > MAX_PACKET_LEN then payload = payload:sub(1, MAX_PACKET_LEN) end
    registerPrefix()
    if type(C_ChatInfo) == "table" and type(C_ChatInfo.SendAddonMessage) == "function" then
        return C_ChatInfo.SendAddonMessage(PREFIX, payload, chatType, target)
    elseif type(SendAddonMessage) == "function" then
        return SendAddonMessage(PREFIX, payload, chatType, target)
    end
    return false
end

local function scheduleCancellableTimer(delaySeconds, callback)
    local handle = { cancelled = false, delay = delaySeconds, timer = nil }
    local function wrapped() if not handle.cancelled then callback() end end
    if type(C_Timer) == "table" then
        local fn = C_Timer.NewTimer or C_Timer.After
        if type(fn) == "function" then handle.timer = fn(delaySeconds, wrapped) end
    end
    return handle
end

local function cancelTimerHandle(handle)
    if type(handle) ~= "table" then return end
    handle.cancelled = true
    if type(handle.timer) == "table" and type(handle.timer.Cancel) == "function" then pcall(handle.timer.Cancel, handle.timer) end
end

local function isHighPriority(p) return type(p) == "string" and (p == "BYE:" or p:sub(1, 3) == "HB:" or p:sub(1, 7) == "DCLAIM:") end
local function reindexQueueKeys() sendQueueKeys = {}; for i = 1, #sendQueue do sendQueueKeys[sendQueue[i].key] = i end end

local function enqueueSingle(payload, chatType, target, dedupeKey)
    if type(payload) ~= "string" or payload == "" or #payload > MAX_PACKET_LEN then return false end
    local key = tostring(chatType) .. ":" .. tostring(target or "") .. ":" .. tostring(dedupeKey or payload)
    local exIdx = sendQueueKeys[key]
    if exIdx and sendQueue[exIdx] then sendQueue[exIdx].payload = payload; return true end

    if #sendQueue >= (NS.MAX_SEND_QUEUE or MAX_SEND_QUEUE) then
        if not isHighPriority(payload) then return false end
        local evictIdx = 1
        for i = #sendQueue, 1, -1 do if not isHighPriority(sendQueue[i].payload) then evictIdx = i; break end end
        table.remove(sendQueue, evictIdx); reindexQueueKeys()
    end

    local item = { key = key, payload = payload, chatType = chatType, target = target }
    if payload:sub(1, 7) == "DCLAIM:" then
        table.insert(sendQueue, 1, item); reindexQueueKeys()
    else
        local idx = #sendQueue + 1; sendQueue[idx], sendQueueKeys[key] = item, idx
    end
    if not sendQueueTicker and type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        sendQueueTicker = C_Timer.NewTicker(SEND_QUEUE_INTERVAL, function() NS.ProcessSendQueueOnce() end)
    end
    return true
end

local function forEachBroadcastTarget(fn)
    local any = false
    if type(IsInGuild) == "function" and IsInGuild() and fn("GUILD", nil) then any = true end
    if type(IsInRaid) == "function" and IsInRaid() then
        if fn("RAID", nil) then any = true end
    elseif type(IsInGroup) == "function" and IsInGroup() then
        if fn("PARTY", nil) then any = true end
    end
    if type(GetChannelName) == "function" then
        local chId = GetChannelName(NS.CUSTOM_CHANNEL_NAME)
        if type(chId) == "number" and chId > 0 and fn("CHANNEL", chId) then any = true end
    end
    return any
end

function NS.EnqueuePacket(payload, chatType, target, dedupeKey)
    if type(payload) ~= "string" or payload == "" or #payload > MAX_PACKET_LEN then return false end
    if not chatType or chatType == "BROADCAST" then
        return forEachBroadcastTarget(function(ct, tgt) return enqueueSingle(payload, ct, tgt, dedupeKey) end)
    end
    return enqueueSingle(payload, chatType, target, dedupeKey)
end

function NS.ProcessSendQueueOnce()
    if #sendQueue == 0 then return false end
    local item = table.remove(sendQueue, 1)
    sendQueueKeys[item.key] = nil
    for i = 1, #sendQueue do sendQueueKeys[sendQueue[i].key] = i end
    rawSendAddonMessage(item.payload, item.chatType, item.target)
    return true
end

function NS.FlushSendQueue(maxCount)
    local sent, limit = 0, tonumber(maxCount) or math.huge
    while #sendQueue > 0 and sent < limit and NS.ProcessSendQueueOnce() do sent = sent + 1 end
    return sent
end

function NS.GetSendQueueLength() return #sendQueue end
function NS.ClearSendQueue() sendQueue, sendQueueKeys = {}, {} end
function NS.SendPacket(payload, dedupeKey) return NS.EnqueuePacket(payload, "BROADCAST", nil, dedupeKey) end

function NS.ResetSyncRuntime()
    sendQueue, sendQueueKeys, lastReqSentAt, lastDreqSentAt = {}, {}, 0, 0
    requestedHashByPeer, spotChunkBuffers, signedSpotChunkBuffers = {}, {}, {}
    stockChunkBuffers, lastBroadcastedStockSig = {}, nil
    lastSpotRelayByPeer, lastSpotRelayVerByPeer, activePeersSeen = {}, {}, {}
    lastIncomingDreqBySender, lastIncomingReqBySender, lastIncomingNeedBySender = {}, {}, {}
    for k, e in pairs(pendingDirectoryReplies) do cancelTimerHandle(e.timer); pendingDirectoryReplies[k] = nil end
    guildRelayedSpotVersion = {}
    if pendingGuildSpotRelay then cancelTimerHandle(pendingGuildSpotRelay.timer); pendingGuildSpotRelay = nil end
    if heartbeatTimerHandle then cancelTimerHandle(heartbeatTimerHandle); heartbeatTimerHandle = nil end
    if loginDreqTimerHandle then cancelTimerHandle(loginDreqTimerHandle); loginDreqTimerHandle = nil end
    channelFiltersInstalled, latestSeenVersion, NS.lastScanSummary = false, nil, nil
    if NS.ResetTipsRuntime then NS.ResetTipsRuntime() end
end

-- Silent Directory Channel & Player Location / Professions
function NS.ShouldSuppressChannelMessage(chName)
    if type(chName) ~= "string" or chName == "" then return false end
    local target, cleaned = (NS.CUSTOM_CHANNEL_NAME or "ZTYellowPages"):lower(), trim(chName):lower()
    return cleaned == target or cleaned:match("^%d+%.%s*(.+)$") == target
end

local function dirChannelFilter(_, _, _, _, _, chStr, _, _, _, _, chBase)
    return NS.ShouldSuppressChannelMessage(chBase) or NS.ShouldSuppressChannelMessage(chStr)
end

function NS.SilenceDirectoryChannel()
    local chName = NS.CUSTOM_CHANNEL_NAME or "ZTYellowPages"
    if type(ChatFrame_RemoveChannel) == "function" then
        for i = 1, (tonumber(NUM_CHAT_WINDOWS) or 10) do
            local cf = _G["ChatFrame" .. i]
            if cf then pcall(ChatFrame_RemoveChannel, cf, chName) end
        end
    end
    if not channelFiltersInstalled and type(ChatFrame_AddMessageEventFilter) == "function" then
        for _, ev in ipairs({ "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE", "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER" }) do
            pcall(ChatFrame_AddMessageEventFilter, ev, dirChannelFilter)
        end
        channelFiltersInstalled = true
    end
    return true
end

function NS.JoinDirectoryChannel()
    local chId = type(GetChannelName) == "function" and GetChannelName(NS.CUSTOM_CHANNEL_NAME) or nil
    if type(chId) == "number" and chId > 0 then NS.SilenceDirectoryChannel(); return chId, true end
    local joinFn = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
        or (type(JoinChannelByName) == "function" and JoinChannelByName)
    if not joinFn then NS.SilenceDirectoryChannel(); return nil, false end
    joinFn(NS.CUSTOM_CHANNEL_NAME)
    NS.SilenceDirectoryChannel()
    chId = type(GetChannelName) == "function" and GetChannelName(NS.CUSTOM_CHANNEL_NAME) or nil
    return (type(chId) == "number" and chId > 0) and chId or nil, true
end

function NS.GetPlayerLocation()
    local mapID, x, y = 0, 0, 0
    if type(C_Map) == "table" and type(C_Map.GetBestMapForUnit) == "function" then
        mapID = C_Map.GetBestMapForUnit("player") or 0
        local pos = mapID > 0 and type(C_Map.GetPlayerMapPosition) == "function" and C_Map.GetPlayerMapPosition(mapID, "player") or nil
        if pos then
            if type(pos.GetXY) == "function" then x, y = pos:GetXY() else x, y = pos.x, pos.y end
            x, y = x or 0, y or 0
        end
    end
    return mapID, x, y
end

local CRAFTING_PROF_INDEX = {}
for i = 1, #(NS.PROFESSIONS or {}) do CRAFTING_PROF_INDEX[NS.PROFESSIONS[i]:lower()] = NS.PROFESSIONS[i] end

function NS.GetPlayerCraftingProfessions()
    local byName = {}
    local function recordProf(rawName, rank, maxRank, skillLineID)
        if type(rawName) ~= "string" or rawName == "" then return end
        local canon = NS.IsKnownProfession and NS.IsKnownProfession(rawName) and NS.NormalizeProfession(rawName) or CRAFTING_PROF_INDEX[trim(rawName):lower()]
        if not canon then return end
        local r, mr = math.max(0, tonumber(rank) or 0), math.max(0, tonumber(maxRank) or 0)
        local sl = tonumber(skillLineID) or 0
        local ex = byName[canon]
        if not ex then
            byName[canon] = { name = canon, rank = r, maxRank = mr, skillLineID = sl > 0 and sl or nil }
        else
            ex.rank, ex.maxRank = math.max(ex.rank, r), math.max(ex.maxRank, mr)
            if sl > 0 and not ex.skillLineID then ex.skillLineID = sl end
        end
    end

    local function isKnownSpellID(spellID)
        if not spellID then return false end
        local checked, known = false, false
        for _, fn in ipairs({ type(C_SpellBook) == "table" and C_SpellBook.IsSpellKnown or false, type(IsPlayerSpell) == "function" and IsPlayerSpell or false }) do
            if type(fn) == "function" then local ok, res = pcall(fn, spellID); if ok then checked = true; if res == true then known = true end end end
        end
        if (not checked) and type(IsSpellKnown) == "function" then
            local ok, res = pcall(IsSpellKnown, spellID); if ok then checked, known = true, res == true end
        end
        return checked and known
    end

    -- 1. GetProfessions()
    pcall(function()
        if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then return end
        local slots = { GetProfessions() }
        for s = 1, 6 do
            if slots[s] then
                local ok, n, _, r, mr, _, _, sl = pcall(GetProfessionInfo, slots[s])
                if ok then recordProf(n, r, mr, sl) end
            end
        end
    end)

    -- 1b. Modern C_TradeSkillUI active profession info (if a window is open or known lines exist)
    pcall(function()
        if type(C_TradeSkillUI) ~= "table" then return end
        if type(C_TradeSkillUI.GetAllProfessionTradeSkillLines) == "function" and type(C_TradeSkillUI.GetProfessionInfoBySkillLineID) == "function" then
            local okL, lines = pcall(C_TradeSkillUI.GetAllProfessionTradeSkillLines)
            if okL and type(lines) == "table" then
                for _, lineID in ipairs(lines) do
                    local okI, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, lineID)
                    if okI and type(info) == "table" and ((tonumber(info.skillLevel) or 0) > 0 or (tonumber(info.maxSkillLevel) or 0) > 0) then
                        recordProf(info.parentProfessionName or info.professionName or info.name, info.skillLevel, info.maxSkillLevel, info.parentProfessionID or info.professionID or lineID)
                    end
                end
            end
        end
        -- 1c. Direct canonical skillLineID probe (WoW: Forever 1.60.1 C_TradeSkillUI fallback)
        if type(C_TradeSkillUI.GetProfessionInfoBySkillLineID) == "function" and type(NS.PROFESSION_SKILL_LINE_IDS) == "table" then
            for pName, slID in pairs(NS.PROFESSION_SKILL_LINE_IDS) do
                if not byName[pName] then
                    local okI, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, slID)
                    if okI and type(info) == "table" and ((tonumber(info.skillLevel) or 0) > 0 or (tonumber(info.maxSkillLevel) or 0) > 0) then
                        recordProf(pName, info.skillLevel, info.maxSkillLevel, info.parentProfessionID or info.professionID or slID)
                    end
                end
            end
        end
    end)

    -- 2. Classic GetNumSkillLines() with temporary ExpandSkillHeader / CollapseSkillHeader
    pcall(function()
        if type(GetNumSkillLines) ~= "function" or type(GetSkillLineInfo) ~= "function" then return end
        local expanded, expandedAny = {}, false
        if type(ExpandSkillHeader) == "function" then
            for i = (tonumber(GetNumSkillLines()) or 0), 1, -1 do
                local ok, n, isHdr, isExp = pcall(GetSkillLineInfo, i)
                if ok and (isHdr == true or isHdr == 1) and not (isExp == true or isExp == 1) and pcall(ExpandSkillHeader, i) and type(n) == "string" and n ~= "" then
                    expanded[n], expandedAny = true, true
                end
            end
        end
        for i = 1, (tonumber(GetNumSkillLines()) or 0) do
            local ok, n, isHdr, _, r, _, _, mr = pcall(GetSkillLineInfo, i)
            if ok and n and not (isHdr == true or isHdr == 1) then recordProf(n, r, mr) end
        end
        if expandedAny and type(CollapseSkillHeader) == "function" then
            for i = (tonumber(GetNumSkillLines()) or 0), 1, -1 do
                local ok, n, isHdr, isExp = pcall(GetSkillLineInfo, i)
                if ok and (isHdr == true or isHdr == 1) and (isExp == true or isExp == 1) and expanded[n] then pcall(CollapseSkillHeader, i) end
            end
        end
    end)

    -- 3a. Modern C_SpellBook API
    pcall(function()
        if type(C_SpellBook) ~= "table" or not C_SpellBook.GetNumSpellBookSkillLines or not C_SpellBook.GetSpellBookSkillLineInfo then return end
        local bank = (type(Enum) == "table" and type(Enum.SpellBookSpellBank) == "table" and Enum.SpellBookSpellBank.Player) or 0
        for lineIdx = 1, (tonumber(C_SpellBook.GetNumSpellBookSkillLines()) or 0) do
            local ok, info = pcall(C_SpellBook.GetSpellBookSkillLineInfo, lineIdx)
            if ok and type(info) == "table" then
                local off, cnt = tonumber(info.itemIndexOffset or info.offset) or 0, tonumber(info.numSpellBookItems or info.numSlots) or 0
                for slot = off + 1, off + cnt do
                    local sName
                    if C_SpellBook.GetSpellBookItemName then local okN, n = pcall(C_SpellBook.GetSpellBookItemName, slot, bank); if okN and type(n) == "string" and n ~= "" then sName = n end end
                    if not sName and C_SpellBook.GetSpellBookItemInfo then local okS, si = pcall(C_SpellBook.GetSpellBookItemInfo, slot, bank); if okS and type(si) == "table" and type(si.name) == "string" and si.name ~= "" then sName = si.name end end
                    if sName then recordProf(sName, 0, 0) end
                end
            end
        end
    end)

    -- 3b. Legacy Spellbook tabs
    pcall(function()
        local getName = (type(GetSpellBookItemName) == "function" and GetSpellBookItemName) or (type(GetSpellName) == "function" and GetSpellName)
        if not getName or type(GetNumSpellTabs) ~= "function" or type(GetSpellTabInfo) ~= "function" then return end
        local bookType = BOOKTYPE_SPELL or "spell"
        for t = 1, (tonumber(GetNumSpellTabs()) or 0) do
            local okT, _, _, off, cnt = pcall(GetSpellTabInfo, t)
            if okT then
                for slot = (tonumber(off) or 0) + 1, (tonumber(off) or 0) + (tonumber(cnt) or 0) do
                    local okN, n = pcall(getName, slot, bookType); if okN and type(n) == "string" and n ~= "" then recordProf(n, 0, 0) end
                end
            end
        end
    end)

    -- 3c. Direct C_Spell.GetSpellInfo / GetSpellInfo fallback
    pcall(function()
        local hasModern, hasLegacy = type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function", type(GetSpellInfo) == "function"
        if not hasModern and not hasLegacy then return end
        for _, pName in ipairs(NS.PROFESSIONS or {}) do
            if not byName[pName] then
                local foundName, foundID
                if hasModern then local ok, info = pcall(C_Spell.GetSpellInfo, pName); if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then foundName, foundID = info.name, info.spellID end end
                if not foundName and hasLegacy then local ok, n, _, _, _, _, _, sID = pcall(GetSpellInfo, pName); if ok and type(n) == "string" and n ~= "" then foundName, foundID = n, sID end end
                if foundName and isKnownSpellID(foundID) then recordProf(pName, 0, 0) end
            end
        end
    end)

    -- 4. Cached scanned professions
    pcall(function()
        for pName, pData in pairs((type(ZTYellowPagesCharDB) == "table" and ZTYellowPagesCharDB.professions) or {}) do
            if type(pData) == "table" then recordProf(pName, pData.rank, pData.maxRank, pData.skillLineID) end
        end
    end)

    -- 5. Active shard local player crafter record fallback (ensures My Profs always reflects synced self recipes)
    pcall(function()
        local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey()
        local shard = me and NS.GetActiveShard and NS.GetActiveShard()
        local cr = shard and shard.crafters and shard.crafters[me]
        if type(cr) ~= "table" then return end
        if type(cr.profession) == "string" and cr.profession ~= "" then recordProf(cr.profession, 0, 0) end
        if type(cr.professions) == "table" then
            for k, v in pairs(cr.professions) do
                if type(v) == "string" then recordProf(v, 0, 0) elseif v then recordProf(k, 0, 0) end
            end
        end
        if type(cr.recipes) == "table" then
            for rName, on in pairs(cr.recipes) do
                if on then
                    local cat = (NS.GetCatalogRecipe and NS.GetCatalogRecipe(rName)) or (shard.recipes and shard.recipes[rName])
                    if type(cat) == "table" and type(cat.profession) == "string" and cat.profession ~= "" then
                        recordProf(cat.profession, 0, 0)
                    end
                end
            end
        end
    end)

    local result = {}
    for _, pName in ipairs(NS.PROFESSIONS or {}) do
        if byName[pName] then
            if not byName[pName].skillLineID and type(NS.PROFESSION_SKILL_LINE_IDS) == "table" then
                byName[pName].skillLineID = NS.PROFESSION_SKILL_LINE_IDS[pName]
            end
            result[#result + 1] = byName[pName]
        end
    end
    return result
end

function NS.GetPlayerRankedProfessions()
    local all = NS.GetPlayerCraftingProfessions()
    local ranked = {}
    for i = 1, #all do
        if (tonumber(all[i].rank) or 0) > 0 then
            ranked[#ranked + 1] = all[i]
        end
    end
    return ranked
end

function NS.DetectLocalProfessionSpec(profName)
    local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or profName
    local prio = type(NS.SPECIALIZATION_PRIORITY) == "table" and NS.SPECIALIZATION_PRIORITY[normProf] or nil
    if type(prio) ~= "table" or #prio == 0 then return nil end

    local function knowsSpellId(id)
        if type(id) ~= "number" or id <= 0 then return false end
        if type(C_SpellBook) == "table" and type(C_SpellBook.IsSpellKnown) == "function" then
            local ok, v = pcall(C_SpellBook.IsSpellKnown, id); if ok and v == true then return true end
        end
        if type(IsPlayerSpell) == "function" then
            local ok, v = pcall(IsPlayerSpell, id); if ok and v == true then return true end
        end
        if type(IsSpellKnown) == "function" then
            local ok, v = pcall(IsSpellKnown, id); if ok and v == true then return true end
        end
        return false
    end

    local function knowsSpecName(specName)
        if type(specName) ~= "string" or specName == "" then return false end
        local lower = specName:lower()
        if type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
            local n = tonumber(GetNumSkillLines()) or 0
            for i = 1, n do
                local ok, name, isHdr = pcall(GetSkillLineInfo, i)
                if ok and not isHdr and type(name) == "string" and name:lower() == lower then return true end
            end
        end
        if type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function" then
            local ok, info = pcall(C_Spell.GetSpellInfo, specName)
            if ok and type(info) == "table" and knowsSpellId(info.spellID) then return true end
        end
        if type(GetSpellInfo) == "function" then
            local ok, n, _, _, _, _, _, sID = pcall(GetSpellInfo, specName)
            if ok and type(n) == "string" and n ~= "" and knowsSpellId(sID) then return true end
        end
        return false
    end

    local detected = nil
    for i = 1, #prio do
        local code = prio[i]
        local ids = NS.SPECIALIZATION_SPELL_IDS and NS.SPECIALIZATION_SPELL_IDS[code]
        if type(ids) == "table" then
            for j = 1, #ids do
                if knowsSpellId(ids[j]) then detected = code; break end
            end
        end
        if not detected then
            local meta = NS.SPECIALIZATION_META and NS.SPECIALIZATION_META[code]
            if meta and knowsSpecName(meta.name) then detected = code end
        end
        if detected then break end
    end

    if detected then
        if type(ZTYellowPagesCharDB) == "table" and type(ZTYellowPagesCharDB.professions) == "table" and type(ZTYellowPagesCharDB.professions[normProf]) == "table" then
            ZTYellowPagesCharDB.professions[normProf].spec = detected
        end
        return detected
    end
    local charProf = type(ZTYellowPagesCharDB) == "table" and type(ZTYellowPagesCharDB.professions) == "table" and ZTYellowPagesCharDB.professions[normProf] or nil
    if type(charProf) == "table" and type(charProf.spec) == "string" and NS.IsProfessionExclusiveSpec(normProf, charProf.spec) then
        return charProf.spec
    end
    return nil
end

-- Crafter/Recipe Helpers, Reagents, Local Catalog & Hydration
local function ensureCrafterRecord(normName, shardKey)
    local shard = NS.GetActiveShard(shardKey)
    local rec = shard.crafters[normName]
    if type(rec) ~= "table" then rec = { recipes = {}, professions = {}, profLinks = {} }; shard.crafters[normName] = rec
    else ensureTables(rec, { "recipes", "professions", "profLinks" }) end
    return rec, shard
end

local function attachCrafterProf(rec, prof)
    if type(prof) == "string" and prof ~= "" then
        rec.professions[prof] = true
        if not rec.profession or rec.profession == "" then rec.profession = prof end
    end
end

local function normalizeReagentsList(reagents)
    local out, byLower = {}, {}
    for i = 1, #(type(reagents) == "table" and reagents or {}) do
        local r = reagents[i]
        local name = type(r) == "table" and type(r.name) == "string" and sanitizeReagentName(r.name) or ""
        if name ~= "" then
            local count = math.max(1, math.floor(tonumber(r.count) or 1))
            local rItemID = tonumber(r.itemID) or (NS.GetCatalogReagentItemID and tonumber(NS.GetCatalogReagentItemID(name))) or 0
            local lk = name:lower()
            if byLower[lk] then
                byLower[lk].count = byLower[lk].count + count
                if (not byLower[lk].itemID or byLower[lk].itemID <= 0) and rItemID > 0 then byLower[lk].itemID = rItemID end
            else
                local entry = { name = name, count = count, itemID = rItemID > 0 and rItemID or nil }
                byLower[lk], out[#out + 1] = entry, entry
            end
        end
    end
    return out
end

function NS.ParseReagentsText(text)
    if type(text) == "table" then return normalizeReagentsList(text) end
    if type(text) ~= "string" or trim(text) == "" then return {} end
    local rawList = {}
    for seg in text:gmatch("[^,;]+") do
        local item = trim(seg)
        if item ~= "" then
            local c1, n1 = item:match("^(%d+)%s*[xX]%s+(.+)$")
            local n2, c2 = item:match("^(.+)%s+[xX]%s*(%d+)$")
            local n3, c3 = item:match("^(.+)%s+%((%d+)%)$")
            local c4, n4 = item:match("^(%d+)%s+(.+)$")
            local name, count = n1 or n2 or n3 or n4 or item, tonumber(c1 or c2 or c3 or c4) or 1
            name = sanitizeReagentName(name)
            if name ~= "" then rawList[#rawList + 1] = { name = name, count = math.max(1, math.floor(count)) } end
        end
    end
    return normalizeReagentsList(rawList)
end

function NS.ExtractLinkInfo(input)
    if type(input) ~= "string" then return "", nil, nil end
    local cleaned = trim(input)
    if cleaned == "" then return "", nil, nil end
    local lt, ln = cleaned:match("|H(%a+):[^|]+|h%[([^%]]+)%]|h")
    if lt and ln then return sanitizeRecipeName(ln), cleaned, lt:lower() end
    local plain = cleaned:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return sanitizeRecipeName(plain:match("^%[([^%]]+)%]$") or plain), nil, nil
end

local function getCatalogBackfill(name) return NS.GetCatalogRecipe and NS.GetCatalogRecipe(name) or nil end

local function upsertShardRecipe(shard, recipeName, profession, link, reagents, addedAt, spellID, itemID)
    local clean = sanitizeRecipeName(recipeName)
    if clean == "" then return nil end
    local cat = getCatalogBackfill(clean)
    local expProf = NS.NormalizeProfession(profession) or trim(profession or "")
    local normProf = expProf ~= "" and expProf or (cat and type(cat.profession) == "string" and cat.profession) or ""
    local expMats = normalizeReagentsList(reagents)
    local catMats = (cat and type(cat.reagents) == "table" and #cat.reagents > 0) and normalizeReagentsList(cat.reagents) or {}
    local resSpell, resItem = spellID or (cat and cat.spellID) or nil, itemID or (cat and cat.itemID) or nil
    local ex, now = shard.recipes[clean], addedAt or nowTime()

    if type(ex) ~= "table" then
        ex = {
            name = clean, profession = normProf, link = link, reagents = #expMats > 0 and expMats or catMats,
            spellID = resSpell, itemID = resItem, minSkill = cat and cat.minSkill or nil,
            reqLevel = cat and cat.reqLevel or nil, effectiveLevel = cat and cat.effectiveLevel or nil,
            quality = cat and cat.quality or nil, addedAt = now,
        }
        shard.recipes[clean] = ex
    else
        if expProf ~= "" then ex.profession = expProf
        elseif (not ex.profession or ex.profession == "") and normProf ~= "" then ex.profession = normProf end
        if link and link ~= "" then ex.link = link end
        if #expMats > 0 then ex.reagents = expMats
        elseif (type(ex.reagents) ~= "table" or #ex.reagents == 0) and #catMats > 0 then ex.reagents = catMats
        elseif type(ex.reagents) == "table" and #ex.reagents > 0 then ex.reagents = normalizeReagentsList(ex.reagents) end
        if spellID then ex.spellID = spellID elseif not ex.spellID and resSpell then ex.spellID = resSpell end
        if itemID then ex.itemID = itemID elseif not ex.itemID and resItem then ex.itemID = resItem end
        if cat then
            for _, f in ipairs({ "minSkill", "reqLevel", "effectiveLevel", "quality" }) do
                if ex[f] == nil and cat[f] ~= nil then ex[f] = cat[f] end
            end
        end
        if not ex.addedAt or ex.addedAt == 0 then ex.addedAt = now end
    end
    NS.TouchShardData(shard)
    return ex
end

local function linkRecipeToCrafter(shard, rec, name, prof, link, mats, addedAt, spellID, itemID)
    rec.recipes[name] = true
    local rEntry = upsertShardRecipe(shard, name, prof, link, mats, addedAt, spellID, itemID)
    if rEntry then attachCrafterProf(rec, rEntry.profession) end
    return rEntry
end

function NS.GetLocalCatalog()
    local charDB, catalog = NS.EnsureCharDB(), {}
    for profName, profData in pairs(charDB.professions or {}) do
        if type(profData) == "table" and type(profData.recipes) == "table" then
            for rName, e in pairs(profData.recipes) do
                local clean = type(e) == "table" and sanitizeRecipeName(e.name or rName) or ""
                if clean ~= "" then
                    catalog[clean] = {
                        name = clean, profession = NS.NormalizeProfession(e.profession or profName) or profName,
                        link = e.link, reagents = normalizeReagentsList(e.reagents),
                        spellID = e.spellID, itemID = e.itemID, addedAt = tonumber(e.addedAt) or 0,
                    }
                end
            end
        end
    end
    for rName, e in pairs(charDB.linkedRecipes or {}) do
        local clean = type(e) == "table" and sanitizeRecipeName(e.name or rName) or ""
        if clean ~= "" then
            local ex, mats = catalog[clean], normalizeReagentsList(e.reagents)
            local p = (e.profession and e.profession ~= "") and (NS.NormalizeProfession(e.profession) or e.profession) or nil
            if ex then
                if #mats > 0 then ex.reagents = mats end
                if e.link and e.link ~= "" then ex.link = e.link end
                if p then ex.profession = p end
                ex.spellID, ex.itemID = ex.spellID or e.spellID, ex.itemID or e.itemID
            else
                catalog[clean] = { name = clean, profession = p or "", link = e.link, reagents = mats, spellID = e.spellID, itemID = e.itemID, addedAt = tonumber(e.addedAt) or 0 }
            end
        end
    end
    return catalog
end

function NS.ComputeCatalogHash(catalog)
    if type(catalog) ~= "table" then return "" end
    local names = {}
    for rName, entry in pairs(catalog) do if type(entry) == "table" then names[#names + 1] = rName end end
    if #names == 0 then return "" end
    table.sort(names)
    local parts = {}
    for i = 1, #names do
        local name, entry = names[i], catalog[names[i]]
        local mats = normalizeReagentsList(entry.reagents)
        table.sort(mats, function(a, b) if a.name ~= b.name then return a.name < b.name end; return a.count < b.count end)
        local mParts = {}
        for j = 1, #mats do mParts[j] = mats[j].name .. "*" .. mats[j].count end
        parts[i] = name .. "|" .. tostring(entry.profession or "") .. "|" .. table.concat(mParts, "~")
    end
    return NS.HashString(table.concat(parts, ";"))
end

function NS.DeduplicateShardEntities(shard)
    if type(shard) ~= "table" then return 0 end
    local merged = 0
    if type(shard.crafters) == "table" then
        local keys = {}
        for k in pairs(shard.crafters) do keys[#keys + 1] = k end
        for i = 1, #keys do
            local k = keys[i]
            local rec = shard.crafters[k]
            if type(rec) == "table" then
                local canon = NS.NormalizeName(k)
                if canon and canon ~= k then
                    local dst = shard.crafters[canon]
                    if type(dst) ~= "table" then
                        shard.crafters[canon] = rec
                    else
                        ensureTables(dst, { "recipes", "professions", "profLinks" })
                        for rName, on in pairs(rec.recipes or {}) do if on then dst.recipes[rName] = true end end
                        for pName, on in pairs(rec.professions or {}) do if on then dst.professions[pName] = true end end
                        for pName, pLink in pairs(rec.profLinks or {}) do
                            if type(pLink) == "string" and pLink ~= "" and not dst.profLinks[pName] then dst.profLinks[pName] = pLink end
                        end
                        if rec.source == "addon" then dst.source, dst.localOnly, dst.tradeExpired = "addon", nil, nil end
                        if (tonumber(rec.lastSeen) or 0) > (tonumber(dst.lastSeen) or 0) then
                            dst.lastSeen = rec.lastSeen
                            if (tonumber(rec.zoneID) or 0) > 0 then dst.zoneID, dst.x, dst.y = rec.zoneID, rec.x, rec.y end
                        end
                        if rec.online == true then dst.online = true end
                        if (not dst.profession or dst.profession == "") and type(rec.profession) == "string" and rec.profession ~= "" then
                            dst.profession = rec.profession
                        end
                    end
                    shard.crafters[k] = nil
                    merged = merged + 1
                end
            end
        end
    end
    if type(shard.services) == "table" then
        local sKeys = {}
        for k in pairs(shard.services) do sKeys[#sKeys + 1] = k end
        for i = 1, #sKeys do
            local k = sKeys[i]
            local rec = shard.services[k]
            if type(rec) == "table" then
                local canon = NS.NormalizeName(k)
                if canon and canon ~= k then
                    local dst = shard.services[canon]
                    if type(dst) ~= "table" then
                        shard.services[canon] = rec
                    else
                        if type(dst.items) ~= "table" then dst.items = {} end
                        for id, it in pairs(rec.items or {}) do
                            if type(it) == "table" and not dst.items[id] then dst.items[id] = it end
                        end
                        if (tonumber(rec.lastSeen) or 0) > (tonumber(dst.lastSeen) or 0) then dst.lastSeen = rec.lastSeen end
                        if rec.online == true then dst.online = true end
                    end
                    shard.services[k] = nil
                    merged = merged + 1
                end
            end
        end
    end
    if merged > 0 then NS.TouchShardData(shard) end
    return merged
end

function NS.HydrateLocalCatalogToShard()
    NS.EnsureDB()
    local charDB, catalog = NS.EnsureCharDB(), NS.GetLocalCatalog()
    local hash = NS.ComputeCatalogHash(catalog)
    charDB.catalogHash = hash
    local shard = NS.GetActiveShard()
    NS.DeduplicateShardEntities(shard)
    local me = NS.GetLocalPlayerKey()
    if not me then return catalog, hash end

    local rec = ensureCrafterRecord(me)
    local mapID, x, y = NS.GetPlayerLocation()
    rec.source, rec.localOnly, rec.tradeExpired, rec.online = "addon", nil, nil, true
    rec.zoneID, rec.x, rec.y, rec.lastSeen = mapID, x, y, nowTime()
    rec.catalogHash, rec.catalogRev, rec.recipes, rec.professions, rec.profLinks = hash, charDB.catalogRev or 0, {}, {}, {}
    for pName, pData in pairs(charDB.professions or {}) do
        if type(pData) == "table" and type(pData.profLink) == "string" and pData.profLink ~= "" then
            rec.profLinks[pName] = pData.profLink
        end
    end
    for rName, e in pairs(catalog) do
        attachCrafterProf(rec, e.profession)
        linkRecipeToCrafter(shard, rec, rName, e.profession, e.link, e.reagents, e.addedAt, e.spellID, e.itemID)
    end
    NS.TouchShardData(shard)
    return catalog, hash
end

-- Packet Builders (all strictly <= MAX_PACKET_LEN = 200 bytes)
local function packDelimited(header, items, sep, maxLen)
    local packets, maxBody, current = {}, maxLen - #header, ""
    if maxBody < 8 then return packets end
    for i = 1, #items do
        local item = items[i]
        if item ~= "" then
            if #item > maxBody then item = item:sub(1, maxBody) end
            if current == "" then current = item
            elseif (#current + #sep + #item) <= maxBody then current = current .. sep .. item
            else packets[#packets + 1] = header .. current; current = item end
        end
    end
    if current ~= "" then packets[#packets + 1] = header .. current end
    return packets
end

function NS.BuildRecipePackets(recipeList, profession)
    local profClean = sanitizeRecipeName(profession or "")
    local header = profClean ~= "" and ("REC:" .. profClean .. "^") or "REC:"
    if MAX_PACKET_LEN - #header < 16 then header = "REC:" end
    local cleanList = {}
    for i = 1, #recipeList do local c = sanitizeRecipeName(recipeList[i]); if c ~= "" then cleanList[#cleanList + 1] = c end end
    return packDelimited(header, cleanList, "|", MAX_PACKET_LEN)
end

function NS.BuildReagentPackets(recipeName, reagents)
    local rClean, list = sanitizeRecipeName(recipeName), normalizeReagentsList(reagents)
    if rClean == "" or #list == 0 then return {} end
    if #("MAT+:" .. rClean .. "^") >= MAX_PACKET_LEN - 8 then rClean = rClean:sub(1, math.max(1, MAX_PACKET_LEN - 20)) end
    local firstPfx, contPfx = "MAT:" .. rClean .. "^", "MAT+:" .. rClean .. "^"
    local packets, pfx, maxBody, current = {}, firstPfx, MAX_PACKET_LEN - #firstPfx, ""
    for i = 1, #list do
        local tok = sanitizeReagentName(list[i].name) .. "*" .. list[i].count
        if #tok > maxBody then tok = tok:sub(1, maxBody) end
        if current == "" then current = tok
        elseif (#current + 1 + #tok) <= maxBody then current = current .. "~" .. tok
        else packets[#packets + 1] = pfx .. current; pfx = contPfx; maxBody = MAX_PACKET_LEN - #pfx; current = tok end
    end
    if current ~= "" then packets[#packets + 1] = pfx .. current end
    return packets
end

local function queueCatalogEntries(entriesMap, chatType, target)
    local byProf, profOrder, matList, rNames = {}, {}, {}, {}
    for rName in pairs(entriesMap) do rNames[#rNames + 1] = rName end
    table.sort(rNames)
    for _, rName in ipairs(rNames) do
        local e = entriesMap[rName]
        if type(e) == "table" then
            local prof = e.profession or ""
            if not byProf[prof] then byProf[prof], profOrder[#profOrder + 1] = {}, prof end
            byProf[prof][#byProf[prof] + 1] = rName
            if type(e.reagents) == "table" and #e.reagents > 0 then matList[#matList + 1] = { name = rName, reagents = e.reagents } end
        end
    end
    table.sort(profOrder)
    local count = 0
    for _, prof in ipairs(profOrder) do
        for _, pkt in ipairs(NS.BuildRecipePackets(byProf[prof], prof)) do if NS.EnqueuePacket(pkt, chatType, target) then count = count + 1 end end
    end
    for _, m in ipairs(matList) do
        for _, pkt in ipairs(NS.BuildReagentPackets(m.name, m.reagents)) do if NS.EnqueuePacket(pkt, chatType, target) then count = count + 1 end end
    end
    return count
end

local function formatHB(hash, rev)
    local mapID, x, y = NS.GetPlayerLocation()
    return string.format("HB:%d:%.4f:%.4f:%s:%d:%s", mapID, x, y, hash or "", rev or 0, tostring(NS.VERSION or "1.4.0"))
end

function NS.SendHeartbeat(immediate)
    NS.EnsureDB()
    local charDB, _, hash = NS.EnsureCharDB(), NS.HydrateLocalCatalogToShard()
    local payload = formatHB(hash, charDB.catalogRev)
    NS.EnqueuePacket(payload, "BROADCAST", nil, "HB")
    if immediate then NS.FlushSendQueue() end
    notifyUpdated()
    return payload
end

function NS.SendLogout()
    NS.EnsureDB()
    local me = NS.GetLocalPlayerKey()
    if me then
        local rec, shard = ensureCrafterRecord(me)
        rec.online, rec.lastLogout = false, nowTime()
        if NS.SyncServicePresence then NS.SyncServicePresence(me, false, rec.lastLogout) end
        NS.TouchShardData(shard)
    end
    return forEachBroadcastTarget(function(ct, tgt) rawSendAddonMessage("BYE:", ct, tgt); return true end)
end

function NS.SendSpotlightRequest(force)
    local shard, now = NS.GetActiveShard(), nowTime()
    if not force and lastReqSentAt > 0 and (now - lastReqSentAt) < REQ_DEBOUNCE_WINDOW then return false, nil end
    lastReqSentAt = now
    local payload = string.format("REQ:%d", tonumber(shard.spotVersion) or 0)
    NS.EnqueuePacket(payload, "BROADCAST", nil, "REQ")
    return true, payload
end

-- Profession Scanning (Classic TradeSkill, Classic Craft & Modern C_TradeSkillUI)
local function inferProfessionFromRecipes(scannedRecipes)
    local counts, bestProf, bestCount = {}, nil, 0
    for i = 1, #scannedRecipes do
        local item = scannedRecipes[i]
        local cat = getCatalogBackfill(item.name) or (item.spellID and NS.GetCatalogRecipeBySpellID and NS.GetCatalogRecipeBySpellID(item.spellID))
        local p = cat and type(cat.profession) == "string" and NS.IsKnownProfession(cat.profession) and NS.NormalizeProfession(cat.profession) or nil
        if p then
            counts[p] = (counts[p] or 0) + 1
            if counts[p] > bestCount then bestProf, bestCount = p, counts[p] end
        end
    end
    return bestProf
end

local function normalizeTradeLink(raw, profName)
    if type(raw) ~= "string" or raw == "" then return nil, nil end
    local cleaned = raw:gsub("[\r\n]", "")
    local payload = cleaned:match("|H(trade:[^|]+)|h")
    if not payload then
        local direct = trim(cleaned)
        if direct:match("^trade:[^|]+$") then payload = direct end
    end
    if not payload or #payload < 6 or #payload > 1200 then return nil, nil end
    local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or trim(tostring(profName or "Profession"))
    if normProf == "" then normProf = "Profession" end
    local fullLink = cleaned:find("|Htrade:", 1, true) and cleaned or ("|cffffd000|H" .. payload .. "|h[" .. normProf .. "]|h|r")
    return fullLink, payload
end

local function captureOpenTradeSkillLink(profName)
    local raw = nil
    if type(C_TradeSkillUI) == "table" and type(C_TradeSkillUI.GetTradeSkillListLink) == "function" then
        local ok, res = pcall(C_TradeSkillUI.GetTradeSkillListLink)
        if ok and type(res) == "string" and res ~= "" then raw = res end
    end
    if (not raw or raw == "") and type(GetTradeSkillListLink) == "function" then
        local ok, res = pcall(GetTradeSkillListLink)
        if ok and type(res) == "string" and res ~= "" then raw = res end
    end
    if not raw or raw == "" then return nil end
    local fullLink = normalizeTradeLink(raw, profName)
    return fullLink
end

function NS.BuildProfessionLinkPackets(profName, profLink)
    local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or nil
    if not normProf then return {} end
    local _, payload = normalizeTradeLink(profLink, normProf)
    if not payload then return {} end
    local shortCode = (NS.PROFESSION_SHORT and NS.PROFESSION_SHORT[normProf]) or normProf:sub(1, 4):upper()
    local maxBody = MAX_PACKET_LEN - #("PL:" .. shortCode .. "|16|16|")
    if maxBody < 16 then return {} end
    local chunks, pos = {}, 1
    while pos <= #payload do
        chunks[#chunks + 1] = payload:sub(pos, pos + maxBody - 1)
        pos = pos + maxBody
    end
    if #chunks == 0 or #chunks > 16 then return {} end
    local packets = {}
    for i = 1, #chunks do
        local pkt = string.format("PL:%s|%d|%d|%s", shortCode, i, #chunks, chunks[i])
        if #pkt <= MAX_PACKET_LEN then packets[#packets + 1] = pkt end
    end
    return packets
end

local function queueProfessionLinks(onlyProf, chatType, target)
    local charDB = NS.EnsureCharDB()
    local queued = 0
    for pName, pData in pairs(charDB.professions or {}) do
        if (not onlyProf or onlyProf == pName) and type(pData) == "table" and type(pData.profLink) == "string" and pData.profLink ~= "" then
            local pkts = NS.BuildProfessionLinkPackets(pName, pData.profLink)
            for i = 1, #pkts do
                if NS.EnqueuePacket(pkts[i], chatType or "BROADCAST", target, "PL:" .. pName .. ":" .. i .. ":" .. tostring(target or "ALL")) then
                    queued = queued + 1
                end
            end
        end
    end
    return queued
end

function NS.GetCharacterProfessionLink(nameOrNorm, profName)
    local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or nil
    if not normProf then return nil, nil end
    local raw = trim(tostring(nameOrNorm or ""))
    if raw == "" then return nil, nil end
    local shard = NS.GetActiveShard()
    local norm = (NS.NormalizeName and NS.NormalizeName(raw)) or raw:lower()
    local cr = shard and shard.crafters and shard.crafters[norm] or nil
    if not cr and shard and shard.crafters then
        local q = raw:lower()
        for k, v in pairs(shard.crafters) do
            local dn = ((NS.FormatDisplayName and NS.FormatDisplayName(k)) or k):lower()
            if k:lower() == q or dn == q then norm, cr = k, v; break end
        end
    end
    local link = (type(cr) == "table" and type(cr.profLinks) == "table") and cr.profLinks[normProf] or nil
    if (not link or link == "") and norm == NS.GetLocalPlayerKey() then
        local cdb = type(ZTYellowPagesCharDB) == "table" and ZTYellowPagesCharDB.professions and ZTYellowPagesCharDB.professions[normProf]
        if type(cdb) == "table" and type(cdb.profLink) == "string" and cdb.profLink ~= "" then link = cdb.profLink end
    end
    if type(link) ~= "string" or link == "" then return nil, nil end
    return normalizeTradeLink(link, normProf)
end

function NS.OpenCharacterProfessionLink(nameOrNorm, profName)
    local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or nil
    if not normProf then return false, "invalid_profession" end
    local fullLink, payload = NS.GetCharacterProfessionLink(nameOrNorm, normProf)
    if fullLink and payload then
        if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and type(NS.InsertLinkIntoChat) == "function" then
            NS.InsertLinkIntoChat(fullLink)
            return true, "linked_chat", fullLink
        end
        if type(SetItemRef) == "function" then
            local ok = pcall(SetItemRef, payload, fullLink, "LeftButton")
            if ok then return true, "opened_link", fullLink end
        end
        return false, "no_setitemref", fullLink
    end
    local norm = (NS.NormalizeName and NS.NormalizeName(nameOrNorm)) or tostring(nameOrNorm or ""):lower()
    if norm == NS.GetLocalPlayerKey() then
        local cdb = type(ZTYellowPagesCharDB) == "table" and ZTYellowPagesCharDB.professions and ZTYellowPagesCharDB.professions[normProf]
        local slID = type(cdb) == "table" and tonumber(cdb.skillLineID) or nil
        if slID and type(C_TradeSkillUI) == "table" and type(C_TradeSkillUI.OpenTradeSkill) == "function" then
            local ok = pcall(C_TradeSkillUI.OpenTradeSkill, slID)
            if ok then return true, "opened_self" end
        end
    end
    return false, "not_synced"
end

local function commitScannedProfession(profName, scannedRecipes, forceBroadcast, rank, maxRank, skillLineID, profLink)
    NS.EnsureDB()
    local charDB = NS.EnsureCharDB()
    local normProf = (NS.IsKnownProfession(profName) and NS.NormalizeProfession(profName))
        or inferProfessionFromRecipes(scannedRecipes)
        or NS.NormalizeProfession(profName)
        or profName
    local oldCatalog = NS.GetLocalCatalog()
    local oldHash = charDB.catalogHash or NS.ComputeCatalogHash(oldCatalog)
    local now, profMap = nowTime(), {}

    for i = 1, #scannedRecipes do
        local item = scannedRecipes[i]
        local cat = getCatalogBackfill(item.name) or (item.spellID and NS.GetCatalogRecipeBySpellID and NS.GetCatalogRecipeBySpellID(item.spellID))
        local recName = (cat and type(cat.name) == "string" and cat.name ~= "") and cat.name or item.name
        local prev = oldCatalog[recName] or oldCatalog[item.name]
        local mats = normalizeReagentsList(item.reagents)
        if #mats == 0 and cat and type(cat.reagents) == "table" and #cat.reagents > 0 then mats = normalizeReagentsList(cat.reagents) end
        profMap[recName] = {
            name = recName, profession = normProf, link = item.link or (prev and prev.link), reagents = mats,
            spellID = item.spellID or (prev and prev.spellID) or (cat and cat.spellID) or nil,
            itemID = item.itemID or (prev and prev.itemID) or (cat and cat.itemID) or nil,
            addedAt = (prev and prev.addedAt and prev.addedAt > 0) and prev.addedAt or now,
        }
    end

    local prevProf = type(charDB.professions[normProf]) == "table" and charDB.professions[normProf] or nil
    local finalRank = math.max(tonumber(rank) or 0, (prevProf and tonumber(prevProf.rank)) or 0)
    local finalMaxRank = math.max(tonumber(maxRank) or 0, (prevProf and tonumber(prevProf.maxRank)) or 0)
    local finalSkillLine = (tonumber(skillLineID) or 0) > 0 and tonumber(skillLineID) or (prevProf and prevProf.skillLineID) or nil
    local normLink = profLink and select(1, normalizeTradeLink(profLink, normProf)) or nil
    local prevLink = prevProf and prevProf.profLink or nil
    local finalProfLink = normLink or prevLink or nil
    local linkChanged = (finalProfLink ~= nil and finalProfLink ~= prevLink)
    charDB.professions[normProf] = { recipes = profMap, scannedAt = now, rank = finalRank, maxRank = finalMaxRank, skillLineID = finalSkillLine, profLink = finalProfLink }
    charDB.lastFullScan = now

    local _, newHash = NS.HydrateLocalCatalogToShard()
    local me = NS.GetLocalPlayerKey()
    if me then
        local rec = ensureCrafterRecord(me)
        rec.profession = normProf
        rec.professions[normProf] = true
        if finalProfLink then rec.profLinks[normProf] = finalProfLink end
    end
    NS.lastScanSummary = string.format("Scanned %s: %d recipes", tostring(normProf), #scannedRecipes)

    if not forceBroadcast and newHash == oldHash then
        local qLink = linkChanged and queueProfessionLinks(normProf, "BROADCAST", nil) or 0
        if NS.RefreshMyProfessionButtons then NS.RefreshMyProfessionButtons() end
        notifyUpdated()
        return qLink, #scannedRecipes, normProf
    end

    charDB.catalogRev, charDB.catalogHash = (charDB.catalogRev or 0) + 1, newHash
    if me then local rec = ensureCrafterRecord(me); rec.catalogHash, rec.catalogRev = newHash, charDB.catalogRev end
    local changed = {}
    for rName, e in pairs(profMap) do
        local oldE = oldCatalog[rName]
        if forceBroadcast or not oldE or NS.ComputeCatalogHash({ [rName] = oldE }) ~= NS.ComputeCatalogHash({ [rName] = e }) then
            changed[rName] = e
        end
    end

    local queued = queueCatalogEntries(changed, "BROADCAST", nil)
    if finalProfLink then queued = queued + queueProfessionLinks(normProf, "BROADCAST", nil) end
    NS.EnqueuePacket(formatHB(newHash, charDB.catalogRev), "BROADCAST", nil, "HB")
    printSyncMsg(NS.lastScanSummary)
    if NS.RefreshMyProfessionButtons then NS.RefreshMyProfessionButtons() end
    notifyUpdated()
    return queued, #scannedRecipes, normProf
end

local function isExternalTradeSkill()
    if type(IsTradeSkillLinked) == "function" then local ok, res = pcall(IsTradeSkillLinked); if ok and res then return true end end
    if type(C_TradeSkillUI) == "table" then
        if type(C_TradeSkillUI.IsTradeSkillLinked) == "function" then local ok, res = pcall(C_TradeSkillUI.IsTradeSkillLinked); if ok and res then return true end end
        if type(C_TradeSkillUI.IsTradeSkillGuild) == "function" then local ok, res = pcall(C_TradeSkillUI.IsTradeSkillGuild); if ok and res then return true end end
    end
    return false
end

local function scanLegacyAPI(numFn, infoFn, lineFn, defaultProf, recLinkFn, itemLinkFn, numReagFn, reagInfoFn, isCraft, forceBroadcast)
    if type(numFn) ~= "function" or type(infoFn) ~= "function" then return 0, 0 end
    if (not isCraft) and isExternalTradeSkill() then return 0, 0 end
    if (not isCraft) and type(ExpandTradeSkillSubClass) == "function" then pcall(ExpandTradeSkillSubClass, 0) end
    local okNum, rawNum = pcall(numFn)
    local total = (okNum and tonumber(rawNum)) or 0
    if total <= 0 then return 0, 0 end

    local profName, profRank, profMaxRank = defaultProf, 0, 0
    if type(lineFn) == "function" then
        local okL, ln, rk, mrk = pcall(lineFn)
        if okL and type(ln) == "string" and ln ~= "" and ln ~= "UNKNOWN" then
            profName, profRank, profMaxRank = ln, tonumber(rk) or 0, tonumber(mrk) or 0
        end
    end

    local recipes, seen = {}, {}
    for i = 1, total do
        local okI, sName, a2, a3 = pcall(infoFn, i)
        local sType = isCraft and a3 or a2
        if okI and type(sName) == "string" and sName ~= "" and sType ~= "header" and sType ~= "subheader" and (not isCraft or a2 ~= "header") then
            local clean = sanitizeRecipeName(sName)
            if clean ~= "" and not seen[clean] then
                seen[clean] = true
                local link
                if type(recLinkFn) == "function" then local ok, rl = pcall(recLinkFn, i); if ok then link = rl end end
                if (not link or link == "") and type(itemLinkFn) == "function" then local ok, il = pcall(itemLinkFn, i); if ok then link = il end end
                local reagents = {}
                if type(numReagFn) == "function" and type(reagInfoFn) == "function" then
                    local okNR, nr = pcall(numReagFn, i)
                    for j = 1, ((okNR and tonumber(nr)) or 0) do
                        local okRI, rName, _, rCnt = pcall(reagInfoFn, i, j)
                        if okRI and type(rName) == "string" and rName ~= "" then
                            reagents[#reagents + 1] = { name = sanitizeReagentName(rName), count = math.max(1, tonumber(rCnt) or 1) }
                        end
                    end
                end
                recipes[#recipes + 1] = { name = clean, link = link, reagents = reagents }
            end
        end
    end
    if #recipes == 0 then return 0, 0 end
    local profLink = (not isCraft) and captureOpenTradeSkillLink(profName) or nil
    return commitScannedProfession(profName, recipes, forceBroadcast, profRank, profMaxRank, nil, profLink)
end

function NS.ScanTradeSkill(f) return scanLegacyAPI(GetNumTradeSkills, GetTradeSkillInfo, GetTradeSkillLine, "TradeSkill", GetTradeSkillRecipeLink, GetTradeSkillItemLink, GetTradeSkillNumReagents, GetTradeSkillReagentInfo, false, f) end
function NS.ScanCraft(f) return scanLegacyAPI(GetNumCrafts, GetCraftInfo, GetCraftDisplaySkillLine, "Enchanting", GetCraftRecipeLink, GetCraftItemLink, GetCraftNumReagents, GetCraftReagentInfo, true, f) end

function NS.ScanModernTradeSkill(forceBroadcast)
    if type(C_TradeSkillUI) ~= "table" or not C_TradeSkillUI.GetRecipeInfo then return 0, 0 end
    if isExternalTradeSkill() then return 0, 0 end

    local recipeIDs = nil
    if type(C_TradeSkillUI.GetAllRecipeIDs) == "function" then
        local okIDs, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
        if okIDs and type(ids) == "table" and #ids > 0 then recipeIDs = ids end
    end
    if (not recipeIDs or #recipeIDs == 0) and type(C_TradeSkillUI.GetFilteredRecipeIDs) == "function" then
        local okIDs, ids = pcall(C_TradeSkillUI.GetFilteredRecipeIDs)
        if okIDs and type(ids) == "table" and #ids > 0 then recipeIDs = ids end
    end
    if not recipeIDs or #recipeIDs == 0 then return 0, 0 end

    local profName, profRank, profMaxRank, skillLineID = "", 0, 0, nil
    local function tryProfInfo(fn)
        if type(fn) ~= "function" then return end
        local ok, info = pcall(fn)
        if ok and type(info) == "table" then
            local cand = info.parentProfessionName or info.professionName or info.name
            if type(cand) == "string" and cand ~= "" and cand ~= "UNKNOWN" then
                if profName == "" or (not NS.IsKnownProfession(profName) and NS.IsKnownProfession(cand)) then
                    profName = cand
                end
            end
            if (tonumber(info.skillLevel) or 0) > profRank then profRank = tonumber(info.skillLevel) or 0 end
            if (tonumber(info.maxSkillLevel) or 0) > profMaxRank then profMaxRank = tonumber(info.maxSkillLevel) or 0 end
            if not skillLineID and (tonumber(info.parentProfessionID) or tonumber(info.professionID)) then
                skillLineID = tonumber(info.parentProfessionID) or tonumber(info.professionID)
            end
        end
    end
    tryProfInfo(C_TradeSkillUI.GetBaseProfessionInfo)
    tryProfInfo(C_TradeSkillUI.GetChildProfessionInfo)
    if (profName == "" or not NS.IsKnownProfession(profName)) and type(C_TradeSkillUI.GetTradeSkillLine) == "function" then
        local ok, slID, ln, rk, mrk = pcall(C_TradeSkillUI.GetTradeSkillLine)
        if ok then
            if type(ln) == "string" and ln ~= "" and ln ~= "UNKNOWN" and (profName == "" or NS.IsKnownProfession(ln)) then profName = ln end
            if (tonumber(rk) or 0) > profRank then profRank = tonumber(rk) or 0 end
            if (tonumber(mrk) or 0) > profMaxRank then profMaxRank = tonumber(mrk) or 0 end
            if not skillLineID and tonumber(slID) then skillLineID = tonumber(slID) end
        end
    end
    if profName == "" then profName = "TradeSkill" end

    local rawInfos, hasLearnedBool = {}, false
    for _, recipeID in ipairs(recipeIDs) do
        local okI, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
        if okI and type(info) == "table" and info.isRecraft ~= true and info.isDummyRecipe ~= true
            and info.type ~= "header" and info.type ~= "subheader"
            and type(info.name) == "string" and info.name ~= ""
        then
            if type(info.learned) == "boolean" then hasLearnedBool = true end
            rawInfos[#rawInfos + 1] = { id = info.recipeID or recipeID, info = info }
        end
    end

    local recipes, seen = {}, {}
    for _, entry in ipairs(rawInfos) do
        local recipeID, info = entry.id, entry.info
        local isLearned = hasLearnedBool and (info.learned == true)
            or ((not hasLearnedBool) and info.learned ~= false and info.learned ~= 0 and info.disabled ~= true)
        if isLearned then
            local clean = sanitizeRecipeName(info.name)
            if clean ~= "" and not seen[clean] then
                seen[clean] = true
                local link = info.hyperlink
                if (not link or link == "") and C_TradeSkillUI.GetRecipeLink then
                    local okL, rl = pcall(C_TradeSkillUI.GetRecipeLink, recipeID); if okL and type(rl) == "string" and rl ~= "" then link = rl end
                end
                local reagents, outItemID = {}, info.outputItemID
                if C_TradeSkillUI.GetRecipeSchematic then
                    local okS, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
                    if okS and type(sch) == "table" then
                        outItemID = outItemID or sch.outputItemID
                        for _, slot in ipairs(type(sch.reagentSlotSchematics) == "table" and sch.reagentSlotSchematics or {}) do
                            local r0 = type(slot) == "table" and type(slot.reagents) == "table" and slot.reagents[1] or nil
                            local rName = type(r0) == "table" and type(r0.name) == "string" and r0.name ~= "" and r0.name or nil
                            if not rName and type(r0) == "table" and r0.itemID then
                                if type(C_Item) == "table" and C_Item.GetItemNameByID then local ok, n = pcall(C_Item.GetItemNameByID, r0.itemID); if ok and type(n) == "string" and n ~= "" then rName = n end end
                                if not rName and type(GetItemInfo) == "function" then local ok, n = pcall(GetItemInfo, r0.itemID); if ok and type(n) == "string" and n ~= "" then rName = n end end
                            end
                            if type(rName) == "string" and rName ~= "" then
                                reagents[#reagents + 1] = { name = sanitizeReagentName(rName), count = math.max(1, tonumber(slot.quantityRequired) or 1) }
                            end
                        end
                    end
                end
                recipes[#recipes + 1] = { name = clean, link = link, reagents = reagents, spellID = recipeID, itemID = outItemID }
            end
        end
    end
    if #recipes == 0 then return 0, 0 end
    local profLink = captureOpenTradeSkillLink(profName)
    return commitScannedProfession(profName, recipes, forceBroadcast, profRank, profMaxRank, skillLineID, profLink)
end

local function scanActiveTradeSkill(f) local q, c = NS.ScanTradeSkill(f); if (c or 0) > 0 then return q, c end; return NS.ScanModernTradeSkill(f) end
function NS.ScanOpenProfession(f) local q1, c1 = scanActiveTradeSkill(f); local q2, c2 = NS.ScanCraft(f); return (q1 or 0) + (q2 or 0), (c1 or 0) + (c2 or 0) end

function NS.GetScanDiagnostics()
    local charDB, shard, shardKey = NS.EnsureCharDB(), NS.GetActiveShard()
    local me = NS.GetLocalPlayerKey()
    local localCat = NS.GetLocalCatalog()
    local localCount = 0; for _ in pairs(localCat) do localCount = localCount + 1 end
    local shardMe = me and shard.crafters[me] or nil
    local shardMeCount = 0
    if type(shardMe) == "table" and type(shardMe.recipes) == "table" then
        for _, on in pairs(shardMe.recipes) do if on then shardMeCount = shardMeCount + 1 end end
    end
    local profs = NS.GetPlayerCraftingProfessions()
    local profLabels = {}
    for i = 1, #profs do profLabels[i] = profs[i].name .. "(" .. tostring(profs[i].rank or 0) .. ")" end

    local modReady, modAll, modFilt, modBase, modChild, sampleRec = "n/a", 0, 0, "nil", "nil", "none"
    if type(C_TradeSkillUI) == "table" then
        if C_TradeSkillUI.IsTradeSkillReady then local ok, r = pcall(C_TradeSkillUI.IsTradeSkillReady); modReady = ok and tostring(r) or "err" end
        local ids = nil
        if C_TradeSkillUI.GetAllRecipeIDs then local ok, t = pcall(C_TradeSkillUI.GetAllRecipeIDs); if ok and type(t) == "table" then modAll = #t; ids = t end end
        if C_TradeSkillUI.GetFilteredRecipeIDs then local ok, t = pcall(C_TradeSkillUI.GetFilteredRecipeIDs); if ok and type(t) == "table" then modFilt = #t; if not ids or #ids == 0 then ids = t end end end
        if C_TradeSkillUI.GetBaseProfessionInfo then local ok, t = pcall(C_TradeSkillUI.GetBaseProfessionInfo); if ok and type(t) == "table" then modBase = tostring(t.parentProfessionName or t.professionName or t.name or "?") end end
        if C_TradeSkillUI.GetChildProfessionInfo then local ok, t = pcall(C_TradeSkillUI.GetChildProfessionInfo); if ok and type(t) == "table" then modChild = tostring(t.parentProfessionName or t.professionName or t.name or "?") end end
        if ids and ids[1] and C_TradeSkillUI.GetRecipeInfo then
            local ok, r = pcall(C_TradeSkillUI.GetRecipeInfo, ids[1])
            if ok and type(r) == "table" then sampleRec = tostring(ids[1]) .. ":" .. tostring(r.name) .. "(learned=" .. tostring(r.learned) .. ")" end
        end
    end
    local legNum, legLine, crNum = 0, "nil", 0
    if type(GetNumTradeSkills) == "function" then local ok, n = pcall(GetNumTradeSkills); if ok then legNum = tonumber(n) or 0 end end
    if type(GetTradeSkillLine) == "function" then local ok, l = pcall(GetTradeSkillLine); if ok and l then legLine = tostring(l) end end
    if type(GetNumCrafts) == "function" then local ok, n = pcall(GetNumCrafts); if ok then crNum = tonumber(n) or 0 end end

    local btn1Info = "none"
    if NS.MainFrame and type(NS.MainFrame.myProfButtons) == "table" and NS.MainFrame.myProfButtons[1] then
        local b1 = NS.MainFrame.myProfButtons[1]
        btn1Info = string.format("shown=%s prof=%s w=%.0f emptyShown=%s err=%s",
            tostring(b1.IsShown and b1:IsShown()), tostring(b1._profName),
            tonumber(b1.GetWidth and b1:GetWidth()) or 0,
            tostring(NS.MainFrame.myProfEmptyText and NS.MainFrame.myProfEmptyText.IsShown and NS.MainFrame.myProfEmptyText:IsShown()),
            tostring(NS._lastMyProfError or "none"))
    elseif NS._lastMyProfError then
        btn1Info = "err=" .. tostring(NS._lastMyProfError)
    end
    local lines = {
        string.format("v%s | shard=%s | me=%s | charDB=%d | shardMe=%d", tostring(NS.VERSION), tostring(shardKey), tostring(me), localCount, shardMeCount),
        string.format("MyProfs: %s | btn1(%s)", #profLabels > 0 and table.concat(profLabels, ", ") or "(none)", btn1Info),
        string.format("Modern C_TradeSkillUI: ready=%s allIDs=%d filtIDs=%d base=%s child=%s sample=%s", modReady, modAll, modFilt, modBase, modChild, sampleRec),
        string.format("Legacy: numTS=%d line=%s numCraft=%d | lastScan=%s", legNum, legLine, crNum, tostring(NS.lastScanSummary or "none")),
    }
    return lines
end

-- Manual Linking, Guild Roster & Persistent Trade Chat Parser
function NS.LinkRecipe(recipeInput, profession, reagentsInput)
    NS.EnsureDB()
    local charDB = NS.EnsureCharDB()
    local cleanName, rawLink, linkType = NS.ExtractLinkInfo(recipeInput)
    if cleanName == "" then return false, "Invalid recipe name or link." end

    local cat, normProf = getCatalogBackfill(cleanName), NS.NormalizeProfession(profession)
    if not normProf or normProf == "" then
        local me = NS.GetLocalPlayerKey()
        local exC = me and NS.GetActiveShard().crafters[me]
        normProf = (cat and type(cat.profession) == "string" and cat.profession ~= "" and cat.profession)
            or (linkType == "enchant" and "Enchanting")
            or (exC and type(exC.profession) == "string" and exC.profession ~= "" and exC.profession) or "Blacksmithing"
    end

    local reagents, ex = NS.ParseReagentsText(reagentsInput), charDB.linkedRecipes[cleanName]
    local finalMats = #reagents > 0 and reagents or (ex and ex.reagents) or (cat and type(cat.reagents) == "table" and normalizeReagentsList(cat.reagents)) or {}
    local entry = {
        name = cleanName, profession = normProf, link = rawLink or (ex and ex.link), reagents = finalMats,
        spellID = (ex and ex.spellID) or (cat and cat.spellID) or nil, itemID = (ex and ex.itemID) or (cat and cat.itemID) or nil,
        addedAt = (ex and ex.addedAt and ex.addedAt > 0) and ex.addedAt or nowTime(),
    }
    charDB.linkedRecipes[cleanName] = entry
    charDB.catalogRev = (charDB.catalogRev or 0) + 1
    local _, newHash = NS.HydrateLocalCatalogToShard()
    charDB.catalogHash = newHash
    queueCatalogEntries({ [cleanName] = entry }, "BROADCAST", nil)
    NS.EnqueuePacket(formatHB(newHash, charDB.catalogRev), "BROADCAST", nil, "HB")
    notifyUpdated()
    return true, entry
end

function NS.UnlinkRecipe(recipeKey)
    NS.EnsureDB()
    local charDB, target = NS.EnsureCharDB(), trim(tostring(recipeKey or ""))
    if target == "" then return false, "not_found" end
    local foundKey = charDB.linkedRecipes[target] and target or nil
    if not foundKey then local tl = target:lower(); for k in pairs(charDB.linkedRecipes) do if k:lower() == tl then foundKey = k; break end end end
    if not foundKey then return false, "not_found" end
    charDB.linkedRecipes[foundKey] = nil
    charDB.catalogRev = (charDB.catalogRev or 0) + 1
    local _, newHash = NS.HydrateLocalCatalogToShard()
    charDB.catalogHash = newHash
    NS.EnqueuePacket(formatHB(newHash, charDB.catalogRev), "BROADCAST", nil, "HB")
    notifyUpdated()
    return true, foundKey
end

function NS.ReconcileGuildRoster(now)
    if type(GetNumGuildMembers) ~= "function" or type(GetGuildRosterInfo) ~= "function" then return 0 end
    local shard, t, updated = NS.GetActiveShard(), now or nowTime(), 0
    for i = 1, (GetNumGuildMembers() or 0) do
        local fullName, _, _, _, _, zone, _, _, isOnline = GetGuildRosterInfo(i)
        local norm = (type(fullName) == "string" and fullName ~= "") and NS.NormalizeName(fullName) or nil
        local rec = norm and shard.crafters[norm] or nil
        if type(rec) == "table" then
            local prev = rec.online
            if isOnline then rec.online, rec.lastSeen = true, t; if type(zone) == "string" and zone ~= "" then rec.zoneName = zone end
            else rec.online = false end
            if prev ~= rec.online then updated = updated + 1 end
        end
        if norm and type(shard.services) == "table" and type(shard.services[norm]) == "table" and NS.SyncServicePresence then
            if NS.SyncServicePresence(norm, isOnline == true, t, nil, nil, nil, isOnline and zone or nil) then updated = updated + 1 end
        end
    end
    if updated > 0 then notifyUpdated(shard) end
    return updated
end

local TRADE_EXACT_KW = { "lfw", "making", "free", "tip", "tips", "fee", "mats", "can make", "linked", "procs", "proc" }
local TRADE_PREFIX_KW = { "craft", "enchant" }

local function hasCraftingIntent(msg)
    local plain = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H[^|]+|h%[[^%]]+%]|h", " "):gsub("|H[^|]+|h", " "):gsub("|h", " "):lower()
    local padded = " " .. plain:gsub("[^%a%d]+", " ") .. " "
    for _, kw in ipairs(TRADE_EXACT_KW) do if padded:find(" " .. kw .. " ", 1, true) then return true end end
    for _, kw in ipairs(TRADE_PREFIX_KW) do if padded:find(" " .. kw, 1, true) then return true end end
    return false
end

function NS.PruneExpiredTradeCrafters(now)
    local shard, t, updated = NS.GetActiveShard(), now or nowTime(), 0
    for _, rec in pairs(shard.crafters) do
        if type(rec) == "table" and rec.source == "trade" then
            rec.localOnly = true
            if (t - (rec.tradeSeen or 0)) > NS.TRADE_WINDOW and (rec.online ~= false or rec.tradeExpired ~= true) then
                rec.online, rec.tradeExpired, updated = false, true, updated + 1
            end
        end
    end
    if type(shard.signedSpotBlob) == "table" and isExpired(shard.signedSpotBlob.expires, t) then
        shard.signedSpotBlob, updated = nil, updated + 1
    end
    if updated > 0 then notifyUpdated(shard) end
    return updated
end

function NS.ParseTradeMessage(msg, sender, channelName, now)
    local db, shard = NS.EnsureDB(), NS.GetActiveShard()
    if not db.settings.parseTradeChat or not shard.settings.parseTradeChat then return false end
    if type(msg) ~= "string" or type(sender) ~= "string" or type(channelName) ~= "string" then return false end
    if not channelName:lower():find("trade", 1, true) or not hasCraftingIntent(msg) then return false end

    local links, seen = {}, {}
    for lt, body, lName in msg:gmatch("|H(%a+):([^|]+)|h%[([^%]]+)%]|h") do
        local ltl, clean = lt:lower(), sanitizeRecipeName(lName)
        if (ltl == "item" or ltl == "enchant" or ltl == "spell") and clean ~= "" and not seen[clean] then
            seen[clean] = true
            links[#links + 1] = { name = clean, linkType = ltl, link = "|H" .. lt .. ":" .. body .. "|h[" .. lName .. "]|h" }
        end
    end
    if #links == 0 then return false end
    local normSender = NS.NormalizeName(sender)
    if not normSender then return false end

    local t, existing = now or nowTime(), shard.crafters[normSender]
    if type(existing) == "table" and existing.source == "addon" then
        if type(existing.recipes) ~= "table" then existing.recipes = {} end
        local added = false
        for _, lk in ipairs(links) do
            local cat = getCatalogBackfill(lk.name)
            if not existing.recipes[lk.name] then existing.recipes[lk.name], added = true, true end
            upsertShardRecipe(shard, lk.name, (cat and cat.profession) or (lk.linkType == "enchant" and "Enchanting") or existing.profession, lk.link, nil, t, cat and cat.spellID, cat and cat.itemID)
        end
        if added then notifyUpdated(shard) end
        return true
    end

    local rec = ensureCrafterRecord(normSender)
    rec.source, rec.localOnly, rec.tradeSeen, rec.tradeExpired, rec.online = "trade", true, t, nil, true
    for _, lk in ipairs(links) do
        local cat = getCatalogBackfill(lk.name)
        linkRecipeToCrafter(shard, rec, lk.name, (cat and cat.profession) or (lk.linkType == "enchant" and "Enchanting") or "", lk.link, nil, t, cat and cat.spellID, cat and cat.itemID)
    end
    notifyUpdated(shard)
    return true
end

-- Structured Spotlights & NIST SP 800-208 Post-Quantum Signed Spotlights
local function parseTopRecipes(val)
    local out = {}
    if type(val) == "table" then
        for i = 1, #val do local s = sanitizeSpotField(val[i]); if s ~= "" then out[#out + 1] = s end end
    elseif type(val) == "string" then
        for part in val:gmatch("[^,]+") do local s = sanitizeSpotField(part); if s ~= "" then out[#out + 1] = s end end
    end
    return out
end

local function splitChunks(str, maxPayload)
    local chunks, pos = {}, 1
    while pos <= #str do chunks[#chunks + 1] = str:sub(pos, pos + maxPayload - 1); pos = pos + maxPayload end
    return chunks
end

local function normalizePreferredTarget(rawTarget)
    local cleaned = trim(tostring(rawTarget or ""))
    if cleaned == "" then return nil, nil end
    if cleaned == "*" then return "*", "*" end
    if NS.GetCatalogRecipe and NS.GetCatalogRecipe(cleaned) then
        return cleaned, cleaned:lower()
    end
    local norm = (NS.NormalizeSpotlightCategory and NS.NormalizeSpotlightCategory(cleaned)) or cleaned
    return norm, norm:lower()
end

function NS.SerializeStructuredSpotlights(spotlights)
    if type(spotlights) ~= "table" then return "" end
    local parts = {}
    for slot = 1, 3 do
        local e = type(spotlights.main) == "table" and spotlights.main[slot]
        if type(e) == "table" and (e.player or e.norm) then
            parts[#parts + 1] = table.concat({ "M" .. slot, sanitizeSpotField(e.player or e.norm), sanitizeSpotField(e.profession or ""),
                sanitizeSpotField(table.concat(parseTopRecipes(e.topRecipes), ",")), sanitizeSpotField(e.note or ""), tostring(tonumber(e.expires) or 0) }, "~")
        end
    end
    if type(spotlights.byProfession) == "table" then
        local pKeys = {}; for k in pairs(spotlights.byProfession) do pKeys[#pKeys + 1] = k end; table.sort(pKeys)
        for _, prof in ipairs(pKeys) do
            local e = spotlights.byProfession[prof]
            if type(e) == "table" and (e.player or e.norm) then
                parts[#parts + 1] = table.concat({ "P", sanitizeSpotField(prof), sanitizeSpotField(e.player or e.norm), sanitizeSpotField(e.note or ""), tostring(tonumber(e.expires) or 0) }, "~")
            end
        end
    end
    for _, e in ipairs(type(spotlights.newRecipes) == "table" and spotlights.newRecipes or {}) do
        if type(e) == "table" and type(e.name) == "string" and trim(e.name) ~= "" then
            parts[#parts + 1] = table.concat({ "N", sanitizeSpotField(e.name), sanitizeSpotField(e.profession or ""), tostring(tonumber(e.addedAt) or 0) }, "~")
        end
    end
    if type(spotlights.preferred) == "table" then
        local maxPref = NS.MAX_PREFERRED_PER_TARGET or 5
        local tKeys = {}; for k in pairs(spotlights.preferred) do tKeys[#tKeys + 1] = k end; table.sort(tKeys)
        for _, tKey in ipairs(tKeys) do
            local bucket = spotlights.preferred[tKey]
            if type(bucket) == "table" then
                for rank = 1, maxPref do
                    local e = bucket[rank]
                    if type(e) == "table" and (e.player or e.norm) then
                        parts[#parts + 1] = table.concat({
                            "R", sanitizeSpotField(e.target or tKey), sanitizeSpotField(e.player or e.norm),
                            tostring(math.floor(tonumber(e.rank) or rank)), sanitizeSpotField(e.note or ""), tostring(tonumber(e.expires) or 0),
                        }, "~")
                    end
                end
            end
        end
    end
    if type(spotlights.serviceSlots) == "table" then
        local sKeys = {}; for k in pairs(spotlights.serviceSlots) do sKeys[#sKeys + 1] = k end; table.sort(sKeys)
        for _, norm in ipairs(sKeys) do
            local e = spotlights.serviceSlots[norm]
            local maxSlots = type(e) == "table" and math.floor(tonumber(e.maxSlots) or 0) or 0
            if type(e) == "table" and (e.player or e.norm) and maxSlots >= 1 then
                parts[#parts + 1] = table.concat({
                    "S", sanitizeSpotField(e.player or e.norm), tostring(maxSlots), tostring(tonumber(e.expires) or 0),
                }, "~")
            end
        end
    end
    return table.concat(parts, ";")
end

function NS.ParseStructuredSpotlights(rawStr, now)
    local out = { main = {}, byProfession = {}, newRecipes = {}, preferred = {}, serviceSlots = {} }
    if type(rawStr) ~= "string" or trim(rawStr) == "" then return out end
    local t = now or nowTime()
    local maxPref = NS.MAX_PREFERRED_PER_TARGET or 5
    local maxSlotsCap = NS.MAX_SERVICE_LISTINGS_CAP or 20
    for _, rec in ipairs(splitFields(rawStr, ";")) do
        rec = trim(rec)
        if rec ~= "" then
            local f = splitFields(rec, "~")
            local kind = f[1] or ""
            local slotNum = kind:match("^M([123])$")
            if slotNum then
                local player, exp = trim(f[2] or ""), tonumber(f[6]) or 0
                local norm = NS.NormalizeName(player)
                if norm and not isExpired(exp, t) then
                    local spotCat = (NS.NormalizeSpotlightCategory and NS.NormalizeSpotlightCategory(f[3] or "")) or NS.NormalizeProfession(f[3] or "") or trim(f[3] or "")
                    out.main[tonumber(slotNum)] = { player = player, norm = norm, profession = spotCat, topRecipes = parseTopRecipes(f[4] or ""), note = trim(f[5] or ""), expires = exp }
                end
            elseif kind == "P" then
                local prof = (NS.NormalizeSpotlightCategory and NS.NormalizeSpotlightCategory(f[2] or "")) or NS.NormalizeProfession(f[2] or "") or trim(f[2] or "")
                local player, exp = trim(f[3] or ""), tonumber(f[5]) or 0
                local norm = NS.NormalizeName(player)
                if prof ~= "" and norm and not isExpired(exp, t) then
                    out.byProfession[prof] = { player = player, norm = norm, profession = prof, note = trim(f[4] or ""), expires = exp }
                end
            elseif kind == "N" then
                local name = sanitizeRecipeName(f[2] or "")
                if name ~= "" then out.newRecipes[#out.newRecipes + 1] = { name = name, profession = NS.NormalizeProfession(f[3] or "") or trim(f[3] or ""), addedAt = tonumber(f[4]) or t } end
            elseif kind == "R" then
                local rawTarget, player = trim(f[2] or ""), trim(f[3] or "")
                local rank = math.floor(tonumber(f[4]) or 0)
                local note, exp = trim(f[5] or ""), tonumber(f[6]) or 0
                local norm = NS.NormalizeName(player)
                local normTarget, targetKey = normalizePreferredTarget(rawTarget)
                if normTarget and targetKey and norm and rank >= 1 and rank <= maxPref and not isExpired(exp, t) then
                    if type(out.preferred[targetKey]) ~= "table" then out.preferred[targetKey] = {} end
                    out.preferred[targetKey][rank] = {
                        target = normTarget, targetKey = targetKey, player = player, norm = norm,
                        rank = rank, note = note, expires = exp,
                    }
                end
            elseif kind == "S" then
                local player = trim(f[2] or "")
                local slots = math.floor(tonumber(f[3]) or 0)
                local exp = tonumber(f[4]) or 0
                local norm = NS.NormalizeName(player)
                if norm and slots >= 1 and not isExpired(exp, t) then
                    out.serviceSlots[norm] = {
                        player = player, norm = norm,
                        maxSlots = math.min(maxSlotsCap, math.max(1, slots)),
                        expires = exp,
                    }
                end
            end
        end
    end
    return out
end

function NS.BuildSpotlightPackets(version, serialized)
    local ver, body = tonumber(version) or 0, tostring(serialized or "")
    local single = string.format("SPOT:%d|%s", ver, body)
    if #single <= MAX_PACKET_LEN then return { single } end
    local chunks, packets = splitChunks(body, math.max(20, MAX_PACKET_LEN - #("SPOTC:" .. ver .. ":99:99|"))), {}
    for i = 1, #chunks do packets[i] = string.format("SPOTC:%d:%d:%d|%s", ver, i, #chunks, chunks[i]) end
    return packets
end

function NS.PruneExpiredSpotlights(now)
    local shard, t, pruned = NS.GetActiveShard(), now or nowTime(), 0
    for slot = 1, 3 do
        if type(shard.spotlights.main[slot]) == "table" and isExpired(shard.spotlights.main[slot].expires, t) then shard.spotlights.main[slot] = nil; pruned = pruned + 1 end
    end
    for prof, e in pairs(shard.spotlights.byProfession) do
        if type(e) == "table" and isExpired(e.expires, t) then shard.spotlights.byProfession[prof] = nil; pruned = pruned + 1 end
    end
    if type(shard.spotlights.preferred) == "table" then
        for tKey, bucket in pairs(shard.spotlights.preferred) do
            if type(bucket) == "table" then
                local rem = 0
                for rank, e in pairs(bucket) do
                    if type(e) == "table" and isExpired(e.expires, t) then
                        bucket[rank] = nil; pruned = pruned + 1
                    elseif type(e) == "table" then
                        rem = rem + 1
                    end
                end
                if rem == 0 then shard.spotlights.preferred[tKey] = nil end
            end
        end
    end
    local slotsPruned = false
    if type(shard.spotlights.serviceSlots) == "table" then
        for norm, e in pairs(shard.spotlights.serviceSlots) do
            if type(e) == "table" and isExpired(e.expires, t) then
                shard.spotlights.serviceSlots[norm] = nil; pruned = pruned + 1; slotsPruned = true
            end
        end
    end
    if type(shard.signedSpotBlob) == "table" and isExpired(shard.signedSpotBlob.expires, t) then
        shard.signedSpotBlob = nil; pruned = pruned + 1
        if NS.REQUIRE_SIGNED_SPOTLIGHTS then
            if hasAnyKey(shard.spotlights.serviceSlots) then shard.spotlights.serviceSlots = {}; slotsPruned = true end
            if hasAnyKey(shard.spotlights.preferred) then shard.spotlights.preferred = {} end
        end
    end
    if slotsPruned and NS.EnforceAllServiceLimits then NS.EnforceAllServiceLimits(shard, t) end
    if pruned > 0 then notifyUpdated(shard) end
    return pruned
end

function NS.GetPlayerServiceLimit(name, now)
    local defaultMax = NS.DEFAULT_MAX_SERVICE_LISTINGS or 1
    local norm = NS.NormalizeName(name)
    if not norm then return defaultMax, false end
    local shard, t = NS.GetActiveShard(), now or nowTime()
    if NS.REQUIRE_SIGNED_SPOTLIGHTS and type(shard.signedSpotBlob) == "table" and isExpired(shard.signedSpotBlob.expires, t) then
        shard.signedSpotBlob = nil
        shard.spotlights.serviceSlots = {}
        return defaultMax, false
    end
    local slotsMap = type(shard.spotlights) == "table" and shard.spotlights.serviceSlots or nil
    local entry = type(slotsMap) == "table" and slotsMap[norm] or nil
    if type(entry) ~= "table" then return defaultMax, false end
    if isExpired(entry.expires, t) then
        slotsMap[norm] = nil
        return defaultMax, false
    end
    local cap = NS.MAX_SERVICE_LISTINGS_CAP or 20
    local maxSlots = math.min(cap, math.max(defaultMax, math.floor(tonumber(entry.maxSlots) or defaultMax)))
    return maxSlots, maxSlots > defaultMax, entry
end

function NS.GetPreferredList(target, now)
    local shard, t = NS.GetActiveShard(), now or nowTime()
    local prefMap = type(shard.spotlights) == "table" and shard.spotlights.preferred or nil
    if type(prefMap) ~= "table" then return {} end
    if NS.REQUIRE_SIGNED_SPOTLIGHTS and type(shard.signedSpotBlob) == "table" and isExpired(shard.signedSpotBlob.expires, t) then
        shard.signedSpotBlob = nil
        shard.spotlights.preferred = {}
        return {}
    end
    local _, targetKey = normalizePreferredTarget(target)
    if not targetKey then return {} end
    local bucket = prefMap[targetKey]
    if type(bucket) ~= "table" then return {} end
    local maxPref, list = NS.MAX_PREFERRED_PER_TARGET or 5, {}
    for rank = 1, maxPref do
        local e = bucket[rank]
        if type(e) == "table" then
            if isExpired(e.expires, t) then bucket[rank] = nil
            else list[#list + 1] = e end
        end
    end
    return list
end

function NS.GetPreferredEntry(name, targets, now)
    local norm = NS.NormalizeName(name)
    if not norm then return false, nil end
    local shard, t = NS.GetActiveShard(), now or nowTime()
    local prefMap = type(shard.spotlights) == "table" and shard.spotlights.preferred or nil
    if type(prefMap) ~= "table" then return false, nil end
    if NS.REQUIRE_SIGNED_SPOTLIGHTS and type(shard.signedSpotBlob) == "table" and isExpired(shard.signedSpotBlob.expires, t) then
        shard.signedSpotBlob = nil
        shard.spotlights.preferred = {}
        return false, nil
    end

    local targetList = {}
    if type(targets) == "string" then
        targetList[1] = targets
    elseif type(targets) == "table" then
        for i = 1, #targets do
            if type(targets[i]) == "string" and trim(targets[i]) ~= "" then
                targetList[#targetList + 1] = targets[i]
            end
        end
    end
    if #targetList == 0 then targetList[1] = "*" end

    local maxPref, best, checked = NS.MAX_PREFERRED_PER_TARGET or 5, nil, {}
    for i = 1, #targetList do
        local rawT = targetList[i]
        local keys = {}
        local _, normKey = normalizePreferredTarget(rawT)
        if normKey then keys[#keys + 1] = normKey end
        local rawLower = trim(rawT):lower()
        if rawLower ~= "" and rawLower ~= normKey then keys[#keys + 1] = rawLower end
        for kIdx = 1, #keys do
            local tKey = keys[kIdx]
            if not checked[tKey] then
                checked[tKey] = true
                local bucket = prefMap[tKey]
                if type(bucket) == "table" then
                    for rank = 1, maxPref do
                        local e = bucket[rank]
                        if type(e) == "table" then
                            if isExpired(e.expires, t) then
                                bucket[rank] = nil
                            elseif e.norm == norm or NS.NormalizeName(e.player) == norm then
                                if (not best) or (e.rank < best.rank) then best = e end
                            end
                        end
                    end
                end
            end
        end
    end
    if best then return true, best end
    return false, nil
end

function NS.GetActiveMainSpotlights(now)
    local shard, t, out = NS.GetActiveShard(), now or nowTime(), {}
    for slot = 1, 3 do
        local e = shard.spotlights.main[slot]
        if type(e) == "table" and (e.norm or e.player) then
            if isExpired(e.expires, t) then shard.spotlights.main[slot] = nil else out[slot] = e end
        end
    end
    return out
end

function NS.GetActiveProfessionSpotlight(prof, now)
    local shard, t = NS.GetActiveShard(), now or nowTime()
    if type(prof) ~= "string" or trim(prof) == "" then return nil end
    local normProf = (NS.NormalizeSpotlightCategory and NS.NormalizeSpotlightCategory(prof)) or NS.NormalizeProfession(prof) or trim(prof)
    local entry = shard.spotlights.byProfession[normProf]
    if not entry then
        local lower = normProf:lower()
        for k, v in pairs(shard.spotlights.byProfession) do if tostring(k):lower() == lower then entry, normProf = v, k; break end end
    end
    if type(entry) ~= "table" then return nil end
    if isExpired(entry.expires, t) then shard.spotlights.byProfession[normProf] = nil; return nil end
    return entry
end

function NS.GetNewRecipesSpotlight(limit)
    local shard, maxItems, results = NS.GetActiveShard(), tonumber(limit) or 5, {}
    for i = 1, math.min(maxItems, #(type(shard.spotlights.newRecipes) == "table" and shard.spotlights.newRecipes or {})) do
        local e = shard.spotlights.newRecipes[i]
        if type(e) == "table" and type(e.name) == "string" and e.name ~= "" then
            results[#results + 1] = { name = e.name, profession = e.profession or "", addedAt = tonumber(e.addedAt) or 0, curated = true }
        end
    end
    if #results > 0 then return results end
    local all = {}
    for rName, r in pairs(shard.recipes or {}) do
        if type(r) == "table" then all[#all + 1] = { name = r.name or rName, profession = r.profession or "", addedAt = tonumber(r.addedAt) or 0, curated = false } end
    end
    table.sort(all, function(a, b) if a.addedAt ~= b.addedAt then return a.addedAt > b.addedAt end; return a.name < b.name end)
    for i = 1, math.min(maxItems, #all) do results[i] = all[i] end
    return results
end

function NS.IsCrafterSpotlighted(name, prof, now)
    local norm = NS.NormalizeName(name)
    if not norm then return false, nil end
    local t = now or nowTime()
    for slot = 1, 3 do
        local e = NS.GetActiveMainSpotlights(t)[slot]
        if e and (e.norm == norm or NS.NormalizeName(e.player) == norm) then return true, e end
    end
    if type(prof) == "string" and trim(prof) ~= "" then
        local p = NS.GetActiveProfessionSpotlight(prof, t)
        if p and (p.norm == norm or NS.NormalizeName(p.player) == norm) then return true, p end
    else
        for pName in pairs(NS.GetActiveShard().spotlights.byProfession or {}) do
            local p = NS.GetActiveProfessionSpotlight(pName, t)
            if p and (p.norm == norm or NS.NormalizeName(p.player) == norm) then return true, p end
        end
    end
    return false, nil
end

local function requireAdmin() return NS.IsLocalAdmin() and true or false, "Unauthorized: local player is not a ZT Yellow Pages admin for this shard." end

function NS.SetMainSpotlight(slot, entry)
    local ok, err = requireAdmin(); if not ok then return false, err end
    local s = tonumber(slot)
    if s ~= 1 and s ~= 2 and s ~= 3 then return false, "Main spotlight slot must be 1, 2, or 3." end
    local shard = NS.GetActiveShard()
    if entry == nil then shard.spotlights.main[s] = nil; notifyUpdated(shard); return true end
    if type(entry) ~= "table" or type(entry.player) ~= "string" or trim(entry.player) == "" then return false, "Main spotlight entry requires a valid player name." end
    local norm = NS.NormalizeName(entry.player)
    if not norm then return false, "Invalid player name." end
    local spotCat = (NS.NormalizeSpotlightCategory and NS.NormalizeSpotlightCategory(entry.profession)) or NS.NormalizeProfession(entry.profession) or trim(entry.profession or "")
    shard.spotlights.main[s] = { player = trim(entry.player), norm = norm, profession = spotCat, topRecipes = parseTopRecipes(entry.topRecipes), note = sanitizeSpotField(entry.note or ""), expires = tonumber(entry.expires) or 0 }
    notifyUpdated(shard)
    return true, shard.spotlights.main[s]
end

function NS.SetProfessionSpotlight(prof, entry)
    local ok, err = requireAdmin(); if not ok then return false, err end
    local normProf = (NS.NormalizeSpotlightCategory and NS.NormalizeSpotlightCategory(prof)) or NS.NormalizeProfession(prof)
    if not normProf or normProf == "" then return false, "Valid profession or service category required." end
    local shard = NS.GetActiveShard()
    if entry == nil then shard.spotlights.byProfession[normProf] = nil; notifyUpdated(shard); return true end
    if type(entry) ~= "table" or type(entry.player) ~= "string" or trim(entry.player) == "" then return false, "Profession spotlight entry requires a valid player name." end
    local norm = NS.NormalizeName(entry.player)
    if not norm then return false, "Invalid player name." end
    shard.spotlights.byProfession[normProf] = { player = trim(entry.player), norm = norm, profession = normProf, note = sanitizeSpotField(entry.note or ""), expires = tonumber(entry.expires) or 0 }
    notifyUpdated(shard)
    return true, shard.spotlights.byProfession[normProf]
end

function NS.SetNewRecipesSpotlight(list)
    local ok, err = requireAdmin(); if not ok then return false, err end
    local shard, normalized, now = NS.GetActiveShard(), {}, nowTime()
    for _, item in ipairs(type(list) == "table" and list or {}) do
        if type(item) == "string" then
            local clean = sanitizeRecipeName(item)
            if clean ~= "" then normalized[#normalized + 1] = { name = clean, profession = (shard.recipes[clean] and shard.recipes[clean].profession) or "", addedAt = now } end
        elseif type(item) == "table" and type(item.name) == "string" then
            local clean = sanitizeRecipeName(item.name)
            if clean ~= "" then normalized[#normalized + 1] = { name = clean, profession = NS.NormalizeProfession(item.profession) or trim(item.profession or ""), addedAt = tonumber(item.addedAt) or now } end
        end
    end
    shard.spotlights.newRecipes = normalized
    notifyUpdated(shard)
    return true, normalized
end

function NS.BroadcastAllSpotlights(targetChatType, targetPlayer)
    local ok, err = requireAdmin(); if not ok then return false, err end
    local shard = NS.GetActiveShard()
    NS.PruneExpiredSpotlights()
    local ver = (targetChatType == "WHISPER") and (shard.spotVersion or 0) or ((shard.spotVersion or 0) + 1)
    if targetChatType == "WHISPER" then if ver <= 0 then return false, "No spotlights to send." end
    else shard.spotVersion, shard.signedSpotBlob = ver, nil end
    local packets = NS.BuildSpotlightPackets(ver, NS.SerializeStructuredSpotlights(shard.spotlights))
    for i = 1, #packets do NS.EnqueuePacket(packets[i], targetChatType or "BROADCAST", targetPlayer, "SPOT:" .. ver .. ":" .. i) end
    notifyUpdated(shard)
    return true, ver, #packets
end

function NS.BuildSignedSpotlightPackets(version, expires, sigB64, entriesStr)
    local ver, exp, sig = tonumber(version), tonumber(expires) or 0, trim(tostring(sigB64 or ""))
    if not ver or ver <= 0 then return nil, "invalid_version" end
    if sig == "" then return nil, "missing_signature" end
    local maxPayload = MAX_PACKET_LEN - #("SPOTSC:" .. ver .. "|64|64|")
    if maxPayload < 20 then return nil, "packet_limit_too_small" end
    local chunks = splitChunks(exp .. "|" .. sig .. "|" .. tostring(entriesStr or ""), maxPayload)
    if #chunks == 0 or #chunks > MAX_SIGNED_SPOT_CHUNKS then return nil, "too_many_chunks" end
    local packets = {}
    for i = 1, #chunks do
        local pkt = string.format("SPOTSC:%d|%d|%d|%s", ver, i, #chunks, chunks[i])
        if #pkt > MAX_PACKET_LEN then return nil, "packet_exceeds_limit" end
        packets[i] = pkt
    end
    return packets
end

function NS.ApplySignedSpotlightBlob(blobStr, broadcastNow, now, pubKeyHexOverride)
    if type(blobStr) ~= "string" then return false, "invalid_blob" end
    local cleaned = trim(blobStr)
    if cleaned == "" then return false, "empty_blob" end
    local verStr, expStr, sigB64, entriesStr = cleaned:match("^(%d+)|(%d+)|([^|]+)|(.*)$")
    if not verStr then return false, "malformed_blob" end
    local ver, expires = tonumber(verStr), tonumber(expStr)
    sigB64 = trim(sigB64)
    if not ver or ver <= 0 then return false, "invalid_version" end
    if not expires or expires < 0 then return false, "invalid_expires" end

    local shard, shardKey = NS.GetActiveShard()
    local t = now or nowTime()
    if ver <= (shard.spotVersion or 0) then return false, "stale_version" end
    if isExpired(expires, t) then return false, "expired" end
    if not NS.VerifySignedSpotlight then return false, "crypto_unavailable" end

    local ok, leafOrErr = NS.VerifySignedSpotlight(shardKey, ver, expires, entriesStr, sigB64, pubKeyHexOverride)
    if not ok then return false, leafOrErr or "invalid_signature" end

    shard.spotlights, shard.spotVersion = NS.ParseStructuredSpotlights(entriesStr, t), ver
    shard.signedSpotBlob = { shard = shardKey, version = ver, expires = expires, entries = entriesStr, sigB64 = sigB64, verifiedPQC = true, leafQ = leafOrErr }
    if NS.EnforceAllServiceLimits then NS.EnforceAllServiceLimits(shard, t) end

    local pktCount = 0
    if broadcastNow then
        local packets = NS.BuildSignedSpotlightPackets(ver, expires, sigB64, entriesStr)
        if type(packets) == "table" then
            pktCount = #packets
            for i = 1, pktCount do NS.EnqueuePacket(packets[i], "BROADCAST", nil, "SPOTSC:" .. ver .. ":" .. i) end
            if type(IsInGuild) == "function" and IsInGuild() and ver > (guildRelayedSpotVersion[shardKey] or 0) then guildRelayedSpotVersion[shardKey] = ver end
        end
    end
    notifyUpdated(shard)
    return true, ver, pktCount
end

function NS.RelaySignedSpotlightToPeer(targetPlayer, peerSpotVer, now)
    local normTarget = NS.NormalizeName(targetPlayer)
    if not normTarget then return false, "invalid_target" end
    local shard, shardKey = NS.GetActiveShard()
    local blob = shard.signedSpotBlob
    if type(blob) ~= "table" or blob.verifiedPQC ~= true then return false, "no_signed_blob" end
    if blob.shard ~= shardKey then return false, "shard_mismatch" end
    local t, blobVer, blobExp = now or nowTime(), tonumber(blob.version) or 0, tonumber(blob.expires) or 0
    if blobVer <= (tonumber(peerSpotVer) or 0) then return false, "peer_up_to_date" end
    if isExpired(blobExp, t) then shard.signedSpotBlob = nil; return false, "expired" end
    if (lastSpotRelayVerByPeer[normTarget] or 0) == blobVer and (t - (lastSpotRelayByPeer[normTarget] or 0)) < REQ_DEBOUNCE_WINDOW then return false, "debounced" end
    local packets, err = NS.BuildSignedSpotlightPackets(blobVer, blobExp, blob.sigB64, blob.entries)
    if not packets then return false, err or "packet_build_failed" end
    lastSpotRelayByPeer[normTarget], lastSpotRelayVerByPeer[normTarget] = t, blobVer
    for i = 1, #packets do NS.EnqueuePacket(packets[i], "WHISPER", targetPlayer, "SPOTSC:" .. blobVer .. ":" .. i) end
    return true, #packets
end

-- Scalable P2P Engine: Base62 Codec, Adaptive HB, Trickle DREQ/DCLAIM, Cross-Guild Relay
local BASE62_ENC, BASE62_DEC = {}, {}
do
    local alpha = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
    for i = 1, 62 do local ch = alpha:sub(i, i); BASE62_ENC[i - 1], BASE62_DEC[string.byte(ch)] = ch, i - 1 end
end

function NS.EncodeCatalogIds(idList)
    if type(idList) ~= "table" then return "" end
    local out, seen = {}, {}
    for i = 1, #idList do
        local n = tonumber(idList[i]); local id = n and math.floor(n) or nil
        if id and id == n and id >= 1 and id <= 3843 and not seen[id] then
            seen[id] = true; out[#out + 1] = BASE62_ENC[math.floor(id / 62)] .. BASE62_ENC[id % 62]
        end
    end
    return table.concat(out)
end

function NS.DecodeCatalogIds(str)
    local out = {}
    if type(str) ~= "string" or #str < 2 then return out end
    for i = 1, #str - 1, 2 do
        local hi, lo = BASE62_DEC[string.byte(str, i)], BASE62_DEC[string.byte(str, i + 1)]
        if hi and lo then local id = hi * 62 + lo; if id >= 1 and id <= 3843 then out[#out + 1] = id end end
    end
    return out
end

local stockChunkBuffers, lastBroadcastedStockSig = {}, nil

local function sanitizeStockPrice(p)
    if type(p) ~= "string" then return "" end
    local c = trim(p):gsub("[,|=@\r\n]", "")
    if #c > 16 then c = c:sub(1, 16) end
    return c
end

function NS.EnsureStockConfig()
    local charDB = NS.EnsureCharDB()
    if type(charDB.stock) ~= "table" then charDB.stock = { enabled = false, items = {} } end
    if type(charDB.stock.items) ~= "table" then charDB.stock.items = {} end
    return charDB.stock
end

function NS.IsMyStockEnabled() return NS.EnsureStockConfig().enabled == true end

function NS.GetMyStockItemConfig(recipeName)
    if type(recipeName) ~= "string" or recipeName == "" then return nil end
    local cfg = NS.EnsureStockConfig()
    return cfg.items[recipeName]
end

function NS.ComputeMyAdvertisedStock()
    local cfg = NS.EnsureStockConfig()
    local out = {}
    if cfg.enabled ~= true then return out end
    local now = nowTime()
    for rName, ic in pairs(cfg.items) do
        if type(ic) == "table" and ic.enabled == true then
            local cat = NS.GetCatalogRecipe and NS.GetCatalogRecipe(rName) or { name = rName }
            local liveTotal, craftable, premade = 0, 0, 0
            if type(NS.GetRecipeCraftableAndPremadeCount) == "function" then
                liveTotal, craftable, premade = NS.GetRecipeCraftableAndPremadeCount(cat)
            end
            if liveTotal > 0 then
                local cap = math.max(0, math.floor(tonumber(ic.cap) or 0))
                local qty = (cap > 0) and math.min(cap, liveTotal) or liveTotal
                if qty > 0 then
                    out[rName] = {
                        name = rName, qty = qty, maxQty = liveTotal,
                        craftable = craftable, premade = premade,
                        price = sanitizeStockPrice(ic.price or ""),
                        updatedAt = now,
                    }
                end
            end
        end
    end
    return out
end

function NS.BuildStockPackets(stockMap)
    if type(stockMap) ~= "table" then return { "STK:OFF" } end
    local tokens = {}
    for rName, st in pairs(stockMap) do
        local qty = type(st) == "table" and math.floor(tonumber(st.qty) or 0) or 0
        if qty > 0 then
            local catId = NS.GetCatalogIdByName and NS.GetCatalogIdByName(rName) or nil
            local keyPart
            if catId and catId >= 1 and catId <= 3843 then
                keyPart = "#" .. NS.EncodeCatalogIds({ catId })
            else
                keyPart = sanitizeRecipeName(rName):gsub("[,=@]", "")
            end
            if keyPart ~= "" then
                local pr = sanitizeStockPrice(st.price or "")
                tokens[#tokens + 1] = keyPart .. "=" .. tostring(qty) .. (pr ~= "" and ("@" .. pr) or "")
            end
        end
    end
    if #tokens == 0 then return { "STK:OFF" } end
    table.sort(tokens)
    local joined = table.concat(tokens, ",")
    local chunkCap = MAX_PACKET_LEN - 12
    local chunks = {}
    for pos = 1, #joined, chunkCap do chunks[#chunks + 1] = joined:sub(pos, pos + chunkCap - 1) end
    local pkts = {}
    for i = 1, #chunks do pkts[i] = string.format("STK:%d/%d|%s", i, #chunks, chunks[i]) end
    return pkts
end

function NS.HydrateMyStockToShard()
    local me = NS.GetLocalPlayerKey()
    if not me then return {} end
    local rec, shard = ensureCrafterRecord(me)
    local adv = NS.ComputeMyAdvertisedStock()
    local hasAny = false; for _ in pairs(adv) do hasAny = true; break end
    rec.stock = hasAny and adv or nil
    return adv, shard
end

function NS.BroadcastMyStock(force, chatType, target)
    local adv = NS.HydrateMyStockToShard()
    local pkts = NS.BuildStockPackets(adv)
    local sig = table.concat(pkts, "\n")
    if not force and sig == lastBroadcastedStockSig then return 0, adv end
    lastBroadcastedStockSig = sig
    local queued = 0
    for i = 1, #pkts do
        if NS.EnqueuePacket(pkts[i], chatType or "BROADCAST", target, "stk:" .. tostring(i)) then queued = queued + 1 end
    end
    notifyUpdated()
    return queued, adv
end

function NS.SetMyStockEnabled(flag)
    local cfg = NS.EnsureStockConfig()
    cfg.enabled = (flag == true)
    NS.BroadcastMyStock(true)
    return cfg.enabled
end

function NS.SetMyStockItem(recipeName, enabled, cap, price)
    if type(recipeName) ~= "string" or trim(recipeName) == "" then return nil end
    local cfg = NS.EnsureStockConfig()
    local cur = cfg.items[recipeName]
    if type(cur) ~= "table" then cur = { enabled = false, cap = 0, price = "" }; cfg.items[recipeName] = cur end
    if enabled ~= nil then cur.enabled = (enabled == true) end
    if cap ~= nil then cur.cap = math.max(0, math.floor(tonumber(cap) or 0)) end
    if price ~= nil then cur.price = sanitizeStockPrice(tostring(price)) end
    NS.BroadcastMyStock(false)
    return cur
end

function NS.GetCrafterStockForRecipe(crafterOrNorm, recipeName, now)
    if type(recipeName) ~= "string" or recipeName == "" then return nil end
    local cr = type(crafterOrNorm) == "table" and crafterOrNorm or nil
    if not cr and type(crafterOrNorm) == "string" then
        local shard = NS.GetActiveShard and NS.GetActiveShard() or nil
        local norm = NS.NormalizeName(crafterOrNorm) or crafterOrNorm:lower()
        cr = shard and shard.crafters and shard.crafters[norm] or nil
    end
    if type(cr) ~= "table" or type(cr.stock) ~= "table" then return nil end
    if NS.GetCrafterStatus and NS.GetCrafterStatus(cr, now) == "offline" then return nil end
    local st = cr.stock[recipeName]
    if not st then
        local rk = recipeName:lower()
        for k, v in pairs(cr.stock) do if tostring(k):lower() == rk then st = v; break end end
    end
    if type(st) == "table" and (tonumber(st.qty) or 0) > 0 then return st end
    return nil
end

function NS.GetCrafterStockSummary(crafterOrNorm, targetProf, now)
    local cr = type(crafterOrNorm) == "table" and crafterOrNorm or nil
    if not cr and type(crafterOrNorm) == "string" then
        local shard = NS.GetActiveShard and NS.GetActiveShard() or nil
        local norm = NS.NormalizeName(crafterOrNorm) or crafterOrNorm:lower()
        cr = shard and shard.crafters and shard.crafters[norm] or nil
    end
    local res = { itemCount = 0, totalQty = 0, items = {} }
    if type(cr) ~= "table" or type(cr.stock) ~= "table" then return res end
    if NS.GetCrafterStatus and NS.GetCrafterStatus(cr, now) == "offline" then return res end
    local normP = (type(targetProf) == "string" and targetProf ~= "" and NS.IsKnownProfession and NS.IsKnownProfession(targetProf))
        and ((NS.NormalizeProfession and NS.NormalizeProfession(targetProf)) or targetProf) or nil
    for rName, st in pairs(cr.stock) do
        local qty = type(st) == "table" and math.floor(tonumber(st.qty) or 0) or 0
        if qty > 0 then
            local cat = NS.GetCatalogRecipe and NS.GetCatalogRecipe(rName) or nil
            if not normP or (cat and cat.profession == normP) or (not cat and cr.profession == normP) then
                res.itemCount = res.itemCount + 1
                res.totalQty = res.totalQty + qty
                res.items[#res.items + 1] = { name = rName, qty = qty, price = (type(st.price) == "string") and st.price or "" }
            end
        end
    end
    table.sort(res.items, function(a, b) if a.qty ~= b.qty then return a.qty > b.qty end; return a.name < b.name end)
    return res
end

function NS.BuildCompactCrafterPackets(crafterNorm, crafterData)
    local packets = {}
    if type(crafterNorm) ~= "string" or type(crafterData) ~= "table" or type(crafterData.recipes) ~= "table" then return packets end
    if crafterData.source == "trade" or crafterData.localOnly == true then return packets end
    local cleanCrafter = (NS.NormalizeName(crafterNorm) or trim(crafterNorm):lower()):gsub("[|\r\n]", "")
    if cleanCrafter == "" then return packets end

    local lastSeen = math.max(0, math.floor(tonumber(crafterData.lastSeen) or 0))
    local catalogIds, seenIds, customNames, seenCustom = {}, {}, {}, {}
    for rName, known in pairs(crafterData.recipes) do
        if known then
            local catId = NS.GetCatalogIdByName and NS.GetCatalogIdByName(rName) or nil
            if catId and catId >= 1 and catId <= 3843 then
                if not seenIds[catId] then seenIds[catId] = true; catalogIds[#catalogIds + 1] = catId end
            else
                local c = sanitizeRecipeName(rName)
                if c ~= "" and not seenCustom[c] then seenCustom[c] = true; customNames[#customNames + 1] = c end
            end
        end
    end
    table.sort(catalogIds); table.sort(customNames)

    if #catalogIds > 0 then
        local hdr = "CREC:" .. cleanCrafter .. "|" .. lastSeen .. "|"
        local perPkt = math.floor((MAX_PACKET_LEN - #hdr) / 2)
        if perPkt >= 1 then
            for pos = 1, #catalogIds, perPkt do
                local slice = {}; for idx = pos, math.min(#catalogIds, pos + perPkt - 1) do slice[#slice + 1] = catalogIds[idx] end
                local enc = NS.EncodeCatalogIds(slice); if enc ~= "" then packets[#packets + 1] = hdr .. enc end
            end
        end
    end
    for _, pkt in ipairs(packDelimited("CRECN:" .. cleanCrafter .. "|" .. lastSeen .. "|", customNames, "|", MAX_PACKET_LEN)) do
        packets[#packets + 1] = pkt
    end
    return packets
end

local function recordActivePeer(normSender, now)
    if type(normSender) == "string" and normSender ~= "" and normSender ~= NS.GetLocalPlayerKey() then
        activePeersSeen[normSender] = now or nowTime()
    end
end

function NS.GetActivePeerCount(now)
    local t, count = now or nowTime(), 0
    for peer, ts in pairs(activePeersSeen) do
        if (t - ts) > ACTIVE_PEER_TTL then activePeersSeen[peer] = nil else count = count + 1 end
    end
    return count
end

function NS.GetAdaptiveHeartbeatInterval(peerCount, now)
    local n = tonumber(peerCount) or NS.GetActivePeerCount(now)
    return n >= 250 and 900 or (n >= 50 and 600 or (NS.HEARTBEAT_INTERVAL or 300))
end

function NS.GetEffectiveOnlineWindow(peerCount, now)
    return math.max(NS.ONLINE_WINDOW or 600, math.floor(NS.GetAdaptiveHeartbeatInterval(peerCount, now) * 2.2))
end

local function countShardCraftersWithRecipes(shard)
    local count = 0
    for _, rec in pairs((type(shard) == "table" and shard.crafters) or {}) do
        if type(rec) == "table" and rec.source ~= "trade" and rec.localOnly ~= true and hasAnyKey(rec.recipes) then count = count + 1 end
    end
    return count
end

local function hasValidUnexpiredSignedSpot(shard, shardKey, peerSpotVer, now)
    local blob = type(shard) == "table" and shard.signedSpotBlob or nil
    return type(blob) == "table" and blob.verifiedPQC == true and blob.shard == shardKey
        and (tonumber(blob.version) or 0) > (tonumber(peerSpotVer) or 0) and not isExpired(blob.expires, now or nowTime())
end

function NS.SendDirectorySyncRequest(force)
    local shard, now = NS.GetActiveShard(), nowTime()
    if not force and lastDreqSentAt > 0 and (now - lastDreqSentAt) < DREQ_DEBOUNCE_WINDOW then return false, nil end
    lastDreqSentAt = now
    local payload = string.format("DREQ:%d:%d", countShardCraftersWithRecipes(shard), tonumber(shard.spotVersion) or 0)
    NS.EnqueuePacket(payload, "BROADCAST", nil, "DREQ")
    return true, payload
end

function NS.GetPendingDirectoryReplyCount() local n = 0; for _ in pairs(pendingDirectoryReplies) do n = n + 1 end; return n end

function NS.ExecutePendingDirectoryReply(normSender)
    if type(normSender) ~= "string" or normSender == "" then return false, "invalid_target" end
    local key = pendingDirectoryReplies[normSender] and normSender or NS.NormalizeName(normSender) or normSender:lower()
    local entry = pendingDirectoryReplies[key]
    if not entry then return false, "no_pending_reply" end
    pendingDirectoryReplies[key] = nil
    cancelTimerHandle(entry.timer)

    local shard, shardKey = NS.GetActiveShard()
    local now, queuedCount, claim = nowTime(), 0, "DCLAIM:" .. entry.targetNorm
    if #claim <= MAX_PACKET_LEN and NS.EnqueuePacket(claim, "BROADCAST", nil, claim) then queuedCount = queuedCount + 1 end
    if hasValidUnexpiredSignedSpot(shard, shardKey, entry.peerSpotVer, now) then
        local okS, nS = NS.RelaySignedSpotlightToPeer(entry.target, entry.peerSpotVer, now)
        if okS and type(nS) == "number" then queuedCount = queuedCount + nS end
    end

    local candidates = {}
    for cNorm, rec in pairs(shard.crafters or {}) do
        if cNorm ~= entry.targetNorm and type(rec) == "table" and rec.source ~= "trade" and rec.localOnly ~= true and hasAnyKey(rec.recipes) then
            candidates[#candidates + 1] = { norm = cNorm, rec = rec, freshness = tonumber(rec.lastSeen) or 0 }
        end
    end
    table.sort(candidates, function(a, b) if a.freshness ~= b.freshness then return a.freshness > b.freshness end; return a.norm < b.norm end)

    local maxQ = NS.MAX_SEND_QUEUE or MAX_SEND_QUEUE
    for i = 1, math.min(NS.MAX_RELAY_CRAFTERS or MAX_RELAY_CRAFTERS, #candidates) do
        if NS.GetSendQueueLength() >= maxQ then break end
        local cand = candidates[i]
        for j, pkt in ipairs(NS.BuildCompactCrafterPackets(cand.norm, cand.rec)) do
            if NS.EnqueuePacket(pkt, "WHISPER", entry.target, "CREC:" .. cand.norm .. ":" .. j) then queuedCount = queuedCount + 1 else break end
        end
    end
    if NS.EnqueueServicesRelay then
        queuedCount = queuedCount + (NS.EnqueueServicesRelay(entry.target, NS.MAX_RELAY_CRAFTERS or MAX_RELAY_CRAFTERS) or 0)
    end
    return true, queuedCount
end

local function scheduleDirectoryReply(rawSender, normSender, peerCnt, peerSpotVer, localCnt, now)
    if pendingDirectoryReplies[normSender] then cancelTimerHandle(pendingDirectoryReplies[normSender].timer) end
    local delay
    if NS.IsLocalAdmin() then delay = 1.5 + math.random()
    else
        local adv = math.min(2.5, math.max(0, (localCnt - peerCnt)) * 0.08)
        local minD = math.max(1.5, 4.0 - adv)
        delay = minD + math.random() * (math.min(7.0, math.max(minD + 1.5, 7.0 - adv)) - minD)
    end
    local entry = { target = rawSender, targetNorm = normSender, peerCrafterCount = peerCnt, peerSpotVer = peerSpotVer, delay = delay, scheduledAt = now or nowTime() }
    pendingDirectoryReplies[normSender] = entry
    entry.timer = scheduleCancellableTimer(delay, function() NS.ExecutePendingDirectoryReply(normSender) end)
    return entry
end

local function scheduleGuildSpotRelay(shardKey, ver, now)
    if pendingGuildSpotRelay then
        if pendingGuildSpotRelay.shardKey == shardKey and pendingGuildSpotRelay.version >= ver then return pendingGuildSpotRelay end
        cancelTimerHandle(pendingGuildSpotRelay.timer)
    end
    local delay = 2.0 + math.random() * 4.0
    local entry = { shardKey = shardKey, version = ver, delay = delay, scheduledAt = now or nowTime() }
    pendingGuildSpotRelay = entry
    entry.timer = scheduleCancellableTimer(delay, function() NS.ExecutePendingGuildSpotRelay() end)
    return entry
end

function NS.GetPendingGuildSpotRelay() return pendingGuildSpotRelay end

function NS.ExecutePendingGuildSpotRelay()
    local entry = pendingGuildSpotRelay
    if not entry then return false, "no_pending_guild_relay" end
    pendingGuildSpotRelay = nil; cancelTimerHandle(entry.timer)
    if type(IsInGuild) ~= "function" or not IsInGuild() then return false, "not_in_guild" end
    local shard, shardKey = NS.GetActiveShard(entry.shardKey)
    if (guildRelayedSpotVersion[shardKey] or 0) >= entry.version then return false, "already_relayed" end
    local blob = shard.signedSpotBlob
    if type(blob) ~= "table" or blob.verifiedPQC ~= true or blob.shard ~= shardKey then return false, "no_signed_blob" end
    local blobVer, blobExp = tonumber(blob.version) or 0, tonumber(blob.expires) or 0
    if blobVer < entry.version then return false, "stale_blob" end
    if isExpired(blobExp, nowTime()) then shard.signedSpotBlob = nil; return false, "expired" end
    local packets, err = NS.BuildSignedSpotlightPackets(blobVer, blobExp, blob.sigB64, blob.entries)
    if not packets then return false, err or "packet_build_failed" end
    guildRelayedSpotVersion[shardKey] = blobVer
    local queued = 0
    for i, pkt in ipairs(packets) do if NS.EnqueuePacket(pkt, "GUILD", nil, "GSPOTSC:" .. blobVer .. ":" .. i) then queued = queued + 1 end end
    return true, queued
end

-- Unified Chunk Reassembler (with 60s Stale-Chunk GC) & Opcode Dispatch Table
local function reassembleChunk(bufMap, bufKey, idx, total, chunkBody, now)
    for k, b in pairs(bufMap) do if (now - (b.updatedAt or 0)) > CHUNK_STALE_TTL then bufMap[k] = nil end end
    local buf = bufMap[bufKey]
    if not buf or buf.total ~= total then buf = { total = total, received = 0, parts = {}, updatedAt = now }; bufMap[bufKey] = buf
    else buf.updatedAt = now end
    if not buf.parts[idx] then buf.received = buf.received + 1 end
    buf.parts[idx] = chunkBody
    if buf.received >= buf.total then
        local full = {}; for i = 1, buf.total do full[i] = buf.parts[i] or "" end
        bufMap[bufKey] = nil
        return table.concat(full)
    end
    return nil
end

local function prepareRelayedCrafter(shard, targetRaw, tsStr, me, now)
    local target = NS.NormalizeName(targetRaw)
    if not target then return nil, false end
    if me and target == me then return nil, true end
    local relayedTs = math.max(0, tonumber(tsStr) or 0)
    local ex = shard.crafters[target]
    local exTs = (type(ex) == "table" and tonumber(ex.lastSeen)) or 0
    if type(ex) == "table" and exTs > relayedTs and exTs > 0 then return nil, true end
    local freshOnline = type(ex) == "table" and ex.online == true and exTs > 0 and (now - exTs) <= NS.GetEffectiveOnlineWindow(nil, now)
    local rec = ensureCrafterRecord(target)
    rec.source, rec.localOnly, rec.tradeExpired, rec.online = "addon", nil, nil, freshOnline
    if relayedTs > (rec.lastSeen or 0) then rec.lastSeen = relayedTs end
    return rec, true, relayedTs > 0 and relayedTs or now
end

local function handleMat(body, ctx, isAppend)
    local matRecipe, matBody = body:match("^([^%^]+)%^(.+)$")
    local cleanRecipe = matRecipe and sanitizeRecipeName(matRecipe) or ""
    if cleanRecipe == "" then return false end
    local incoming = {}
    for pairStr in matBody:gmatch("[^~]+") do
        local mName, mCount = pairStr:match("^([^%*]+)%*(%d+)$")
        if mName and mCount then incoming[#incoming + 1] = { name = sanitizeReagentName(mName), count = math.max(1, tonumber(mCount) or 1) } end
    end
    local rEntry = upsertShardRecipe(ctx.shard, cleanRecipe, nil, nil, nil, ctx.now)
    if rEntry then
        if isAppend and type(rEntry.reagents) == "table" then
            local merged, seen = {}, {}
            for _, m in ipairs(rEntry.reagents) do merged[#merged + 1] = m; seen[m.name:lower()] = true end
            for _, m in ipairs(incoming) do if not seen[m.name:lower()] then merged[#merged + 1] = m; seen[m.name:lower()] = true end end
            rEntry.reagents = merged
        else rEntry.reagents = normalizeReagentsList(incoming) end
    end
    notifyUpdated(ctx.shard)
    return true
end

local function applyUnsignedSpotlights(shard, ver, bodyStr, now)
    shard.spotVersion, shard.signedSpotBlob = ver, nil
    shard.spotlights = NS.ParseStructuredSpotlights(bodyStr, now)
    if NS.EnforceAllServiceLimits then NS.EnforceAllServiceLimits(shard, now) end
    notifyUpdated(shard)
    return true
end

local HANDLERS = {
    HB = function(body, ctx)
        local mapStr, xStr, yStr, hashStr, revStr, verStr = body:match("^(%-?%d+):([%d%.%-]+):([%d%.%-]+):([^:]*):(%d+):([%w%.%-]+)$")
        if not mapStr then mapStr, xStr, yStr, hashStr, revStr = body:match("^(%-?%d+):([%d%.%-]+):([%d%.%-]+):([^:]*):(%d+)$") end
        if not mapStr then mapStr, xStr, yStr = body:match("^(%-?%d+):([%d%.%-]+):([%d%.%-]+)$"); hashStr, revStr = "", "0" end
        if not mapStr then return false end
        recordActivePeer(ctx.normSender, ctx.now)
        if verStr and verStr ~= "" then
            local _, _, _, canonVer = parseSemVer(verStr)
            if canonVer and NS.CompareSemVer(canonVer, NS.VERSION or "1.0.0") > 0 and ((not latestSeenVersion) or NS.CompareSemVer(canonVer, latestSeenVersion) > 0) then
                latestSeenVersion = canonVer
            end
        end
        local rec = ensureCrafterRecord(ctx.normSender)
        local prevHash = rec.catalogHash or ""
        rec.source, rec.localOnly, rec.tradeExpired, rec.online = "addon", nil, nil, true
        rec.zoneID, rec.x, rec.y, rec.lastSeen = tonumber(mapStr) or 0, tonumber(xStr) or 0, tonumber(yStr) or 0, ctx.now
        rec.catalogRev = tonumber(revStr) or rec.catalogRev or 0
        if NS.SyncServicePresence then NS.SyncServicePresence(ctx.normSender, true, ctx.now, rec.zoneID, rec.x, rec.y, rec.zoneName) end
        local incHash = trim(hashStr or "")
        if incHash ~= "" then
            rec.advertisedHash = incHash
            if ctx.normSender ~= ctx.me and (prevHash ~= incHash or not hasAnyKey(rec.recipes)) and requestedHashByPeer[ctx.normSender] ~= incHash then
                requestedHashByPeer[ctx.normSender] = incHash
                NS.EnqueuePacket("NEED:" .. ctx.normSender, "WHISPER", ctx.sender, "NEED:" .. ctx.normSender .. ":" .. incHash)
            end
        end
        if NS.IsAdmin(ctx.sender) and NS.OnShardAdminSeen then NS.OnShardAdminSeen(ctx.sender) end
        notifyUpdated(ctx.shard)
        return true
    end,
    BYE = function(body, ctx)
        if body ~= "" then return false end
        activePeersSeen[ctx.normSender] = nil
        local changed = false
        local rec = ctx.shard.crafters[ctx.normSender]
        if type(rec) == "table" then rec.online, rec.lastLogout, changed = false, ctx.now, true end
        if NS.SyncServicePresence and NS.SyncServicePresence(ctx.normSender, false, ctx.now) then changed = true end
        if changed then notifyUpdated(ctx.shard) end
        if NS.IsAdmin(ctx.sender) and NS.OnShardAdminOffline then NS.OnShardAdminOffline(ctx.sender) end
        return true
    end,
    NEED = function(body, ctx)
        if body == "" then return false end
        local normTarget = NS.NormalizeName(body)
        if not ctx.me or (normTarget and normTarget ~= ctx.me) then return false end
        if checkDebounce(lastIncomingNeedBySender, ctx.normSender, ctx.now, SENDER_DEBOUNCE_WINDOW) then return true end
        local catalog = NS.GetLocalCatalog()
        if hasAnyKey(catalog) then queueCatalogEntries(catalog, "WHISPER", ctx.sender) end
        queueProfessionLinks(nil, "WHISPER", ctx.sender)
        if NS.BroadcastMyServices then NS.BroadcastMyServices("WHISPER", ctx.sender) end
        return true
    end,
    REQ = function(body, ctx)
        local verStr = body:match("^(%d+)$")
        if not verStr then return false end
        if NS.IsAdmin(ctx.sender) and NS.OnShardAdminSeen then NS.OnShardAdminSeen(ctx.sender) end
        if ctx.normSender == ctx.me or checkDebounce(lastIncomingReqBySender, ctx.normSender, ctx.now, SENDER_DEBOUNCE_WINDOW) then return true end
        local peerVer = tonumber(verStr) or 0
        if NS.RelaySignedSpotlightToPeer(ctx.sender, peerVer, ctx.now) then return true end
        if not NS.REQUIRE_SIGNED_SPOTLIGHTS and NS.IsLocalAdmin() and (ctx.shard.spotVersion or 0) > peerVer then NS.BroadcastAllSpotlights("WHISPER", ctx.sender) end
        return true
    end,
    DREQ = function(body, ctx)
        local cStr, sStr = body:match("^(%d+):(%d+)$")
        if not cStr then return false end
        recordActivePeer(ctx.normSender, ctx.now)
        if ctx.normSender == ctx.me or checkDebounce(lastIncomingDreqBySender, ctx.normSender, ctx.now, SENDER_DEBOUNCE_WINDOW) then return true end
        local peerCnt, peerSpotVer, localCnt = tonumber(cStr) or 0, tonumber(sStr) or 0, countShardCraftersWithRecipes(ctx.shard)
        local hasRelServices = (peerCnt == 0 and NS.CountShardServiceProviders and NS.CountShardServiceProviders(ctx.shard) > 0)
        if localCnt > peerCnt or hasRelServices or hasValidUnexpiredSignedSpot(ctx.shard, ctx.shardKey, peerSpotVer, ctx.now) then
            scheduleDirectoryReply(ctx.sender, ctx.normSender, peerCnt, peerSpotVer, localCnt, ctx.now)
        end
        return true
    end,
    DCLAIM = function(body, ctx)
        if body == "" then return false end
        local normClaim = NS.NormalizeName(body) or trim(body):lower()
        if ctx.normSender ~= ctx.me and normClaim and pendingDirectoryReplies[normClaim] then
            cancelTimerHandle(pendingDirectoryReplies[normClaim].timer); pendingDirectoryReplies[normClaim] = nil
        end
        return true
    end,
    CREC = function(body, ctx)
        local targetRaw, tsStr, b62 = body:match("^([^|]+)|(%d+)|([%w]+)$")
        if not targetRaw then return false end
        recordActivePeer(ctx.normSender, ctx.now)
        local ids = NS.DecodeCatalogIds(b62)
        if #ids == 0 then return false end
        local rec, ok, addedAt = prepareRelayedCrafter(ctx.shard, targetRaw, tsStr, ctx.me, ctx.now)
        if not rec then return ok end
        for _, id in ipairs(ids) do
            local cat = NS.GetCatalogRecipeById and NS.GetCatalogRecipeById(id)
            if cat and type(cat.name) == "string" and cat.name ~= "" then
                linkRecipeToCrafter(ctx.shard, rec, cat.name, cat.profession, nil, cat.reagents, addedAt, cat.spellID, cat.itemID)
            end
        end
        notifyUpdated(ctx.shard)
        return true
    end,
    CRECN = function(body, ctx)
        local targetRaw, tsStr, list = body:match("^([^|]+)|(%d+)|(.+)$")
        if not targetRaw then return false end
        recordActivePeer(ctx.normSender, ctx.now)
        local rec, ok, addedAt = prepareRelayedCrafter(ctx.shard, targetRaw, tsStr, ctx.me, ctx.now)
        if not rec then return ok end
        for rName in list:gmatch("[^|]+") do
            local clean = sanitizeRecipeName(rName); if clean ~= "" then linkRecipeToCrafter(ctx.shard, rec, clean, nil, nil, nil, addedAt) end
        end
        notifyUpdated(ctx.shard)
        return true
    end,
    REC = function(body, ctx)
        if body == "" then return false end
        recordActivePeer(ctx.normSender, ctx.now)
        local rec = ensureCrafterRecord(ctx.normSender)
        rec.source, rec.online, rec.lastSeen = "addon", true, ctx.now
        local profPart, listPart = body:match("^([^%^]*)%^(.+)$")
        local prof
        if profPart and listPart then prof = NS.NormalizeProfession(profPart) or trim(profPart); body = listPart; attachCrafterProf(rec, prof) end
        for rName in body:gmatch("[^|]+") do
            local clean = sanitizeRecipeName(rName); if clean ~= "" then linkRecipeToCrafter(ctx.shard, rec, clean, prof, nil, nil, ctx.now) end
        end
        if rec.advertisedHash and rec.advertisedHash ~= "" then rec.catalogHash = rec.advertisedHash end
        notifyUpdated(ctx.shard)
        return true
    end,
    PL = function(body, ctx)
        local pCode, iStr, tStr, chunk = body:match("^([^|]+)|(%d+)|(%d+)|(.*)$")
        local idx, total = tonumber(iStr), tonumber(tStr)
        if not pCode or not idx or not total or idx < 1 or idx > total or total > 16 then return false end
        local normProf = nil
        if type(NS.PROFESSION_SHORT) == "table" then
            local up = trim(pCode):upper()
            for pName, code in pairs(NS.PROFESSION_SHORT) do
                if code == up then normProf = pName; break end
            end
        end
        if not normProf and NS.IsKnownProfession and NS.IsKnownProfession(pCode) then
            normProf = NS.NormalizeProfession(pCode)
        end
        if not normProf then return false end
        recordActivePeer(ctx.normSender, ctx.now)
        local assembled = reassembleChunk(profLinkChunkBuffers, ctx.normSender .. ":" .. normProf, idx, total, chunk, ctx.now)
        if not assembled then return true end
        local fullLink = normalizeTradeLink(assembled, normProf)
        if not fullLink then return false end
        local rec = ensureCrafterRecord(ctx.normSender)
        rec.source, rec.online, rec.lastSeen = "addon", true, ctx.now
        attachCrafterProf(rec, normProf)
        rec.profLinks[normProf] = fullLink
        notifyUpdated(ctx.shard)
        return true
    end,
    MAT = function(body, ctx) return handleMat(body, ctx, false) end,
    ["MAT+"] = function(body, ctx) return handleMat(body, ctx, true) end,
    SPOT = function(body, ctx)
        local verStr, entriesStr = body:match("^(%d+)|(.*)$")
        if not verStr or NS.REQUIRE_SIGNED_SPOTLIGHTS or not NS.IsAdmin(ctx.sender) then return false end
        if NS.OnShardAdminSeen then NS.OnShardAdminSeen(ctx.sender) end
        local ver = tonumber(verStr)
        return ver and ver > (ctx.shard.spotVersion or 0) and applyUnsignedSpotlights(ctx.shard, ver, entriesStr, ctx.now) or false
    end,
    SPOTC = function(body, ctx)
        local vStr, iStr, tStr, cBody = body:match("^(%d+):(%d+):(%d+)|(.*)$")
        if not vStr or NS.REQUIRE_SIGNED_SPOTLIGHTS or not NS.IsAdmin(ctx.sender) then return false end
        if NS.OnShardAdminSeen then NS.OnShardAdminSeen(ctx.sender) end
        local ver, idx, total = tonumber(vStr), tonumber(iStr), tonumber(tStr)
        if not ver or not idx or not total or idx < 1 or idx > total or total > 50 or ver <= (ctx.shard.spotVersion or 0) then return false end
        local assembled = reassembleChunk(spotChunkBuffers, ctx.normSender .. ":" .. ver, idx, total, cBody, ctx.now)
        return assembled and applyUnsignedSpotlights(ctx.shard, ver, assembled, ctx.now) or true
    end,
    SPOTSC = function(body, ctx)
        local vStr, iStr, tStr, scBody = body:match("^(%d+)|(%d+)|(%d+)|(.*)$")
        local ver, idx, total = tonumber(vStr), tonumber(iStr), tonumber(tStr)
        if not ver or not idx or not total or idx < 1 or idx > total or total > MAX_SIGNED_SPOT_CHUNKS then return false end
        if ctx.channel == "GUILD" and ctx.normSender ~= ctx.me then
            if ver > (guildRelayedSpotVersion[ctx.shardKey] or 0) then guildRelayedSpotVersion[ctx.shardKey] = ver end
            if pendingGuildSpotRelay and pendingGuildSpotRelay.shardKey == ctx.shardKey and pendingGuildSpotRelay.version <= ver then
                cancelTimerHandle(pendingGuildSpotRelay.timer); pendingGuildSpotRelay = nil
            end
        end
        if ver <= (ctx.shard.spotVersion or 0) then return false end
        local assembled = reassembleChunk(signedSpotChunkBuffers, ctx.normSender .. ":" .. ver, idx, total, scBody, ctx.now)
        if not assembled then return true end
        local ok = NS.ApplySignedSpotlightBlob(ver .. "|" .. assembled, false, ctx.now, ctx.pubKeyHexOverride)
        if ok == true and ctx.channel ~= "GUILD" and type(IsInGuild) == "function" and IsInGuild() and ver > (guildRelayedSpotVersion[ctx.shardKey] or 0) then
            scheduleGuildSpotRelay(ctx.shardKey, ver, ctx.now)
        end
        return ok == true
    end,
    SVC = function(body, ctx) return NS.HandleServicePacket and NS.HandleServicePacket(body, ctx.sender, ctx.channel) == true or false end,
    SVCD = function(body, ctx) return NS.HandleServiceDeletePacket and NS.HandleServiceDeletePacket(body, ctx.sender, ctx.channel) == true or false end,
    STK = function(body, ctx)
        if type(body) ~= "string" or body == "" then return false end
        recordActivePeer(ctx.normSender, ctx.now)
        if body == "OFF" then
            local rec = ctx.shard.crafters[ctx.normSender]
            if type(rec) == "table" then rec.stock = nil; notifyUpdated(ctx.shard) end
            return true
        end
        local iStr, tStr, chunk = body:match("^(%d+)/(%d+)|(.*)$")
        local idx, total = tonumber(iStr), tonumber(tStr)
        if not idx or not total or idx < 1 or idx > total or total > 20 then return false end
        local assembled = reassembleChunk(stockChunkBuffers, ctx.normSender, idx, total, chunk, ctx.now)
        if not assembled then return true end
        local parsed, cnt = {}, 0
        for tok in (assembled .. ","):gmatch("([^,]+),") do
            local keyPart, qtyStr, pricePart = tok:match("^([^=]+)=(%d+)@?(.*)$")
            local qty = tonumber(qtyStr)
            if keyPart and qty and qty > 0 then
                local rName = nil
                if keyPart:sub(1, 1) == "#" and #keyPart >= 3 then
                    local ids = NS.DecodeCatalogIds(keyPart:sub(2, 3))
                    if ids[1] and NS.GetCatalogRecipeById then
                        local c = NS.GetCatalogRecipeById(ids[1])
                        if c and c.name then rName = c.name end
                    end
                else
                    rName = sanitizeRecipeName(keyPart)
                end
                if rName and rName ~= "" then
                    parsed[rName] = { name = rName, qty = math.floor(qty), price = sanitizeStockPrice(pricePart or ""), updatedAt = ctx.now }
                    cnt = cnt + 1
                end
            end
        end
        local rec = ensureCrafterRecord(ctx.normSender)
        rec.source, rec.online, rec.lastSeen = "addon", true, ctx.now
        rec.stock = cnt > 0 and parsed or nil
        notifyUpdated(ctx.shard)
        return true
    end,
    TIP = function(body, ctx) return NS.HandleIncomingTipPacket and NS.HandleIncomingTipPacket(body, ctx.sender, ctx.channel) == true or false end,
}

function NS.HandleAddonMessage(prefix, message, channel, sender, pubKeyHexOverride)
    if prefix ~= PREFIX or type(message) ~= "string" or type(sender) ~= "string" then return false end
    local normSender = NS.NormalizeName(sender)
    if not normSender then return false end
    local op, body = message:match("^([^:]+):(.*)$")
    local handler = op and HANDLERS[op]
    if not handler then return false end
    local shard, shardKey = NS.GetActiveShard()
    return handler(body, { shard = shard, shardKey = shardKey, now = nowTime(), me = NS.GetLocalPlayerKey(), sender = sender, normSender = normSender, channel = channel, pubKeyHexOverride = pubKeyHexOverride })
end

-- Manual Sync Trigger & Lifecycle Event Frame
function NS.TriggerManualSync()
    local db, shard, shardKey = NS.EnsureDB(), NS.GetActiveShard()
    registerPrefix()
    if db.settings.autoJoinChannel and shard.settings.autoJoinChannel then NS.JoinDirectoryChannel() end
    local scannedPackets = NS.ScanOpenProfession(false)
    local catalog, catalogHash = NS.HydrateLocalCatalogToShard()
    if NS.HydrateLocalServicesToShard then NS.HydrateLocalServicesToShard() end
    local cachedCount = 0; for _ in pairs(catalog or {}) do cachedCount = cachedCount + 1 end
    NS.PruneExpiredTradeCrafters(); NS.PruneExpiredSpotlights(); NS.ReconcileGuildRoster()
    NS.SendHeartbeat(); if NS.BroadcastMyServices then NS.BroadcastMyServices("BROADCAST") end
    if NS.IsMyStockEnabled and NS.IsMyStockEnabled() and NS.BroadcastMyStock then NS.BroadcastMyStock(true, "BROADCAST") end
    NS.SendSpotlightRequest(true); NS.SendDirectorySyncRequest(false)
    if NS.RefreshMyProfessionButtons then NS.RefreshMyProfessionButtons() end
    notifyUpdated()
    return {
        shardKey = shardKey, scannedPackets = scannedPackets, cachedRecipeCount = cachedCount, lastScanSummary = NS.lastScanSummary,
        statusText = cachedCount > 0 and string.format("Synced (%d recipes)", cachedCount) or "Synced - open a prof to scan",
        catalogHash = catalogHash, queueLength = NS.GetSendQueueLength(),
    }
end

local function startHeartbeatTicker()
    if heartbeatTimerHandle then return end
    local interval = NS.GetAdaptiveHeartbeatInterval()
    heartbeatTimerHandle = scheduleCancellableTimer(interval + math.random() * math.min(30, math.floor(interval * 0.1)), function()
        heartbeatTimerHandle = nil
        NS.PruneExpiredTradeCrafters(); NS.PruneExpiredSpotlights(); NS.ReconcileGuildRoster(); NS.SendHeartbeat()
        startHeartbeatTicker()
    end)
end

local function scheduleDelayedScan(fn)
    fn(false)
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0.25, function() fn(false) end)
        C_Timer.After(0.75, function() fn(false) end)
        C_Timer.After(1.50, function() fn(false) end)
    end
end

local SYNC_EVENTS = {
    ADDON_LOADED = function(n) if n == NS.ADDON_NAME then NS.EnsureDB(); registerPrefix() end end,
    PLAYER_ENTERING_WORLD = function()
        local db, shard = NS.EnsureDB(), NS.GetActiveShard()
        registerPrefix()
        if type(ZTYellowPagesSnapshot) == "table" and NS.ImportSignedSnapshot then NS.ImportSignedSnapshot(ZTYellowPagesSnapshot) end
        if db.settings.autoJoinChannel and shard.settings.autoJoinChannel then NS.JoinDirectoryChannel() end
        NS.SilenceDirectoryChannel(); NS.HydrateLocalCatalogToShard()
        if NS.HydrateLocalServicesToShard then NS.HydrateLocalServicesToShard() end
        NS.PruneExpiredTradeCrafters(); NS.PruneExpiredSpotlights(); NS.ReconcileGuildRoster()
        NS.SendHeartbeat(); if NS.BroadcastMyServices then NS.BroadcastMyServices("BROADCAST") end
    if NS.IsMyStockEnabled and NS.IsMyStockEnabled() and NS.BroadcastMyStock then NS.BroadcastMyStock(true, "BROADCAST") end
        NS.SendSpotlightRequest(false)
        if loginDreqTimerHandle then cancelTimerHandle(loginDreqTimerHandle); loginDreqTimerHandle = nil end
        if type(C_Timer) == "table" and (C_Timer.NewTimer or C_Timer.After) then
            loginDreqTimerHandle = scheduleCancellableTimer(2.5, function() loginDreqTimerHandle = nil; NS.SendDirectorySyncRequest(false) end)
        else NS.SendDirectorySyncRequest(false) end
        startHeartbeatTicker()
        if NS.RefreshMyProfessionButtons then NS.RefreshMyProfessionButtons() end
    end,
    PLAYER_LOGOUT = function() NS.SendLogout() end,
    GUILD_ROSTER_UPDATE = function() NS.ReconcileGuildRoster() end,
    CHAT_MSG_ADDON = function(p, m, c, s) NS.HandleAddonMessage(p, m, c, s) end,
    TRADE_SKILL_SHOW = function() scheduleDelayedScan(scanActiveTradeSkill) end,
    TRADE_SKILL_LIST_UPDATE = function() scanActiveTradeSkill(false) end,
    TRADE_SKILL_UPDATE = function() scanActiveTradeSkill(false) end,
    TRADE_SKILL_DATA_SOURCE_INITIALIZING = function() scheduleDelayedScan(scanActiveTradeSkill) end,
    TRADE_SKILL_DATA_SOURCE_CHANGED = function() scheduleDelayedScan(scanActiveTradeSkill) end,
    TRADE_SKILL_DETAILS_UPDATE = function() scanActiveTradeSkill(false) end,
    NEW_RECIPE_LEARNED = function() scheduleDelayedScan(scanActiveTradeSkill) end,
    CRAFT_SHOW = function() scheduleDelayedScan(NS.ScanCraft) end,
    CRAFT_UPDATE = function() NS.ScanCraft(false) end,
    CHAT_MSG_CHANNEL = function(msg, sender, _, chName, _, _, _, _, chBase)
        NS.ParseTradeMessage(msg, sender, (type(chBase) == "string" and chBase ~= "") and chBase or chName)
    end,
}

local eventFrame = CreateFrame("Frame")
for ev in pairs(SYNC_EVENTS) do NS.SafeRegisterEvent(eventFrame, ev) end
eventFrame:SetScript("OnEvent", function(_, event, ...) local fn = SYNC_EVENTS[event]; if fn then fn(...) end end)
NS.SyncFrame = eventFrame
return NS
