local ADDON_NAME, NS = ...
if type(NS) ~= "table" then
    NS = {}
end

NS.ADDON_NAME = ADDON_NAME or "ZT-realm-dir"
NS.VERSION = "0.8.1"
NS.ICON_TEXTURE = "Interface\\AddOns\\ZT-realm-dir\\Media\\Icon"
NS.PREFIX = "ZTRDIR"

NS.QUALITY_COLORS = {
    [0] = "9d9d9d",
    [1] = "ffffff",
    [2] = "1eff00",
    [3] = "0070dd",
    [4] = "a335ee",
    [5] = "ff8000",
}
NS.HEARTBEAT_INTERVAL = 300
NS.SEND_QUEUE_INTERVAL = 0.35
NS.REQ_DEBOUNCE_WINDOW = 120
NS.DREQ_DEBOUNCE_WINDOW = 60
NS.SENDER_DEBOUNCE_WINDOW = 60
NS.MAX_RELAY_CRAFTERS = 25
NS.MAX_SEND_QUEUE = 120
NS.CUSTOM_CHANNEL_NAME = "ZTRealmDir"
NS.ONLINE_WINDOW = 600
NS.TRADE_WINDOW = 1200
NS.MAX_PACKET_LEN = 200

NS.PROFESSIONS = {
    "Alchemy",
    "Blacksmithing",
    "Enchanting",
    "Engineering",
    "Leatherworking",
    "Tailoring",
    "Cooking",
}

NS.SERVER_TYPES = { "normal", "pvp", "rp", "hardcore" }
NS.FACTIONS = { "alliance", "horde" }

local VALID_SERVER_TYPES = {
    normal = true,
    pvp = true,
    rp = true,
    hardcore = true,
}

local VALID_FACTIONS = {
    alliance = true,
    horde = true,
}

local SERVER_TYPE_LABELS = {
    normal = "Normal",
    pvp = "PvP",
    rp = "RP",
    hardcore = "Hardcore",
}

local FACTION_LABELS = {
    alliance = "Alliance",
    horde = "Horde",
}

-- Map normalized realm names (lowercase, spaces removed) to WoW: Forever server types.
-- Replace or add your exact WoW: Forever realm names before deploying in-game.
NS.REALM_SERVER_TYPES = {
    ["forevernormal"] = "normal",
    ["foreverpvp"] = "pvp",
    ["foreverrp"] = "rp",
    ["foreverhardcore"] = "hardcore",
}

local function trim(str)
    if type(str) ~= "string" then
        return ""
    end
    return (str:gsub("^%s+", ""):gsub("%s+$", ""))
end

NS.Trim = trim

function NS.Now()
    if type(time) == "function" then
        return time()
    end
    if type(os) == "table" and type(os.time) == "function" then
        return os.time()
    end
    return 0
end

function NS.NormalizeProfession(prof)
    local cleaned = trim(prof)
    if cleaned == "" then
        return nil
    end
    local lower = cleaned:lower()
    for i = 1, #NS.PROFESSIONS do
        if NS.PROFESSIONS[i]:lower() == lower then
            return NS.PROFESSIONS[i]
        end
    end
    return cleaned
end

function NS.IsKnownProfession(prof)
    local cleaned = trim(prof)
    if cleaned == "" then
        return false
    end
    local lower = cleaned:lower()
    for i = 1, #NS.PROFESSIONS do
        if NS.PROFESSIONS[i]:lower() == lower then
            return true
        end
    end
    return false
end

function NS.GetNormalizedRealm()
    local realm
    if type(GetNormalizedRealmName) == "function" then
        realm = GetNormalizedRealmName()
    end
    if (not realm or realm == "") and type(GetRealmName) == "function" then
        realm = GetRealmName()
    end
    if type(realm) ~= "string" or realm == "" then
        return "unknownrealm"
    end
    return (realm:gsub("%s+", ""))
end

function NS.NormalizeName(name)
    if type(name) ~= "string" then
        return nil
    end
    local cleaned = trim(name)
    if cleaned == "" then
        return nil
    end

    local charPart, realmPart = cleaned:match("^([^%-]+)%-(.+)$")
    if charPart and realmPart then
        charPart = trim(charPart)
        realmPart = realmPart:gsub("%s+", "")
        if charPart == "" or realmPart == "" then
            return nil
        end
        return string.lower(charPart .. "-" .. realmPart)
    end

    local realm = NS.GetNormalizedRealm()
    return string.lower(cleaned .. "-" .. realm)
end

function NS.FormatDisplayName(normName)
    if type(normName) ~= "string" or normName == "" then
        return ""
    end
    local charPart = normName:match("^([^%-]+)") or normName
    if charPart == "" then
        return normName
    end
    return charPart:sub(1, 1):upper() .. charPart:sub(2)
end

function NS.GetServerType(realm)
    local raw = realm
    if type(raw) ~= "string" or trim(raw) == "" then
        raw = NS.GetNormalizedRealm()
    end
    local norm = trim(raw):gsub("%s+", ""):lower()
    if VALID_SERVER_TYPES[norm] then
        return norm
    end
    if type(NS.REALM_SERVER_TYPES) == "table" and NS.REALM_SERVER_TYPES[norm] then
        local mapped = tostring(NS.REALM_SERVER_TYPES[norm]):lower()
        if VALID_SERVER_TYPES[mapped] then
            return mapped
        end
    end
    -- Fallback heuristics when a realm name is not explicitly mapped
    if norm:find("hardcore", 1, true) or norm:match("^hc$") or norm:match("hc$") then
        return "hardcore"
    end
    if norm:find("pvp", 1, true) then
        return "pvp"
    end
    if norm == "rp" or norm:match("rp$") or norm:match("^rp") or norm:find("roleplay", 1, true) then
        return "rp"
    end
    return "normal"
end

function NS.GetPlayerFaction()
    if type(UnitFactionGroup) == "function" then
        local faction = UnitFactionGroup("player")
        if type(faction) == "string" then
            local lower = trim(faction):lower()
            if VALID_FACTIONS[lower] then
                return lower
            end
        end
    end
    return "horde"
end

function NS.GetShardKey(realm, faction)
    local serverType = NS.GetServerType(realm)
    local fac
    if type(faction) == "string" and trim(faction) ~= "" then
        local fLower = trim(faction):lower()
        if VALID_FACTIONS[fLower] then
            fac = fLower
        end
    end
    if not fac then
        fac = NS.GetPlayerFaction()
    end
    return serverType .. ":" .. fac
end

function NS.FormatShardLabel(shardKey)
    local key = shardKey or NS.GetShardKey()
    if type(key) ~= "string" then
        return "Normal - Horde"
    end
    local st, fac = key:match("^([^:]+):([^:]+)$")
    local stLabel = SERVER_TYPE_LABELS[st or ""] or "Normal"
    local facLabel = FACTION_LABELS[fac or ""] or "Horde"
    return stLabel .. " - " .. facLabel
end

-- Strict local per-shard admin whitelist across all 8 ServerType x Faction shards.
-- Replace placeholder character-realm keys with your exact normalized WoW: Forever
-- character names (lowercase, realm spaces stripped) before deploying in-game.
-- Never stored in _G or ZTRealmDirDB.
local RAW_ADMINS_BY_SHARD = {
    ["normal:alliance"] = {
        ["adminnormala-forevernormal"] = true,
    },
    ["normal:horde"] = {
        ["zertier-forevernormal"] = true,
        ["zerotier-forevernormal"] = true,
    },
    ["pvp:alliance"] = {
        ["adminpvpa-foreverpvp"] = true,
    },
    ["pvp:horde"] = {
        ["adminpvph-foreverpvp"] = true,
    },
    ["rp:alliance"] = {
        ["adminrpa-foreverrp"] = true,
    },
    ["rp:horde"] = {
        ["adminrph-foreverrp"] = true,
    },
    ["hardcore:alliance"] = {
        ["adminhca-foreverhardcore"] = true,
    },
    ["hardcore:horde"] = {
        ["adminhch-foreverhardcore"] = true,
    },
}

local READONLY_SHARD_PROXIES = {}
for shardKey, adminMap in pairs(RAW_ADMINS_BY_SHARD) do
    READONLY_SHARD_PROXIES[shardKey] = setmetatable({}, {
        __index = adminMap,
        __newindex = function() end,
        __metatable = false,
    })
end

NS.ADMINS_BY_SHARD = setmetatable({}, {
    __index = READONLY_SHARD_PROXIES,
    __newindex = function() end,
    __metatable = false,
})

-- NIST SP 800-208 / RFC 8554 Post-Quantum Public Key for Spotlights ONLY.
-- 56-byte public key (u32(lms_type) || u32(lmots_type) || I (16B) || T[1] (32B)).
-- Strictly read-only via protected metatable; private key state never enters the addon.
local RAW_SPOTLIGHT_PUBLIC_KEY = {
    algorithm = "NIST SP 800-208 / RFC 8554 LMS_SHA256_M32_H10 + LMOTS_SHA256_N32_W4",
    publicKeyHex = "00000006000000032a7bb983e366bca81198e68ef5a6b120a055f0e4f8841bf70b28a0b904c1a2ec3eb6687cc64be300d3d7ef6b1f72065e",
}

NS.SPOTLIGHT_PUBLIC_KEY = setmetatable({}, {
    __index = RAW_SPOTLIGHT_PUBLIC_KEY,
    __newindex = function() end,
    __metatable = false,
})

-- Multi-key rotation registry (strictly read-only). Append key ID 2, 3, ... for
-- zero-downtime NIST SP 800-208 LMS key rotation while older signed blobs expire.
local RAW_SPOTLIGHT_PUBLIC_KEYS = {
    [1] = "00000006000000032a7bb983e366bca81198e68ef5a6b120a055f0e4f8841bf70b28a0b904c1a2ec3eb6687cc64be300d3d7ef6b1f72065e",
}

NS.ACTIVE_PUBLIC_KEY_ID = 1

NS.SPOTLIGHT_PUBLIC_KEYS = setmetatable({}, {
    __index = RAW_SPOTLIGHT_PUBLIC_KEYS,
    __newindex = function() end,
    __metatable = false,
})

function NS.GetSpotlightPublicKey(keyId)
    local id = tonumber(keyId)
    if not id then
        return nil
    end
    return RAW_SPOTLIGHT_PUBLIC_KEYS[id]
end

function NS.GetSpotlightPublicKeyIds()
    local ids = {}
    for k in pairs(RAW_SPOTLIGHT_PUBLIC_KEYS) do
        if type(k) == "number" then
            ids[#ids + 1] = k
        end
    end
    table.sort(ids)
    return ids
end

-- Production default (true): strictly reject unsigned SPOT:/SPOTC: packets even from
-- shard admin senders; ONLY accept NIST SP 800-208 Post-Quantum signed Spotlights
-- (SPOTSC: / /ztrd spot signed). Flip to false only for local legacy testing.
NS.REQUIRE_SIGNED_SPOTLIGHTS = true

function NS.IsAdmin(name, shardKey)
    local norm = NS.NormalizeName(name)
    if not norm then
        return false
    end
    local key = shardKey or NS.GetShardKey()
    local shardAdmins = RAW_ADMINS_BY_SHARD[key]
    if type(shardAdmins) ~= "table" then
        return false
    end
    return shardAdmins[norm] == true
end

function NS.GetLocalPlayerKey()
    if type(UnitName) ~= "function" then
        return nil
    end
    local name, realm = UnitName("player")
    if not name or name == "" then
        return nil
    end
    if realm and realm ~= "" then
        return NS.NormalizeName(name .. "-" .. realm)
    end
    return NS.NormalizeName(name)
end

function NS.IsLocalAdmin(shardKey)
    local key = NS.GetLocalPlayerKey()
    if not key then
        return false
    end
    return NS.IsAdmin(key, shardKey or NS.GetShardKey())
end

-- Pure-Lua 5.1 deterministic 32-bit FNV-1a checksum (no bit library required).
-- Uses 16-bit split multiplication to keep every intermediate value well below 2^53.
local function bxorLowByte(h, b)
    local low = h % 256
    local high = h - low
    local res = 0
    local bitVal = 1
    for _ = 1, 8 do
        local lb = low % 2
        local bb = b % 2
        if lb ~= bb then
            res = res + bitVal
        end
        low = (low - lb) / 2
        b = (b - bb) / 2
        bitVal = bitVal * 2
    end
    return high + res
end

function NS.HashString(str)
    local s = tostring(str or "")
    local h = 2166136261 -- 0x811c9dc5 FNV-1a 32-bit offset basis
    for i = 1, #s do
        h = bxorLowByte(h, string.byte(s, i))
        -- Multiply h by FNV prime 16777619 (0x01000193 = 256*65536 + 403) mod 2^32
        local lo = h % 65536
        local hi = (h - lo) / 65536
        local mid = (hi * 403 + lo * 256) % 65536
        h = (mid * 65536 + lo * 403) % 4294967296
    end
    return string.format("%08x", h)
end

return NS
