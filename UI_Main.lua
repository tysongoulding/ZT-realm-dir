local _, NS = ...
if type(NS) ~= "table" then NS = {} end

local U = NS._UI
local THEME, PROFESSION_ICONS, uiState = NS.Theme, NS.PROFESSION_ICONS, NS.UIState
local trim, nowTime, printMsg, call, hideTooltip = U.trim, U.nowTime, U.printMsg, U.call, U.hideTooltip
local place, addText, makeBtn, makeBox, makeIcon, makeDropdown = U.place, U.addText, U.makeBtn, U.makeBox, U.makeIcon, U.makeDropdown
local getBackdropTemplate, getSecureBackdropTemplate = U.getBackdropTemplate, U.getSecureBackdropTemplate
local setTextureColor, updateBackdropColors, createColorBar, addDivider = U.setTextureColor, U.updateBackdropColors, U.createColorBar, U.addDivider
local applyFlatButtonVisuals, setButtonEnabled = U.applyFlatButtonVisuals, U.setButtonEnabled
local normalizeSearchScope, formatScopeButtonLabel = U.normalizeSearchScope, U.formatScopeButtonLabel
local normalizeQualityFilter, formatQualityButtonLabel = U.normalizeQualityFilter, U.formatQualityButtonLabel

local SORT_MODES = { "online_first", "closest", "alpha" }
local SORT_LABELS = { online_first = "Sort: Online First", closest = "Sort: Closest", alpha = "Sort: A-Z" }
local RECIPE_VISIBLE_ROWS, CRAFTER_VISIBLE_ROWS = NS.RECIPE_VISIBLE_ROWS, NS.CRAFTER_VISIBLE_ROWS
local SERVICE_VISIBLE_ROWS, SERVICE_CAT_VISIBLE_ROWS = NS.SERVICE_VISIBLE_ROWS or 9, NS.SERVICE_CAT_VISIBLE_ROWS or 8
local MAX_MY_PROF_SLOTS, MY_PROF_MAX_TOTAL_WIDTH = 7, 378
local CHAR_PROGRESS_CARD_H, CHAR_PROGRESS_GAP, CHAR_PROGRESS_MAX_TABS = 54, 4, 4
local CHAR_PROGRESS_TIERS = {
    { quality = 1, key = "Common",    hex = "e2e8f0", bright = { 0.89, 0.91, 0.94, 1.00 }, shadow = { 0.89, 0.91, 0.94, 0.16 }, border = { 0.89, 0.91, 0.94, 0.38 } },
    { quality = 2, key = "Uncommon",  hex = "1eff00", bright = { 0.12, 1.00, 0.00, 1.00 }, shadow = { 0.12, 1.00, 0.00, 0.15 }, border = { 0.12, 1.00, 0.00, 0.38 } },
    { quality = 3, key = "Rare",      hex = "389bff", bright = { 0.22, 0.61, 1.00, 1.00 }, shadow = { 0.00, 0.44, 0.87, 0.22 }, border = { 0.22, 0.61, 1.00, 0.50 } },
    { quality = 4, key = "Epic",      hex = "b854fa", bright = { 0.72, 0.33, 0.98, 1.00 }, shadow = { 0.64, 0.21, 0.93, 0.22 }, border = { 0.72, 0.33, 0.98, 0.50 } },
    { quality = 5, key = "Legendary", hex = "ff8000", bright = { 1.00, 0.50, 0.00, 1.00 }, shadow = { 1.00, 0.50, 0.00, 0.24 }, border = { 1.00, 0.50, 0.00, 0.50 } },
}
NS._CHAR_PROGRESS_TIERS = CHAR_PROGRESS_TIERS
local mainFrame, recipeRows, crafterRows, serviceRows, serviceCatRows, pendingMyProfRefresh = nil, {}, {}, {}, {}, false

-- Zero-GC Cached Search Index & Unified Directory Query Engine
local idxCache = { shardRef = nil, shardKey = nil, dataRev = -1, catCount = -1, liveRecCnt = -1, cCnt = -1, cRecCnt = -1 }

local function makeIndexEntry(rk, name, prof, live, cat, isCat, addedFallback)
    local useLiveMats = (live and type(live.reagents) == "table" and #live.reagents > 0)
    local req = (live and live.reqLevel ~= nil and live.reqLevel) or (cat and cat.reqLevel) or 0
    local eff = (live and live.effectiveLevel ~= nil and live.effectiveLevel) or (cat and cat.effectiveLevel) or math.max(1, tonumber(req) or 0)
    local spec = (live and live.spec) or (cat and cat.spec) or nil
    local specMeta = spec and NS.GetSpecializationInfo and NS.GetSpecializationInfo(spec) or nil
    local shortTag = (NS.FormatProfessionShortTag and NS.FormatProfessionShortTag(prof, spec, false)) or ""
    local pShort = (NS.GetProfessionShort and NS.GetProfessionShort(prof)) or ""
    local tagParts = { prof:lower() }
    if pShort ~= "" then tagParts[#tagParts + 1] = pShort:lower() end
    if shortTag ~= "" then tagParts[#tagParts + 1] = shortTag:lower() end
    if specMeta then
        tagParts[#tagParts + 1] = specMeta.code:lower()
        tagParts[#tagParts + 1] = "[" .. specMeta.code:lower() .. "]"
        tagParts[#tagParts + 1] = specMeta.name:lower()
    end
    return {
        key = rk, name = name, profession = prof, profLower = prof:lower(), spec = spec,
        specName = specMeta and specMeta.name or nil, tagSearch = table.concat(tagParts, " "),
        link = live and live.link or nil,
        reagents = useLiveMats and live.reagents or (cat and cat.reagents) or {},
        reagentsSearch = (not useLiveMats) and (cat and cat.reagentsSearch) or nil,
        spellID = (live and live.spellID) or (cat and cat.spellID), itemID = (live and live.itemID) or (cat and cat.itemID),
        minSkill = (live and live.minSkill) or (cat and cat.minSkill) or 1, reqLevel = tonumber(req) or 0,
        effectiveLevel = tonumber(eff) or 1, quality = tonumber((live and live.quality ~= nil and live.quality) or (cat and cat.quality)) or 1,
        addedAt = (live and tonumber(live.addedAt)) or tonumber(addedFallback) or 0, isCatalog = isCat,
    }
end

local function getSearchIndex(shard)
    local shardKey = shard.shardKey or (NS.GetShardKey and NS.GetShardKey()) or ""
    local dataRev = tonumber(shard.dataRev) or 0
    local catCount = (type(NS.GetCatalogCount) == "function" and NS.GetCatalogCount()) or 0

    -- Zero-allocation fingerprint detects both TouchShardData bumps and direct test mutations
    local liveRecCnt, cCnt, cRecCnt = 0, 0, 0
    for _ in pairs(shard.recipes or {}) do liveRecCnt = liveRecCnt + 1 end
    for _, cr in pairs(shard.crafters or {}) do
        cCnt = cCnt + 1
        if type(cr) == "table" and type(cr.recipes) == "table" then
            for _, on in pairs(cr.recipes) do if on then cRecCnt = cRecCnt + 1 end end
        end
    end

    local meKey = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or ""
    local localSpecSig = ""
    if type(NS.DetectLocalProfessionSpec) == "function" then
        local sp = {}
        for _, pName in ipairs({ "Blacksmithing", "Leatherworking", "Engineering" }) do
            sp[#sp + 1] = tostring(NS.DetectLocalProfessionSpec(pName) or "")
        end
        localSpecSig = table.concat(sp, ",")
    end

    if idxCache.mergedList and idxCache.shardRef == shard and idxCache.shardKey == shardKey and idxCache.dataRev == dataRev
        and idxCache.catCount == catCount and idxCache.liveRecCnt == liveRecCnt and idxCache.cCnt == cCnt and idxCache.cRecCnt == cRecCnt
        and idxCache.meKey == meKey and idxCache.localSpecSig == localSpecSig
    then
        return idxCache.mergedList, idxCache.craftersByRecipeLower, idxCache.byKey, idxCache.profTotals, idxCache.crafterProfCounts, idxCache.profSpecTotals, idxCache.crafterProfSpecs, idxCache.profsByKey
    end

    local byRecipe, extraRecs, liveByLower = {}, {}, {}
    for normName, cr in pairs(shard.crafters or {}) do
        if type(cr) == "table" and type(cr.recipes) == "table" then
            local dn = (NS.FormatDisplayName and NS.FormatDisplayName(normName)) or normName
            local ident = { name = normName, nameLower = normName:lower(), displayName = dn, displayLower = dn:lower(), crafter = cr }
            for rName, on in pairs(cr.recipes) do
                if on then
                    local rk = tostring(rName):lower()
                    local b = byRecipe[rk]; if not b then b = {}; byRecipe[rk] = b end
                    b[#b + 1] = ident
                    if not extraRecs[rk] then extraRecs[rk] = { name = tostring(rName), profession = cr.profession or "", addedAt = cr.lastSeen or 0 } end
                end
            end
        end
    end
    for rName, rMeta in pairs(shard.recipes or {}) do
        if type(rMeta) == "table" then
            local dn = (type(rMeta.name) == "string" and rMeta.name ~= "") and rMeta.name or tostring(rName)
            liveByLower[dn:lower()] = rMeta
        end
    end

    local merged, byKey, profsByKey = {}, {}, {}
    local function push(entry)
        merged[#merged + 1] = entry
        byKey[entry.key] = entry
        if type(entry.profession) == "string" and entry.profession ~= "" then
            local pb = profsByKey[entry.key]
            if not pb then pb = {}; profsByKey[entry.key] = pb end
            pb[entry.profession] = entry
        end
    end
    if type(NS.BuildCatalogIndex) == "function" then
        local _, catList = NS.BuildCatalogIndex()
        for i = 1, #catList do
            local cat = catList[i]; local live = liveByLower[cat.key]
            local prof = (live and live.profession and live.profession ~= "" and live.profession) or cat.profession or ""
            push(makeIndexEntry(cat.key, (live and live.name and live.name ~= "" and live.name) or cat.name, prof, live, cat, true))
        end
    end
    for rk, live in pairs(liveByLower) do
        if not byKey[rk] then push(makeIndexEntry(rk, (type(live.name) == "string" and live.name ~= "") and live.name or rk, live.profession or "", live, nil, false)) end
    end
    for rk, ex in pairs(extraRecs) do
        if not byKey[rk] then push(makeIndexEntry(rk, ex.name, ex.profession or "", nil, nil, false, ex.addedAt)) end
    end

    local profTotals, profSpecTotals, crafterProfCounts, crafterProfSpecs = {}, {}, {}, {}
    for i = 1, #merged do
        local m = merged[i]
        local p = m.profession
        if type(p) == "string" and p ~= "" then
            profTotals[p] = (profTotals[p] or 0) + 1
            local st = profSpecTotals[p]
            if not st then st = { BASE = 0 }; profSpecTotals[p] = st end
            if NS.IsProfessionExclusiveSpec and NS.IsProfessionExclusiveSpec(p, m.spec) then
                st[m.spec] = (st[m.spec] or 0) + 1
            else
                st.BASE = st.BASE + 1
            end
        end
    end

    local function inferSpecFromRecipes(prof, recipesTbl, explicitSpecs, isSelf)
        local prio = type(NS.SPECIALIZATION_PRIORITY) == "table" and NS.SPECIALIZATION_PRIORITY[prof] or nil
        if type(prio) ~= "table" or #prio == 0 then return nil end
        if isSelf and type(NS.DetectLocalProfessionSpec) == "function" then
            local live = NS.DetectLocalProfessionSpec(prof)
            if live then return live end
        end
        if type(explicitSpecs) == "table" and type(explicitSpecs[prof]) == "string" and NS.IsProfessionExclusiveSpec and NS.IsProfessionExclusiveSpec(prof, explicitSpecs[prof]) then
            return explicitSpecs[prof]
        end
        local counts = {}
        if type(recipesTbl) == "table" then
            for rName, on in pairs(recipesTbl) do
                if on then
                    local rk = tostring(rName):lower()
                    local meta = (profsByKey[rk] and profsByKey[rk][prof]) or byKey[rk]
                    if meta and meta.profession == prof and NS.IsProfessionExclusiveSpec and NS.IsProfessionExclusiveSpec(prof, meta.spec) then
                        counts[meta.spec] = (counts[meta.spec] or 0) + 1
                    end
                end
            end
        end
        -- Check master sub-specs before parent Weaponsmith so e.g. AXE+WS resolves to AXE
        for i = 1, #prio do
            local code = prio[i]
            if (counts[code] or 0) > 0 then
                -- If multiple mutually exclusive branches exist in stale data, pick the highest count within same tier
                local bestCode, bestCnt = code, counts[code]
                if code == "AXE" or code == "HAM" or code == "SWD" then
                    for _, sub in ipairs({ "AXE", "HAM", "SWD" }) do
                        if (counts[sub] or 0) > bestCnt then bestCode, bestCnt = sub, counts[sub] end
                    end
                elseif code == "AS" or code == "WS" then
                    if (counts.WS or 0) > (counts.AS or 0) then bestCode = "WS" else bestCode = "AS" end
                else
                    for j = i + 1, #prio do
                        if (counts[prio[j]] or 0) > bestCnt then bestCode, bestCnt = prio[j], counts[prio[j]] end
                    end
                end
                return bestCode
            end
        end
        return nil
    end

    for normName, cr in pairs(shard.crafters or {}) do
        if type(cr) == "table" and type(cr.recipes) == "table" then
            local pSpecs, pCounts, hasP, seenKeys = {}, {}, {}, {}
            local isSelf = (meKey ~= "" and normName == meKey)
            if type(cr.profession) == "string" and cr.profession ~= "" then hasP[cr.profession] = true end
            if type(cr.professions) == "table" then
                for k, v in pairs(cr.professions) do
                    if type(v) == "string" and v ~= "" then hasP[v] = true elseif v then hasP[k] = true end
                end
            end
            for rName, on in pairs(cr.recipes) do
                if on then
                    local rk = tostring(rName):lower()
                    local pb = profsByKey[rk]
                    if pb then
                        local firstP, cnt = nil, 0
                        for p in pairs(pb) do cnt = cnt + 1; firstP = p end
                        if cnt == 1 and firstP then hasP[firstP] = true end
                    end
                end
            end
            for _, pName in ipairs({ "Blacksmithing", "Leatherworking", "Engineering" }) do
                local sp = inferSpecFromRecipes(pName, cr.recipes, cr.specs, isSelf)
                if sp then pSpecs[pName] = sp end
            end
            for rName, on in pairs(cr.recipes) do
                if on then
                    local rk = tostring(rName):lower()
                    if not seenKeys[rk] then
                        seenKeys[rk] = true
                        local pb = profsByKey[rk]
                        if pb then
                            local matched = false
                            for p, meta in pairs(pb) do
                                if hasP[p] then
                                    matched = true
                                    if (not NS.IsRecipeCraftableBySpec) or NS.IsRecipeCraftableBySpec(meta, pSpecs[p]) then
                                        pCounts[p] = (pCounts[p] or 0) + 1
                                    end
                                end
                            end
                            if not matched then
                                local meta = byKey[rk]
                                local p = (meta and meta.profession and meta.profession ~= "" and meta.profession) or cr.profession
                                if type(p) == "string" and p ~= "" then
                                    if (not meta) or (not NS.IsRecipeCraftableBySpec) or NS.IsRecipeCraftableBySpec(meta, pSpecs[p]) then
                                        pCounts[p] = (pCounts[p] or 0) + 1
                                    end
                                end
                            end
                        else
                            local p = cr.profession
                            if type(p) == "string" and p ~= "" then pCounts[p] = (pCounts[p] or 0) + 1 end
                        end
                    end
                end
            end
            crafterProfSpecs[normName] = pSpecs
            crafterProfCounts[normName] = pCounts
        end
    end

    idxCache.shardRef, idxCache.shardKey, idxCache.dataRev, idxCache.catCount = shard, shardKey, dataRev, catCount
    idxCache.liveRecCnt, idxCache.cCnt, idxCache.cRecCnt = liveRecCnt, cCnt, cRecCnt
    idxCache.meKey, idxCache.localSpecSig = meKey, localSpecSig
    idxCache.mergedList, idxCache.craftersByRecipeLower, idxCache.byKey = merged, byRecipe, byKey
    idxCache.profTotals, idxCache.crafterProfCounts = profTotals, crafterProfCounts
    idxCache.profSpecTotals, idxCache.crafterProfSpecs, idxCache.profsByKey = profSpecTotals, crafterProfSpecs, profsByKey
    return merged, byRecipe, byKey, profTotals, crafterProfCounts, profSpecTotals, crafterProfSpecs, profsByKey
end

local function getCraftableTotalForSpec(profSpecTotals, profTotals, prof, specCode)
    local st = profSpecTotals and profSpecTotals[prof]
    if type(st) ~= "table" then return (profTotals and profTotals[prof]) or 0 end
    local total = st.BASE or 0
    if type(specCode) == "string" and specCode ~= "" and type(NS.SPECIALIZATION_ALLOWED) == "table" then
        local allowed = NS.SPECIALIZATION_ALLOWED[specCode]
        if type(allowed) == "table" then
            for code in pairs(allowed) do total = total + (st[code] or 0) end
        end
    end
    return total
end

function NS.GetCharacterProfessionSpec(nameOrCrafter, profName)
    local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or profName
    if type(normProf) ~= "string" or normProf == "" then return nil end
    local shard = NS.GetActiveShard and NS.GetActiveShard() or { crafters = {}, recipes = {} }
    local _, _, _, _, _, _, crafterProfSpecs = getSearchIndex(shard)
    local norm = nil
    if type(nameOrCrafter) == "table" then norm = nameOrCrafter.name
    elseif type(nameOrCrafter) == "string" and nameOrCrafter ~= "" then
        norm = (NS.NormalizeName and NS.NormalizeName(nameOrCrafter)) or nameOrCrafter:lower()
    end
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    if norm and me and norm == me and type(NS.DetectLocalProfessionSpec) == "function" then
        local live = NS.DetectLocalProfessionSpec(normProf)
        if live then return live end
    end
    if norm and crafterProfSpecs and crafterProfSpecs[norm] and crafterProfSpecs[norm][normProf] then
        return crafterProfSpecs[norm][normProf]
    end
    return nil
end

local function computeCrafterProfProgress(normName, targetProf, crafterProfCounts, profTotals, profSpecTotals, crafterProfSpecs)
    local pCounts = crafterProfCounts and crafterProfCounts[normName]
    local pSpecs = crafterProfSpecs and crafterProfSpecs[normName]
    if type(pCounts) ~= "table" then return 0, 0, 0, targetProf or "", nil end
    local normP = (type(targetProf) == "string" and targetProf ~= "") and ((NS.NormalizeProfession and NS.NormalizeProfession(targetProf)) or targetProf) or nil
    if normP and normP ~= "" then
        local learned = pCounts[normP] or 0
        local spec = pSpecs and pSpecs[normP] or nil
        local total = math.max(learned, getCraftableTotalForSpec(profSpecTotals, profTotals, normP, spec))
        return (total > 0 and ((learned / total) * 100) or 0), learned, total, normP, spec
    end
    local bestPct, bestL, bestT, bestP, bestSpec = 0, 0, 0, "", nil
    for p, learned in pairs(pCounts) do
        local spec = pSpecs and pSpecs[p] or nil
        local total = math.max(learned, getCraftableTotalForSpec(profSpecTotals, profTotals, p, spec))
        local pct = total > 0 and ((learned / total) * 100) or 0
        if pct > bestPct or (pct == bestPct and learned > bestL) then
            bestPct, bestL, bestT, bestP, bestSpec = pct, learned, total, p, spec
        end
    end
    return bestPct, bestL, bestT, bestP, bestSpec
end

local function sortCrafterRows(rows, sortMode)
    table.sort(rows, function(a, b)
        if a.isOffline ~= b.isOffline then return not a.isOffline end
        if sortMode == "alpha" then return a.name < b.name end
        if sortMode ~= "closest" then
            if a.isSpotlight ~= b.isSpotlight then return a.isSpotlight end
            if a.statusRank ~= b.statusRank then return a.statusRank < b.statusRank end
            if a.isPreferred ~= b.isPreferred then return a.isPreferred end
            if a.isPreferred and b.isPreferred and (a.preferredRank or 99) ~= (b.preferredRank or 99) then
                return (a.preferredRank or 99) < (b.preferredRank or 99)
            end
        end
        if not a.isOffline then
            if a.sameZone ~= b.sameZone then return a.sameZone end
            if a.distance ~= b.distance then return a.distance < b.distance end
        end
        local ap, bp = a.profProgressPct or 0, b.profProgressPct or 0
        if math.abs(ap - bp) > 0.0001 then return ap > bp end
        local al, bl = a.profLearnedCount or 0, b.profLearnedCount or 0
        if al ~= bl then return al > bl end
        if sortMode == "closest" and a.statusRank ~= b.statusRank then return a.statusRank < b.statusRank end
        return a.name < b.name
    end)
    return rows
end

local function buildCrafterRow(id, st, rk, sz, d, loc, isS, ent, isP, pEnt, profPct, profLearned, profTotal, progProf, progSpec, stockEntry)
    local isOff = (st == "offline")
    local isTrOff = isOff and (id.crafter.source == "trade")
    local specMeta = progSpec and NS.SPECIALIZATION_META and NS.SPECIALIZATION_META[progSpec] or nil
    local sQty = (not isOff and type(stockEntry) == "table") and (tonumber(stockEntry.qty) or 0) or 0
    local sPrice = (sQty > 0 and type(stockEntry.price) == "string") and stockEntry.price or ""
    local row = {
        name = id.name, displayName = id.displayName, crafter = id.crafter, status = st, statusRank = rk,
        isOnline = (st == "online"), isTrade = (st == "trade"), isTradeOffline = isTrOff, isOffline = isOff,
        isSpotlight = isS, spotlight = ent,
        isPreferred = isP == true,
        preferredRank = (isP and pEnt and tonumber(pEnt.rank)) or 99,
        preferredNote = (isP and pEnt and type(pEnt.note) == "string") and pEnt.note or "",
        preferred = pEnt,
        profProgressPct = tonumber(profPct) or 0,
        profLearnedCount = tonumber(profLearned) or 0,
        profTotalCount = tonumber(profTotal) or 0,
        progressProfession = progProf or "",
        progressSpec = progSpec,
        progressSpecName = specMeta and specMeta.name or nil,
        stockQty = sQty,
        stockPrice = sPrice,
        sameZone = sz, distance = d, canWhisper = not isOff,
        locationText = isOff and (isTrOff and "Offline (Trade)" or "Offline") or loc,
        colorPrefix = isOff and "|cff777777" or "|cffffffff",
    }
    row.formattedText = NS.FormatCrafterRow(row); return row
end

function NS.GetSearchScope() return uiState.searchScope or "all" end
function NS.GetQualityFilter() return uiState.qualityFilter end
function NS.GetLevelRange() return uiState.minLevel or 1, uiState.maxLevel or 60 end

function NS.GetCharacterRecipeProgress(nameOrNorm, opts)
    opts = type(opts) == "table" and opts or {}
    local shard = NS.GetActiveShard and NS.GetActiveShard() or { crafters = {}, recipes = {} }
    local now = opts.now or nowTime()
    local raw = trim(tostring(nameOrNorm or ""))
    if raw == "" then return nil end

    local norm = (NS.NormalizeName and NS.NormalizeName(raw)) or raw:lower()
    local cr = shard.crafters and shard.crafters[norm] or nil
    if not cr and shard.crafters then
        local q = raw:lower()
        for k, v in pairs(shard.crafters) do
            local dn = ((NS.FormatDisplayName and NS.FormatDisplayName(k)) or k):lower()
            if k:lower() == q or dn == q then norm, cr = k, v; break end
        end
    end
    if type(cr) ~= "table" then return nil end

    local mergedList, _, byKey, _, _, _, _, profsByKey = getSearchIndex(shard)
    local hasProf = {}
    local learnedByProfTier = {}
    local specByProf = {}

    local function ensureProf(pName)
        local np = (NS.NormalizeProfession and NS.NormalizeProfession(pName)) or nil
        if type(np) ~= "string" or np == "" then return nil end
        hasProf[np] = true
        if not learnedByProfTier[np] then learnedByProfTier[np] = { 0, 0, 0, 0, 0 } end
        return np
    end

    if type(cr.profession) == "string" and cr.profession ~= "" then ensureProf(cr.profession) end
    if type(cr.professions) == "table" then
        for k, v in pairs(cr.professions) do
            if type(v) == "string" then ensureProf(v) elseif v then ensureProf(k) end
        end
    end
    local learnedKeys = {}
    if type(cr.recipes) == "table" then
        for rName, on in pairs(cr.recipes) do
            if on then
                local rk = tostring(rName):lower()
                learnedKeys[rk] = true
                local pb = profsByKey and profsByKey[rk]
                if pb then
                    local firstP, cnt = nil, 0
                    for p in pairs(pb) do cnt = cnt + 1; firstP = p end
                    if cnt == 1 and firstP then ensureProf(firstP) end
                else
                    local meta = byKey[rk]
                    ensureProf((meta and meta.profession) or cr.profession)
                end
            end
        end
    end
    for p in pairs(hasProf) do
        specByProf[p] = NS.GetCharacterProfessionSpec(norm, p)
    end

    local totalByProfTier = {}
    for i = 1, #mergedList do
        local m = mergedList[i]
        local p = m.profession
        if p and hasProf[p] and ((not NS.IsRecipeCraftableBySpec) or NS.IsRecipeCraftableBySpec(m, specByProf[p])) then
            local b = totalByProfTier[p]
            if not b then b = { 0, 0, 0, 0, 0 }; totalByProfTier[p] = b end
            local q = math.max(1, math.min(5, math.floor(tonumber(m.quality) or 1)))
            b[q] = (b[q] or 0) + 1
            if learnedKeys[m.key] then
                learnedByProfTier[p][q] = (learnedByProfTier[p][q] or 0) + 1
            end
        end
    end

    local professions = {}
    local profList = NS.PROFESSIONS or {}
    for i = 1, #profList do
        local p = profList[i]
        if hasProf[p] then
            local lArr = learnedByProfTier[p] or { 0, 0, 0, 0, 0 }
            local tArr = totalByProfTier[p] or { 0, 0, 0, 0, 0 }
            local sp = specByProf[p]
            local spMeta = sp and NS.SPECIALIZATION_META and NS.SPECIALIZATION_META[sp] or nil
            local tiers, sumL, sumT = {}, 0, 0
            for qi = 1, #CHAR_PROGRESS_TIERS do
                local td = CHAR_PROGRESS_TIERS[qi]
                local lCnt = lArr[qi] or 0
                local tCnt = math.max(lCnt, tArr[qi] or 0)
                sumL = sumL + lCnt
                sumT = sumT + tCnt
                tiers[qi] = {
                    quality = td.quality,
                    key = td.key,
                    hex = td.hex,
                    learned = lCnt,
                    total = tCnt,
                    missing = math.max(0, tCnt - lCnt),
                    pct = tCnt > 0 and ((lCnt / tCnt) * 100) or 0,
                }
            end
            professions[#professions + 1] = {
                profession = p,
                spec = sp,
                specName = spMeta and spMeta.name or nil,
                learned = sumL,
                total = sumT,
                missing = math.max(0, sumT - sumL),
                pct = sumT > 0 and ((sumL / sumT) * 100) or 0,
                tiers = tiers,
            }
        end
    end

    local st = NS.GetCrafterStatus and NS.GetCrafterStatus(cr, now) or "offline"
    return {
        norm = norm,
        displayName = (NS.FormatDisplayName and NS.FormatDisplayName(norm)) or norm,
        status = st,
        professions = professions,
    }
end

function NS.GetMyProfessionRecipes(profName, opts)
    opts = type(opts) == "table" and opts or {}
    local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or profName
    if type(normProf) ~= "string" or normProf == "" then
        return { profession = "", learnedCount = 0, missingCount = 0, totalCount = 0, pct = 0, tiers = {}, items = {} }
    end

    local shard = NS.GetActiveShard and NS.GetActiveShard() or { crafters = {}, recipes = {} }
    local mergedList = getSearchIndex(shard)
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    local myCrafter = me and shard.crafters and shard.crafters[me] or nil

    local learnedKeys = {}
    if type(myCrafter) == "table" and type(myCrafter.recipes) == "table" then
        for rName, on in pairs(myCrafter.recipes) do
            if on then learnedKeys[tostring(rName):lower()] = true end
        end
    end
    local charProf = type(ZTYellowPagesCharDB) == "table" and type(ZTYellowPagesCharDB.professions) == "table" and ZTYellowPagesCharDB.professions[normProf] or nil
    if type(charProf) == "table" and type(charProf.recipes) == "table" then
        for rName, entry in pairs(charProf.recipes) do
            if entry then learnedKeys[tostring(rName):lower()] = true end
        end
    end

    local mySpec = NS.GetCharacterProfessionSpec(me, normProf)
    local mySpecMeta = mySpec and NS.SPECIALIZATION_META and NS.SPECIALIZATION_META[mySpec] or nil
    local mode = tostring(opts.mode or "missing"):lower()
    local qFilter = tonumber(opts.quality)
    local srcFilter = tostring(opts.source or "all"):lower()
    local q = trim(tostring(opts.query or "")):lower()

    local lByTier, tByTier = { 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0 }
    local learnedCount, totalCount = 0, 0
    local items = {}

    for i = 1, #mergedList do
        local m = mergedList[i]
        if m.profession == normProf and ((not NS.IsRecipeCraftableBySpec) or NS.IsRecipeCraftableBySpec(m, mySpec)) then
            local qual = math.max(1, math.min(5, math.floor(tonumber(m.quality) or 1)))
            local isLearned = (learnedKeys[m.key] == true)
            tByTier[qual] = tByTier[qual] + 1
            totalCount = totalCount + 1
            if isLearned then
                lByTier[qual] = lByTier[qual] + 1
                learnedCount = learnedCount + 1
            end

            local modeMatch = (mode == "all") or (mode == "missing" and not isLearned) or (mode == "learned" and isLearned)
            if modeMatch and (not qFilter or qual == qFilter) then
                local src = (type(NS.GetCatalogRecipeSource) == "function" and NS.GetCatalogRecipeSource(m)) or { code = "T", key = "trainer", label = "Trainer", detail = normProf .. " Trainer", text = normProf .. " Trainer", color = "cbd5e1", recipeItemID = nil }
                local srcMatch = (srcFilter == "all")
                    or (srcFilter == "boss" and (src.code == "B" or src.code == "N"))
                    or (srcFilter == "vendor" and src.code == "V")
                    or (srcFilter == "quest" and src.code == "Q")
                    or (srcFilter == "world" and src.code == "D")
                    or (srcFilter == "rep" and src.code == "R")
                    or (srcFilter == "trainer" and src.code == "T")
                if srcMatch then
                    local textMatch = (q == "")
                        or m.key:find(q, 1, true)
                        or (type(src.text) == "string" and src.text:lower():find(q, 1, true))
                        or (type(m.specName) == "string" and m.specName:lower():find(q, 1, true))
                    if textMatch then
                        local ahCopper = nil
                        if src.recipeItemID and (src.code == "D" or src.code == "B" or src.code == "N") and type(NS.GetItemMarketPrice) == "function" then
                            local p = NS.GetItemMarketPrice(src.recipeItemID)
                            if type(p) == "number" and p > 0 then ahCopper = p end
                        end
                        items[#items + 1] = {
                            name = m.name, profession = normProf, spec = m.spec, specName = m.specName,
                            spellID = m.spellID, itemID = m.itemID, recipeItemID = src.recipeItemID,
                            effectiveLevel = m.effectiveLevel, reqLevel = m.reqLevel, minSkill = m.minSkill,
                            quality = qual, reagents = m.reagents, learned = isLearned,
                            source = src, ahCopper = ahCopper,
                        }
                    end
                end
            end
        end
    end

    table.sort(items, function(a, b)
        if a.learned ~= b.learned then return not a.learned end
        if a.quality ~= b.quality then return a.quality > b.quality end
        local al, bl = tonumber(a.effectiveLevel) or 1, tonumber(b.effectiveLevel) or 1
        if al ~= bl then return al > bl end
        return a.name < b.name
    end)

    local tiers = {}
    for qi = 1, #CHAR_PROGRESS_TIERS do
        local td = CHAR_PROGRESS_TIERS[qi]
        local lCnt, tCnt = lByTier[qi] or 0, tByTier[qi] or 0
        tiers[qi] = {
            quality = td.quality, key = td.key, hex = td.hex,
            learned = lCnt, total = tCnt, missing = math.max(0, tCnt - lCnt),
            pct = tCnt > 0 and ((lCnt / tCnt) * 100) or 0,
        }
    end

    return {
        profession = normProf,
        spec = mySpec,
        specName = mySpecMeta and mySpecMeta.name or nil,
        learnedCount = learnedCount,
        missingCount = math.max(0, totalCount - learnedCount),
        totalCount = totalCount,
        pct = totalCount > 0 and ((learnedCount / totalCount) * 100) or 0,
        tiers = tiers,
        items = items,
    }
end

function NS.GetRecipeCrafters(recipeName, opts)
    opts = type(opts) == "table" and opts or {}
    local shard, now = NS.GetActiveShard and NS.GetActiveShard() or { crafters = {}, recipes = {} }, opts.now or nowTime()
    if NS.PruneExpiredTradeCrafters then NS.PruneExpiredTradeCrafters(now) end
    local target = trim(tostring(recipeName or "")); if target == "" then return {} end
    local _, byRecipe, byKey, profTotals, crafterProfCounts, profSpecTotals, crafterProfSpecs = getSearchIndex(shard)
    local bucket = byRecipe[target:lower()]; if not bucket or #bucket == 0 then return {} end
    local meta = byKey[target:lower()]; local rProf = meta and meta.profession or nil
    local filterProf = (type(opts.profession) == "string" and trim(opts.profession) ~= "" and opts.profession:lower() ~= "all") and ((NS.NormalizeProfession and NS.NormalizeProfession(opts.profession)) or opts.profession) or nil
    local progressProf = filterProf or rProf
    local onlineOnly, sortMode = opts.onlineOnly == true, opts.sortMode or "online_first"
    local haveMatsOnly = opts.haveMatsOnly == true
    local stockOnly = opts.stockOnly == true
    local pMap, pX, pY = 0, 0, 0; if NS.GetPlayerLocation then pMap, pX, pY = NS.GetPlayerLocation() end
    local rows = {}
    for i = 1, #bucket do
        local id = bucket[i]; local st, rk = NS.GetCrafterStatus(id.crafter, now)
        if (not onlineOnly) or (st ~= "offline") then
            local isS, ent = false, nil
            if NS.IsCrafterSpotlighted then isS, ent = NS.IsCrafterSpotlighted(id.name, rProf or id.crafter.profession, now) end
            local isP, pEnt = false, nil
            if NS.GetPreferredEntry then isP, pEnt = NS.GetPreferredEntry(id.name, { meta and meta.name or target, rProf or id.crafter.profession, "*" }, now) end
            local sz, d, loc = NS.GetCrafterLocationInfo(id.crafter, pMap, pX, pY)
            local pPct, pL, pT, pP, pSp = computeCrafterProfProgress(id.name, progressProf or id.crafter.profession, crafterProfCounts, profTotals, profSpecTotals, crafterProfSpecs)
            local stk = (st ~= "offline" and type(NS.GetCrafterStockForRecipe) == "function") and NS.GetCrafterStockForRecipe(id.crafter, meta and meta.name or target, now) or nil
            rows[#rows + 1] = buildCrafterRow(id, st, rk, sz, d, loc, isS, ent, isP, pEnt, pPct, pL, pT, pP, pSp, stk)
        end
    end
    return sortCrafterRows(rows, sortMode)
end

function NS.QueryDirectory(queryOrOpts, extraOpts)
    local opts = type(queryOrOpts) == "table" and queryOrOpts or (type(extraOpts) == "table" and extraOpts or {})
    if type(queryOrOpts) ~= "table" and queryOrOpts ~= nil and opts.query == nil then
        opts = { query = queryOrOpts, scope = opts.scope, profession = opts.profession, onlineOnly = opts.onlineOnly,
            haveMatsOnly = opts.haveMatsOnly, stockOnly = opts.stockOnly,
            sortMode = opts.sortMode, minLevel = opts.minLevel, maxLevel = opts.maxLevel, quality = opts.quality, qualityFilter = opts.qualityFilter, now = opts.now }
    end
    local shard, now = NS.GetActiveShard and NS.GetActiveShard() or { crafters = {}, recipes = {} }, opts.now or nowTime()
    if NS.PruneExpiredTradeCrafters then NS.PruneExpiredTradeCrafters(now) end
    if NS.PruneExpiredSpotlights then NS.PruneExpiredSpotlights(now) end

    local q = trim(tostring(opts.query or "")):lower()
    local scope = normalizeSearchScope(opts.scope) or uiState.searchScope or "all"
    local fp = type(opts.profession) == "string" and trim(opts.profession) or ""
    local filterProf = (fp ~= "" and fp:lower() ~= "all") and ((NS.NormalizeProfession and NS.NormalizeProfession(fp)) or fp) or nil
    local filterProfLower = filterProf and filterProf:lower() or nil
    local onlineOnly, sortMode = opts.onlineOnly == true, opts.sortMode or "online_first"
    local haveMatsOnly = opts.haveMatsOnly == true
    local stockOnly = opts.stockOnly == true
    local minLvl = math.max(1, math.min(60, math.floor(tonumber(opts.minLevel) or uiState.minLevel or 1)))
    local maxLvl = math.max(1, math.min(60, math.floor(tonumber(opts.maxLevel) or uiState.maxLevel or 60)))
    if minLvl > maxLvl then minLvl, maxLvl = maxLvl, minLvl end
    local applyLvl = (minLvl > 1 or maxLvl < 60)
    local qFilter = opts.quality ~= nil and normalizeQualityFilter(opts.quality) or (opts.qualityFilter ~= nil and normalizeQualityFilter(opts.qualityFilter) or uiState.qualityFilter)
    local pMap, pX, pY = 0, 0, 0; if NS.GetPlayerLocation then pMap, pX, pY = NS.GetPlayerLocation() end

    local mergedList, byRecipe, _, profTotals, crafterProfCounts, profSpecTotals, crafterProfSpecs = getSearchIndex(shard)
    local liveCache, spotCache = {}, {}
    local function getLive(id)
        local c = liveCache[id.name]; if c then return c end
        local st, rk = NS.GetCrafterStatus(id.crafter, now)
        local sz, d, loc = NS.GetCrafterLocationInfo(id.crafter, pMap, pX, pY)
        c = { status = st, rank = rk, isOffline = (st == "offline"), sameZone = sz, dist = d, loc = loc }
        liveCache[id.name] = c; return c
    end
    local function getSpot(norm, pk)
        local ck = norm .. "|" .. tostring(pk or ""); local c = spotCache[ck]; if c then return c[1], c[2] end
        local isS, ent = false, nil; if NS.IsCrafterSpotlighted then isS, ent = NS.IsCrafterSpotlighted(norm, pk, now) end
        spotCache[ck] = { isS, ent }; return isS, ent
    end

    local matchedPlayersMap, results = {}, {}
    local chkRec, chkMat, chkPl = (scope == "all" or scope == "recipes"), (scope == "all" or scope == "materials"), (scope == "all" or scope == "players")

    for i = 1, #mergedList do
        local m = mergedList[i]
        if (not filterProfLower or m.profLower == filterProfLower)
            and (not applyLvl or (m.effectiveLevel >= minLvl and m.effectiveLevel <= maxLvl))
            and (qFilter == nil or m.quality == qFilter)
            and (not haveMatsOnly or (type(NS.PlayerHasMaterialsForRecipe) == "function" and NS.PlayerHasMaterialsForRecipe(m)))
        then
            local bucket, hasEligible = byRecipe[m.key], false
            if bucket then
                if not onlineOnly then hasEligible = (#bucket > 0)
                else for j = 1, #bucket do if not getLive(bucket[j]).isOffline then hasEligible = true; break end end end
            end
            if (not onlineOnly) or hasEligible then
                local mRec, mMat, mPl, matchedMat = (q == ""), false, false, nil
                if q ~= "" then
                    if chkRec and (m.key:find(q, 1, true) or (m.tagSearch and m.tagSearch:find(q, 1, true)) or (scope == "all" and m.profLower:find(q, 1, true))) then mRec = true end
                    if chkMat and #m.reagents > 0 and ((not m.reagentsSearch) or m.reagentsSearch:find(q, 1, true)) then
                        for j = 1, #m.reagents do
                            local mat = m.reagents[j]
                            if type(mat) == "table" and type(mat.name) == "string" and mat.name:lower():find(q, 1, true) then
                                mMat, matchedMat = true, mat.name; break
                            end
                        end
                    end
                    if chkPl and bucket then
                        for j = 1, #bucket do
                            local id = bucket[j]
                            if ((not onlineOnly) or not getLive(id).isOffline) and (id.nameLower:find(q, 1, true) or id.displayLower:find(q, 1, true)) then mPl = true; break end
                        end
                    end
                end
                if mRec or mMat or mPl then
                    local allCrafters, onCnt, trCnt, hasOnSpot, hasOnPref, onStockTot, onStockCrafters = {}, 0, 0, false, false, 0, 0
                    if bucket then
                        for j = 1, #bucket do
                            local id, lc = bucket[j], getLive(bucket[j])
                            if (not onlineOnly) or (not lc.isOffline) then
                                local profForCheck = filterProf or (m.profession ~= "" and m.profession or id.crafter.profession)
                                local isS, ent = getSpot(id.name, profForCheck)
                                local isP, pEnt = false, nil
                                if NS.GetPreferredEntry then isP, pEnt = NS.GetPreferredEntry(id.name, { m.name, profForCheck, "*" }, now) end
                                local pPct, pL, pT, pP, pSp = computeCrafterProfProgress(id.name, profForCheck, crafterProfCounts, profTotals, profSpecTotals, crafterProfSpecs)
                                local stk = (not lc.isOffline and type(NS.GetCrafterStockForRecipe) == "function") and NS.GetCrafterStockForRecipe(id.crafter, m.name, now) or nil
                                local row = buildCrafterRow(id, lc.status, lc.rank, lc.sameZone, lc.dist, lc.loc, isS, ent, isP, pEnt, pPct, pL, pT, pP, pSp, stk)
                                allCrafters[#allCrafters + 1] = row
                                if row.isOnline then
                                    onCnt = onCnt + 1
                                    if isS then hasOnSpot = true end
                                    if isP then hasOnPref = true end
                                    if (row.stockQty or 0) > 0 then onStockTot = onStockTot + row.stockQty; onStockCrafters = onStockCrafters + 1 end
                                elseif row.isTrade then trCnt = trCnt + 1 end
                                if mPl and (id.nameLower:find(q, 1, true) or id.displayLower:find(q, 1, true)) then
                                    local prevMp = matchedPlayersMap[row.name]
                                    if not prevMp or (row.profProgressPct or 0) > (prevMp.profProgressPct or 0) then matchedPlayersMap[row.name] = row end
                                end
                            end
                        end
                        if #allCrafters > 1 then sortCrafterRows(allCrafters, sortMode) end
                    end
                    if (not stockOnly) or onStockTot > 0 then
                        results[#results + 1] = {
                            name = m.name, profession = m.profession, spec = m.spec, specName = m.specName, link = m.link, spellID = m.spellID, itemID = m.itemID,
                            minSkill = m.minSkill, reqLevel = m.reqLevel, effectiveLevel = m.effectiveLevel, quality = m.quality,
                            isCatalog = m.isCatalog, reagents = m.reagents,
                            reagentsSummary = NS.FormatReagentsSummary(m.reagents, chkMat and q or ""),
                            matchedMaterial = matchedMat, matchReasons = { recipe = mRec, material = mMat, player = mPl },
                            hasOnlineSpotlight = hasOnSpot, hasOnlinePreferred = hasOnPref, onlineCount = onCnt, tradeCount = trCnt,
                            onlineStockTotal = onStockTot, onlineStockCrafters = onStockCrafters,
                            totalCount = #allCrafters, crafters = allCrafters, addedAt = m.addedAt,
                        }
                    end
                end
            end
        end
    end

    table.sort(results, function(a, b)
        if sortMode == "alpha" then return a.name < b.name end
        if a.hasOnlineSpotlight ~= b.hasOnlineSpotlight then return a.hasOnlineSpotlight end
        if a.hasOnlinePreferred ~= b.hasOnlinePreferred then return a.hasOnlinePreferred end
        if a.onlineCount ~= b.onlineCount then return a.onlineCount > b.onlineCount end
        if a.tradeCount ~= b.tradeCount then return a.tradeCount > b.tradeCount end
        if a.totalCount ~= b.totalCount then return a.totalCount > b.totalCount end
        local as, bs = tonumber(a.minSkill) or 1, tonumber(b.minSkill) or 1
        if as ~= bs then return as < bs end
        return a.name < b.name
    end)
    local matchedPlayers = {}
    for _, c in pairs(matchedPlayersMap) do matchedPlayers[#matchedPlayers + 1] = c end
    table.sort(matchedPlayers, function(a, b)
        if a.isOffline ~= b.isOffline then return not a.isOffline end
        if not a.isOffline then
            if a.sameZone ~= b.sameZone then return a.sameZone end
            if a.distance ~= b.distance then return a.distance < b.distance end
        end
        local ap, bp = a.profProgressPct or 0, b.profProgressPct or 0
        if math.abs(ap - bp) > 0.0001 then return ap > bp end
        local al, bl = a.profLearnedCount or 0, b.profLearnedCount or 0
        if al ~= bl then return al > bl end
        return a.name < b.name
    end)
    return { recipes = results, matchedPlayers = matchedPlayers, totalRecipes = #results, scope = scope, minLevel = minLvl, maxLevel = maxLvl }
end

-- Top-Header "My Profs" Compact Icon Pills (Ranked Professions Only + Mouseover + My Progress Modal)
local function createMyProfPillButton(parent, slotIndex)
    local btn = makeBox(parent, 26, 22, THEME.btnPillBg, THEME.btnPillBorder, "Button")
    btn._slotIndex, btn._hovered, btn._labelText, btn._profRank, btn._profMaxRank = slotIndex, false, "", 0, 0
    btn._profLearned, btn._profTotal, btn._profPct = 0, 0, 0
    if type(parent.GetFrameLevel) == "function" then pcall(call, btn, "SetFrameLevel", (tonumber(parent:GetFrameLevel()) or 1) + 4) end
    pcall(call, btn, "RegisterForClicks", "LeftButtonUp", "RightButtonUp")
    btn.icon = makeIcon(btn, 15, nil, false, "CENTER", btn, "CENTER", 0, 0)
    btn.label = addText(btn, "GameFontHighlightSmall", "", "CENTER")
    btn.label:Hide()
    U.attachLabelHelpers(btn)
    function btn:SetIcon(p, crop)
        if self.icon then
            call(self.icon, "SetTexture", p)
            if crop then call(self.icon, "SetTexCoord", 0.08, 0.92, 0.08, 0.92)
            else call(self.icon, "SetTexCoord", 0, 1, 0, 1) end
        end
        self._iconTexture = p
    end
    btn:SetScript("OnClick", function(self, mb)
        if not self._profName then return end
        if mb == "RightButton" then
            if self._skillLineID and type(C_TradeSkillUI) == "table" and type(C_TradeSkillUI.OpenTradeSkill) == "function" then
                pcall(C_TradeSkillUI.OpenTradeSkill, self._skillLineID)
            end
            return
        end
        if type(NS.ToggleMyProgressPanel) == "function" then
            if uiState.myProgressOpen and uiState.myProgressProf == self._profName then
                NS.ToggleMyProgressPanel(false)
            else
                NS.ToggleMyProgressPanel(true, self._profName)
            end
        end
    end)
    btn:SetScript("OnEnter", function(self)
        self._hovered = true
        updateBackdropColors(self, THEME.btnPillHoverBg, THEME.goldBorder)
        if self._profName and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            local pIcon = (NS.GetProfessionLucideIcon and NS.FormatLucideInlineIcon and NS.FormatLucideInlineIcon(NS.GetProfessionLucideIcon(self._profName), 14) .. " ") or ""
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            local rankStr = (self._profRank and self._profRank > 0)
                and ((self._profMaxRank and self._profMaxRank > 0) and string.format(" (%d / %d)", self._profRank, self._profMaxRank) or string.format(" (%d)", self._profRank))
                or ""
            GameTooltip:AddLine(pIcon .. "|cffffd100" .. tostring(self._profName) .. "|r|cff94a3b8" .. rankStr .. "|r")
            if self._profSpecName then
                local spIcon = (self._profSpec and NS.GetSpecializationLucideIcon and NS.FormatLucideInlineIcon and NS.FormatLucideInlineIcon(NS.GetSpecializationLucideIcon(self._profSpec), 13) .. " ") or ""
                GameTooltip:AddLine(spIcon .. "|cfff59e0b" .. tostring(self._profSpecName) .. "|r")
            end
            if (tonumber(self._profTotal) or 0) > 0 then
                local miss = math.max(0, (tonumber(self._profTotal) or 0) - (tonumber(self._profLearned) or 0))
                GameTooltip:AddLine(string.format("Progress: %d / %d (%.1f%%)  |  %d missing", tonumber(self._profLearned) or 0, tonumber(self._profTotal) or 0, tonumber(self._profPct) or 0, miss), 0.49, 0.83, 0.99)
            end
            GameTooltip:AddLine("Click to view progress & how to get missing recipes", 0.45, 0.85, 0.60)
            GameTooltip:AddLine("Right-click to open in-game profession window", 0.65, 0.75, 0.85)
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", function(self)
        self._hovered = false
        local isAct = (uiState.myProgressOpen == true and uiState.myProgressProf == self._profName)
        updateBackdropColors(self, isAct and THEME.rowSelectedBg or THEME.btnPillBg, isAct and THEME.goldBorder or THEME.btnPillBorder)
        hideTooltip()
    end)
    btn:Hide(); return btn
end

function NS.IsMyProfRefreshPending() return pendingMyProfRefresh == true end

function NS.RefreshMyProfessionButtons()
    if not mainFrame or not mainFrame.headerBar then return false, "no_frame" end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        pendingMyProfRefresh, uiState.pendingMyProfRefresh = true, true; return false, "combat_lockdown"
    end
    pendingMyProfRefresh, uiState.pendingMyProfRefresh = false, false
    NS._lastMyProfError = nil

    -- Strictly show only ranked crafting professions (rank > 0)
    local profs = (type(NS.GetPlayerRankedProfessions) == "function" and NS.GetPlayerRankedProfessions()) or {}
    local count = math.min(#profs, MAX_MY_PROF_SLOTS)
    mainFrame.myProfButtons = type(mainFrame.myProfButtons) == "table" and mainFrame.myProfButtons or {}
    local container = mainFrame.myProfsContainer or mainFrame.headerBar
    if mainFrame.myProfsContainer then
        call(mainFrame.myProfsContainer, "Show")
        if type(mainFrame.headerBar.GetFrameLevel) == "function" then
            pcall(call, mainFrame.myProfsContainer, "SetFrameLevel", (tonumber(mainFrame.headerBar:GetFrameLevel()) or 1) + 2)
        end
    end
    for s = 1, MAX_MY_PROF_SLOTS do
        if not mainFrame.myProfButtons[s] then mainFrame.myProfButtons[s] = createMyProfPillButton(container, s) end
    end
    local function clearSlot(b)
        if not b then return end
        b._profName, b._profRank, b._profMaxRank, b._skillLineID = nil, 0, 0, nil
        b._profLearned, b._profTotal, b._profPct = 0, 0, 0
        b:Hide()
    end
    if count == 0 then for s = 1, MAX_MY_PROF_SLOTS do clearSlot(mainFrame.myProfButtons[s]) end; call(mainFrame.myProfEmptyText, "Show"); return true, profs end
    call(mainFrame.myProfEmptyText, "Hide")

    local myProgByProf = {}
    local meKey = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    local myProg = meKey and NS.GetCharacterRecipeProgress and NS.GetCharacterRecipeProgress(meKey) or nil
    if myProg and type(myProg.professions) == "table" then
        for i = 1, #myProg.professions do myProgByProf[myProg.professions[i].profession] = myProg.professions[i] end
    end
    local shard = NS.GetActiveShard and NS.GetActiveShard() or { crafters = {}, recipes = {} }
    local _, _, _, profTotals, _, profSpecTotals = getSearchIndex(shard)

    local gap = 5
    for s = 1, MAX_MY_PROF_SLOTS do
        local btn = mainFrame.myProfButtons[s]
        if s <= count then
            local p = profs[s]; local r, mr = tonumber(p.rank) or 0, tonumber(p.maxRank) or 0
            local mp = myProgByProf[p.name]
            local sp = (mp and mp.spec) or (meKey and NS.GetCharacterProfessionSpec and NS.GetCharacterProfessionSpec(meKey, p.name)) or nil
            local spMeta = sp and NS.SPECIALIZATION_META and NS.SPECIALIZATION_META[sp] or nil
            local learned = mp and (tonumber(mp.learned) or 0) or 0
            local total = (mp and (tonumber(mp.total) or 0)) or getCraftableTotalForSpec(profSpecTotals, profTotals, p.name, sp)
            local pct = total > 0 and ((learned / total) * 100) or 0
            btn._profName, btn._profRank, btn._profMaxRank, btn._skillLineID = p.name, r, mr, p.skillLineID
            btn._profSpec, btn._profSpecName = sp, spMeta and spMeta.name or nil
            btn._profLearned, btn._profTotal, btn._profPct = learned, total, pct
            local lucidePath = NS.GetProfessionLucideIcon and NS.GetProfessionLucideIcon(p.name) or nil
            if lucidePath then btn:SetIcon(lucidePath, false) else btn:SetIcon(PROFESSION_ICONS[p.name] or PROFESSION_ICONS.All, true) end
            btn:SetSize(26, 22)
            if type(mainFrame.headerBar.GetFrameLevel) == "function" then pcall(call, btn, "SetFrameLevel", (tonumber(mainFrame.headerBar:GetFrameLevel()) or 1) + 4) end
            call(btn, "ClearAllPoints")
            if s == 1 then
                btn:SetPoint("LEFT", mainFrame.myProfsContainer or mainFrame.headerBar, "LEFT", mainFrame.myProfsContainer and 0 or 264, 0)
            else
                btn:SetPoint("LEFT", mainFrame.myProfButtons[s - 1], "RIGHT", gap, 0)
            end
            local isAct = (uiState.myProgressOpen == true and uiState.myProgressProf == p.name)
            updateBackdropColors(btn, btn._hovered and THEME.btnPillHoverBg or (isAct and THEME.rowSelectedBg or THEME.btnPillBg),
                (btn._hovered or isAct) and THEME.goldBorder or THEME.btnPillBorder)
            btn:Show()
        else clearSlot(btn) end
    end
    return true, profs
end

-- Virtual-Scrolled Recipe & Crafter Rows + Columns Refresh
local function updateRecipeRowVisual(row)
    if not row then return end
    local bg = row._isSelected and THEME.rowSelectedBg or (row._hovered and THEME.rowHoverBg or (((row._rowIndex or 1) % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg))
    updateBackdropColors(row, bg, row._isSelected and THEME.goldBorder or (row._hovered and THEME.cardBorder or THEME.btnGhostBorder))
    call(row.accentBar, row._isSelected and "Show" or "Hide")
end

local function tryShiftLink(getLinkFn, entry)
    if entry and type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and type(getLinkFn) == "function" and type(NS.InsertLinkIntoChat) == "function" then
        NS.InsertLinkIntoChat(getLinkFn(entry)); return true
    end
    return false
end
local function searchCrafter(displayName, clearProf)
    if clearProf then uiState.selectedProfession = nil end
    uiState.searchScope, uiState.query = "all", displayName
    call(mainFrame and mainFrame.searchBox, "SetText", displayName); NS.RefreshDirectory()
end
local function searchServiceProvider(displayName, clearCat)
    if clearCat then uiState.selectedServiceCategory = nil end
    uiState.serviceQuery = displayName
    call(mainFrame and mainFrame.serviceSearchBox, "SetText", displayName); NS.RefreshDirectory()
end

local function createRecipeRow(parent, idx)
    local row = place(makeBox(parent, 452, 36, (idx % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder, "Button"), "TOPLEFT", parent, "TOPLEFT", 0, -((idx - 1) * 38))
    row._rowIndex, row._hovered, row._isSelected = idx, false, false
    row.accentBar = createColorBar(row, "OVERLAY", THEME.goldBar)
    if row.accentBar then row.accentBar:SetSize(3, 36); place(row.accentBar, "TOPLEFT", row, "TOPLEFT", 0, 0, "BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0):Hide() end
    row.countText = place(addText(row, "GameFontHighlightSmall", "", "RIGHT", true), "TOPRIGHT", row, "TOPRIGHT", -8, -4); row.countText:SetSize(54, 14)
    row.titleText = place(addText(row, "GameFontNormalSmall", "", "LEFT", true), "TOPLEFT", row, "TOPLEFT", 10, -4, "TOPRIGHT", row, "TOPRIGHT", -66, -4); row.titleText:SetHeight(14)
    row.subText = place(addText(row, "GameFontHighlightSmall", "", "LEFT", true), "BOTTOMLEFT", row, "BOTTOMLEFT", 10, 4, "BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 4); row.subText:SetHeight(13)
    row:SetScript("OnEnter", function(self) self._hovered = true; updateRecipeRowVisual(self); if self._recipeEntry and type(NS.ShowRecipeTooltip) == "function" then NS.ShowRecipeTooltip(self, self._recipeEntry) end end)
    row:SetScript("OnLeave", function(self) self._hovered = false; updateRecipeRowVisual(self); hideTooltip() end)
    row:SetScript("OnClick", function(self)
        local e = self._recipeEntry or self.recipeData
        if e and not tryShiftLink(NS.GetRecipeHyperlink, e) then NS.SelectRecipe(e.name) end
    end)
    return row
end

local function createCrafterRow(parent, idx)
    local row = place(makeBox(parent, 452, 22, (idx % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder, "Button"), "TOPLEFT", parent, "TOPLEFT", 0, -((idx - 1) * 23))
    row._rowIndex, row._hovered = idx, false; call(row, "RegisterForClicks", "LeftButtonUp", "RightButtonUp")
    call(row, "EnableMouseWheel", true)
    row:SetScript("OnMouseWheel", function(_, d) NS.ScrollCrafters(-(d or 0)) end)
    row.statusDot = createColorBar(row, "OVERLAY", THEME.statusOffline)
    if row.statusDot then row.statusDot:SetSize(8, 8); row.statusDot:SetPoint("LEFT", row, "LEFT", 8, 0) end
    row.infoText = place(addText(row, "GameFontHighlightSmall", "", "LEFT", true), "LEFT", row, "LEFT", 22, 0, "RIGHT", row, "RIGHT", -82, 0); row.infoText:SetHeight(14)
    row.whisperBtn = place(makeBtn(row, 72, 18, "pill", "Whisper"), "RIGHT", row, "RIGHT", -6, 0)
    row:SetScript("OnClick", function(self, mb)
        local e = self.entryData
        if e and mb == "RightButton" and e.canWhisper and not e.isOffline then
            if (tonumber(e.stockQty) or 0) > 0 then
                NS.PrefillWhisper(e.name, self.recipeName, { fromStock = true, stockPrice = e.stockPrice })
            else
                NS.PrefillWhisper(e.name, self.recipeName)
            end
        end
    end)
    row:SetScript("OnEnter", function(self)
        self._hovered = true; local e = self.entryData
        if e and not e.isOffline then updateBackdropColors(self, THEME.rowHoverBg, THEME.cardBorder) end
        if e and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); local dn = e.displayName or e.name or ""
            if e.isOnline then
                GameTooltip:AddLine("|cffffffff" .. dn .. " (Online)|r")
                if e.isPreferred then
                    local star = (type(NS.FormatRecommendedStar) == "function" and (NS.FormatRecommendedStar(13) .. " ")) or ""
                    local noteSuffix = (type(e.preferredNote) == "string" and e.preferredNote ~= "") and (" - " .. e.preferredNote) or ""
                    GameTooltip:AddLine(star .. "|cfff5c43dRecommended (#" .. tostring(e.preferredRank or 1) .. ")|r" .. noteSuffix)
                end
                if (tonumber(e.profTotalCount) or 0) > 0 and (tonumber(e.profLearnedCount) or 0) > 0 then
                    local pLbl = tostring(e.progressProfession ~= "" and e.progressProfession or "Profession")
                    if e.progressSpecName then pLbl = pLbl .. " (" .. tostring(e.progressSpecName) .. ")" end
                    GameTooltip:AddLine(string.format("%s Progress: %d / %d (%.1f%%)", pLbl, e.profLearnedCount, e.profTotalCount, e.profProgressPct or 0), 0.49, 0.83, 0.99)
                end
                if (tonumber(e.stockQty) or 0) > 0 then
                    local pr = (type(e.stockPrice) == "string" and e.stockPrice ~= "") and (" (" .. e.stockPrice .. " each)") or ""
                    GameTooltip:AddLine(string.format("Mats On-Hand (Crafter Stock): %d ready%s", tonumber(e.stockQty), pr), 0.13, 0.77, 0.37)
                end
                if e.locationText and e.locationText ~= "" then GameTooltip:AddLine(e.locationText, 0.65, 0.75, 0.85) end
                GameTooltip:AddLine("Right-click to whisper", 0.10, 0.85, 0.42)
            elseif e.isTrade then
                GameTooltip:AddLine("|cffffd27f" .. dn .. " (Seen in Trade)|r")
                if e.isPreferred then
                    local star = (type(NS.FormatRecommendedStar) == "function" and (NS.FormatRecommendedStar(13) .. " ")) or ""
                    local noteSuffix = (type(e.preferredNote) == "string" and e.preferredNote ~= "") and (" - " .. e.preferredNote) or ""
                    GameTooltip:AddLine(star .. "|cfff5c43dRecommended (#" .. tostring(e.preferredRank or 1) .. ")|r" .. noteSuffix)
                end
                GameTooltip:AddLine("Right-click to whisper", 0.95, 0.68, 0.14)
            elseif e.isTradeOffline or (type(e.crafter) == "table" and e.crafter.source == "trade") then
                GameTooltip:AddLine("|cff777777" .. dn .. " (Offline (Trade))|r"); GameTooltip:AddLine("Previously seen in Trade chat (local directory)", 0.50, 0.55, 0.62)
            else GameTooltip:AddLine("|cff777777" .. dn .. " (Offline)|r"); GameTooltip:AddLine("Crafter is currently offline", 0.50, 0.55, 0.62) end
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        self._hovered = false; updateBackdropColors(self, ((self._rowIndex or 1) % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder); hideTooltip()
    end)
    return row
end

local function clampOff(cur, total, vis) return math.max(0, math.min(cur or 0, math.max(0, total - vis))) end
local function getEffRecipeVis() return math.max(1, math.min(RECIPE_VISIBLE_ROWS, uiState.recipeVisibleRows or RECIPE_VISIBLE_ROWS)) end
local function getEffCrafterVis() return math.max(1, math.min(CRAFTER_VISIBLE_ROWS, uiState.crafterVisibleRows or CRAFTER_VISIBLE_ROWS)) end

local function getServiceCategoryItems()
    local icons = NS.SERVICE_ICONS or {}
    local list = { { key = nil, label = "All Services", icon = icons.All } }
    for i = 1, #(NS.SERVICE_CATEGORIES or {}) do
        local cat = NS.SERVICE_CATEGORIES[i]
        list[#list + 1] = { key = cat, label = cat, icon = icons[cat] or icons.All }
    end
    return list
end

local function createServiceCatRow(parent, idx)
    local btn = place(makeBtn(parent, 158, 28, "nav", ""), "TOPLEFT", parent, "TOPLEFT", 2, -((idx - 1) * 30))
    btn._rowIndex = idx
    btn:SetScript("OnClick", function(self) NS.SelectServiceCategory(self._serviceCatKey) end)
    return btn
end

function NS.GetServiceCategoryScrollState()
    local total = #getServiceCategoryItems()
    local off = clampOff(uiState.serviceCatScrollOffset, total, SERVICE_CAT_VISIBLE_ROWS)
    return { offset = off, visibleRows = SERVICE_CAT_VISIBLE_ROWS, total = total, maxOffset = math.max(0, total - SERVICE_CAT_VISIBLE_ROWS), poolSize = #serviceCatRows }
end

function NS.RenderServiceCategories()
    if not mainFrame or not mainFrame.serviceCatContent then return NS.GetServiceCategoryScrollState() end
    local items = getServiceCategoryItems()
    local total = #items
    local off = clampOff(uiState.serviceCatScrollOffset, total, SERVICE_CAT_VISIBLE_ROWS)
    uiState.serviceCatScrollOffset = off
    local rowW = (call(mainFrame.serviceCatScrollbar, "UpdateState", total, SERVICE_CAT_VISIBLE_ROWS, off) == true) and 158 or 166
    local visCnt = math.max(0, math.min(SERVICE_CAT_VISIBLE_ROWS, total - off))
    mainFrame.serviceCategoryButtons = {}
    for s = 1, SERVICE_CAT_VISIBLE_ROWS do
        local btn = serviceCatRows[s]
        if s <= visCnt then
            local it = items[off + s]
            if not btn then btn = createServiceCatRow(mainFrame.serviceCatContent, s); serviceCatRows[s] = btn end
            btn:SetWidth(rowW)
            btn._serviceCatKey = it.key
            local active = (uiState.selectedServiceCategory == it.key)
            btn:SetIcon(it.icon)
            btn:SetActive(active)
            btn:SetText((active and "|cffffd100" or "|cffcbd5e1") .. it.label .. "|r")
            btn:Show()
            mainFrame.serviceCategoryButtons[it.key or "All"] = btn
        elseif btn then
            btn._serviceCatKey = nil; btn:Hide()
        end
    end
    mainFrame.serviceCatRows = serviceCatRows
    return NS.GetServiceCategoryScrollState()
end

function NS.ScrollServiceCategories(delta)
    local total = #getServiceCategoryItems()
    uiState.serviceCatScrollOffset = clampOff((uiState.serviceCatScrollOffset or 0) + (tonumber(delta) or 0), total, SERVICE_CAT_VISIBLE_ROWS)
    NS.RenderServiceCategories()
    return uiState.serviceCatScrollOffset
end

local function createServiceRow(parent, idx)
    local row = place(makeBox(parent, 452, 42, (idx % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder, "Button"), "TOPLEFT", parent, "TOPLEFT", 0, -((idx - 1) * 43))
    row._rowIndex, row._hovered = idx, false
    call(row, "RegisterForClicks", "LeftButtonUp", "RightButtonUp")
    row.statusDot = createColorBar(row, "OVERLAY", THEME.statusOffline)
    if row.statusDot then row.statusDot:SetSize(8, 8); row.statusDot:SetPoint("LEFT", row, "LEFT", 8, 0) end
    row.feeText = place(addText(row, "GameFontHighlightSmall", "", "RIGHT", true), "TOPRIGHT", row, "TOPRIGHT", -8, -5); row.feeText:SetSize(84, 14)
    row.providerText = place(addText(row, "GameFontNormalSmall", "", "LEFT", true), "TOPLEFT", row, "TOPLEFT", 22, -5, "TOPRIGHT", row, "TOPRIGHT", -96, -5); row.providerText:SetHeight(14)
    row.locText = place(addText(row, "GameFontHighlightSmall", "", "RIGHT", true), "BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 5); row.locText:SetSize(124, 13)
    row.titleText = place(addText(row, "GameFontHighlightSmall", "", "LEFT", true), "BOTTOMLEFT", row, "BOTTOMLEFT", 22, 5, "BOTTOMRIGHT", row, "BOTTOMRIGHT", -136, 5); row.titleText:SetHeight(14)
    row:SetScript("OnClick", function(self, mb)
        local e = self.entryData
        if e and mb == "RightButton" and e.canWhisper and not e.isOffline and type(NS.PrefillServiceWhisper) == "function" then
            NS.PrefillServiceWhisper(e.provider, e.title)
        end
    end)
    row:SetScript("OnEnter", function(self)
        self._hovered = true
        local e = self.entryData
        if e and not e.isOffline then updateBackdropColors(self, THEME.rowHoverBg, THEME.cardBorder) end
        if e and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local dn = e.displayName or e.provider or ""
            GameTooltip:AddLine((e.isOnline and "|cffffffff" or "|cff777777") .. dn .. (e.isOnline and " (Online)|r" or " (Offline)|r"))
            if e.isPreferred and not e.isOffline then
                local star = (type(NS.FormatRecommendedStar) == "function" and (NS.FormatRecommendedStar(13) .. " ")) or ""
                local noteSuffix = (type(e.preferredNote) == "string" and e.preferredNote ~= "") and (" - " .. e.preferredNote) or ""
                GameTooltip:AddLine(star .. "|cfff5c43dRecommended (#" .. tostring(e.preferredRank or 1) .. ")|r" .. noteSuffix)
            end
            GameTooltip:AddLine("Service: " .. tostring(e.title or ""), 1.0, 0.85, 0.25)
            GameTooltip:AddLine("Category: " .. tostring(e.category or "") .. ((e.role and e.role ~= "All") and ("  |  Role: " .. e.role) or ""), 0.70, 0.82, 0.95)
            if e.fee and e.fee ~= "" then GameTooltip:AddLine("Fee: " .. e.fee, 0.96, 0.82, 0.24) end
            if e.note and e.note ~= "" then GameTooltip:AddLine("Note: " .. e.note, 0.82, 0.86, 0.92) end
            if e.locationText and e.locationText ~= "" then GameTooltip:AddLine("Location: " .. e.locationText, 0.65, 0.75, 0.85) end
            if e.isOnline then GameTooltip:AddLine("Right-click to whisper", 0.10, 0.85, 0.42)
            else GameTooltip:AddLine("Provider is currently offline", 0.50, 0.55, 0.62) end
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        self._hovered = false
        updateBackdropColors(self, ((self._rowIndex or 1) % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder)
        hideTooltip()
    end)
    return row
end

function NS.GetServiceScrollState()
    local total = #((uiState.lastServiceQueryResult and uiState.lastServiceQueryResult.services) or {})
    local off = clampOff(uiState.serviceScrollOffset, total, SERVICE_VISIBLE_ROWS)
    return { offset = off, serviceScrollOffset = off, visibleRows = SERVICE_VISIBLE_ROWS, total = total, maxOffset = math.max(0, total - SERVICE_VISIBLE_ROWS), poolSize = #serviceRows }
end

function NS.RenderServiceList()
    if not mainFrame or not mainFrame.serviceContent then return NS.GetServiceScrollState() end
    local list = (uiState.lastServiceQueryResult and uiState.lastServiceQueryResult.services) or {}
    local onlineCnt = (uiState.lastServiceQueryResult and uiState.lastServiceQueryResult.onlineCount) or 0
    local total = #list
    local off = clampOff(uiState.serviceScrollOffset, total, SERVICE_VISIBLE_ROWS)
    uiState.serviceScrollOffset = off
    local fV, lV = total > 0 and (off + 1) or 0, total > 0 and math.min(total, off + SERVICE_VISIBLE_ROWS) or 0
    local catTitle = uiState.selectedServiceCategory or "All Services"
    call(mainFrame.serviceHeaderLabel, "SetText", total > 0 and string.format("|cff94a3b8%s (%d-%d of %d)|r", catTitle, fV, lV, total) or ("|cff94a3b8" .. catTitle .. " (0)|r"))
    call(mainFrame.serviceCountLabel, "SetText", string.format("%s%d online|r |cff64748b/ %d total|r", onlineCnt > 0 and "|cff22c55e" or "|cff64748b", onlineCnt, total))

    local rowW = (call(mainFrame.serviceScrollbar, "UpdateState", total, SERVICE_VISIBLE_ROWS, off) == true) and 440 or 452
    call(mainFrame.serviceEmptyText, total == 0 and "Show" or "Hide")
    local roleColors = NS.SERVICE_ROLE_COLORS or { Tank = "38bdf8", Healer = "22c55e", DPS = "f59e0b" }
    local visCnt = math.max(0, math.min(SERVICE_VISIBLE_ROWS, total - off))
    for s = 1, SERVICE_VISIBLE_ROWS do
        local row = serviceRows[s]
        if s <= visCnt then
            local e = list[off + s]
            if not row then row = createServiceRow(mainFrame.serviceContent, s); serviceRows[s] = row end
            row:SetWidth(rowW)
            setTextureColor(row.statusDot, e.isOnline and THEME.statusOnline or THEME.statusOffline)
            local star = e.isSpotlight and ((U.ICON_STAR or "*") .. " ") or ""
            local roleTag = (e.role and e.role ~= "All") and (" |cff" .. (roleColors[e.role] or "94a3b8") .. "[" .. e.role .. "]|r") or ""
            local catIconPath = NS.SERVICE_ICONS and NS.SERVICE_ICONS[e.category] or nil
            local catIcon = (catIconPath and NS.FormatLucideInlineIcon) and (NS.FormatLucideInlineIcon(catIconPath, 13) .. " ") or ""
            local catTag = " " .. catIcon .. "|cff7dd3fc" .. tostring(e.category or "") .. "|r"
            if e.isOffline then
                row.providerText:SetText(star .. "|cff777777" .. tostring(e.displayName or "") .. ((e.role and e.role ~= "All") and (" [" .. e.role .. "]") or "") .. "  " .. tostring(e.category or "") .. "|r")
                row.feeText:SetText(e.fee ~= "" and ("|cff64748b" .. e.fee .. "|r") or "")
                row.titleText:SetText("|cff777777" .. tostring(e.title or "") .. (e.note ~= "" and (" - " .. e.note) or "") .. "|r")
                row.locText:SetText("|cff64748bOffline|r")
            else
                local prefStar = (e.isPreferred and type(NS.FormatRecommendedStar) == "function") and (" " .. NS.FormatRecommendedStar(13)) or ""
                row.providerText:SetText(star .. "|cffffffff" .. tostring(e.displayName or "") .. "|r" .. prefStar .. roleTag .. catTag)
                row.feeText:SetText(e.fee ~= "" and ("|cffffd100" .. e.fee .. "|r") or "|cff64748bTip/Ask|r")
                row.titleText:SetText("|cffe2e8f0" .. tostring(e.title or "") .. "|r" .. (e.note ~= "" and (" |cff94a3b8- " .. e.note .. "|r") or ""))
                row.locText:SetText("|cff94a3b8" .. tostring(e.locationText or "Online") .. "|r")
            end
            row.entryData = e
            row:Show()
        elseif row then
            row.entryData = nil; row:Hide()
        end
    end
    mainFrame.serviceRows = serviceRows
    return NS.GetServiceScrollState()
end

function NS.ScrollServices(delta)
    local total = #((uiState.lastServiceQueryResult and uiState.lastServiceQueryResult.services) or {})
    uiState.serviceScrollOffset = clampOff((uiState.serviceScrollOffset or 0) + (tonumber(delta) or 0), total, SERVICE_VISIBLE_ROWS)
    NS.RenderServiceList()
    return uiState.serviceScrollOffset
end

local function getProviderServiceListings(targetNorm)
    local out = {}
    if not targetNorm or targetNorm == "" then return out end
    local shard = NS.GetActiveShard and NS.GetActiveShard() or nil
    local rec = shard and shard.services and shard.services[targetNorm] or nil
    local tbl = type(rec) == "table" and (type(rec.items) == "table" and rec.items or rec.entries) or nil
    if type(tbl) == "table" then
        for _, e in pairs(tbl) do
            if type(e) == "table" and type(e.title) == "string" and e.title ~= "" then
                out[#out + 1] = e
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.category or "") ~= (b.category or "") then return (a.category or "") < (b.category or "") end
        return (a.title or "") < (b.title or "")
    end)
    return out
end

local function syncSpotlightProfLinkBtn(btn, targetNorm, displayName, rawProf, isSvc)
    if not btn then return end
    local isServiceSpot = (isSvc == true) or (type(rawProf) == "string" and NS.IsKnownServiceCategory and NS.IsKnownServiceCategory(rawProf))
    if isServiceSpot then
        local normCat = (type(rawProf) == "string" and rawProf ~= "" and NS.NormalizeServiceCategory and NS.NormalizeServiceCategory(rawProf)) or nil
        local sIconPath = (normCat and NS.SERVICE_ICONS and NS.SERVICE_ICONS[normCat]) or (NS.SERVICE_ICONS and NS.SERVICE_ICONS.All) or NS.ICON_TEXTURE
        local listings = getProviderServiceListings(targetNorm)
        btn._targetNorm, btn._targetDisplay, btn._profName, btn._serviceCat = targetNorm, displayName, nil, normCat
        btn._serviceListings, btn._hasLink, btn._isSelf, btn._isSvc = listings, (#listings > 0), false, true
        btn._profIconPath = sIconPath
        if btn.profIcon then call(btn.profIcon, "SetTexture", sIconPath) end
        if btn.urlIcon then call(btn.urlIcon, "SetTexture", NS.EXTERNAL_LINK_ICON) end
        call(btn, "SetAlpha", (#listings > 0) and 1.0 or 0.78)
        updateBackdropColors(btn, THEME.btnPillBg, (#listings > 0) and THEME.goldBorder or THEME.btnDefaultBorder)
        if btn.label then btn.label:SetText(btn._serviceText or "Listings") end
        btn:Show()
        return
    end
    local normProf = (type(rawProf) == "string" and rawProf ~= "" and NS.IsKnownProfession and NS.IsKnownProfession(rawProf))
        and ((NS.NormalizeProfession and NS.NormalizeProfession(rawProf)) or rawProf) or nil
    if not normProf and type(NS.GetCharacterRecipeProgress) == "function" and targetNorm then
        local prog = NS.GetCharacterRecipeProgress(targetNorm)
        if prog and type(prog.professions) == "table" and prog.professions[1] then normProf = prog.professions[1].profession end
    end
    local pIconPath = (normProf and NS.GetProfessionLucideIcon and NS.GetProfessionLucideIcon(normProf)) or (NS.ICON_TEXTURE)
    local hasLink = (normProf ~= nil and type(NS.GetCharacterProfessionLink) == "function" and NS.GetCharacterProfessionLink(targetNorm, normProf) ~= nil)
    local isSelf = (type(NS.GetLocalPlayerKey) == "function" and targetNorm == NS.GetLocalPlayerKey())
    btn._targetNorm, btn._targetDisplay, btn._profName, btn._serviceCat = targetNorm, displayName, normProf, nil
    btn._serviceListings, btn._hasLink, btn._isSelf, btn._isSvc = nil, hasLink, isSelf, false
    btn._profIconPath = pIconPath
    if btn.profIcon then call(btn.profIcon, "SetTexture", pIconPath) end
    if btn.urlIcon then call(btn.urlIcon, "SetTexture", NS.EXTERNAL_LINK_ICON) end
    call(btn, "SetAlpha", (hasLink or isSelf or normProf ~= nil) and 1.0 or 0.70)
    updateBackdropColors(btn, (hasLink or isSelf) and THEME.btnPillBg or THEME.insetBg, (hasLink or isSelf) and THEME.goldBorder or THEME.btnDefaultBorder)
    if btn.label then btn.label:SetText(btn._compactText or "Prof Link") end
    btn:Show()
end

local function createSpotlightProfLinkBtn(parent, w, h, compactText, serviceText)
    local btn = makeBox(parent, w, h, THEME.btnPillBg, THEME.goldBorder, "Button")
    btn._compactText = compactText or "Prof Link"
    btn._serviceText = serviceText or "Listings"
    call(btn, "RegisterForClicks", "LeftButtonUp")
    btn.profIcon = makeIcon(btn, 12, nil, false, "LEFT", btn, "LEFT", 5, 0)
    btn.urlIcon = makeIcon(btn, 10, NS.EXTERNAL_LINK_ICON, false, "RIGHT", btn, "RIGHT", -5, 0)
    btn.label = place(addText(btn, "GameFontHighlightSmall", btn._compactText, "CENTER", true), "LEFT", btn.profIcon, "RIGHT", 2, 0, "RIGHT", btn.urlIcon, "LEFT", -2, 0)
    btn:SetScript("OnClick", function(self)
        if not self._targetNorm then return end
        if self._isSvc then
            if uiState.activeMode ~= "services" and type(NS.SetActiveMode) == "function" then NS.SetActiveMode("services") end
            searchServiceProvider(self._targetDisplay or self._targetNorm, true)
            return
        end
        if self._profName and type(NS.OpenCharacterProfessionLink) == "function" then
            local ok = NS.OpenCharacterProfessionLink(self._targetNorm, self._profName)
            if ok then return end
        end
        searchCrafter(self._targetDisplay or self._targetNorm, true)
    end)
    btn:SetScript("OnEnter", function(self)
        updateBackdropColors(self, THEME.btnPillHoverBg, THEME.goldFocusBorder)
        if self._targetNorm and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            local pTag = (NS.FormatLucideInlineIcon and self._profIconPath and (NS.FormatLucideInlineIcon(self._profIconPath, 13) .. " ")) or ""
            local uTag = (NS.FormatExternalLinkIcon and (" " .. NS.FormatExternalLinkIcon(12))) or ""
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            if self._isSvc then
                local list = type(self._serviceListings) == "table" and self._serviceListings or {}
                GameTooltip:AddLine(pTag .. "|cffffd100" .. tostring(self._targetDisplay or self._targetNorm) .. " - Service Listings (" .. tostring(#list) .. ")|r" .. uTag)
                for i = 1, math.min(#list, 4) do
                    local it = list[i]
                    local feeStr = (type(it.fee) == "string" and it.fee ~= "") and (" (" .. it.fee .. ")") or ""
                    GameTooltip:AddLine("  - " .. tostring(it.title or "") .. feeStr, 0.85, 0.90, 0.96)
                end
                if #list > 4 then GameTooltip:AddLine("  + " .. tostring(#list - 4) .. " more listing(s)", 0.65, 0.75, 0.85) end
                GameTooltip:AddLine("Click to view their service listings", 0.45, 0.85, 0.60)
            else
                GameTooltip:AddLine(pTag .. "|cffffd100" .. tostring(self._targetDisplay or self._targetNorm) .. (self._profName and (" - " .. self._profName) or "") .. "|r" .. uTag)
                if self._hasLink then
                    GameTooltip:AddLine("Click to open in-game profession window", 0.45, 0.85, 0.60)
                    GameTooltip:AddLine("Shift-click to link profession in chat", 0.65, 0.75, 0.85)
                elseif self._isSelf and self._profName then
                    GameTooltip:AddLine("Click to open your profession window", 0.45, 0.85, 0.60)
                else
                    GameTooltip:AddLine("Profession link not synced yet - click to inspect in Yellow Pages", 0.75, 0.82, 0.90)
                end
            end
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", function(self)
        local hi = self._isSvc and (#(self._serviceListings or {}) > 0) or (self._hasLink or self._isSelf)
        updateBackdropColors(self, hi and THEME.btnPillBg or THEME.insetBg, hi and THEME.goldBorder or THEME.btnDefaultBorder)
        hideTooltip()
    end)
    btn:Hide()
    return btn
end

local function formatSpotlightCardFields(shard, spot, fallbackCat, isSvcMode)
    local provRec = shard and shard.services and shard.services[spot.norm] or nil
    local crRec = shard and shard.crafters and shard.crafters[spot.norm] or nil
    local rawLabel = (type(spot.profession) == "string" and spot.profession ~= "" and spot.profession) or (type(fallbackCat) == "string" and fallbackCat or "")
    local isSvcSpot = (isSvcMode == true) or (rawLabel ~= "" and NS.IsKnownServiceCategory and NS.IsKnownServiceCategory(rawLabel))
    local rec = isSvcSpot and (provRec or crRec) or (crRec or provRec)
    local st = NS.GetCrafterStatus(rec)
    local dn = (NS.FormatDisplayName and NS.FormatDisplayName(spot.norm)) or spot.player

    local playerLine = NS.FormatStatusIndicator(st, true) .. " |cfff1f5f9" .. dn .. "|r"
    local profOrSvcLine
    if isSvcSpot then
        local catLbl = (rawLabel ~= "" and NS.NormalizeServiceCategory and NS.NormalizeServiceCategory(rawLabel)) or rawLabel
        if catLbl == "" then catLbl = "Services" end
        profOrSvcLine = "|cff7dd3fc" .. catLbl .. "|r"
    else
        local profLbl = (rawLabel ~= "" and NS.IsKnownProfession and NS.IsKnownProfession(rawLabel))
            and ((NS.NormalizeProfession and NS.NormalizeProfession(rawLabel)) or rawLabel)
            or rawLabel
        local pctStr = ""
        if shard and spot.norm and profLbl ~= "" then
            local _, _, _, profTotals, crafterProfCounts, profSpecTotals, crafterProfSpecs = getSearchIndex(shard)
            local pPct, pL, pT = computeCrafterProfProgress(spot.norm, profLbl, crafterProfCounts, profTotals, profSpecTotals, crafterProfSpecs)
            if (tonumber(pT) or 0) > 0 and (tonumber(pL) or 0) > 0 then
                pctStr = string.format(" |cfff5c43d(%.1f%%)|r", pPct or 0)
            end
        end
        profOrSvcLine = "|cff7dd3fc" .. profLbl .. "|r" .. pctStr
    end

    local locLine
    local stockSummary = nil
    if st == "offline" then
        local isTrOff = (type(rec) == "table" and rec.source == "trade")
        locLine = isTrOff and "|cff64748bOffline (Trade)|r" or "|cff64748bOffline|r"
    else
        local pMap, pX, pY = 0, 0, 0
        if NS.GetPlayerLocation then pMap, pX, pY = NS.GetPlayerLocation() end
        local _, _, locTxt = NS.GetCrafterLocationInfo(rec, pMap, pX, pY)
        locLine = "|cff94a3b8" .. tostring((locTxt and locTxt ~= "") and locTxt or "Online") .. "|r"
        if not isSvcSpot and type(NS.GetCrafterStockSummary) == "function" then
            stockSummary = NS.GetCrafterStockSummary(rec or spot.norm, rawLabel)
            if stockSummary and (stockSummary.itemCount or 0) > 0 then
                locLine = locLine .. string.format(" |cff22c55e- On-Hand (%d)|r", stockSummary.totalQty)
            end
        end
    end
    return st, dn, isSvcSpot, playerLine, profOrSvcLine, locLine, stockSummary
end

local function showSpotlightStockTooltip(owner, dn, sum)
    if not sum or (sum.itemCount or 0) <= 0 then return end
    if type(GameTooltip) ~= "table" or type(GameTooltip.SetOwner) ~= "function" then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine("|cffffd100" .. tostring(dn or "Crafter") .. "|r |cff22c55e- Mats On-Hand|r")
    GameTooltip:AddLine(string.format("%d recipe(s) ready (%d total crafts)", sum.itemCount, sum.totalQty), 0.49, 0.83, 0.99)
    for i = 1, math.min(#(sum.items or {}), 5) do
        local it = sum.items[i]
        local pr = (type(it.price) == "string" and it.price ~= "") and (" - " .. it.price) or ""
        GameTooltip:AddLine(string.format("  - %s x%d%s", tostring(it.name), tonumber(it.qty) or 1, pr), 0.85, 0.92, 0.96)
    end
    if #(sum.items or {}) > 5 then
        GameTooltip:AddLine("  + " .. tostring(#sum.items - 5) .. " more stocked recipe(s)", 0.65, 0.75, 0.85)
    end
    GameTooltip:Show()
end

function NS.RefreshLeftColumn()
    if not mainFrame then return end
    local isSvc = (uiState.activeMode == "services")
    if isSvc then
        NS.RenderServiceCategories()
    else
        local function syncNav(btn, active, lbl) if btn then call(btn, "SetActive", active); btn:SetText((active and "|cffffd100" or "|cffcbd5e1") .. lbl .. "|r") end end
        syncNav(mainFrame.professionsHeaderBtn, uiState.selectedProfession == nil, "All Professions")
        for i = 1, #NS.PROFESSIONS do local p = NS.PROFESSIONS[i]; syncNav(mainFrame.professionButtons and mainFrame.professionButtons[p], uiState.selectedProfession == p, p) end
    end

    local card = mainFrame.profSpotlightCard; if not card then return end
    local activeCat = isSvc and uiState.selectedServiceCategory or uiState.selectedProfession
    local spot, hdr = nil, isSvc and "SERVICE SPOTLIGHT" or "PROFESSION SPOTLIGHT"
    if activeCat then
        hdr, spot = string.upper(activeCat) .. " SPOTLIGHT", NS.GetActiveProfessionSpotlight and NS.GetActiveProfessionSpotlight(activeCat)
    else
        local shard = NS.GetActiveShard and NS.GetActiveShard()
        if shard and type(shard.spotlights) == "table" then
            local catList = isSvc and (NS.SERVICE_CATEGORIES or {}) or (NS.PROFESSIONS or {})
            for i = 1, #catList do
                local s = NS.GetActiveProfessionSpotlight and NS.GetActiveProfessionSpotlight(catList[i])
                if s then spot, hdr = s, string.upper(catList[i]) .. " SPOTLIGHT"; break end
            end
            if not spot and not isSvc and NS.GetActiveMainSpotlights then
                local mains = NS.GetActiveMainSpotlights(); spot = mains[3] or mains[1]
                if spot then hdr = "FEATURED CRAFTER" end
            end
        end
    end
    card.titleText:SetText("|cffffd100" .. hdr .. "|r"); card.spotlightData = spot
    if spot then
        local shard = NS.GetActiveShard and NS.GetActiveShard()
        local st, dn, isSvcSpot, playerLine, profOrSvcLine, locLine, stockSummary = formatSpotlightCardFields(shard, spot, activeCat, isSvc)
        card.playerText:SetText(playerLine)
        card.profText:SetText(profOrSvcLine)
        card.noteText:SetText(locLine)
        card._stockSummary, card._spotDisplay = stockSummary, dn
        call(card.actionBtn, "SetActiveStyle", st ~= "offline"); setButtonEnabled(card.actionBtn, true)
        card.actionBtn:SetText(st ~= "offline" and "Whisper" or "Inspect")
        card.actionBtn:SetScript("OnClick", function()
            if st ~= "offline" then
                if isSvcSpot and type(NS.PrefillServiceWhisper) == "function" then NS.PrefillServiceWhisper(spot.norm, spot.profession)
                else NS.PrefillWhisper(spot.norm, spot.profession) end
            elseif isSvcSpot then searchServiceProvider(dn, false)
            else searchCrafter(dn, false) end
        end)
        syncSpotlightProfLinkBtn(card.profLinkBtn, spot.norm, dn, spot.profession or activeCat, isSvcSpot)
    else
        card.playerText:SetText("|cff64748bNo spotlight set|r")
        card.profText:SetText("|cff94a3b8" .. tostring(activeCat or (isSvc and "Select a service category" or "Select a profession")) .. "|r")
        card.noteText:SetText(""); call(card.actionBtn, "SetActiveStyle", false); card.actionBtn:SetText("|cff64748bWhisper|r")
        setButtonEnabled(card.actionBtn, false); card.actionBtn:SetScript("OnClick", nil)
        card._stockSummary, card._spotDisplay = nil, nil
        if card.profLinkBtn then card.profLinkBtn._targetNorm = nil; card.profLinkBtn:Hide() end
    end
end

function NS.RefreshRightColumn()
    if not mainFrame then return end
    local newRecs = NS.GetNewRecipesSpotlight and NS.GetNewRecipesSpotlight(4) or {}
    mainFrame.lastNewRecipes = newRecs
    for i = 1, 4 do
        local btn, it = mainFrame.newRecipeButtons and mainFrame.newRecipeButtons[i], newRecs[i]
        if btn then
            if it then
                local cat = NS.GetCatalogRecipe and NS.GetCatalogRecipe(it.name) or nil
                local spec = it.spec or (cat and cat.spec) or nil
                local tag = (it.profession and it.profession ~= "") and (" " .. ((NS.FormatProfessionIconBadge and NS.FormatProfessionIconBadge(it.profession, spec, 12)) or ("|cff7dd3fc[" .. it.profession .. "]|r"))) or ""
                btn:SetText("|cffffd100+|r |cfff1f5f9" .. it.name .. "|r" .. tag)
                btn.recipeName = it.name
                btn._recipeEntry = {
                    name = it.name, profession = it.profession, spec = spec,
                    spellID = cat and cat.spellID or nil, itemID = cat and cat.itemID or nil,
                    effectiveLevel = cat and cat.effectiveLevel or 1, quality = cat and cat.quality or 1,
                    reagents = cat and cat.reagents or nil,
                }
                btn:SetScript("OnClick", function() uiState.selectedProfession, uiState.query = nil, ""; call(mainFrame.searchBox, "SetText", ""); NS.SelectRecipe(it.name) end)
                btn:Show()
            else btn.recipeName, btn._recipeEntry = nil, nil; btn:SetText(""); btn:Hide() end
        end
    end

    local mains, shard, now = NS.GetActiveMainSpotlights and NS.GetActiveMainSpotlights() or {}, NS.GetActiveShard and NS.GetActiveShard(), nowTime()
    mainFrame.lastMainSpotlights = mains
    local blob = shard and shard.signedSpotBlob
    local pqcOn = type(blob) == "table" and blob.verifiedPQC == true and (tonumber(blob.expires) == 0 or (tonumber(blob.expires) or 0) > now)
    if mainFrame.newRecipesCard and mainFrame.newRecipesCard.pqcBadge then
        mainFrame.newRecipesCard.pqcBadge:SetText(pqcOn and "|cff22c55e[PQC]|r" or ""); call(mainFrame.newRecipesCard.pqcBadge, pqcOn and "Show" or "Hide")
    end
    call(mainFrame.adminPqcStatusText, "SetText", pqcOn and ("|cff22c55ePQC Verified (LMS v" .. tostring(blob.version) .. ")|r") or "|cff64748bNo active PQC Spotlight|r")

    for slot = 1, 3 do
        local card, spot = mainFrame.mainSpotlightCards and mainFrame.mainSpotlightCards[slot], mains[slot]
        if card then
            card.spotlightData = spot
            if spot then
                local st, dn, isSvcSpot, playerLine, profOrSvcLine, locLine, stockSummary = formatSpotlightCardFields(shard, spot, nil, false)
                card._isPopulated = true; card._stockSummary, card._spotDisplay = stockSummary, dn
                updateBackdropColors(card, THEME.cardBg, THEME.cardBorder); call(card.accentBar, "Show")
                card.titleText:SetText("|cffffd100MAIN SPOTLIGHT #" .. slot .. "|r")
                card.playerText:SetText(playerLine)
                card.profText:SetText(profOrSvcLine)
                card.topRecipesText:SetText(locLine)
                card:SetScript("OnClick", function(_, mb)
                    if mb == "RightButton" and st ~= "offline" then
                        if isSvcSpot and type(NS.PrefillServiceWhisper) == "function" then NS.PrefillServiceWhisper(spot.norm, spot.profession)
                        else NS.PrefillWhisper(spot.norm, spot.profession) end
                    elseif isSvcSpot then
                        if uiState.activeMode ~= "services" and type(NS.SetActiveMode) == "function" then NS.SetActiveMode("services") end
                        searchServiceProvider(dn, true)
                    else searchCrafter(dn, true) end
                end)
                if card.whisperBtn then
                    call(card.whisperBtn, "SetActiveStyle", st ~= "offline")
                    setButtonEnabled(card.whisperBtn, st ~= "offline")
                    card.whisperBtn:SetText(st ~= "offline" and "Whisper" or "|cff777777Offline|r")
                    card.whisperBtn:SetScript("OnClick", st ~= "offline" and function()
                        if isSvcSpot and type(NS.PrefillServiceWhisper) == "function" then NS.PrefillServiceWhisper(spot.norm, spot.profession)
                        else NS.PrefillWhisper(spot.norm, spot.profession) end
                    end or nil)
                    card.whisperBtn:Show()
                end
                syncSpotlightProfLinkBtn(card.profLinkBtn, spot.norm, dn, spot.profession, isSvcSpot)
            else
                card._isPopulated = false; card._stockSummary, card._spotDisplay = nil, nil
                updateBackdropColors(card, THEME.cardMutedBg, THEME.cardMutedBorder); call(card.accentBar, "Hide")
                card.titleText:SetText("|cff64748bMAIN SPOTLIGHT #" .. slot .. "|r"); card.playerText:SetText("|cff64748bOpen Slot|r")
                card.profText:SetText(""); card.topRecipesText:SetText(""); card:SetScript("OnClick", nil)
                if card.whisperBtn then card.whisperBtn:SetScript("OnClick", nil); card.whisperBtn:Hide() end
                if card.profLinkBtn then card.profLinkBtn._targetNorm = nil; card.profLinkBtn:Hide() end
            end
        end
    end
end


function NS.GetRecipeScrollState()
    local total, vis = #((uiState.lastQueryResult and uiState.lastQueryResult.recipes) or {}), getEffRecipeVis()
    local off = clampOff(uiState.recipeScrollOffset, total, vis)
    return { offset = off, recipeScrollOffset = off, visibleRows = vis, total = total, maxOffset = math.max(0, total - vis),
        firstVisible = total > 0 and (off + 1) or 0, lastVisible = total > 0 and math.min(total, off + vis) or 0, poolSize = #recipeRows }
end

function NS.RenderRecipeList()
    if not mainFrame then return NS.GetRecipeScrollState() end
    local recipes, vis = (uiState.lastQueryResult and uiState.lastQueryResult.recipes) or {}, getEffRecipeVis()
    local total = #recipes; local off = clampOff(uiState.recipeScrollOffset, total, vis); uiState.recipeScrollOffset = off
    local fV, lV = total > 0 and (off + 1) or 0, total > 0 and math.min(total, off + vis) or 0
    call(mainFrame.recipeHeaderLabel, "SetText", total > 0 and string.format("|cff94a3b8Recipes (%d-%d of %d)|r", fV, lV, total) or "|cff94a3b8Recipes (0)|r")
    call(mainFrame.recipeCountLabel, "SetText", total > 0 and string.format("|cff94a3b8%d-%d / %d|r", fV, lV, total) or "|cff94a3b80 recipe(s)|r")
    local rowW = (call(mainFrame.recipeScrollbar, "UpdateState", total, vis, off) == true) and 440 or 452
    local visCnt = math.max(0, math.min(vis, total - off))
    for s = 1, RECIPE_VISIBLE_ROWS do
        local row = recipeRows[s]
        if s <= visCnt then
            local it = recipes[off + s]
            if not row then row = createRecipeRow(mainFrame.recipeContent, s); recipeRows[s] = row end
            row:SetWidth(rowW); row._isSelected = (uiState.selectedRecipe ~= nil and uiState.selectedRecipe == it.name); updateRecipeRowVisual(row)
            local qHex = (type(NS.GetQualityHex) == "function" and NS.GetQualityHex(it.quality)) or (type(NS.QUALITY_COLORS) == "table" and NS.QUALITY_COLORS[tonumber(it.quality) or 1]) or "ffffff"
            local profTag = (it.profession and it.profession ~= "") and (" " .. ((NS.FormatProfessionIconBadge and NS.FormatProfessionIconBadge(it.profession, it.spec, 13)) or ("|cff7dd3fc[" .. it.profession .. "]|r"))) or ""
            local stockTag = ((tonumber(it.onlineStockTotal) or 0) > 0) and string.format(" |cff22c55e[Stock: %d]|r", tonumber(it.onlineStockTotal)) or ""
            row.titleText:SetText("|cff" .. qHex .. it.name .. "|r" .. profTag .. stockTag .. " |cff64748bLv " .. (tonumber(it.effectiveLevel) or 1) .. "|r")
            row.countText:SetText(string.format("%s%d|r |cff64748b/ %d|r", it.onlineCount > 0 and "|cff22c55e" or "|cff64748b", it.onlineCount, it.totalCount))
            row.subText:SetText("|cff94a3b8" .. (it.reagentsSummary ~= "" and it.reagentsSummary or "No materials recorded") .. "|r")
            row.recipeData, row._recipeEntry = it, it; row:Show()
        elseif row then row.recipeData, row._recipeEntry = nil, nil; row:Hide() end
    end
    mainFrame.recipeRows = recipeRows; return NS.GetRecipeScrollState()
end

function NS.ScrollRecipes(delta)
    uiState.recipeScrollOffset = clampOff((uiState.recipeScrollOffset or 0) + (tonumber(delta) or 0), #((uiState.lastQueryResult and uiState.lastQueryResult.recipes) or {}), getEffRecipeVis())
    NS.RenderRecipeList(); return uiState.recipeScrollOffset
end

local function layoutRecipeCardForCharProgress(showCard)
    if not mainFrame or not mainFrame.recipeListCard then return end
    if showCard then
        local yOff = -(CHAR_PROGRESS_CARD_H + CHAR_PROGRESS_GAP)
        local cardH = 178 - (CHAR_PROGRESS_CARD_H + CHAR_PROGRESS_GAP)
        local scrollH = math.max(76, cardH - 26)
        call(mainFrame.recipeListCard, "ClearAllPoints")
        mainFrame.recipeListCard:SetPoint("TOPLEFT", mainFrame.centerDirPanel, "TOPLEFT", 0, yOff)
        mainFrame.recipeListCard:SetSize(468, cardH)
        call(mainFrame.recipeScroll, "SetSize", 454, scrollH)
        call(mainFrame.recipeContent, "SetSize", 454, scrollH)
        uiState.recipeVisibleRows = math.max(1, math.min(RECIPE_VISIBLE_ROWS, math.floor((scrollH + 2) / 38)))
    else
        call(mainFrame.recipeListCard, "ClearAllPoints")
        mainFrame.recipeListCard:SetPoint("TOPLEFT", mainFrame.centerDirPanel, "TOPLEFT", 0, 0)
        mainFrame.recipeListCard:SetSize(468, 178)
        call(mainFrame.recipeScroll, "SetSize", 454, 152)
        call(mainFrame.recipeContent, "SetSize", 454, 152)
        uiState.recipeVisibleRows = RECIPE_VISIBLE_ROWS
    end
end

local function resolveCharacterSearchTarget(query, scope, matchedPlayers)
    local q = trim(tostring(query or "")):lower()
    if q == "" then return nil end
    if scope ~= "players" and scope ~= "all" then return nil end

    if type(matchedPlayers) == "table" and #matchedPlayers > 0 then
        for i = 1, #matchedPlayers do
            local p = matchedPlayers[i]
            local dn = tostring(p.displayName or ""):lower()
            local nm = tostring(p.name or ""):lower()
            if dn == q or nm == q then return p.name end
        end
        if scope == "players" or #matchedPlayers == 1 then return matchedPlayers[1].name end
    end

    if scope == "players" then
        local shard = NS.GetActiveShard and NS.GetActiveShard() or nil
        if shard and type(shard.crafters) == "table" then
            local fallback = nil
            for norm, _ in pairs(shard.crafters) do
                local dn = ((NS.FormatDisplayName and NS.FormatDisplayName(norm)) or norm):lower()
                if norm:lower() == q or dn == q then return norm end
                if not fallback and (norm:lower():find(q, 1, true) or dn:find(q, 1, true)) then fallback = norm end
            end
            return fallback
        end
    end
    return nil
end

function NS.SelectCharacterProgressProfession(profName)
    local np = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or profName
    if type(np) ~= "string" or np == "" then return nil end
    uiState.selectedCharProgressProf = np
    uiState.selectedProfession = np
    uiState.selectedRecipe = nil
    NS.RefreshDirectory()
    return np
end

function NS.RefreshCharacterProgressCard(query, scope, res)
    if not mainFrame or not mainFrame.charProgressCard then return nil end
    local card = mainFrame.charProgressCard
    local targetNorm = resolveCharacterSearchTarget(query, scope, res and res.matchedPlayers)
    local progress = targetNorm and NS.GetCharacterRecipeProgress(targetNorm) or nil

    if not progress or #progress.professions == 0 then
        uiState.charProgressNorm = nil
        uiState.selectedCharProgressProf = nil
        card._progressData, card._activeProfData = nil, nil
        card:Hide()
        layoutRecipeCardForCharProgress(false)
        return nil
    end

    if uiState.charProgressNorm ~= progress.norm then
        uiState.charProgressNorm = progress.norm
        uiState.selectedCharProgressProf = nil
    end

    local activeProf = nil
    local desired = uiState.selectedProfession or uiState.selectedCharProgressProf
    if desired then
        for i = 1, #progress.professions do
            if progress.professions[i].profession == desired then activeProf = progress.professions[i]; break end
        end
    end
    if not activeProf then activeProf = progress.professions[1] end
    uiState.selectedCharProgressProf = activeProf.profession

    setTextureColor(card.statusDot, progress.status == "online" and THEME.statusOnline or (progress.status == "trade" and THEME.statusTrade or THEME.statusOffline))
    local dispName = tostring(progress.displayName or progress.norm)
    card.nameText:SetText("|cffffffff" .. dispName .. "|r")
    local nameW = math.max(34, math.min(72, math.floor(#dispName * 6.0 + 4)))
    local measName = tonumber(call(card.nameText, "GetStringWidth")) or 0
    if measName > 0 then nameW = math.max(30, math.min(72, math.ceil(measName) + 2)) end
    card.nameText:SetWidth(nameW)

    -- Render static Profession + URL Lucide Link Buttons for EVERY profession the character has
    local shownTabs = math.min(#progress.professions, CHAR_PROGRESS_MAX_TABS)
    local isSelf = (type(NS.GetLocalPlayerKey) == "function" and progress.norm == NS.GetLocalPlayerKey())
    local linkBtnsW = 0
    if card.profLinkBtns then
        local lbGap = 3
        for i = 1, CHAR_PROGRESS_MAX_TABS do
            local lb = card.profLinkBtns[i]
            if i <= shownTabs and lb then
                local p = progress.professions[i]
                local pIconPath = (NS.GetProfessionLucideIcon and NS.GetProfessionLucideIcon(p.profession)) or PROFESSION_ICONS.All
                local hasLink = (type(NS.GetCharacterProfessionLink) == "function" and NS.GetCharacterProfessionLink(progress.norm, p.profession) ~= nil)
                local isAct = (p.profession == activeProf.profession)
                lb._targetNorm, lb._targetDisplay, lb._profName, lb._hasLink, lb._isSelf, lb._isActiveProf = progress.norm, dispName, p.profession, hasLink, isSelf, isAct
                lb._profIconPath, lb._urlIconPath = pIconPath, NS.EXTERNAL_LINK_ICON
                if lb.profIcon then call(lb.profIcon, "SetTexture", pIconPath) end
                if lb.urlIcon then call(lb.urlIcon, "SetTexture", NS.EXTERNAL_LINK_ICON) end
                call(lb, "SetAlpha", (hasLink or isSelf) and 1.0 or 0.55)
                updateBackdropColors(lb, (hasLink or isSelf) and THEME.btnPillBg or THEME.insetBg,
                    isAct and THEME.goldBorder or ((hasLink or isSelf) and THEME.btnDefaultBorder or THEME.cardMutedBorder))
                call(lb, "ClearAllPoints")
                if i == 1 then
                    lb:SetPoint("LEFT", card.nameText, "RIGHT", 4, 0)
                else
                    lb:SetPoint("LEFT", card.profLinkBtns[i - 1], "RIGHT", lbGap, 0)
                end
                lb:Show()
                linkBtnsW = linkBtnsW + 34 + (i > 1 and lbGap or 4)
            elseif lb then
                lb._targetNorm, lb._profName, lb._hasLink, lb._isActiveProf = nil, nil, false, false
                lb:Hide()
            end
        end
    end

    -- Render clickable per-profession % tabs with Profession Lucide icons (no Overall tab)
    local tabGap = 5
    local availTabW = math.max(180, 444 - (22 + nameW + linkBtnsW + 8))
    local rawTabW, totalTabW = {}, 0
    for i = 1, shownTabs do
        local p = progress.professions[i]
        local txt = string.format("%s %.1f%%", p.profession, p.pct)
        rawTabW[i] = math.max(82, math.floor(#txt * 5.5 + 26))
        totalTabW = totalTabW + rawTabW[i]
    end
    local maxPerTab = (totalTabW + math.max(0, shownTabs - 1) * tabGap > availTabW) and math.max(66, math.floor((availTabW - math.max(0, shownTabs - 1) * tabGap) / shownTabs)) or nil

    for i = 1, CHAR_PROGRESS_MAX_TABS do
        local tab = card.profTabs[i]
        if i <= shownTabs then
            local p = progress.professions[i]
            local isAct = (p.profession == activeProf.profession)
            local w = maxPerTab and math.min(rawTabW[i], maxPerTab) or rawTabW[i]
            local pIconTag = (NS.GetProfessionLucideIcon and NS.FormatLucideInlineIcon and NS.FormatLucideInlineIcon(NS.GetProfessionLucideIcon(p.profession), 12) .. " ") or ""
            local spIconTag = (p.spec and NS.GetSpecializationLucideIcon and NS.FormatLucideInlineIcon and NS.FormatLucideInlineIcon(NS.GetSpecializationLucideIcon(p.spec), 11) .. " ") or ""
            tab._profName = p.profession
            tab._profData = p
            tab:SetSize(w, 18)
            call(tab, "SetActive", isAct)
            updateBackdropColors(tab, isAct and THEME.rowSelectedBg or THEME.insetBg, isAct and THEME.goldBorder or THEME.btnDefaultBorder)
            tab:SetText(string.format("%s%s%s%s|r %s%.1f%%|r", pIconTag, spIconTag, isAct and "|cffffffff" or "|cff94a3b8", p.profession, isAct and "|cfff5c43d" or "|cff7dd3fc", p.pct))
            call(tab, "ClearAllPoints")
            if i == 1 then
                tab:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -5)
            else
                tab:SetPoint("RIGHT", card.profTabs[i - 1], "LEFT", -tabGap, 0)
            end
            tab:Show()
        elseif tab then
            tab._profName, tab._profData = nil, nil
            tab:Hide()
        end
    end
    -- Keep tabs visually ordered left-to-right (Prof 1 on the left, Prof N on the right)
    if shownTabs > 1 then
        for i = shownTabs, 1, -1 do
            local tab = card.profTabs[i]
            call(tab, "ClearAllPoints")
            if i == shownTabs then
                tab:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -5)
            else
                tab:SetPoint("RIGHT", card.profTabs[i + 1], "LEFT", -tabGap, 0)
            end
        end
    end

    -- Render 5-tier proportional stacked bar with inverse-color "#/# #%" inside solid vs shadow
    local barTrackW = 448
    local segGap = 3
    local activeTiers = {}
    for i = 1, #activeProf.tiers do
        if activeProf.tiers[i].total > 0 then activeTiers[#activeTiers + 1] = activeProf.tiers[i] end
    end
    local nSeg = #activeTiers
    local usableW = math.max(60, barTrackW - math.max(0, nSeg - 1) * segGap)
    local labels, minWs, sumMinW = {}, {}, 0
    for i = 1, nSeg do
        local td = activeTiers[i]
        local pctInt = td.total > 0 and math.floor(((td.learned / td.total) * 100) + 0.5) or 0
        labels[i] = string.format("%d/%d %d%%", td.learned, td.total, pctInt)
        local seg = card.barSegments[i]
        local meas = 0
        if seg and seg.shadowLabel then
            seg.shadowLabel:SetText(labels[i])
            meas = tonumber(call(seg.shadowLabel, "GetStringWidth")) or 0
        end
        minWs[i] = math.max(40, math.floor(#labels[i] * 5.6 + 8), meas > 0 and (math.ceil(meas) + 8) or 0)
        sumMinW = sumMinW + minWs[i]
    end
    local extraW = math.max(0, usableW - sumMinW)

    local xCursor, assignedW = 2, 0
    for i = 1, #card.barSegments do
        local seg = card.barSegments[i]
        if i <= nSeg then
            local td = activeTiers[i]
            local style = CHAR_PROGRESS_TIERS[td.quality] or CHAR_PROGRESS_TIERS[1]
            local share = (activeProf.total > 0) and (td.total / activeProf.total) or (1 / math.max(1, nSeg))
            local segW
            if i == nSeg then
                segW = math.max(38, usableW - assignedW)
            elseif sumMinW > usableW then
                segW = math.max(38, math.floor((usableW * (minWs[i] / sumMinW)) + 0.5))
            else
                segW = minWs[i] + math.floor((extraW * share) + 0.5)
            end
            assignedW = assignedW + segW

            seg._tierData = td
            seg._profName = activeProf.profession
            seg:SetSize(segW, 18)
            call(seg, "ClearAllPoints")
            seg:SetPoint("LEFT", card.barTrack, "LEFT", xCursor, 0)
            updateBackdropColors(seg, style.shadow, style.border)

            local fillRatio = td.total > 0 and (td.learned / td.total) or 0
            local fillW = math.max(0, math.min(segW, math.floor((segW * fillRatio) + 0.5)))
            local labelStr = labels[i]

            seg.shadowLabel:SetText("|cff" .. style.hex .. labelStr .. "|r")
            seg.solidLabel:SetText("|cff05070d" .. labelStr .. "|r")
            seg._labelText = labelStr
            seg._fillWidth = fillW

            if fillW > 0 then
                setTextureColor(seg.fillTex, style.bright)
                seg.fillClip:SetSize(fillW, 18)
                seg.fillClip:Show()
            else
                seg.fillClip:SetSize(0, 18)
                seg.fillClip:Hide()
            end
            seg:Show()
            xCursor = xCursor + segW + segGap
        else
            seg._tierData, seg._profName, seg._fillWidth = nil, nil, 0
            seg:Hide()
        end
    end

    card._progressData, card._activeProfData = progress, activeProf
    card:Show()
    layoutRecipeCardForCharProgress(true)
    return progress, activeProf
end

function NS.GetCrafterScrollState()
    local total, vis = #(uiState.lastCrafterRows or {}), getEffCrafterVis()
    local off = clampOff(uiState.crafterScrollOffset, total, vis)
    return { offset = off, crafterScrollOffset = off, visibleRows = vis, total = total, maxOffset = math.max(0, total - vis), poolSize = #crafterRows }
end

function NS.RenderCrafterList()
    if not mainFrame then return NS.GetCrafterScrollState() end
    local rows, sel, vis = uiState.lastCrafterRows or {}, uiState.selectedRecipe, getEffCrafterVis()
    local total = #rows; local off = clampOff(uiState.crafterScrollOffset, total, vis); uiState.crafterScrollOffset = off
    local rowW = (call(mainFrame.crafterScrollbar, "UpdateState", total, vis, off) == true) and 440 or 452
    if total == 0 then
        for i = 1, #crafterRows do crafterRows[i].entryData, crafterRows[i].recipeName = nil, nil; crafterRows[i]:Hide() end
        if mainFrame.crafterEmptyText then
            if sel and sel ~= "" then mainFrame.crafterEmptyText:SetText("|cff94a3b8No directory crafters synced for this recipe yet.|r"); mainFrame.crafterEmptyText:Show()
            else mainFrame.crafterEmptyText:Hide() end
        end
        mainFrame.crafterRows = crafterRows; return NS.GetCrafterScrollState()
    end
    call(mainFrame.crafterEmptyText, "Hide")
    local visCnt = math.max(0, math.min(vis, total - off))
    for s = 1, CRAFTER_VISIBLE_ROWS do
        local row = crafterRows[s]
        if s <= visCnt then
            local e = rows[off + s]
            if not row then row = createCrafterRow(mainFrame.crafterContent, s); crafterRows[s] = row end
            row:SetWidth(rowW)
            setTextureColor(row.statusDot, e.status == "online" and THEME.statusOnline or (e.status == "trade" and THEME.statusTrade or THEME.statusOffline))
            row.infoText:SetText(e.formattedText); row.entryData, row.recipeName = e, sel
            call(row.whisperBtn, "SetActiveStyle", e.canWhisper == true); setButtonEnabled(row.whisperBtn, e.canWhisper)
            if e.canWhisper then
                local tgt, sQty, sPrice = e.name, tonumber(e.stockQty) or 0, e.stockPrice
                row.whisperBtn:SetText(sQty > 0 and "Buy" or "Whisper")
                row.whisperBtn:SetScript("OnClick", function()
                    if sQty > 0 then NS.PrefillWhisper(tgt, sel, { fromStock = true, stockPrice = sPrice })
                    else NS.PrefillWhisper(tgt, sel) end
                end)
            else row.whisperBtn:SetText("|cff777777Offline|r"); row.whisperBtn:SetScript("OnClick", nil) end
            row:Show()
        elseif row then row.entryData, row.recipeName = nil, nil; row:Hide() end
    end
    mainFrame.crafterRows = crafterRows; return NS.GetCrafterScrollState()
end
NS.RenderCrafterRows = NS.RenderCrafterList

function NS.ScrollCrafters(delta)
    uiState.crafterScrollOffset = clampOff((uiState.crafterScrollOffset or 0) + (tonumber(delta) or 0), #(uiState.lastCrafterRows or {}), getEffCrafterVis())
    NS.RenderCrafterList(); return uiState.crafterScrollOffset
end

-- Selected Recipe Card: Reagent Icon Grid, Auctionator Pricing & Crafters
local function formatRecipePricingLine(pricing)
    local s = (type(NS.GetSettings) == "function" and NS.GetSettings()) or (type(ZTYellowPagesDB) == "table" and ZTYellowPagesDB.settings) or {}
    if s.showAuctionatorPrices == false then return "|cff64748bAuctionator pricing hidden in Settings|r" end
    if not pricing or not pricing.available then return "|cff64748bAuctionator: Not detected (install Auctionator for live AH pricing)|r" end
    if not pricing.enabled then return "|cff64748bAuctionator: Disabled in Settings|r" end
    local parts = {}
    if pricing.pricedCount > 0 then
        parts[#parts + 1] = "|cffffd100To Craft:|r " .. NS.FormatCopper(pricing.totalMatsCopper) .. (pricing.missingCount > 0 and string.format(" |cff64748b(%d/%d)|r", pricing.pricedCount, pricing.totalReagents) or "")
    end
    if pricing.profitCopper ~= nil then
        parts[#parts + 1] = "|cffffd100Profit:|r " .. (pricing.profitCopper >= 0 and "|cff22c55e" or "|cffff5555") .. (pricing.profitCopper > 0 and "+" or "") .. NS.FormatCopper(pricing.profitCopper) .. "|r"
    elseif pricing.craftCopper then parts[#parts + 1] = "|cffffd100AH:|r " .. NS.FormatCopper(pricing.craftCopper) end
    return #parts > 0 and table.concat(parts, "   ") or "|cff64748bAuctionator: No AH price data for this recipe yet|r"
end

local function layoutCrafterSectionByReagentRows(nRows)
    if not mainFrame or not mainFrame.crafterSection then return end
    local r = math.max(0, math.min(4, tonumber(nRows) or 0)); local gridH = r > 0 and (r * 21) or 16
    local scrollH = math.max(46, (tonumber(call(mainFrame.crafterSection, "GetHeight")) or 215) - (48 + gridH) - 33)
    call(mainFrame.reagentGrid, "SetHeight", gridH)
    if mainFrame.selectedPricingText then call(mainFrame.selectedPricingText, "ClearAllPoints"); place(mainFrame.selectedPricingText, "TOPLEFT", mainFrame.crafterSection, "TOPLEFT", 10, -(28 + gridH), "TOPRIGHT", mainFrame.crafterSection, "TOPRIGHT", -10, -(28 + gridH)) end
    if mainFrame.crafterDivider then call(mainFrame.crafterDivider, "ClearAllPoints"); place(mainFrame.crafterDivider, "TOPLEFT", mainFrame.crafterSection, "TOPLEFT", 8, -(45 + gridH), "TOPRIGHT", mainFrame.crafterSection, "TOPRIGHT", -8, -(45 + gridH)) end
    if mainFrame.crafterScroll then call(mainFrame.crafterScroll, "ClearAllPoints"); mainFrame.crafterScroll:SetPoint("TOPLEFT", mainFrame.crafterSection, "TOPLEFT", 7, -(48 + gridH)); mainFrame.crafterScroll:SetSize(454, scrollH) end
    call(mainFrame.crafterContent, "SetSize", 454, scrollH)
    if mainFrame.crafterScrollbar and mainFrame.crafterScroll then
        call(mainFrame.crafterScrollbar, "ClearAllPoints")
        place(mainFrame.crafterScrollbar, "TOPRIGHT", mainFrame.crafterScroll, "TOPRIGHT", -4, -2, "BOTTOMRIGHT", mainFrame.crafterScroll, "BOTTOMRIGHT", -4, 2)
        if type(mainFrame.crafterScroll.GetFrameLevel) == "function" then
            call(mainFrame.crafterScrollbar, "SetFrameLevel", (tonumber(mainFrame.crafterScroll:GetFrameLevel()) or 1) + 6)
        end
    end
    uiState.crafterVisibleRows = math.max(1, math.min(CRAFTER_VISIBLE_ROWS, math.floor((scrollH + 1) / 23)))
end

local function refreshReagentTiles(reagents, hq)
    if not mainFrame or not mainFrame.reagentTiles then return 0 end
    local count = type(reagents) == "table" and #reagents or 0
    if count == 0 then
        for i = 1, #mainFrame.reagentTiles do mainFrame.reagentTiles[i]._reagent = nil; mainFrame.reagentTiles[i]:Hide() end
        call(mainFrame.reagentGrid, "Hide"); call(mainFrame.selectedMaterialsText, "Show"); layoutCrafterSectionByReagentRows(0); return 0
    end
    call(mainFrame.reagentGrid, "Show"); call(mainFrame.selectedMaterialsText, "Hide")
    local q, maxT = trim(hq or ""):lower(), #mainFrame.reagentTiles; local shown = math.min(count, maxT)
    for i = 1, maxT do
        local tile, mat = mainFrame.reagentTiles[i], (i <= shown) and reagents[i] or nil
        if mat and type(mat.name) == "string" and mat.name ~= "" then
            local need, id = math.max(1, math.floor(tonumber(mat.count) or 1)), tonumber(mat.itemID) or 0
            if id <= 0 and type(NS.GetCatalogReagentItemID) == "function" then id = tonumber(NS.GetCatalogReagentItemID(mat.name)) or 0 end
            tile._reagent = { name = mat.name, count = need, itemID = id, link = mat.link }
            local icon = (type(NS.GetItemIconPath) == "function" and NS.GetItemIconPath(id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
            call(tile.icon, "SetTexture", icon); call(tile.icon, "SetTexCoord", 0.08, 0.92, 0.08, 0.92); tile._iconTexture = icon
            local bc = (type(NS.GetQualityColorRGB) == "function" and NS.GetQualityColorRGB((type(NS.GetItemQualityByID) == "function" and NS.GetItemQualityByID(id, 1)) or 1)) or THEME.cardBorder
            updateBackdropColors(tile.iconBorder, THEME.insetBg, bc); tile._qualityBorder = bc
            local have, bagCnt, mailCnt = 0, 0, 0
            if type(NS.GetPlayerItemCount) == "function" then have, bagCnt, mailCnt = NS.GetPlayerItemCount(id, mat.name) end
            local mailTag = (tonumber(mailCnt) or 0) > 0 and string.format(" |cff7dd3fc(%d mail)|r", mailCnt) or ""
            local lbl = string.format("%s%d/%d|r %s%s|r%s", have >= need and "|cff22c55e" or "|cff94a3b8", have, need, (q ~= "" and mat.name:lower():find(q, 1, true)) and "|cffffd700" or "|cffe2e8f0", mat.name, mailTag)
            tile._haveCount, tile._bagCount, tile._mailCount, tile._needCount, tile._labelText = have, bagCnt, mailCnt, need, lbl; call(tile.text, "SetText", lbl); tile:Show()
        else tile._reagent = nil; tile:Hide() end
    end
    layoutCrafterSectionByReagentRows(math.ceil(shown / 2)); return shown
end

function NS.RefreshSelectedRecipeCrafters(recipeEntry)
    if not mainFrame then return {} end
    local sel = recipeEntry and recipeEntry.name or uiState.selectedRecipe
    local shard = NS.GetActiveShard and NS.GetActiveShard() or { recipes = {} }
    local _, _, byKey = getSearchIndex(shard)
    local meta = sel and byKey[sel:lower()] or nil

    if not sel or sel == "" then
        call(mainFrame.selectedRecipeHeader, "SetText", "|cff94a3b8Select a recipe above to view all crafters|r")
        call(mainFrame.selectedRecipeIconBorder, "Hide")
        if mainFrame.selectedRecipeLinkBtn then mainFrame.selectedRecipeLinkBtn._recipeEntry, mainFrame.selectedRecipeLinkBtn._pricing = nil, nil end
        call(mainFrame.selectedMaterialsText, "SetText", ""); call(mainFrame.selectedMaterialsText, "Show")
        refreshReagentTiles({}, ""); call(mainFrame.selectedPricingText, "SetText", ""); call(mainFrame.auctionatorStatusText, "SetText", "")
        if mainFrame.auctionatorShopBtn then mainFrame.auctionatorShopBtn._recipeEntry = nil; setButtonEnabled(mainFrame.auctionatorShopBtn, false) end
        if mainFrame.linkRecipeChatBtn then mainFrame.linkRecipeChatBtn._recipeEntry = nil; setButtonEnabled(mainFrame.linkRecipeChatBtn, false) end
        uiState.lastStatusRecipe, uiState.lastCrafterRows, mainFrame.lastCrafterRows = nil, {}, {}
        NS.RenderCrafterList(); return {}
    end

    local prof = (recipeEntry and recipeEntry.profession and recipeEntry.profession ~= "" and recipeEntry.profession) or (meta and meta.profession) or ""
    local reagents = (recipeEntry and type(recipeEntry.reagents) == "table" and #recipeEntry.reagents > 0 and recipeEntry.reagents) or (meta and meta.reagents) or {}
    local function pick(k, def) local v = recipeEntry and recipeEntry[k]; if v ~= nil then return v end; v = meta and meta[k]; return v ~= nil and v or def end
    local fullEntry = {
        name = sel, profession = prof, spec = pick("spec"), reagents = reagents, link = pick("link"), spellID = pick("spellID"), itemID = pick("itemID"),
        minSkill = pick("minSkill", 1), reqLevel = pick("reqLevel", 0), effectiveLevel = pick("effectiveLevel", 1), quality = pick("quality", 1),
    }
    local pricing = type(NS.CalculateRecipePricing) == "function" and NS.CalculateRecipePricing(fullEntry) or nil
    local rows = (recipeEntry and recipeEntry.crafters) or NS.GetRecipeCrafters(sel, { onlineOnly = uiState.onlineOnly, sortMode = uiState.sortMode, profession = uiState.selectedProfession })
    local onCnt = 0; for i = 1, #rows do if rows[i].isOnline then onCnt = onCnt + 1 end end

    if mainFrame.selectedRecipeIconBorder and mainFrame.selectedRecipeIcon then
        local cid = tonumber(fullEntry.itemID) or 0
        local ip = (cid > 0 and type(NS.GetItemIconPath) == "function" and NS.GetItemIconPath(cid)) or PROFESSION_ICONS[prof] or PROFESSION_ICONS.All
        call(mainFrame.selectedRecipeIcon, "SetTexture", ip); call(mainFrame.selectedRecipeIcon, "SetTexCoord", 0.08, 0.92, 0.08, 0.92)
        mainFrame.selectedRecipeIcon._iconTexture = ip
        updateBackdropColors(mainFrame.selectedRecipeIconBorder, THEME.insetBg, (type(NS.GetQualityColorRGB) == "function" and NS.GetQualityColorRGB(fullEntry.quality)) or THEME.goldBorder)
        mainFrame.selectedRecipeIconBorder:Show()
    end
    local qHex = (type(NS.GetQualityHex) == "function" and NS.GetQualityHex(fullEntry.quality)) or "ffffff"
    local hdrTag = prof ~= "" and ("  " .. ((NS.FormatProfessionIconBadge and NS.FormatProfessionIconBadge(prof, fullEntry.spec, 14)) or ("|cff7dd3fc[" .. prof .. "]|r"))) or ""
    call(mainFrame.selectedRecipeHeader, "SetText", string.format("|cff%s%s|r%s |cff64748bLv %d|r  |cff94a3b8(%d online / %d total)|r",
        qHex, sel, hdrTag, tonumber(fullEntry.effectiveLevel) or 1, onCnt, #rows))
    if mainFrame.selectedRecipeLinkBtn then mainFrame.selectedRecipeLinkBtn._recipeEntry, mainFrame.selectedRecipeLinkBtn._pricing = fullEntry, pricing end
    local ms = NS.FormatReagentsSummary(reagents, uiState.query)
    call(mainFrame.selectedMaterialsText, "SetText", ms ~= "" and ("|cff94a3b8Materials:|r |cffcbd5e1" .. ms .. "|r") or "|cff64748bMaterials: (not listed)|r")
    refreshReagentTiles(reagents, uiState.query); call(mainFrame.selectedPricingText, "SetText", formatRecipePricingLine(pricing))
    if mainFrame.auctionatorShopBtn then mainFrame.auctionatorShopBtn._recipeEntry = fullEntry; setButtonEnabled(mainFrame.auctionatorShopBtn, (type(NS.IsAuctionatorEnabled) == "function" and NS.IsAuctionatorEnabled() == true) and (#reagents > 0)) end
    if mainFrame.linkRecipeChatBtn then mainFrame.linkRecipeChatBtn._recipeEntry = fullEntry; setButtonEnabled(mainFrame.linkRecipeChatBtn, true) end
    if uiState.lastStatusRecipe ~= sel then uiState.lastStatusRecipe = sel; call(mainFrame.auctionatorStatusText, "SetText", "") end
    mainFrame.lastSelectedPricing, uiState.lastCrafterRows, mainFrame.lastCrafterRows = pricing, rows, rows
    NS.RenderCrafterList(); return rows
end

-- Header Version, Main Directory Refresh & Interactive State Transitions
local function formatHeaderVersionText()
    local cur = tostring(NS.VERSION or "1.5.0")
    if type(NS.HasUpdateAvailable) == "function" and NS.HasUpdateAvailable() then
        return "|cffffd100v" .. cur .. " (Update: v" .. tostring((type(NS.GetLatestSeenVersion) == "function" and NS.GetLatestSeenVersion()) or cur) .. ")|r"
    end
    return "|cff64748bv" .. cur .. "|r"
end
function NS.RefreshVersionText() call(mainFrame and mainFrame.versionText, "SetText", formatHeaderVersionText()) end
local function updateLevelQualityResetButton()
    if mainFrame and mainFrame.levelResetBtn then
        call(mainFrame.levelResetBtn, ((uiState.minLevel or 1) > 1 or (uiState.maxLevel or 60) < 60 or uiState.qualityFilter ~= nil or uiState.haveMatsOnly == true or uiState.stockOnly == true) and "Show" or "Hide")
    end
end

function NS.GetActiveMode() return uiState.activeMode == "services" and "services" or "professions" end

function NS.ApplyActiveModeLayout()
    if not mainFrame then return end
    local isSvc = (NS.GetActiveMode() == "services")
    if mainFrame.modeProfessionsBtn then
        call(mainFrame.modeProfessionsBtn, "SetActive", not isSvc)
        mainFrame.modeProfessionsBtn:SetText((not isSvc and "|cffffd100" or "|cffcbd5e1") .. "Professions|r")
    end
    if mainFrame.modeServicesBtn then
        call(mainFrame.modeServicesBtn, "SetActive", isSvc)
        mainFrame.modeServicesBtn:SetText((isSvc and "|cffffd100" or "|cffcbd5e1") .. "Services|r")
    end
    call(mainFrame.sidebarCard, isSvc and "Hide" or "Show")
    call(mainFrame.servicesSidebarCard, isSvc and "Show" or "Hide")

    local anyOverlay = uiState.settingsOpen or uiState.tipsOpen or uiState.stockOpen or uiState.myProgressOpen or uiState.linkerOpen or uiState.adminOpen or uiState.serviceLinkerOpen
    if not anyOverlay then
        call(mainFrame.searchBarContainer, isSvc and "Hide" or "Show")
        call(mainFrame.filterBar, isSvc and "Hide" or "Show")
        call(mainFrame.levelFilterBar, isSvc and "Hide" or "Show")
        call(mainFrame.centerDirPanel, isSvc and "Hide" or "Show")
        call(mainFrame.servicesCenterPanel, isSvc and "Show" or "Hide")
    end
end

function NS.SetActiveMode(mode)
    local nextMode = (tostring(mode or ""):lower() == "services") and "services" or "professions"
    uiState.activeMode = nextMode
    if mainFrame then
        uiState.settingsOpen, uiState.tipsOpen, uiState.stockOpen, uiState.myProgressOpen, uiState.linkerOpen, uiState.adminOpen, uiState.serviceLinkerOpen = false, false, false, false, false, false, false
        call(mainFrame.settingsPanel, "Hide"); call(mainFrame.tipsPanel, "Hide"); call(mainFrame.stockPanel, "Hide"); call(mainFrame.myProgressPanel, "Hide"); call(mainFrame.linkerPanel, "Hide")
        call(mainFrame.adminPanel, "Hide"); call(mainFrame.serviceLinkerPanel, "Hide")
        call(mainFrame.searchScopeMenu, "Hide"); call(mainFrame.qualityFilterMenu, "Hide")
        NS.ApplyActiveModeLayout()
        NS.RefreshDirectory()
    end
    return nextMode
end

function NS.RefreshServicesView()
    if not mainFrame or not mainFrame.servicesCenterPanel then return { services = {}, totalServices = 0, onlineCount = 0 } end
    local sQuery = uiState.serviceQuery or ""
    if mainFrame.serviceSearchBox and type(mainFrame.serviceSearchBox.GetText) == "function" then
        sQuery = mainFrame.serviceSearchBox:GetText() or ""
        uiState.serviceQuery = sQuery
    end
    call(mainFrame.serviceSearchClearBtn, sQuery ~= "" and "Show" or "Hide")
    if mainFrame.serviceOnlineOnlyBtn then
        call(mainFrame.serviceOnlineOnlyBtn, "SetActiveStyle", uiState.serviceOnlineOnly == true)
        mainFrame.serviceOnlineOnlyBtn:SetText(uiState.serviceOnlineOnly and "Online Only: ON" or "Online Only: OFF")
    end
    local role = NS.NormalizeServiceRole and NS.NormalizeServiceRole(uiState.serviceRoleFilter) or (uiState.serviceRoleFilter or "All")
    uiState.serviceRoleFilter = role
    if mainFrame.serviceRoleBtn then
        call(mainFrame.serviceRoleBtn, "SetActiveStyle", role ~= "All")
        mainFrame.serviceRoleBtn:SetText("Role: " .. role)
    end
    call(mainFrame.serviceSortBtn, "SetText", SORT_LABELS[uiState.serviceSortMode] or "Sort: Online First")
    call(mainFrame.serviceAddBtn, "SetActive", uiState.serviceLinkerOpen == true)

    local sSig = table.concat({ sQuery, tostring(uiState.selectedServiceCategory or ""), role, tostring(uiState.serviceOnlineOnly == true), tostring(uiState.serviceSortMode or "online_first") }, "|")
    if uiState.lastServiceFilterSig ~= sSig then uiState.serviceScrollOffset, uiState.lastServiceFilterSig = 0, sSig end

    local res = (type(NS.QueryServices) == "function" and NS.QueryServices({
        category = uiState.selectedServiceCategory,
        role = role,
        onlineOnly = uiState.serviceOnlineOnly,
        query = sQuery,
        sortMode = uiState.serviceSortMode,
    })) or { services = {}, totalServices = 0, onlineCount = 0 }
    uiState.lastServiceQueryResult, mainFrame.lastServiceQueryResult = res, res
    NS.RenderServiceList()
    return res
end

function NS.SelectServiceCategory(cat)
    if cat == nil or cat == "" or tostring(cat):lower() == "all" then uiState.selectedServiceCategory = nil
    else uiState.selectedServiceCategory = (NS.NormalizeServiceCategory and NS.NormalizeServiceCategory(cat)) or tostring(cat) end
    uiState.activeMode = "services"
    if uiState.settingsOpen and NS.ToggleSettingsPanel then NS.ToggleSettingsPanel(false) end
    if uiState.tipsOpen and NS.ToggleTipsPanel then NS.ToggleTipsPanel(false) end
    if uiState.stockOpen and NS.ToggleStockPanel then NS.ToggleStockPanel(false) end
    if uiState.myProgressOpen and NS.ToggleMyProgressPanel then NS.ToggleMyProgressPanel(false) end
    if uiState.serviceLinkerOpen and NS.ToggleServiceLinkerPanel then NS.ToggleServiceLinkerPanel(false) end
    NS.ApplyActiveModeLayout()
    return NS.RefreshDirectory()
end

function NS.SetServiceRole(role)
    local norm = (NS.NormalizeServiceRole and NS.NormalizeServiceRole(role)) or "All"
    uiState.serviceRoleFilter = norm
    NS.RefreshDirectory()
    return norm
end

function NS.CycleServiceRole()
    local roles = NS.SERVICE_ROLES or { "All", "Tank", "Healer", "DPS" }
    local nextIdx = 1
    for i = 1, #roles do if roles[i] == uiState.serviceRoleFilter then nextIdx = (i % #roles) + 1; break end end
    return NS.SetServiceRole(roles[nextIdx])
end

function NS.SetServiceOnlineOnly(flag) uiState.serviceOnlineOnly = (flag == true); return NS.RefreshDirectory() end

function NS.CycleServiceSortMode()
    local nextIdx = 1
    for i = 1, #SORT_MODES do if SORT_MODES[i] == uiState.serviceSortMode then nextIdx = (i % #SORT_MODES) + 1; break end end
    uiState.serviceSortMode = SORT_MODES[nextIdx]
    NS.RefreshDirectory()
    return uiState.serviceSortMode
end

function NS.RefreshDirectory()
    if not mainFrame then return { recipes = {}, matchedPlayers = {}, totalRecipes = 0 } end
    call(mainFrame.TitleText, "SetText", "|cffffd100ZT Yellow Pages|r")
    call(mainFrame.shardBadgeText, "SetText", "|cffcbd5e1" .. ((NS.FormatShardLabel and NS.FormatShardLabel()) or "Normal - Horde") .. "|r")
    NS.RefreshVersionText(); NS.ApplyActiveModeLayout()
    call(mainFrame.searchScopeBtn, "SetText", formatScopeButtonLabel(uiState.searchScope))
    if mainFrame.searchScopeOptionButtons then
        for i = 1, #NS.SEARCH_SCOPES do call(mainFrame.searchScopeOptionButtons[NS.SEARCH_SCOPES[i]], "SetActive", NS.SEARCH_SCOPES[i] == (uiState.searchScope or "all")) end
    end
    if mainFrame.onlineOnlyBtn then call(mainFrame.onlineOnlyBtn, "SetActiveStyle", uiState.onlineOnly == true); mainFrame.onlineOnlyBtn:SetText(uiState.onlineOnly and "Online Only: ON" or "Online Only: OFF") end
    if mainFrame.haveMatsBtn then
        local active = (uiState.haveMatsOnly == true or uiState.stockOnly == true)
        call(mainFrame.haveMatsBtn, "SetActiveStyle", active)
        mainFrame.haveMatsBtn:SetText(uiState.stockOnly and "In Stock: ON" or (uiState.haveMatsOnly and "Have Mats: ON" or "Have Mats: OFF"))
    end
    call(mainFrame.sortBtn, "SetText", SORT_LABELS[uiState.sortMode] or "Sort: Online First")
    call(mainFrame.linkerToggleBtn, "SetActive", uiState.linkerOpen == true); call(mainFrame.adminToggleBtn, "SetActive", uiState.adminOpen == true)
    call(mainFrame.settingsBtn, "SetActive", uiState.settingsOpen == true); call(mainFrame.tipsBtn, "SetActive", uiState.tipsOpen == true)
    if mainFrame.stockBtn then
        local stkAct = (uiState.stockOpen == true) or (type(NS.IsMyStockEnabled) == "function" and NS.IsMyStockEnabled())
        call(mainFrame.stockBtn, "SetActive", stkAct)
    end
    if uiState.tipsOpen and type(NS.RefreshTipsPanel) == "function" then NS.RefreshTipsPanel() end
    if uiState.stockOpen and type(NS.RefreshStockPanel) == "function" then NS.RefreshStockPanel() end
    if uiState.myProgressOpen and type(NS.RefreshMyProgressPanel) == "function" then NS.RefreshMyProgressPanel() end
    if uiState.serviceLinkerOpen and type(NS.RefreshServiceLinkerPanel) == "function" then NS.RefreshServiceLinkerPanel() end
    updateLevelQualityResetButton()

    if NS.GetActiveMode() == "services" then
        local sRes = NS.RefreshServicesView()
        NS.RefreshLeftColumn(); NS.RefreshRightColumn()
        return sRes
    end

    local query = uiState.query or ""
    if mainFrame.searchBox and type(mainFrame.searchBox.GetText) == "function" then query = mainFrame.searchBox:GetText() or ""; uiState.query = query end
    call(mainFrame.searchClearBtn, query ~= "" and "Show" or "Hide")

    local sig = table.concat({ query, tostring(uiState.searchScope or "all"), tostring(uiState.selectedProfession or ""),
        tostring(uiState.onlineOnly == true), tostring(uiState.haveMatsOnly == true), tostring(uiState.stockOnly == true), tostring(uiState.sortMode or "online_first"),
        tostring(uiState.minLevel or 1), tostring(uiState.maxLevel or 60), tostring(uiState.qualityFilter or "all") }, "|")
    if uiState.lastFilterSig ~= sig then uiState.recipeScrollOffset, uiState.lastFilterSig = 0, sig end

    local res = NS.QueryDirectory({ query = query, scope = uiState.searchScope, profession = uiState.selectedProfession,
        onlineOnly = uiState.onlineOnly, haveMatsOnly = uiState.haveMatsOnly, stockOnly = uiState.stockOnly, sortMode = uiState.sortMode, minLevel = uiState.minLevel or 1, maxLevel = uiState.maxLevel or 60, quality = uiState.qualityFilter })
    uiState.lastQueryResult, mainFrame.lastQueryResult = res, res

    local prevSel, selEntry = uiState.selectedRecipe, nil
    if uiState.selectedRecipe then
        for i = 1, #res.recipes do if res.recipes[i].name == uiState.selectedRecipe then selEntry = res.recipes[i]; break end end
    end
    if not selEntry and #res.recipes > 0 then selEntry = res.recipes[1]; uiState.selectedRecipe = selEntry.name
    elseif #res.recipes == 0 then uiState.selectedRecipe = nil end
    if prevSel ~= uiState.selectedRecipe then uiState.crafterScrollOffset = 0 end

    NS.RefreshCharacterProgressCard(query, uiState.searchScope, res)
    NS.RenderRecipeList(); NS.RefreshSelectedRecipeCrafters(selEntry); NS.RefreshLeftColumn(); NS.RefreshRightColumn()
    if not (type(InCombatLockdown) == "function" and InCombatLockdown()) then
        local okMp, errMp = pcall(NS.RefreshMyProfessionButtons)
        if not okMp then NS._lastMyProfError = tostring(errMp) end
    end
    return res
end

function NS.OnDataUpdated() if mainFrame then NS.RefreshVersionText(); if mainFrame:IsShown() then NS.RefreshDirectory() end end end
function NS.SetSearchScope(scope)
    local norm = normalizeSearchScope(scope); if not norm then return false, uiState.searchScope end
    uiState.searchScope = norm; call(mainFrame and mainFrame.searchScopeMenu, "Hide")
    call(mainFrame and mainFrame.searchScopeBtn, "SetText", formatScopeButtonLabel(norm)); NS.RefreshDirectory(); return true, norm
end
function NS.SetQualityFilter(qOrKey)
    local qVal = normalizeQualityFilter(qOrKey); uiState.qualityFilter = qVal
    call(mainFrame and mainFrame.qualityFilterMenu, "Hide"); call(mainFrame and mainFrame.qualityFilterBtn, "SetText", formatQualityButtonLabel(qVal))
    updateLevelQualityResetButton(); NS.RefreshDirectory(); return qVal
end
function NS.SetLevelRange(minL, maxL)
    local lo, hi = math.max(1, math.min(60, math.floor(tonumber(minL) or 1))), math.max(1, math.min(60, math.floor(tonumber(maxL) or 60)))
    if lo > hi then lo, hi = hi, lo end
    uiState.minLevel, uiState.maxLevel = lo, hi
    if mainFrame then
        uiState._updatingLevelBoxes = true
        if mainFrame.minLevelBox and mainFrame.minLevelBox:GetText() ~= tostring(lo) then mainFrame.minLevelBox:SetText(tostring(lo)) end
        if mainFrame.maxLevelBox and mainFrame.maxLevelBox:GetText() ~= tostring(hi) then mainFrame.maxLevelBox:SetText(tostring(hi)) end
        uiState._updatingLevelBoxes = false; updateLevelQualityResetButton()
    end
    NS.RefreshDirectory(); return lo, hi
end
function NS.SelectProfession(prof)
    if prof == nil or prof == "" or tostring(prof):lower() == "all" then uiState.selectedProfession = nil
    else uiState.selectedProfession = (NS.NormalizeProfession and NS.NormalizeProfession(prof)) or tostring(prof) end
    uiState.selectedRecipe = nil
    if uiState.settingsOpen and NS.ToggleSettingsPanel then NS.ToggleSettingsPanel(false) end
    if uiState.tipsOpen and NS.ToggleTipsPanel then NS.ToggleTipsPanel(false) end
    if uiState.stockOpen and NS.ToggleStockPanel then NS.ToggleStockPanel(false) end
    if uiState.myProgressOpen and NS.ToggleMyProgressPanel then NS.ToggleMyProgressPanel(false) end
    return NS.RefreshDirectory()
end
function NS.SelectRecipe(name) local c = trim(tostring(name or "")); uiState.selectedRecipe = c ~= "" and c or nil; return NS.RefreshDirectory() end
function NS.SetOnlineOnly(flag) uiState.onlineOnly = (flag == true); return NS.RefreshDirectory() end
function NS.GetHaveMatsOnly() return uiState.haveMatsOnly == true end
function NS.SetHaveMatsOnly(flag)
    uiState.haveMatsOnly = (flag == true)
    if uiState.haveMatsOnly then uiState.stockOnly = false end
    updateLevelQualityResetButton()
    return NS.RefreshDirectory()
end
function NS.GetStockOnly() return uiState.stockOnly == true end
function NS.SetStockOnly(flag)
    uiState.stockOnly = (flag == true)
    if uiState.stockOnly then uiState.haveMatsOnly = false end
    updateLevelQualityResetButton()
    return NS.RefreshDirectory()
end
function NS.CycleMatsFilter()
    if uiState.haveMatsOnly then
        uiState.haveMatsOnly, uiState.stockOnly = false, true
    elseif uiState.stockOnly then
        uiState.haveMatsOnly, uiState.stockOnly = false, false
    else
        uiState.haveMatsOnly, uiState.stockOnly = true, false
    end
    updateLevelQualityResetButton()
    return NS.RefreshDirectory()
end
function NS.OnInventoryOrMailboxUpdated(event)
    if event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" or event == "MAIL_CLOSED" then
        if type(NS.ScanMailboxMaterials) == "function" then NS.ScanMailboxMaterials() end
    end
    if type(NS.IsMyStockEnabled) == "function" and NS.IsMyStockEnabled() and type(NS.BroadcastMyStock) == "function" then
        NS.BroadcastMyStock(false)
    end
    if mainFrame and mainFrame:IsShown() then
        NS.RefreshDirectory()
        return true
    end
    return false
end
function NS.CycleSortMode()
    local nextIdx = 1; for i = 1, #SORT_MODES do if SORT_MODES[i] == uiState.sortMode then nextIdx = (i % #SORT_MODES) + 1; break end end
    uiState.sortMode = SORT_MODES[nextIdx]; NS.RefreshDirectory(); return uiState.sortMode
end

-- Frame Construction (900 x 540 Modern 3-Column Layout)
local function makeScrollViewport(parent, w, h, x, y, onWheel, onScroll)
    local sc = place(makeBox(parent, w, h), "TOPLEFT", parent, "TOPLEFT", x, y)
    call(sc, "EnableMouseWheel", true); sc:SetScript("OnMouseWheel", onWheel)
    local ct = place(makeBox(sc, w, h), "TOPLEFT", sc, "TOPLEFT", 0, 0)
    return sc, ct, NS.CreateSleekScrollbar(sc, onScroll)
end

local function buildHeader(f, shardLabel)
    f.topGoldBar = createColorBar(f, "OVERLAY", THEME.goldAccent)
    if f.topGoldBar then f.topGoldBar:SetHeight(2); place(f.topGoldBar, "TOPLEFT", f, "TOPLEFT", 1, -1, "TOPRIGHT", f, "TOPRIGHT", -1, -1) end
    f.headerBar = place(makeBox(f, nil, 34, THEME.headerBg, THEME.headerBorder), "TOPLEFT", f, "TOPLEFT", 1, -3, "TOPRIGHT", f, "TOPRIGHT", -1, -3)
    f.headerIcon = makeIcon(f.headerBar, 18, NS.ICON_TEXTURE or "Interface\\AddOns\\zt-yellow-pages\\Media\\Icon", false, "LEFT", f.headerBar, "LEFT", 10, 0)
    f.TitleText = place(addText(f.headerBar, "GameFontNormalLarge", "|cffffd100ZT Yellow Pages|r"), "LEFT", f.headerIcon or f.headerBar, f.headerIcon and "RIGHT" or "LEFT", f.headerIcon and 6 or 14, 0)
    f.shardBadge = place(makeBox(f.headerBar, 134, 20, THEME.insetBg, THEME.btnDefaultBorder), "LEFT", f.TitleText, "RIGHT", 10, 0)
    f.shardBadgeText = place(addText(f.shardBadge, "GameFontHighlightSmall", "|cffcbd5e1" .. shardLabel .. "|r"), "CENTER", f.shardBadge, "CENTER", 0, 0)
    f.shardBadge:Hide()
    f.versionText = place(addText(f.headerBar, "GameFontHighlightSmall", formatHeaderVersionText()), "LEFT", f.TitleText, "RIGHT", 10, 0)
    f.closeBtn = place(makeBtn(f.headerBar, 24, 22, "close", "X", function() f:Hide() end), "RIGHT", f.headerBar, "RIGHT", -8, 0)
    f.settingsBtn = place(makeBtn(f.headerBar, 64, 22, "pill", "Settings", function() if NS.ToggleSettingsPanel then NS.ToggleSettingsPanel() end end), "RIGHT", f.closeBtn, "LEFT", -6, 0)
    f.tipsBtn = place(makeBtn(f.headerBar, 46, 22, "pill", "Tips", function() if NS.ToggleTipsPanel then NS.ToggleTipsPanel() end end), "RIGHT", f.settingsBtn, "LEFT", -6, 0)
    f.stockBtn = place(makeBtn(f.headerBar, 48, 22, "pill", "Stock", function() if NS.ToggleStockPanel then NS.ToggleStockPanel() end end), "RIGHT", f.tipsBtn, "LEFT", -6, 0)
    f.myProfsLabel = place(addText(f.headerBar, "GameFontHighlightSmall", "|cff94a3b8My Profs:|r"), "LEFT", f.versionText, "RIGHT", 14, 0)
    -- Anchor strictly to Frames (headerBar & stockBtn), NEVER to a FontString Region, so protected frames never fail SetPoint
    f.myProfsContainer = place(makeBox(f.headerBar, 400, 24), "LEFT", f.headerBar, "LEFT", 286, 0, "RIGHT", f.stockBtn, "LEFT", -8, 0)
    f.myProfEmptyText = place(addText(f.myProfsContainer, "GameFontHighlightSmall", "|cff64748bNo crafting profs|r"), "LEFT", f.myProfsContainer, "LEFT", 0, 0)
    f.myProfEmptyText:Hide(); f.myProfButtons = {}
end

local function buildLeftColumn(f)
    f.leftColumn = place(makeBox(f, 180, 482), "TOPLEFT", f, "TOPLEFT", 12, -46)

    f.modeSwitcherBar = place(makeBox(f.leftColumn, 180, 26), "TOPLEFT", f.leftColumn, "TOPLEFT", 0, 0)
    f.modeProfessionsBtn = place(makeBtn(f.modeSwitcherBar, 88, 24, "pill", "|cffffd100Professions|r", function() NS.SetActiveMode("professions") end), "LEFT", f.modeSwitcherBar, "LEFT", 0, 0)
    f.modeProfessionsBtn:SetActive(true)
    f.modeServicesBtn = place(makeBtn(f.modeSwitcherBar, 88, 24, "pill", "|cffcbd5e1Services|r", function() NS.SetActiveMode("services") end), "LEFT", f.modeProfessionsBtn, "RIGHT", 4, 0)

    f.sidebarCard = place(NS.CreateElevatedCard(f.leftColumn, 180, 272, nil), "TOPLEFT", f.leftColumn, "TOPLEFT", 0, -30)
    place(addText(f.sidebarCard, "GameFontNormalSmall", "|cff94a3b8PROFESSIONS|r"), "TOPLEFT", f.sidebarCard, "TOPLEFT", 10, -6)
    f.professionsHeaderBtn = place(makeBtn(f.sidebarCard, 166, 26, "nav", "|cffffd100All Professions|r", function() NS.SelectProfession(nil) end), "TOPLEFT", f.sidebarCard, "TOPLEFT", 7, -21)
    f.professionsHeaderBtn:SetIcon(PROFESSION_ICONS.All); f.professionsHeaderBtn:SetActive(true); addDivider(f.sidebarCard, -50, 10)
    f.professionButtons = {}
    for i = 1, #NS.PROFESSIONS do
        local p = NS.PROFESSIONS[i]
        local b = place(makeBtn(f.sidebarCard, 166, 26, "nav", "|cffcbd5e1" .. p .. "|r", function() NS.SelectProfession(p) end), "TOPLEFT", f.sidebarCard, "TOPLEFT", 7, -(55 + (i - 1) * 29))
        b:SetIcon(PROFESSION_ICONS[p] or PROFESSION_ICONS.All); f.professionButtons[p], f.professionButtons[i] = b, b
    end

    f.servicesSidebarCard = place(NS.CreateElevatedCard(f.leftColumn, 180, 272, nil), "TOPLEFT", f.leftColumn, "TOPLEFT", 0, -30)
    place(addText(f.servicesSidebarCard, "GameFontNormalSmall", "|cff94a3b8SERVICES|r"), "TOPLEFT", f.servicesSidebarCard, "TOPLEFT", 10, -6)
    f.serviceCatScroll, f.serviceCatContent, f.serviceCatScrollbar = makeScrollViewport(f.servicesSidebarCard, 172, 244, 4, -22,
        function(_, d) NS.ScrollServiceCategories(-(d or 0)) end,
        function(off) uiState.serviceCatScrollOffset = clampOff(off, #getServiceCategoryItems(), SERVICE_CAT_VISIBLE_ROWS); NS.RenderServiceCategories() end)
    f.servicesSidebarCard:Hide()

    local psc = place(NS.CreateElevatedCard(f.leftColumn, 180, 172, "top"), "BOTTOMLEFT", f.leftColumn, "BOTTOMLEFT", 0, 0); f.profSpotlightCard = psc
    psc.titleText = place(addText(psc, "GameFontNormalSmall", "", "LEFT"), "TOPLEFT", psc, "TOPLEFT", 10, -10, "RIGHT", psc, "RIGHT", -10, 0)
    psc.playerText = place(addText(psc, "GameFontHighlightSmall", "", "LEFT"), "TOPLEFT", psc.titleText, "BOTTOMLEFT", 0, -8, "RIGHT", psc, "RIGHT", -10, 0)
    psc.profText = place(addText(psc, "GameFontNormalSmall", "", "LEFT"), "TOPLEFT", psc.playerText, "BOTTOMLEFT", 0, -5, "RIGHT", psc, "RIGHT", -10, 0)
    psc.noteText = place(addText(psc, "GameFontHighlightSmall", "", "LEFT"), "TOPLEFT", psc.profText, "BOTTOMLEFT", 0, -6, "RIGHT", psc, "RIGHT", -10, 0)
    call(psc.noteText, "SetWordWrap", true)
    psc.actionBtn = place(makeBtn(psc, 74, 22, "pill", "Whisper"), "BOTTOMLEFT", psc, "BOTTOMLEFT", 10, 8)
    psc.whisperBtn = psc.actionBtn
    psc.profLinkBtn = place(createSpotlightProfLinkBtn(psc, 82, 22, "Prof", "Listings"), "BOTTOMRIGHT", psc, "BOTTOMRIGHT", -10, 8)
    psc:EnableMouse(true)
    psc:SetScript("OnEnter", function(self) showSpotlightStockTooltip(self, self._spotDisplay, self._stockSummary) end)
    psc:SetScript("OnLeave", hideTooltip)
end

local function buildCenterColumn(f)
    f.centerColumn = place(makeBox(f, 468, 482), "TOPLEFT", f.leftColumn, "TOPRIGHT", 8, 0)
    f.searchBarContainer = place(makeBox(f.centerColumn, 468, 26, THEME.searchBg, THEME.insetBorder), "TOPLEFT", f.centerColumn, "TOPLEFT", 0, 0)
    f.searchScopeBtn = place(makeBtn(f.searchBarContainer, 140, 24, "ghost", formatScopeButtonLabel(uiState.searchScope)), "TOPLEFT", f.searchBarContainer, "TOPLEFT", 1, -1)
    f.searchDivider = createColorBar(f.searchBarContainer, "OVERLAY", THEME.divider)
    if f.searchDivider then f.searchDivider:SetSize(1, 16); f.searchDivider:SetPoint("LEFT", f.searchScopeBtn, "RIGHT", 0, 0) end

    f.searchBox = place(NS.CreateModernInput(f.searchBarContainer, 300, 24, "Search recipes, players, or materials...", { borderless = true, focusFrame = f.searchBarContainer, rightInset = 24 }), "LEFT", f.searchScopeBtn, "RIGHT", 2, 0)
    f.searchBox._onTextChanged = function() NS.RefreshDirectory() end
    f.searchBox._onFocusGained = function() call(f.searchScopeMenu, "Hide") end
    f.searchClearBtn = place(makeBtn(f.searchBarContainer, 22, 22, "ghost", "|cff94a3b8X|r", function() f.searchBox:SetText(""); call(f.searchBox, "ClearFocus") end), "RIGHT", f.searchBarContainer, "RIGHT", -4, 0)
    f.searchClearBtn:Hide()

    local scopeItems = {}
    for i = 1, #NS.SEARCH_SCOPES do local sk = NS.SEARCH_SCOPES[i]; scopeItems[i] = { key = sk, label = U.SEARCH_SCOPE_LABELS[sk], meta = { scopeKey = sk } } end
    f.searchScopeMenu, f.searchScopeOptionButtons = makeDropdown(f.centerColumn, f.searchScopeBtn, 160, 108, -1, -3, 50, scopeItems, 22, 24, function(it) NS.SetSearchScope(it.key) end)
    f.searchScopeBtn:SetScript("OnClick", function() call(f.qualityFilterMenu, "Hide"); call(f.searchScopeMenu, f.searchScopeMenu:IsShown() and "Hide" or "Show") end)

    f.filterBar = place(makeBox(f.centerColumn, 468, 24), "TOPLEFT", f.centerColumn, "TOPLEFT", 0, -30)
    f.onlineOnlyBtn = place(makeBtn(f.filterBar, 116, 22, "pill", "Online Only: OFF", function() NS.SetOnlineOnly(not uiState.onlineOnly) end), "LEFT", f.filterBar, "LEFT", 0, 0)
    f.sortBtn = place(makeBtn(f.filterBar, 132, 22, "pill", "Sort: Online First", function() NS.CycleSortMode() end), "LEFT", f.onlineOnlyBtn, "RIGHT", 6, 0)
    f.linkerToggleBtn = place(makeBtn(f.filterBar, 106, 22, "default", "+ Link Recipe", function() if NS.ToggleLinkerPanel then NS.ToggleLinkerPanel() end end), "LEFT", f.sortBtn, "RIGHT", 6, 0)

    f.levelFilterBar = place(makeBox(f.centerColumn, 468, 22, THEME.cardBg, THEME.cardBorder), "TOPLEFT", f.centerColumn, "TOPLEFT", 0, -58)
    f.levelFilterLabel = place(addText(f.levelFilterBar, "GameFontNormalSmall", "|cff94a3b8Level:|r"), "LEFT", f.levelFilterBar, "LEFT", 8, 0)
    local function applyLvls() if not uiState._updatingLevelBoxes then NS.SetLevelRange(tonumber(trim(f.minLevelBox:GetText() or "")) or 1, tonumber(trim(f.maxLevelBox:GetText() or "")) or 60) end end
    local function initLvl(rel, gap, def)
        local b = place(NS.CreateModernInput(f.levelFilterBar, 32, 18, def), "LEFT", rel, "RIGHT", gap, 0)
        call(b, "SetNumeric", true); call(b, "SetMaxLetters", 2); call(b, "SetJustifyH", "CENTER"); call(b, "SetTextInsets", 4, 4, 0, 0)
        uiState._updatingLevelBoxes = true; b:SetText(def); uiState._updatingLevelBoxes = false
        b._onFocusLost = applyLvls; b:SetScript("OnEnterPressed", function(self) applyLvls(); call(self, "ClearFocus") end); return b
    end
    f.minLevelBox = initLvl(f.levelFilterLabel, 6, "1")
    f.levelDashLabel = place(addText(f.levelFilterBar, "GameFontHighlightSmall", "|cff94a3b8-|r"), "LEFT", f.minLevelBox, "RIGHT", 4, 0)
    f.maxLevelBox = initLvl(f.levelDashLabel, 4, "60")
    f.qualityDivider = createColorBar(f.levelFilterBar, "OVERLAY", THEME.btnDefaultBorder)
    if f.qualityDivider then f.qualityDivider:SetSize(1, 14); f.qualityDivider:SetPoint("LEFT", f.maxLevelBox, "RIGHT", 8, 0) end
    f.qualityFilterLabel = place(addText(f.levelFilterBar, "GameFontNormalSmall", "|cff94a3b8Quality:|r"), "LEFT", f.maxLevelBox, "RIGHT", 16, 0)
    f.qualityFilterBtn = place(makeBtn(f.levelFilterBar, 90, 18, "pill", formatQualityButtonLabel(uiState.qualityFilter)), "LEFT", f.qualityFilterLabel, "RIGHT", 5, 0)
    f.haveMatsDivider = createColorBar(f.levelFilterBar, "OVERLAY", THEME.btnDefaultBorder)
    if f.haveMatsDivider then f.haveMatsDivider:SetSize(1, 14); f.haveMatsDivider:SetPoint("LEFT", f.qualityFilterBtn, "RIGHT", 8, 0) end
    f.haveMatsBtn = place(makeBtn(f.levelFilterBar, 100, 18, "pill", "Have Mats: OFF", function() NS.CycleMatsFilter() end), "LEFT", f.qualityFilterBtn, "RIGHT", 16, 0)

    local qItems = {}
    for i = 1, #NS.QUALITY_FILTERS do local qf = NS.QUALITY_FILTERS[i]; qItems[i] = { key = qf.key, label = "|cff" .. qf.color .. qf.label .. "|r", value = qf.value, meta = { qualityKey = qf.key, qualityValue = qf.value } } end
    f.qualityFilterMenu, f.qualityOptionButtons = makeDropdown(f.centerColumn, f.qualityFilterBtn, 124, 152, 0, -3, 52, qItems, 21, 23, function(it) NS.SetQualityFilter(it.value) end)
    f.qualityFilterBtn:SetScript("OnClick", function() call(f.searchScopeMenu, "Hide"); call(f.qualityFilterMenu, f.qualityFilterMenu:IsShown() and "Hide" or "Show") end)
    f.levelResetBtn = place(makeBtn(f.levelFilterBar, 44, 16, "ghost", "|cffffd100Reset|r", function()
        uiState.qualityFilter = nil; uiState.haveMatsOnly = false; uiState.stockOnly = false
        call(f.qualityFilterBtn, "SetText", formatQualityButtonLabel(nil)); call(f.qualityFilterMenu, "Hide"); NS.SetLevelRange(1, 60)
    end), "RIGHT", f.levelFilterBar, "RIGHT", -6, 0); f.levelResetBtn:Hide()

    f.centerDirPanel = place(makeBox(f.centerColumn, 468, 398), "TOPLEFT", f.centerColumn, "TOPLEFT", 0, -84)

    -- Character Search 5-Tier Stacked Progress Card (shown when searching a player)
    local cpc = place(NS.CreateElevatedCard(f.centerDirPanel, 468, CHAR_PROGRESS_CARD_H, nil), "TOPLEFT", f.centerDirPanel, "TOPLEFT", 0, 0)
    updateBackdropColors(cpc, THEME.cardBg, THEME.goldBorder)
    cpc.statusDot = createColorBar(cpc, "OVERLAY", THEME.statusOffline)
    if cpc.statusDot then cpc.statusDot:SetSize(8, 8); cpc.statusDot:SetPoint("TOPLEFT", cpc, "TOPLEFT", 10, -10) end
    cpc.nameText = place(addText(cpc, "GameFontNormalSmall", "", "LEFT", true), "TOPLEFT", cpc, "TOPLEFT", 22, -7)
    cpc.nameText:SetSize(72, 16)

    -- Static per-profession [Profession Lucide + URL Lucide] link buttons on Character Title Bar
    cpc.profLinkBtns = {}
    for i = 1, CHAR_PROGRESS_MAX_TABS do
        local plb = makeBox(cpc, 34, 18, THEME.btnPillBg, THEME.goldBorder, "Button")
        call(plb, "RegisterForClicks", "LeftButtonUp", "RightButtonUp")
        plb.profIcon = makeIcon(plb, 12, nil, false, "LEFT", plb, "LEFT", 4, 0)
        plb.urlIcon = makeIcon(plb, 10, NS.EXTERNAL_LINK_ICON, false, "RIGHT", plb, "RIGHT", -4, 0)
        plb:SetScript("OnClick", function(self, mb)
            if not self._targetNorm or not self._profName then return end
            if mb == "RightButton" then
                if type(NS.PrefillWhisper) == "function" then NS.PrefillWhisper(self._targetNorm, self._profName) end
                return
            end
            local ok, reason = NS.OpenCharacterProfessionLink and NS.OpenCharacterProfessionLink(self._targetNorm, self._profName)
            if not ok and reason == "not_synced" then
                printMsg(string.format("%s has not synced their %s link yet (ask them to open their profession window).", tostring(self._targetDisplay or self._targetNorm), tostring(self._profName)))
            end
        end)
        plb:SetScript("OnEnter", function(self)
            updateBackdropColors(self, THEME.btnPillHoverBg, THEME.goldFocusBorder)
            if self._profName and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
                local pTag = (NS.FormatLucideInlineIcon and self._profIconPath and (NS.FormatLucideInlineIcon(self._profIconPath, 13) .. " ")) or ""
                local uTag = (NS.FormatExternalLinkIcon and (" " .. NS.FormatExternalLinkIcon(12))) or ""
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(pTag .. "|cffffd100" .. tostring(self._targetDisplay or "") .. " - " .. tostring(self._profName) .. "|r" .. uTag)
                if self._hasLink then
                    GameTooltip:AddLine("Click to open in-game profession window", 0.45, 0.85, 0.60)
                    GameTooltip:AddLine("Shift-click to link profession in chat", 0.65, 0.75, 0.85)
                elseif self._isSelf then
                    GameTooltip:AddLine("Click to open your profession window", 0.45, 0.85, 0.60)
                else
                    GameTooltip:AddLine("Profession link not synced yet", 0.95, 0.68, 0.14)
                    GameTooltip:AddLine("Right-click to whisper " .. tostring(self._targetDisplay or "player"), 0.65, 0.75, 0.85)
                end
                GameTooltip:Show()
            end
        end)
        plb:SetScript("OnLeave", function(self)
            local active = (self._hasLink or self._isSelf)
            updateBackdropColors(self, active and THEME.btnPillBg or THEME.insetBg,
                self._isActiveProf and THEME.goldBorder or (active and THEME.btnDefaultBorder or THEME.cardMutedBorder))
            hideTooltip()
        end)
        plb:Hide()
        cpc.profLinkBtns[i] = plb
    end
    cpc.profLinkBtn = cpc.profLinkBtns[1]
    cpc.profTabs = {}
    for i = 1, CHAR_PROGRESS_MAX_TABS do
        local tab = makeBtn(cpc, 92, 18, "pill", "")
        tab:SetScript("OnClick", function(self)
            if self._profName then NS.SelectCharacterProgressProfession(self._profName) end
        end)
        tab:SetScript("OnEnter", function(self)
            self._hovered = true; applyFlatButtonVisuals(self)
            if self._profData and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
                local p = self._profData
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(string.format("|cffffd100%s (%.1f%%)|r", p.profession, p.pct))
                GameTooltip:AddLine(string.format("Learned: %d / %d  |  Missing: %d", p.learned, p.total, p.missing), 0.80, 0.86, 0.92)
                GameTooltip:AddLine("Click to view profession breakdown & recipes", 0.45, 0.85, 0.60)
                GameTooltip:Show()
            end
        end)
        tab:SetScript("OnLeave", function(self)
            self._hovered = false
            local isAct = (self._profName ~= nil and self._profName == uiState.selectedCharProgressProf)
            updateBackdropColors(self, isAct and THEME.rowSelectedBg or THEME.insetBg, isAct and THEME.goldBorder or THEME.btnDefaultBorder)
            hideTooltip()
        end)
        tab:Hide()
        cpc.profTabs[i] = tab
    end

    cpc.barTrack = place(makeBox(cpc, 452, 22, THEME.searchBg, THEME.insetBorder), "TOPLEFT", cpc, "TOPLEFT", 8, -27)
    cpc.barSegments = {}
    for i = 1, #CHAR_PROGRESS_TIERS do
        local td = CHAR_PROGRESS_TIERS[i]
        local seg = makeBox(cpc.barTrack, 86, 18, td.shadow, td.border, "Frame")
        call(seg, "EnableMouse", true)
        seg.shadowLabel = place(addText(seg, "GameFontHighlightSmall", "", "CENTER", true), "CENTER", seg, "CENTER", 0, 0)
        seg.fillClip = makeBox(seg, 0, 18)
        seg.fillClip:SetPoint("TOPLEFT", seg, "TOPLEFT", 0, 0)
        seg.fillClip:SetPoint("BOTTOMLEFT", seg, "BOTTOMLEFT", 0, 0)
        call(seg.fillClip, "SetClipsChildren", true)
        if type(seg.GetFrameLevel) == "function" then call(seg.fillClip, "SetFrameLevel", (tonumber(seg:GetFrameLevel()) or 1) + 2) end
        seg.fillTex = createColorBar(seg.fillClip, "BACKGROUND", td.bright)
        if seg.fillTex then call(seg.fillTex, "SetAllPoints", seg.fillClip) end
        seg.solidLabel = seg.fillClip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        seg.solidLabel:SetPoint("CENTER", seg, "CENTER", 0, 0)
        call(seg.solidLabel, "SetJustifyH", "CENTER")
        call(seg.solidLabel, "SetWordWrap", false)
        call(seg.solidLabel, "SetMaxLines", 1)
        call(seg.solidLabel, "SetShadowOffset", 0, 0)
        seg.fillClip:Hide()
        seg:SetScript("OnEnter", function(self)
            if self._tierData and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
                local t = self._tierData
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(string.format("|cff%s%s - %s|r", t.hex or "ffffff", tostring(self._profName or ""), tostring(t.key or "")))
                GameTooltip:AddLine(string.format("Learned: %d / %d (%.0f%%)", t.learned, t.total, t.pct or 0), 0.90, 0.94, 0.98)
                GameTooltip:AddLine(string.format("Missing: %d", t.missing), 0.62, 0.68, 0.76)
                GameTooltip:Show()
            end
        end)
        seg:SetScript("OnLeave", hideTooltip)
        seg:Hide()
        cpc.barSegments[i] = seg
    end
    cpc:Hide()
    f.charProgressCard = cpc

    f.recipeListCard = place(NS.CreateElevatedCard(f.centerDirPanel, 468, 178, nil), "TOPLEFT", f.centerDirPanel, "TOPLEFT", 0, 0)
    f.recipeHeaderLabel = place(addText(f.recipeListCard, "GameFontNormalSmall", "|cff94a3b8Recipes (0)|r"), "TOPLEFT", f.recipeListCard, "TOPLEFT", 10, -5)
    f.recipeCountLabel = place(addText(f.recipeListCard, "GameFontHighlightSmall", "|cff94a3b80 recipe(s)|r", "RIGHT"), "TOPRIGHT", f.recipeListCard, "TOPRIGHT", -10, -5)
    addDivider(f.recipeListCard, -20, 8)
    f.recipeScroll, f.recipeContent, f.recipeScrollbar = makeScrollViewport(f.recipeListCard, 454, 152, 7, -23,
        function(_, d) NS.ScrollRecipes(-(d or 0) * 2) end,
        function(off) uiState.recipeScrollOffset = clampOff(off, #((uiState.lastQueryResult and uiState.lastQueryResult.recipes) or {}), getEffRecipeVis()); NS.RenderRecipeList() end)

    local cs = place(NS.CreateElevatedCard(f.centerDirPanel, 468, 215, "top"), "BOTTOMLEFT", f.centerDirPanel, "BOTTOMLEFT", 0, 0); f.crafterSection = cs
    f.selectedRecipeIconBorder = place(makeBox(cs, 20, 20, THEME.insetBg, THEME.goldBorder), "TOPLEFT", cs, "TOPLEFT", 10, -5); f.selectedRecipeIconBorder:Hide()
    f.selectedRecipeIcon = makeIcon(f.selectedRecipeIconBorder, 18, nil, true)

    f.selectedRecipeLinkBtn = place(makeBox(cs, nil, 20, nil, nil, "Button"), "TOPLEFT", cs, "TOPLEFT", 35, -5, "TOPRIGHT", cs, "TOPRIGHT", -10, -5)
    f.selectedRecipeLinkBtn:SetScript("OnEnter", function(self) if self._recipeEntry and type(NS.ShowRecipeTooltip) == "function" then NS.ShowRecipeTooltip(self, self._recipeEntry, self._pricing) end end)
    f.selectedRecipeLinkBtn:SetScript("OnLeave", hideTooltip)
    f.selectedRecipeLinkBtn:SetScript("OnClick", function(self) tryShiftLink(NS.GetRecipeHyperlink, self._recipeEntry) end)
    f.selectedRecipeHeader = place(addText(f.selectedRecipeLinkBtn, "GameFontNormalSmall", "", "LEFT", true), "LEFT", f.selectedRecipeLinkBtn, "LEFT", 0, 0, "RIGHT", f.selectedRecipeLinkBtn, "RIGHT", 0, 0); f.selectedRecipeHeader:SetHeight(16)
    f.selectedMaterialsText = place(addText(cs, "GameFontHighlightSmall", "", "LEFT", true), "TOPLEFT", cs, "TOPLEFT", 10, -28, "TOPRIGHT", cs, "TOPRIGHT", -10, -28); f.selectedMaterialsText:SetHeight(14)

    f.reagentGrid = place(makeBox(cs, 448, 63), "TOPLEFT", cs, "TOPLEFT", 10, -27); f.reagentGrid:Hide(); f.reagentTiles = {}
    for i = 1, 8 do
        local tile = place(makeBox(f.reagentGrid, 218, 20, THEME.insetBg, THEME.btnNavBorder, "Button"), "TOPLEFT", f.reagentGrid, "TOPLEFT", ((i - 1) % 2) * 230, -(math.floor((i - 1) / 2) * 21))
        tile._hovered = false
        tile.iconBorder = place(makeBox(tile, 20, 20, THEME.insetBg, THEME.cardBorder), "LEFT", tile, "LEFT", 0, 0)
        tile.icon = makeIcon(tile.iconBorder, 18, nil, true)
        tile.text = place(addText(tile, "GameFontHighlightSmall", "", "LEFT", true), "LEFT", tile.iconBorder, "RIGHT", 5, 0, "RIGHT", tile, "RIGHT", -4, 0); tile.text:SetHeight(14)
        tile:SetScript("OnEnter", function(self) self._hovered = true; updateBackdropColors(self, THEME.cardHoverBg, THEME.goldBorder); if self._reagent and type(NS.ShowReagentTooltip) == "function" then NS.ShowReagentTooltip(self, self._reagent) end end)
        tile:SetScript("OnLeave", function(self) self._hovered = false; updateBackdropColors(self, THEME.insetBg, THEME.btnNavBorder); hideTooltip() end)
        tile:SetScript("OnClick", function(self) tryShiftLink(NS.GetReagentHyperlink, self._reagent) end)
        tile:Hide(); f.reagentTiles[i] = tile
    end

    f.selectedPricingText = place(addText(cs, "GameFontHighlightSmall", "", "LEFT", true), "TOPLEFT", cs, "TOPLEFT", 10, -45, "TOPRIGHT", cs, "TOPRIGHT", -10, -45); f.selectedPricingText:SetHeight(15)
    f.crafterDivider = addDivider(cs, -62, 8)
    f.crafterScroll, f.crafterContent, f.crafterScrollbar = makeScrollViewport(cs, 454, 110, 7, -65,
        function(_, d) NS.ScrollCrafters(-(d or 0)) end,
        function(off) uiState.crafterScrollOffset = clampOff(off, #(uiState.lastCrafterRows or {}), getEffCrafterVis()); NS.RenderCrafterList() end)
    f.crafterEmptyText = place(addText(f.crafterContent, "GameFontHighlightSmall", "|cff94a3b8No directory crafters synced for this recipe yet.|r"), "CENTER", f.crafterContent, "CENTER", 0, 0); f.crafterEmptyText:Hide()

    f.crafterActionBar = place(makeBox(cs, nil, 24), "BOTTOMLEFT", cs, "BOTTOMLEFT", 8, 6, "BOTTOMRIGHT", cs, "BOTTOMRIGHT", -8, 6)
    f.auctionatorShopBtn = place(makeBtn(f.crafterActionBar, 210, 24, "primary", "Create Auctionator Shopping List"), "LEFT", f.crafterActionBar, "LEFT", 0, 0)
    setButtonEnabled(f.auctionatorShopBtn, false)
    f.auctionatorShopBtn:SetScript("OnEnter", function(self)
        self._hovered = true; applyFlatButtonVisuals(self)
        if type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine("|cffffd100Auctionator Shopping List|r"); local e = self._recipeEntry
            if not e then GameTooltip:AddLine("Select a recipe to create a shopping list.", 0.70, 0.75, 0.82)
            elseif not (NS.IsAuctionatorAvailable and NS.IsAuctionatorAvailable()) then GameTooltip:AddLine("Auctionator addon not detected.", 0.95, 0.68, 0.14)
            elseif not (NS.IsAuctionatorEnabled and NS.IsAuctionatorEnabled()) then GameTooltip:AddLine("Enable Auctionator Connector in Settings.", 0.95, 0.68, 0.14)
            elseif type(e.reagents) ~= "table" or #e.reagents == 0 then GameTooltip:AddLine("No materials recorded for this recipe.", 0.70, 0.75, 0.82)
            else local s = (type(NS.GetSettings) == "function" and NS.GetSettings()) or {}; GameTooltip:AddLine("Creates '" .. (s.shoppingListPrefix or "ZT Yellow Pages: ") .. tostring(e.name) .. "' with exact quantities.", 0.45, 0.85, 0.60) end
            GameTooltip:Show()
        end
    end)
    f.auctionatorShopBtn:SetScript("OnLeave", function(self) self._hovered = false; applyFlatButtonVisuals(self); hideTooltip() end)
    f.auctionatorShopBtn:SetScript("OnClick", function(self)
        if not self._recipeEntry or type(NS.CreateAuctionatorShoppingList) ~= "function" then return end
        local ok, nOrE, cnt = NS.CreateAuctionatorShoppingList(self._recipeEntry)
        if ok then call(f.auctionatorStatusText, "SetText", "|cff22c55eList created (" .. tostring(cnt) .. " mats)|r"); printMsg(string.format("Created Auctionator shopping list '%s' (%d mats)", tostring(nOrE), tonumber(cnt) or 0))
        else call(f.auctionatorStatusText, "SetText", "|cfff59e0b" .. tostring(nOrE or "Failed to create list") .. "|r"); printMsg(nOrE or "Failed to create list") end
    end)
    f.linkRecipeChatBtn = place(makeBtn(f.crafterActionBar, 52, 24, "default", "Link", function(self)
        if self._recipeEntry and type(NS.GetRecipeHyperlink) == "function" and type(NS.InsertLinkIntoChat) == "function" then NS.InsertLinkIntoChat(NS.GetRecipeHyperlink(self._recipeEntry)) end
    end), "LEFT", f.auctionatorShopBtn, "RIGHT", 6, 0); setButtonEnabled(f.linkRecipeChatBtn, false)
    f.auctionatorStatusText = place(addText(f.crafterActionBar, "GameFontHighlightSmall", "", "LEFT", true), "LEFT", f.linkRecipeChatBtn, "RIGHT", 8, 0, "RIGHT", f.crafterActionBar, "RIGHT", 0, 0); f.auctionatorStatusText:SetHeight(16)

    -- Services Center Panel (Hidden by default; shown when activeMode == "services")
    f.servicesCenterPanel = place(makeBox(f.centerColumn, 468, 482), "TOPLEFT", f.centerColumn, "TOPLEFT", 0, 0)
    f.serviceSearchBar = place(makeBox(f.servicesCenterPanel, 468, 26, THEME.searchBg, THEME.insetBorder), "TOPLEFT", f.servicesCenterPanel, "TOPLEFT", 0, 0)
    f.serviceSearchBox = place(NS.CreateModernInput(f.serviceSearchBar, 438, 24, "Search services, players, roles, zones, or fees...", { borderless = true, focusFrame = f.serviceSearchBar, rightInset = 24 }), "LEFT", f.serviceSearchBar, "LEFT", 2, 0)
    f.serviceSearchBox._onTextChanged = function() NS.RefreshDirectory() end
    f.serviceSearchClearBtn = place(makeBtn(f.serviceSearchBar, 22, 22, "ghost", "|cff94a3b8X|r", function() f.serviceSearchBox:SetText(""); call(f.serviceSearchBox, "ClearFocus") end), "RIGHT", f.serviceSearchBar, "RIGHT", -4, 0)
    f.serviceSearchClearBtn:Hide()

    f.serviceFilterBar = place(makeBox(f.servicesCenterPanel, 468, 24), "TOPLEFT", f.servicesCenterPanel, "TOPLEFT", 0, -30)
    f.serviceOnlineOnlyBtn = place(makeBtn(f.serviceFilterBar, 112, 22, "pill", "Online Only: OFF", function() NS.SetServiceOnlineOnly(not uiState.serviceOnlineOnly) end), "LEFT", f.serviceFilterBar, "LEFT", 0, 0)
    f.serviceRoleBtn = place(makeBtn(f.serviceFilterBar, 96, 22, "pill", "Role: All", function() NS.CycleServiceRole() end), "LEFT", f.serviceOnlineOnlyBtn, "RIGHT", 6, 0)
    f.serviceSortBtn = place(makeBtn(f.serviceFilterBar, 118, 22, "pill", "Sort: Online First", function() NS.CycleServiceSortMode() end), "LEFT", f.serviceRoleBtn, "RIGHT", 6, 0)
    f.serviceAddBtn = place(makeBtn(f.serviceFilterBar, 124, 22, "default", "+ List My Service", function() if NS.ToggleServiceLinkerPanel then NS.ToggleServiceLinkerPanel() end end), "LEFT", f.serviceSortBtn, "RIGHT", 6, 0)

    f.serviceListCard = place(NS.CreateElevatedCard(f.servicesCenterPanel, 468, 424, nil), "TOPLEFT", f.servicesCenterPanel, "TOPLEFT", 0, -58)
    f.serviceHeaderLabel = place(addText(f.serviceListCard, "GameFontNormalSmall", "|cff94a3b8All Services (0)|r"), "TOPLEFT", f.serviceListCard, "TOPLEFT", 10, -5)
    f.serviceCountLabel = place(addText(f.serviceListCard, "GameFontHighlightSmall", "|cff64748b0 online / 0 total|r", "RIGHT"), "TOPRIGHT", f.serviceListCard, "TOPRIGHT", -10, -5)
    addDivider(f.serviceListCard, -22, 8)
    f.serviceScroll, f.serviceContent, f.serviceScrollbar = makeScrollViewport(f.serviceListCard, 454, 394, 7, -26,
        function(_, d) NS.ScrollServices(-(d or 0) * 2) end,
        function(off) uiState.serviceScrollOffset = clampOff(off, #((uiState.lastServiceQueryResult and uiState.lastServiceQueryResult.services) or {}), SERVICE_VISIBLE_ROWS); NS.RenderServiceList() end)
    f.serviceEmptyText = place(addText(f.serviceContent, "GameFontHighlightSmall", "|cff94a3b8No services listed in this category yet. Click '+ List My Service' to post yours!|r"), "CENTER", f.serviceContent, "CENTER", 0, 0)
    f.servicesCenterPanel:Hide()
end

local function buildRightColumn(f)
    f.rightColumn = place(makeBox(f, 212, 482), "TOPLEFT", f.centerColumn, "TOPRIGHT", 8, 0)
    f.syncBtn = place(makeBtn(f.rightColumn, 212, 30, "primary", "Sync", function()
        local res = NS.TriggerManualSync()
        if f.syncStatusText and res then f.syncStatusText:SetText("|cff94a3b8" .. (res.statusText or "Synced - open a prof to scan") .. "|r") end
        NS.RefreshDirectory()
    end), "TOPLEFT", f.rightColumn, "TOPLEFT", 0, 0)
    f.syncStatusText = place(addText(f.rightColumn, "GameFontHighlightSmall", "|cff64748bReady|r"), "TOP", f.syncBtn, "BOTTOM", 0, -4)
    f.newRecipesCard = place(NS.CreateElevatedCard(f.rightColumn, 212, 116, "top"), "TOPLEFT", f.rightColumn, "TOPLEFT", 0, -48)
    f.newRecipesCard.titleText = place(addText(f.newRecipesCard, "GameFontNormalSmall", "|cffffd100SPOTLIGHT - NEW RECIPES|r"), "TOPLEFT", f.newRecipesCard, "TOPLEFT", 10, -9)
    f.newRecipesCard.pqcBadge = place(addText(f.newRecipesCard, "GameFontHighlightSmall", ""), "TOPRIGHT", f.newRecipesCard, "TOPRIGHT", -8, -9); f.newRecipesCard.pqcBadge:Hide()
    f.newRecipeButtons = {}
    for i = 1, 4 do
        local rb = place(makeBtn(f.newRecipesCard, 196, 20, "ghost", ""), "TOPLEFT", f.newRecipesCard, "TOPLEFT", 8, -(26 + (i - 1) * 21))
        if rb.label then call(rb.label, "ClearAllPoints"); place(rb.label, "LEFT", rb, "LEFT", 4, 0, "RIGHT", rb, "RIGHT", -4, 0); call(rb.label, "SetJustifyH", "LEFT"); call(rb.label, "SetWordWrap", false); call(rb.label, "SetMaxLines", 1) end
        rb:SetScript("OnEnter", function(self) self._hovered = true; applyFlatButtonVisuals(self); if self._recipeEntry and type(NS.ShowRecipeTooltip) == "function" then NS.ShowRecipeTooltip(self, self._recipeEntry) end end)
        rb:SetScript("OnLeave", function(self) self._hovered = false; applyFlatButtonVisuals(self); hideTooltip() end)
        f.newRecipeButtons[i] = rb
    end
    f.mainSpotlightCards = {}
    for slot = 1, 3 do
        local card = place(NS.CreateElevatedCard(f.rightColumn, 212, 98, "left", "Button"), "TOPLEFT", f.rightColumn, "TOPLEFT", 0, -(172 + (slot - 1) * 106))
        call(card, "RegisterForClicks", "LeftButtonUp", "RightButtonUp")
        card.titleText = place(addText(card, "GameFontNormalSmall", "|cffffd100MAIN SPOTLIGHT #" .. slot .. "|r", "LEFT", true), "TOPLEFT", card, "TOPLEFT", 12, -7, "RIGHT", card, "RIGHT", -8, 0)
        card.playerText = place(addText(card, "GameFontHighlightSmall", "", "LEFT", true), "TOPLEFT", card.titleText, "BOTTOMLEFT", 0, -4, "RIGHT", card, "RIGHT", -8, 0)
        card.profText = place(addText(card, "GameFontNormalSmall", "", "LEFT", true), "TOPLEFT", card.playerText, "BOTTOMLEFT", 0, -2, "RIGHT", card, "RIGHT", -8, 0)
        card.topRecipesText = place(addText(card, "GameFontHighlightSmall", "", "LEFT", true), "TOPLEFT", card.profText, "BOTTOMLEFT", 0, -2, "RIGHT", card, "RIGHT", -8, 0)
        card.whisperBtn = place(makeBtn(card, 92, 20, "pill", "Whisper"), "BOTTOMLEFT", card, "BOTTOMLEFT", 12, 6); card.whisperBtn:Hide()
        card.profLinkBtn = place(createSpotlightProfLinkBtn(card, 94, 20, "Prof Link"), "BOTTOMRIGHT", card, "BOTTOMRIGHT", -8, 6)
        card:SetScript("OnEnter", function(self)
            if self._isPopulated then updateBackdropColors(self, THEME.cardHoverBg, THEME.goldBorder) end
            showSpotlightStockTooltip(self, self._spotDisplay, self._stockSummary)
        end)
        card:SetScript("OnLeave", function(self)
            updateBackdropColors(self, self._isPopulated and THEME.cardBg or THEME.cardMutedBg, self._isPopulated and THEME.cardBorder or THEME.cardMutedBorder)
            hideTooltip()
        end)
        f.mainSpotlightCards[slot] = card
    end
end

function NS.BuildUI(forceRebuild)
    if mainFrame and not forceRebuild then return mainFrame end
    recipeRows, crafterRows, serviceRows, serviceCatRows = {}, {}, {}, {}
    uiState.linkerOpen, uiState.adminOpen, uiState.settingsOpen, uiState.tipsOpen, uiState.myProgressOpen, uiState.serviceLinkerOpen, uiState.stockOpen, uiState.tourOpen = false, false, false, false, false, false, false, false
    uiState.tipsSubTab, uiState.tipsScrollOffset, uiState.tipsAdminScrollOffset, uiState.stockScrollOffset, uiState.tourStep = "mine", 0, 0, 0, 1
    uiState.minLevel, uiState.maxLevel, uiState.linkerRecipeFocused = 1, 60, false
    uiState.recipeScrollOffset, uiState.crafterScrollOffset, uiState.lastFilterSig, uiState.lastStatusRecipe = 0, 0, nil, nil
    uiState.recipeVisibleRows, uiState.charProgressNorm, uiState.selectedCharProgressProf = RECIPE_VISIBLE_ROWS, nil, nil
    uiState.serviceScrollOffset, uiState.serviceCatScrollOffset, uiState.lastServiceFilterSig = 0, 0, nil

    local f = makeBox(UIParent, 900, 540, THEME.windowBg, THEME.windowBorder, "Frame", "ZTYellowPagesFrame")
    f:SetPoint("CENTER"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton")
    call(f, "SetFrameStrata", "HIGH")
    f:SetScript("OnDragStart", function(self) call(self, "StartMoving") end)
    f:SetScript("OnDragStop", function(self) call(self, "StopMovingOrSizing") end)
    U.registerEscapeClose("ZTYellowPagesFrame")

    local shardLabel = (NS.FormatShardLabel and NS.FormatShardLabel()) or "Normal - Horde"
    buildHeader(f, shardLabel); buildLeftColumn(f); buildCenterColumn(f); buildRightColumn(f)
    if type(NS.BuildOverlayPanels) == "function" then NS.BuildOverlayPanels(f, shardLabel) end
    f:SetScript("OnShow", function()
        local okMp, errMp = pcall(NS.RefreshMyProfessionButtons)
        if not okMp then NS._lastMyProfError = tostring(errMp) end
        NS.RefreshDirectory()
        if type(NS.MaybeAutoStartTour) == "function" then NS.MaybeAutoStartTour() end
    end)
    f:SetScript("OnHide", function()
        call(f.searchScopeMenu, "Hide"); call(f.qualityFilterMenu, "Hide")
        if type(NS.HideTourOverlay) == "function" then NS.HideTourOverlay() end
    end)
    f:Hide()
    mainFrame, NS.MainFrame = f, f
    NS.ApplyActiveModeLayout()
    NS.InstallLinkHook(); NS.BuildMinimapButton(false); NS.RefreshMyProfessionButtons()
    return f
end

return NS
