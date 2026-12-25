local ADDON_NAME, NS = ...
if type(NS) ~= "table" then
    NS = {}
end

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
    return 0
end

local function sortedKeys(tbl)
    local keys = {}
    if type(tbl) == "table" then
        for k in pairs(tbl) do
            keys[#keys + 1] = tostring(k)
        end
        table.sort(keys)
    end
    return keys
end

local function copyReagents(reagents)
    local out = {}
    if type(reagents) ~= "table" then
        return out
    end
    for i = 1, #reagents do
        local r = reagents[i]
        if type(r) == "table" and type(r.name) == "string" and trim(r.name) ~= "" then
            out[#out + 1] = {
                name = trim(r.name),
                count = math.max(1, tonumber(r.count) or 1),
            }
        end
    end
    return out
end

local function serializeReagentsCanonical(reagents)
    local list = copyReagents(reagents)
    table.sort(list, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.count < b.count
    end)
    local parts = {}
    for i = 1, #list do
        parts[#parts + 1] = list[i].name .. "*" .. tostring(list[i].count)
    end
    return table.concat(parts, "~")
end

local function normalizeTopRecipesList(topRecipes)
    local list = {}
    if type(topRecipes) == "table" then
        for i = 1, #topRecipes do
            local v = trim(tostring(topRecipes[i] or ""))
            if v ~= "" then
                list[#list + 1] = v
            end
        end
    elseif type(topRecipes) == "string" then
        for part in topRecipes:gmatch("[^,]+") do
            local v = trim(part)
            if v ~= "" then
                list[#list + 1] = v
            end
        end
    end
    return list
end

local function serializeSpotlightsCanonical(spotlights)
    if type(spotlights) ~= "table" then
        return "SPOTLIGHTS:EMPTY"
    end
    local parts = {}

    -- Main spotlights #1..#3
    local mainTable = type(spotlights.main) == "table" and spotlights.main or {}
    for slot = 1, 3 do
        local e = mainTable[slot]
        if type(e) == "table" and (e.player or e.norm) then
            local topList = normalizeTopRecipesList(e.topRecipes)
            parts[#parts + 1] = string.format(
                "M%d|%s|%s|%s|%s|%s|%d",
                slot,
                tostring(e.player or ""),
                tostring(e.norm or ""),
                tostring(e.profession or ""),
                table.concat(topList, ","),
                tostring(e.note or ""),
                tonumber(e.expires) or 0
            )
        end
    end

    -- Per-profession spotlights
    local byProf = type(spotlights.byProfession) == "table" and spotlights.byProfession or {}
    local profKeys = sortedKeys(byProf)
    for i = 1, #profKeys do
        local pk = profKeys[i]
        local e = byProf[pk]
        if type(e) == "table" and (e.player or e.norm) then
            parts[#parts + 1] = string.format(
                "P|%s|%s|%s|%s|%d",
                pk,
                tostring(e.player or ""),
                tostring(e.norm or ""),
                tostring(e.note or ""),
                tonumber(e.expires) or 0
            )
        end
    end

    -- New recipes spotlight
    local newList = type(spotlights.newRecipes) == "table" and spotlights.newRecipes or {}
    for i = 1, #newList do
        local e = newList[i]
        if type(e) == "table" and type(e.name) == "string" and e.name ~= "" then
            parts[#parts + 1] = string.format(
                "N|%s|%s|%d",
                e.name,
                tostring(e.profession or ""),
                tonumber(e.addedAt) or 0
            )
        end
    end

    return table.concat(parts, ";")
end

function NS.ComputeSnapshotChecksum(snapshot)
    if type(snapshot) ~= "table" then
        return ""
    end

    local adminNorm = ""
    if type(snapshot.admin) == "string" and snapshot.admin ~= "" then
        adminNorm = (NS.NormalizeName and NS.NormalizeName(snapshot.admin)) or trim(snapshot.admin):lower()
    end

    local chunks = {
        "SHARD=" .. tostring(snapshot.shard or ""),
        "VER=" .. tostring(tonumber(snapshot.version) or 0),
        "GEN=" .. tostring(tonumber(snapshot.generatedAt) or 0),
        "ADMIN=" .. adminNorm,
        "SPOTVER=" .. tostring(tonumber(snapshot.spotVersion) or 0),
    }

    -- Deterministic recipes serialization
    local recipes = type(snapshot.recipes) == "table" and snapshot.recipes or {}
    local recipeKeys = sortedKeys(recipes)
    local rParts = {}
    for i = 1, #recipeKeys do
        local rk = recipeKeys[i]
        local r = recipes[rk]
        if type(r) == "table" then
            rParts[#rParts + 1] = string.format(
                "%s|%s|%s|%s|%d|%s",
                rk,
                tostring(r.name or rk),
                tostring(r.profession or ""),
                tostring(r.link or ""),
                tonumber(r.addedAt) or 0,
                serializeReagentsCanonical(r.reagents)
            )
        end
    end
    chunks[#chunks + 1] = "RECIPES=" .. table.concat(rParts, ";")

    -- Deterministic crafters serialization
    local crafters = type(snapshot.crafters) == "table" and snapshot.crafters or {}
    local crafterKeys = sortedKeys(crafters)
    local cParts = {}
    for i = 1, #crafterKeys do
        local ck = crafterKeys[i]
        local c = crafters[ck]
        if type(c) == "table" then
            local recNames = {}
            if type(c.recipes) == "table" then
                for rn, enabled in pairs(c.recipes) do
                    if enabled then
                        if type(rn) == "number" and type(enabled) == "string" then
                            recNames[#recNames + 1] = enabled
                        else
                            recNames[#recNames + 1] = tostring(rn)
                        end
                    end
                end
                table.sort(recNames)
            end
            cParts[#cParts + 1] = string.format(
                "%s|%s|%s|%d|%.4f|%.4f|%d|%s",
                ck,
                tostring(c.profession or ""),
                tostring(c.source or ""),
                tonumber(c.zoneID) or 0,
                tonumber(c.x) or 0,
                tonumber(c.y) or 0,
                tonumber(c.lastSeen) or 0,
                table.concat(recNames, ",")
            )
        end
    end
    chunks[#chunks + 1] = "CRAFTERS=" .. table.concat(cParts, ";")

    -- Deterministic spotlights serialization
    chunks[#chunks + 1] = "SPOT=" .. serializeSpotlightsCanonical(snapshot.spotlights)

    local canonical = table.concat(chunks, "\n")
    return NS.HashString(canonical)
end

local function deepCopySpotlights(src)
    local out = {
        main = {},
        byProfession = {},
        newRecipes = {},
    }
    if type(src) ~= "table" then
        return out
    end

    if type(src.main) == "table" then
        for slot = 1, 3 do
            local e = src.main[slot]
            if type(e) == "table" and (e.player or e.norm) then
                out.main[slot] = {
                    player = tostring(e.player or ""),
                    norm = tostring(e.norm or (NS.NormalizeName and NS.NormalizeName(e.player)) or ""),
                    profession = tostring(e.profession or ""),
                    topRecipes = normalizeTopRecipesList(e.topRecipes),
                    note = tostring(e.note or ""),
                    expires = tonumber(e.expires) or 0,
                }
            end
        end
    end

    if type(src.byProfession) == "table" then
        for prof, e in pairs(src.byProfession) do
            if type(e) == "table" and (e.player or e.norm) then
                local canonProf = (NS.NormalizeProfession and NS.NormalizeProfession(prof)) or tostring(prof)
                out.byProfession[canonProf] = {
                    player = tostring(e.player or ""),
                    norm = tostring(e.norm or (NS.NormalizeName and NS.NormalizeName(e.player)) or ""),
                    profession = canonProf,
                    note = tostring(e.note or ""),
                    expires = tonumber(e.expires) or 0,
                }
            end
        end
    end

    if type(src.newRecipes) == "table" then
        for i = 1, #src.newRecipes do
            local e = src.newRecipes[i]
            if type(e) == "table" and type(e.name) == "string" and trim(e.name) ~= "" then
                out.newRecipes[#out.newRecipes + 1] = {
                    name = trim(e.name),
                    profession = tostring(e.profession or ""),
                    addedAt = tonumber(e.addedAt) or 0,
                }
            end
        end
    end

    return out
end

function NS.ImportSignedSnapshot(snapshot, shardKey)
    if type(snapshot) ~= "table" then
        return false, "invalid_snapshot"
    end

    local activeShardKey = shardKey or (NS.GetShardKey and NS.GetShardKey()) or "normal:horde"
    if snapshot.shard ~= activeShardKey then
        return false, "shard_mismatch"
    end

    if not NS.IsAdmin or not NS.IsAdmin(snapshot.admin, activeShardKey) then
        return false, "unauthorized_admin"
    end

    if not NS.GetActiveShard then
        return false, "db_unavailable"
    end
    local shard = NS.GetActiveShard(activeShardKey)
    local currentVer = (type(shard.snapshotMeta) == "table" and tonumber(shard.snapshotMeta.version)) or 0
    local snapVer = tonumber(snapshot.version) or 0
    if snapVer <= currentVer then
        return false, "stale_version"
    end

    local expectedChecksum = NS.ComputeSnapshotChecksum(snapshot)
    if type(snapshot.checksum) ~= "string" or snapshot.checksum == "" or snapshot.checksum ~= expectedChecksum then
        return false, "checksum_mismatch"
    end

    local recipesMerged = 0
    if type(snapshot.recipes) == "table" then
        for rKey, rData in pairs(snapshot.recipes) do
            if type(rData) == "table" then
                local name = trim(rData.name or tostring(rKey))
                if name ~= "" then
                    local existing = shard.recipes[name]
                    if type(existing) ~= "table" then
                        existing = {
                            name = name,
                            profession = (NS.NormalizeProfession and NS.NormalizeProfession(rData.profession)) or rData.profession or "",
                            link = rData.link,
                            reagents = copyReagents(rData.reagents),
                            addedAt = tonumber(rData.addedAt) or tonumber(snapshot.generatedAt) or nowTime(),
                        }
                        shard.recipes[name] = existing
                    else
                        if rData.profession and rData.profession ~= "" and (not existing.profession or existing.profession == "") then
                            existing.profession = (NS.NormalizeProfession and NS.NormalizeProfession(rData.profession)) or rData.profession
                        end
                        if rData.link and rData.link ~= "" and (not existing.link or existing.link == "") then
                            existing.link = rData.link
                        end
                        local incomingMats = copyReagents(rData.reagents)
                        if #incomingMats > 0 and (type(existing.reagents) ~= "table" or #existing.reagents == 0) then
                            existing.reagents = incomingMats
                        end
                        local incAdded = tonumber(rData.addedAt) or 0
                        if incAdded > 0 and (not existing.addedAt or existing.addedAt == 0 or incAdded < existing.addedAt) then
                            existing.addedAt = incAdded
                        end
                    end
                    recipesMerged = recipesMerged + 1
                end
            end
        end
    end

    local craftersMerged = 0
    if type(snapshot.crafters) == "table" then
        for rawKey, cData in pairs(snapshot.crafters) do
            if type(cData) == "table" then
                local norm = (NS.NormalizeName and NS.NormalizeName(rawKey)) or tostring(rawKey):lower()
                if norm and norm ~= "" then
                    local existing = shard.crafters[norm]
                    local snapLastSeen = tonumber(cData.lastSeen) or 0

                    if type(existing) ~= "table" then
                        existing = {
                            source = cData.source or "snapshot",
                            profession = (NS.NormalizeProfession and NS.NormalizeProfession(cData.profession)) or cData.profession,
                            zoneID = tonumber(cData.zoneID) or 0,
                            x = tonumber(cData.x) or 0,
                            y = tonumber(cData.y) or 0,
                            lastSeen = snapLastSeen,
                            online = false,
                            recipes = {},
                        }
                        shard.crafters[norm] = existing
                    else
                        if type(existing.recipes) ~= "table" then
                            existing.recipes = {}
                        end
                        if cData.profession and cData.profession ~= "" and (not existing.profession or existing.profession == "") then
                            existing.profession = (NS.NormalizeProfession and NS.NormalizeProfession(cData.profession)) or cData.profession
                        end
                        -- Preserve fresher live lastSeen / online / location state!
                        local existingLastSeen = tonumber(existing.lastSeen) or 0
                        if snapLastSeen > existingLastSeen and existing.online ~= true then
                            existing.lastSeen = snapLastSeen
                            if cData.zoneID and cData.zoneID ~= 0 then
                                existing.zoneID = tonumber(cData.zoneID) or existing.zoneID
                                existing.x = tonumber(cData.x) or existing.x
                                existing.y = tonumber(cData.y) or existing.y
                            end
                        end
                    end

                    if type(cData.recipes) == "table" then
                        for rk, enabled in pairs(cData.recipes) do
                            if enabled then
                                local rName = (type(rk) == "number" and type(enabled) == "string") and enabled or tostring(rk)
                                rName = trim(rName)
                                if rName ~= "" then
                                    existing.recipes[rName] = true
                                end
                            end
                        end
                    end
                    craftersMerged = craftersMerged + 1
                end
            end
        end
    end

    local spotlightsUpdated = false
    local snapSpotVer = tonumber(snapshot.spotVersion) or 0
    if type(snapshot.spotlights) == "table" and snapSpotVer > (shard.spotVersion or 0) then
        shard.spotVersion = snapSpotVer
        shard.spotlights = deepCopySpotlights(snapshot.spotlights)
        spotlightsUpdated = true
    end

    shard.snapshotMeta = {
        version = snapVer,
        generatedAt = tonumber(snapshot.generatedAt) or nowTime(),
        admin = (NS.NormalizeName and NS.NormalizeName(snapshot.admin)) or tostring(snapshot.admin),
        checksum = expectedChecksum,
        importedAt = nowTime(),
    }

    if type(NS.OnDataUpdated) == "function" then
        NS.OnDataUpdated()
    end

    return true, {
        version = snapVer,
        recipes = recipesMerged,
        crafters = craftersMerged,
        spotlightsUpdated = spotlightsUpdated,
    }
end

function NS.BuildShardSnapshotPayload(version, shardKey)
    local activeShardKey = shardKey or (NS.GetShardKey and NS.GetShardKey()) or "normal:horde"
    if not NS.IsLocalAdmin or not NS.IsLocalAdmin(activeShardKey) then
        return nil, "Unauthorized: local player is not an admin for shard " .. tostring(activeShardKey) .. "."
    end

    local db = NS.EnsureDB and NS.EnsureDB()
    local shard = NS.GetActiveShard and NS.GetActiveShard(activeShardKey)
    if not shard then
        return nil, "db_unavailable"
    end

    local curVer = (type(shard.snapshotMeta) == "table" and tonumber(shard.snapshotMeta.version)) or 0
    local nextVer = tonumber(version)
    if not nextVer or nextVer <= curVer then
        nextVer = curVer + 1
    end

    local recipesCopy = {}
    for rName, rData in pairs(shard.recipes or {}) do
        if type(rData) == "table" then
            recipesCopy[rName] = {
                name = rData.name or rName,
                profession = rData.profession or "",
                link = rData.link,
                reagents = copyReagents(rData.reagents),
                addedAt = tonumber(rData.addedAt) or 0,
            }
        end
    end

    local craftersCopy = {}
    for norm, cData in pairs(shard.crafters or {}) do
        if type(cData) == "table" and cData.source ~= "trade" and cData.localOnly ~= true then
            local recMap = {}
            if type(cData.recipes) == "table" then
                for rName, enabled in pairs(cData.recipes) do
                    if enabled then
                        recMap[rName] = true
                    end
                end
            end
            craftersCopy[norm] = {
                source = cData.source or "addon",
                profession = cData.profession or "",
                zoneID = tonumber(cData.zoneID) or 0,
                x = tonumber(cData.x) or 0,
                y = tonumber(cData.y) or 0,
                lastSeen = tonumber(cData.lastSeen) or 0,
                recipes = recMap,
            }
        end
    end

    local payload = {
        shard = activeShardKey,
        version = nextVer,
        generatedAt = nowTime(),
        admin = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or "",
        spotVersion = tonumber(shard.spotVersion) or 0,
        recipes = recipesCopy,
        crafters = craftersCopy,
        spotlights = deepCopySpotlights(shard.spotlights),
    }
    payload.checksum = NS.ComputeSnapshotChecksum(payload)

    if type(db) == "table" then
        if type(db.exportedSnapshots) ~= "table" then
            db.exportedSnapshots = {}
        end
        db.exportedSnapshots[activeShardKey] = payload
    end

    return payload
end

return NS
