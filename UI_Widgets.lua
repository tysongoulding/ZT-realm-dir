local _, NS = ...
if type(NS) ~= "table" then NS = {} end

-- Shared Helpers, Theme, Widget Factories, Formatters, Minimap & Link Hook
local function trim(s) if NS.Trim then return NS.Trim(s) end; return type(s) == "string" and (s:gsub("^%s+", ""):gsub("%s+$", "")) or "" end
local function nowTime() if NS.Now then return NS.Now() end; return type(time) == "function" and time() or 0 end
local function printMsg(text)
    if type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[ZT Yellow Pages]|r " .. tostring(text))
    elseif type(print) == "function" then print("[ZT Yellow Pages] " .. tostring(text)) end
end
local function call(obj, method, ...) if obj and type(obj[method]) == "function" then return obj[method](obj, ...) end; return nil end
local function hideTooltip() call(GameTooltip, "Hide") end
local function place(w, pt, rel, relPt, x, y, pt2, rel2, relPt2, x2, y2)
    w:SetPoint(pt, rel, relPt, x or 0, y or 0)
    if pt2 then w:SetPoint(pt2, rel2 or rel, relPt2 or pt2, x2 or 0, y2 or 0) end
    return w
end
local function addText(parent, font, text, justifyH, singleLine)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    if justifyH then call(fs, "SetJustifyH", justifyH) end
    if singleLine then call(fs, "SetWordWrap", false); call(fs, "SetMaxLines", 1) end
    if text ~= nil then fs:SetText(text) end
    return fs
end
local function attachLabelHelpers(btn)
    function btn:SetText(t) self._labelText = tostring(t or ""); call(self.label, "SetText", self._labelText) end
    function btn:GetText() return self._labelText ~= nil and self._labelText or (call(self.label, "GetText") or "") end
    function btn:SetIcon(p) if self.icon then call(self.icon, "SetTexture", p); call(self.icon, "SetTexCoord", 0.08, 0.92, 0.08, 0.92) end; self._iconTexture = p end
end

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local ICON_DROPDOWN = "|TInterface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up:12:12:0:0|t"
local ICON_STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12:0:0|t"

local PROFESSION_ICONS = {
    All = "Interface\\Icons\\INV_Misc_Book_09", Alchemy = "Interface\\Icons\\Trade_Alchemy",
    Blacksmithing = "Interface\\Icons\\Trade_BlackSmithing", Enchanting = "Interface\\Icons\\Trade_Engraving",
    Engineering = "Interface\\Icons\\Trade_Engineering", Leatherworking = "Interface\\Icons\\Trade_LeatherWorking",
    Tailoring = "Interface\\Icons\\Trade_Tailoring", Cooking = "Interface\\Icons\\INV_Misc_Food_15",
}
NS.PROFESSION_ICONS = PROFESSION_ICONS

local THEME = {
    windowBg = { 0.04, 0.05, 0.09, 0.96 }, windowBorder = { 0.18, 0.23, 0.34, 1 }, headerBg = { 0.06, 0.08, 0.13, 1 },
    headerBorder = { 0.15, 0.20, 0.30, 1 }, cardBg = { 0.07, 0.09, 0.15, 0.96 }, cardBorder = { 0.17, 0.22, 0.33, 1 },
    cardHoverBg = { 0.10, 0.14, 0.22, 0.98 }, cardMutedBg = { 0.05, 0.07, 0.11, 0.85 }, cardMutedBorder = { 0.13, 0.17, 0.26, 0.90 },
    insetBg = { 0.03, 0.04, 0.07, 0.98 }, insetBorder = { 0.18, 0.24, 0.36, 1 }, searchBg = { 0.02, 0.03, 0.05, 0.98 },
    menuBg = { 0.05, 0.07, 0.12, 0.98 }, divider = { 0.16, 0.21, 0.32, 0.90 },
    goldAccent = { 0.95, 0.72, 0.12, 1 }, goldBar = { 0.96, 0.76, 0.16, 1 }, goldBorder = { 0.90, 0.72, 0.22, 0.90 }, goldFocusBorder = { 0.95, 0.74, 0.16, 1 },
    btnDefaultBg = { 0.09, 0.12, 0.18, 0.95 }, btnDefaultBorder = { 0.20, 0.26, 0.38, 1 }, btnDefaultHoverBg = { 0.14, 0.18, 0.28, 1 },
    btnPrimaryBg = { 0.76, 0.54, 0.10, 0.95 }, btnPrimaryBorder = { 0.98, 0.80, 0.26, 1 }, btnPrimaryHoverBg = { 0.88, 0.65, 0.14, 1 },
    btnNavBg = { 0.06, 0.08, 0.13, 0.90 }, btnNavBorder = { 0.10, 0.13, 0.20, 0.45 }, btnNavHoverBg = { 0.11, 0.15, 0.23, 1 },
    btnNavActiveBg = { 0.12, 0.16, 0.25, 1 }, btnNavActiveBorder = { 0.24, 0.30, 0.44, 0.90 },
    btnPillBg = { 0.08, 0.11, 0.17, 0.95 }, btnPillBorder = { 0.18, 0.24, 0.35, 1 }, btnPillHoverBg = { 0.13, 0.17, 0.26, 1 },
    btnPillActiveBg = { 0.08, 0.34, 0.22, 0.95 }, btnPillActiveBorder = { 0.18, 0.72, 0.45, 1 }, btnPillActiveHover = { 0.11, 0.42, 0.28, 1 },
    btnDisabledBg = { 0.07, 0.09, 0.13, 0.60 }, btnDisabledBorder = { 0.13, 0.17, 0.24, 0.60 },
    btnGhostBg = { 0, 0, 0, 0 }, btnGhostBorder = { 0, 0, 0, 0 }, btnGhostHoverBg = { 0.12, 0.16, 0.26, 0.85 },
    btnCloseBg = { 0.10, 0.13, 0.20, 0.95 }, btnCloseBorder = { 0.20, 0.26, 0.38, 1 }, btnCloseHoverBg = { 0.68, 0.16, 0.20, 0.98 }, btnCloseHoverBorder = { 0.92, 0.30, 0.34, 1 },
    rowEvenBg = { 0.05, 0.07, 0.12, 0.80 }, rowOddBg = { 0.08, 0.10, 0.16, 0.80 }, rowHoverBg = { 0.12, 0.16, 0.25, 0.95 }, rowSelectedBg = { 0.13, 0.18, 0.29, 0.98 },
    statusOnline = { 0.10, 0.85, 0.42, 1 }, statusTrade = { 0.95, 0.68, 0.14, 1 }, statusOffline = { 0.45, 0.50, 0.58, 1 },
    scrollTrackBg = { 0.08, 0.11, 0.18, 0.85 }, scrollTrackBorder = { 0.14, 0.19, 0.30, 0.90 }, scrollThumb = { 0.98, 0.80, 0.18, 0.95 }, scrollThumbHover = { 1.00, 0.88, 0.34, 1 },
}
NS.Theme = THEME

NS.SEARCH_SCOPES = { "all", "recipes", "players", "materials" }
local SEARCH_SCOPE_LABELS = { all = "All", recipes = "Recipes", players = "Players", materials = "Crafting Materials" }
local SCOPE_ALIASES = { ["crafting materials"] = "materials", reagents = "materials", material = "materials", recipe = "recipes", player = "players", crafters = "players" }

NS.QUALITY_FILTERS = {
    { key = "all", value = nil, label = "All", color = "cbd5e1" },
    { key = "legendary", value = 5, label = "Legendary", color = "ff8000" },
    { key = "epic", value = 4, label = "Epic", color = "a335ee" },
    { key = "rare", value = 3, label = "Rare", color = "0070dd" },
    { key = "uncommon", value = 2, label = "Uncommon", color = "1eff00" },
    { key = "common", value = 1, label = "Common", color = "ffffff" },
}
local QUALITY_BY_KEY, QUALITY_BY_VALUE = {}, {}
for i = 1, #NS.QUALITY_FILTERS do
    local qf = NS.QUALITY_FILTERS[i]; QUALITY_BY_KEY[qf.key] = qf
    if qf.value ~= nil then QUALITY_BY_VALUE[qf.value] = qf end
end

NS.RECIPE_VISIBLE_ROWS, NS.CRAFTER_VISIBLE_ROWS = 4, 3
NS.SERVICE_VISIBLE_ROWS, NS.SERVICE_CAT_VISIBLE_ROWS = 9, 8
NS.UIState = {
    activeMode = "professions",
    query = "", searchScope = "all", selectedProfession = nil, selectedRecipe = nil,
    minLevel = 1, maxLevel = 60, qualityFilter = nil, onlineOnly = false, haveMatsOnly = false, stockOnly = false,
    sortMode = "online_first", linkerOpen = false, adminOpen = false,
    settingsOpen = false, tipsOpen = false, stockOpen = false, tourOpen = false, tourStep = 1, tipsSubTab = "mine",
    stockTab = "craftable", stockQuery = "", stockScrollOffset = 0,
    myProgressOpen = false, myProgressProf = nil, myProgressMode = "missing",
    myProgressQuality = nil, myProgressSource = "all", myProgressQuery = "", myProgressScrollOffset = 0,
    tipsScrollOffset = 0, tipsAdminScrollOffset = 0, linkerRecipeFocused = false,
    _updatingLevelBoxes = false, recipeScrollOffset = 0, crafterScrollOffset = 0,
    recipeVisibleRows = NS.RECIPE_VISIBLE_ROWS, charProgressNorm = nil, selectedCharProgressProf = nil,
    lastFilterSig = nil, lastQueryResult = nil, lastCrafterRows = {}, lastStatusRecipe = nil,
    selectedServiceCategory = nil, serviceRoleFilter = "All", serviceQuery = "",
    serviceOnlineOnly = false, serviceSortMode = "online_first",
    serviceScrollOffset = 0, serviceCatScrollOffset = 0, serviceLinkerOpen = false,
    serviceFormCategory = "Dungeons & Raids", serviceFormRole = "All", serviceFormTag = "All",
    lastServiceQueryResult = nil, lastServiceFilterSig = nil,
}

local function normalizeSearchScope(scope)
    if type(scope) ~= "string" then return nil end
    local s = trim(scope):lower(); s = SCOPE_ALIASES[s] or s
    return SEARCH_SCOPE_LABELS[s] and s or nil
end
local function formatScopeButtonLabel(scope) return (SEARCH_SCOPE_LABELS[scope or "all"] or "All") .. " " .. ICON_DROPDOWN end
local function normalizeQualityFilter(val)
    local e = nil
    if type(val) == "number" then e = QUALITY_BY_VALUE[math.floor(val)]
    elseif type(val) == "string" then
        local s = trim(val):lower(); local n = tonumber(s)
        e = (n and QUALITY_BY_VALUE[math.floor(n)]) or QUALITY_BY_KEY[s]
    end
    e = e or QUALITY_BY_KEY.all; return e.value, e
end
local function formatQualityButtonLabel(qVal) local _, e = normalizeQualityFilter(qVal); return "|cff" .. e.color .. e.label .. "|r " .. ICON_DROPDOWN end

-- Modern Backdrop & Widget Factories
local function getBackdropTemplate() return BackdropTemplateMixin and "BackdropTemplate" or nil end
local function getSecureBackdropTemplate() return BackdropTemplateMixin and "SecureActionButtonTemplate,BackdropTemplate" or "SecureActionButtonTemplate" end
local function setTextureColor(tex, c)
    if not tex or type(c) ~= "table" then return end
    local r, g, b, a = c[1] or 0, c[2] or 0, c[3] or 0, c[4] == nil and 1 or c[4]
    if type(tex.SetColorTexture) == "function" then tex:SetColorTexture(r, g, b, a)
    elseif type(tex.SetTexture) == "function" then tex:SetTexture(r, g, b, a) end
    tex._color = { r, g, b, a }
end
local function updateBackdropColors(frame, bg, border)
    if not frame then return end
    if bg then frame._bgColor = bg end
    if border then frame._borderColor = border end
    if type(frame.SetBackdrop) == "function" then
        if bg then call(frame, "SetBackdropColor", bg[1], bg[2], bg[3], bg[4] == nil and 1 or bg[4]) end
        if border then call(frame, "SetBackdropBorderColor", border[1], border[2], border[3], border[4] == nil and 1 or border[4]) end
    elseif frame._fallbackBg and bg then setTextureColor(frame._fallbackBg, bg) end
end

function NS.ApplyBackdrop(frame, bg, border)
    if not frame then return frame end
    frame._bgColor, frame._borderColor = bg, border
    if type(frame.SetBackdrop) == "function" then
        if not frame._backdropApplied then
            frame:SetBackdrop({ bgFile = WHITE8X8, edgeFile = WHITE8X8, tile = false, edgeSize = 1, insets = { left = 0, right = 0, top = 0, bottom = 0 } })
            frame._backdropApplied = true
        end
        updateBackdropColors(frame, bg, border)
    elseif type(frame.CreateTexture) == "function" then
        if not frame._fallbackBg then
            local tex = frame:CreateTexture(nil, "BACKGROUND")
            if tex then call(tex, "SetAllPoints", frame); frame._fallbackBg = tex end
        end
        if frame._fallbackBg and bg then setTextureColor(frame._fallbackBg, bg) end
    end
    return frame
end

local function makeBox(parent, w, h, bg, border, ftype, name)
    local f = CreateFrame(ftype or "Frame", name, parent, (bg or border) and getBackdropTemplate() or nil)
    if w and h then f:SetSize(w, h) elseif h then f:SetHeight(h) elseif w then f:SetWidth(w) end
    if bg or border then NS.ApplyBackdrop(f, bg, border) end
    return f
end
local function createColorBar(parent, layer, color) local tex = call(parent, "CreateTexture", nil, layer or "ARTWORK"); if tex then setTextureColor(tex, color) end; return tex end
local function addDivider(parent, y, inset)
    local pad, bar = inset or 10, createColorBar(parent, "ARTWORK", THEME.divider)
    if bar then bar:SetHeight(1); place(bar, "TOPLEFT", parent, "TOPLEFT", pad, y, "TOPRIGHT", parent, "TOPRIGHT", -pad, y) end
    return bar
end
local function makeIcon(parent, size, path, crop, pt, rel, relPt, x, y, layer)
    local tex = call(parent, "CreateTexture", nil, layer or "ARTWORK"); if not tex then return nil end
    tex:SetSize(size, size); tex:SetPoint(pt or "CENTER", rel or parent, relPt or pt or "CENTER", x or 0, y or 0)
    if path then call(tex, "SetTexture", path) end
    if crop == true then call(tex, "SetTexCoord", 0.08, 0.92, 0.08, 0.92)
    elseif crop == false then call(tex, "SetTexCoord", 0, 1, 0, 1) end
    return tex
end

local function applyFlatButtonVisuals(btn)
    if not btn then return end
    local st, h, a = btn._style or "default", btn._hovered == true, btn._isActive == true
    if btn._enabled == false then updateBackdropColors(btn, THEME.btnDisabledBg, THEME.btnDisabledBorder); call(btn.accentBar, "Hide"); return end
    if st == "primary" then updateBackdropColors(btn, h and THEME.btnPrimaryHoverBg or THEME.btnPrimaryBg, THEME.btnPrimaryBorder)
    elseif st == "nav" then
        updateBackdropColors(btn, a and THEME.btnNavActiveBg or (h and THEME.btnNavHoverBg or THEME.btnNavBg), a and THEME.btnNavActiveBorder or (h and THEME.cardBorder or THEME.btnNavBorder))
        call(btn.accentBar, a and "Show" or "Hide")
    elseif st == "pill" then
        updateBackdropColors(btn, a and (h and THEME.btnPillActiveHover or THEME.btnPillActiveBg) or (h and THEME.btnPillHoverBg or THEME.btnPillBg), a and THEME.btnPillActiveBorder or (h and THEME.goldBorder or THEME.btnPillBorder))
    elseif st == "close" then updateBackdropColors(btn, h and THEME.btnCloseHoverBg or THEME.btnCloseBg, h and THEME.btnCloseHoverBorder or THEME.btnCloseBorder)
    elseif st == "ghost" then updateBackdropColors(btn, h and THEME.btnGhostHoverBg or (a and THEME.btnNavActiveBg or THEME.btnGhostBg), THEME.btnGhostBorder)
    else updateBackdropColors(btn, h and THEME.btnDefaultHoverBg or (a and THEME.btnNavActiveBg or THEME.btnDefaultBg), (h or a) and THEME.goldBorder or THEME.btnDefaultBorder) end
end

local function setButtonEnabled(btn, enabled)
    if not btn then return end
    call(btn, enabled and "Enable" or "Disable"); btn._enabled = (enabled == true)
    if btn._style then applyFlatButtonVisuals(btn) end
end

function NS.CreateFlatButton(parent, w, h, style)
    local btn = makeBox(parent, w, h, THEME.btnDefaultBg, THEME.btnDefaultBorder, "Button")
    btn._style, btn._enabled, btn._hovered, btn._isActive, btn._labelText = style or "default", true, false, false, ""
    btn.label = btn:CreateFontString(nil, "OVERLAY", style == "primary" and "GameFontHighlight" or "GameFontHighlightSmall")
    if style == "nav" then
        btn.accentBar = createColorBar(btn, "OVERLAY", THEME.goldBar)
        if btn.accentBar then btn.accentBar:SetSize(3, h); place(btn.accentBar, "TOPLEFT", btn, "TOPLEFT", 0, 0, "BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0):Hide() end
        btn.icon = makeIcon(btn, 16, nil, true, "LEFT", btn, "LEFT", 10, 0)
        place(btn.label, "LEFT", btn, "LEFT", 32, 0, "RIGHT", btn, "RIGHT", -8, 0); call(btn.label, "SetJustifyH", "LEFT")
    else
        btn.label:SetPoint("CENTER", btn, "CENTER", 0, 0); call(btn.label, "SetJustifyH", "CENTER")
    end
    call(btn.label, "SetShadowOffset", 1, -1)
    attachLabelHelpers(btn)
    function btn:SetActive(a) self._isActive = (a == true); applyFlatButtonVisuals(self) end
    btn.SetActiveStyle = btn.SetActive
    btn:SetScript("OnEnter", function(self) self._hovered = true; applyFlatButtonVisuals(self) end)
    btn:SetScript("OnLeave", function(self) self._hovered = false; applyFlatButtonVisuals(self) end)
    applyFlatButtonVisuals(btn); return btn
end

local function makeBtn(parent, w, h, style, text, onClick)
    local b = NS.CreateFlatButton(parent, w, h, style)
    if text then b:SetText(text) end
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

function NS.CreateModernInput(parent, w, h, placeholder, opts)
    opts = type(opts) == "table" and opts or {}
    local eb = CreateFrame("EditBox", nil, parent, getBackdropTemplate())
    eb:SetSize(w, h); eb:SetAutoFocus(false); call(eb, "SetFontObject", "GameFontHighlightSmall"); call(eb, "SetTextInsets", 8, opts.rightInset or 8, 0, 0)
    if not opts.borderless then NS.ApplyBackdrop(eb, THEME.insetBg, THEME.insetBorder) end
    if type(placeholder) == "string" and placeholder ~= "" then
        eb.placeholder = place(addText(eb, "GameFontHighlightSmall", "|cff64748b" .. placeholder .. "|r", "LEFT"), "LEFT", eb, "LEFT", 8, 0, "RIGHT", eb, "RIGHT", -(opts.rightInset or 8), 0)
    end
    function eb:UpdatePlaceholder() if self.placeholder then call(self.placeholder, (self:GetText() or "") == "" and "Show" or "Hide") end end
    local function setFocusBorder(self, c, hook)
        local tgt = opts.focusFrame or (not opts.borderless and self) or nil
        if tgt then updateBackdropColors(tgt, nil, c) end
        if type(self[hook]) == "function" then self[hook](self) end
    end
    eb:SetScript("OnEditFocusGained", function(self) setFocusBorder(self, THEME.goldFocusBorder, "_onFocusGained") end)
    eb:SetScript("OnEditFocusLost", function(self) setFocusBorder(self, THEME.insetBorder, "_onFocusLost") end)
    eb:SetScript("OnEscapePressed", function(self) call(self, "ClearFocus") end)
    eb:SetScript("OnEnterPressed", function(self) call(self, "ClearFocus") end)
    eb:SetScript("OnTextChanged", function(self, u) self:UpdatePlaceholder(); if type(self._onTextChanged) == "function" then self._onTextChanged(self, u) end end)
    eb:UpdatePlaceholder(); return eb
end

function NS.CreateElevatedCard(parent, w, h, accentMode, frameType)
    local card = makeBox(parent, w, h, THEME.cardBg, THEME.cardBorder, frameType or "Frame")
    card._accentMode = accentMode
    if accentMode == "top" then
        card.accentBar = createColorBar(card, "OVERLAY", THEME.goldAccent)
        if card.accentBar then card.accentBar:SetHeight(2); place(card.accentBar, "TOPLEFT", card, "TOPLEFT", 1, -1, "TOPRIGHT", card, "TOPRIGHT", -1, -1) end
    elseif accentMode == "left" then
        card.accentBar = createColorBar(card, "OVERLAY", THEME.goldBar)
        if card.accentBar then card.accentBar:SetWidth(3); place(card.accentBar, "TOPLEFT", card, "TOPLEFT", 1, -1, "BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1) end
    end
    return card
end

function NS.CreateSleekScrollbar(parent, onValueChanged)
    local sb = makeBox(parent, 6, nil, THEME.scrollTrackBg, THEME.scrollTrackBorder, "Slider")
    place(sb, "TOPRIGHT", parent, "TOPRIGHT", -4, -4, "BOTTOMRIGHT", parent, "BOTTOMRIGHT", -4, 4)
    call(sb, "SetOrientation", "VERTICAL"); call(sb, "SetValueStep", 1); call(sb, "SetObeyStepOnDrag", true)
    call(sb, "SetMinMaxValues", 0, 0); call(sb, "SetValue", 0); call(sb, "EnableMouse", true)
    if type(parent.GetFrameLevel) == "function" then call(sb, "SetFrameLevel", (tonumber(parent:GetFrameLevel()) or 1) + 4) end

    local thumb = call(sb, "SetThumbTexture", WHITE8X8) or call(sb, "GetThumbTexture") or call(sb, "CreateTexture", nil, "OVERLAY")
    if thumb and not call(sb, "GetThumbTexture") then call(thumb, "SetTexture", WHITE8X8) end
    sb.thumb = thumb
    local function applyThumbColor(c)
        if not sb.thumb or type(c) ~= "table" then return end
        local r, g, b, a = c[1] or 0.98, c[2] or 0.80, c[3] or 0.18, c[4] == nil and 0.95 or c[4]
        if type(sb.thumb.SetVertexColor) == "function" then sb.thumb:SetVertexColor(r, g, b, a)
        elseif type(sb.thumb.SetColorTexture) == "function" then sb.thumb:SetColorTexture(r, g, b, a) end
        sb.thumb._color, sb._thumbColor = { r, g, b, a }, { r, g, b, a }
    end
    call(sb.thumb, "SetSize", 6, 28); applyThumbColor(THEME.scrollThumb)
    sb._updating, sb._hovered, sb._minVal, sb._maxVal = false, false, 0, 0
    sb:SetScript("OnEnter", function(self) self._hovered = true; applyThumbColor(THEME.scrollThumbHover) end)
    sb:SetScript("OnLeave", function(self) self._hovered = false; applyThumbColor(THEME.scrollThumb) end)
    sb:SetScript("OnValueChanged", function(self, val)
        if not self._updating and type(onValueChanged) == "function" then
            onValueChanged(math.max(self._minVal, math.min(self._maxVal, math.floor((tonumber(val) or 0) + 0.5))))
        end
    end)
    function sb:UpdateState(totalItems, visibleRows, currentOffset)
        local total, vis = tonumber(totalItems) or 0, math.max(1, tonumber(visibleRows) or 1)
        local maxOff = math.max(0, total - vis); self._minVal, self._maxVal = 0, maxOff
        if total <= vis then
            self._updating = true; call(self, "SetMinMaxValues", 0, 0); call(self, "SetValue", 0); self._updating = false
            self:Hide(); return false
        end
        local trackH = tonumber(call(self, "GetHeight")) or 0
        if trackH <= 0 then trackH = math.max(24, (tonumber(call(parent, "GetHeight")) or 160) - 8) end
        local minThumb = math.min(22, math.max(12, trackH - 4))
        local maxThumb = math.max(minThumb, trackH - 4)
        local thumbH = math.max(minThumb, math.min(maxThumb, math.floor((trackH * (vis / total)) + 0.5)))
        if self.thumb then if type(self.thumb.SetSize) == "function" then self.thumb:SetSize(6, thumbH) else call(self.thumb, "SetHeight", thumbH) end end
        applyThumbColor(self._hovered and THEME.scrollThumbHover or THEME.scrollThumb)
        self._updating = true; call(self, "SetMinMaxValues", 0, maxOff)
        call(self, "SetValue", math.max(0, math.min(tonumber(currentOffset) or 0, maxOff))); self._updating = false
        self:Show(); return true
    end
    sb:Hide(); return sb
end

local function makeDropdown(parent, anchorBtn, w, h, ox, oy, level, items, itemH, pitch, onPick)
    local menu = place(makeBox(parent, w, h, THEME.menuBg, THEME.goldBorder), "TOPLEFT", anchorBtn, "BOTTOMLEFT", ox, oy)
    call(menu, "SetFrameStrata", "DIALOG"); call(menu, "SetFrameLevel", level); menu:Hide()
    local btns = {}
    for i = 1, #items do
        local it = items[i]
        local b = place(makeBtn(menu, w - 12, itemH, "ghost", it.label, function() onPick(it) end), "TOPLEFT", menu, "TOPLEFT", 6, -(6 + (i - 1) * pitch))
        if it.meta then for k, v in pairs(it.meta) do b[k] = v end end
        btns[it.key], btns[i] = b, b
    end
    return menu, btns
end

-- Whisper, Status, Location & Formatting Helpers
function NS.GetPlayerZoneName()
    local z = nil
    if type(GetRealZoneText) == "function" then
        local ok, v = pcall(GetRealZoneText); if ok and type(v) == "string" and trim(v) ~= "" then z = trim(v) end
    end
    if not z and type(GetZoneText) == "function" then
        local ok, v = pcall(GetZoneText); if ok and type(v) == "string" and trim(v) ~= "" then z = trim(v) end
    end
    if not z and type(NS.GetPlayerLocation) == "function" and type(C_Map) == "table" and type(C_Map.GetMapInfo) == "function" then
        local mapID = NS.GetPlayerLocation()
        if tonumber(mapID) and tonumber(mapID) > 0 then
            local ok, info = pcall(C_Map.GetMapInfo, mapID)
            if ok and type(info) == "table" and type(info.name) == "string" and trim(info.name) ~= "" then z = trim(info.name) end
        end
    end
    return z
end

function NS.BuildWhisperText(name, recipeOrProf, opts)
    opts = type(opts) == "table" and opts or {}
    local target = (type(NS.FormatWhisperTarget) == "function" and NS.FormatWhisperTarget(name)) or tostring(name or "")
    local zone = (type(opts.location) == "string" and trim(opts.location) ~= "" and trim(opts.location)) or (opts.location ~= false and NS.GetPlayerZoneName()) or nil
    local locPart = zone and (" in " .. zone) or ""

    local recObj = type(recipeOrProf) == "table" and recipeOrProf or nil
    local raw = recObj and trim(tostring(recObj.name or "")) or trim(tostring(recipeOrProf or ""))

    -- 1. General whisper (nothing selected)
    if raw == "" then
        return string.format("/w %s [via zt-yp] Looking for a crafter%s, are you available?", target, locPart)
    end
    -- 2. General profession whisper (e.g. from Spotlight card where only Profession is known)
    if not recObj and NS.IsKnownProfession and NS.IsKnownProfession(raw) then
        local normProf = (NS.NormalizeProfession and NS.NormalizeProfession(raw)) or raw
        return string.format("/w %s [via zt-yp] Looking for %s%s, are you available?", target, normProf, locPart)
    end
    -- 3. Specific recipe selected (with clickable in-game link when available + auto "(have mats)")
    local cat = recObj or (NS.GetCatalogRecipe and NS.GetCatalogRecipe(raw)) or nil
    local display = raw
    if opts.useLink ~= false and cat and type(NS.GetRecipeHyperlink) == "function" then
        local lnk = NS.GetRecipeHyperlink(cat)
        if type(lnk) == "string" and lnk:find("|H", 1, true) then display = lnk end
    end
    local hasMats = (opts.hasMats == true) or (opts.hasMats ~= false and cat and type(NS.PlayerHasMaterialsForRecipe) == "function" and NS.PlayerHasMaterialsForRecipe(cat))
    if opts.fromStock == true then
        local pr = (type(opts.stockPrice) == "string" and trim(opts.stockPrice) ~= "") and (" (" .. trim(opts.stockPrice) .. ")") or ""
        return string.format("/w %s [via zt-yp] Looking to buy %s from your stock%s%s, available?", target, display, pr, locPart)
    end
    local matsPart = hasMats and " (have mats)" or ""
    return string.format("/w %s [via zt-yp] Looking for %s%s%s, can you make this?", target, display, matsPart, locPart)
end
function NS.PrefillWhisper(name, recipeOrProf, opts)
    local text = NS.BuildWhisperText(name, recipeOrProf, opts)
    if type(ChatFrame_OpenChat) == "function" then ChatFrame_OpenChat(text)
    elseif type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.editBox) == "table" then
        local eb = DEFAULT_CHAT_FRAME.editBox; call(eb, "Show"); call(eb, "SetText", text); call(eb, "SetFocus")
    end
    return text
end
function NS.GetCrafterStatus(crafter, now)
    local t = now or nowTime()
    if type(crafter) ~= "table" then return "offline", 3 end
    if crafter.source == "trade" then
        local seen = crafter.tradeSeen or 0
        if crafter.tradeExpired ~= true and seen > 0 and (t - seen) <= NS.TRADE_WINDOW then return "trade", 2 end
        return "offline", 3
    end
    if crafter.online == false then return "offline", 3 end
    local win = (type(NS.GetEffectiveOnlineWindow) == "function" and NS.GetEffectiveOnlineWindow()) or NS.ONLINE_WINDOW
    if crafter.lastSeen and crafter.lastSeen > 0 and (t - crafter.lastSeen) <= win then return "online", 1 end
    return "offline", 3
end
function NS.FormatStatusIndicator(status, spotlight)
    local tag = status == "online" and "|cff22c55e[Online]|r" or (status == "trade" and "|cfff59e0b[Trade]|r" or "|cff64748b[Offline]|r")
    return spotlight and (ICON_STAR .. " " .. tag) or tag
end
function NS.GetCrafterLocationInfo(crafter, pMap, pX, pY)
    if type(crafter) ~= "table" then return false, math.huge, "Unknown Zone" end
    local z = crafter.zoneID
    if crafter.source == "trade" and (not z or z == 0) then return false, math.huge, "Seen in Trade" end
    if not z or z == 0 then return false, math.huge, (type(crafter.zoneName) == "string" and crafter.zoneName ~= "") and crafter.zoneName or "Unknown Zone" end
    if pMap and pMap > 0 and z == pMap then
        local dist = math.sqrt(((crafter.x or 0) - (pX or 0)) ^ 2 + ((crafter.y or 0) - (pY or 0)) ^ 2)
        return true, dist, string.format("Same Zone (%d%%)", math.floor(dist * 100 + 0.5))
    end
    if type(crafter.zoneName) == "string" and crafter.zoneName ~= "" then return false, math.huge, crafter.zoneName end
    local info = type(C_Map) == "table" and type(C_Map.GetMapInfo) == "function" and C_Map.GetMapInfo(z) or nil
    return false, math.huge, (type(info) == "table" and type(info.name) == "string" and info.name ~= "") and info.name or ("Zone " .. tostring(z))
end
function NS.FormatReagentsSummary(reagents, hq)
    if type(reagents) ~= "table" or #reagents == 0 then return "" end
    local q, parts = trim(hq or ""):lower(), {}
    for i = 1, #reagents do
        local r = reagents[i]
        if type(r) == "table" and type(r.name) == "string" and r.name ~= "" then
            local tok = string.format("%s x%d", r.name, tonumber(r.count) or 1)
            parts[#parts + 1] = (q ~= "" and r.name:lower():find(q, 1, true)) and ("|cffffd700" .. tok .. "|r") or tok
        end
    end
    return table.concat(parts, ", ")
end
function NS.FormatCrafterRow(e)
    if type(e) ~= "table" then return "" end
    local ind, dn = NS.FormatStatusIndicator(e.status, e.isSpotlight), e.displayName or (NS.FormatDisplayName and NS.FormatDisplayName(e.name)) or tostring(e.name or "")
    local hasProg = (tonumber(e.profTotalCount) or 0) > 0 and (tonumber(e.profLearnedCount) or 0) > 0
    local pctVal = hasProg and (tonumber(e.profProgressPct) or 0) or nil
    if e.isOffline or e.status == "offline" then
        local offPct = pctVal and string.format(" (%.1f%%)", pctVal) or ""
        return string.format("%s |cff777777%s%s  %s|r", ind, dn, offPct, (e.isTradeOffline or (type(e.crafter) == "table" and e.crafter.source == "trade")) and "Offline (Trade)" or "Offline")
    end
    local prefStar = (e.isPreferred and type(NS.FormatRecommendedStar) == "function") and (" " .. NS.FormatRecommendedStar(13)) or ""
    local pctTag = pctVal and string.format(" |cff7dd3fc%.1f%%|r", pctVal) or ""
    local stockTag = ""
    if (tonumber(e.stockQty) or 0) > 0 then
        local sp = (type(e.stockPrice) == "string" and e.stockPrice ~= "") and (" - " .. e.stockPrice) or ""
        stockTag = string.format(" |cff22c55e[Stock: %d%s]|r", tonumber(e.stockQty), sp)
    end
    if e.status == "trade" then
        return string.format("%s |cffffd27f%s|r%s%s  |cfff59e0bSeen in Trade|r  |cff64748bRight-click to whisper|r", ind, dn, prefStar, pctTag)
    end
    local note = (e.spotlight and type(e.spotlight.note) == "string" and e.spotlight.note ~= "") and (" |cffffd100(" .. e.spotlight.note .. ")|r") or ""
    return string.format("%s |cffffffff%s|r%s%s%s%s  |cff94a3b8%s|r  |cff64748bRight-click to whisper|r", ind, dn, prefStar, pctTag, stockTag, note, e.locationText or "Online")
end

-- Draggable Minimap Button & Taint-Free ChatEdit_InsertLink Hook
local minimapButton, linkHookInstalled = nil, false
local function getSavedMinimapAngle()
    return (type(ZTYellowPagesDB) == "table" and type(ZTYellowPagesDB.settings) == "table" and type(ZTYellowPagesDB.settings.minimapAngle) == "number")
        and ZTYellowPagesDB.settings.minimapAngle or 220
end
function NS.UpdateMinimapButtonPosition(angle)
    if not minimapButton or type(Minimap) ~= "table" then return false end
    local deg = tonumber(angle) or getSavedMinimapAngle()
    call(minimapButton, "ClearAllPoints")
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(math.rad(deg)) * 80, math.sin(math.rad(deg)) * 80)
    minimapButton._angle = deg; return true
end
function NS.ApplyMinimapVisibility()
    local s = (type(NS.GetSettings) == "function" and NS.GetSettings()) or (type(ZTYellowPagesDB) == "table" and ZTYellowPagesDB.settings) or {}
    local show = (s.showMinimap ~= false)
    call(minimapButton or NS.MinimapButton or _G.ZTYellowPagesMinimapButton, show and "Show" or "Hide")
    return show
end

function NS.BuildMinimapButton(forceRebuild)
    if type(Minimap) ~= "table" then return nil end
    if minimapButton and not forceRebuild then NS.UpdateMinimapButtonPosition(getSavedMinimapAngle()); return minimapButton end
    local btn = CreateFrame("Button", "ZTYellowPagesMinimapButton", Minimap)
    btn:SetSize(32, 32); call(btn, "SetFrameStrata", "MEDIUM"); call(btn, "SetFrameLevel", 8)
    btn:SetMovable(true); btn:EnableMouse(true); btn:RegisterForDrag("LeftButton")
    call(btn, "RegisterForClicks", "LeftButtonUp", "RightButtonUp")
    call(btn, "SetHighlightTexture", "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    btn.bg = makeIcon(btn, 22, "Interface\\Minimap\\UI-Minimap-Background", nil, "CENTER", btn, "CENTER", 0, 0, "BACKGROUND")
    btn.icon = makeIcon(btn, 20, NS.ICON_TEXTURE or "Interface\\AddOns\\zt-yellow-pages\\Media\\Icon", true, "CENTER", btn, "CENTER", 0, 0, "ARTWORK")
    if btn.icon and type(btn.CreateMaskTexture) == "function" and type(btn.icon.AddMaskTexture) == "function" then
        pcall(function()
            local mask = btn:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(btn.icon)
            btn.icon:AddMaskTexture(mask)
            btn.iconMask = mask
        end)
    end
    btn.border = makeIcon(btn, 54, "Interface\\Minimap\\MiniMap-TrackingBorder", nil, "TOPLEFT", btn, "TOPLEFT", -2, 2, "OVERLAY")

    btn:SetScript("OnClick", function(_, mb)
        if mb == "RightButton" then
            local res = NS.TriggerManualSync and NS.TriggerManualSync()
            if res then printMsg("Synced shard " .. tostring(res.shardKey) .. " (" .. tostring(res.scannedPackets) .. " delta packet(s) queued).") end
        elseif NS.ToggleUI then NS.ToggleUI() end
    end)
    btn:SetScript("OnDragStart", function(self)
        self._isDragging = true
        self:SetScript("OnUpdate", function()
            if type(GetCursorPosition) ~= "function" or type(Minimap.GetCenter) ~= "function" then return end
            local cx, cy = GetCursorPosition()
            local sc = call(Minimap, "GetEffectiveScale") or 1; if sc == 0 then sc = 1 end
            local mx, my = Minimap:GetCenter()
            if mx and my then
                local deg = math.deg(math.atan2((cy / sc) - my, (cx / sc) - mx))
                if NS.EnsureDB then NS.EnsureDB() end
                ZTYellowPagesDB = type(ZTYellowPagesDB) == "table" and ZTYellowPagesDB or {}
                ZTYellowPagesDB.settings = type(ZTYellowPagesDB.settings) == "table" and ZTYellowPagesDB.settings or {}
                ZTYellowPagesDB.settings.minimapAngle = deg; NS.UpdateMinimapButtonPosition(deg)
            end
        end)
    end)
    btn:SetScript("OnDragStop", function(self) self._isDragging = false; self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnEnter", function(self)
        if type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("|cffffd100ZT Yellow Pages|r")
            for _, ln in ipairs({
                { "Shard: " .. ((NS.FormatShardLabel and NS.FormatShardLabel()) or "Normal - Horde"), 0.80, 0.84, 0.90 },
                { "Left-Click: Toggle Directory", 0.95, 0.80, 0.25 }, { "Right-Click: Sync Directory", 0.45, 0.85, 0.60 },
                { "Drag: Move Button", 0.60, 0.65, 0.72 },
            }) do GameTooltip:AddLine(ln[1], ln[2], ln[3], ln[4]) end
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", hideTooltip)
    minimapButton, NS.MinimapButton = btn, btn
    NS.UpdateMinimapButtonPosition(getSavedMinimapAngle()); NS.ApplyMinimapVisibility(); return btn
end

function NS.HandleInsertedLink(link)
    local mf = NS.MainFrame
    if type(link) == "string" and link ~= "" and mf and mf.linkerPanel and mf.linkerPanel:IsShown() and mf.linkerRecipeBox and NS.UIState.linkerRecipeFocused then
        mf.linkerRecipeBox:SetText(link); return true
    end
    return false
end

function NS.InstallLinkHook()
    if linkHookInstalled then return true end
    if type(hooksecurefunc) == "function" and type(ChatEdit_InsertLink) == "function" then
        if pcall(hooksecurefunc, "ChatEdit_InsertLink", function(link) NS.HandleInsertedLink(link) end) then linkHookInstalled = true; return true end
    elseif type(ChatEdit_InsertLink) == "function" then
        local orig = ChatEdit_InsertLink
        ChatEdit_InsertLink = function(link, ...) if NS.HandleInsertedLink(link) then return true end; return orig(link, ...) end
        linkHookInstalled = true; return true
    end
    return false
end

local function registerEscapeClose(name)
    if type(UISpecialFrames) ~= "table" then return false end
    for i = 1, #UISpecialFrames do if UISpecialFrames[i] == name then return true end end
    UISpecialFrames[#UISpecialFrames + 1] = name; return true
end

NS._UI = {
    trim = trim, nowTime = nowTime, printMsg = printMsg, call = call, hideTooltip = hideTooltip,
    place = place, addText = addText, makeBtn = makeBtn, makeBox = makeBox, makeIcon = makeIcon,
    makeDropdown = makeDropdown, attachLabelHelpers = attachLabelHelpers, SEARCH_SCOPE_LABELS = SEARCH_SCOPE_LABELS,
    normalizeSearchScope = normalizeSearchScope, formatScopeButtonLabel = formatScopeButtonLabel,
    normalizeQualityFilter = normalizeQualityFilter, formatQualityButtonLabel = formatQualityButtonLabel,
    getBackdropTemplate = getBackdropTemplate, getSecureBackdropTemplate = getSecureBackdropTemplate,
    setTextureColor = setTextureColor, updateBackdropColors = updateBackdropColors, createColorBar = createColorBar,
    addDivider = addDivider, applyFlatButtonVisuals = applyFlatButtonVisuals, setButtonEnabled = setButtonEnabled,
    registerEscapeClose = registerEscapeClose, ICON_STAR = ICON_STAR,
}
return NS
