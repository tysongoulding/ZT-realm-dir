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
    if type(time) == "function" then
        return time()
    end
    return 0
end

local function printMsg(text)
    if type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[ProfDir]|r " .. tostring(text))
    elseif type(print) == "function" then
        print("[ProfDir] " .. tostring(text))
    end
end

-- ============================================================================
-- Whisper, Status, Location & Formatting Helpers
-- ============================================================================

function NS.BuildWhisperText(crafterName, recipeName)
    local target = tostring(crafterName or "")
    local recipe = (type(recipeName) == "string" and recipeName ~= "") and recipeName or "an item"
    return string.format("/w %s Hey, saw you can craft %s (via ProfDir)", target, recipe)
end

function NS.PrefillWhisper(crafterName, recipeName)
    local text = NS.BuildWhisperText(crafterName, recipeName)
    if type(ChatFrame_OpenChat) == "function" then
        ChatFrame_OpenChat(text)
        return text
    end
    if type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.editBox) == "table" then
        local eb = DEFAULT_CHAT_FRAME.editBox
        if type(eb.Show) == "function" then eb:Show() end
        if type(eb.SetText) == "function" then eb:SetText(text) end
        if type(eb.SetFocus) == "function" then eb:SetFocus() end
    end
    return text
end

function NS.GetCrafterStatus(crafter, now)
    local currentTime = now or nowTime()
    if type(crafter) ~= "table" then
        return "offline", 3
    end

    if crafter.source == "trade" then
        local age = currentTime - (crafter.tradeSeen or 0)
        if age <= NS.TRADE_WINDOW then
            return "trade", 2
        end
        return "offline", 3
    end

    if crafter.online == false then
        return "offline", 3
    end

    local age = currentTime - (crafter.lastSeen or 0)
    if crafter.lastSeen and crafter.lastSeen > 0 and age <= NS.ONLINE_WINDOW then
        return "online", 1
    end
    return "offline", 3
end

function NS.FormatStatusIndicator(status, spotlight)
    local dot
    if status == "online" then
        dot = "|cff00ff00●|r"
    elseif status == "trade" then
        dot = "|cffffbf00●|r"
    else
        dot = "|cff777777●|r"
    end

    if spotlight then
        return "|cffffd700★|r " .. dot
    end
    return dot
end

function NS.GetCrafterLocationInfo(crafter, playerMapID, playerX, playerY)
    if type(crafter) ~= "table" then
        return false, math.huge, "Unknown Zone"
    end

    if crafter.source == "trade" and (not crafter.zoneID or crafter.zoneID == 0) then
        return false, math.huge, "Seen in Trade"
    end

    local z = crafter.zoneID
    if not z or z == 0 then
        if type(crafter.zoneName) == "string" and crafter.zoneName ~= "" then
            return false, math.huge, crafter.zoneName
        end
        return false, math.huge, "Unknown Zone"
    end

    if playerMapID and playerMapID > 0 and z == playerMapID then
        local dx = (crafter.x or 0) - (playerX or 0)
        local dy = (crafter.y or 0) - (playerY or 0)
        local dist = math.sqrt(dx * dx + dy * dy)
        local pct = math.floor(dist * 100 + 0.5)
        return true, dist, string.format("Same Zone (%d%%)", pct)
    end

    if type(crafter.zoneName) == "string" and crafter.zoneName ~= "" then
        return false, math.huge, crafter.zoneName
    end

    local zoneName = "Zone " .. tostring(z)
    if type(C_Map) == "table" and type(C_Map.GetMapInfo) == "function" then
        local info = C_Map.GetMapInfo(z)
        if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            zoneName = info.name
        end
    end
    return false, math.huge, zoneName
end

function NS.FormatReagentsSummary(reagents, highlightQuery)
    if type(reagents) ~= "table" or #reagents == 0 then
        return ""
    end
    local hq = trim(highlightQuery or ""):lower()
    local parts = {}
    for i = 1, #reagents do
        local r = reagents[i]
        if type(r) == "table" and type(r.name) == "string" and r.name ~= "" then
            local token = string.format("%s x%d", r.name, tonumber(r.count) or 1)
            if hq ~= "" and r.name:lower():find(hq, 1, true) then
                token = "|cffffd700" .. token .. "|r"
            end
            parts[#parts + 1] = token
        end
    end
    return table.concat(parts, ", ")
end

function NS.FormatCrafterRow(entry)
    if type(entry) ~= "table" then
        return ""
    end
    local indicator = NS.FormatStatusIndicator(entry.status, entry.isSpotlight)
    local displayName = entry.displayName or (NS.FormatDisplayName and NS.FormatDisplayName(entry.name)) or tostring(entry.name or "")
    if entry.isOffline or entry.status == "offline" then
        return string.format("%s |cff777777%s  (Offline)|r", indicator, displayName)
    elseif entry.status == "trade" then
        return string.format("%s |cffffd27f%s|r  |cffffbf00Seen in Trade|r", indicator, displayName)
    else
        local loc = entry.locationText or "Online"
        local notePart = ""
        if entry.spotlight and type(entry.spotlight.note) == "string" and entry.spotlight.note ~= "" then
            notePart = " |cffffd700(" .. entry.spotlight.note .. ")|r"
        end
        return string.format("%s |cffffffff%s|r%s  |cffaaaaaa%s|r", indicator, displayName, notePart, loc)
    end
end

-- ============================================================================
-- Unified Directory Query Engine (Players, Recipes & Crafting Materials)
-- ============================================================================

local SORT_MODES = { "online_first", "closest", "alpha" }
local SORT_LABELS = {
    online_first = "Sort: Online First",
    closest = "Sort: Closest",
    alpha = "Sort: A-Z",
}

NS.SEARCH_SCOPES = { "all", "recipes", "players", "materials" }

local SEARCH_SCOPE_LABELS = {
    all = "All",
    recipes = "Recipes",
    players = "Players",
    materials = "Crafting Materials",
}

local VALID_SEARCH_SCOPES = {
    all = true,
    recipes = true,
    players = true,
    materials = true,
}

local function normalizeSearchScope(scope)
    if type(scope) ~= "string" then
        return nil
    end
    local s = trim(scope):lower()
    if s == "crafting materials" or s == "reagents" or s == "material" then
        s = "materials"
    elseif s == "recipe" then
        s = "recipes"
    elseif s == "player" or s == "crafters" then
        s = "players"
    end
    if VALID_SEARCH_SCOPES[s] then
        return s
    end
    return nil
end

local uiState = {
    query = "",
    searchScope = "all",
    selectedProfession = nil,
    selectedRecipe = nil,
    onlineOnly = false, -- Default OFF so offline crafters stay visible and grayed out
    sortMode = "online_first",
    linkerOpen = false,
    adminOpen = false,
    linkerRecipeFocused = false,
    lastQueryResult = nil,
    lastCrafterRows = {},
}

NS.UIState = uiState

function NS.GetSearchScope()
    return uiState.searchScope or "all"
end

function NS.GetRecipeCrafters(recipeName, opts)
    opts = type(opts) == "table" and opts or {}
    local shard = NS.GetActiveShard and NS.GetActiveShard() or { crafters = {}, recipes = {} }
    local currentTime = opts.now or nowTime()
    if NS.PruneExpiredTradeCrafters then
        NS.PruneExpiredTradeCrafters(currentTime)
    end

    local targetRecipe = trim(tostring(recipeName or ""))
    if targetRecipe == "" then
        return {}
    end
    local targetLower = targetRecipe:lower()
    local recipeMeta = shard.recipes[targetRecipe]
    local recipeProf = recipeMeta and recipeMeta.profession or nil

    local onlineOnly = opts.onlineOnly == true
    local sortMode = opts.sortMode or "online_first"
    local playerMapID, playerX, playerY = 0, 0, 0
    if NS.GetPlayerLocation then
        playerMapID, playerX, playerY = NS.GetPlayerLocation()
    end

    local rows = {}
    for normName, crafter in pairs(shard.crafters or {}) do
        if type(crafter) == "table" and type(crafter.recipes) == "table" then
            local canCraft = crafter.recipes[targetRecipe] == true
            if not canCraft then
                for rName, enabled in pairs(crafter.recipes) do
                    if enabled and tostring(rName):lower() == targetLower then
                        canCraft = true
                        break
                    end
                end
            end

            if canCraft then
                local status, statusRank = NS.GetCrafterStatus(crafter, currentTime)
                local isOffline = (status == "offline")
                if (not onlineOnly) or (not isOffline) then
                    local isSpot, spotEntry = false, nil
                    if NS.IsCrafterSpotlighted then
                        isSpot, spotEntry = NS.IsCrafterSpotlighted(normName, recipeProf or crafter.profession, currentTime)
                    end
                    local sameZone, distance, locationText = NS.GetCrafterLocationInfo(crafter, playerMapID, playerX, playerY)
                    if isOffline then
                        locationText = "Offline"
                    end
                    local row = {
                        name = normName,
                        displayName = (NS.FormatDisplayName and NS.FormatDisplayName(normName)) or normName,
                        crafter = crafter,
                        status = status,
                        statusRank = statusRank,
                        isOnline = (status == "online"),
                        isTrade = (status == "trade"),
                        isOffline = isOffline,
                        isSpotlight = isSpot,
                        spotlight = spotEntry,
                        sameZone = sameZone,
                        distance = distance,
                        locationText = locationText,
                        canWhisper = not isOffline,
                        colorPrefix = isOffline and "|cff777777" or "|cffffffff",
                    }
                    row.formattedText = NS.FormatCrafterRow(row)
                    rows[#rows + 1] = row
                end
            end
        end
    end

    table.sort(rows, function(a, b)
        if sortMode == "alpha" then
            if a.isOffline ~= b.isOffline then
                return not a.isOffline
            end
            return a.name < b.name
        elseif sortMode == "closest" then
            if a.isOffline ~= b.isOffline then
                return not a.isOffline
            end
            if a.sameZone ~= b.sameZone then
                return a.sameZone
            end
            if a.distance ~= b.distance then
                return a.distance < b.distance
            end
            if a.statusRank ~= b.statusRank then
                return a.statusRank < b.statusRank
            end
            return a.name < b.name
        else
            -- online_first: Spotlight -> Online -> Trade -> Offline -> Closest -> Name
            if a.isOffline ~= b.isOffline then
                return not a.isOffline
            end
            if a.isSpotlight ~= b.isSpotlight then
                return a.isSpotlight
            end
            if a.statusRank ~= b.statusRank then
                return a.statusRank < b.statusRank
            end
            if a.sameZone ~= b.sameZone then
                return a.sameZone
            end
            if a.distance ~= b.distance then
                return a.distance < b.distance
            end
            return a.name < b.name
        end
    end)

    return rows
end

function NS.QueryDirectory(queryOrOpts, extraOpts)
    local opts
    if type(queryOrOpts) == "table" then
        opts = queryOrOpts
    else
        opts = type(extraOpts) == "table" and extraOpts or {}
        if queryOrOpts ~= nil and opts.query == nil then
            opts = {
                query = queryOrOpts,
                scope = opts.scope,
                profession = opts.profession,
                onlineOnly = opts.onlineOnly,
                sortMode = opts.sortMode,
                now = opts.now,
            }
        end
    end

    local shard = NS.GetActiveShard and NS.GetActiveShard() or { crafters = {}, recipes = {} }
    local currentTime = opts.now or nowTime()
    if NS.PruneExpiredTradeCrafters then
        NS.PruneExpiredTradeCrafters(currentTime)
    end
    if NS.PruneExpiredSpotlights then
        NS.PruneExpiredSpotlights(currentTime)
    end

    local q = trim(tostring(opts.query or "")):lower()
    local scope = normalizeSearchScope(opts.scope) or uiState.searchScope or "all"
    local filterProf = opts.profession
    if type(filterProf) == "string" then
        filterProf = trim(filterProf)
        if filterProf == "" or filterProf:lower() == "all" then
            filterProf = nil
        else
            filterProf = (NS.NormalizeProfession and NS.NormalizeProfession(filterProf)) or filterProf
        end
    else
        filterProf = nil
    end

    local onlineOnly = opts.onlineOnly == true
    local sortMode = opts.sortMode or "online_first"

    -- Collect every known recipe across shard.recipes and shard.crafters
    local recipeSet = {}
    for rName, rMeta in pairs(shard.recipes or {}) do
        if type(rMeta) == "table" then
            recipeSet[rName] = rMeta
        end
    end
    for _, crafter in pairs(shard.crafters or {}) do
        if type(crafter) == "table" and type(crafter.recipes) == "table" then
            for rName, enabled in pairs(crafter.recipes) do
                if enabled and not recipeSet[rName] then
                    recipeSet[rName] = {
                        name = rName,
                        profession = crafter.profession or "",
                        reagents = {},
                        addedAt = crafter.lastSeen or 0,
                    }
                end
            end
        end
    end

    local matchedPlayersMap = {}
    local results = {}
    local checkRecipes = (scope == "all" or scope == "recipes")
    local checkMaterials = (scope == "all" or scope == "materials")
    local checkPlayers = (scope == "all" or scope == "players")

    for rName, rMeta in pairs(recipeSet) do
        local prof = rMeta.profession or ""
        local profOk = (filterProf == nil) or (prof:lower() == filterProf:lower())

        if profOk then
            local allCrafters = NS.GetRecipeCrafters(rName, {
                onlineOnly = onlineOnly,
                sortMode = sortMode,
                now = currentTime,
            })

            local onlineCount = 0
            local tradeCount = 0
            for i = 1, #allCrafters do
                if allCrafters[i].isOnline then
                    onlineCount = onlineCount + 1
                elseif allCrafters[i].isTrade then
                    tradeCount = tradeCount + 1
                end
            end

            -- If onlineOnly is enabled, skip recipes with 0 matching visible crafters
            if (not onlineOnly) or (#allCrafters > 0) then
                local matchRecipe = false
                local matchMaterial = false
                local matchPlayer = false
                local matchedMaterialName = nil

                if q == "" then
                    matchRecipe = true
                else
                    -- 1. Match recipe name (and profession when scope == "all")
                    if checkRecipes then
                        if rName:lower():find(q, 1, true) then
                            matchRecipe = true
                        elseif scope == "all" and prof:lower():find(q, 1, true) then
                            matchRecipe = true
                        end
                    end

                    -- 2. Match crafting material name
                    if checkMaterials and type(rMeta.reagents) == "table" then
                        for i = 1, #rMeta.reagents do
                            local mat = rMeta.reagents[i]
                            if type(mat) == "table" and type(mat.name) == "string" and mat.name:lower():find(q, 1, true) then
                                matchMaterial = true
                                matchedMaterialName = mat.name
                                break
                            end
                        end
                    end

                    -- 3. Match any player who crafts this recipe
                    if checkPlayers then
                        for i = 1, #allCrafters do
                            local c = allCrafters[i]
                            if c.name:lower():find(q, 1, true) or c.displayName:lower():find(q, 1, true) then
                                matchPlayer = true
                                matchedPlayersMap[c.name] = c
                            end
                        end
                    end
                end

                if matchRecipe or matchMaterial or matchPlayer then
                    results[#results + 1] = {
                        name = rName,
                        profession = prof,
                        link = rMeta.link,
                        reagents = rMeta.reagents or {},
                        reagentsSummary = NS.FormatReagentsSummary(rMeta.reagents, checkMaterials and q or ""),
                        matchedMaterial = matchedMaterialName,
                        matchReasons = {
                            recipe = matchRecipe,
                            material = matchMaterial,
                            player = matchPlayer,
                        },
                        onlineCount = onlineCount,
                        tradeCount = tradeCount,
                        totalCount = #allCrafters,
                        crafters = allCrafters,
                        addedAt = tonumber(rMeta.addedAt) or 0,
                    }
                end
            end
        end
    end

    table.sort(results, function(a, b)
        if sortMode == "alpha" then
            return a.name < b.name
        end
        if (a.onlineCount > 0) ~= (b.onlineCount > 0) then
            return a.onlineCount > 0
        end
        if a.onlineCount ~= b.onlineCount then
            return a.onlineCount > b.onlineCount
        end
        if a.totalCount ~= b.totalCount then
            return a.totalCount > b.totalCount
        end
        return a.name < b.name
    end)

    local matchedPlayers = {}
    for _, c in pairs(matchedPlayersMap) do
        matchedPlayers[#matchedPlayers + 1] = c
    end
    table.sort(matchedPlayers, function(a, b)
        if a.isOffline ~= b.isOffline then
            return not a.isOffline
        end
        return a.name < b.name
    end)

    return {
        recipes = results,
        matchedPlayers = matchedPlayers,
        totalRecipes = #results,
        scope = scope,
    }
end

-- ============================================================================
-- Wireframe-Exact 3-Column WoW UI (860 x 520)
-- ============================================================================

local mainFrame = nil
local recipeRows = {}
local crafterRows = {}
local linkHookInstalled = false

local function setButtonEnabled(btn, enabled)
    if not btn then
        return
    end
    if enabled then
        if type(btn.Enable) == "function" then
            btn:Enable()
        end
        btn._enabled = true
    else
        if type(btn.Disable) == "function" then
            btn:Disable()
        end
        btn._enabled = false
    end
end

local function createCardFrame(parent, width, height)
    local card = CreateFrame("Frame", nil, parent)
    card:SetSize(width, height)
    if type(card.SetBackdrop) == "function" then
        card:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        if type(card.SetBackdropColor) == "function" then
            card:SetBackdropColor(0.08, 0.08, 0.11, 0.85)
        end
    end
    return card
end

local function createRecipeRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(420, 38)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * 40))

    row.titleText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.titleText:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -2)

    row.countText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.countText:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, -2)

    row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.subText:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 4, 3)

    return row
end

local function createCrafterRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(420, 26)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * 28))

    row.infoText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.infoText:SetPoint("LEFT", row, "LEFT", 4, 0)

    row.whisperBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.whisperBtn:SetSize(72, 20)
    row.whisperBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.whisperBtn:SetText("Whisper")

    return row
end

function NS.HandleInsertedLink(link)
    if type(link) ~= "string" or link == "" then
        return false
    end
    if mainFrame and mainFrame.linkerPanel and mainFrame.linkerPanel:IsShown()
        and mainFrame.linkerRecipeBox and uiState.linkerRecipeFocused
    then
        mainFrame.linkerRecipeBox:SetText(link)
        return true
    end
    return false
end

function NS.InstallLinkHook()
    if linkHookInstalled then
        return true
    end
    if type(ChatEdit_InsertLink) == "function" then
        local origInsertLink = ChatEdit_InsertLink
        ChatEdit_InsertLink = function(link, ...)
            if NS.HandleInsertedLink(link) then
                return true
            end
            return origInsertLink(link, ...)
        end
        linkHookInstalled = true
        return true
    end
    return false
end

function NS.RefreshLeftColumn()
    if not mainFrame then
        return
    end

    -- Highlight active profession button
    if mainFrame.professionsHeaderBtn then
        if uiState.selectedProfession == nil then
            mainFrame.professionsHeaderBtn:SetText("|cffffd700[ Professions ]|r")
        else
            mainFrame.professionsHeaderBtn:SetText("Professions")
        end
    end

    for i = 1, #NS.PROFESSIONS do
        local prof = NS.PROFESSIONS[i]
        local btn = mainFrame.professionButtons and mainFrame.professionButtons[prof]
        if btn then
            if uiState.selectedProfession == prof then
                btn:SetText("|cffffd700▸ " .. prof .. "|r")
            else
                btn:SetText(prof)
            end
        end
    end

    -- Update bottom-left Per-Profession Player Spotlight card
    local card = mainFrame.profSpotlightCard
    if not card then
        return
    end

    local activeProf = uiState.selectedProfession
    local spot = nil
    local headerLabel = "Profession Spotlight"
    if activeProf then
        headerLabel = activeProf .. " Spotlight"
        spot = NS.GetActiveProfessionSpotlight and NS.GetActiveProfessionSpotlight(activeProf)
    else
        -- When viewing All Professions, show first available profession spotlight or Main #3 fallback
        local shard = NS.GetActiveShard and NS.GetActiveShard()
        if shard and type(shard.spotlights) == "table" then
            for i = 1, #NS.PROFESSIONS do
                local s = NS.GetActiveProfessionSpotlight and NS.GetActiveProfessionSpotlight(NS.PROFESSIONS[i])
                if s then
                    spot = s
                    headerLabel = NS.PROFESSIONS[i] .. " Spotlight"
                    break
                end
            end
            if not spot and NS.GetActiveMainSpotlights then
                local mains = NS.GetActiveMainSpotlights()
                spot = mains[3] or mains[1]
                if spot then
                    headerLabel = "Featured Crafter"
                end
            end
        end
    end

    card.titleText:SetText("|cffffd700" .. headerLabel .. "|r")
    card.spotlightData = spot

    if spot then
        local shard = NS.GetActiveShard and NS.GetActiveShard()
        local crafterRec = shard and shard.crafters[spot.norm]
        local status = NS.GetCrafterStatus(crafterRec)
        local indicator = NS.FormatStatusIndicator(status, true)
        local displayName = (NS.FormatDisplayName and NS.FormatDisplayName(spot.norm)) or spot.player
        card.playerText:SetText(indicator .. " " .. displayName)
        card.profText:SetText(spot.profession or activeProf or "")
        card.noteText:SetText(spot.note or "")
        setButtonEnabled(card.actionBtn, true)
        card.actionBtn:SetScript("OnClick", function()
            if status ~= "offline" then
                NS.PrefillWhisper(spot.norm, spot.profession)
            else
                uiState.searchScope = "all"
                uiState.query = displayName
                if mainFrame.searchBox then
                    mainFrame.searchBox:SetText(displayName)
                end
                NS.RefreshDirectory()
            end
        end)
    else
        card.playerText:SetText("|cff777777No spotlight set|r")
        card.profText:SetText(activeProf or "Select a profession")
        card.noteText:SetText("")
        setButtonEnabled(card.actionBtn, false)
        card.actionBtn:SetScript("OnClick", nil)
    end
end

function NS.RefreshRightColumn()
    if not mainFrame then
        return
    end

    -- 1. Spot Light — New Recipes card
    local newRecipes = NS.GetNewRecipesSpotlight and NS.GetNewRecipesSpotlight(4) or {}
    mainFrame.lastNewRecipes = newRecipes
    if mainFrame.newRecipeButtons then
        for i = 1, 4 do
            local btn = mainFrame.newRecipeButtons[i]
            local item = newRecipes[i]
            if btn then
                if item then
                    local profTag = (item.profession and item.profession ~= "") and (" |cffaaaaaa(" .. item.profession .. ")|r") or ""
                    btn:SetText("• " .. item.name .. profTag)
                    btn.recipeName = item.name
                    btn:SetScript("OnClick", function()
                        uiState.selectedProfession = nil
                        uiState.query = ""
                        if mainFrame.searchBox then
                            mainFrame.searchBox:SetText("")
                        end
                        NS.SelectRecipe(item.name)
                    end)
                    btn:Show()
                else
                    btn.recipeName = nil
                    btn:SetText("")
                    btn:Hide()
                end
            end
        end
    end

    -- 2. Main Spot Light #1, #2, #3 cards
    local mains = NS.GetActiveMainSpotlights and NS.GetActiveMainSpotlights() or {}
    mainFrame.lastMainSpotlights = mains
    local shard = NS.GetActiveShard and NS.GetActiveShard()
    if mainFrame.mainSpotlightCards then
        for slot = 1, 3 do
            local card = mainFrame.mainSpotlightCards[slot]
            local spot = mains[slot]
            if card then
                card.spotlightData = spot
                if spot then
                    local crafterRec = shard and shard.crafters[spot.norm]
                    local status = NS.GetCrafterStatus(crafterRec)
                    local indicator = NS.FormatStatusIndicator(status, true)
                    local displayName = (NS.FormatDisplayName and NS.FormatDisplayName(spot.norm)) or spot.player
                    local topStr = ""
                    if type(spot.topRecipes) == "table" and #spot.topRecipes > 0 then
                        topStr = table.concat(spot.topRecipes, ", ")
                    elseif type(spot.note) == "string" and spot.note ~= "" then
                        topStr = spot.note
                    end

                    card.playerText:SetText(indicator .. " " .. displayName)
                    card.profText:SetText("|cff88ccff" .. tostring(spot.profession or "") .. "|r")
                    card.topRecipesText:SetText(topStr ~= "" and ("Top: " .. topStr) or "")
                    card:SetScript("OnClick", function(_, button)
                        if button == "RightButton" and status ~= "offline" then
                            NS.PrefillWhisper(spot.norm, spot.profession)
                        else
                            uiState.selectedProfession = nil
                            uiState.searchScope = "all"
                            uiState.query = displayName
                            if mainFrame.searchBox then
                                mainFrame.searchBox:SetText(displayName)
                            end
                            NS.RefreshDirectory()
                        end
                    end)
                else
                    card.playerText:SetText("|cff777777Open Slot|r")
                    card.profText:SetText("")
                    card.topRecipesText:SetText("")
                    card:SetScript("OnClick", nil)
                end
            end
        end
    end
end

function NS.RefreshSelectedRecipeCrafters(recipeEntry)
    if not mainFrame then
        return {}
    end

    local selectedName = recipeEntry and recipeEntry.name or uiState.selectedRecipe
    local shard = NS.GetActiveShard and NS.GetActiveShard() or { recipes = {} }
    local meta = selectedName and shard.recipes[selectedName] or nil

    if not selectedName or selectedName == "" then
        if mainFrame.selectedRecipeHeader then
            mainFrame.selectedRecipeHeader:SetText("|cffaaaaaaSelect a recipe above to view all crafters|r")
        end
        if mainFrame.selectedMaterialsText then
            mainFrame.selectedMaterialsText:SetText("")
        end
        for i = 1, #crafterRows do
            crafterRows[i]:Hide()
        end
        uiState.lastCrafterRows = {}
        return {}
    end

    local prof = (recipeEntry and recipeEntry.profession) or (meta and meta.profession) or ""
    local reagents = (recipeEntry and recipeEntry.reagents) or (meta and meta.reagents) or {}
    local matsSummary = NS.FormatReagentsSummary(reagents, uiState.query)

    if mainFrame.selectedRecipeHeader then
        local profTag = (prof ~= "") and ("  |cff88ccff[" .. prof .. "]|r") or ""
        mainFrame.selectedRecipeHeader:SetText("|cffffd700" .. selectedName .. "|r" .. profTag)
    end
    if mainFrame.selectedMaterialsText then
        mainFrame.selectedMaterialsText:SetText(matsSummary ~= "" and ("Materials: " .. matsSummary) or "Materials: (not listed)")
    end

    local rows = (recipeEntry and recipeEntry.crafters) or NS.GetRecipeCrafters(selectedName, {
        onlineOnly = uiState.onlineOnly,
        sortMode = uiState.sortMode,
    })

    for i = 1, #rows do
        local entry = rows[i]
        local row = crafterRows[i]
        if not row then
            row = createCrafterRow(mainFrame.crafterContent, i)
            crafterRows[i] = row
        end
        row.infoText:SetText(entry.formattedText)
        row.entryData = entry
        setButtonEnabled(row.whisperBtn, entry.canWhisper)
        if entry.canWhisper then
            local target = entry.name
            local rName = selectedName
            row.whisperBtn:SetText("Whisper")
            row.whisperBtn:SetScript("OnClick", function()
                NS.PrefillWhisper(target, rName)
            end)
        else
            row.whisperBtn:SetText("|cff777777Offline|r")
            row.whisperBtn:SetScript("OnClick", nil)
        end
        row:Show()
    end

    for i = #rows + 1, #crafterRows do
        crafterRows[i]:Hide()
    end

    if mainFrame.crafterContent and type(mainFrame.crafterContent.SetHeight) == "function" then
        mainFrame.crafterContent:SetHeight(math.max(1, #rows * 28))
    end

    uiState.lastCrafterRows = rows
    mainFrame.lastCrafterRows = rows
    return rows
end

function NS.RefreshDirectory()
    if not mainFrame then
        return { recipes = {}, matchedPlayers = {}, totalRecipes = 0 }
    end

    -- Keep shard title badge fresh
    if mainFrame.TitleText and NS.FormatShardLabel then
        mainFrame.TitleText:SetText("ProfDir — " .. NS.FormatShardLabel())
    end

    -- Filter & Search Scope bar labels
    if mainFrame.searchScopeBtn then
        local lbl = SEARCH_SCOPE_LABELS[uiState.searchScope or "all"] or "All"
        mainFrame.searchScopeBtn:SetText(lbl .. " ▾")
    end
    if mainFrame.onlineOnlyBtn then
        mainFrame.onlineOnlyBtn:SetText(uiState.onlineOnly and "Online Only: ON" or "Online Only: OFF")
    end
    if mainFrame.sortBtn then
        mainFrame.sortBtn:SetText(SORT_LABELS[uiState.sortMode] or "Sort: Online First")
    end

    local query = uiState.query or ""
    if mainFrame.searchBox and type(mainFrame.searchBox.GetText) == "function" then
        query = mainFrame.searchBox:GetText() or ""
        uiState.query = query
    end

    local result = NS.QueryDirectory({
        query = query,
        scope = uiState.searchScope,
        profession = uiState.selectedProfession,
        onlineOnly = uiState.onlineOnly,
        sortMode = uiState.sortMode,
    })
    uiState.lastQueryResult = result
    mainFrame.lastQueryResult = result

    local selectedEntry = nil
    if uiState.selectedRecipe then
        for i = 1, #result.recipes do
            if result.recipes[i].name == uiState.selectedRecipe then
                selectedEntry = result.recipes[i]
                break
            end
        end
    end
    if not selectedEntry and #result.recipes > 0 then
        -- Auto-select top match when searching or when previous selection is absent
        selectedEntry = result.recipes[1]
        uiState.selectedRecipe = selectedEntry.name
    elseif #result.recipes == 0 then
        uiState.selectedRecipe = nil
    end

    for i = 1, #result.recipes do
        local item = result.recipes[i]
        local row = recipeRows[i]
        if not row then
            row = createRecipeRow(mainFrame.recipeContent, i)
            recipeRows[i] = row
        end

        local isSelected = (selectedEntry and selectedEntry.name == item.name)
        local prefix = isSelected and "|cffffd700▸ |r" or ""
        local profTag = (item.profession ~= "") and (" |cff88ccff[" .. item.profession .. "]|r") or ""
        row.titleText:SetText(prefix .. item.name .. profTag)

        local countColor = (item.onlineCount > 0) and "|cff00ff00" or "|cff777777"
        row.countText:SetText(string.format("%s%d|r / %d", countColor, item.onlineCount, item.totalCount))

        local sub = item.reagentsSummary ~= "" and item.reagentsSummary or "No materials recorded"
        row.subText:SetText("|cffbbbbbb" .. sub .. "|r")

        row.recipeData = item
        row:SetScript("OnClick", function()
            NS.SelectRecipe(item.name)
        end)
        row:Show()
    end

    for i = #result.recipes + 1, #recipeRows do
        recipeRows[i]:Hide()
    end

    if mainFrame.recipeContent and type(mainFrame.recipeContent.SetHeight) == "function" then
        mainFrame.recipeContent:SetHeight(math.max(1, #result.recipes * 40))
    end

    NS.RefreshSelectedRecipeCrafters(selectedEntry)
    NS.RefreshLeftColumn()
    NS.RefreshRightColumn()

    return result
end

-- ============================================================================
-- Interactive State Transitions
-- ============================================================================

function NS.SetSearchScope(scope)
    local norm = normalizeSearchScope(scope)
    if not norm then
        return false, uiState.searchScope
    end
    uiState.searchScope = norm
    if mainFrame and mainFrame.searchScopeMenu then
        mainFrame.searchScopeMenu:Hide()
    end
    if mainFrame and mainFrame.searchScopeBtn then
        mainFrame.searchScopeBtn:SetText((SEARCH_SCOPE_LABELS[norm] or "All") .. " ▾")
    end
    NS.RefreshDirectory()
    return true, norm
end

function NS.SelectProfession(prof)
    if prof == nil or prof == "" or tostring(prof):lower() == "all" then
        uiState.selectedProfession = nil
    else
        uiState.selectedProfession = (NS.NormalizeProfession and NS.NormalizeProfession(prof)) or tostring(prof)
    end
    uiState.selectedRecipe = nil
    return NS.RefreshDirectory()
end

function NS.SelectRecipe(recipeName)
    local clean = trim(tostring(recipeName or ""))
    if clean == "" then
        uiState.selectedRecipe = nil
    else
        uiState.selectedRecipe = clean
    end
    return NS.RefreshDirectory()
end

function NS.SetOnlineOnly(flag)
    uiState.onlineOnly = (flag == true)
    return NS.RefreshDirectory()
end

function NS.CycleSortMode()
    local nextIdx = 1
    for i = 1, #SORT_MODES do
        if SORT_MODES[i] == uiState.sortMode then
            nextIdx = (i % #SORT_MODES) + 1
            break
        end
    end
    uiState.sortMode = SORT_MODES[nextIdx]
    NS.RefreshDirectory()
    return uiState.sortMode
end

function NS.ToggleLinkerPanel(forceState)
    if not mainFrame or not mainFrame.linkerPanel then
        return false
    end
    local open = (forceState ~= nil) and (forceState == true) or (not uiState.linkerOpen)
    uiState.linkerOpen = open
    if open then
        uiState.adminOpen = false
        if mainFrame.adminPanel then mainFrame.adminPanel:Hide() end
        mainFrame.centerDirPanel:Hide()
        mainFrame.linkerPanel:Show()
        if mainFrame.linkerProfBox and uiState.selectedProfession then
            mainFrame.linkerProfBox:SetText(uiState.selectedProfession)
        end
    else
        mainFrame.linkerPanel:Hide()
        mainFrame.centerDirPanel:Show()
        NS.RefreshDirectory()
    end
    return uiState.linkerOpen
end

function NS.ToggleAdminPanel(forceState)
    if not mainFrame or not mainFrame.adminPanel then
        return false
    end
    if not NS.IsLocalAdmin or not NS.IsLocalAdmin() then
        return false
    end
    local open = (forceState ~= nil) and (forceState == true) or (not uiState.adminOpen)
    uiState.adminOpen = open
    if open then
        uiState.linkerOpen = false
        if mainFrame.linkerPanel then mainFrame.linkerPanel:Hide() end
        mainFrame.centerDirPanel:Hide()
        mainFrame.adminPanel:Show()
    else
        mainFrame.adminPanel:Hide()
        mainFrame.centerDirPanel:Show()
        NS.RefreshDirectory()
    end
    return uiState.adminOpen
end

-- ============================================================================
-- Frame Construction (860 x 520 Wireframe 3-Column Layout)
-- ============================================================================

function NS.BuildUI(forceRebuild)
    if mainFrame and not forceRebuild then
        return mainFrame
    end

    recipeRows = {}
    crafterRows = {}
    uiState.linkerOpen = false
    uiState.adminOpen = false
    uiState.linkerRecipeFocused = false

    local f = CreateFrame("Frame", "ProfDirFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(860, 520)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        if type(self.StartMoving) == "function" then
            self:StartMoving()
        end
    end)
    f:SetScript("OnDragStop", function(self)
        if type(self.StopMovingOrSizing) == "function" then
            self:StopMovingOrSizing()
        end
    end)

    local shardTitle = "ProfDir — " .. ((NS.FormatShardLabel and NS.FormatShardLabel()) or "Normal • Horde")
    if f.TitleText and type(f.TitleText.SetText) == "function" then
        f.TitleText:SetText(shardTitle)
    else
        local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", f, "TOP", 0, -6)
        title:SetText(shardTitle)
        f.TitleText = title
    end

    -- ========================================================================
    -- LEFT COLUMN (170px): Professions Header + 7 Buttons + Per-Prof Spotlight
    -- ========================================================================
    f.leftColumn = CreateFrame("Frame", nil, f)
    f.leftColumn:SetSize(170, 476)
    f.leftColumn:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -32)

    f.professionsHeaderBtn = CreateFrame("Button", nil, f.leftColumn, "UIPanelButtonTemplate")
    f.professionsHeaderBtn:SetSize(170, 26)
    f.professionsHeaderBtn:SetPoint("TOPLEFT", f.leftColumn, "TOPLEFT", 0, 0)
    f.professionsHeaderBtn:SetText("Professions")
    f.professionsHeaderBtn:SetScript("OnClick", function()
        NS.SelectProfession(nil)
    end)

    f.professionButtons = {}
    for i = 1, #NS.PROFESSIONS do
        local profName = NS.PROFESSIONS[i]
        local btn = CreateFrame("Button", nil, f.leftColumn, "UIPanelButtonTemplate")
        btn:SetSize(170, 26)
        btn:SetPoint("TOPLEFT", f.leftColumn, "TOPLEFT", 0, -(i * 28))
        btn:SetText(profName)
        btn:SetScript("OnClick", function()
            NS.SelectProfession(profName)
        end)
        f.professionButtons[profName] = btn
        f.professionButtons[i] = btn
    end

    -- Bottom-left Per-Profession Player Spotlight card
    f.profSpotlightCard = createCardFrame(f.leftColumn, 170, 148)
    f.profSpotlightCard:SetPoint("BOTTOMLEFT", f.leftColumn, "BOTTOMLEFT", 0, 0)

    f.profSpotlightCard.titleText = f.profSpotlightCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.profSpotlightCard.titleText:SetPoint("TOPLEFT", f.profSpotlightCard, "TOPLEFT", 8, -8)

    f.profSpotlightCard.playerText = f.profSpotlightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.profSpotlightCard.playerText:SetPoint("TOPLEFT", f.profSpotlightCard.titleText, "BOTTOMLEFT", 0, -8)

    f.profSpotlightCard.profText = f.profSpotlightCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.profSpotlightCard.profText:SetPoint("TOPLEFT", f.profSpotlightCard.playerText, "BOTTOMLEFT", 0, -4)

    f.profSpotlightCard.noteText = f.profSpotlightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.profSpotlightCard.noteText:SetPoint("TOPLEFT", f.profSpotlightCard.profText, "BOTTOMLEFT", 0, -6)

    f.profSpotlightCard.actionBtn = CreateFrame("Button", nil, f.profSpotlightCard, "UIPanelButtonTemplate")
    f.profSpotlightCard.actionBtn:SetSize(150, 22)
    f.profSpotlightCard.actionBtn:SetPoint("BOTTOM", f.profSpotlightCard, "BOTTOM", 0, 8)
    f.profSpotlightCard.actionBtn:SetText("Whisper / Inspect")

    -- ========================================================================
    -- CENTER COLUMN (450px): [Scope ▾][ Search ] + Filter Options + Main Content
    -- ========================================================================
    f.centerColumn = CreateFrame("Frame", nil, f)
    f.centerColumn:SetSize(450, 476)
    f.centerColumn:SetPoint("TOPLEFT", f.leftColumn, "TOPRIGHT", 10, 0)

    -- Search Scope Dropdown Menu attached directly to the LEFT edge of Search box
    f.searchScopeBtn = CreateFrame("Button", nil, f.centerColumn, "UIPanelButtonTemplate")
    f.searchScopeBtn:SetSize(128, 24)
    f.searchScopeBtn:SetPoint("TOPLEFT", f.centerColumn, "TOPLEFT", 0, -2)
    f.searchScopeBtn:SetText((SEARCH_SCOPE_LABELS[uiState.searchScope or "all"] or "All") .. " ▾")

    f.searchBox = CreateFrame("EditBox", nil, f.centerColumn, "InputBoxTemplate")
    f.searchBox:SetSize(318, 24)
    f.searchBox:SetPoint("LEFT", f.searchScopeBtn, "RIGHT", 4, 0)
    f.searchBox:SetAutoFocus(false)
    f.searchBox:SetScript("OnTextChanged", function()
        NS.RefreshDirectory()
    end)

    f.searchScopeMenu = createCardFrame(f.centerColumn, 148, 96)
    f.searchScopeMenu:SetPoint("TOPLEFT", f.searchScopeBtn, "BOTTOMLEFT", 0, -2)
    if type(f.searchScopeMenu.SetFrameStrata) == "function" then
        f.searchScopeMenu:SetFrameStrata("DIALOG")
    end
    f.searchScopeMenu:Hide()

    f.searchScopeOptionButtons = {}
    for i = 1, #NS.SEARCH_SCOPES do
        local scopeKey = NS.SEARCH_SCOPES[i]
        local scopeLabel = SEARCH_SCOPE_LABELS[scopeKey]
        local optBtn = CreateFrame("Button", nil, f.searchScopeMenu, "UIPanelButtonTemplate")
        optBtn:SetSize(136, 20)
        optBtn:SetPoint("TOPLEFT", f.searchScopeMenu, "TOPLEFT", 6, -(6 + (i - 1) * 21))
        optBtn:SetText(scopeLabel)
        optBtn.scopeKey = scopeKey
        optBtn:SetScript("OnClick", function()
            NS.SetSearchScope(scopeKey)
        end)
        f.searchScopeOptionButtons[scopeKey] = optBtn
        f.searchScopeOptionButtons[i] = optBtn
    end

    f.searchScopeBtn:SetScript("OnClick", function()
        if f.searchScopeMenu:IsShown() then
            f.searchScopeMenu:Hide()
        else
            f.searchScopeMenu:Show()
        end
    end)

    -- Filter Options bar directly below Search
    f.filterBar = CreateFrame("Frame", nil, f.centerColumn)
    f.filterBar:SetSize(450, 28)
    f.filterBar:SetPoint("TOPLEFT", f.centerColumn, "TOPLEFT", 0, -32)

    f.onlineOnlyBtn = CreateFrame("Button", nil, f.filterBar, "UIPanelButtonTemplate")
    f.onlineOnlyBtn:SetSize(112, 22)
    f.onlineOnlyBtn:SetPoint("LEFT", f.filterBar, "LEFT", 0, 0)
    f.onlineOnlyBtn:SetText("Online Only: OFF")
    f.onlineOnlyBtn:SetScript("OnClick", function()
        NS.SetOnlineOnly(not uiState.onlineOnly)
    end)

    f.sortBtn = CreateFrame("Button", nil, f.filterBar, "UIPanelButtonTemplate")
    f.sortBtn:SetSize(124, 22)
    f.sortBtn:SetPoint("LEFT", f.onlineOnlyBtn, "RIGHT", 6, 0)
    f.sortBtn:SetText("Sort: Online First")
    f.sortBtn:SetScript("OnClick", function()
        NS.CycleSortMode()
    end)

    f.linkerToggleBtn = CreateFrame("Button", nil, f.filterBar, "UIPanelButtonTemplate")
    f.linkerToggleBtn:SetSize(102, 22)
    f.linkerToggleBtn:SetPoint("LEFT", f.sortBtn, "RIGHT", 6, 0)
    f.linkerToggleBtn:SetText("+ Link Recipe")
    f.linkerToggleBtn:SetScript("OnClick", function()
        NS.ToggleLinkerPanel()
    end)

    -- Main Center Directory Panel (Recipes List + Selected Recipe Crafters)
    f.centerDirPanel = CreateFrame("Frame", nil, f.centerColumn)
    f.centerDirPanel:SetSize(450, 410)
    f.centerDirPanel:SetPoint("TOPLEFT", f.filterBar, "BOTTOMLEFT", 0, -4)

    f.recipeScroll = CreateFrame("ScrollFrame", nil, f.centerDirPanel, "UIPanelScrollFrameTemplate")
    f.recipeScroll:SetSize(424, 198)
    f.recipeScroll:SetPoint("TOPLEFT", f.centerDirPanel, "TOPLEFT", 0, 0)

    f.recipeContent = CreateFrame("Frame", nil, f.recipeScroll)
    f.recipeContent:SetSize(420, 198)
    if type(f.recipeScroll.SetScrollChild) == "function" then
        f.recipeScroll:SetScrollChild(f.recipeContent)
    end

    f.crafterSection = createCardFrame(f.centerDirPanel, 450, 204)
    f.crafterSection:SetPoint("BOTTOMLEFT", f.centerDirPanel, "BOTTOMLEFT", 0, 0)

    f.selectedRecipeHeader = f.crafterSection:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.selectedRecipeHeader:SetPoint("TOPLEFT", f.crafterSection, "TOPLEFT", 8, -8)

    f.selectedMaterialsText = f.crafterSection:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.selectedMaterialsText:SetPoint("TOPLEFT", f.selectedRecipeHeader, "BOTTOMLEFT", 0, -4)

    f.crafterScroll = CreateFrame("ScrollFrame", nil, f.crafterSection, "UIPanelScrollFrameTemplate")
    f.crafterScroll:SetSize(416, 146)
    f.crafterScroll:SetPoint("TOPLEFT", f.crafterSection, "TOPLEFT", 6, -46)

    f.crafterContent = CreateFrame("Frame", nil, f.crafterScroll)
    f.crafterContent:SetSize(412, 146)
    if type(f.crafterScroll.SetScrollChild) == "function" then
        f.crafterScroll:SetScrollChild(f.crafterContent)
    end

    -- Inline "+ Link Recipe" Panel (Shift-click aware)
    f.linkerPanel = createCardFrame(f.centerColumn, 450, 410)
    f.linkerPanel:SetPoint("TOPLEFT", f.filterBar, "BOTTOMLEFT", 0, -4)
    f.linkerPanel:Hide()

    local linkerHeader = f.linkerPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    linkerHeader:SetPoint("TOPLEFT", f.linkerPanel, "TOPLEFT", 10, -10)
    linkerHeader:SetText("Link Recipe (Shift-click item/spell link or type name)")

    local lRecLbl = f.linkerPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lRecLbl:SetPoint("TOPLEFT", linkerHeader, "BOTTOMLEFT", 0, -12)
    lRecLbl:SetText("Recipe Name or Shift-Click Link:")

    f.linkerRecipeBox = CreateFrame("EditBox", nil, f.linkerPanel, "InputBoxTemplate")
    f.linkerRecipeBox:SetSize(420, 22)
    f.linkerRecipeBox:SetPoint("TOPLEFT", lRecLbl, "BOTTOMLEFT", 4, -4)
    f.linkerRecipeBox:SetAutoFocus(false)
    f.linkerRecipeBox:SetScript("OnEditFocusGained", function()
        uiState.linkerRecipeFocused = true
    end)
    f.linkerRecipeBox:SetScript("OnEditFocusLost", function()
        uiState.linkerRecipeFocused = false
    end)

    local lProfLbl = f.linkerPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lProfLbl:SetPoint("TOPLEFT", f.linkerRecipeBox, "BOTTOMLEFT", -4, -10)
    lProfLbl:SetText("Profession (Alchemy, Blacksmithing, Enchanting, ...):")

    f.linkerProfBox = CreateFrame("EditBox", nil, f.linkerPanel, "InputBoxTemplate")
    f.linkerProfBox:SetSize(220, 22)
    f.linkerProfBox:SetPoint("TOPLEFT", lProfLbl, "BOTTOMLEFT", 4, -4)
    f.linkerProfBox:SetAutoFocus(false)
    f.linkerProfBox:SetText("Blacksmithing")

    local lMatLbl = f.linkerPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lMatLbl:SetPoint("TOPLEFT", f.linkerProfBox, "BOTTOMLEFT", -4, -10)
    lMatLbl:SetText("Crafting Materials (e.g. Arcanite Bar x12, Thorium Bar x80):")

    f.linkerMatsBox = CreateFrame("EditBox", nil, f.linkerPanel, "InputBoxTemplate")
    f.linkerMatsBox:SetSize(420, 22)
    f.linkerMatsBox:SetPoint("TOPLEFT", lMatLbl, "BOTTOMLEFT", 4, -4)
    f.linkerMatsBox:SetAutoFocus(false)

    f.linkerAddBtn = CreateFrame("Button", nil, f.linkerPanel, "UIPanelButtonTemplate")
    f.linkerAddBtn:SetSize(130, 24)
    f.linkerAddBtn:SetPoint("TOPLEFT", f.linkerMatsBox, "BOTTOMLEFT", -4, -14)
    f.linkerAddBtn:SetText("Add & Publish")
    f.linkerAddBtn:SetScript("OnClick", function()
        local recInput = f.linkerRecipeBox:GetText() or ""
        local profInput = f.linkerProfBox:GetText() or ""
        local matsInput = f.linkerMatsBox:GetText() or ""
        local ok, res = NS.LinkRecipe(recInput, profInput, matsInput)
        if ok then
            f.linkerRecipeBox:SetText("")
            f.linkerMatsBox:SetText("")
            printMsg("Linked and published recipe: " .. tostring(res.name))
            NS.ToggleLinkerPanel(false)
            NS.SelectRecipe(res.name)
        else
            printMsg(res or "Failed to link recipe.")
        end
    end)

    f.linkerScanBtn = CreateFrame("Button", nil, f.linkerPanel, "UIPanelButtonTemplate")
    f.linkerScanBtn:SetSize(110, 24)
    f.linkerScanBtn:SetPoint("LEFT", f.linkerAddBtn, "RIGHT", 10, 0)
    f.linkerScanBtn:SetText("Scan Open")
    f.linkerScanBtn:SetScript("OnClick", function()
        local queued = NS.ScanOpenProfession(false)
        printMsg("Scanned open profession (" .. tostring(queued) .. " delta packet(s) queued).")
        NS.ToggleLinkerPanel(false)
    end)

    -- Inline Admin Spotlights & Snapshot Panel: CREATED ONLY WHEN NS.IsLocalAdmin() IS TRUE
    if NS.IsLocalAdmin and NS.IsLocalAdmin() then
        f.adminToggleBtn = CreateFrame("Button", nil, f.filterBar, "UIPanelButtonTemplate")
        f.adminToggleBtn:SetSize(88, 22)
        f.adminToggleBtn:SetPoint("LEFT", f.linkerToggleBtn, "RIGHT", 6, 0)
        f.adminToggleBtn:SetText("Admin")
        f.adminToggleBtn:SetScript("OnClick", function()
            NS.ToggleAdminPanel()
        end)

        f.adminPanel = createCardFrame(f.centerColumn, 450, 410)
        f.adminPanel:SetPoint("TOPLEFT", f.filterBar, "BOTTOMLEFT", 0, -4)
        f.adminPanel:Hide()

        local adminHeader = f.adminPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        adminHeader:SetPoint("TOPLEFT", f.adminPanel, "TOPLEFT", 10, -10)
        adminHeader:SetText("Admin Spotlights & Snapshot Hub (" .. ((NS.FormatShardLabel and NS.FormatShardLabel()) or "") .. ")")

        -- Main Spotlight #1-#3 controls
        local mLbl = f.adminPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        mLbl:SetPoint("TOPLEFT", adminHeader, "BOTTOMLEFT", 0, -10)
        mLbl:SetText("Main Spotlight (Slot 1-3 | Player | Profession | Top Recipes):")

        f.adminMainSlotBox = CreateFrame("EditBox", nil, f.adminPanel, "InputBoxTemplate")
        f.adminMainSlotBox:SetSize(32, 20)
        f.adminMainSlotBox:SetPoint("TOPLEFT", mLbl, "BOTTOMLEFT", 4, -4)
        f.adminMainSlotBox:SetAutoFocus(false)
        f.adminMainSlotBox:SetText("1")

        f.adminMainPlayerBox = CreateFrame("EditBox", nil, f.adminPanel, "InputBoxTemplate")
        f.adminMainPlayerBox:SetSize(110, 20)
        f.adminMainPlayerBox:SetPoint("LEFT", f.adminMainSlotBox, "RIGHT", 8, 0)
        f.adminMainPlayerBox:SetAutoFocus(false)

        f.adminMainProfBox = CreateFrame("EditBox", nil, f.adminPanel, "InputBoxTemplate")
        f.adminMainProfBox:SetSize(100, 20)
        f.adminMainProfBox:SetPoint("LEFT", f.adminMainPlayerBox, "RIGHT", 8, 0)
        f.adminMainProfBox:SetAutoFocus(false)

        f.adminMainTopBox = CreateFrame("EditBox", nil, f.adminPanel, "InputBoxTemplate")
        f.adminMainTopBox:SetSize(150, 20)
        f.adminMainTopBox:SetPoint("LEFT", f.adminMainProfBox, "RIGHT", 8, 0)
        f.adminMainTopBox:SetAutoFocus(false)

        f.adminMainNoteBox = CreateFrame("EditBox", nil, f.adminPanel, "InputBoxTemplate")
        f.adminMainNoteBox:SetSize(290, 20)
        f.adminMainNoteBox:SetPoint("TOPLEFT", f.adminMainSlotBox, "BOTTOMLEFT", 0, -6)
        f.adminMainNoteBox:SetAutoFocus(false)

        f.adminMainSaveBtn = CreateFrame("Button", nil, f.adminPanel, "UIPanelButtonTemplate")
        f.adminMainSaveBtn:SetSize(116, 20)
        f.adminMainSaveBtn:SetPoint("LEFT", f.adminMainNoteBox, "RIGHT", 8, 0)
        f.adminMainSaveBtn:SetText("Set Main Slot")
        f.adminMainSaveBtn:SetScript("OnClick", function()
            local slot = tonumber(f.adminMainSlotBox:GetText()) or 1
            local player = trim(f.adminMainPlayerBox:GetText() or "")
            local ok, err = NS.SetMainSpotlight(slot, player ~= "" and {
                player = player,
                profession = f.adminMainProfBox:GetText() or "",
                topRecipes = f.adminMainTopBox:GetText() or "",
                note = f.adminMainNoteBox:GetText() or "",
                expires = 0,
            } or nil)
            if ok then
                printMsg("Updated Main Spotlight #" .. tostring(slot) .. ".")
                NS.RefreshRightColumn()
            else
                printMsg(err or "Failed to set Main Spotlight.")
            end
        end)

        -- Per-Profession Spotlight controls
        local pLbl = f.adminPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        pLbl:SetPoint("TOPLEFT", f.adminMainNoteBox, "BOTTOMLEFT", -4, -14)
        pLbl:SetText("Per-Profession Spotlight (Profession | Player | Note):")

        f.adminProfNameBox = CreateFrame("EditBox", nil, f.adminPanel, "InputBoxTemplate")
        f.adminProfNameBox:SetSize(110, 20)
        f.adminProfNameBox:SetPoint("TOPLEFT", pLbl, "BOTTOMLEFT", 4, -4)
        f.adminProfNameBox:SetAutoFocus(false)
        f.adminProfNameBox:SetText("Blacksmithing")

        f.adminProfPlayerBox = CreateFrame("EditBox", nil, f.adminPanel, "InputBoxTemplate")
        f.adminProfPlayerBox:SetSize(110, 20)
        f.adminProfPlayerBox:SetPoint("LEFT", f.adminProfNameBox, "RIGHT", 8, 0)
        f.adminProfPlayerBox:SetAutoFocus(false)

        f.adminProfNoteBox = CreateFrame("EditBox", nil, f.adminPanel, "InputBoxTemplate")
        f.adminProfNoteBox:SetSize(180, 20)
        f.adminProfNoteBox:SetPoint("LEFT", f.adminProfPlayerBox, "RIGHT", 8, 0)
        f.adminProfNoteBox:SetAutoFocus(false)

        f.adminProfSaveBtn = CreateFrame("Button", nil, f.adminPanel, "UIPanelButtonTemplate")
        f.adminProfSaveBtn:SetSize(140, 20)
        f.adminProfSaveBtn:SetPoint("TOPLEFT", f.adminProfNameBox, "BOTTOMLEFT", -4, -6)
        f.adminProfSaveBtn:SetText("Set Prof Spotlight")
        f.adminProfSaveBtn:SetScript("OnClick", function()
            local prof = trim(f.adminProfNameBox:GetText() or "")
            local player = trim(f.adminProfPlayerBox:GetText() or "")
            local ok, err = NS.SetProfessionSpotlight(prof, player ~= "" and {
                player = player,
                note = f.adminProfNoteBox:GetText() or "",
                expires = 0,
            } or nil)
            if ok then
                printMsg("Updated " .. prof .. " Spotlight.")
                NS.RefreshLeftColumn()
            else
                printMsg(err or "Failed to set Profession Spotlight.")
            end
        end)

        -- New Recipes Spotlight controls
        local nLbl = f.adminPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nLbl:SetPoint("TOPLEFT", f.adminProfSaveBtn, "BOTTOMLEFT", 0, -14)
        nLbl:SetText("New Recipes Spotlight (comma-separated recipe names):")

        f.adminNewRecipesBox = CreateFrame("EditBox", nil, f.adminPanel, "InputBoxTemplate")
        f.adminNewRecipesBox:SetSize(290, 20)
        f.adminNewRecipesBox:SetPoint("TOPLEFT", nLbl, "BOTTOMLEFT", 4, -4)
        f.adminNewRecipesBox:SetAutoFocus(false)

        f.adminNewRecipesSaveBtn = CreateFrame("Button", nil, f.adminPanel, "UIPanelButtonTemplate")
        f.adminNewRecipesSaveBtn:SetSize(116, 20)
        f.adminNewRecipesSaveBtn:SetPoint("LEFT", f.adminNewRecipesBox, "RIGHT", 8, 0)
        f.adminNewRecipesSaveBtn:SetText("Set New Recipes")
        f.adminNewRecipesSaveBtn:SetScript("OnClick", function()
            local raw = f.adminNewRecipesBox:GetText() or ""
            local list = {}
            for part in raw:gmatch("[^,;]+") do
                local s = trim(part)
                if s ~= "" then
                    list[#list + 1] = s
                end
            end
            local ok, err = NS.SetNewRecipesSpotlight(list)
            if ok then
                printMsg("Updated New Recipes Spotlight (" .. tostring(#list) .. " item(s)).")
                NS.RefreshRightColumn()
            else
                printMsg(err or "Failed to update New Recipes Spotlight.")
            end
        end)

        -- Broadcast & Build Snapshot buttons
        f.adminBroadcastBtn = CreateFrame("Button", nil, f.adminPanel, "UIPanelButtonTemplate")
        f.adminBroadcastBtn:SetSize(160, 24)
        f.adminBroadcastBtn:SetPoint("BOTTOMLEFT", f.adminPanel, "BOTTOMLEFT", 10, 12)
        f.adminBroadcastBtn:SetText("Save & Broadcast")
        f.adminBroadcastBtn:SetScript("OnClick", function()
            local ok, ver, pktCount = NS.BroadcastAllSpotlights()
            if ok then
                printMsg("Broadcasted spotlights v" .. tostring(ver) .. " (" .. tostring(pktCount) .. " packet(s)).")
                NS.RefreshDirectory()
            else
                printMsg(ver or "Failed to broadcast spotlights.")
            end
        end)

        f.adminSnapshotBtn = CreateFrame("Button", nil, f.adminPanel, "UIPanelButtonTemplate")
        f.adminSnapshotBtn:SetSize(150, 24)
        f.adminSnapshotBtn:SetPoint("LEFT", f.adminBroadcastBtn, "RIGHT", 12, 0)
        f.adminSnapshotBtn:SetText("Build Snapshot")
        f.adminSnapshotBtn:SetScript("OnClick", function()
            local payload, err = NS.BuildShardSnapshotPayload()
            if payload then
                printMsg("Built signed snapshot v" .. tostring(payload.version) .. " [" .. tostring(payload.checksum) .. "] for " .. tostring(payload.shard) .. ".")
            else
                printMsg(err or "Failed to build snapshot.")
            end
        end)
    end

    -- ========================================================================
    -- RIGHT COLUMN (205px): Sync + Spot Light New Recipes + Main Spot Lights #1-#3
    -- ========================================================================
    f.rightColumn = CreateFrame("Frame", nil, f)
    f.rightColumn:SetSize(205, 476)
    f.rightColumn:SetPoint("TOPLEFT", f.centerColumn, "TOPRIGHT", 10, 0)

    f.syncBtn = CreateFrame("Button", nil, f.rightColumn, "UIPanelButtonTemplate")
    f.syncBtn:SetSize(205, 26)
    f.syncBtn:SetPoint("TOPLEFT", f.rightColumn, "TOPLEFT", 0, 0)
    f.syncBtn:SetText("Sync")
    f.syncBtn:SetScript("OnClick", function()
        local res = NS.TriggerManualSync()
        if f.syncStatusText then
            f.syncStatusText:SetText("Synced (" .. tostring(res.shardKey) .. ")")
        end
        NS.RefreshDirectory()
    end)

    f.syncStatusText = f.rightColumn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.syncStatusText:SetPoint("TOP", f.syncBtn, "BOTTOM", 0, -2)
    f.syncStatusText:SetText("")

    -- Spot Light — New Recipes card
    f.newRecipesCard = createCardFrame(f.rightColumn, 205, 118)
    f.newRecipesCard:SetPoint("TOPLEFT", f.rightColumn, "TOPLEFT", 0, -34)

    f.newRecipesCard.titleText = f.newRecipesCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.newRecipesCard.titleText:SetPoint("TOPLEFT", f.newRecipesCard, "TOPLEFT", 8, -8)
    f.newRecipesCard.titleText:SetText("|cffffd700Spot Light — New Recipes|r")

    f.newRecipeButtons = {}
    for i = 1, 4 do
        local rb = CreateFrame("Button", nil, f.newRecipesCard)
        rb:SetSize(189, 20)
        rb:SetPoint("TOPLEFT", f.newRecipesCard, "TOPLEFT", 8, -(24 + (i - 1) * 22))
        rb:SetText("")
        f.newRecipeButtons[i] = rb
    end

    -- Main Spot Light #1, #2, #3 cards
    f.mainSpotlightCards = {}
    for slot = 1, 3 do
        local card = CreateFrame("Button", nil, f.rightColumn)
        card:SetSize(205, 98)
        card:SetPoint("TOPLEFT", f.rightColumn, "TOPLEFT", 0, -(160 + (slot - 1) * 104))

        card.titleText = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        card.titleText:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -8)
        card.titleText:SetText("|cffffd700Main Spot Light #" .. tostring(slot) .. "|r")

        card.playerText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        card.playerText:SetPoint("TOPLEFT", card.titleText, "BOTTOMLEFT", 0, -6)

        card.profText = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        card.profText:SetPoint("TOPLEFT", card.playerText, "BOTTOMLEFT", 0, -4)

        card.topRecipesText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        card.topRecipesText:SetPoint("TOPLEFT", card.profText, "BOTTOMLEFT", 0, -4)

        f.mainSpotlightCards[slot] = card
    end

    f:SetScript("OnShow", function()
        NS.RefreshDirectory()
    end)

    f:Hide()
    mainFrame = f
    NS.MainFrame = f
    NS.InstallLinkHook()
    return f
end

function NS.ToggleUI()
    local f = NS.BuildUI(false)
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
    end
    return f:IsShown()
end

function NS.OnDataUpdated()
    if mainFrame and mainFrame:IsShown() then
        NS.RefreshDirectory()
    end
end

-- ============================================================================
-- Slash Commands (/profdir, link, scan, join, spot)
-- ============================================================================

local function parseLinkSlashArgs(rest)
    local raw = trim(rest or "")
    if raw == "" then
        return "", nil, ""
    end

    local matsPart = ""
    local profPart = nil
    local recipePart = raw

    -- Extract trailing "mats: ..." (case-insensitive)
    local mStart, mEnd = recipePart:lower():find("%smats:%s*")
    if mStart then
        matsPart = trim(recipePart:sub(mEnd + 1))
        recipePart = trim(recipePart:sub(1, mStart - 1))
    end

    -- Extract optional "prof: ..." (case-insensitive)
    local pStart, pEnd = recipePart:lower():find("%sprof:%s*")
    if pStart then
        profPart = trim(recipePart:sub(pEnd + 1))
        recipePart = trim(recipePart:sub(1, pStart - 1))
    end

    return recipePart, profPart, matsPart
end

function NS.HandleSlashCommand(msg)
    local input = trim(msg or "")
    if input == "" then
        NS.ToggleUI()
        return true
    end

    local cmd, rest = input:match("^(%S+)%s*(.*)$")
    cmd = (cmd or ""):lower()

    if cmd == "join" then
        local chId, ok = NS.JoinDirectoryChannel()
        if ok then
            printMsg("Joined channel '" .. tostring(NS.CUSTOM_CHANNEL_NAME) .. "'" .. (chId and (" (#" .. tostring(chId) .. ")") or "") .. ".")
        else
            printMsg("Unable to join channel '" .. tostring(NS.CUSTOM_CHANNEL_NAME) .. "'.")
        end
        return ok
    elseif cmd == "scan" then
        local res = NS.TriggerManualSync()
        printMsg("Synced shard " .. tostring(res.shardKey) .. " (" .. tostring(res.scannedPackets) .. " delta packet(s) queued).")
        return true
    elseif cmd == "link" then
        local recipePart, profPart, matsPart = parseLinkSlashArgs(rest)
        if recipePart == "" then
            printMsg("Usage: /profdir link <link or name> [prof: <Profession>] [mats: <mat1 xN, mat2 xM>]")
            return false
        end
        local ok, res = NS.LinkRecipe(recipePart, profPart, matsPart)
        if ok then
            printMsg("Linked recipe '" .. tostring(res.name) .. "' (" .. tostring(res.profession) .. ").")
            return true, res
        else
            printMsg(res or "Failed to link recipe.")
            return false
        end
    elseif cmd == "unlink" then
        local ok, res = NS.UnlinkRecipe(rest)
        if ok then
            printMsg("Unlinked recipe '" .. tostring(res) .. "'.")
            return true
        else
            printMsg("Recipe not found in linked recipes.")
            return false
        end
    elseif cmd == "spot" then
        if not NS.IsLocalAdmin or not NS.IsLocalAdmin() then
            printMsg("Unauthorized: only ProfDir admins for this shard can manage spotlights.")
            return false
        end
        local sub, subRest = trim(rest or ""):match("^(%S+)%s*(.*)$")
        sub = (sub or ""):lower()
        if sub == "broadcast" or sub == "send" then
            local ok, ver = NS.BroadcastAllSpotlights()
            if ok then
                printMsg("Spotlights v" .. tostring(ver) .. " broadcasted.")
            else
                printMsg(ver or "Failed to broadcast spotlights.")
            end
            return ok
        elseif sub == "main" then
            local slotStr, player, prof, tail = (subRest or ""):match("^(%d)%s+(%S+)%s+(%S+)%s*(.*)$")
            if not slotStr then
                printMsg("Usage: /profdir spot main <1-3> <Player-Realm> <Profession> [Top1,Top2 | Note]")
                return false
            end
            local topPart, notePart = (tail or ""):match("^(.-)%s*|%s*(.*)$")
            if not topPart then
                topPart = tail or ""
                notePart = ""
            end
            local ok, err = NS.SetMainSpotlight(tonumber(slotStr), {
                player = player,
                profession = prof,
                topRecipes = topPart,
                note = notePart,
            })
            if ok then
                local bOk, ver = NS.BroadcastAllSpotlights()
                printMsg("Main Spotlight #" .. slotStr .. " updated" .. (bOk and (" and broadcasted (v" .. tostring(ver) .. ").") or "."))
                return true
            end
            printMsg(err or "Failed to set Main Spotlight.")
            return false
        elseif sub == "prof" then
            local prof, player, note = (subRest or ""):match("^(%S+)%s+(%S+)%s*(.*)$")
            if not prof or not player then
                printMsg("Usage: /profdir spot prof <Profession> <Player-Realm> [Note]")
                return false
            end
            local ok, err = NS.SetProfessionSpotlight(prof, { player = player, note = note or "" })
            if ok then
                local bOk, ver = NS.BroadcastAllSpotlights()
                printMsg(prof .. " Spotlight updated" .. (bOk and (" and broadcasted (v" .. tostring(ver) .. ").") or "."))
                return true
            end
            printMsg(err or "Failed to set Profession Spotlight.")
            return false
        elseif sub == "new" then
            local list = {}
            for item in (subRest or ""):gmatch("[^,;]+") do
                local s = trim(item)
                if s ~= "" then
                    list[#list + 1] = s
                end
            end
            local ok, err = NS.SetNewRecipesSpotlight(list)
            if ok then
                local bOk, ver = NS.BroadcastAllSpotlights()
                printMsg("New Recipes Spotlight updated" .. (bOk and (" and broadcasted (v" .. tostring(ver) .. ").") or "."))
                return true
            end
            printMsg(err or "Failed to set New Recipes Spotlight.")
            return false
        else
            printMsg("Usage: /profdir spot main <1-3> <player> <prof> [top | note] | prof <prof> <player> [note] | new <r1, r2> | broadcast")
            return false
        end
    else
        printMsg("Commands: /profdir | /profdir link <link/name> [mats: ...] | /profdir scan | /profdir join | /profdir spot ...")
        return false
    end
end

SLASH_PROFDIR1 = "/profdir"
if type(SlashCmdList) ~= "table" then
    SlashCmdList = {}
end
SlashCmdList["PROFDIR"] = function(msg)
    NS.HandleSlashCommand(msg)
end

-- Initialize UI frame on PLAYER_LOGIN so UnitName/realm/faction are available for shard & admin gating
local uiInitFrame = CreateFrame("Frame")
uiInitFrame:RegisterEvent("PLAYER_LOGIN")
uiInitFrame:SetScript("OnEvent", function()
    NS.BuildUI(false)
end)
NS.UIInitFrame = uiInitFrame

return NS
