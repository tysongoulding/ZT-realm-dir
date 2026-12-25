local ADDON_NAME, NS = ...
if type(NS) ~= "table" then
    NS = {}
end

local CALLER_ID = "ZT-realm-dir"

local ICON_GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:11:11:2:0|t"
local ICON_SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:11:11:2:0|t"
local ICON_COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:11:11:2:0|t"
local ICON_QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local DEFAULT_SETTINGS = {
    enableAuctionator = true,
    showAuctionatorPrices = true,
    shoppingListPrefix = "ZT-realm-dir: ",
    enableTooltips = true,
    showMinimap = true,
    autoJoinChannel = true,
    parseTradeChat = true,
}

-- ============================================================================
-- Settings Helper
-- ============================================================================

local function getSettings()
    if type(ZTRealmDirDB) ~= "table" then
        ZTRealmDirDB = {}
    end
    if type(ZTRealmDirDB.settings) ~= "table" then
        ZTRealmDirDB.settings = {}
    end
    local s = ZTRealmDirDB.settings
    for k, defaultVal in pairs(DEFAULT_SETTINGS) do
        if s[k] == nil then
            s[k] = defaultVal
        end
    end
    return s
end

NS.GetSettings = getSettings

-- ============================================================================
-- Quality & Copper Formatting Helpers
-- ============================================================================

function NS.GetQualityHex(quality)
    local q = tonumber(quality)
    if q == nil then
        q = 1
    end
    if type(NS.QUALITY_COLORS) == "table" and NS.QUALITY_COLORS[q] then
        return NS.QUALITY_COLORS[q]
    end
    return "ffffff"
end

function NS.GetQualityColorRGB(quality)
    local hex = NS.GetQualityHex(quality)
    local r = tonumber(hex:sub(1, 2), 16) or 255
    local g = tonumber(hex:sub(3, 4), 16) or 255
    local b = tonumber(hex:sub(5, 6), 16) or 255
    return { r / 255, g / 255, b / 255, 1.0 }
end

function NS.GetItemIconPath(itemID)
    local id = tonumber(itemID)
    if id and id > 0 then
        if type(C_Item) == "table" and type(C_Item.GetItemIconByID) == "function" then
            local ok, icon = pcall(C_Item.GetItemIconByID, id)
            if ok and icon and icon ~= "" and icon ~= 0 then
                return icon
            end
        end
        if type(GetItemIcon) == "function" then
            local ok, icon = pcall(GetItemIcon, id)
            if ok and icon and icon ~= "" and icon ~= 0 then
                return icon
            end
        end
        if type(GetItemInfo) == "function" then
            local ok, _, _, _, _, _, _, _, _, _, icon = pcall(GetItemInfo, id)
            if ok and icon and icon ~= "" and icon ~= 0 then
                return icon
            end
        end
    end
    return ICON_QUESTION
end

function NS.GetItemQualityByID(itemID, fallbackQuality)
    local id = tonumber(itemID)
    if id and id > 0 and type(GetItemInfo) == "function" then
        local ok, _, _, quality = pcall(GetItemInfo, id)
        if ok and type(quality) == "number" then
            return quality
        end
    end
    if fallbackQuality ~= nil then
        return tonumber(fallbackQuality) or 1
    end
    return 1
end

function NS.GetPlayerItemCount(itemID)
    local id = tonumber(itemID)
    if not id or id <= 0 then
        return 0
    end
    if type(C_Item) == "table" and type(C_Item.GetItemCount) == "function" then
        local ok, count = pcall(C_Item.GetItemCount, id, true)
        if ok and type(count) == "number" then
            return math.max(0, math.floor(count))
        end
    end
    if type(GetItemCount) == "function" then
        local ok, count = pcall(GetItemCount, id, true)
        if ok and type(count) == "number" then
            return math.max(0, math.floor(count))
        end
    end
    return 0
end

function NS.FormatCopper(copper)
    if type(copper) ~= "number" then
        return ""
    end
    local neg = copper < 0
    local absVal = math.floor(math.abs(copper) + 0.5)
    local g = math.floor(absVal / 10000)
    local s = math.floor((absVal % 10000) / 100)
    local c = absVal % 100
    local prefix = neg and "-" or ""

    if g > 0 then
        return string.format("%s|cffffd700%d|r%s |cffc7c7cf%02d|r%s |cffeda55f%02d|r%s", prefix, g, ICON_GOLD, s, ICON_SILVER, c, ICON_COPPER)
    elseif s > 0 then
        return string.format("%s|cffc7c7cf%d|r%s |cffeda55f%02d|r%s", prefix, s, ICON_SILVER, c, ICON_COPPER)
    else
        return string.format("%s|cffeda55f%d|r%s", prefix, c, ICON_COPPER)
    end
end

-- ============================================================================
-- Auctionator API v1 Connector
-- ============================================================================

function NS.IsAuctionatorAvailable()
    return type(Auctionator) == "table"
        and type(Auctionator.API) == "table"
        and type(Auctionator.API.v1) == "table"
end

function NS.IsAuctionatorEnabled()
    local s = getSettings()
    return (s.enableAuctionator ~= false) and NS.IsAuctionatorAvailable()
end

function NS.GetAuctionatorStatus()
    local available = NS.IsAuctionatorAvailable()
    local enabled = NS.IsAuctionatorEnabled()
    local v1 = available and Auctionator.API.v1 or nil
    local hasPricing = available and (
        type(v1.GetAuctionPriceByItemID) == "function"
        or type(v1.GetAuctionPriceByItemLink) == "function"
    )
    local hasShoppingList = available and (
        type(v1.CreateShoppingList) == "function"
        or type(v1.AlterShoppingList) == "function"
    )
    local label
    if not available then
        label = "Not Detected"
    elseif not enabled then
        label = "Disabled in Settings"
    else
        label = "Connected (Auctionator API v1)"
    end
    return {
        available = available,
        enabled = enabled,
        hasPricing = hasPricing,
        hasShoppingList = hasShoppingList,
        label = label,
    }
end

function NS.GetItemMarketPrice(itemID, itemLink)
    if not NS.IsAuctionatorEnabled() then
        return nil
    end
    local v1 = Auctionator.API.v1
    local id = tonumber(itemID)
    if id and id > 0 and type(v1.GetAuctionPriceByItemID) == "function" then
        local ok, price = pcall(v1.GetAuctionPriceByItemID, CALLER_ID, id)
        if ok and type(price) == "number" and price > 0 then
            return math.floor(price + 0.5)
        end
    end
    if type(itemLink) == "string" and itemLink ~= "" and type(v1.GetAuctionPriceByItemLink) == "function" then
        local ok, price = pcall(v1.GetAuctionPriceByItemLink, CALLER_ID, itemLink)
        if ok and type(price) == "number" and price > 0 then
            return math.floor(price + 0.5)
        end
    end
    return nil
end

local function resolveCatalogForRecipe(recipe)
    if type(recipe) ~= "table" then
        return nil
    end
    if type(NS.GetCatalogRecipe) == "function" and type(recipe.name) == "string" and recipe.name ~= "" then
        return NS.GetCatalogRecipe(recipe.name)
    end
    return nil
end

function NS.CalculateRecipePricing(recipe)
    local available = NS.IsAuctionatorAvailable()
    local enabled = NS.IsAuctionatorEnabled()
    if type(recipe) ~= "table" then
        return {
            available = available,
            enabled = enabled,
            reagents = {},
            totalMatsCopper = 0,
            pricedCount = 0,
            totalReagents = 0,
            missingCount = 0,
            craftCopper = nil,
            profitCopper = nil,
        }
    end

    local cat = resolveCatalogForRecipe(recipe)
    local rawMats = (type(recipe.reagents) == "table" and #recipe.reagents > 0) and recipe.reagents
        or (cat and type(cat.reagents) == "table" and cat.reagents)
        or {}

    local reagentResults = {}
    local totalMatsCopper = 0
    local pricedCount = 0
    local totalReagents = 0
    local missingCount = 0

    for i = 1, #rawMats do
        local r = rawMats[i]
        if type(r) == "table" and type(r.name) == "string" and r.name ~= "" then
            totalReagents = totalReagents + 1
            local count = math.max(1, math.floor(tonumber(r.count) or 1))
            local itemID = tonumber(r.itemID) or 0
            if itemID <= 0 and type(NS.GetCatalogReagentItemID) == "function" then
                itemID = tonumber(NS.GetCatalogReagentItemID(r.name)) or 0
            end
            local unitPrice = enabled and NS.GetItemMarketPrice(itemID, r.link) or nil
            local lineTotal = unitPrice and (unitPrice * count) or nil
            if unitPrice then
                pricedCount = pricedCount + 1
                totalMatsCopper = totalMatsCopper + lineTotal
            else
                missingCount = missingCount + 1
            end
            reagentResults[#reagentResults + 1] = {
                name = r.name,
                count = count,
                itemID = itemID,
                unitPrice = unitPrice,
                lineTotal = lineTotal,
            }
        end
    end

    local craftItemID = tonumber(recipe.itemID) or 0
    if craftItemID <= 0 and cat and cat.itemID then
        craftItemID = tonumber(cat.itemID) or 0
    end
    local craftLink = (type(recipe.link) == "string" and recipe.link:find("|Hitem:", 1, true)) and recipe.link or nil
    local craftCopper = nil
    if enabled and (craftItemID > 0 or craftLink) then
        craftCopper = NS.GetItemMarketPrice(craftItemID, craftLink)
    end

    local profitCopper = nil
    if craftCopper and totalReagents > 0 and missingCount == 0 then
        profitCopper = craftCopper - totalMatsCopper
    end

    return {
        available = available,
        enabled = enabled,
        reagents = reagentResults,
        totalMatsCopper = totalMatsCopper,
        pricedCount = pricedCount,
        totalReagents = totalReagents,
        missingCount = missingCount,
        craftCopper = craftCopper,
        profitCopper = profitCopper,
    }
end

function NS.CreateAuctionatorShoppingList(recipe)
    if type(recipe) ~= "table" or type(recipe.name) ~= "string" or recipe.name == "" then
        return false, "No recipe selected."
    end
    if not NS.IsAuctionatorAvailable() then
        return false, "Auctionator addon not detected."
    end
    if not NS.IsAuctionatorEnabled() then
        return false, "Auctionator connector is disabled in Settings."
    end

    local cat = resolveCatalogForRecipe(recipe)
    local rawMats = (type(recipe.reagents) == "table" and #recipe.reagents > 0) and recipe.reagents
        or (cat and type(cat.reagents) == "table" and cat.reagents)
        or {}

    if #rawMats == 0 then
        return false, "No materials recorded for this recipe."
    end

    local v1 = Auctionator.API.v1
    if type(v1.CreateShoppingList) ~= "function" and type(v1.AlterShoppingList) ~= "function" then
        return false, "Auctionator shopping list API unavailable."
    end

    local s = getSettings()
    local prefix = type(s.shoppingListPrefix) == "string" and s.shoppingListPrefix or "ZT-realm-dir: "
    local listName = prefix .. recipe.name

    local terms = {}
    for i = 1, #rawMats do
        local r = rawMats[i]
        if type(r) == "table" and type(r.name) == "string" and r.name ~= "" then
            local rName = r.name
            local rQty = math.max(1, math.floor(tonumber(r.count) or 1))
            local term = nil
            if type(v1.ConvertToSearchString) == "function" then
                local ok1, res1 = pcall(v1.ConvertToSearchString, CALLER_ID, {
                    searchString = rName,
                    isExact = true,
                    quantity = rQty,
                })
                if ok1 and type(res1) == "string" and res1 ~= "" then
                    term = res1
                else
                    local ok2, res2 = pcall(v1.ConvertToSearchString, {
                        searchString = rName,
                        isExact = true,
                        quantity = rQty,
                    })
                    if ok2 and type(res2) == "string" and res2 ~= "" then
                        term = res2
                    end
                end
            end
            if not term then
                term = '"' .. rName .. '"'
            end
            terms[#terms + 1] = term
        end
    end

    if #terms == 0 then
        return false, "No valid materials found for this recipe."
    end

    local created = false
    local lastErr = nil
    if type(v1.CreateShoppingList) == "function" then
        local okC, errC = pcall(v1.CreateShoppingList, CALLER_ID, listName, terms)
        if okC then
            created = true
        else
            lastErr = tostring(errC or "CreateShoppingList failed")
        end
    end
    if (not created) and type(v1.AlterShoppingList) == "function" then
        local okA, errA = pcall(v1.AlterShoppingList, CALLER_ID, listName, terms)
        if okA then
            created = true
        else
            lastErr = tostring(errA or lastErr or "AlterShoppingList failed")
        end
    end

    if created then
        return true, listName, #terms
    end
    return false, lastErr or "Failed to create Auctionator shopping list."
end

-- ============================================================================
-- Real In-Game Item/Spell Links & Mouseover Tooltips
-- ============================================================================

function NS.GetRecipeHyperlink(recipe)
    if type(recipe) ~= "table" then
        return ""
    end
    local name = tostring(recipe.name or "")
    if type(recipe.link) == "string" and recipe.link:sub(1, 1) == "|" then
        return recipe.link
    end

    local cat = resolveCatalogForRecipe(recipe)
    local itemID = tonumber(recipe.itemID) or (cat and tonumber(cat.itemID)) or 0
    local spellID = tonumber(recipe.spellID) or (cat and tonumber(cat.spellID)) or 0
    local quality = tonumber(recipe.quality) or (cat and tonumber(cat.quality)) or 1

    if itemID > 0 and type(GetItemInfo) == "function" then
        local okI, _, link = pcall(GetItemInfo, itemID)
        if okI and type(link) == "string" and link ~= "" then
            return link
        end
    end

    if spellID > 0 and type(GetSpellLink) == "function" then
        local okS, link = pcall(GetSpellLink, spellID)
        if okS and type(link) == "string" and link ~= "" then
            return link
        end
    end

    if itemID > 0 then
        local hex = NS.GetQualityHex(quality)
        return "|cff" .. hex .. "|Hitem:" .. tostring(itemID) .. "::::::::60:::::::|h[" .. name .. "]|h|r"
    end

    if spellID > 0 then
        return "|cffffd000|Henchant:" .. tostring(spellID) .. "|h[" .. name .. "]|h|r"
    end

    return "[" .. name .. "]"
end

function NS.GetReagentHyperlink(reagent)
    if type(reagent) ~= "table" then
        return ""
    end
    local name = tostring(reagent.name or "")
    if type(reagent.link) == "string" and reagent.link:sub(1, 1) == "|" then
        return reagent.link
    end

    local itemID = tonumber(reagent.itemID) or 0
    if itemID <= 0 and type(NS.GetCatalogReagentItemID) == "function" and name ~= "" then
        itemID = tonumber(NS.GetCatalogReagentItemID(name)) or 0
    end

    if itemID > 0 and type(GetItemInfo) == "function" then
        local okI, _, link = pcall(GetItemInfo, itemID)
        if okI and type(link) == "string" and link ~= "" then
            return link
        end
    end

    if itemID > 0 then
        return "|cffffffff|Hitem:" .. tostring(itemID) .. "::::::::60:::::::|h[" .. name .. "]|h|r"
    end

    return "[" .. name .. "]"
end

function NS.InsertLinkIntoChat(link)
    if type(link) ~= "string" or link == "" then
        return false
    end
    if type(ChatEdit_InsertLink) == "function" then
        local ok, inserted = pcall(ChatEdit_InsertLink, link)
        if ok and inserted then
            return true
        end
    end
    if type(ChatFrame_OpenChat) == "function" then
        local ok = pcall(ChatFrame_OpenChat, link)
        if ok then
            return true
        end
    end
    if type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.editBox) == "table" then
        local eb = DEFAULT_CHAT_FRAME.editBox
        if type(eb.Show) == "function" then eb:Show() end
        if type(eb.SetText) == "function" then eb:SetText(link) end
        if type(eb.SetFocus) == "function" then eb:SetFocus() end
        return true
    end
    return false
end

function NS.ShowRecipeTooltip(owner, recipe, pricing)
    local s = getSettings()
    if s.enableTooltips == false then
        return false
    end
    if not owner or type(recipe) ~= "table" then
        return false
    end
    if type(GameTooltip) ~= "table" or type(GameTooltip.SetOwner) ~= "function" then
        return false
    end

    local cat = resolveCatalogForRecipe(recipe)
    local itemID = tonumber(recipe.itemID) or (cat and tonumber(cat.itemID)) or 0
    local spellID = tonumber(recipe.spellID) or (cat and tonumber(cat.spellID)) or 0
    local prof = (type(recipe.profession) == "string" and recipe.profession ~= "" and recipe.profession)
        or (cat and cat.profession)
        or ""
    local effLevel = tonumber(recipe.effectiveLevel) or (cat and tonumber(cat.effectiveLevel)) or 1

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")

    local populated = false
    if itemID > 0 then
        if type(GameTooltip.SetItemByID) == "function" then
            local ok = pcall(GameTooltip.SetItemByID, GameTooltip, itemID)
            if ok then
                populated = true
            end
        end
        if (not populated) and type(GameTooltip.SetHyperlink) == "function" then
            local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. tostring(itemID))
            if ok then
                populated = true
            end
        end
    elseif spellID > 0 then
        if type(GameTooltip.SetSpellByID) == "function" then
            local ok = pcall(GameTooltip.SetSpellByID, GameTooltip, spellID)
            if ok then
                populated = true
            end
        end
        if (not populated) and type(GameTooltip.SetHyperlink) == "function" then
            local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "enchant:" .. tostring(spellID))
            if ok then
                populated = true
            end
        end
    end

    if not populated then
        local title = tostring(recipe.name or "")
        if type(GameTooltip.SetText) == "function" then
            GameTooltip:SetText(title)
        elseif type(GameTooltip.AddLine) == "function" then
            GameTooltip:AddLine(title)
        end
    end

    if type(GameTooltip.AddLine) == "function" then
        GameTooltip:AddLine(" ")
        local profLabel = (prof ~= "") and prof or "Crafting"
        GameTooltip:AddLine(string.format("|cffffd100ZT-realm-dir:|r %s (Lv %d)", profLabel, effLevel), 0.80, 0.84, 0.90)

        if s.showAuctionatorPrices ~= false and NS.IsAuctionatorEnabled() then
            local p = pricing or NS.CalculateRecipePricing(recipe)
            if p and p.enabled then
                if p.pricedCount > 0 then
                    local partial = (p.missingCount > 0) and string.format(" (%d/%d priced)", p.pricedCount, p.totalReagents) or ""
                    GameTooltip:AddLine("|cff94a3b8Est. Mats:|r " .. NS.FormatCopper(p.totalMatsCopper) .. "|cff64748b" .. partial .. "|r")
                end
                if p.craftCopper then
                    GameTooltip:AddLine("|cff94a3b8AH Value:|r " .. NS.FormatCopper(p.craftCopper))
                end
                if p.profitCopper ~= nil then
                    local pCol = (p.profitCopper >= 0) and "|cff22c55e" or "|cffff5555"
                    local sign = (p.profitCopper > 0) and "+" or ""
                    GameTooltip:AddLine("|cff94a3b8Profit:|r " .. pCol .. sign .. NS.FormatCopper(p.profitCopper) .. "|r")
                end
            end
        end

        GameTooltip:AddLine("Shift-click to link in chat", 0.45, 0.85, 0.60)
    end

    if type(GameTooltip.Show) == "function" then
        GameTooltip:Show()
    end
    return true
end

function NS.ShowReagentTooltip(owner, reagent)
    local s = getSettings()
    if s.enableTooltips == false then
        return false
    end
    if not owner or type(reagent) ~= "table" then
        return false
    end
    if type(GameTooltip) ~= "table" or type(GameTooltip.SetOwner) ~= "function" then
        return false
    end

    local name = tostring(reagent.name or "")
    local count = math.max(1, math.floor(tonumber(reagent.count) or 1))
    local itemID = tonumber(reagent.itemID) or 0
    if itemID <= 0 and type(NS.GetCatalogReagentItemID) == "function" and name ~= "" then
        itemID = tonumber(NS.GetCatalogReagentItemID(name)) or 0
    end

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")

    local populated = false
    if itemID > 0 then
        if type(GameTooltip.SetItemByID) == "function" then
            local ok = pcall(GameTooltip.SetItemByID, GameTooltip, itemID)
            if ok then
                populated = true
            end
        end
        if (not populated) and type(GameTooltip.SetHyperlink) == "function" then
            local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. tostring(itemID))
            if ok then
                populated = true
            end
        end
    end

    if not populated then
        if type(GameTooltip.SetText) == "function" then
            GameTooltip:SetText(name)
        elseif type(GameTooltip.AddLine) == "function" then
            GameTooltip:AddLine(name)
        end
    end

    if type(GameTooltip.AddLine) == "function" then
        if s.showAuctionatorPrices ~= false and NS.IsAuctionatorEnabled() then
            local unitPrice = NS.GetItemMarketPrice(itemID, reagent.link)
            if unitPrice then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("|cff94a3b8AH Unit:|r " .. NS.FormatCopper(unitPrice))
                if count > 1 then
                    GameTooltip:AddLine(string.format("|cff94a3b8AH Stack (x%d):|r %s", count, NS.FormatCopper(unitPrice * count)))
                end
            end
        end
        GameTooltip:AddLine("Shift-click to link in chat", 0.45, 0.85, 0.60)
    end

    if type(GameTooltip.Show) == "function" then
        GameTooltip:Show()
    end
    return true
end

return NS
