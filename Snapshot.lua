local ADDON_NAME, NS = ...
if type(NS) ~= "table" then NS = {} end

local trim = NS.Trim
local nowTime = NS.Now

local function sortedKeys(tbl)
    local keys = {}
    if type(tbl) == "table" then
        for k in pairs(tbl) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
    end
    return keys
end

local function copyReagents(reagents)
    local out = {}
    for i = 1, #(type(reagents) == "table" and reagents or {}) do
        local r = reagents[i]
        if type(r) == "table" and type(r.name) == "string" and trim(r.name) ~= "" then
            out[#out + 1] = { name = trim(r.name), count = math.max(1, tonumber(r.count) or 1) }
        end
    end
    return out
end

local function serializeReagentsCanonical(reagents)
    local list = copyReagents(reagents)
    table.sort(list, function(a, b) if a.name ~= b.name then return a.name < b.name end; return a.count < b.count end)
    local parts = {}
    for i = 1, #list do parts[i] = list[i].name .. "*" .. list[i].count end
    return table.concat(parts, "~")
end

local function normalizeTopRecipes(val)
    local list = {}
    if type(val) == "table" then
        for i = 1, #val do local v = trim(tostring(val[i] or "")); if v ~= "" then list[#list + 1] = v end end
    elseif type(val) == "string" then
        for part in val:gmatch("[^,]+") do local v = trim(part); if v ~= "" then list[#list + 1] = v end end
    end
    return list
end

local function serializeSpotlightsCanonical(spotlights)
    if type(spotlights) ~= "table" then return "SPOTLIGHTS:EMPTY" end
    local parts = {}
    local mainTbl = type(spotlights.main) == "table" and spotlights.main or {}
    for slot = 1, 3 do
        local e = mainTbl[slot]
        if type(e) == "table" and (e.player or e.norm) then
            parts[#parts + 1] = string.format("M%d|%s|%s|%s|%s|%s|%d",
                slot, tostring(e.player or ""), tostring(e.norm or ""), tostring(e.profession or ""),
                table.concat(normalizeTopRecipes(e.topRecipes), ","), tostring(e.note or ""), tonumber(e.expires) or 0)
        end
    end
    local byProf = type(spotlights.byProfession) == "table" and spotlights.byProfession or {}
    for _, pk in ipairs(sortedKeys(byProf)) do
        local e = byProf[pk]
        if type(e) == "table" and (e.player or e.norm) then
            parts[#parts + 1] = string.format("P|%s|%s|%s|%s|%d",
                pk, tostring(e.player or ""), tostring(e.norm or ""), tostring(e.note or ""), tonumber(e.expires) or 0)
        end
    end
    for i = 1, #(type(spotlights.newRecipes) == "table" and spotlights.newRecipes or {}) do
        local e = spotlights.newRecipes[i]
        if type(e) == "table" and type(e.name) == "string" and e.name ~= "" then
            parts[#parts + 1] = string.format("N|%s|%s|%d", e.name, tostring(e.profession or ""), tonumber(e.addedAt) or 0)
        end
    end
    return table.concat(parts, ";")
end

local function deepCopySpotlights(src)
    local out = { main = {}, byProfession = {}, newRecipes = {} }
    if type(src) ~= "table" then return out end
    if type(src.main) == "table" then
        for slot = 1, 3 do
            local e = src.main[slot]
            if type(e) == "table" and (e.player or e.norm) then
                out.main[slot] = {
                    player = tostring(e.player or ""), norm = tostring(e.norm or NS.NormalizeName(e.player) or ""),
                    profession = tostring(e.profession or ""), topRecipes = normalizeTopRecipes(e.topRecipes),
                    note = tostring(e.note or ""), expires = tonumber(e.expires) or 0,
                }
            end
        end
    end
    for prof, e in pairs(type(src.byProfession) == "table" and src.byProfession or {}) do
        if type(e) == "table" and (e.player or e.norm) then
            local p = NS.NormalizeProfession(prof) or tostring(prof)
            out.byProfession[p] = {
                player = tostring(e.player or ""), norm = tostring(e.norm or NS.NormalizeName(e.player) or ""),
                profession = p, note = tostring(e.note or ""), expires = tonumber(e.expires) or 0,
            }
        end
    end
    for i = 1, #(type(src.newRecipes) == "table" and src.newRecipes or {}) do
        local e = src.newRecipes[i]
        if type(e) == "table" and type(e.name) == "string" and trim(e.name) ~= "" then
            out.newRecipes[#out.newRecipes + 1] = { name = trim(e.name), profession = tostring(e.profession or ""), addedAt = tonumber(e.addedAt) or 0 }
        end
    end
    return out
end

function NS.ComputeSnapshotChecksum(snapshot)
    if type(snapshot) ~= "table" then return "" end
    local adminNorm = (type(snapshot.admin) == "string" and snapshot.admin ~= "") and (NS.NormalizeName(snapshot.admin) or trim(snapshot.admin):lower()) or ""
    local rParts, recipes = {}, type(snapshot.recipes) == "table" and snapshot.recipes or {}
    for _, rk in ipairs(sortedKeys(recipes)) do
        local r = recipes[rk]
        if type(r) == "table" then
            rParts[#rParts + 1] = string.format("%s|%s|%s|%s|%d|%s",
                rk, tostring(r.name or rk), tostring(r.profession or ""), tostring(r.link or ""), tonumber(r.addedAt) or 0, serializeReagentsCanonical(r.reagents))
        end
    end
    local cParts, crafters = {}, type(snapshot.crafters) == "table" and snapshot.crafters or {}
    for _, ck in ipairs(sortedKeys(crafters)) do
        local c = crafters[ck]
        if type(c) == "table" then
            local recNames = {}
            for rn, enabled in pairs(type(c.recipes) == "table" and c.recipes or {}) do
                if enabled then recNames[#recNames + 1] = (type(rn) == "number" and type(enabled) == "string") and enabled or tostring(rn) end
            end
            table.sort(recNames)
            cParts[#cParts + 1] = string.format("%s|%s|%s|%d|%.4f|%.4f|%d|%s",
                ck, tostring(c.profession or ""), tostring(c.source or ""), tonumber(c.zoneID) or 0,
                tonumber(c.x) or 0, tonumber(c.y) or 0, tonumber(c.lastSeen) or 0, table.concat(recNames, ","))
        end
    end
    return NS.HashString(table.concat({
        "SHARD=" .. tostring(snapshot.shard or ""), "VER=" .. (tonumber(snapshot.version) or 0),
        "GEN=" .. (tonumber(snapshot.generatedAt) or 0), "ADMIN=" .. adminNorm,
        "SPOTVER=" .. (tonumber(snapshot.spotVersion) or 0),
        "RECIPES=" .. table.concat(rParts, ";"), "CRAFTERS=" .. table.concat(cParts, ";"),
        "SPOT=" .. serializeSpotlightsCanonical(snapshot.spotlights),
    }, "\n"))
end

function NS.ImportSignedSnapshot(snapshot, shardKey)
    if type(snapshot) ~= "table" then return false, "invalid_snapshot" end
    local activeKey = shardKey or NS.GetShardKey()
    if snapshot.shard ~= activeKey then return false, "shard_mismatch" end
    if not NS.IsAdmin(snapshot.admin, activeKey) then return false, "unauthorized_admin" end
    if not NS.GetActiveShard then return false, "db_unavailable" end

    local shard = NS.GetActiveShard(activeKey)
    local curVer, snapVer = (type(shard.snapshotMeta) == "table" and tonumber(shard.snapshotMeta.version)) or 0, tonumber(snapshot.version) or 0
    if snapVer <= curVer then return false, "stale_version" end
    local expected = NS.ComputeSnapshotChecksum(snapshot)
    if type(snapshot.checksum) ~= "string" or snapshot.checksum == "" or snapshot.checksum ~= expected then return false, "checksum_mismatch" end

    local recipesMerged, craftersMerged = 0, 0
    for rKey, rData in pairs(type(snapshot.recipes) == "table" and snapshot.recipes or {}) do
        local name = type(rData) == "table" and trim(rData.name or tostring(rKey)) or ""
        if name ~= "" then
            local prof, ex = NS.NormalizeProfession(rData.profession) or rData.profession or "", shard.recipes[name]
            if type(ex) ~= "table" then
                shard.recipes[name] = { name = name, profession = prof, link = rData.link, reagents = copyReagents(rData.reagents), addedAt = tonumber(rData.addedAt) or tonumber(snapshot.generatedAt) or nowTime() }
            else
                if prof ~= "" and (not ex.profession or ex.profession == "") then ex.profession = prof end
                if rData.link and rData.link ~= "" and (not ex.link or ex.link == "") then ex.link = rData.link end
                local mats = copyReagents(rData.reagents)
                if #mats > 0 and (type(ex.reagents) ~= "table" or #ex.reagents == 0) then ex.reagents = mats end
                local incA = tonumber(rData.addedAt) or 0
                if incA > 0 and (not ex.addedAt or ex.addedAt == 0 or incA < ex.addedAt) then ex.addedAt = incA end
            end
            recipesMerged = recipesMerged + 1
        end
    end

    for rawKey, cData in pairs(type(snapshot.crafters) == "table" and snapshot.crafters or {}) do
        local norm = type(cData) == "table" and (NS.NormalizeName(rawKey) or tostring(rawKey):lower()) or nil
        if norm and norm ~= "" then
            local ex, snapSeen = shard.crafters[norm], tonumber(cData.lastSeen) or 0
            local prof = NS.NormalizeProfession(cData.profession) or cData.profession
            if type(ex) ~= "table" then
                ex = { source = cData.source or "snapshot", profession = prof, zoneID = tonumber(cData.zoneID) or 0, x = tonumber(cData.x) or 0, y = tonumber(cData.y) or 0, lastSeen = snapSeen, online = false, recipes = {} }
                shard.crafters[norm] = ex
            else
                if type(ex.recipes) ~= "table" then ex.recipes = {} end
                if prof and prof ~= "" and (not ex.profession or ex.profession == "") then ex.profession = prof end
                if snapSeen > (tonumber(ex.lastSeen) or 0) and ex.online ~= true then
                    ex.lastSeen = snapSeen
                    if cData.zoneID and cData.zoneID ~= 0 then ex.zoneID, ex.x, ex.y = tonumber(cData.zoneID) or ex.zoneID, tonumber(cData.x) or ex.x, tonumber(cData.y) or ex.y end
                end
            end
            for rk, enabled in pairs(type(cData.recipes) == "table" and cData.recipes or {}) do
                if enabled then
                    local rName = trim((type(rk) == "number" and type(enabled) == "string") and enabled or tostring(rk))
                    if rName ~= "" then ex.recipes[rName] = true end
                end
            end
            craftersMerged = craftersMerged + 1
        end
    end

    local spotUpdated, snapSpotVer = false, tonumber(snapshot.spotVersion) or 0
    if type(snapshot.spotlights) == "table" and snapSpotVer > (shard.spotVersion or 0) then
        shard.spotVersion, shard.spotlights, spotUpdated = snapSpotVer, deepCopySpotlights(snapshot.spotlights), true
    end
    shard.snapshotMeta = { version = snapVer, generatedAt = tonumber(snapshot.generatedAt) or nowTime(), admin = NS.NormalizeName(snapshot.admin) or tostring(snapshot.admin), checksum = expected, importedAt = nowTime() }
    if NS.TouchShardData then NS.TouchShardData(shard) end
    if NS.OnDataUpdated then NS.OnDataUpdated() end
    return true, { version = snapVer, recipes = recipesMerged, crafters = craftersMerged, spotlightsUpdated = spotUpdated }
end

function NS.BuildShardSnapshotPayload(version, shardKey)
    local activeKey = shardKey or NS.GetShardKey()
    if not NS.IsLocalAdmin(activeKey) then return nil, "Unauthorized: local player is not an admin for shard " .. tostring(activeKey) .. "." end
    local db, shard = NS.EnsureDB and NS.EnsureDB(), NS.GetActiveShard and NS.GetActiveShard(activeKey)
    if not shard then return nil, "db_unavailable" end

    local curVer = (type(shard.snapshotMeta) == "table" and tonumber(shard.snapshotMeta.version)) or 0
    local nextVer = tonumber(version)
    if not nextVer or nextVer <= curVer then nextVer = curVer + 1 end

    local recipesCopy, craftersCopy = {}, {}
    for rName, r in pairs(shard.recipes or {}) do
        if type(r) == "table" then
            recipesCopy[rName] = { name = r.name or rName, profession = r.profession or "", link = r.link, reagents = copyReagents(r.reagents), addedAt = tonumber(r.addedAt) or 0 }
        end
    end
    -- Strictly exclude Trade / localOnly crafters and adminTips!
    for norm, c in pairs(shard.crafters or {}) do
        if type(c) == "table" and c.source ~= "trade" and c.localOnly ~= true then
            local recMap = {}
            for rn, en in pairs(type(c.recipes) == "table" and c.recipes or {}) do if en then recMap[rn] = true end end
            craftersCopy[norm] = { source = c.source or "addon", profession = c.profession or "", zoneID = tonumber(c.zoneID) or 0, x = tonumber(c.x) or 0, y = tonumber(c.y) or 0, lastSeen = tonumber(c.lastSeen) or 0, recipes = recMap }
        end
    end

    local payload = {
        shard = activeKey, version = nextVer, generatedAt = nowTime(), admin = NS.GetLocalPlayerKey() or "",
        spotVersion = tonumber(shard.spotVersion) or 0, recipes = recipesCopy, crafters = craftersCopy,
        spotlights = deepCopySpotlights(shard.spotlights),
    }
    payload.checksum = NS.ComputeSnapshotChecksum(payload)
    if type(db) == "table" then
        if type(db.exportedSnapshots) ~= "table" then db.exportedSnapshots = {} end
        db.exportedSnapshots[activeKey] = payload
    end
    return payload
end

return NS
