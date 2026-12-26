local _, NS = ...
if type(NS) ~= "table" then NS = {} end

local U = NS._UI
local THEME, uiState = NS.Theme, NS.UIState
local trim, printMsg, call = U.trim, U.printMsg, U.call
local place, addText, makeBtn, makeBox, addDivider, createColorBar = U.place, U.addText, U.makeBtn, U.makeBox, U.addDivider, U.createColorBar

local TIPS_LEDGER_ROWS, TIPS_ADMIN_ROWS, MY_PROGRESS_ROWS, STOCK_VISIBLE_ROWS = 6, 5, 8, 8
local MY_PROGRESS_SOURCES = {
    { key = "all",     label = "Source: All" },
    { key = "boss",    label = "Source: Boss/Drop" },
    { key = "vendor",  label = "Source: Vendor" },
    { key = "quest",   label = "Source: Quest" },
    { key = "world",   label = "Source: World/AH" },
    { key = "rep",     label = "Source: BoP/Rep" },
    { key = "trainer", label = "Source: Trainer" },
}
local EMPTY_BY_KIND = { craft = { count = 0, copper = 0 }, enchant = { count = 0, copper = 0 }, spike = { count = 0, copper = 0 } }

local function formatKindBadge(kind) return kind == "enchant" and "|cffa855f7[Ench]|r" or (kind == "spike" and "|cfff59e0b[Spike]|r" or "|cff38bdf8[Craft]|r") end
local function formatTipCoin(c) local v = tonumber(c) or 0; return type(NS.FormatCopper) == "function" and NS.FormatCopper(v) or (tostring(v) .. "c") end
local function formatKindLine(bk, cLbl, eLbl, sLbl)
    local b = bk or EMPTY_BY_KIND
    local c, e, s = b.craft or EMPTY_BY_KIND.craft, b.enchant or EMPTY_BY_KIND.enchant, b.spike or EMPTY_BY_KIND.spike
    return string.format("|cff38bdf8%s:|r %d (%s)  |cffa855f7%s:|r %d (%s)  |cfff59e0b%s:|r %d (%s)",
        cLbl, c.count, formatTipCoin(c.copper), eLbl, e.count, formatTipCoin(e.copper), sLbl, s.count, formatTipCoin(s.copper))
end

-- Overlay State Machine & Panel Refreshers (Settings, Tips, Linker, Admin, ServiceLinker)
local function toggleOverlay(stateKey, panelField, fullCol, forceState, onOpen)
    local f = NS.MainFrame; if not f or not f[panelField] then return false end
    local open = forceState ~= nil and (forceState == true) or (not uiState[stateKey])
    uiState.settingsOpen, uiState.tipsOpen, uiState.stockOpen, uiState.myProgressOpen, uiState.linkerOpen, uiState.adminOpen, uiState.serviceLinkerOpen = false, false, false, false, false, false, false
    if open and type(NS.HideTourOverlay) == "function" then NS.HideTourOverlay() end
    call(f.settingsPanel, "Hide"); call(f.tipsPanel, "Hide"); call(f.stockPanel, "Hide"); call(f.myProgressPanel, "Hide"); call(f.linkerPanel, "Hide"); call(f.adminPanel, "Hide"); call(f.serviceLinkerPanel, "Hide")
    call(f.searchScopeMenu, "Hide"); call(f.qualityFilterMenu, "Hide")
    uiState[stateKey] = open
    if open then
        local showTop = (not fullCol) and (uiState.activeMode ~= "services")
        call(f.searchBarContainer, showTop and "Show" or "Hide"); call(f.filterBar, showTop and "Show" or "Hide")
        call(f.levelFilterBar, "Hide"); call(f.centerDirPanel, "Hide"); call(f.servicesCenterPanel, "Hide")
        if onOpen then onOpen(f) end
        f[panelField]:Show()
    elseif NS.ApplyActiveModeLayout then
        NS.ApplyActiveModeLayout()
    end
    if NS.RefreshMyProfessionButtons then NS.RefreshMyProfessionButtons() end
    NS.RefreshDirectory(); return open
end

function NS.RefreshSettingsPanel()
    local f = NS.MainFrame; if not f or not f.settingsPanel then return false end
    local s = (type(NS.GetSettings) == "function" and NS.GetSettings()) or (type(ZTYellowPagesDB) == "table" and ZTYellowPagesDB.settings) or {}
    local st = (type(NS.GetAuctionatorStatus) == "function" and NS.GetAuctionatorStatus()) or { available = false, enabled = false, label = "Not Detected" }
    call(f.optAuctionatorStatusText, "SetText", (st.enabled and "|cff22c55e" or (st.available and "|cff94a3b8" or "|cfff59e0b")) .. tostring(st.label) .. "|r")
    for _, t in ipairs({
        { f.optEnableAuctionator, "Auctionator Connector", s.enableAuctionator ~= false },
        { f.optShowPrices, "Show Active Pricing", s.showAuctionatorPrices ~= false },
        { f.optEnableTooltips, "Item/Spell Tooltips", s.enableTooltips ~= false },
        { f.optShowMinimap, "Minimap Button", s.showMinimap ~= false },
        { f.optAutoJoin, "Auto-Join ZTYellowPages", s.autoJoinChannel ~= false },
        { f.optParseTrade, "Passive Trade Parser", s.parseTradeChat ~= false },
    }) do
        if t[1] then call(t[1], "SetActive", t[3]); t[1]:SetText(t[2] .. ": " .. (t[3] and "ON" or "OFF")) end
    end
    if f.optListPrefixBox and type(f.optListPrefixBox.SetText) == "function" then
        local desired = type(s.shoppingListPrefix) == "string" and s.shoppingListPrefix or "ZT Yellow Pages: "
        if f.optListPrefixBox:GetText() ~= desired then
            f.optListPrefixBox._syncing = true; f.optListPrefixBox:SetText(desired); f.optListPrefixBox._syncing = false
        end
    end
    return true
end

function NS.RefreshLinkerPanel()
    local f = NS.MainFrame; if f and f.linkerProfBox and uiState.selectedProfession then f.linkerProfBox:SetText(uiState.selectedProfession) end
    return f ~= nil
end

function NS.RefreshAdminPanel() if NS.RefreshRightColumn then NS.RefreshRightColumn() end; return NS.MainFrame ~= nil end
function NS.SetServiceFormCategory(cat)
    local norm = (NS.NormalizeServiceCategory and NS.NormalizeServiceCategory(cat)) or (NS.SERVICE_CATEGORIES and NS.SERVICE_CATEGORIES[1]) or "Dungeons & Raids"
    uiState.serviceFormCategory = norm
    local opts = type(NS.GetServiceCategoryOptions) == "function" and NS.GetServiceCategoryOptions(norm) or { optionKind = "role", options = { "All" } }
    if opts.optionKind == "role" then
        uiState.serviceFormRole = (NS.NormalizeServiceRole and NS.NormalizeServiceRole(uiState.serviceFormRole)) or "All"
        uiState.serviceFormTag = nil
    else
        uiState.serviceFormRole = "All"
        uiState.serviceFormTag = (opts.options and opts.options[1]) or "All"
    end
    if NS.RefreshServiceLinkerPanel then NS.RefreshServiceLinkerPanel() end
    return norm
end
function NS.SetServiceFormRole(role)
    local norm = (NS.NormalizeServiceRole and NS.NormalizeServiceRole(role)) or "All"
    uiState.serviceFormRole = norm
    if NS.RefreshServiceLinkerPanel then NS.RefreshServiceLinkerPanel() end
    return norm
end
function NS.SetServiceFormTag(tag)
    local opts = type(NS.GetServiceCategoryOptions) == "function" and NS.GetServiceCategoryOptions(uiState.serviceFormCategory) or { optionKind = "tag", options = { "All" } }
    local chosen = (type(tag) == "string" and trim(tag) ~= "") and trim(tag) or ((opts.options and opts.options[1]) or "All")
    uiState.serviceFormTag = chosen
    if NS.RefreshServiceLinkerPanel then NS.RefreshServiceLinkerPanel() end
    return chosen
end
function NS.RefreshServiceLinkerPanel()
    local f = NS.MainFrame; if not f or not f.serviceLinkerPanel then return false end
    local cat = (NS.NormalizeServiceCategory and NS.NormalizeServiceCategory(uiState.serviceFormCategory)) or (NS.SERVICE_CATEGORIES and NS.SERVICE_CATEGORIES[1]) or "Dungeons & Raids"
    uiState.serviceFormCategory = cat
    local role = (NS.NormalizeServiceRole and NS.NormalizeServiceRole(uiState.serviceFormRole)) or "All"
    uiState.serviceFormRole = role
    local opts = type(NS.GetServiceCategoryOptions) == "function" and NS.GetServiceCategoryOptions(cat) or {
        optionKind = "role", optionLabel = "Role:", options = { "All", "Tank", "Healer", "DPS" },
        placeholder = "e.g. Full T2 Prot, fast run", titlePlaceholder = "e.g. Tank for Hire",
    }

    if f.serviceCatSelectBtn then
        f.serviceCatSelectBtn:SetText("|cffffd100" .. cat .. "|r")
    end
    local presets = (type(NS.GetServicePresets) == "function" and NS.GetServicePresets(cat)) or {}
    for i = 1, 6 do
        local btn = f.servicePresetBtns and f.servicePresetBtns[i]
        if btn then
            local pTitle = presets[i]
            if pTitle then
                btn._presetTitle = pTitle
                local shortLbl = #pTitle > 22 and (pTitle:sub(1, 20) .. "..") or pTitle
                btn:SetText("|cffcbd5e1" .. shortLbl .. "|r")
                btn:Show()
            else
                btn._presetTitle = nil; btn:Hide()
            end
        end
    end

    call(f.serviceOptionLabel, "SetText", "|cffcbd5e1" .. tostring(opts.optionLabel or "Role:") .. "|r")
    local optList = type(opts.options) == "table" and opts.options or {}
    local activeTag = uiState.serviceFormTag or optList[1] or "All"
    if opts.optionKind == "tag" then
        local validTag = false
        for i = 1, #optList do if optList[i] == activeTag then validTag = true; break end end
        if not validTag then activeTag = optList[1] or "All"; uiState.serviceFormTag = activeTag end
    end
    f.serviceRoleOptionBtns = {}
    for i = 1, 4 do
        local ob = f.serviceOptionBtns and f.serviceOptionBtns[i]
        local val = optList[i]
        if ob then
            if val then
                ob._optionValue = val
                local isActive = (opts.optionKind == "role") and (role == val) or (activeTag == val)
                call(ob, "SetActive", isActive)
                ob:SetText((isActive and "|cffffd100" or "|cffcbd5e1") .. val .. "|r")
                ob:Show()
                if opts.optionKind == "role" then f.serviceRoleOptionBtns[val] = ob end
            else
                ob._optionValue = nil; ob:Hide()
            end
        end
    end

    if f.serviceTitleBox and f.serviceTitleBox.placeholder and type(opts.titlePlaceholder) == "string" then
        call(f.serviceTitleBox.placeholder, "SetText", "|cff64748b" .. opts.titlePlaceholder .. "|r")
    end
    if f.serviceNoteBox and f.serviceNoteBox.placeholder and type(opts.placeholder) == "string" then
        call(f.serviceNoteBox.placeholder, "SetText", "|cff64748b" .. opts.placeholder .. "|r")
    end

    local mine = (type(NS.GetMyServices) == "function" and NS.GetMyServices()) or {}
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    local limit, isUnlocked = NS.DEFAULT_MAX_SERVICE_LISTINGS or 1, false
    if me and type(NS.GetPlayerServiceLimit) == "function" then
        limit, isUnlocked = NS.GetPlayerServiceLimit(me)
    end
    call(f.myServicesHeader, "SetText", string.format("|cffffd100MY ACTIVE SERVICES|r |cff94a3b8(%d)|r", #mine))
    if f.serviceSlotStatusText then
        if isUnlocked then
            f.serviceSlotStatusText:SetText(string.format("|cff22c55eSlots: %d / %d (Verified Extra Slots)|r", #mine, limit))
        elseif #mine >= limit then
            f.serviceSlotStatusText:SetText(string.format("|cfff59e0bSlots: %d / %d (Free Limit)|r", #mine, limit))
        else
            f.serviceSlotStatusText:SetText(string.format("|cff94a3b8Slots: %d / %d (Free)|r", #mine, limit))
        end
    end
    if f.serviceUnlockBtn then
        if (not isUnlocked) or (#mine >= limit) then f.serviceUnlockBtn:Show() else f.serviceUnlockBtn:Hide() end
    end
    call(f.myServicesEmptyText, #mine == 0 and "Show" or "Hide")
    for s = 1, 5 do
        local r = f.myServicesRows and f.myServicesRows[s]
        local it = mine[s]
        if r then
            if it then
                r._serviceId = it.id
                local roleStr = (it.role and it.role ~= "All") and (" [" .. it.role .. "]") or ""
                local feeStr = (it.fee and it.fee ~= "") and (" |cffffd100(" .. it.fee .. ")|r") or ""
                r.leftText:SetText("|cff7dd3fc[" .. tostring(it.category or "") .. "]|r |cfff1f5f9" .. tostring(it.title or "") .. "|r|cff94a3b8" .. roleStr .. "|r" .. feeStr)
                r:Show()
            else
                r._serviceId = nil; r:Hide()
            end
        end
    end
    return true
end
function NS.ToggleSettingsPanel(force) return toggleOverlay("settingsOpen", "settingsPanel", true, force, NS.RefreshSettingsPanel) end
function NS.ToggleTipsPanel(force) return toggleOverlay("tipsOpen", "tipsPanel", true, force, NS.RefreshTipsPanel) end
function NS.ToggleLinkerPanel(force) return toggleOverlay("linkerOpen", "linkerPanel", false, force, NS.RefreshLinkerPanel) end
function NS.ToggleServiceLinkerPanel(force)
    if force ~= false and not uiState.serviceLinkerOpen then
        uiState.activeMode = "services"
        if uiState.selectedServiceCategory then uiState.serviceFormCategory = uiState.selectedServiceCategory end
    end
    return toggleOverlay("serviceLinkerOpen", "serviceLinkerPanel", true, force, NS.RefreshServiceLinkerPanel)
end
function NS.ToggleAdminPanel(force) return (NS.IsLocalAdmin and NS.IsLocalAdmin()) and toggleOverlay("adminOpen", "adminPanel", false, force, NS.RefreshAdminPanel) or false end

local function renderTextLines(lines, items, fmtFn, emptyMsg)
    if not lines then return end
    for i = 1, #lines do local e = items and items[i]; lines[i]:SetText(e and fmtFn(i, e) or (i == 1 and emptyMsg or "")) end
end

local function renderFeedRows(rows, feed, visRows, offsetKey, sb, emptyText, fmtRow)
    local total = #feed
    local off = math.max(0, math.min(uiState[offsetKey] or 0, math.max(0, total - visRows)))
    uiState[offsetKey] = off
    local rowW = (call(sb, "UpdateState", total, visRows, off) == true) and 420 or 432
    call(emptyText, total == 0 and "Show" or "Hide")
    for s = 1, visRows do
        local r, it = rows and rows[s], feed[off + s]
        if r then if it then r:SetWidth(rowW); fmtRow(r, it); r:Show() else r._tipId = nil; r:Hide() end end
    end
    return total
end

function NS.RefreshTipsPanel()
    local f = NS.MainFrame; if not f or not f.tipsPanel then return false end
    local isAdmin = (NS.IsLocalAdmin and NS.IsLocalAdmin()) == true
    if (not isAdmin) or uiState.tipsSubTab ~= "admin" or not f.tipsAdminView then uiState.tipsSubTab = "mine" end
    call(f.tipsTabMineBtn, "SetActive", uiState.tipsSubTab == "mine"); call(f.tipsTabAdminBtn, "SetActive", uiState.tipsSubTab == "admin")

    if uiState.tipsSubTab == "admin" and isAdmin and f.tipsAdminView then
        call(f.tipsMineView, "Hide"); f.tipsAdminView:Show()
        local sum = (type(NS.GetAdminTipSummary) == "function" and NS.GetAdminTipSummary()) or {
            todayCopper = 0, weekCopper = 0, allTimeCopper = 0, totalCount = 0, uniqueCrafters = 0,
            viaProfDirCopper = 0, viaProfDirPct = 0, byKind = EMPTY_BY_KIND, topCrafters = {}, topRecipes = {}, recent = {},
        }
        f.lastAdminTipSummary = sum
        call(f.tipsAdminTotalsText, "SetText", string.format("|cff94a3b8Today:|r %s   |cff94a3b87d:|r %s   |cff94a3b8All:|r %s", formatTipCoin(sum.todayCopper), formatTipCoin(sum.weekCopper), formatTipCoin(sum.allTimeCopper)))
        call(f.tipsAdminProfDirText, "SetText", string.format("|cff22c55evia ZT Yellow Pages:|r %s (%d%%)   |cff94a3b8Crafters:|r |cfff1f5f9%d|r   |cff94a3b8Tips:|r |cfff1f5f9%d|r", formatTipCoin(sum.viaProfDirCopper), tonumber(sum.viaProfDirPct) or 0, tonumber(sum.uniqueCrafters) or 0, tonumber(sum.totalCount) or 0))
        call(f.tipsAdminKindText, "SetText", formatKindLine(sum.byKind, "Craft", "Ench", "Spike"))
        renderTextLines(f.tipsAdminCrafterLines, sum.topCrafters, function(i, e) return string.format("|cffffd100%d.|r |cfff1f5f9%s|r  %s |cff94a3b8(%d, avg %s)|r", i, e.name, formatTipCoin(e.totalCopper), e.count, formatTipCoin(e.avgCopper)) end, "|cff64748bNo shard crafter tips reported yet.|r")
        renderTextLines(f.tipsAdminRecipeLines, sum.topRecipes, function(i, e) return string.format("|cffffd100%d.|r |cfff1f5f9%s|r  avg %s |cff94a3b8(%dx, %s)|r", i, e.recipe, formatTipCoin(e.avgCopper), e.count, formatTipCoin(e.totalCopper)) end, "|cff64748bNo recipe tip data yet.|r")
        local total = renderFeedRows(f.tipsAdminRows, sum.recent or {}, TIPS_ADMIN_ROWS, "tipsAdminScrollOffset", f.tipsAdminScrollbar, f.tipsAdminEmptyText, function(r, it)
            r.leftText:SetText(string.format("%s |cfff1f5f9%s|r |cff94a3b8-|r |cffcbd5e1%s|r%s", formatKindBadge(it.kind), tostring(it.crafterName or ""), tostring(it.recipe or ""), it.viaProfDir and " |cff22c55e[ZT Yellow Pages]|r" or ""))
            r.rightText:SetText(formatTipCoin(it.tipCopper))
        end)
        call(f.tipsAdminFeedHeader, "SetText", string.format("|cffffd100RECENT SHARD TIP FEED|r |cff94a3b8(%d)|r", total)); return true
    end

    call(f.tipsAdminView, "Hide"); call(f.tipsMineView, "Show")
    local sum = (type(NS.GetLocalTipSummary) == "function" and NS.GetLocalTipSummary()) or { todayCopper = 0, weekCopper = 0, allTimeCopper = 0, viaProfDirCopper = 0, viaProfDirCount = 0, byKind = EMPTY_BY_KIND, recent = {} }
    local cr = (type(NS.GetLocalCraftedSummary) == "function" and NS.GetLocalCraftedSummary()) or { totalCreated = 0, totalTipped = 0, recipes = {} }
    f.lastLocalTipSummary, f.lastLocalCraftedSummary = sum, cr
    call(f.tipsMineEarningsText, "SetText", string.format("|cff94a3b8Today:|r %s   |cff94a3b87d:|r %s   |cff94a3b8All-Time:|r %s", formatTipCoin(sum.todayCopper), formatTipCoin(sum.weekCopper), formatTipCoin(sum.allTimeCopper)))
    call(f.tipsMineProfDirText, "SetText", string.format("|cff22c55evia ZT Yellow Pages:|r %s (%d)   |cff94a3b8Items Created:|r |cfff1f5f9%d|r |cff94a3b8(%d tipped)|r", formatTipCoin(sum.viaProfDirCopper), tonumber(sum.viaProfDirCount) or 0, tonumber(cr.totalCreated) or 0, tonumber(cr.totalTipped) or 0))
    call(f.tipsMineKindText, "SetText", formatKindLine(sum.byKind, "Crafts", "Enchants", "Spikes/Kits"))
    renderTextLines(f.tipsMineTopLines, cr.recipes, function(_, e)
        local tip = e.tippedCount > 0 and string.format("  |cff94a3b8Tips:|r %s (%d, avg %s)", formatTipCoin(e.totalTipCopper), e.tippedCount, formatTipCoin(e.avgTipCopper)) or "  |cff64748bNo tips yet|r"
        return string.format("%s |cfff1f5f9%s|r |cff94a3b8x%d created|r%s", formatKindBadge(e.kind), e.name, e.count, tip)
    end, "|cff64748bCraft an item, apply an enchant/spike, or receive a trade tip to start tracking.|r")
    local total = renderFeedRows(f.tipsMineRows, sum.recent or {}, TIPS_LEDGER_ROWS, "tipsScrollOffset", f.tipsMineScrollbar, f.tipsMineEmptyText, function(r, it)
        r._tipId = it.id
        local cust = (type(it.customer) == "string" and it.customer ~= "") and (" |cff94a3b8(" .. it.customer .. ")|r") or ""
        r.leftText:SetText(formatKindBadge(it.kind) .. " |cfff1f5f9" .. tostring(it.recipe or "") .. "|r" .. cust .. (it.viaProfDir and " |cff22c55e[ZT Yellow Pages]|r" or "") .. (it.source == "mail" and " |cff7dd3fc[Mail]|r" or ""))
        r.rightText:SetText(formatTipCoin(it.tipCopper))
    end)
    call(f.tipsMineLedgerHeader, "SetText", string.format("|cffffd100RECENT TIP LEDGER|r |cff94a3b8(%d)|r", total)); return true
end

function NS.SetTipsSubTab(tab)
    local f = NS.MainFrame
    uiState.tipsSubTab = (tab == "admin" and NS.IsLocalAdmin and NS.IsLocalAdmin() and f and f.tipsAdminView) and "admin" or "mine"
    NS.RefreshTipsPanel(); return uiState.tipsSubTab
end
NS.SetTipsTab = NS.SetTipsSubTab

function NS.ScrollTipsLedger(delta)
    local sum = (type(NS.GetLocalTipSummary) == "function" and NS.GetLocalTipSummary()) or { recent = {} }
    uiState.tipsScrollOffset = math.max(0, math.min((uiState.tipsScrollOffset or 0) + (tonumber(delta) or 0), math.max(0, #(sum.recent or {}) - TIPS_LEDGER_ROWS)))
    NS.RefreshTipsPanel(); return uiState.tipsScrollOffset
end

function NS.ScrollAdminTipsFeed(delta)
    if not (NS.IsLocalAdmin and NS.IsLocalAdmin()) then return 0 end
    local sum = (type(NS.GetAdminTipSummary) == "function" and NS.GetAdminTipSummary()) or { recent = {} }
    uiState.tipsAdminScrollOffset = math.max(0, math.min((uiState.tipsAdminScrollOffset or 0) + (tonumber(delta) or 0), math.max(0, #(sum.recent or {}) - TIPS_ADMIN_ROWS)))
    NS.RefreshTipsPanel(); return uiState.tipsAdminScrollOffset
end

function NS.RefreshMyProgressPanel()
    local f = NS.MainFrame; if not f or not f.myProgressPanel then return nil end
    local ranked = (type(NS.GetPlayerRankedProfessions) == "function" and NS.GetPlayerRankedProfessions()) or {}
    local activeProf = nil
    for i = 1, #ranked do
        if ranked[i].name == uiState.myProgressProf then activeProf = ranked[i]; break end
    end
    if not activeProf and #ranked > 0 then activeProf = ranked[1] end
    if not activeProf then
        uiState.myProgressProf = nil
        call(f.myProgressTitle, "SetText", "|cffffd100My Profession Progress|r")
        call(f.myProgressEmptyText, "SetText", "|cff94a3b8No ranked crafting professions detected yet.|r")
        call(f.myProgressEmptyText, "Show")
        for i = 1, #(f.myProgressTabs or {}) do f.myProgressTabs[i]:Hide() end
        for i = 1, #(f.myProgressBarSegs or {}) do f.myProgressBarSegs[i]:Hide() end
        for i = 1, #(f.myProgressRows or {}) do f.myProgressRows[i]:Hide() end
        call(f.myProgressScrollbar, "UpdateState", 0, MY_PROGRESS_ROWS, 0)
        return nil
    end
    uiState.myProgressProf = activeProf.name
    if f.myProgressOpenProfBtn then
        f.myProgressOpenProfBtn._skillLineID = activeProf.skillLineID
        f.myProgressOpenProfBtn._profName = activeProf.name
    end

    local query = uiState.myProgressQuery or ""
    if f.myProgressSearchBox and type(f.myProgressSearchBox.GetText) == "function" then
        query = f.myProgressSearchBox:GetText() or ""
        uiState.myProgressQuery = query
    end

    local data = (type(NS.GetMyProfessionRecipes) == "function" and NS.GetMyProfessionRecipes(activeProf.name, {
        mode = uiState.myProgressMode or "missing",
        quality = uiState.myProgressQuality,
        source = uiState.myProgressSource or "all",
        query = query,
    })) or { profession = activeProf.name, learnedCount = 0, missingCount = 0, totalCount = 0, pct = 0, tiers = {}, items = {} }
    f.myProgressData = data

    local pIconTag = (NS.GetProfessionLucideIcon and NS.FormatLucideInlineIcon and NS.FormatLucideInlineIcon(NS.GetProfessionLucideIcon(activeProf.name), 14) .. " ") or ""
    local spTag = ""
    if data.spec and data.specName then
        local spIc = (NS.GetSpecializationLucideIcon and NS.FormatLucideInlineIcon and NS.FormatLucideInlineIcon(NS.GetSpecializationLucideIcon(data.spec), 13) .. " ") or ""
        spTag = " " .. spIc .. "|cfff59e0b" .. data.specName .. "|r"
    end
    local rankStr = (tonumber(activeProf.rank) or 0) > 0
        and ((tonumber(activeProf.maxRank) or 0) > 0 and string.format(" (%d/%d)", activeProf.rank, activeProf.maxRank) or string.format(" (%d)", activeProf.rank))
        or ""
    call(f.myProgressTitle, "SetText", pIconTag .. "|cffffd100" .. activeProf.name .. "|r" .. spTag .. " |cff94a3b8" .. rankStr .. "|r  |cfff5c43d" .. string.format("%.1f%%", data.pct or 0) .. "|r")

    -- Render ranked profession tabs (up to 4)
    local shownTabs = math.min(#ranked, 4)
    local xTab = 10
    for i = 1, #(f.myProgressTabs or {}) do
        local tb = f.myProgressTabs[i]
        if i <= shownTabs then
            local rp = ranked[i]
            local isAct = (rp.name == activeProf.name)
            local rpData = isAct and data or (type(NS.GetMyProfessionRecipes) == "function" and NS.GetMyProfessionRecipes(rp.name, { mode = "missing" })) or { pct = 0 }
            local ic = (NS.GetProfessionLucideIcon and NS.FormatLucideInlineIcon and NS.FormatLucideInlineIcon(NS.GetProfessionLucideIcon(rp.name), 12) .. " ") or ""
            local rawTxt = string.format("%s %.1f%%", rp.name, rpData.pct or 0)
            local w = math.max(90, math.min(148, math.floor(#rawTxt * 5.6 + 26)))
            tb._profName = rp.name
            tb:SetSize(w, 20)
            call(tb, "SetActive", isAct)
            U.updateBackdropColors(tb, isAct and THEME.rowSelectedBg or THEME.insetBg, isAct and THEME.goldBorder or THEME.btnDefaultBorder)
            tb:SetText(string.format("%s%s%s|r %s%.1f%%|r", ic, isAct and "|cffffffff" or "|cff94a3b8", rp.name, isAct and "|cfff5c43d" or "|cff7dd3fc", rpData.pct or 0))
            call(tb, "ClearAllPoints"); tb:SetPoint("TOPLEFT", f.myProgressPanel, "TOPLEFT", xTab, -40)
            xTab = xTab + w + 5
            tb:Show()
        else
            tb._profName = nil; tb:Hide()
        end
    end

    -- Render interactive 5-tier stacked progress bar (click any segment to filter by rarity)
    local tierStyles = NS._CHAR_PROGRESS_TIERS or {}
    local activeTiers = {}
    for i = 1, #(data.tiers or {}) do
        if (data.tiers[i].total or 0) > 0 then activeTiers[#activeTiers + 1] = data.tiers[i] end
    end
    local nSeg, barTrackW, segGap = #activeTiers, 444, 3
    local usableW = math.max(60, barTrackW - math.max(0, nSeg - 1) * segGap)
    local labels, minWs, sumMinW = {}, {}, 0
    for i = 1, nSeg do
        local td = activeTiers[i]
        local pctInt = td.total > 0 and math.floor(((td.learned / td.total) * 100) + 0.5) or 0
        labels[i] = string.format("%d/%d %d%%", td.learned, td.total, pctInt)
        minWs[i] = math.max(40, math.floor(#labels[i] * 5.6 + 8))
        sumMinW = sumMinW + minWs[i]
    end
    local extraW = math.max(0, usableW - sumMinW)
    local xCur, assW = 2, 0
    for i = 1, #(f.myProgressBarSegs or {}) do
        local seg = f.myProgressBarSegs[i]
        if i <= nSeg then
            local td = activeTiers[i]
            local st = tierStyles[td.quality] or tierStyles[1]
            local share = (data.totalCount > 0) and (td.total / data.totalCount) or (1 / math.max(1, nSeg))
            local segW = (i == nSeg) and math.max(38, usableW - assW) or (sumMinW > usableW and math.max(38, math.floor((usableW * (minWs[i] / sumMinW)) + 0.5)) or (minWs[i] + math.floor((extraW * share) + 0.5)))
            assW = assW + segW
            local isSelQ = (uiState.myProgressQuality == td.quality)
            seg._tierData, seg._profName, seg._labelText = td, activeProf.name, labels[i]
            seg:SetSize(segW, 18)
            call(seg, "ClearAllPoints"); seg:SetPoint("LEFT", f.myProgressBarTrack, "LEFT", xCur, 0)
            U.updateBackdropColors(seg, st.shadow, isSelQ and THEME.goldFocusBorder or st.border)
            local fillW = math.max(0, math.min(segW, math.floor((segW * (td.total > 0 and (td.learned / td.total) or 0)) + 0.5)))
            seg.shadowLabel:SetText("|cff" .. st.hex .. labels[i] .. "|r")
            seg.solidLabel:SetText("|cff05070d" .. labels[i] .. "|r")
            if fillW > 0 then U.setTextureColor(seg.fillTex, st.bright); seg.fillClip:SetSize(fillW, 18); seg.fillClip:Show()
            else seg.fillClip:SetSize(0, 18); seg.fillClip:Hide() end
            seg:Show()
            xCur = xCur + segW + segGap
        else
            seg._tierData = nil; seg:Hide()
        end
    end

    -- Update filter pills
    local mode = uiState.myProgressMode or "missing"
    if f.myProgressMissingBtn then call(f.myProgressMissingBtn, "SetActive", mode == "missing"); f.myProgressMissingBtn:SetText(string.format("Missing (%d)", data.missingCount or 0)) end
    if f.myProgressLearnedBtn then call(f.myProgressLearnedBtn, "SetActive", mode == "learned"); f.myProgressLearnedBtn:SetText(string.format("Learned (%d)", data.learnedCount or 0)) end
    if f.myProgressAllBtn then call(f.myProgressAllBtn, "SetActive", mode == "all"); f.myProgressAllBtn:SetText(string.format("All (%d)", data.totalCount or 0)) end
    if f.myProgressSourceBtn then
        local curSrc = uiState.myProgressSource or "all"
        local lbl = "Source: All"
        for i = 1, #MY_PROGRESS_SOURCES do if MY_PROGRESS_SOURCES[i].key == curSrc then lbl = MY_PROGRESS_SOURCES[i].label; break end end
        call(f.myProgressSourceBtn, "SetActive", curSrc ~= "all")
        f.myProgressSourceBtn:SetText(lbl)
    end

    -- Render scrollable recipe + How-to-Get rows
    local items = data.items or {}
    local total = #items
    local maxOff = math.max(0, total - MY_PROGRESS_ROWS)
    local off = math.max(0, math.min(tonumber(uiState.myProgressScrollOffset) or 0, maxOff))
    uiState.myProgressScrollOffset = off
    local hasBar = (call(f.myProgressScrollbar, "UpdateState", total, MY_PROGRESS_ROWS, off) == true)
    local rowW = hasBar and 434 or 444
    call(f.myProgressEmptyText, total == 0 and "Show" or "Hide")
    if total == 0 then
        call(f.myProgressEmptyText, "SetText", mode == "missing" and "|cff22c55eNo missing recipes matching this filter!|r" or "|cff94a3b8No recipes matching this filter.|r")
    end

    local visCnt = math.max(0, math.min(MY_PROGRESS_ROWS, total - off))
    for s = 1, MY_PROGRESS_ROWS do
        local row = f.myProgressRows[s]
        if s <= visCnt and row then
            local it = items[off + s]
            row._entry = it
            row:SetWidth(rowW)
            local qHex = (NS.GetQualityHex and NS.GetQualityHex(it.quality)) or "ffffff"
            local specIcon = (it.spec and NS.GetSpecializationLucideIcon and NS.FormatLucideInlineIcon and (" " .. NS.FormatLucideInlineIcon(NS.GetSpecializationLucideIcon(it.spec), 12))) or ""
            row.titleText:SetText("|cff" .. qHex .. it.name .. "|r" .. specIcon .. " |cff64748bLv " .. tostring(it.effectiveLevel or 1) .. "|r")
            local badge = it.learned and "|cff22c55eLearned|r" or "|cfff59e0bMissing|r"
            if it.ahCopper and not it.learned and type(NS.FormatCopper) == "function" then
                badge = "|cff7dd3fcAH " .. NS.FormatCopper(it.ahCopper) .. "|r  " .. badge
            end
            row.rightText:SetText(badge)
            local src = it.source or { color = "cbd5e1", text = "Profession Trainer" }
            row.sourceText:SetText("|cff" .. tostring(src.color or "cbd5e1") .. tostring(src.text or "") .. "|r")
            row:Show()
        elseif row then
            row._entry = nil; row:Hide()
        end
    end
    return data
end

function NS.ToggleMyProgressPanel(force, profName)
    if type(profName) == "string" and profName ~= "" then
        local np = (NS.NormalizeProfession and NS.NormalizeProfession(profName)) or profName
        if uiState.myProgressProf ~= np then
            uiState.myProgressProf = np
            uiState.myProgressQuality = nil
            uiState.myProgressScrollOffset = 0
        end
    end
    return toggleOverlay("myProgressOpen", "myProgressPanel", true, force, function()
        uiState.myProgressScrollOffset = 0
        NS.RefreshMyProgressPanel()
    end)
end

function NS.ScrollMyProgress(delta)
    local total = #((NS.MainFrame and NS.MainFrame.myProgressData and NS.MainFrame.myProgressData.items) or {})
    local maxOff = math.max(0, total - MY_PROGRESS_ROWS)
    uiState.myProgressScrollOffset = math.max(0, math.min((uiState.myProgressScrollOffset or 0) + (tonumber(delta) or 0), maxOff))
    NS.RefreshMyProgressPanel()
    return uiState.myProgressScrollOffset
end

function NS.GetMyStockBrowserList(opts)
    opts = type(opts) == "table" and opts or {}
    local tab = tostring(opts.tab or uiState.stockTab or "craftable"):lower()
    local q = trim(tostring(opts.query or uiState.stockQuery or "")):lower()
    local cfg = (type(NS.EnsureStockConfig) == "function" and NS.EnsureStockConfig()) or { enabled = false, items = {} }
    local shard = NS.GetActiveShard and NS.GetActiveShard() or { crafters = {} }
    local me = NS.GetLocalPlayerKey and NS.GetLocalPlayerKey() or nil
    local myCrafter = me and shard.crafters and shard.crafters[me] or nil

    local learnedMap = {}
    if type(myCrafter) == "table" and type(myCrafter.recipes) == "table" then
        for rName, on in pairs(myCrafter.recipes) do if on then learnedMap[rName] = true end end
    end
    if type(ZTYellowPagesCharDB) == "table" and type(ZTYellowPagesCharDB.professions) == "table" then
        for _, pData in pairs(ZTYellowPagesCharDB.professions) do
            if type(pData) == "table" and type(pData.recipes) == "table" then
                for rName, on in pairs(pData.recipes) do if on then learnedMap[rName] = true end end
            end
        end
    end
    for rName in pairs(cfg.items or {}) do learnedMap[rName] = true end

    local allCount, craftableCount, activeCount, rows = 0, 0, 0, {}
    for rName in pairs(learnedMap) do
        allCount = allCount + 1
        local cat = (NS.GetCatalogRecipe and NS.GetCatalogRecipe(rName)) or { name = rName, quality = 1, profession = "" }
        local liveTotal, craftable, premade = 0, 0, 0
        if type(NS.GetRecipeCraftableAndPremadeCount) == "function" then
            liveTotal, craftable, premade = NS.GetRecipeCraftableAndPremadeCount(cat)
        end
        local ic = cfg.items[rName] or { enabled = false, cap = 0, price = "" }
        local isOn = (ic.enabled == true)
        if liveTotal > 0 then craftableCount = craftableCount + 1 end
        if isOn then activeCount = activeCount + 1 end

        local tabOk = (tab == "all") or (tab == "craftable" and liveTotal > 0) or (tab == "active" and isOn)
        local qOk = (q == "") or rName:lower():find(q, 1, true) or (type(cat.profession) == "string" and cat.profession:lower():find(q, 1, true))
        if tabOk and qOk then
            local cap = math.max(0, math.floor(tonumber(ic.cap) or 0))
            local advQty = (cfg.enabled == true and isOn and liveTotal > 0) and ((cap > 0) and math.min(cap, liveTotal) or liveTotal) or 0
            rows[#rows + 1] = {
                name = rName, profession = cat.profession or "", quality = tonumber(cat.quality) or 1,
                itemID = tonumber(cat.itemID) or 0, spellID = tonumber(cat.spellID) or 0, reagents = cat.reagents,
                liveTotal = liveTotal, craftable = craftable, premade = premade,
                enabled = isOn, cap = cap, price = tostring(ic.price or ""), advertisedQty = advQty,
            }
        end
    end

    table.sort(rows, function(a, b)
        if a.enabled ~= b.enabled then return a.enabled end
        if a.liveTotal ~= b.liveTotal then return a.liveTotal > b.liveTotal end
        if a.quality ~= b.quality then return a.quality > b.quality end
        return a.name < b.name
    end)

    return {
        masterEnabled = cfg.enabled == true,
        allCount = allCount, craftableCount = craftableCount, activeCount = activeCount,
        items = rows,
    }
end

function NS.RefreshStockPanel()
    local f = NS.MainFrame; if not f or not f.stockPanel then return nil end
    local q = uiState.stockQuery or ""
    if f.stockSearchBox and type(f.stockSearchBox.GetText) == "function" then
        q = f.stockSearchBox:GetText() or ""; uiState.stockQuery = q
    end
    local data = NS.GetMyStockBrowserList({ tab = uiState.stockTab or "craftable", query = q })
    f.stockData = data

    local masterOn = data.masterEnabled == true
    if f.stockMasterBtn then
        call(f.stockMasterBtn, "SetActive", masterOn)
        f.stockMasterBtn:SetText(masterOn and "|cff22c55eShare Stock: ON|r" or "|cff94a3b8Share Stock: OFF|r")
    end
    if f.stockTitleText then
        f.stockTitleText:SetText("|cffffd100My Crafter Stock|r |cff94a3b8(" .. tostring(data.activeCount) .. " active)|r")
    end

    local tab = uiState.stockTab or "craftable"
    if f.stockTabCraftableBtn then call(f.stockTabCraftableBtn, "SetActive", tab == "craftable"); f.stockTabCraftableBtn:SetText(string.format("Craftable (%d)", data.craftableCount)) end
    if f.stockTabActiveBtn then call(f.stockTabActiveBtn, "SetActive", tab == "active"); f.stockTabActiveBtn:SetText(string.format("Active (%d)", data.activeCount)) end
    if f.stockTabAllBtn then call(f.stockTabAllBtn, "SetActive", tab == "all"); f.stockTabAllBtn:SetText(string.format("All (%d)", data.allCount)) end

    local items = data.items or {}
    local total = #items
    local maxOff = math.max(0, total - STOCK_VISIBLE_ROWS)
    local off = math.max(0, math.min(tonumber(uiState.stockScrollOffset) or 0, maxOff))
    uiState.stockScrollOffset = off
    local hasBar = (call(f.stockScrollbar, "UpdateState", total, STOCK_VISIBLE_ROWS, off) == true)
    local rowW = hasBar and 434 or 444
    call(f.stockEmptyText, total == 0 and "Show" or "Hide")
    if total == 0 then
        call(f.stockEmptyText, "SetText", tab == "craftable"
            and "|cff94a3b8No craftable recipes detected in bags/bank/mail. Open a profession to scan!|r"
            or "|cff94a3b8No learned recipes match this filter.|r")
    end

    local visCnt = math.max(0, math.min(STOCK_VISIBLE_ROWS, total - off))
    for s = 1, STOCK_VISIBLE_ROWS do
        local row = f.stockRows[s]
        if s <= visCnt and row then
            local it = items[off + s]
            row._entry = it
            row:SetWidth(rowW)
            call(row.toggleBtn, "SetActive", it.enabled)
            row.toggleBtn:SetText(it.enabled and "|cff22c55eON|r" or "|cff64748bOFF|r")
            local qHex = (NS.GetQualityHex and NS.GetQualityHex(it.quality)) or "ffffff"
            row.titleText:SetText("|cff" .. qHex .. it.name .. "|r")
            local sub = it.premade > 0
                and string.format("|cff94a3b8Craft: %d | Premade: %d (%d max)|r", it.craftable, it.premade, it.liveTotal)
                or (it.liveTotal > 0 and string.format("|cff94a3b8Craftable: %d max|r", it.liveTotal) or "|cff64748bOut of mats (auto-hidden)|r")
            row.subText:SetText(sub)
            local capTxt = it.cap > 0 and string.format("%d/%d", math.min(it.cap, it.liveTotal), it.liveTotal) or string.format("Max(%d)", it.liveTotal)
            call(row.capBtn, "SetActive", it.cap == 0)
            row.capBtn:SetText(capTxt)
            if row.priceBox and row.priceBox:GetText() ~= it.price then
                row.priceBox._syncing = true; row.priceBox:SetText(it.price); row.priceBox._syncing = false
            end
            row:Show()
        elseif row then
            row._entry = nil; row:Hide()
        end
    end
    return data
end

function NS.ToggleStockPanel(force)
    return toggleOverlay("stockOpen", "stockPanel", true, force, function()
        uiState.stockScrollOffset = 0
        NS.RefreshStockPanel()
    end)
end

function NS.ScrollStock(delta)
    local total = #((NS.MainFrame and NS.MainFrame.stockData and NS.MainFrame.stockData.items) or {})
    local maxOff = math.max(0, total - STOCK_VISIBLE_ROWS)
    uiState.stockScrollOffset = math.max(0, math.min((uiState.stockScrollOffset or 0) + (tonumber(delta) or 0), maxOff))
    NS.RefreshStockPanel()
    return uiState.stockScrollOffset
end

-- Overlay Panel Builders (Settings, Tips, MyProgress, Linker, Admin, SpotPaste Modal)
local function createOverlayShell(parent, w, h, rel, relPt, yOff, titleText, onClose)
    local p = place(NS.CreateElevatedCard(parent, w, h, "top"), "TOPLEFT", rel, relPt, 0, yOff); p:Hide()
    local title = place(addText(p, "GameFontNormal", titleText), "TOPLEFT", p, "TOPLEFT", 12, -12)
    local closeBtn = place(makeBtn(p, 58, 22, "default", "Close", onClose), "TOPRIGHT", p, "TOPRIGHT", -10, -10)
    addDivider(p, -38, 10); return p, title, closeBtn
end

local function buildSettingsPanel(f)
    local sp, _, closeBtn = createOverlayShell(f.centerColumn, 468, 482, f.centerColumn, "TOPLEFT", 0,
        "|cffffd100Settings|r |cff94a3b8(ZT Yellow Pages v" .. tostring(NS.VERSION or "1.5.0") .. ")|r", function() NS.ToggleSettingsPanel(false) end)
    f.settingsPanel, f.settingsCloseBtn = sp, closeBtn

    local ac = place(NS.CreateElevatedCard(sp, 444, 192, "left"), "TOPLEFT", sp, "TOPLEFT", 12, -48); f.settingsAuctionatorCard = ac
    place(addText(ac, "GameFontNormalSmall", "|cffffd100AUCTIONATOR CONNECTOR|r"), "TOPLEFT", ac, "TOPLEFT", 12, -10)
    f.optAuctionatorStatusBadge = place(makeBox(ac, 210, 20, THEME.insetBg, THEME.btnDefaultBorder), "TOPRIGHT", ac, "TOPRIGHT", -10, -7)
    f.optAuctionatorStatusText = place(addText(f.optAuctionatorStatusBadge, "GameFontHighlightSmall", "|cfff59e0bNot Detected|r"), "CENTER", f.optAuctionatorStatusBadge, "CENTER", 0, 0)

    local function toggleOpt(key, refreshDir, extraFn)
        local s = NS.GetSettings(); local nv = not (s[key] ~= false); s[key] = nv
        if extraFn then extraFn(nv) end; NS.RefreshSettingsPanel(); if refreshDir then NS.RefreshDirectory() end
    end
    f.optEnableAuctionator = place(makeBtn(ac, 206, 26, "pill", "Auctionator Connector: ON", function() toggleOpt("enableAuctionator", true) end), "TOPLEFT", ac, "TOPLEFT", 12, -38)
    f.optShowPrices = place(makeBtn(ac, 206, 26, "pill", "Show Active Pricing: ON", function() toggleOpt("showAuctionatorPrices", true) end), "LEFT", f.optEnableAuctionator, "RIGHT", 8, 0)

    local pLbl = place(addText(ac, "GameFontNormalSmall", "|cffcbd5e1Shopping List Prefix:|r"), "TOPLEFT", f.optEnableAuctionator, "BOTTOMLEFT", 0, -14)
    local function savePrefix() if f.optListPrefixBox and not f.optListPrefixBox._syncing then local v = f.optListPrefixBox:GetText(); if type(v) == "string" then NS.GetSettings().shoppingListPrefix = v end end end
    f.optListPrefixBox = place(NS.CreateModernInput(ac, 220, 24, "ZT Yellow Pages: "), "TOPLEFT", pLbl, "BOTTOMLEFT", 0, -6)
    f.optListPrefixBox:SetText("ZT Yellow Pages: "); f.optListPrefixBox._onFocusLost = savePrefix
    f.optListPrefixBox:SetScript("OnEnterPressed", function(self) savePrefix(); call(self, "ClearFocus") end)
    f.optSavePrefixBtn = place(makeBtn(ac, 66, 24, "default", "Save", function() savePrefix(); call(f.optTestResultText, "SetText", "|cff22c55ePrefix saved.|r") end), "LEFT", f.optListPrefixBox, "RIGHT", 8, 0)

    f.optTestAuctionatorBtn = place(makeBtn(ac, 128, 24, "default", "Test Connector", function()
        NS.RefreshSettingsPanel(); local st = NS.GetAuctionatorStatus()
        call(f.optTestResultText, "SetText", st.enabled
            and ("|cff22c55eConnected: " .. (st.hasPricing and "Pricing OK" or "No Pricing API") .. ", " .. (st.hasShoppingList and "Lists OK" or "No List API") .. "|r")
            or (st.available and "|cff94a3b8Detected, currently disabled in Settings.|r" or "|cfff59e0bAuctionator API v1 not detected.|r"))
    end), "TOPLEFT", f.optListPrefixBox, "BOTTOMLEFT", 0, -14)
    f.optTestResultText = place(addText(ac, "GameFontHighlightSmall", "", "LEFT"), "LEFT", f.optTestAuctionatorBtn, "RIGHT", 10, 0, "RIGHT", ac, "RIGHT", -10, 0)

    local gc = place(NS.CreateElevatedCard(sp, 444, 174, "left"), "TOPLEFT", ac, "BOTTOMLEFT", 0, -12); f.settingsGeneralCard = gc
    place(addText(gc, "GameFontNormalSmall", "|cffffd100GENERAL & SYNC|r"), "TOPLEFT", gc, "TOPLEFT", 12, -10)
    local function syncShard(key) return function(nv) local sh = NS.GetActiveShard and NS.GetActiveShard(); if sh and type(sh.settings) == "table" then sh.settings[key] = nv end end end
    f.optEnableTooltips = place(makeBtn(gc, 206, 26, "pill", "Item/Spell Tooltips: ON", function() toggleOpt("enableTooltips", false) end), "TOPLEFT", gc, "TOPLEFT", 12, -36)
    f.optShowMinimap = place(makeBtn(gc, 206, 26, "pill", "Minimap Button: ON", function() toggleOpt("showMinimap", false, NS.ApplyMinimapVisibility) end), "LEFT", f.optEnableTooltips, "RIGHT", 8, 0)
    f.optAutoJoin = place(makeBtn(gc, 206, 26, "pill", "Auto-Join ZTYellowPages: ON", function() toggleOpt("autoJoinChannel", false, syncShard("autoJoinChannel")) end), "TOPLEFT", f.optEnableTooltips, "BOTTOMLEFT", 0, -10)
    f.optParseTrade = place(makeBtn(gc, 206, 26, "pill", "Passive Trade Parser: ON", function() toggleOpt("parseTradeChat", false, syncShard("parseTradeChat")) end), "LEFT", f.optAutoJoin, "RIGHT", 8, 0)
    f.optReplayTourBtn = place(makeBtn(gc, 206, 24, "default", "Replay Guided Tour", function()
        NS.ToggleSettingsPanel(false)
        if type(NS.StartTour) == "function" then NS.StartTour(1) end
    end), "TOPLEFT", f.optAutoJoin, "BOTTOMLEFT", 0, -10)
    place(addText(gc, "GameFontHighlightSmall", "|cff64748bAll preferences save automatically to ZTYellowPagesDB.settings.|r"), "BOTTOMLEFT", gc, "BOTTOMLEFT", 12, 10)
end

local function buildTipFeedBox(parent, cardH, listH, titleText, emptyMsg, rowCount, withDelete, onWheel, onScroll)
    local card = NS.CreateElevatedCard(parent, 444, cardH, nil)
    local hdr = place(addText(card, "GameFontNormalSmall", titleText), "TOPLEFT", card, "TOPLEFT", 10, -8)
    local box = place(makeBox(card, 432, listH, THEME.insetBg, THEME.insetBorder), "TOPLEFT", card, "TOPLEFT", 6, -26)
    box:EnableMouse(true); call(box, "EnableMouseWheel", true); box:SetScript("OnMouseWheel", onWheel)
    local empty = place(addText(box, "GameFontHighlightSmall", emptyMsg), "CENTER", box, "CENTER", 0, 0)
    local sb, rows = NS.CreateSleekScrollbar(box, onScroll), {}
    for s = 1, rowCount do
        local r = place(makeBox(box, 432, 26, (s % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder), "TOPLEFT", box, "TOPLEFT", 2, -(4 + (s - 1) * 28))
        local ra, rp, ro = r, "RIGHT", -6
        if withDelete then
            r.deleteBtn = place(makeBtn(r, 18, 18, "close", "X", function() if r._tipId and type(NS.DeleteLocalTip) == "function" then NS.DeleteLocalTip(r._tipId); NS.RefreshTipsPanel() end end), "RIGHT", r, "RIGHT", -4, 0)
            ra, rp, ro = r.deleteBtn, "LEFT", -6
        end
        r.rightText = place(addText(r, "GameFontHighlightSmall", "", "RIGHT"), "RIGHT", ra, rp, ro, 0); r.rightText:SetSize(110, 14)
        r.leftText = place(addText(r, "GameFontHighlightSmall", "", "LEFT", true), "LEFT", r, "LEFT", 6, 0, "RIGHT", r.rightText, "LEFT", -6, 0); r.leftText:SetHeight(14)
        r:Hide(); rows[s] = r
    end
    return card, hdr, box, empty, sb, rows
end

local function buildSummaryCard(parent, titleText)
    local c = place(NS.CreateElevatedCard(parent, 444, 86, "left"), "TOPLEFT", parent, "TOPLEFT", 12, -8)
    local h = place(addText(c, "GameFontNormalSmall", titleText), "TOPLEFT", c, "TOPLEFT", 12, -8)
    local l1 = place(addText(c, "GameFontHighlightSmall", "", "LEFT"), "TOPLEFT", h, "BOTTOMLEFT", 0, -6, "RIGHT", c, "RIGHT", -10, 0)
    local l2 = place(addText(c, "GameFontHighlightSmall", "", "LEFT"), "TOPLEFT", l1, "BOTTOMLEFT", 0, -5, "RIGHT", c, "RIGHT", -10, 0)
    local l3 = place(addText(c, "GameFontHighlightSmall", "", "LEFT"), "TOPLEFT", l2, "BOTTOMLEFT", 0, -5, "RIGHT", c, "RIGHT", -10, 0)
    return c, l1, l2, l3
end

local function buildTipsPanel(f, shardLabel)
    local tp, hdr, closeBtn = createOverlayShell(f.centerColumn, 468, 482, f.centerColumn, "TOPLEFT", 0, "|cffffd100My Tips & Creations|r", function() NS.ToggleTipsPanel(false) end)
    f.tipsPanel, f.tipsHeaderText, f.tipsCloseBtn = tp, hdr, closeBtn
    local isAdmin = (NS.IsLocalAdmin and NS.IsLocalAdmin()) == true
    if isAdmin then
        hdr:SetText("|cffffd100Tips|r")
        f.tipsTabMineBtn = place(makeBtn(tp, 76, 22, "pill", "My Tips", function() NS.SetTipsSubTab("mine") end), "LEFT", hdr, "RIGHT", 12, 0); f.tipsTabMineBtn:SetActive(true)
        f.tipsTabAdminBtn = place(makeBtn(tp, 152, 22, "pill", "Shard Economy (Admin)", function() NS.SetTipsSubTab("admin") end), "LEFT", f.tipsTabMineBtn, "RIGHT", 6, 0)
    end
    f.tipsMineView = place(makeBox(tp, 468, 440), "TOPLEFT", tp, "TOPLEFT", 0, -40)
    f.tipsMineSummaryCard, f.tipsMineEarningsText, f.tipsMineProfDirText, f.tipsMineKindText = buildSummaryCard(f.tipsMineView, "|cffffd100MY TIPS & EARNINGS (PRIVATE TO THIS CHARACTER)|r")
    f.tipsMineTopCard = place(NS.CreateElevatedCard(f.tipsMineView, 444, 112, "left"), "TOPLEFT", f.tipsMineSummaryCard, "BOTTOMLEFT", 0, -8)
    place(addText(f.tipsMineTopCard, "GameFontNormalSmall", "|cffffd100TOP RECIPES (CREATED & TIPS)|r"), "TOPLEFT", f.tipsMineTopCard, "TOPLEFT", 12, -8)
    f.tipsMineTopLines = {}
    for i = 1, 4 do f.tipsMineTopLines[i] = place(addText(f.tipsMineTopCard, "GameFontHighlightSmall", "", "LEFT", true), "TOPLEFT", f.tipsMineTopCard, "TOPLEFT", 12, -(26 + (i - 1) * 20), "RIGHT", f.tipsMineTopCard, "RIGHT", -10, 0) end
    f.tipsMineLedgerCard, f.tipsMineLedgerHeader, f.tipsMineListBox, f.tipsMineEmptyText, f.tipsMineScrollbar, f.tipsMineRows =
        buildTipFeedBox(f.tipsMineView, 210, 178, "|cffffd100RECENT TIP LEDGER|r", "|cff64748bNo tips recorded yet for this character.|r", TIPS_LEDGER_ROWS, true,
            function(_, d) NS.ScrollTipsLedger(d > 0 and -1 or 1) end, function(v) uiState.tipsScrollOffset = v; NS.RefreshTipsPanel() end)
    f.tipsMineLedgerCard:SetPoint("TOPLEFT", f.tipsMineTopCard, "BOTTOMLEFT", 0, -8)

    if isAdmin then
        f.tipsAdminView = place(makeBox(tp, 468, 440), "TOPLEFT", tp, "TOPLEFT", 0, -40); f.tipsAdminView:Hide()
        f.tipsAdminTotalsCard, f.tipsAdminTotalsText, f.tipsAdminProfDirText, f.tipsAdminKindText = buildSummaryCard(f.tipsAdminView, "|cffffd100SHARD TIP ECONOMY (" .. shardLabel .. ") - ADMIN ONLY|r")
        local function makeBoard(title)
            local c, ls = NS.CreateElevatedCard(f.tipsAdminView, 218, 134, "left"), {}
            place(addText(c, "GameFontNormalSmall", title), "TOPLEFT", c, "TOPLEFT", 10, -8)
            for i = 1, 5 do ls[i] = place(addText(c, "GameFontHighlightSmall", "", "LEFT", true), "TOPLEFT", c, "TOPLEFT", 10, -(26 + (i - 1) * 20), "RIGHT", c, "RIGHT", -6, 0) end
            return c, ls
        end
        f.tipsAdminCraftersCard, f.tipsAdminCrafterLines = makeBoard("|cffffd100TOP CRAFTERS|r"); f.tipsAdminCraftersCard:SetPoint("TOPLEFT", f.tipsAdminTotalsCard, "BOTTOMLEFT", 0, -8)
        f.tipsAdminRecipesCard, f.tipsAdminRecipeLines = makeBoard("|cffffd100TOP RECIPES & AVG TIP|r"); f.tipsAdminRecipesCard:SetPoint("LEFT", f.tipsAdminCraftersCard, "RIGHT", 8, 0)
        f.tipsAdminFeedCard, f.tipsAdminFeedHeader, f.tipsAdminListBox, f.tipsAdminEmptyText, f.tipsAdminScrollbar, f.tipsAdminRows =
            buildTipFeedBox(f.tipsAdminView, 188, 154, "|cffffd100RECENT SHARD TIP FEED|r", "|cff64748bNo shard tip telemetry received yet.|r", TIPS_ADMIN_ROWS, false,
                function(_, d) NS.ScrollAdminTipsFeed(d > 0 and -1 or 1) end, function(v) uiState.tipsAdminScrollOffset = v; NS.RefreshTipsPanel() end)
        f.tipsAdminFeedCard:SetPoint("TOPLEFT", f.tipsAdminCraftersCard, "BOTTOMLEFT", 0, -8)
    end
end

local function buildLinkerPanel(f)
    local lp, _, closeBtn = createOverlayShell(f.centerColumn, 468, 412, f.filterBar, "BOTTOMLEFT", -6,
        "|cffffd100Link Recipe|r |cff94a3b8(Shift-click link or type name)|r", function() NS.ToggleLinkerPanel(false) end)
    f.linkerPanel, f.linkerCloseBtn = lp, closeBtn
    local rLbl = place(addText(lp, "GameFontNormalSmall", "|cffcbd5e1Recipe Name or Shift-Click Link:|r"), "TOPLEFT", lp, "TOPLEFT", 12, -50)
    f.linkerRecipeBox = place(NS.CreateModernInput(lp, 444, 26, "Shift-click item/spell link or type recipe name..."), "TOPLEFT", rLbl, "BOTTOMLEFT", 0, -6)
    f.linkerRecipeBox._onFocusGained = function() uiState.linkerRecipeFocused = true end
    f.linkerRecipeBox._onFocusLost = function() uiState.linkerRecipeFocused = false end
    local pLbl = place(addText(lp, "GameFontNormalSmall", "|cffcbd5e1Profession (Alchemy, Blacksmithing, Enchanting, ...):|r"), "TOPLEFT", f.linkerRecipeBox, "BOTTOMLEFT", 0, -14)
    f.linkerProfBox = place(NS.CreateModernInput(lp, 240, 26, "Blacksmithing"), "TOPLEFT", pLbl, "BOTTOMLEFT", 0, -6); f.linkerProfBox:SetText("Blacksmithing")
    local mLbl = place(addText(lp, "GameFontNormalSmall", "|cffcbd5e1Crafting Materials (e.g. Arcanite Bar x12, Thorium Bar x80):|r"), "TOPLEFT", f.linkerProfBox, "BOTTOMLEFT", 0, -14)
    f.linkerMatsBox = place(NS.CreateModernInput(lp, 444, 26, "Arcanite Bar x12, Thorium Bar x80"), "TOPLEFT", mLbl, "BOTTOMLEFT", 0, -6)
    f.linkerAddBtn = place(makeBtn(lp, 138, 28, "primary", "Add & Publish", function()
        local ok, res = NS.LinkRecipe(f.linkerRecipeBox:GetText() or "", f.linkerProfBox:GetText() or "", f.linkerMatsBox:GetText() or "")
        if ok then f.linkerRecipeBox:SetText(""); f.linkerMatsBox:SetText(""); printMsg("Linked and published recipe: " .. tostring(res.name)); NS.ToggleLinkerPanel(false); NS.SelectRecipe(res.name)
        else printMsg(res or "Failed to link recipe.") end
    end), "TOPLEFT", f.linkerMatsBox, "BOTTOMLEFT", 0, -18)
    f.linkerScanBtn = place(makeBtn(lp, 120, 28, "default", "Scan Open", function()
        printMsg("Scanned open profession (" .. tostring(NS.ScanOpenProfession(false)) .. " delta packet(s) queued)."); NS.ToggleLinkerPanel(false)
    end), "LEFT", f.linkerAddBtn, "RIGHT", 10, 0)
end

local function buildAdminPanel(f, shardLabel)
    if not (NS.IsLocalAdmin and NS.IsLocalAdmin()) then return end
    f.adminToggleBtn = place(makeBtn(f.filterBar, 96, 24, "default", "|cffffd100Admin|r", function() NS.ToggleAdminPanel() end), "LEFT", f.linkerToggleBtn, "RIGHT", 6, 0)
    local ap, _, closeBtn = createOverlayShell(f.centerColumn, 468, 412, f.filterBar, "BOTTOMLEFT", -6,
        "|cffffd100Admin Hub|r |cff94a3b8(" .. shardLabel .. ")|r", function() NS.ToggleAdminPanel(false) end)
    f.adminPanel, f.adminCloseBtn = ap, closeBtn

    local mLbl = place(addText(ap, "GameFontNormalSmall", "|cffcbd5e1Main Spotlight (Slot 1-3 | Player | Profession | Top Recipes):|r"), "TOPLEFT", ap, "TOPLEFT", 12, -46)
    f.adminMainSlotBox = place(NS.CreateModernInput(ap, 34, 22, "1"), "TOPLEFT", mLbl, "BOTTOMLEFT", 0, -4); f.adminMainSlotBox:SetText("1")
    f.adminMainPlayerBox = place(NS.CreateModernInput(ap, 120, 22, "Player-Realm"), "LEFT", f.adminMainSlotBox, "RIGHT", 6, 0)
    f.adminMainProfBox = place(NS.CreateModernInput(ap, 108, 22, "Profession"), "LEFT", f.adminMainPlayerBox, "RIGHT", 6, 0)
    f.adminMainTopBox = place(NS.CreateModernInput(ap, 164, 22, "Top Recipes"), "LEFT", f.adminMainProfBox, "RIGHT", 6, 0)
    f.adminMainNoteBox = place(NS.CreateModernInput(ap, 316, 22, "Spotlight note (optional)"), "TOPLEFT", f.adminMainSlotBox, "BOTTOMLEFT", 0, -5)
    f.adminMainSaveBtn = place(makeBtn(ap, 122, 22, "default", "Set Main Slot", function()
        local slot, pl = tonumber(f.adminMainSlotBox:GetText()) or 1, trim(f.adminMainPlayerBox:GetText() or "")
        local ok, err = NS.SetMainSpotlight(slot, pl ~= "" and { player = pl, profession = f.adminMainProfBox:GetText() or "", topRecipes = f.adminMainTopBox:GetText() or "", note = f.adminMainNoteBox:GetText() or "", expires = 0 } or nil)
        printMsg(ok and ("Updated Main Spotlight #" .. slot .. ".") or (err or "Failed to set Main Spotlight.")); if ok then NS.RefreshRightColumn() end
    end), "LEFT", f.adminMainNoteBox, "RIGHT", 6, 0)

    local pLbl = place(addText(ap, "GameFontNormalSmall", "|cffcbd5e1Per-Profession Spotlight (Profession | Player | Note):|r"), "TOPLEFT", f.adminMainNoteBox, "BOTTOMLEFT", 0, -10)
    f.adminProfNameBox = place(NS.CreateModernInput(ap, 114, 22, "Blacksmithing"), "TOPLEFT", pLbl, "BOTTOMLEFT", 0, -4); f.adminProfNameBox:SetText("Blacksmithing")
    f.adminProfPlayerBox = place(NS.CreateModernInput(ap, 124, 22, "Player-Realm"), "LEFT", f.adminProfNameBox, "RIGHT", 6, 0)
    f.adminProfNoteBox = place(NS.CreateModernInput(ap, 194, 22, "Note"), "LEFT", f.adminProfPlayerBox, "RIGHT", 6, 0)
    f.adminProfSaveBtn = place(makeBtn(ap, 148, 22, "default", "Set Prof Spotlight", function()
        local prof, pl = trim(f.adminProfNameBox:GetText() or ""), trim(f.adminProfPlayerBox:GetText() or "")
        local ok, err = NS.SetProfessionSpotlight(prof, pl ~= "" and { player = pl, note = f.adminProfNoteBox:GetText() or "", expires = 0 } or nil)
        printMsg(ok and ("Updated " .. prof .. " Spotlight.") or (err or "Failed to set Profession Spotlight.")); if ok then NS.RefreshLeftColumn() end
    end), "TOPLEFT", f.adminProfNameBox, "BOTTOMLEFT", 0, -5)

    local nLbl = place(addText(ap, "GameFontNormalSmall", "|cffcbd5e1New Recipes Spotlight (comma-separated recipe names):|r"), "TOPLEFT", f.adminProfSaveBtn, "BOTTOMLEFT", 0, -10)
    f.adminNewRecipesBox = place(NS.CreateModernInput(ap, 316, 22, "Lionheart Helm, Flask of the Titans"), "TOPLEFT", nLbl, "BOTTOMLEFT", 0, -4)
    f.adminNewRecipesSaveBtn = place(makeBtn(ap, 122, 22, "default", "Set New Recipes", function()
        local list = {}; for part in (f.adminNewRecipesBox:GetText() or ""):gmatch("[^,;]+") do local s = trim(part); if s ~= "" then list[#list + 1] = s end end
        local ok, err = NS.SetNewRecipesSpotlight(list)
        printMsg(ok and ("Updated New Recipes Spotlight (" .. #list .. " item(s)).") or (err or "Failed to update New Recipes Spotlight.")); if ok then NS.RefreshRightColumn() end
    end), "LEFT", f.adminNewRecipesBox, "RIGHT", 6, 0)

    local sLbl = place(addText(ap, "GameFontNormalSmall", "|cffcbd5e1Signed Spotlight Blob (NIST PQC):|r"), "TOPLEFT", f.adminNewRecipesBox, "BOTTOMLEFT", 0, -12)
    f.adminPqcStatusText = place(addText(ap, "GameFontHighlightSmall", "|cff64748bNo active PQC Spotlight|r"), "RIGHT", ap, "RIGHT", -12, 0, "TOP", sLbl, "TOP", 0, 0)
    f.adminSignedBlobBox = place(NS.CreateModernInput(ap, 316, 24, "<ver>|<expires>|<lmsSigB64>|<entries>"), "TOPLEFT", sLbl, "BOTTOMLEFT", 0, -4)
    call(f.adminSignedBlobBox, "SetMaxLetters", 0)
    f.adminSignedApplyBtn = place(makeBtn(ap, 122, 24, "primary", "Verify & Broadcast", function()
        local ok, vOrE, pkts = NS.ApplySignedSpotlightBlob(trim(f.adminSignedBlobBox:GetText() or ""), true)
        if ok then f.adminSignedBlobBox:SetText(""); printMsg("Verified NIST PQC Spotlight v" .. tostring(vOrE) .. " (" .. tostring(pkts or 0) .. " SPOTSC packet(s) queued)."); NS.RefreshDirectory()
        else printMsg("Signed Spotlight rejected: " .. tostring(vOrE or "invalid_signature") .. ".") end
    end), "LEFT", f.adminSignedBlobBox, "RIGHT", 6, 0)

    f.adminBroadcastBtn = place(makeBtn(ap, 166, 28, "primary", "Save & Broadcast", function()
        local ok, ver, pkts = NS.BroadcastAllSpotlights()
        printMsg(ok and ("Broadcasted spotlights v" .. tostring(ver) .. " (" .. tostring(pkts) .. " packet(s)).") or (ver or "Failed to broadcast spotlights.")); if ok then NS.RefreshDirectory() end
    end), "BOTTOMLEFT", ap, "BOTTOMLEFT", 12, 14)
    f.adminSnapshotBtn = place(makeBtn(ap, 150, 28, "default", "Build Snapshot", function()
        local p, err = NS.BuildShardSnapshotPayload()
        printMsg(p and ("Built signed snapshot v" .. tostring(p.version) .. " [" .. tostring(p.checksum) .. "] for " .. tostring(p.shard) .. ".") or (err or "Failed to build snapshot."))
    end), "LEFT", f.adminBroadcastBtn, "RIGHT", 10, 0)
    f.adminSpotPasteBtn = place(makeBtn(ap, 118, 28, "default", "Paste PQC Blob", function() NS.OpenSpotPasteModal() end), "LEFT", f.adminSnapshotBtn, "RIGHT", 10, 0)
end

local function buildSpotPasteModal(f)
    local m = makeBox(UIParent, 560, 260, THEME.windowBg, THEME.goldBorder, "Frame", "ZTYellowPagesSpotPasteModal")
    m:SetPoint("CENTER", UIParent, "CENTER", 0, 20); call(m, "SetFrameStrata", "DIALOG"); call(m, "SetFrameLevel", 80)
    m:SetMovable(true); m:EnableMouse(true); m:SetClampedToScreen(true); m:RegisterForDrag("LeftButton")
    m:SetScript("OnDragStart", m.StartMoving); m:SetScript("OnDragStop", m.StopMovingOrSizing)

    local hdr = place(makeBox(m, nil, 32, THEME.headerBg, THEME.headerBorder), "TOPLEFT", m, "TOPLEFT", 1, -1, "TOPRIGHT", m, "TOPRIGHT", -1, -1)
    local acc = createColorBar(hdr, "OVERLAY", THEME.goldBar)
    if acc then acc:SetHeight(2); place(acc, "TOPLEFT", hdr, "TOPLEFT", 0, 0, "TOPRIGHT", hdr, "TOPRIGHT", 0, 0) end
    place(addText(hdr, "GameFontNormal", "|cffffd100ZT Yellow Pages|r |cffcbd5e1- Paste Signed Spotlight Blob (NIST SP 800-208 PQC)|r"), "LEFT", hdr, "LEFT", 12, 0)
    local closeBtn = place(makeBtn(hdr, 24, 22, "close", "X", function() m:Hide() end), "RIGHT", hdr, "RIGHT", -6, 0)
    local hint = place(addText(m, "GameFontHighlightSmall", "|cff94a3b8Press Ctrl+V to paste the full <ver>|<expires>|<sigB64>|<entries> blob (supports 10,000+ chars):|r"), "TOPLEFT", hdr, "BOTTOMLEFT", 12, -8)

    local wrap = place(makeBox(m, nil, 144, THEME.searchBg, THEME.insetBorder), "TOPLEFT", hint, "BOTTOMLEFT", 0, -6, "TOPRIGHT", m, "TOPRIGHT", -12, -54)
    local pb = place(CreateFrame("EditBox", nil, wrap), "TOPLEFT", wrap, "TOPLEFT", 6, -6, "BOTTOMRIGHT", wrap, "BOTTOMRIGHT", -6, 6)
    call(pb, "SetFontObject", "ChatFontNormal"); pb:SetAutoFocus(false); call(pb, "SetMultiLine", true); call(pb, "SetMaxLetters", 0); pb:SetText("")

    local st = place(addText(m, "GameFontHighlightSmall", "|cff94a3b80 chars ready (Ctrl+V to paste)|r", "LEFT"), "BOTTOMLEFT", m, "BOTTOMLEFT", 12, 16, "RIGHT", m, "RIGHT", -240, 0)
    pb:SetScript("OnTextChanged", function(self) st:SetText(string.format("|cff94a3b8%d chars ready (Ctrl+V to paste)|r", #(self:GetText() or ""))) end)
    pb:SetScript("OnEscapePressed", function() m:Hide() end)

    local applyBtn = place(makeBtn(m, 146, 26, "primary", "Verify & Broadcast", function()
        local cleaned = trim((pb:GetText() or ""):gsub("[\r\n]+", ""))
        if cleaned == "" then st:SetText("|cfff87171Paste a signed Spotlight blob first.|r"); return end
        local ok, vOrE, pkts = NS.ApplySignedSpotlightBlob(cleaned, true, nil, m._pubKeyHexOverride)
        if ok then
            pb:SetText(""); st:SetText("|cff22c55eVerified v" .. tostring(vOrE) .. " (" .. tostring(pkts or 0) .. " SPOTSC pkts queued)|r")
            printMsg("Verified NIST PQC Spotlight v" .. tostring(vOrE) .. " (" .. tostring(pkts or 0) .. " SPOTSC packet(s) queued).")
            if NS.MainFrame and NS.MainFrame:IsShown() then NS.RefreshDirectory() end
        else st:SetText("|cfff87171Rejected: " .. tostring(vOrE or "invalid_signature") .. "|r"); printMsg("Signed Spotlight rejected: " .. tostring(vOrE or "invalid_signature") .. ".") end
    end), "BOTTOMRIGHT", m, "BOTTOMRIGHT", -12, 12)
    local clearBtn = place(makeBtn(m, 68, 26, "default", "Clear", function() pb:SetText(""); st:SetText("|cff94a3b80 chars ready (Ctrl+V to paste)|r"); call(pb, "SetFocus") end), "RIGHT", applyBtn, "LEFT", -8, 0)

    m:Hide()
    f.spotPasteModal, f.spotPasteBox, f.spotPasteStatus = m, pb, st
    f.spotPasteApplyBtn, f.spotPasteClearBtn, f.spotPasteCloseBtn = applyBtn, clearBtn, closeBtn
end

local function buildServiceLinkerPanel(f)
    local slp, _, closeBtn = createOverlayShell(f.centerColumn, 468, 482, f.centerColumn, "TOPLEFT", 0,
        "|cffffd100List My Service|r |cff94a3b8(Synced to Shard & Saved per Character)|r", function() NS.ToggleServiceLinkerPanel(false) end)
    f.serviceLinkerPanel, f.serviceLinkerCloseBtn = slp, closeBtn

    local function stepCategory(delta)
        local cats = NS.SERVICE_CATEGORIES or { "Dungeons & Raids" }
        local curIdx = 1
        for i = 1, #cats do if cats[i] == uiState.serviceFormCategory then curIdx = i; break end end
        local nextIdx = ((curIdx - 1 + delta) % #cats) + 1
        NS.SetServiceFormCategory(cats[nextIdx])
    end

    local cLbl = place(addText(slp, "GameFontNormalSmall", "|cffcbd5e1Category:|r"), "TOPLEFT", slp, "TOPLEFT", 12, -48)
    f.serviceCatPrevBtn = place(makeBtn(slp, 24, 22, "default", "<", function() stepCategory(-1) end), "LEFT", cLbl, "RIGHT", 10, 0)
    f.serviceCatSelectBtn = place(makeBtn(slp, 190, 22, "pill", "|cffffd100Dungeons & Raids|r", function() stepCategory(1) end), "LEFT", f.serviceCatPrevBtn, "RIGHT", 4, 0)
    f.serviceCatNextBtn = place(makeBtn(slp, 24, 22, "default", ">", function() stepCategory(1) end), "LEFT", f.serviceCatSelectBtn, "RIGHT", 4, 0)

    place(addText(slp, "GameFontNormalSmall", "|cff94a3b81-Click Presets:|r"), "TOPLEFT", slp, "TOPLEFT", 12, -74)
    f.servicePresetBtns = {}
    for i = 1, 6 do
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        local pb = place(makeBtn(slp, 144, 20, "default", "", function(self)
            if self._presetTitle then
                f.serviceTitleBox:SetText(self._presetTitle)
                local opts = type(NS.GetServiceCategoryOptions) == "function" and NS.GetServiceCategoryOptions(uiState.serviceFormCategory) or { optionKind = "role" }
                if opts.optionKind == "role" and type(NS.InferServiceRoleFromTitle) == "function" then
                    NS.SetServiceFormRole(NS.InferServiceRoleFromTitle(self._presetTitle))
                elseif opts.optionKind == "tag" and type(NS.InferServiceTagFromTitle) == "function" then
                    NS.SetServiceFormTag(NS.InferServiceTagFromTitle(uiState.serviceFormCategory, self._presetTitle))
                end
            end
        end), "TOPLEFT", slp, "TOPLEFT", 12 + col * 150, -(90 + row * 24))
        f.servicePresetBtns[i] = pb
    end

    f.serviceOptionLabel = place(addText(slp, "GameFontNormalSmall", "|cffcbd5e1Role:|r"), "TOPLEFT", slp, "TOPLEFT", 12, -144)
    f.serviceOptionBtns = {}
    f.serviceRoleOptionBtns = {}
    local prevO = f.serviceOptionLabel
    for i = 1, 4 do
        local ob = place(makeBtn(slp, 82, 20, "pill", "", function(self)
            local opts = type(NS.GetServiceCategoryOptions) == "function" and NS.GetServiceCategoryOptions(uiState.serviceFormCategory) or { optionKind = "role" }
            if opts.optionKind == "role" then
                NS.SetServiceFormRole(self._optionValue or "All")
            else
                NS.SetServiceFormTag(self._optionValue or "All")
            end
        end), "LEFT", prevO, "RIGHT", i == 1 and 10 or 6, 0)
        f.serviceOptionBtns[i] = ob
        prevO = ob
    end

    local tLbl = place(addText(slp, "GameFontNormalSmall", "|cffcbd5e1Service Title:|r"), "TOPLEFT", slp, "TOPLEFT", 12, -172)
    f.serviceTitleBox = place(NS.CreateModernInput(slp, 444, 24, "e.g. Tank for Hire, DM North Library/Tribute"), "TOPLEFT", tLbl, "BOTTOMLEFT", 0, -4)

    local feeLbl = place(addText(slp, "GameFontNormalSmall", "|cffcbd5e1Fee / Price:|r"), "TOPLEFT", f.serviceTitleBox, "BOTTOMLEFT", 0, -8)
    f.serviceFeeBox = place(NS.CreateModernInput(slp, 156, 24, "e.g. 15g, Tip, Free"), "TOPLEFT", feeLbl, "BOTTOMLEFT", 0, -4)
    local noteLbl = place(addText(slp, "GameFontNormalSmall", "|cffcbd5e1Note (optional):|r"), "LEFT", feeLbl, "RIGHT", 96, 0)
    f.serviceNoteBox = place(NS.CreateModernInput(slp, 280, 24, "e.g. Full T2 Prot, fast Strat Live / Scholo"), "LEFT", f.serviceFeeBox, "RIGHT", 8, 0)

    f.servicePublishBtn = place(makeBtn(slp, 138, 26, "primary", "Add & Publish", function()
        local opts = type(NS.GetServiceCategoryOptions) == "function" and NS.GetServiceCategoryOptions(uiState.serviceFormCategory) or { optionKind = "role" }
        local rawTitle = f.serviceTitleBox:GetText() or ""
        local rawNote = f.serviceNoteBox:GetText() or ""
        local roleToSend = (opts.optionKind == "role") and uiState.serviceFormRole or "All"
        if opts.optionKind == "tag" and type(uiState.serviceFormTag) == "string" and uiState.serviceFormTag ~= "" and uiState.serviceFormTag ~= "All" then
            local tagLower = uiState.serviceFormTag:lower()
            if not rawTitle:lower():find(tagLower, 1, true) and not rawNote:lower():find(tagLower, 1, true) then
                rawNote = trim(rawNote) ~= "" and ("[" .. uiState.serviceFormTag .. "] " .. trim(rawNote)) or ("[" .. uiState.serviceFormTag .. "]")
            end
        end
        local ok, res, meta = NS.AddMyService(uiState.serviceFormCategory, rawTitle, roleToSend, f.serviceFeeBox:GetText() or "", rawNote)
        if ok then
            f.serviceTitleBox:SetText(""); f.serviceFeeBox:SetText(""); f.serviceNoteBox:SetText("")
            call(f.serviceFormStatusText, "SetText", "|cff22c55ePublished: " .. tostring(res.title) .. "|r")
            printMsg("Published service: [" .. tostring(res.category) .. "] " .. tostring(res.title))
            NS.RefreshServiceLinkerPanel(); NS.RefreshDirectory()
        elseif res == "limit_reached" then
            local lim = (type(meta) == "table" and tonumber(meta.limit)) or (NS.DEFAULT_MAX_SERVICE_LISTINGS or 1)
            call(f.serviceFormStatusText, "SetText", "|cfff59e0bLimit: " .. tostring(lim) .. " free listing. Remove current or click 'Unlock 1+ Slots'.|r")
            NS.RefreshServiceLinkerPanel()
        else
            call(f.serviceFormStatusText, "SetText", "|cfff87171" .. tostring(res or "Failed to publish.") .. "|r")
        end
    end), "TOPLEFT", f.serviceFeeBox, "BOTTOMLEFT", 0, -10)
    f.serviceFormStatusText = place(addText(slp, "GameFontHighlightSmall", "", "LEFT", true), "LEFT", f.servicePublishBtn, "RIGHT", 10, 0, "RIGHT", slp, "RIGHT", -12, 0)

    addDivider(slp, -304, 10)
    f.myServicesHeader = place(addText(slp, "GameFontNormalSmall", "|cffffd100MY ACTIVE SERVICES|r |cff94a3b8(0)|r"), "TOPLEFT", slp, "TOPLEFT", 12, -312)
    f.serviceSlotStatusText = place(addText(slp, "GameFontHighlightSmall", "|cff94a3b8Slots: 0 / 1 (Free)|r", "LEFT", true), "LEFT", f.myServicesHeader, "RIGHT", 8, 0)
    f.serviceUnlockBtn = place(makeBtn(slp, 106, 18, "pill", "|cffffd100Unlock 1+ Slots|r", function()
        if type(NS.PrefillAdminContactWhisper) == "function" then NS.PrefillAdminContactWhisper() end
    end), "TOPRIGHT", slp, "TOPRIGHT", -12, -309)
    f.myServicesBox = place(makeBox(slp, 444, 142, THEME.insetBg, THEME.insetBorder), "TOPLEFT", slp, "TOPLEFT", 12, -330)
    f.myServicesEmptyText = place(addText(f.myServicesBox, "GameFontHighlightSmall", "|cff64748bNo services listed on this character yet.|r"), "CENTER", f.myServicesBox, "CENTER", 0, 0)
    f.myServicesRows = {}
    for s = 1, 5 do
        local r = place(makeBox(f.myServicesBox, 438, 26, (s % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder), "TOPLEFT", f.myServicesBox, "TOPLEFT", 3, -(4 + (s - 1) * 27))
        r.removeBtn = place(makeBtn(r, 56, 18, "close", "Remove", function()
            if r._serviceId and type(NS.RemoveMyService) == "function" then
                NS.RemoveMyService(r._serviceId)
                NS.RefreshServiceLinkerPanel(); NS.RefreshDirectory()
            end
        end), "RIGHT", r, "RIGHT", -4, 0)
        r.leftText = place(addText(r, "GameFontHighlightSmall", "", "LEFT", true), "LEFT", r, "LEFT", 6, 0, "RIGHT", r.removeBtn, "LEFT", -6, 0); r.leftText:SetHeight(14)
        r:Hide(); f.myServicesRows[s] = r
    end
end

local function buildMyProgressPanel(f)
    local mp, titleText = createOverlayShell(f.centerColumn, 468, 482, f.centerColumn, "TOPLEFT", 0,
        "|cffffd100My Profession Progress|r", function() NS.ToggleMyProgressPanel(false) end)
    f.myProgressPanel, f.myProgressTitle = mp, titleText

    f.myProgressOpenProfBtn = place(makeBtn(mp, 74, 22, "pill", "Open Prof", function(self)
        if self._skillLineID and type(C_TradeSkillUI) == "table" and type(C_TradeSkillUI.OpenTradeSkill) == "function" then
            pcall(C_TradeSkillUI.OpenTradeSkill, self._skillLineID)
        end
    end), "TOPRIGHT", mp, "TOPRIGHT", -74, -10)

    f.myProgressTabs = {}
    for i = 1, 4 do
        local tb = makeBtn(mp, 108, 20, "pill", "", function(self)
            if self._profName then
                uiState.myProgressProf = self._profName
                uiState.myProgressQuality = nil
                uiState.myProgressScrollOffset = 0
                NS.RefreshMyProgressPanel()
            end
        end)
        tb:Hide()
        f.myProgressTabs[i] = tb
    end

    -- Interactive 5-tier stacked bar (click any segment to filter missing/learned recipes by rarity)
    f.myProgressBarTrack = place(makeBox(mp, 448, 22, THEME.searchBg, THEME.insetBorder), "TOPLEFT", mp, "TOPLEFT", 10, -65)
    f.myProgressBarSegs = {}
    local tiers = NS._CHAR_PROGRESS_TIERS or {}
    for i = 1, 5 do
        local td = tiers[i] or { bright = { 1, 1, 1, 1 }, shadow = { 1, 1, 1, 0.16 }, border = { 1, 1, 1, 0.35 } }
        local seg = makeBox(f.myProgressBarTrack, 84, 18, td.shadow, td.border, "Button")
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
        call(seg.solidLabel, "SetJustifyH", "CENTER"); call(seg.solidLabel, "SetWordWrap", false); call(seg.solidLabel, "SetMaxLines", 1); call(seg.solidLabel, "SetShadowOffset", 0, 0)
        seg.fillClip:Hide()
        seg:SetScript("OnClick", function(self)
            if not self._tierData then return end
            local q = self._tierData.quality
            if uiState.myProgressQuality == q then uiState.myProgressQuality = nil else uiState.myProgressQuality = q end
            uiState.myProgressScrollOffset = 0
            NS.RefreshMyProgressPanel()
        end)
        seg:SetScript("OnEnter", function(self)
            if self._tierData and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
                local t = self._tierData
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(string.format("|cff%s%s - %s|r", t.hex or "ffffff", tostring(self._profName or ""), tostring(t.key or "")))
                GameTooltip:AddLine(string.format("Learned: %d / %d (%.0f%%)  |  Missing: %d", t.learned, t.total, t.pct or 0, t.missing), 0.90, 0.94, 0.98)
                GameTooltip:AddLine("Click to filter list by " .. tostring(t.key or "rarity"), 0.45, 0.85, 0.60)
                GameTooltip:Show()
            end
        end)
        seg:SetScript("OnLeave", U.hideTooltip)
        seg:Hide()
        f.myProgressBarSegs[i] = seg
    end

    -- Filter bar: Missing / Learned / All + Source cycle + Search
    f.myProgressMissingBtn = place(makeBtn(mp, 82, 20, "pill", "Missing (0)", function()
        uiState.myProgressMode = "missing"; uiState.myProgressScrollOffset = 0; NS.RefreshMyProgressPanel()
    end), "TOPLEFT", mp, "TOPLEFT", 10, -93)
    f.myProgressLearnedBtn = place(makeBtn(mp, 82, 20, "pill", "Learned (0)", function()
        uiState.myProgressMode = "learned"; uiState.myProgressScrollOffset = 0; NS.RefreshMyProgressPanel()
    end), "LEFT", f.myProgressMissingBtn, "RIGHT", 4, 0)
    f.myProgressAllBtn = place(makeBtn(mp, 62, 20, "pill", "All (0)", function()
        uiState.myProgressMode = "all"; uiState.myProgressScrollOffset = 0; NS.RefreshMyProgressPanel()
    end), "LEFT", f.myProgressLearnedBtn, "RIGHT", 4, 0)
    f.myProgressSourceBtn = place(makeBtn(mp, 102, 20, "pill", "Source: All", function()
        local cur, nextIdx = uiState.myProgressSource or "all", 1
        for i = 1, #MY_PROGRESS_SOURCES do if MY_PROGRESS_SOURCES[i].key == cur then nextIdx = (i % #MY_PROGRESS_SOURCES) + 1; break end end
        uiState.myProgressSource = MY_PROGRESS_SOURCES[nextIdx].key
        uiState.myProgressScrollOffset = 0
        NS.RefreshMyProgressPanel()
    end), "LEFT", f.myProgressAllBtn, "RIGHT", 4, 0)
    f.myProgressSearchBox = place(NS.CreateModernInput(mp, 106, 20, "Search..."), "LEFT", f.myProgressSourceBtn, "RIGHT", 4, 0)
    f.myProgressSearchBox._onTextChanged = function() uiState.myProgressScrollOffset = 0; NS.RefreshMyProgressPanel() end

    -- Scrollable Recipe + How-to-Get List (8 visible rows x 42px)
    local sc = place(makeBox(mp, 448, 350, THEME.insetBg, THEME.insetBorder), "TOPLEFT", mp, "TOPLEFT", 10, -120)
    call(sc, "EnableMouseWheel", true)
    sc:SetScript("OnMouseWheel", function(_, d) NS.ScrollMyProgress(-(d or 0) * 2) end)
    f.myProgressScroll = sc
    f.myProgressScrollbar = NS.CreateSleekScrollbar(sc, function(off) uiState.myProgressScrollOffset = off; NS.RefreshMyProgressPanel() end)
    f.myProgressEmptyText = place(addText(sc, "GameFontHighlightSmall", "", "CENTER"), "CENTER", sc, "CENTER", 0, 0)
    f.myProgressEmptyText:Hide()

    f.myProgressRows = {}
    for s = 1, MY_PROGRESS_ROWS do
        local row = place(makeBox(sc, 434, 40, (s % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder, "Button"), "TOPLEFT", sc, "TOPLEFT", 4, -(4 + (s - 1) * 43))
        row._rowIndex = s
        row.rightText = place(addText(row, "GameFontHighlightSmall", "", "RIGHT", true), "TOPRIGHT", row, "TOPRIGHT", -6, -4); row.rightText:SetSize(134, 14)
        row.titleText = place(addText(row, "GameFontNormalSmall", "", "LEFT", true), "TOPLEFT", row, "TOPLEFT", 8, -4, "TOPRIGHT", row, "TOPRIGHT", -144, -4); row.titleText:SetHeight(14)
        row.sourceText = place(addText(row, "GameFontHighlightSmall", "", "LEFT", true), "BOTTOMLEFT", row, "BOTTOMLEFT", 8, 5, "BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 5); row.sourceText:SetHeight(14)
        row:SetScript("OnEnter", function(self)
            U.updateBackdropColors(self, THEME.rowHoverBg, THEME.cardBorder)
            local e = self._entry
            if e and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if e.recipeItemID and type(GameTooltip.SetItemByID) == "function" then
                    pcall(GameTooltip.SetItemByID, GameTooltip, e.recipeItemID)
                elseif e.itemID and e.itemID > 0 and type(GameTooltip.SetItemByID) == "function" then
                    pcall(GameTooltip.SetItemByID, GameTooltip, e.itemID)
                elseif e.spellID and e.spellID > 0 and type(GameTooltip.SetSpellByID) == "function" then
                    pcall(GameTooltip.SetSpellByID, GameTooltip, e.spellID)
                else
                    GameTooltip:AddLine("|cffffd100" .. tostring(e.name) .. "|r")
                end
                GameTooltip:AddLine(" ")
                local src = e.source or { text = "Profession Trainer" }
                GameTooltip:AddLine("How to Get: " .. tostring(src.text), 1.0, 0.85, 0.25)
                if e.specName then GameTooltip:AddLine("Specialization: " .. tostring(e.specName), 0.96, 0.62, 0.04) end
                if e.ahCopper and type(NS.FormatCopper) == "function" then
                    GameTooltip:AddLine("Recipe AH Price: " .. NS.FormatCopper(e.ahCopper), 0.49, 0.83, 0.99)
                end
                GameTooltip:AddLine("Click to view in directory  |  Shift-click to link in chat", 0.45, 0.85, 0.60)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function(self)
            U.updateBackdropColors(self, ((self._rowIndex or 1) % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder)
            U.hideTooltip()
        end)
        row:SetScript("OnClick", function(self)
            local e = self._entry; if not e then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and type(NS.InsertLinkIntoChat) == "function" then
                local lnk = nil
                if e.recipeItemID and type(NS.GetReagentHyperlink) == "function" then
                    lnk = NS.GetReagentHyperlink({ itemID = e.recipeItemID, name = (e.source and e.source.detail) or e.name })
                elseif type(NS.GetRecipeHyperlink) == "function" then
                    lnk = NS.GetRecipeHyperlink(e)
                end
                if lnk then NS.InsertLinkIntoChat(lnk) end
                return
            end
            NS.ToggleMyProgressPanel(false)
            NS.SelectProfession(e.profession)
            NS.SelectRecipe(e.name)
        end)
        row:Hide()
        f.myProgressRows[s] = row
    end
end

local function buildStockPanel(f)
    local sp, titleText, closeBtn = createOverlayShell(f.centerColumn, 468, 482, f.centerColumn, "TOPLEFT", 0,
        "|cffffd100My Crafter Stock|r", function() NS.ToggleStockPanel(false) end)
    f.stockPanel, f.stockTitleText, f.stockCloseBtn = sp, titleText, closeBtn

    f.stockMasterBtn = place(makeBtn(sp, 118, 22, "pill", "Share Stock: OFF", function()
        if type(NS.SetMyStockEnabled) == "function" then NS.SetMyStockEnabled(not NS.IsMyStockEnabled()) end
        NS.RefreshStockPanel(); NS.RefreshDirectory()
    end), "TOPRIGHT", sp, "TOPRIGHT", -74, -10)

    place(addText(sp, "GameFontHighlightSmall", "|cff94a3b8Opt-in per recipe. Advertised qty = min(Cap, Craftable + Premade). Auto-hides offline.|r", "LEFT", true),
        "TOPLEFT", sp, "TOPLEFT", 10, -44, "TOPRIGHT", sp, "TOPRIGHT", -10, -44)

    f.stockTabCraftableBtn = place(makeBtn(sp, 92, 20, "pill", "Craftable (0)", function()
        uiState.stockTab = "craftable"; uiState.stockScrollOffset = 0; NS.RefreshStockPanel()
    end), "TOPLEFT", sp, "TOPLEFT", 10, -64)
    f.stockTabActiveBtn = place(makeBtn(sp, 78, 20, "pill", "Active (0)", function()
        uiState.stockTab = "active"; uiState.stockScrollOffset = 0; NS.RefreshStockPanel()
    end), "LEFT", f.stockTabCraftableBtn, "RIGHT", 4, 0)
    f.stockTabAllBtn = place(makeBtn(sp, 64, 20, "pill", "All (0)", function()
        uiState.stockTab = "all"; uiState.stockScrollOffset = 0; NS.RefreshStockPanel()
    end), "LEFT", f.stockTabActiveBtn, "RIGHT", 4, 0)
    f.stockSearchBox = place(NS.CreateModernInput(sp, 204, 20, "Search my recipes..."), "LEFT", f.stockTabAllBtn, "RIGHT", 6, 0)
    f.stockSearchBox._onTextChanged = function() uiState.stockScrollOffset = 0; NS.RefreshStockPanel() end

    local sc = place(makeBox(sp, 448, 378, THEME.insetBg, THEME.insetBorder), "TOPLEFT", sp, "TOPLEFT", 10, -92)
    call(sc, "EnableMouseWheel", true)
    sc:SetScript("OnMouseWheel", function(_, d) NS.ScrollStock(-(d or 0) * 2) end)
    f.stockScroll = sc
    f.stockScrollbar = NS.CreateSleekScrollbar(sc, function(off) uiState.stockScrollOffset = off; NS.RefreshStockPanel() end)
    f.stockEmptyText = place(addText(sc, "GameFontHighlightSmall", "", "CENTER"), "CENTER", sc, "CENTER", 0, 0)
    f.stockEmptyText:Hide()

    f.stockRows = {}
    for s = 1, STOCK_VISIBLE_ROWS do
        local row = place(makeBox(sc, 434, 42, (s % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder), "TOPLEFT", sc, "TOPLEFT", 4, -(4 + (s - 1) * 46))
        row._rowIndex = s
        row.toggleBtn = place(makeBtn(row, 34, 20, "pill", "OFF", function()
            local e = row._entry; if not e then return end
            NS.SetMyStockItem(e.name, not e.enabled, nil, nil)
            NS.RefreshStockPanel(); NS.RefreshDirectory()
        end), "LEFT", row, "LEFT", 6, 0)

        row.ahBtn = place(makeBtn(row, 26, 20, "default", "|cff7dd3fcAH|r", function()
            local e = row._entry; if not e then return end
            local prStr = ""
            if type(NS.CalculateRecipePricing) == "function" then
                local pr = NS.CalculateRecipePricing(e)
                local cop = (pr and pr.craftCopper) or (pr and pr.totalMatsCopper) or 0
                if cop >= 10000 then prStr = tostring(math.floor((cop / 10000) + 0.5)) .. "g"
                elseif cop >= 100 then prStr = tostring(math.floor((cop / 100) + 0.5)) .. "s" end
            end
            if prStr ~= "" then
                NS.SetMyStockItem(e.name, true, nil, prStr)
                NS.RefreshStockPanel(); NS.RefreshDirectory()
            end
        end), "RIGHT", row, "RIGHT", -6, 0)

        row.priceBox = place(NS.CreateModernInput(row, 48, 20, "Ask"), "RIGHT", row.ahBtn, "LEFT", -4, 0)
        local function savePrice()
            if row.priceBox._syncing or not row._entry then return end
            NS.SetMyStockItem(row._entry.name, nil, nil, row.priceBox:GetText() or "")
            NS.RefreshStockPanel()
        end
        row.priceBox._onFocusLost = savePrice
        row.priceBox:SetScript("OnEnterPressed", function(self) savePrice(); call(self, "ClearFocus") end)

        row.incBtn = place(makeBtn(row, 18, 20, "default", "+", function()
            local e = row._entry; if not e then return end
            local nextCap = (e.cap > 0) and (e.cap + 1) or 1
            if e.liveTotal > 0 and nextCap > e.liveTotal then nextCap = e.liveTotal end
            NS.SetMyStockItem(e.name, true, nextCap, nil)
            NS.RefreshStockPanel(); NS.RefreshDirectory()
        end), "RIGHT", row.priceBox, "LEFT", -6, 0)

        row.capBtn = place(makeBtn(row, 52, 20, "pill", "Max(0)", function()
            local e = row._entry; if not e then return end
            local nextCap = (e.cap == 0) and math.max(1, math.min(3, e.liveTotal > 0 and e.liveTotal or 1)) or 0
            NS.SetMyStockItem(e.name, nil, nextCap, nil)
            NS.RefreshStockPanel(); NS.RefreshDirectory()
        end), "RIGHT", row.incBtn, "LEFT", -3, 0)

        row.decBtn = place(makeBtn(row, 18, 20, "default", "-", function()
            local e = row._entry; if not e then return end
            local base = (e.cap > 0) and e.cap or (e.liveTotal > 0 and e.liveTotal or 1)
            NS.SetMyStockItem(e.name, true, math.max(1, base - 1), nil)
            NS.RefreshStockPanel(); NS.RefreshDirectory()
        end), "RIGHT", row.capBtn, "LEFT", -3, 0)

        row.titleText = place(addText(row, "GameFontNormalSmall", "", "LEFT", true), "TOPLEFT", row, "TOPLEFT", 46, -5, "RIGHT", row.decBtn, "LEFT", -6, 0); row.titleText:SetHeight(14)
        row.subText = place(addText(row, "GameFontHighlightSmall", "", "LEFT", true), "BOTTOMLEFT", row, "BOTTOMLEFT", 46, 5, "RIGHT", row.decBtn, "LEFT", -6, 0); row.subText:SetHeight(13)
        row:Hide()
        f.stockRows[s] = row
    end
end

local TOUR_HIGHLIGHT_BG = { 0.96, 0.77, 0.24, 0.12 }
local TOUR_HIGHLIGHT_BORDER = { 0.96, 0.77, 0.24, 1.0 }
local TOUR_DOT_ACTIVE = { 0.96, 0.77, 0.24, 1.0 }
local TOUR_DOT_IDLE = { 0.24, 0.30, 0.42, 0.95 }

NS.TOUR_STEPS = {
    {
        id = "welcome",
        targetField = nil,
        anchor = "center",
        title = "Welcome to ZT Yellow Pages",
        body = "Find crafters, items in stock, missing recipes, and realm services without Trade chat spam. Everything syncs quietly in the background across your faction and realm.",
        tip = "Tip: Open your profession window once so your recipes scan automatically.",
    },
    {
        id = "search",
        targetField = "searchBarContainer",
        anchor = "below",
        title = "Search, Materials & In Stock Filter",
        body = "Search by recipe, crafter name, or crafting material. Use the scope dropdown to narrow results, or click Have Mats / In Stock to see what you can craft or buy right now (bags, bank & mailbox counted).",
        tip = "Tip: Type a player's name to see their 5-tier progress bar and profession link.",
    },
    {
        id = "myprofs",
        targetField = "myProfsContainer",
        anchor = "below",
        title = "Your Professions & Missing Recipes",
        body = "Your ranked crafting professions appear right in the top bar. Click any icon to open My Progress, check specialization completion %, and see exact WoW: Forever drops, vendors, quests & AH prices.",
        tip = "Tip: Hover an icon to see your rank & %, or Shift-click recipes to link in chat.",
    },
    {
        id = "stock",
        targetField = "stockBtn",
        anchor = "below_left",
        title = "Crafter Stock (My Stock)",
        body = "Click Stock to optionally advertise recipes you have mats or premades ready to sell. Set a master ON/OFF switch, per-recipe volume caps, and prices -- quantities auto-update as your bags change.",
        tip = "Tip: Stock defaults OFF and auto-hides the moment you log off.",
    },
    {
        id = "services",
        targetField = "modeSwitcherBar",
        anchor = "right",
        title = "Professions & Services Hub",
        body = "Switch between Professions and Services anytime to browse or post Dungeon & Raid runs, Portals, Summons, Water, Keys, Cooldowns, and Quests with role filters and 1-click presets.",
        tip = "Tip: Click + List My Service on the Services tab to publish your listing.",
    },
    {
        id = "crafters",
        targetField = "crafterSection",
        anchor = "above",
        title = "Materials, Costs & Smart Whispers",
        body = "Click any recipe to inspect reagents (with live bag + mailbox counts), Auctionator craft cost & profit, and online crafters. Click Whisper or Buy to send a pre-filled [via zt-yp] message.",
        tip = "Tip: Use Create Auctionator Shopping List to buy missing mats in one click.",
    },
    {
        id = "spotlights",
        targetField = "rightColumn",
        anchor = "left",
        title = "Sync & Featured Spotlights",
        body = "Click Sync anytime to refresh your recipes and stock. Spotlight cards showcase featured crafters and service providers, their live On-Hand stock counts, and quick Whisper & Prof Link buttons.",
        tip = "Tip: Replay this tour anytime via /yp tour or Settings -> Replay Guided Tour.",
    },
}

function NS.GetTourSteps() return NS.TOUR_STEPS end

function NS.IsTourCompleted()
    local s = type(NS.GetSettings) == "function" and NS.GetSettings() or nil
    return type(s) == "table" and s.tourCompleted == true
end

function NS.HideTourOverlay()
    uiState.tourOpen = false
    local f = NS.MainFrame
    if not f then return false end
    call(f.tourHighlight, "Hide")
    call(f.tourCard, "Hide")
    return true
end

function NS.CompleteTour(markDone)
    if markDone ~= false and type(NS.GetSettings) == "function" then
        NS.GetSettings().tourCompleted = true
    end
    NS.HideTourOverlay()
    return true
end

function NS.SkipTour() return NS.CompleteTour(true) end

local function renderTourStep()
    local f = NS.MainFrame
    if not (f and f.tourCard and f.tourHighlight) then return false end
    local steps = NS.TOUR_STEPS
    local total = #steps
    local idx = math.max(1, math.min(total, math.floor(tonumber(uiState.tourStep) or 1)))
    uiState.tourStep = idx
    local step = steps[idx]

    call(f.tourStepBadge, "SetText", string.format("|cfff5c43dSTEP %d OF %d|r", idx, total))
    call(f.tourTitleText, "SetText", "|cffffd100" .. step.title .. "|r")
    call(f.tourBodyText, "SetText", "|cffe2e8f0" .. step.body .. "|r")
    call(f.tourTipText, "SetText", "|cff7dd3fc" .. step.tip .. "|r")
    call(f.tourNextBtn, "SetText", idx >= total and "Get Started!" or "Next")
    U.setButtonEnabled(f.tourBackBtn, idx > 1)

    for i = 1, #(f.tourDots or {}) do
        local d = f.tourDots[i]
        if d then U.setTextureColor(d, i == idx and TOUR_DOT_ACTIVE or TOUR_DOT_IDLE) end
    end

    local target = step.targetField and f[step.targetField] or nil
    call(f.tourHighlight, "ClearAllPoints")
    if target then
        f.tourHighlight:SetPoint("TOPLEFT", target, "TOPLEFT", -3, 3)
        f.tourHighlight:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 3, -3)
        f.tourHighlight:Show()
    else
        f.tourHighlight:Hide()
    end

    call(f.tourCard, "ClearAllPoints")
    if target and step.anchor == "below" then
        f.tourCard:SetPoint("TOP", target, "BOTTOM", 0, -14)
    elseif target and step.anchor == "below_left" then
        f.tourCard:SetPoint("TOPRIGHT", target, "BOTTOMRIGHT", 0, -14)
    elseif target and step.anchor == "above" then
        f.tourCard:SetPoint("BOTTOM", target, "TOP", 0, 14)
    elseif target and step.anchor == "right" then
        f.tourCard:SetPoint("TOPLEFT", target, "TOPRIGHT", 14, 0)
    elseif target and step.anchor == "left" then
        f.tourCard:SetPoint("TOPRIGHT", target, "TOPLEFT", -14, -44)
    else
        f.tourCard:SetPoint("CENTER", f, "CENTER", 0, 10)
    end
    f.tourCard:Show()
    return true, idx, step
end

function NS.StartTour(stepIdx)
    local f = NS.BuildUI(false)
    if not f then return false end
    if not f:IsShown() then f:Show() end
    -- Close any open overlays and switch to Professions so every highlight target is visible
    uiState.settingsOpen, uiState.tipsOpen, uiState.stockOpen, uiState.myProgressOpen, uiState.linkerOpen, uiState.adminOpen, uiState.serviceLinkerOpen = false, false, false, false, false, false, false
    call(f.settingsPanel, "Hide"); call(f.tipsPanel, "Hide"); call(f.stockPanel, "Hide"); call(f.myProgressPanel, "Hide"); call(f.linkerPanel, "Hide"); call(f.adminPanel, "Hide"); call(f.serviceLinkerPanel, "Hide")
    if uiState.activeMode ~= "professions" and type(NS.SetActiveMode) == "function" then
        NS.SetActiveMode("professions")
    elseif type(NS.ApplyActiveModeLayout) == "function" then
        NS.ApplyActiveModeLayout()
    end
    uiState.tourOpen = true
    uiState.tourStep = math.max(1, math.min(#NS.TOUR_STEPS, math.floor(tonumber(stepIdx) or 1)))
    return renderTourStep()
end

function NS.NextTourStep()
    if not uiState.tourOpen then return NS.StartTour(1) end
    if (tonumber(uiState.tourStep) or 1) >= #NS.TOUR_STEPS then
        return NS.CompleteTour(true)
    end
    uiState.tourStep = (tonumber(uiState.tourStep) or 1) + 1
    return renderTourStep()
end

function NS.PrevTourStep()
    if not uiState.tourOpen then return false end
    uiState.tourStep = math.max(1, (tonumber(uiState.tourStep) or 1) - 1)
    return renderTourStep()
end

function NS.MaybeAutoStartTour()
    if NS.IsTourCompleted() or uiState.tourOpen then return false end
    if uiState.settingsOpen or uiState.tipsOpen or uiState.stockOpen or uiState.myProgressOpen or uiState.linkerOpen or uiState.adminOpen or uiState.serviceLinkerOpen then
        return false
    end
    if uiState.activeMode == "services" then return false end
    local f = NS.MainFrame
    if not (f and f.tourCard) then return false end
    uiState.tourOpen = true
    uiState.tourStep = 1
    return renderTourStep()
end

local function buildTourOverlay(f)
    local hl = makeBox(f, 100, 30, TOUR_HIGHLIGHT_BG, TOUR_HIGHLIGHT_BORDER, "Frame")
    call(hl, "SetFrameStrata", "DIALOG")
    call(hl, "SetFrameLevel", 20)
    call(hl, "EnableMouse", false)
    hl:Hide()
    f.tourHighlight = hl

    local card = NS.CreateElevatedCard(f, 344, 178, "top")
    call(card, "SetFrameStrata", "DIALOG")
    call(card, "SetFrameLevel", 30)
    card:EnableMouse(true)
    card:Hide()
    f.tourCard = card

    f.tourStepBadge = place(addText(card, "GameFontHighlightSmall", "|cfff5c43dSTEP 1 OF 7|r", "LEFT"), "TOPLEFT", card, "TOPLEFT", 14, -12)
    f.tourSkipBtn = place(makeBtn(card, 46, 20, "ghost", "|cff94a3b8Skip|r", function() NS.SkipTour() end), "TOPRIGHT", card, "TOPRIGHT", -10, -8)
    f.tourTitleText = place(addText(card, "GameFontNormal", "", "LEFT", true), "TOPLEFT", card, "TOPLEFT", 14, -30, "TOPRIGHT", card, "TOPRIGHT", -14, -30)
    addDivider(card, -48, 12)

    f.tourBodyText = place(addText(card, "GameFontHighlightSmall", "", "LEFT", false), "TOPLEFT", card, "TOPLEFT", 14, -56, "TOPRIGHT", card, "TOPRIGHT", -14, -56)
    call(f.tourBodyText, "SetWordWrap", true)
    call(f.tourBodyText, "SetMaxLines", 4)

    f.tourTipText = place(addText(card, "GameFontHighlightSmall", "", "LEFT", false), "BOTTOMLEFT", card, "BOTTOMLEFT", 14, 42, "BOTTOMRIGHT", card, "BOTTOMRIGHT", -14, 42)
    call(f.tourTipText, "SetWordWrap", true)
    call(f.tourTipText, "SetMaxLines", 2)

    addDivider(card, -142, 12)
    f.tourDots = {}
    for i = 1, #NS.TOUR_STEPS do
        local dot = card:CreateTexture(nil, "ARTWORK")
        if dot then
            dot:SetSize(7, 7)
            dot:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14 + (i - 1) * 12, 14)
            U.setTextureColor(dot, i == 1 and TOUR_DOT_ACTIVE or TOUR_DOT_IDLE)
            f.tourDots[i] = dot
        end
    end

    f.tourNextBtn = place(makeBtn(card, 92, 22, "primary", "Next", function() NS.NextTourStep() end), "BOTTOMRIGHT", card, "BOTTOMRIGHT", -12, 8)
    f.tourBackBtn = place(makeBtn(card, 58, 22, "default", "Back", function() NS.PrevTourStep() end), "RIGHT", f.tourNextBtn, "LEFT", -6, 0)
    U.setButtonEnabled(f.tourBackBtn, false)
end

function NS.BuildOverlayPanels(f, shardLabel)
    buildSettingsPanel(f); buildTipsPanel(f, shardLabel); buildStockPanel(f); buildMyProgressPanel(f); buildLinkerPanel(f); buildServiceLinkerPanel(f); buildAdminPanel(f, shardLabel); buildSpotPasteModal(f); buildTourOverlay(f)
end

-- Modal Controls, ToggleUI, Slash Commands & UIInitFrame
function NS.OpenSpotPasteModal(pubKeyHexOverride)
    local f = NS.BuildUI(false); if not (f and f.spotPasteModal) then return nil end
    f.spotPasteModal._pubKeyHexOverride = pubKeyHexOverride; f.spotPasteModal:Show(); call(f.spotPasteBox, "SetFocus")
    return f.spotPasteModal
end

function NS.CloseSpotPasteModal() if NS.MainFrame and NS.MainFrame.spotPasteModal then NS.MainFrame.spotPasteModal:Hide(); return true end; return false end
function NS.ToggleUI() local f = NS.BuildUI(false); call(f, f:IsShown() and "Hide" or "Show"); return f:IsShown() end

local function parseLinkSlashArgs(rest)
    local rec, prof, mats = trim(rest or ""), nil, ""
    if rec == "" then return "", nil, "" end
    local ms, me = rec:lower():find("%smats:%s*"); if ms then mats, rec = trim(rec:sub(me + 1)), trim(rec:sub(1, ms - 1)) end
    local ps, pe = rec:lower():find("%sprof:%s*"); if ps then prof, rec = trim(rec:sub(pe + 1)), trim(rec:sub(1, ps - 1)) end
    return rec, prof, mats
end

local function handleSpotSlash(rest, pubKeyHexOverride)
    local sub, subRest = trim(rest or ""):match("^(%S+)%s*(.*)$"); sub = (sub or ""):lower()
    if sub == "signed" then
        if trim(subRest or "") == "" then printMsg("Usage: /yp spot signed <version>|<expires>|<sigB64>|<entries>"); return false end
        local ok, vOrE, pkts = NS.ApplySignedSpotlightBlob(subRest, true, nil, pubKeyHexOverride)
        if ok then
            printMsg("Applied NIST PQC signed spotlights v" .. tostring(vOrE) .. " (" .. tostring(pkts or 0) .. " SPOTSC packet(s) queued).")
            if NS.MainFrame and NS.MainFrame:IsShown() then NS.RefreshDirectory() end
            return true, vOrE, pkts
        end
        printMsg("Signed spotlight rejected: " .. tostring(vOrE or "invalid_signature") .. "."); return false, vOrE
    end
    if not (NS.IsLocalAdmin and NS.IsLocalAdmin()) then printMsg("Unauthorized: only ZT Yellow Pages admins for this shard can manage spotlights."); return false end
    local function finishSpot(ok, label, err)
        if ok then local bOk, ver = NS.BroadcastAllSpotlights(); printMsg(label .. " updated" .. (bOk and (" and broadcasted (v" .. tostring(ver) .. ").") or ".")); return true end
        printMsg(err or ("Failed to set " .. label .. ".")); return false
    end
    if sub == "broadcast" or sub == "send" then
        local ok, ver = NS.BroadcastAllSpotlights(); printMsg(ok and ("Spotlights v" .. tostring(ver) .. " broadcasted.") or (ver or "Failed to broadcast spotlights.")); return ok
    elseif sub == "main" then
        local slotStr, pl, prof, tail = (subRest or ""):match("^(%d)%s+(%S+)%s+(%S+)%s*(.*)$")
        if not slotStr then printMsg("Usage: /yp spot main <1-3> <Player-Realm> <Profession> [Top1,Top2 | Note]"); return false end
        local topP, noteP = (tail or ""):match("^(.-)%s*|%s*(.*)$")
        local ok, err = NS.SetMainSpotlight(tonumber(slotStr), { player = pl, profession = prof, topRecipes = topP or tail or "", note = noteP or "" })
        return finishSpot(ok, "Main Spotlight #" .. slotStr, err)
    elseif sub == "prof" then
        local prof, pl, note = (subRest or ""):match("^(%S+)%s+(%S+)%s*(.*)$")
        if not prof or not pl then printMsg("Usage: /yp spot prof <Profession> <Player-Realm> [Note]"); return false end
        local ok, err = NS.SetProfessionSpotlight(prof, { player = pl, note = note or "" })
        return finishSpot(ok, prof .. " Spotlight", err)
    elseif sub == "new" then
        local list = {}; for item in (subRest or ""):gmatch("[^,;]+") do local s = trim(item); if s ~= "" then list[#list + 1] = s end end
        local ok, err = NS.SetNewRecipesSpotlight(list)
        return finishSpot(ok, "New Recipes Spotlight", err)
    end
    printMsg("Usage: /yp spot signed <ver>|<exp>|<sigB64>|<entries> | main <1-3> <player> <prof> [top | note] | prof <prof> <player> [note] | new <r1, r2> | broadcast")
    return false
end

function NS.HandleSlashCommand(msg, pubKeyHexOverride)
    local input = trim(msg or ""); if input == "" then NS.ToggleUI(); return true end
    local cmd, rest = input:match("^(%S+)%s*(.*)$"); cmd = (cmd or ""):lower()
    if cmd == "settings" or cmd == "config" or cmd == "options" then
        local f = NS.BuildUI(false); if not f:IsShown() then f:Show() end; NS.ToggleSettingsPanel(true); return true
    elseif cmd == "services" then
        local f = NS.BuildUI(false); if not f:IsShown() then f:Show() end; NS.SetActiveMode("services"); return true
    elseif cmd == "service" then
        if trim(rest or "") == "" then
            local f = NS.BuildUI(false); if not f:IsShown() then f:Show() end; NS.SetActiveMode("services"); return true
        end
        local parts = {}
        for seg in (rest .. "|"):gmatch("(.-)|") do parts[#parts + 1] = trim(seg) end
        local cat, title, role, fee, note = parts[1] or "", parts[2] or "", parts[3] or "All", parts[4] or "", parts[5] or ""
        local ok, res, meta = NS.AddMyService(cat, title, role, fee, note)
        if ok then
            printMsg("Published service [" .. tostring(res.category) .. "]: " .. tostring(res.title) .. ".")
            local f = NS.BuildUI(false); if not f:IsShown() then f:Show() end; NS.SetActiveMode("services")
            return true, res
        elseif res == "limit_reached" then
            local lim = (type(meta) == "table" and tonumber(meta.limit)) or (NS.DEFAULT_MAX_SERVICE_LISTINGS or 1)
            printMsg("Service listing limit reached (" .. tostring(lim) .. " max). Remove an existing service or contact a shard admin to unlock 1+ slots.")
            return false, "limit_reached", meta
        end
        printMsg(res or "Usage: /yp service <category> | <title> [| <role> | <fee> [| <note>]]")
        return false
    elseif cmd == "unservice" then
        local ok, res = NS.RemoveMyService(rest)
        printMsg(ok and ("Removed service '" .. tostring(type(res) == "table" and res.title or res) .. "'.") or "Service not found in your active services.")
        return ok
    elseif cmd == "tips" or cmd == "tip" then
        local f = NS.BuildUI(false); if not f:IsShown() then f:Show() end; NS.ToggleTipsPanel(true); return true
    elseif cmd == "stock" or cmd == "shop" or cmd == "inventory" then
        local f = NS.BuildUI(false); if not f:IsShown() then f:Show() end; NS.ToggleStockPanel(true); return true
    elseif cmd == "progress" or cmd == "missing" or cmd == "myprofs" then
        local f = NS.BuildUI(false); if not f:IsShown() then f:Show() end; NS.ToggleMyProgressPanel(true, trim(rest or "")); return true
    elseif cmd == "tour" or cmd == "guide" or cmd == "tutorial" then
        return NS.StartTour(1)
    elseif cmd == "spotpaste" then local m = NS.OpenSpotPasteModal(pubKeyHexOverride); return m ~= nil, m
    elseif cmd == "join" then
        local chId, ok = NS.JoinDirectoryChannel()
        printMsg(ok and ("Joined channel '" .. tostring(NS.CUSTOM_CHANNEL_NAME) .. "'" .. (chId and (" (#" .. chId .. ")") or "") .. ".") or ("Unable to join channel '" .. tostring(NS.CUSTOM_CHANNEL_NAME) .. "'."))
        return ok
    elseif cmd == "scan" then
        local res = NS.TriggerManualSync(); local sm = (res and res.statusText) or "Synced - open a prof to scan"
        call(NS.MainFrame and NS.MainFrame.syncStatusText, "SetText", "|cff94a3b8" .. sm .. "|r")
        printMsg(sm .. " [" .. tostring(res.shardKey) .. ", " .. tostring(res.scannedPackets) .. " delta packet(s) queued]."); return true
    elseif cmd == "debug" or cmd == "diag" then
        if type(NS.GetScanDiagnostics) == "function" then
            for _, line in ipairs(NS.GetScanDiagnostics()) do printMsg(line) end
            return true
        end
        return false
    elseif cmd == "link" then
        local rec, prof, mats = parseLinkSlashArgs(rest)
        if rec == "" then printMsg("Usage: /yp link <link or name> [prof: <Profession>] [mats: <mat1 xN, mat2 xM>]"); return false end
        local ok, res = NS.LinkRecipe(rec, prof, mats)
        if ok then printMsg("Linked recipe '" .. tostring(res.name) .. "' (" .. tostring(res.profession) .. ")."); return true, res end
        printMsg(res or "Failed to link recipe."); return false
    elseif cmd == "unlink" then
        local ok, res = NS.UnlinkRecipe(rest)
        printMsg(ok and ("Unlinked recipe '" .. tostring(res) .. "'.") or "Recipe not found in linked recipes."); return ok
    elseif cmd == "spot" then return handleSpotSlash(rest, pubKeyHexOverride) end
    printMsg("Commands: /ztyellowpages (/yellowpages, /ztyp, /yp) | /yp tour | /yp stock | /yp progress | /yp services | /yp service <cat> | <title> [| <role> | <fee>] | /yp tips | /yp settings | /yp spotpaste | /yp link <link/name> [mats: ...] | /yp scan | /yp debug | /yp join | /yp spot ...")
    return false
end

SLASH_ZTYELLOWPAGES1, SLASH_ZTYELLOWPAGES2, SLASH_ZTYELLOWPAGES3, SLASH_ZTYELLOWPAGES4, SLASH_ZTYELLOWPAGES5, SLASH_ZTYELLOWPAGES6 = "/ztyellowpages", "/yellowpages", "/ztyp", "/yp", "/ztrd", "/pd"
SlashCmdList = type(SlashCmdList) == "table" and SlashCmdList or {}
SlashCmdList["ZTYELLOWPAGES"] = function(msg) NS.HandleSlashCommand(msg) end

local uiInitFrame = CreateFrame("Frame")
local INV_MAIL_EVENTS = {
    MAIL_SHOW = true, MAIL_INBOX_UPDATE = true, MAIL_CLOSED = true,
    BAG_UPDATE_DELAYED = true, BAG_UPDATE = true, BANKFRAME_OPENED = true, PLAYERBANKSLOTS_CHANGED = true,
}
for _, ev in ipairs({
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED", "SPELLS_CHANGED",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "PLAYER_REGEN_ENABLED",
    "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_CLOSED",
    "BAG_UPDATE_DELAYED", "BAG_UPDATE", "BANKFRAME_OPENED", "PLAYERBANKSLOTS_CHANGED",
}) do
    if NS.SafeRegisterEvent then NS.SafeRegisterEvent(uiInitFrame, ev) else pcall(uiInitFrame.RegisterEvent, uiInitFrame, ev) end
end
uiInitFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then NS.BuildUI(false); NS.BuildMinimapButton(false); NS.RefreshMyProfessionButtons()
    elseif INV_MAIL_EVENTS[event] then
        if type(NS.OnInventoryOrMailboxUpdated) == "function" then NS.OnInventoryOrMailboxUpdated(event) end
    elseif NS.MainFrame then NS.RefreshMyProfessionButtons() end
end)
NS.UIInitFrame = uiInitFrame

return NS
