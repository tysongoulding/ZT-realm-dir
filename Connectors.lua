local ADDON_NAME, NS = ...
if type(NS) ~= "table" then NS = {} end

local CALLER_ID = "zt-yellow-pages"
local ICON_GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:11:11:2:0|t"
local ICON_SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:11:11:2:0|t"
local ICON_COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:11:11:2:0|t"
local ICON_QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local DEFAULT_SETTINGS = {
    enableAuctionator = true, showAuctionatorPrices = true,
    shoppingListPrefix = "ZT Yellow Pages: ", enableTooltips = true,
    showMinimap = true, autoJoinChannel = true, parseTradeChat = true,
    tourCompleted = false,
}

function NS.GetSettings()
    if type(ZTYellowPagesDB) ~= "table" then ZTYellowPagesDB = {} end
    if type(ZTYellowPagesDB.settings) ~= "table" then ZTYellowPagesDB.settings = {} end
    local s = ZTYellowPagesDB.settings
    for k, v in pairs(DEFAULT_SETTINGS) do if s[k] == nil then s[k] = v end end
    return s
end

-- Quality, Item Metadata & Copper Formatting
function NS.GetQualityHex(quality)
    local q = tonumber(quality)
    return (type(NS.QUALITY_COLORS) == "table" and NS.QUALITY_COLORS[q == nil and 1 or q]) or "ffffff"
end

function NS.GetQualityColorRGB(quality)
    local hex = NS.GetQualityHex(quality)
    return { (tonumber(hex:sub(1, 2), 16) or 255) / 255, (tonumber(hex:sub(3, 4), 16) or 255) / 255, (tonumber(hex:sub(5, 6), 16) or 255) / 255, 1.0 }
end

function NS.GetItemIconPath(itemID)
    local id = tonumber(itemID)
    if id and id > 0 then
        if type(C_Item) == "table" and type(C_Item.GetItemIconByID) == "function" then
            local ok, r = pcall(C_Item.GetItemIconByID, id); if ok and r and r ~= "" and r ~= 0 then return r end
        end
        if type(GetItemIcon) == "function" then
            local ok, r = pcall(GetItemIcon, id); if ok and r and r ~= "" and r ~= 0 then return r end
        end
        if type(GetItemInfo) == "function" then
            local ok, _, _, _, _, _, _, _, _, _, r = pcall(GetItemInfo, id); if ok and r and r ~= "" and r ~= 0 then return r end
        end
    end
    return ICON_QUESTION
end

function NS.GetItemQualityByID(itemID, fallbackQuality)
    local id = tonumber(itemID)
    if id and id > 0 and type(GetItemInfo) == "function" then
        local ok, _, _, q = pcall(GetItemInfo, id)
        if ok and type(q) == "number" then return q end
    end
    return fallbackQuality ~= nil and (tonumber(fallbackQuality) or 1) or 1
end

local function ensureCharMailboxMats()
    if type(ZTYellowPagesCharDB) ~= "table" then ZTYellowPagesCharDB = {} end
    if type(ZTYellowPagesCharDB.mailboxMats) ~= "table" then
        ZTYellowPagesCharDB.mailboxMats = { byID = {}, byName = {}, scannedAt = 0 }
    end
    if type(ZTYellowPagesCharDB.mailboxMats.byID) ~= "table" then ZTYellowPagesCharDB.mailboxMats.byID = {} end
    if type(ZTYellowPagesCharDB.mailboxMats.byName) ~= "table" then ZTYellowPagesCharDB.mailboxMats.byName = {} end
    return ZTYellowPagesCharDB.mailboxMats
end

function NS.ScanMailboxMaterials()
    if type(GetInboxNumItems) ~= "function" or type(GetInboxItem) ~= "function" then
        return nil, nil, 0
    end
    local okN, numItems = pcall(GetInboxNumItems)
    if not okN then return nil, nil, 0 end
    numItems = math.max(0, math.floor(tonumber(numItems) or 0))
    local byID, byName, totalStacks = {}, {}, 0
    local maxAttach = tonumber(ATTACHMENTS_MAX_RECEIVE) or 12

    for i = 1, numItems do
        local hasItem = true
        if type(GetInboxHeaderInfo) == "function" then
            local okH, _, _, _, _, _, _, _, itemCount = pcall(GetInboxHeaderInfo, i)
            if okH and itemCount ~= nil and (tonumber(itemCount) or 0) <= 0 then hasItem = false end
        end
        if hasItem then
            for a = 1, maxAttach do
                local okI, r1, r2, r3, r4 = pcall(GetInboxItem, i, a)
                if okI and type(r1) == "string" and r1 ~= "" then
                    local itemName, itemID, count = r1, 0, 1
                    -- Modern WoW: (name, itemID, texture, count, ...) vs Legacy: (name, texture, count, ...)
                    if type(r2) == "number" and r2 > 0 then
                        itemID = math.floor(r2)
                        count = math.max(1, math.floor(tonumber(r4) or 1))
                    else
                        count = math.max(1, math.floor(tonumber(r3) or 1))
                        if type(GetInboxItemLink) == "function" then
                            local okL, lnk = pcall(GetInboxItemLink, i, a)
                            if okL and type(lnk) == "string" then
                                itemID = tonumber(lnk:match("|Hitem:(%d+)")) or 0
                            end
                        end
                    end
                    if itemID <= 0 and type(NS.GetCatalogReagentItemID) == "function" then
                        itemID = tonumber(NS.GetCatalogReagentItemID(itemName)) or 0
                    end
                    totalStacks = totalStacks + 1
                    if itemID > 0 then byID[itemID] = (byID[itemID] or 0) + count end
                    local lk = itemName:lower()
                    byName[lk] = (byName[lk] or 0) + count
                end
            end
        end
    end

    local store = ensureCharMailboxMats()
    store.byID, store.byName = byID, byName
    store.scannedAt = (NS.Now and NS.Now()) or (type(time) == "function" and time() or 0)
    return byID, byName, totalStacks
end

function NS.GetMailboxItemCount(itemID, itemName)
    local store = type(ZTYellowPagesCharDB) == "table" and type(ZTYellowPagesCharDB.mailboxMats) == "table" and ZTYellowPagesCharDB.mailboxMats or nil
    if not store then return 0 end
    local id = tonumber(itemID)
    if id and id > 0 and type(store.byID) == "table" and store.byID[id] then
        return math.max(0, math.floor(tonumber(store.byID[id]) or 0))
    end
    if type(itemName) == "string" and itemName ~= "" and type(store.byName) == "table" then
        local c = store.byName[itemName:lower()]
        if c then return math.max(0, math.floor(tonumber(c) or 0)) end
    end
    return 0
end

function NS.GetPlayerItemCount(itemID, itemName)
    local id = tonumber(itemID) or 0
    if id <= 0 and type(itemName) == "string" and itemName ~= "" and type(NS.GetCatalogReagentItemID) == "function" then
        id = tonumber(NS.GetCatalogReagentItemID(itemName)) or 0
    end
    local bagAndBank = 0
    local fn = (type(C_Item) == "table" and type(C_Item.GetItemCount) == "function" and C_Item.GetItemCount)
        or (type(GetItemCount) == "function" and GetItemCount)
    if fn then
        local query = (id > 0) and id or ((type(itemName) == "string" and itemName ~= "") and itemName or nil)
        if query then
            local ok, count = pcall(fn, query, true)
            if ok and type(count) == "number" then bagAndBank = math.max(0, math.floor(count)) end
        end
    end
    local mailCount = NS.GetMailboxItemCount(id, itemName)
    return bagAndBank + mailCount, bagAndBank, mailCount
end

function NS.GetRecipeCraftableAndPremadeCount(recipe)
    if type(recipe) ~= "table" then return 0, 0, 0 end
    local cat = (NS.GetCatalogRecipe and type(recipe.name) == "string" and recipe.name ~= "") and NS.GetCatalogRecipe(recipe.name) or nil
    local itemID = tonumber(recipe.itemID) or (cat and tonumber(cat.itemID)) or 0
    local premade = (itemID > 0) and (NS.GetPlayerItemCount(itemID) or 0) or 0

    local mats = recipe.reagents
    if type(mats) ~= "table" or #mats == 0 then mats = cat and cat.reagents or nil end
    local craftable = 0
    if type(mats) == "table" and #mats > 0 then
        local minCrafts, checked = math.huge, 0
        for i = 1, #mats do
            local r = mats[i]
            if type(r) == "table" and type(r.name) == "string" and r.name ~= "" then
                checked = checked + 1
                local need = math.max(1, math.floor(tonumber(r.count) or 1))
                local id = tonumber(r.itemID) or (NS.GetCatalogReagentItemID and tonumber(NS.GetCatalogReagentItemID(r.name))) or 0
                local have = NS.GetPlayerItemCount(id, r.name) or 0
                local c = math.floor(have / need)
                if c < minCrafts then minCrafts = c end
            end
        end
        if checked > 0 and minCrafts < math.huge then craftable = math.max(0, minCrafts) end
    end
    return premade + craftable, craftable, premade
end

function NS.PlayerHasMaterialsForRecipe(recipe)
    if type(recipe) ~= "table" then return false end
    local mats = recipe.reagents
    if type(mats) ~= "table" or #mats == 0 then
        local cat = (NS.GetCatalogRecipe and type(recipe.name) == "string" and recipe.name ~= "") and NS.GetCatalogRecipe(recipe.name) or nil
        mats = cat and cat.reagents or nil
    end
    if type(mats) ~= "table" or #mats == 0 then return false end
    local checked = 0
    for i = 1, #mats do
        local r = mats[i]
        if type(r) == "table" and type(r.name) == "string" and r.name ~= "" then
            checked = checked + 1
            local need = math.max(1, math.floor(tonumber(r.count) or 1))
            local id = tonumber(r.itemID) or (NS.GetCatalogReagentItemID and tonumber(NS.GetCatalogReagentItemID(r.name))) or 0
            local have = NS.GetPlayerItemCount(id, r.name)
            if have < need then return false end
        end
    end
    return checked > 0
end

function NS.FormatCopper(copper)
    if type(copper) ~= "number" then return "" end
    local pfx, absVal = (copper < 0) and "-" or "", math.floor(math.abs(copper) + 0.5)
    local g, s, c = math.floor(absVal / 10000), math.floor((absVal % 10000) / 100), absVal % 100
    if g > 0 then return string.format("%s|cffffd700%d|r%s |cffc7c7cf%02d|r%s |cffeda55f%02d|r%s", pfx, g, ICON_GOLD, s, ICON_SILVER, c, ICON_COPPER) end
    if s > 0 then return string.format("%s|cffc7c7cf%d|r%s |cffeda55f%02d|r%s", pfx, s, ICON_SILVER, c, ICON_COPPER) end
    return string.format("%s|cffeda55f%d|r%s", pfx, c, ICON_COPPER)
end

-- Auctionator API v1 Connector
function NS.IsAuctionatorAvailable()
    return type(Auctionator) == "table" and type(Auctionator.API) == "table" and type(Auctionator.API.v1) == "table"
end

function NS.IsAuctionatorEnabled()
    return NS.GetSettings().enableAuctionator ~= false and NS.IsAuctionatorAvailable()
end

function NS.GetAuctionatorStatus()
    local available, enabled = NS.IsAuctionatorAvailable(), NS.IsAuctionatorEnabled()
    local v1 = available and Auctionator.API.v1 or nil
    return {
        available = available, enabled = enabled,
        hasPricing = available and (type(v1.GetAuctionPriceByItemID) == "function" or type(v1.GetAuctionPriceByItemLink) == "function"),
        hasShoppingList = available and (type(v1.CreateShoppingList) == "function" or type(v1.AlterShoppingList) == "function"),
        label = (not available and "Not Detected") or (not enabled and "Disabled in Settings") or "Connected (Auctionator API v1)",
    }
end

function NS.GetItemMarketPrice(itemID, itemLink)
    if not NS.IsAuctionatorEnabled() then return nil end
    local v1, id = Auctionator.API.v1, tonumber(itemID)
    if id and id > 0 and type(v1.GetAuctionPriceByItemID) == "function" then
        local ok, p = pcall(v1.GetAuctionPriceByItemID, CALLER_ID, id)
        if ok and type(p) == "number" and p > 0 then return math.floor(p + 0.5) end
    end
    if type(itemLink) == "string" and itemLink ~= "" and type(v1.GetAuctionPriceByItemLink) == "function" then
        local ok, p = pcall(v1.GetAuctionPriceByItemLink, CALLER_ID, itemLink)
        if ok and type(p) == "number" and p > 0 then return math.floor(p + 0.5) end
    end
    return nil
end

local function resolveCatalog(recipe)
    return (type(recipe) == "table" and NS.GetCatalogRecipe and type(recipe.name) == "string" and recipe.name ~= "")
        and NS.GetCatalogRecipe(recipe.name) or nil
end

local function resolveMats(recipe, cat)
    if type(recipe.reagents) == "table" and #recipe.reagents > 0 then return recipe.reagents end
    return (cat and type(cat.reagents) == "table" and cat.reagents) or {}
end

function NS.CalculateRecipePricing(recipe)
    local available, enabled = NS.IsAuctionatorAvailable(), NS.IsAuctionatorEnabled()
    if type(recipe) ~= "table" then
        return { available = available, enabled = enabled, reagents = {}, totalMatsCopper = 0, pricedCount = 0, totalReagents = 0, missingCount = 0 }
    end
    local cat = resolveCatalog(recipe)
    local rawMats, results = resolveMats(recipe, cat), {}
    local totalMats, priced, totalReag, missing = 0, 0, 0, 0

    for i = 1, #rawMats do
        local r = rawMats[i]
        if type(r) == "table" and type(r.name) == "string" and r.name ~= "" then
            totalReag = totalReag + 1
            local count = math.max(1, math.floor(tonumber(r.count) or 1))
            local itemID = tonumber(r.itemID) or (NS.GetCatalogReagentItemID and tonumber(NS.GetCatalogReagentItemID(r.name))) or 0
            local unit = enabled and NS.GetItemMarketPrice(itemID, r.link) or nil
            local line = unit and (unit * count) or nil
            if unit then priced, totalMats = priced + 1, totalMats + line else missing = missing + 1 end
            results[#results + 1] = { name = r.name, count = count, itemID = itemID, unitPrice = unit, lineTotal = line }
        end
    end

    local craftID = tonumber(recipe.itemID) or (cat and tonumber(cat.itemID)) or 0
    local craftLink = (type(recipe.link) == "string" and recipe.link:find("|Hitem:", 1, true)) and recipe.link or nil
    local craftCopper = (enabled and (craftID > 0 or craftLink)) and NS.GetItemMarketPrice(craftID, craftLink) or nil
    return {
        available = available, enabled = enabled, reagents = results,
        totalMatsCopper = totalMats, pricedCount = priced, totalReagents = totalReag, missingCount = missing,
        craftCopper = craftCopper, profitCopper = (craftCopper and totalReag > 0 and missing == 0) and (craftCopper - totalMats) or nil,
    }
end

function NS.CreateAuctionatorShoppingList(recipe)
    if type(recipe) ~= "table" or type(recipe.name) ~= "string" or recipe.name == "" then return false, "No recipe selected." end
    if not NS.IsAuctionatorAvailable() then return false, "Auctionator addon not detected." end
    if not NS.IsAuctionatorEnabled() then return false, "Auctionator connector is disabled in Settings." end
    local rawMats = resolveMats(recipe, resolveCatalog(recipe))
    if #rawMats == 0 then return false, "No materials recorded for this recipe." end

    local v1 = Auctionator.API.v1
    if type(v1.CreateShoppingList) ~= "function" and type(v1.AlterShoppingList) ~= "function" then
        return false, "Auctionator shopping list API unavailable."
    end
    local s = NS.GetSettings()
    local listName = (type(s.shoppingListPrefix) == "string" and s.shoppingListPrefix or "ZT Yellow Pages: ") .. recipe.name
    local terms = {}
    for i = 1, #rawMats do
        local r = rawMats[i]
        if type(r) == "table" and type(r.name) == "string" and r.name ~= "" then
            local opts, term = { searchString = r.name, isExact = true, quantity = math.max(1, math.floor(tonumber(r.count) or 1)) }, nil
            if type(v1.ConvertToSearchString) == "function" then
                local ok1, r1 = pcall(v1.ConvertToSearchString, CALLER_ID, opts)
                if ok1 and type(r1) == "string" and r1 ~= "" then term = r1
                else local ok2, r2 = pcall(v1.ConvertToSearchString, opts); if ok2 and type(r2) == "string" and r2 ~= "" then term = r2 end end
            end
            terms[#terms + 1] = term or ('"' .. r.name .. '"')
        end
    end
    if #terms == 0 then return false, "No valid materials found for this recipe." end

    local lastErr
    for _, fnName in ipairs({ "CreateShoppingList", "AlterShoppingList" }) do
        if type(v1[fnName]) == "function" then
            local ok, err = pcall(v1[fnName], CALLER_ID, listName, terms)
            if ok then return true, listName, #terms end
            lastErr = tostring(err or (fnName .. " failed"))
        end
    end
    return false, lastErr or "Failed to create Auctionator shopping list."
end

-- Real In-Game Item/Spell Links & Mouseover Tooltips
local function liveItemLink(itemID)
    if itemID > 0 and type(GetItemInfo) == "function" then
        local ok, _, link = pcall(GetItemInfo, itemID)
        if ok and type(link) == "string" and link ~= "" then return link end
    end
    return nil
end

function NS.GetRecipeHyperlink(recipe)
    if type(recipe) ~= "table" then return "" end
    local name = tostring(recipe.name or "")
    if type(recipe.link) == "string" and recipe.link:sub(1, 1) == "|" then return recipe.link end
    local cat = resolveCatalog(recipe)
    local itemID = tonumber(recipe.itemID) or (cat and tonumber(cat.itemID)) or 0
    local spellID = tonumber(recipe.spellID) or (cat and tonumber(cat.spellID)) or 0
    local quality = tonumber(recipe.quality) or (cat and tonumber(cat.quality)) or 1
    local live = liveItemLink(itemID)
    if live then return live end
    if spellID > 0 and type(GetSpellLink) == "function" then
        local ok, link = pcall(GetSpellLink, spellID)
        if ok and type(link) == "string" and link ~= "" then return link end
    end
    if itemID > 0 then return "|cff" .. NS.GetQualityHex(quality) .. "|Hitem:" .. itemID .. "::::::::60:::::::|h[" .. name .. "]|h|r" end
    if spellID > 0 then return "|cffffd000|Henchant:" .. spellID .. "|h[" .. name .. "]|h|r" end
    return "[" .. name .. "]"
end

function NS.GetReagentHyperlink(reagent)
    if type(reagent) ~= "table" then return "" end
    local name = tostring(reagent.name or "")
    if type(reagent.link) == "string" and reagent.link:sub(1, 1) == "|" then return reagent.link end
    local itemID = tonumber(reagent.itemID) or (NS.GetCatalogReagentItemID and name ~= "" and tonumber(NS.GetCatalogReagentItemID(name))) or 0
    local live = liveItemLink(itemID)
    if live then return live end
    return itemID > 0 and ("|cffffffff|Hitem:" .. itemID .. "::::::::60:::::::|h[" .. name .. "]|h|r") or ("[" .. name .. "]")
end

function NS.InsertLinkIntoChat(link)
    if type(link) ~= "string" or link == "" then return false end
    if type(ChatEdit_InsertLink) == "function" then local ok, ins = pcall(ChatEdit_InsertLink, link); if ok and ins then return true end end
    if type(ChatFrame_OpenChat) == "function" and pcall(ChatFrame_OpenChat, link) then return true end
    local eb = type(DEFAULT_CHAT_FRAME) == "table" and DEFAULT_CHAT_FRAME.editBox
    if type(eb) == "table" then
        if type(eb.Show) == "function" then eb:Show() end
        if type(eb.SetText) == "function" then eb:SetText(link) end
        if type(eb.SetFocus) == "function" then eb:SetFocus() end
        return true
    end
    return false
end

local function beginTooltip(owner, tbl, itemID, spellID, fallbackTitle)
    local s = NS.GetSettings()
    if s.enableTooltips == false or not owner or type(tbl) ~= "table"
        or type(GameTooltip) ~= "table" or type(GameTooltip.SetOwner) ~= "function" then return nil end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local populated = false
    if itemID > 0 then
        populated = (type(GameTooltip.SetItemByID) == "function" and pcall(GameTooltip.SetItemByID, GameTooltip, itemID))
            or (type(GameTooltip.SetHyperlink) == "function" and pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. itemID))
    elseif spellID > 0 then
        populated = (type(GameTooltip.SetSpellByID) == "function" and pcall(GameTooltip.SetSpellByID, GameTooltip, spellID))
            or (type(GameTooltip.SetHyperlink) == "function" and pcall(GameTooltip.SetHyperlink, GameTooltip, "enchant:" .. spellID))
    end
    if not populated then
        if type(GameTooltip.SetText) == "function" then GameTooltip:SetText(fallbackTitle)
        elseif type(GameTooltip.AddLine) == "function" then GameTooltip:AddLine(fallbackTitle) end
    end
    return s
end

function NS.ShowRecipeTooltip(owner, recipe, pricing)
    local cat = resolveCatalog(recipe)
    local itemID = type(recipe) == "table" and (tonumber(recipe.itemID) or (cat and tonumber(cat.itemID)) or 0) or 0
    local spellID = type(recipe) == "table" and (tonumber(recipe.spellID) or (cat and tonumber(cat.spellID)) or 0) or 0
    local s = beginTooltip(owner, recipe, itemID, spellID, tostring(type(recipe) == "table" and recipe.name or ""))
    if not s then return false end
    if type(GameTooltip.AddLine) == "function" then
        local prof = (type(recipe.profession) == "string" and recipe.profession ~= "" and recipe.profession) or (cat and cat.profession) or "Crafting"
        local spec = (type(recipe.spec) == "string" and recipe.spec ~= "" and recipe.spec) or (cat and cat.spec) or (NS.GetCatalogRecipeSpec and NS.GetCatalogRecipeSpec(recipe.name)) or nil
        local effLv = tonumber(recipe.effectiveLevel) or (cat and tonumber(cat.effectiveLevel)) or 1
        local tipBadge = (NS.FormatProfessionTooltipLine and NS.FormatProfessionTooltipLine(prof, spec, 14))
            or (NS.FormatProfessionFullLabel and NS.FormatProfessionFullLabel(prof, spec)) or prof
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format("|cffffd100ZT Yellow Pages:|r %s |cff94a3b8(Lv %d)|r", tipBadge, effLv), 0.80, 0.84, 0.90)
        if s.showAuctionatorPrices ~= false and NS.IsAuctionatorEnabled() then
            local p = pricing or NS.CalculateRecipePricing(recipe)
            if p and p.enabled then
                if p.pricedCount > 0 then
                    local partial = (p.missingCount > 0) and string.format(" (%d/%d priced)", p.pricedCount, p.totalReagents) or ""
                    GameTooltip:AddLine("|cff94a3b8Est. Mats:|r " .. NS.FormatCopper(p.totalMatsCopper) .. "|cff64748b" .. partial .. "|r")
                end
                if p.craftCopper then GameTooltip:AddLine("|cff94a3b8AH Value:|r " .. NS.FormatCopper(p.craftCopper)) end
                if p.profitCopper ~= nil then
                    local col = (p.profitCopper >= 0) and "|cff22c55e" or "|cffff5555"
                    GameTooltip:AddLine("|cff94a3b8Profit:|r " .. col .. (p.profitCopper > 0 and "+" or "") .. NS.FormatCopper(p.profitCopper) .. "|r")
                end
            end
        end
        GameTooltip:AddLine("Shift-click to link in chat", 0.45, 0.85, 0.60)
    end
    if type(GameTooltip.Show) == "function" then GameTooltip:Show() end
    return true
end

function NS.ShowReagentTooltip(owner, reagent)
    local name = type(reagent) == "table" and tostring(reagent.name or "") or ""
    local itemID = type(reagent) == "table" and (tonumber(reagent.itemID) or (NS.GetCatalogReagentItemID and name ~= "" and tonumber(NS.GetCatalogReagentItemID(name))) or 0) or 0
    local s = beginTooltip(owner, reagent, itemID, 0, name)
    if not s then return false end
    if type(GameTooltip.AddLine) == "function" then
        if s.showAuctionatorPrices ~= false and NS.IsAuctionatorEnabled() then
            local unit = NS.GetItemMarketPrice(itemID, reagent.link)
            local count = math.max(1, math.floor(tonumber(reagent.count) or 1))
            if unit then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("|cff94a3b8AH Unit:|r " .. NS.FormatCopper(unit))
                if count > 1 then GameTooltip:AddLine(string.format("|cff94a3b8AH Stack (x%d):|r %s", count, NS.FormatCopper(unit * count))) end
            end
        end
        GameTooltip:AddLine("Shift-click to link in chat", 0.45, 0.85, 0.60)
    end
    if type(GameTooltip.Show) == "function" then GameTooltip:Show() end
    return true
end

return NS
