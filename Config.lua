local ADDON_NAME, NS = ...
if type(NS) ~= "table" then NS = {} end

NS.ADDON_NAME = ADDON_NAME or "zt-yellow-pages"
NS.DISPLAY_NAME = "ZT Yellow Pages"
NS.VERSION = "1.5.0"
NS.ICON_TEXTURE = "Interface\\AddOns\\" .. NS.ADDON_NAME .. "\\Media\\Icon"
NS.LUCIDE_ICON_BASE = "Interface\\AddOns\\" .. NS.ADDON_NAME .. "\\Media\\Icons\\"
NS.RECOMMENDED_STAR_ICON = NS.LUCIDE_ICON_BASE .. "star"
NS.EXTERNAL_LINK_ICON = NS.LUCIDE_ICON_BASE .. "external-link"
NS.PREFIX = "ZTYELP"
NS.CUSTOM_CHANNEL_NAME = "ZTYellowPages"

NS.QUALITY_COLORS = {
    [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00",
    [3] = "0070dd", [4] = "a335ee", [5] = "ff8000",
}

NS.HEARTBEAT_INTERVAL = 300
NS.SEND_QUEUE_INTERVAL = 0.35
NS.REQ_DEBOUNCE_WINDOW = 120
NS.DREQ_DEBOUNCE_WINDOW = 60
NS.SENDER_DEBOUNCE_WINDOW = 60
NS.MAX_RELAY_CRAFTERS = 25
NS.MAX_SEND_QUEUE = 120
NS.ONLINE_WINDOW = 600
NS.TRADE_WINDOW = 1200
NS.MAX_PACKET_LEN = 200
NS.DEFAULT_MAX_SERVICE_LISTINGS = 1
NS.MAX_SERVICE_LISTINGS_CAP = 20
NS.MAX_PREFERRED_PER_TARGET = 5

NS.PROFESSIONS = {
    "Alchemy", "Blacksmithing", "Enchanting", "Engineering",
    "Leatherworking", "Tailoring", "Cooking",
}
NS.PROFESSION_SHORT = {
    Alchemy = "ALC",
    Blacksmithing = "BS",
    Enchanting = "ENC",
    Engineering = "ENG",
    Leatherworking = "LW",
    Tailoring = "TAIL",
    Cooking = "COOK",
}
NS.PROFESSION_SKILL_LINE_IDS = {
    Alchemy = 171,
    Blacksmithing = 164,
    Enchanting = 333,
    Engineering = 202,
    Leatherworking = 165,
    Tailoring = 197,
    Cooking = 185,
}
NS.PROFESSION_LUCIDE_ICON = {
    Alchemy = "flask-conical",
    Blacksmithing = "anvil",
    Enchanting = "sparkles",
    Engineering = "cog",
    Leatherworking = "paw-print",
    Tailoring = "scissors",
    Cooking = "chef-hat",
}
NS.SPECIALIZATION_META = {
    AS  = { code = "AS",  name = "Armorsmith",                 profession = "Blacksmithing",  icon = "shield" },
    WS  = { code = "WS",  name = "Weaponsmith",                profession = "Blacksmithing",  icon = "swords" },
    AXE = { code = "AXE", name = "Master Axesmith",            profession = "Blacksmithing",  icon = "axe" },
    HAM = { code = "HAM", name = "Master Hammersmith",         profession = "Blacksmithing",  icon = "hammer" },
    SWD = { code = "SWD", name = "Master Swordsmith",          profession = "Blacksmithing",  icon = "sword" },
    DS  = { code = "DS",  name = "Dragonscale Leatherworking", profession = "Leatherworking", icon = "flame" },
    EL  = { code = "EL",  name = "Elemental Leatherworking",   profession = "Leatherworking", icon = "zap" },
    TR  = { code = "TR",  name = "Tribal Leatherworking",      profession = "Leatherworking", icon = "feather" },
    GN  = { code = "GN",  name = "Gnomish Engineering",        profession = "Engineering",    icon = "wrench" },
    GB  = { code = "GB",  name = "Goblin Engineering",         profession = "Engineering",    icon = "bomb" },
}
NS.SPECIALIZATION_SPELL_IDS = {
    AS  = { 9788 },
    WS  = { 9787 },
    AXE = { 17041, 17043, 364165 },
    HAM = { 17040, 17044, 364167 },
    SWD = { 17039, 17042, 364164 },
    DS  = { 10656, 10657 },
    EL  = { 10658, 10659 },
    TR  = { 10660, 10661 },
    GN  = { 20219, 20220 },
    GB  = { 20221, 20222 },
}
NS.SPECIALIZATION_PRIORITY = {
    Blacksmithing  = { "AXE", "HAM", "SWD", "AS", "WS" },
    Leatherworking = { "DS", "EL", "TR" },
    Engineering    = { "GN", "GB" },
}
NS.SPECIALIZATION_ALLOWED = {
    AS  = { AS = true },
    WS  = { WS = true },
    AXE = { WS = true, AXE = true },
    HAM = { WS = true, HAM = true },
    SWD = { WS = true, SWD = true },
    DS  = { DS = true },
    EL  = { EL = true },
    TR  = { TR = true },
    GN  = { GN = true },
    GB  = { GB = true },
}

function NS.IsProfessionExclusiveSpec(profName, specCode)
    if type(profName) ~= "string" or type(specCode) ~= "string" or specCode == "" then return false end
    local meta = NS.SPECIALIZATION_META and NS.SPECIALIZATION_META[specCode]
    return type(meta) == "table" and meta.profession == profName
end

function NS.IsRecipeCraftableBySpec(recipeOrProf, crafterSpec, recipeSpec)
    local prof, rSpec
    if type(recipeOrProf) == "table" then
        prof, rSpec = recipeOrProf.profession, recipeOrProf.spec
    else
        prof, rSpec = recipeOrProf, recipeSpec
    end
    if not NS.IsProfessionExclusiveSpec(prof, rSpec) then return true end
    if type(crafterSpec) == "string" and crafterSpec ~= "" then
        local allowed = NS.SPECIALIZATION_ALLOWED and NS.SPECIALIZATION_ALLOWED[crafterSpec]
        return type(allowed) == "table" and allowed[rSpec] == true
    end
    return false
end
NS.SERVICE_CATEGORIES = {
    "Dungeons & Raids", "Travel & Water", "Keys & Lockpicking",
    "Cooldowns", "Quests & Escorts",
}
NS.SERVICE_ROLES = { "All", "Tank", "Healer", "DPS" }
NS.SERVER_TYPES = { "normal", "pvp", "rp", "hardcore" }
NS.FACTIONS = { "alliance", "horde" }
NS.REALM_SERVER_TYPES = {
    forevernormal = "normal", foreverpvp = "pvp",
    foreverrp = "rp", foreverhardcore = "hardcore",
}

local PROF_BY_LOWER, SVC_CAT_BY_LOWER, SVC_CAT_INDEX, SVC_ROLE_BY_LOWER = {}, {}, {}, {}
for i = 1, #NS.PROFESSIONS do
    PROF_BY_LOWER[NS.PROFESSIONS[i]:lower()] = NS.PROFESSIONS[i]
end
for i = 1, #NS.SERVICE_CATEGORIES do
    local cat = NS.SERVICE_CATEGORIES[i]
    SVC_CAT_BY_LOWER[cat:lower()] = cat
    SVC_CAT_INDEX[cat] = i
end
local SVC_CAT_ALIASES = {
    dungeons = "Dungeons & Raids", dungeon = "Dungeons & Raids",
    raids = "Dungeons & Raids", raid = "Dungeons & Raids",
    ["boosts & carries"] = "Dungeons & Raids", boosts = "Dungeons & Raids", carries = "Dungeons & Raids",
    portals = "Travel & Water", portal = "Travel & Water",
    ["water (55)"] = "Travel & Water", ["water 55"] = "Travel & Water", water = "Travel & Water",
    summons = "Travel & Water", summon = "Travel & Water", travel = "Travel & Water",
    ["portals & water"] = "Travel & Water", ["summons & portals"] = "Travel & Water",
    keys = "Keys & Lockpicking", key = "Keys & Lockpicking",
    lockpicking = "Keys & Lockpicking", lockpick = "Keys & Lockpicking",
    cooldown = "Cooldowns", cd = "Cooldowns", transmute = "Cooldowns",
    ["quests & mounts"] = "Quests & Escorts", quests = "Quests & Escorts", mounts = "Quests & Escorts",
    ["escorts & guard"] = "Quests & Escorts", escorts = "Quests & Escorts", guard = "Quests & Escorts",
}
for alias, canon in pairs(SVC_CAT_ALIASES) do SVC_CAT_BY_LOWER[alias] = canon end
for i = 1, #NS.SERVICE_ROLES do
    SVC_ROLE_BY_LOWER[NS.SERVICE_ROLES[i]:lower()] = NS.SERVICE_ROLES[i]
end
SVC_ROLE_BY_LOWER["any"] = "All"
local SERVER_LABELS = { normal = "Normal", pvp = "PvP", rp = "RP", hardcore = "Hardcore" }
local FACTION_LABELS = { alliance = "Alliance", horde = "Horde" }

local function readOnly(tbl)
    return setmetatable({}, { __index = tbl, __newindex = function() end, __metatable = false })
end

local function trim(str)
    if type(str) ~= "string" then return "" end
    return (str:gsub("^%s+", ""):gsub("%s+$", ""))
end
NS.Trim = trim

function NS.Now()
    if type(time) == "function" then return time() end
    if type(os) == "table" and type(os.time) == "function" then return os.time() end
    return 0
end

function NS.SafeRegisterEvent(frame, eventName)
    if frame and type(frame.RegisterEvent) == "function" then
        pcall(frame.RegisterEvent, frame, eventName)
    end
end

local PROF_ALIASES = {
    armorsmith = "Blacksmithing", armorsmithing = "Blacksmithing",
    weaponsmith = "Blacksmithing", weaponsmithing = "Blacksmithing",
    ["gnomish engineering"] = "Engineering", ["goblin engineering"] = "Engineering",
    ["dragonscale leatherworking"] = "Leatherworking",
    ["elemental leatherworking"] = "Leatherworking",
    ["tribal leatherworking"] = "Leatherworking",
    ["potion master"] = "Alchemy", ["elixir master"] = "Alchemy", ["transmutation master"] = "Alchemy",
}
local function resolveKnownProfession(cleaned)
    if cleaned == "" then return nil end
    local lower = cleaned:lower()
    if PROF_BY_LOWER[lower] then return PROF_BY_LOWER[lower] end
    if PROF_ALIASES[lower] then return PROF_ALIASES[lower] end
    local padded = " " .. lower:gsub("[^%a]+", " ") .. " "
    for i = 1, #NS.PROFESSIONS do
        local p = NS.PROFESSIONS[i]
        if padded:find(" " .. p:lower() .. " ", 1, true) then return p end
    end
    for alias, canon in pairs(PROF_ALIASES) do
        if padded:find(" " .. alias .. " ", 1, true) then return canon end
    end
    return nil
end

function NS.NormalizeProfession(prof)
    local cleaned = trim(prof)
    if cleaned == "" then return nil end
    return resolveKnownProfession(cleaned) or cleaned
end

function NS.IsKnownProfession(prof)
    local cleaned = trim(prof)
    return cleaned ~= "" and resolveKnownProfession(cleaned) ~= nil
end

function NS.GetProfessionShort(prof)
    if type(prof) ~= "string" or prof == "" then return "" end
    local norm = NS.NormalizeProfession(prof) or trim(prof)
    return NS.PROFESSION_SHORT[norm] or norm
end

function NS.GetSpecializationInfo(specCode)
    if type(specCode) ~= "string" or specCode == "" then return nil end
    return NS.SPECIALIZATION_META[trim(specCode):upper()]
end

function NS.FormatProfessionShortTag(prof, specCode, colored)
    local pShort = NS.GetProfessionShort(prof)
    if pShort == "" then return "" end
    local spec = NS.GetSpecializationInfo(specCode)
    if colored then
        local base = "|cff7dd3fc[" .. pShort .. "]|r"
        return spec and (base .. "|cfff59e0b[" .. spec.code .. "]|r") or base
    end
    return spec and ("[" .. pShort .. "][" .. spec.code .. "]") or ("[" .. pShort .. "]")
end

function NS.FormatProfessionFullLabel(prof, specCode)
    local fullProf = (type(prof) == "string" and trim(prof) ~= "") and (NS.NormalizeProfession(prof) or trim(prof)) or ""
    if fullProf == "" then return "" end
    local spec = NS.GetSpecializationInfo(specCode)
    return spec and (fullProf .. " - " .. spec.name) or fullProf
end

function NS.GetProfessionLucideIcon(prof)
    if type(prof) ~= "string" or prof == "" then return nil end
    local norm = NS.NormalizeProfession(prof) or trim(prof)
    local slug = NS.PROFESSION_LUCIDE_ICON[norm]
    return slug and (NS.LUCIDE_ICON_BASE .. slug) or nil
end

function NS.GetSpecializationLucideIcon(specCode)
    local spec = NS.GetSpecializationInfo(specCode)
    return (spec and spec.icon) and (NS.LUCIDE_ICON_BASE .. spec.icon) or nil
end

function NS.FormatLucideInlineIcon(path, size)
    if type(path) ~= "string" or path == "" then return "" end
    local sz = math.max(10, math.floor(tonumber(size) or 13))
    return string.format("|T%s:%d:%d:0:0|t", path, sz, sz)
end

function NS.FormatRecommendedStar(size)
    return NS.FormatLucideInlineIcon(NS.RECOMMENDED_STAR_ICON, size or 13)
end

function NS.FormatExternalLinkIcon(size)
    return NS.FormatLucideInlineIcon(NS.EXTERNAL_LINK_ICON, size or 12)
end

function NS.FormatProfessionIconBadge(prof, specCode, size)
    local pPath = NS.GetProfessionLucideIcon(prof)
    if not pPath then return NS.FormatProfessionShortTag(prof, specCode, true) end
    local sz = math.max(10, math.floor(tonumber(size) or 13))
    local base = NS.FormatLucideInlineIcon(pPath, sz)
    local sPath = NS.GetSpecializationLucideIcon(specCode)
    return sPath and (base .. " " .. NS.FormatLucideInlineIcon(sPath, sz)) or base
end

function NS.FormatProfessionTooltipLine(prof, specCode, size)
    local fullProf = (type(prof) == "string" and trim(prof) ~= "") and (NS.NormalizeProfession(prof) or trim(prof)) or ""
    if fullProf == "" then return "" end
    local sz = math.max(10, math.floor(tonumber(size) or 14))
    local pIcon = NS.FormatLucideInlineIcon(NS.GetProfessionLucideIcon(fullProf), sz)
    local base = (pIcon ~= "" and (pIcon .. " ") or "") .. "|cff7dd3fc" .. fullProf .. "|r"
    local spec = NS.GetSpecializationInfo(specCode)
    if spec then
        local sIcon = NS.FormatLucideInlineIcon(NS.GetSpecializationLucideIcon(spec.code), sz)
        return base .. "  " .. (sIcon ~= "" and (sIcon .. " ") or "") .. "|cfff59e0b" .. spec.name .. "|r"
    end
    return base
end

function NS.NormalizeServiceCategory(cat)
    local cleaned = trim(cat)
    return cleaned ~= "" and SVC_CAT_BY_LOWER[cleaned:lower()] or nil
end

function NS.IsKnownServiceCategory(cat)
    local cleaned = trim(cat)
    return cleaned ~= "" and SVC_CAT_BY_LOWER[cleaned:lower()] ~= nil
end

function NS.GetServiceCategoryIndex(cat)
    local norm = NS.NormalizeServiceCategory(cat)
    return norm and SVC_CAT_INDEX[norm] or nil
end

function NS.GetServiceCategoryByIndex(idx)
    local n = tonumber(idx)
    return n and NS.SERVICE_CATEGORIES[math.floor(n)] or nil
end

function NS.NormalizeServiceRole(role)
    local cleaned = trim(role)
    if cleaned == "" then return "All" end
    return SVC_ROLE_BY_LOWER[cleaned:lower()] or "All"
end

function NS.IsKnownSpotlightCategory(cat)
    return NS.IsKnownProfession(cat) or NS.IsKnownServiceCategory(cat)
end

function NS.NormalizeSpotlightCategory(cat)
    local cleaned = trim(cat)
    if cleaned == "" then return nil end
    local l = cleaned:lower()
    return resolveKnownProfession(cleaned) or SVC_CAT_BY_LOWER[l] or cleaned
end

local cachedRealm = nil
function NS.GetNormalizedRealm()
    local realm = (type(GetNormalizedRealmName) == "function" and GetNormalizedRealmName()) or nil
    if (not realm or realm == "") and type(GetRealmName) == "function" then realm = GetRealmName() end
    if (not realm or realm == "") and type(UnitFullName) == "function" then
        local ok, _, r = pcall(UnitFullName, "player")
        if ok and type(r) == "string" and r ~= "" then realm = r end
    end
    if (not realm or realm == "") and type(GetCVar) == "function" then
        local ok, r = pcall(GetCVar, "realmName")
        if ok and type(r) == "string" and r ~= "" then realm = r end
    end
    if type(realm) == "string" and realm ~= "" then
        local norm = realm:gsub("%s+", "")
        if norm ~= "" and norm:lower() ~= "unknownrealm" then
            cachedRealm = norm
            return norm
        end
    end
    return cachedRealm or "unknownrealm"
end

function NS.NormalizeName(name)
    if type(name) ~= "string" then return nil end
    local cleaned = trim(name)
    if cleaned == "" then return nil end
    local charPart, realmPart = cleaned:match("^([^%-]+)%-(.+)$")
    if charPart and realmPart then
        charPart = trim(charPart):match("^(%S+)") or ""
        realmPart = realmPart:gsub("%s+", "")
        if charPart == "" or realmPart == "" then return nil end
        if realmPart:lower() == "unknownrealm" then
            local liveRealm = NS.GetNormalizedRealm()
            if liveRealm and liveRealm:lower() ~= "unknownrealm" then realmPart = liveRealm end
        end
        return (charPart .. "-" .. realmPart):lower()
    end
    local first = cleaned:match("^(%S+)") or ""
    if first == "" then return nil end
    return (first .. "-" .. NS.GetNormalizedRealm()):lower()
end

function NS.FormatWhisperTarget(name)
    if type(name) ~= "string" then return "" end
    local cleaned = trim(name)
    if cleaned == "" then return "" end
    local charPart, realmPart = cleaned:match("^([^%-]+)%-(.+)$")
    local first = trim(charPart or cleaned):match("^(%S+)") or ""
    if first == "" then return "" end
    if realmPart then
        local cleanRealm = realmPart:gsub("%s+", "")
        if cleanRealm ~= "" and cleanRealm:lower() ~= "unknownrealm" then
            return first .. "-" .. cleanRealm
        end
    end
    return first
end

function NS.FormatDisplayName(normName)
    if type(normName) ~= "string" or normName == "" then return "" end
    local charPart = normName:match("^([^%-]+)") or normName
    charPart = trim(charPart):match("^(%S+)") or charPart
    return charPart ~= "" and (charPart:sub(1, 1):upper() .. charPart:sub(2)) or normName
end

function NS.GetServerType(realm)
    local raw = (type(realm) == "string" and trim(realm) ~= "") and realm or NS.GetNormalizedRealm()
    local norm = trim(raw):gsub("%s+", ""):lower()
    if SERVER_LABELS[norm] then return norm end
    local mapped = type(NS.REALM_SERVER_TYPES) == "table" and NS.REALM_SERVER_TYPES[norm]
    if mapped and SERVER_LABELS[tostring(mapped):lower()] then return tostring(mapped):lower() end
    if norm:find("hardcore", 1, true) or norm:match("hc$") then return "hardcore" end
    if norm:find("pvp", 1, true) then return "pvp" end
    if norm == "rp" or norm:match("rp$") or norm:match("^rp") or norm:find("roleplay", 1, true) then return "rp" end
    return "normal"
end

function NS.GetPlayerFaction()
    if type(UnitFactionGroup) == "function" then
        local fac = UnitFactionGroup("player")
        local lower = type(fac) == "string" and trim(fac):lower() or ""
        if FACTION_LABELS[lower] then return lower end
    end
    return "horde"
end

function NS.GetShardKey(realm, faction)
    local fLower = type(faction) == "string" and trim(faction):lower() or ""
    return NS.GetServerType(realm) .. ":" .. (FACTION_LABELS[fLower] and fLower or NS.GetPlayerFaction())
end

function NS.FormatShardLabel(shardKey)
    local key = shardKey or NS.GetShardKey()
    local st, fac
    if type(key) == "string" then st, fac = key:match("^([^:]+):([^:]+)$") end
    return (SERVER_LABELS[st or ""] or "Normal") .. " - " .. (FACTION_LABELS[fac or ""] or "Horde")
end

-- Strict local per-shard admin whitelist across all 8 shards (read-only metatables).
local RAW_ADMINS_BY_SHARD = {
    ["normal:alliance"]   = { ["adminnormala-forevernormal"] = true },
    ["normal:horde"]      = { ["zertier-forevernormal"] = true, ["zerotier-forevernormal"] = true },
    ["pvp:alliance"]      = { ["adminpvpa-foreverpvp"] = true },
    ["pvp:horde"]         = { ["adminpvph-foreverpvp"] = true },
    ["rp:alliance"]       = { ["adminrpa-foreverrp"] = true },
    ["rp:horde"]          = { ["adminrph-foreverrp"] = true },
    ["hardcore:alliance"] = { ["adminhca-foreverhardcore"] = true },
    ["hardcore:horde"]    = { ["adminhch-foreverhardcore"] = true },
}
local READONLY_SHARD_PROXIES = {}
for k, v in pairs(RAW_ADMINS_BY_SHARD) do READONLY_SHARD_PROXIES[k] = readOnly(v) end
NS.ADMINS_BY_SHARD = readOnly(READONLY_SHARD_PROXIES)

-- NIST SP 800-208 / RFC 8554 Post-Quantum Public Key Registry (Spotlights ONLY).
local PROD_PK_HEX = "00000006000000032a7bb983e366bca81198e68ef5a6b120a055f0e4f8841bf70b28a0b904c1a2ec3eb6687cc64be300d3d7ef6b1f72065e"
local RAW_SPOTLIGHT_PUBLIC_KEYS = { [1] = PROD_PK_HEX }
NS.SPOTLIGHT_PUBLIC_KEY = readOnly({
    algorithm = "NIST SP 800-208 / RFC 8554 LMS_SHA256_M32_H10 + LMOTS_SHA256_N32_W4",
    publicKeyHex = PROD_PK_HEX,
})
NS.SPOTLIGHT_PUBLIC_KEYS = readOnly(RAW_SPOTLIGHT_PUBLIC_KEYS)
NS.ACTIVE_PUBLIC_KEY_ID = 1
NS.REQUIRE_SIGNED_SPOTLIGHTS = true

function NS.GetSpotlightPublicKey(keyId)
    local id = tonumber(keyId)
    return id and RAW_SPOTLIGHT_PUBLIC_KEYS[id] or nil
end

function NS.GetSpotlightPublicKeyIds()
    local ids = {}
    for k in pairs(RAW_SPOTLIGHT_PUBLIC_KEYS) do
        if type(k) == "number" then ids[#ids + 1] = k end
    end
    table.sort(ids)
    return ids
end

function NS.IsAdmin(name, shardKey)
    local norm = NS.NormalizeName(name)
    local shardAdmins = norm and RAW_ADMINS_BY_SHARD[shardKey or NS.GetShardKey()]
    return type(shardAdmins) == "table" and shardAdmins[norm] == true
end

function NS.GetPrimaryShardAdmin(shardKey)
    local shardAdmins = RAW_ADMINS_BY_SHARD[shardKey or NS.GetShardKey()]
    if type(shardAdmins) ~= "table" then return nil end
    local keys = {}
    for k, on in pairs(shardAdmins) do
        if on == true and type(k) == "string" then keys[#keys + 1] = k end
    end
    if #keys == 0 then return nil end
    table.sort(keys)
    return keys[1]
end

function NS.GetLocalPlayerKey()
    if type(UnitName) ~= "function" then return nil end
    local name, realm = UnitName("player")
    if not name or name == "" then return nil end
    return NS.NormalizeName((realm and realm ~= "") and (name .. "-" .. realm) or name)
end

function NS.IsLocalAdmin(shardKey)
    local key = NS.GetLocalPlayerKey()
    return key ~= nil and NS.IsAdmin(key, shardKey or NS.GetShardKey())
end

-- Deterministic 32-bit FNV-1a checksum (WoW C bit.bxor fast-path + pure-Lua 5.1 fallback).
local nativeBxor = type(_G) == "table" and type(_G.bit) == "table" and type(_G.bit.bxor) == "function" and _G.bit.bxor or nil
local function xorByte(h, b)
    if nativeBxor then return nativeBxor(h, b) % 4294967296 end
    local low, res, bitVal = h % 256, 0, 1
    for _ = 1, 8 do
        local lb, bb = low % 2, b % 2
        if lb ~= bb then res = res + bitVal end
        low, b, bitVal = (low - lb) / 2, (b - bb) / 2, bitVal * 2
    end
    return (h - (h % 256)) + res
end

function NS.HashString(str)
    local s, h = tostring(str or ""), 2166136261
    for i = 1, #s do
        h = xorByte(h, string.byte(s, i))
        local lo = h % 65536
        h = ((((h - lo) / 65536 * 403 + lo * 256) % 65536) * 65536 + lo * 403) % 4294967296
    end
    return string.format("%08x", h)
end

return NS
