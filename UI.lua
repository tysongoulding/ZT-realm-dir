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
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[ZT-realm-dir]|r " .. tostring(text))
    elseif type(print) == "function" then
        print("[ZT-realm-dir] " .. tostring(text))
    end
end

-- ============================================================================
-- Design System Constants (ElvUI / WoW Eternity Dark-Slate + Warm Gold/Amber)
-- ============================================================================

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local ICON_DROPDOWN = "|TInterface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up:12:12:0:0|t"
local ICON_STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12:0:0|t"

local PROFESSION_ICONS = {
    All            = "Interface\\Icons\\INV_Misc_Book_09",
    Alchemy        = "Interface\\Icons\\Trade_Alchemy",
    Blacksmithing  = "Interface\\Icons\\Trade_BlackSmithing",
    Enchanting     = "Interface\\Icons\\Trade_Engraving",
    Engineering    = "Interface\\Icons\\Trade_Engineering",
    Leatherworking = "Interface\\Icons\\Trade_LeatherWorking",
    Tailoring      = "Interface\\Icons\\Trade_Tailoring",
    Cooking        = "Interface\\Icons\\INV_Misc_Food_15",
}
NS.PROFESSION_ICONS = PROFESSION_ICONS

local THEME = {
    -- Window & Surfaces
    windowBg            = { 0.04, 0.05, 0.09, 0.96 },
    windowBorder        = { 0.18, 0.23, 0.34, 1.00 },
    headerBg            = { 0.06, 0.08, 0.13, 1.00 },
    headerBorder        = { 0.15, 0.20, 0.30, 1.00 },
    cardBg              = { 0.07, 0.09, 0.15, 0.96 },
    cardBorder          = { 0.17, 0.22, 0.33, 1.00 },
    cardHoverBg         = { 0.10, 0.14, 0.22, 0.98 },
    cardMutedBg         = { 0.05, 0.07, 0.11, 0.85 },
    cardMutedBorder     = { 0.13, 0.17, 0.26, 0.90 },
    insetBg             = { 0.03, 0.04, 0.07, 0.98 },
    insetBorder         = { 0.18, 0.24, 0.36, 1.00 },
    searchBg            = { 0.02, 0.03, 0.05, 0.98 },
    menuBg              = { 0.05, 0.07, 0.12, 0.98 },
    divider             = { 0.16, 0.21, 0.32, 0.90 },

    -- Warm Gold / Amber Accents
    goldAccent          = { 0.95, 0.72, 0.12, 1.00 },
    goldBar             = { 0.96, 0.76, 0.16, 1.00 },
    goldBorder          = { 0.90, 0.72, 0.22, 0.90 },
    goldFocusBorder     = { 0.95, 0.74, 0.16, 1.00 },

    -- Button Styles
    btnDefaultBg        = { 0.09, 0.12, 0.18, 0.95 },
    btnDefaultBorder    = { 0.20, 0.26, 0.38, 1.00 },
    btnDefaultHoverBg   = { 0.14, 0.18, 0.28, 1.00 },

    btnPrimaryBg        = { 0.76, 0.54, 0.10, 0.95 },
    btnPrimaryBorder    = { 0.98, 0.80, 0.26, 1.00 },
    btnPrimaryHoverBg   = { 0.88, 0.65, 0.14, 1.00 },

    btnNavBg            = { 0.06, 0.08, 0.13, 0.90 },
    btnNavBorder        = { 0.10, 0.13, 0.20, 0.45 },
    btnNavHoverBg       = { 0.11, 0.15, 0.23, 1.00 },
    btnNavActiveBg      = { 0.12, 0.16, 0.25, 1.00 },
    btnNavActiveBorder  = { 0.24, 0.30, 0.44, 0.90 },

    btnPillBg           = { 0.08, 0.11, 0.17, 0.95 },
    btnPillBorder       = { 0.18, 0.24, 0.35, 1.00 },
    btnPillHoverBg      = { 0.13, 0.17, 0.26, 1.00 },
    btnPillActiveBg     = { 0.08, 0.34, 0.22, 0.95 },
    btnPillActiveBorder = { 0.18, 0.72, 0.45, 1.00 },
    btnPillActiveHover  = { 0.11, 0.42, 0.28, 1.00 },
    btnDisabledBg       = { 0.07, 0.09, 0.13, 0.60 },
    btnDisabledBorder   = { 0.13, 0.17, 0.24, 0.60 },

    btnGhostBg          = { 0.00, 0.00, 0.00, 0.00 },
    btnGhostBorder      = { 0.00, 0.00, 0.00, 0.00 },
    btnGhostHoverBg     = { 0.12, 0.16, 0.26, 0.85 },

    btnCloseBg          = { 0.10, 0.13, 0.20, 0.95 },
    btnCloseBorder      = { 0.20, 0.26, 0.38, 1.00 },
    btnCloseHoverBg     = { 0.68, 0.16, 0.20, 1.00 },
    btnCloseHoverBorder = { 0.92, 0.30, 0.34, 1.00 },

    -- Rows & Status Dots
    rowEvenBg           = { 0.05, 0.07, 0.12, 0.80 },
    rowOddBg            = { 0.08, 0.10, 0.16, 0.80 },
    rowHoverBg          = { 0.12, 0.16, 0.25, 0.95 },
    rowSelectedBg       = { 0.13, 0.18, 0.29, 0.98 },

    statusOnline        = { 0.10, 0.85, 0.42, 1.00 },
    statusTrade         = { 0.95, 0.68, 0.14, 1.00 },
    statusOffline       = { 0.45, 0.50, 0.58, 1.00 },

    -- Sleek Right-Aligned Scrollbar
    scrollTrackBg       = { 0.08, 0.11, 0.18, 0.85 },
    scrollTrackBorder   = { 0.14, 0.19, 0.30, 0.90 },
    scrollThumb         = { 0.98, 0.80, 0.18, 0.95 },
    scrollThumbHover    = { 1.00, 0.88, 0.34, 1.00 },
}
NS.Theme = THEME

local function getBackdropTemplate()
    if BackdropTemplateMixin then
        return "BackdropTemplate"
    end
    return nil
end

local function setTextureColor(tex, color)
    if not tex or type(color) ~= "table" then
        return
    end
    local r, g, b, a = color[1] or 0, color[2] or 0, color[3] or 0, color[4]
    if a == nil then
        a = 1
    end
    if type(tex.SetColorTexture) == "function" then
        tex:SetColorTexture(r, g, b, a)
    elseif type(tex.SetTexture) == "function" then
        tex:SetTexture(r, g, b, a)
    end
    tex._color = { r, g, b, a }
end

local function updateBackdropColors(frame, bg, border)
    if not frame then
        return
    end
    if bg then
        frame._bgColor = bg
    end
    if border then
        frame._borderColor = border
    end
    if type(frame.SetBackdrop) == "function" then
        if bg and type(frame.SetBackdropColor) == "function" then
            frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] == nil and 1 or bg[4])
        end
        if border and type(frame.SetBackdropBorderColor) == "function" then
            frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] == nil and 1 or border[4])
        end
    elseif frame._fallbackBg and bg then
        setTextureColor(frame._fallbackBg, bg)
    end
end

local function applyBackdrop(frame, bg, border)
    if not frame then
        return frame
    end
    frame._bgColor = bg
    frame._borderColor = border

    if type(frame.SetBackdrop) == "function" then
        if not frame._backdropApplied then
            frame:SetBackdrop({
                bgFile = WHITE8X8,
                edgeFile = WHITE8X8,
                tile = false,
                edgeSize = 1,
                insets = { left = 0, right = 0, top = 0, bottom = 0 },
            })
            frame._backdropApplied = true
        end
        updateBackdropColors(frame, bg, border)
    elseif type(frame.CreateTexture) == "function" then
        if not frame._fallbackBg then
            local tex = frame:CreateTexture(nil, "BACKGROUND")
            if tex then
                if type(tex.SetAllPoints) == "function" then
                    tex:SetAllPoints(frame)
                end
                frame._fallbackBg = tex
            end
        end
        if frame._fallbackBg and bg then
            setTextureColor(frame._fallbackBg, bg)
        end
    end
    return frame
end

local function createColorBar(parent, layer, color)
    if not parent or type(parent.CreateTexture) ~= "function" then
        return nil
    end
    local tex = parent:CreateTexture(nil, layer or "ARTWORK")
    if tex then
        setTextureColor(tex, color)
    end
    return tex
end

local function applyFlatButtonVisuals(btn)
    if not btn then
        return
    end
    local style = btn._style or "default"
    local hovered = btn._hovered == true
    local enabled = btn._enabled ~= false
    local active = btn._isActive == true

    if not enabled then
        updateBackdropColors(btn, THEME.btnDisabledBg, THEME.btnDisabledBorder)
        if btn.accentBar and type(btn.accentBar.Hide) == "function" then
            btn.accentBar:Hide()
        end
        return
    end

    if style == "primary" then
        updateBackdropColors(
            btn,
            hovered and THEME.btnPrimaryHoverBg or THEME.btnPrimaryBg,
            THEME.btnPrimaryBorder
        )
    elseif style == "nav" then
        if active then
            updateBackdropColors(btn, THEME.btnNavActiveBg, THEME.btnNavActiveBorder)
            if btn.accentBar and type(btn.accentBar.Show) == "function" then
                btn.accentBar:Show()
            end
        else
            updateBackdropColors(
                btn,
                hovered and THEME.btnNavHoverBg or THEME.btnNavBg,
                hovered and THEME.cardBorder or THEME.btnNavBorder
            )
            if btn.accentBar and type(btn.accentBar.Hide) == "function" then
                btn.accentBar:Hide()
            end
        end
    elseif style == "pill" then
        if active then
            updateBackdropColors(
                btn,
                hovered and THEME.btnPillActiveHover or THEME.btnPillActiveBg,
                THEME.btnPillActiveBorder
            )
        else
            updateBackdropColors(
                btn,
                hovered and THEME.btnPillHoverBg or THEME.btnPillBg,
                hovered and THEME.goldBorder or THEME.btnPillBorder
            )
        end
    elseif style == "close" then
        updateBackdropColors(
            btn,
            hovered and THEME.btnCloseHoverBg or THEME.btnCloseBg,
            hovered and THEME.btnCloseHoverBorder or THEME.btnCloseBorder
        )
    elseif style == "ghost" then
        updateBackdropColors(
            btn,
            hovered and THEME.btnGhostHoverBg or (active and THEME.btnNavActiveBg or THEME.btnGhostBg),
            THEME.btnGhostBorder
        )
    else
        -- "default"
        updateBackdropColors(
            btn,
            hovered and THEME.btnDefaultHoverBg or (active and THEME.btnNavActiveBg or THEME.btnDefaultBg),
            (hovered or active) and THEME.goldBorder or THEME.btnDefaultBorder
        )
    end
end

local function createFlatButton(parent, w, h, style)
    local btn = CreateFrame("Button", nil, parent, getBackdropTemplate())
    btn:SetSize(w, h)
    btn._style = style or "default"
    btn._enabled = true
    btn._hovered = false
    btn._isActive = false
    btn._labelText = ""

    applyBackdrop(btn, THEME.btnDefaultBg, THEME.btnDefaultBorder)

    local fontObj = (style == "primary") and "GameFontHighlight" or "GameFontHighlightSmall"
    btn.label = btn:CreateFontString(nil, "OVERLAY", fontObj)
    if style == "nav" then
        btn.accentBar = createColorBar(btn, "OVERLAY", THEME.goldBar)
        if btn.accentBar then
            btn.accentBar:SetSize(3, h)
            btn.accentBar:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
            btn.accentBar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
            btn.accentBar:Hide()
        end

        if type(btn.CreateTexture) == "function" then
            btn.icon = btn:CreateTexture(nil, "ARTWORK")
            if btn.icon then
                btn.icon:SetSize(16, 16)
                btn.icon:SetPoint("LEFT", btn, "LEFT", 10, 0)
                if type(btn.icon.SetTexCoord) == "function" then
                    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                end
            end
        end

        btn.label:SetPoint("LEFT", btn, "LEFT", 32, 0)
        btn.label:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
        if type(btn.label.SetJustifyH) == "function" then
            btn.label:SetJustifyH("LEFT")
        end
    else
        btn.label:SetPoint("CENTER", btn, "CENTER", 0, 0)
        if type(btn.label.SetJustifyH) == "function" then
            btn.label:SetJustifyH("CENTER")
        end
    end

    if type(btn.label.SetShadowOffset) == "function" then
        btn.label:SetShadowOffset(1, -1)
    end

    function btn:SetText(text)
        local s = tostring(text or "")
        self._labelText = s
        if self.label and type(self.label.SetText) == "function" then
            self.label:SetText(s)
        end
    end

    function btn:GetText()
        if self._labelText ~= nil then
            return self._labelText
        end
        if self.label and type(self.label.GetText) == "function" then
            return self.label:GetText() or ""
        end
        return ""
    end

    function btn:SetIcon(texturePath)
        if self.icon and type(self.icon.SetTexture) == "function" then
            self.icon:SetTexture(texturePath)
            if type(self.icon.SetTexCoord) == "function" then
                self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
        end
        self._iconTexture = texturePath
    end

    function btn:SetActive(active)
        self._isActive = (active == true)
        applyFlatButtonVisuals(self)
    end

    function btn:SetActiveStyle(active)
        self:SetActive(active)
    end

    btn:SetScript("OnEnter", function(self)
        self._hovered = true
        applyFlatButtonVisuals(self)
    end)
    btn:SetScript("OnLeave", function(self)
        self._hovered = false
        applyFlatButtonVisuals(self)
    end)

    applyFlatButtonVisuals(btn)
    return btn
end

local function createModernInput(parent, w, h, placeholder, opts)
    opts = type(opts) == "table" and opts or {}
    local eb = CreateFrame("EditBox", nil, parent, getBackdropTemplate())
    eb:SetSize(w, h)
    eb:SetAutoFocus(false)
    if type(eb.SetFontObject) == "function" then
        eb:SetFontObject("GameFontHighlightSmall")
    end
    if type(eb.SetTextInsets) == "function" then
        eb:SetTextInsets(8, opts.rightInset or 8, 0, 0)
    end

    if not opts.borderless then
        applyBackdrop(eb, THEME.insetBg, THEME.insetBorder)
    end

    if type(placeholder) == "string" and placeholder ~= "" then
        eb.placeholder = eb:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        eb.placeholder:SetPoint("LEFT", eb, "LEFT", 8, 0)
        eb.placeholder:SetPoint("RIGHT", eb, "RIGHT", -(opts.rightInset or 8), 0)
        if type(eb.placeholder.SetJustifyH) == "function" then
            eb.placeholder:SetJustifyH("LEFT")
        end
        eb.placeholder:SetText("|cff64748b" .. placeholder .. "|r")
    end

    function eb:UpdatePlaceholder()
        if not self.placeholder then
            return
        end
        local txt = self:GetText() or ""
        if txt == "" then
            self.placeholder:Show()
        else
            self.placeholder:Hide()
        end
    end

    eb:SetScript("OnEditFocusGained", function(self)
        if opts.focusFrame then
            updateBackdropColors(opts.focusFrame, nil, THEME.goldFocusBorder)
        elseif not opts.borderless then
            updateBackdropColors(self, nil, THEME.goldFocusBorder)
        end
        if type(self._onFocusGained) == "function" then
            self._onFocusGained(self)
        end
    end)

    eb:SetScript("OnEditFocusLost", function(self)
        if opts.focusFrame then
            updateBackdropColors(opts.focusFrame, nil, THEME.insetBorder)
        elseif not opts.borderless then
            updateBackdropColors(self, nil, THEME.insetBorder)
        end
        if type(self._onFocusLost) == "function" then
            self._onFocusLost(self)
        end
    end)

    eb:SetScript("OnEscapePressed", function(self)
        if type(self.ClearFocus) == "function" then
            self:ClearFocus()
        end
    end)

    eb:SetScript("OnEnterPressed", function(self)
        if type(self.ClearFocus) == "function" then
            self:ClearFocus()
        end
    end)

    eb:SetScript("OnTextChanged", function(self, isUserInput)
        self:UpdatePlaceholder()
        if type(self._onTextChanged) == "function" then
            self._onTextChanged(self, isUserInput)
        end
    end)

    eb:UpdatePlaceholder()
    return eb
end

local function createElevatedCard(parent, w, h, accentMode, frameType)
    local card = CreateFrame(frameType or "Frame", nil, parent, getBackdropTemplate())
    card:SetSize(w, h)
    applyBackdrop(card, THEME.cardBg, THEME.cardBorder)
    card._accentMode = accentMode

    if accentMode == "top" then
        card.accentBar = createColorBar(card, "OVERLAY", THEME.goldAccent)
        if card.accentBar then
            card.accentBar:SetHeight(2)
            card.accentBar:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
            card.accentBar:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -1)
        end
    elseif accentMode == "left" then
        card.accentBar = createColorBar(card, "OVERLAY", THEME.goldBar)
        if card.accentBar then
            card.accentBar:SetWidth(3)
            card.accentBar:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
            card.accentBar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
        end
    end

    return card
end

local function createSleekScrollbar(parent, onValueChanged)
    local sb = CreateFrame("Slider", nil, parent, getBackdropTemplate())
    sb:SetWidth(6)
    sb:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -4)
    sb:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -4, 4)
    if type(sb.SetOrientation) == "function" then
        sb:SetOrientation("VERTICAL")
    end
    if type(sb.SetValueStep) == "function" then
        sb:SetValueStep(1)
    end
    if type(sb.SetObeyStepOnDrag) == "function" then
        sb:SetObeyStepOnDrag(true)
    end
    if type(sb.SetMinMaxValues) == "function" then
        sb:SetMinMaxValues(0, 0)
    end
    if type(sb.SetValue) == "function" then
        sb:SetValue(0)
    end
    if type(sb.EnableMouse) == "function" then
        sb:EnableMouse(true)
    end
    if type(parent.GetFrameLevel) == "function" and type(sb.SetFrameLevel) == "function" then
        sb:SetFrameLevel((tonumber(parent:GetFrameLevel()) or 1) + 4)
    end

    applyBackdrop(sb, THEME.scrollTrackBg, THEME.scrollTrackBorder)

    local thumb = nil
    if type(sb.SetThumbTexture) == "function" then
        thumb = sb:SetThumbTexture(WHITE8X8)
    end
    if not thumb and type(sb.GetThumbTexture) == "function" then
        thumb = sb:GetThumbTexture()
    end
    if not thumb and type(sb.CreateTexture) == "function" then
        thumb = sb:CreateTexture(nil, "OVERLAY")
        if thumb and type(thumb.SetTexture) == "function" then
            thumb:SetTexture(WHITE8X8)
        end
    end
    sb.thumb = thumb

    local function applyThumbColor(color)
        if not sb.thumb or type(color) ~= "table" then
            return
        end
        local r = color[1] or 0.98
        local g = color[2] or 0.80
        local b = color[3] or 0.18
        local a = color[4] == nil and 0.95 or color[4]
        if type(sb.thumb.SetVertexColor) == "function" then
            sb.thumb:SetVertexColor(r, g, b, a)
        elseif type(sb.thumb.SetColorTexture) == "function" then
            sb.thumb:SetColorTexture(r, g, b, a)
        end
        sb.thumb._color = { r, g, b, a }
        sb._thumbColor = { r, g, b, a }
    end

    if sb.thumb and type(sb.thumb.SetSize) == "function" then
        sb.thumb:SetSize(6, 28)
    end
    applyThumbColor(THEME.scrollThumb)

    sb._updating = false
    sb._hovered = false
    sb._minVal = 0
    sb._maxVal = 0

    sb:SetScript("OnEnter", function(self)
        self._hovered = true
        applyThumbColor(THEME.scrollThumbHover)
    end)
    sb:SetScript("OnLeave", function(self)
        self._hovered = false
        applyThumbColor(THEME.scrollThumb)
    end)
    sb:SetScript("OnValueChanged", function(self, value)
        if self._updating then
            return
        end
        local stepped = math.floor((tonumber(value) or 0) + 0.5)
        if stepped < self._minVal then
            stepped = self._minVal
        elseif stepped > self._maxVal then
            stepped = self._maxVal
        end
        if type(onValueChanged) == "function" then
            onValueChanged(stepped)
        end
    end)

    function sb:UpdateState(totalItems, visibleRows, currentOffset)
        local total = tonumber(totalItems) or 0
        local visible = math.max(1, tonumber(visibleRows) or 1)
        local maxOffset = math.max(0, total - visible)
        local clamped = math.max(0, math.min(tonumber(currentOffset) or 0, maxOffset))
        self._minVal = 0
        self._maxVal = maxOffset

        if total <= visible then
            self._updating = true
            if type(self.SetMinMaxValues) == "function" then
                self:SetMinMaxValues(0, 0)
            end
            if type(self.SetValue) == "function" then
                self:SetValue(0)
            end
            self._updating = false
            self:Hide()
            return false
        end

        local trackH = (type(self.GetHeight) == "function" and tonumber(self:GetHeight())) or 0
        if trackH <= 0 then
            local parentH = (parent and type(parent.GetHeight) == "function" and tonumber(parent:GetHeight())) or 160
            trackH = math.max(24, parentH - 8)
        end
        local thumbH = math.max(22, math.min(trackH, math.floor((trackH * (visible / total)) + 0.5)))
        if self.thumb then
            if type(self.thumb.SetSize) == "function" then
                self.thumb:SetSize(6, thumbH)
            elseif type(self.thumb.SetHeight) == "function" then
                self.thumb:SetHeight(thumbH)
            end
        end
        applyThumbColor(self._hovered and THEME.scrollThumbHover or THEME.scrollThumb)

        self._updating = true
        if type(self.SetMinMaxValues) == "function" then
            self:SetMinMaxValues(0, maxOffset)
        end
        if type(self.SetValue) == "function" then
            self:SetValue(clamped)
        end
        self._updating = false
        self:Show()
        return true
    end

    sb:Hide()
    return sb
end

NS.ApplyBackdrop = applyBackdrop
NS.CreateFlatButton = createFlatButton
NS.CreateModernInput = createModernInput
NS.CreateElevatedCard = createElevatedCard
NS.CreateSleekScrollbar = createSleekScrollbar

-- ============================================================================
-- Whisper, Status, Location & Formatting Helpers
-- ============================================================================

function NS.BuildWhisperText(crafterName, recipeName)
    local target = tostring(crafterName or "")
    local recipe = (type(recipeName) == "string" and recipeName ~= "") and recipeName or "an item"
    return string.format("/w %s Hey, saw you can craft %s (via ZT-realm-dir)", target, recipe)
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
        if crafter.tradeExpired ~= true and (crafter.tradeSeen or 0) > 0 and age <= NS.TRADE_WINDOW then
            return "trade", 2
        end
        return "offline", 3
    end

    if crafter.online == false then
        return "offline", 3
    end

    local age = currentTime - (crafter.lastSeen or 0)
    local onlineWindow = (type(NS.GetEffectiveOnlineWindow) == "function" and NS.GetEffectiveOnlineWindow()) or NS.ONLINE_WINDOW
    if crafter.lastSeen and crafter.lastSeen > 0 and age <= onlineWindow then
        return "online", 1
    end
    return "offline", 3
end

function NS.FormatStatusIndicator(status, spotlight)
    local tag
    if status == "online" then
        tag = "|cff22c55e[Online]|r"
    elseif status == "trade" then
        tag = "|cfff59e0b[Trade]|r"
    else
        tag = "|cff64748b[Offline]|r"
    end

    if spotlight then
        return ICON_STAR .. " " .. tag
    end
    return tag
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
        local offLabel = (entry.isTradeOffline or (type(entry.crafter) == "table" and entry.crafter.source == "trade"))
            and "Offline (Trade)" or "Offline"
        return string.format("%s |cff777777%s  %s|r", indicator, displayName, offLabel)
    elseif entry.status == "trade" then
        return string.format("%s |cffffd27f%s|r  |cfff59e0bSeen in Trade|r  |cff64748bRight-click to whisper|r", indicator, displayName)
    else
        local loc = entry.locationText or "Online"
        local notePart = ""
        if entry.spotlight and type(entry.spotlight.note) == "string" and entry.spotlight.note ~= "" then
            notePart = " |cffffd100(" .. entry.spotlight.note .. ")|r"
        end
        return string.format("%s |cffffffff%s|r%s  |cff94a3b8%s|r  |cff64748bRight-click to whisper|r", indicator, displayName, notePart, loc)
    end
end

-- ============================================================================
-- Unified Directory Query Engine (Players, Recipes & Crafting Materials)
-- ============================================================================

local SORT_MODES = { "online_first", "closest", "alpha" }
local SORT_LABELS = {
    online_first = "Sort: Online First",
    closest      = "Sort: Closest",
    alpha        = "Sort: A-Z",
}

NS.SEARCH_SCOPES = { "all", "recipes", "players", "materials" }

local SEARCH_SCOPE_LABELS = {
    all       = "All",
    recipes   = "Recipes",
    players   = "Players",
    materials = "Crafting Materials",
}

local VALID_SEARCH_SCOPES = {
    all       = true,
    recipes   = true,
    players   = true,
    materials = true,
}

local function formatScopeButtonLabel(scope)
    local lbl = SEARCH_SCOPE_LABELS[scope or "all"] or "All"
    return lbl .. " " .. ICON_DROPDOWN
end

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

NS.QUALITY_FILTERS = {
    { key = "all",       value = nil, label = "All",       color = "cbd5e1" },
    { key = "legendary", value = 5,   label = "Legendary", color = "ff8000" },
    { key = "epic",      value = 4,   label = "Epic",      color = "a335ee" },
    { key = "rare",      value = 3,   label = "Rare",      color = "0070dd" },
    { key = "uncommon",  value = 2,   label = "Uncommon",  color = "1eff00" },
    { key = "common",    value = 1,   label = "Common",    color = "ffffff" },
}

local QUALITY_FILTER_BY_KEY = {}
local QUALITY_FILTER_BY_VALUE = {}
for i = 1, #NS.QUALITY_FILTERS do
    local qf = NS.QUALITY_FILTERS[i]
    QUALITY_FILTER_BY_KEY[qf.key] = qf
    if qf.value ~= nil then
        QUALITY_FILTER_BY_VALUE[qf.value] = qf
    end
end

local function normalizeQualityFilter(val)
    if val == nil then
        return nil, QUALITY_FILTER_BY_KEY.all
    end
    if type(val) == "number" then
        local n = math.floor(val)
        local entry = QUALITY_FILTER_BY_VALUE[n]
        if entry then
            return entry.value, entry
        end
        return nil, QUALITY_FILTER_BY_KEY.all
    end
    if type(val) == "string" then
        local s = trim(val):lower()
        if s == "" or s == "all" then
            return nil, QUALITY_FILTER_BY_KEY.all
        end
        local num = tonumber(s)
        if num and QUALITY_FILTER_BY_VALUE[math.floor(num)] then
            local entry = QUALITY_FILTER_BY_VALUE[math.floor(num)]
            return entry.value, entry
        end
        if QUALITY_FILTER_BY_KEY[s] then
            return QUALITY_FILTER_BY_KEY[s].value, QUALITY_FILTER_BY_KEY[s]
        end
    end
    return nil, QUALITY_FILTER_BY_KEY.all
end

local function formatQualityButtonLabel(qVal)
    local _, entry = normalizeQualityFilter(qVal)
    local hex = (entry and entry.color) or "cbd5e1"
    local lbl = (entry and entry.label) or "All"
    return "|cff" .. hex .. lbl .. "|r " .. ICON_DROPDOWN
end

local RECIPE_VISIBLE_ROWS = 4
local CRAFTER_VISIBLE_ROWS = 3
NS.RECIPE_VISIBLE_ROWS = RECIPE_VISIBLE_ROWS
NS.CRAFTER_VISIBLE_ROWS = CRAFTER_VISIBLE_ROWS

local uiState = {
    query = "",
    searchScope = "all",
    selectedProfession = nil,
    selectedRecipe = nil,
    minLevel = 1,
    maxLevel = 60,
    qualityFilter = nil, -- nil = All, 5 = Legendary, 4 = Epic, 3 = Rare, 2 = Uncommon, 1 = Common
    onlineOnly = false, -- Default OFF so offline crafters stay visible and grayed out
    sortMode = "online_first",
    linkerOpen = false,
    adminOpen = false,
    settingsOpen = false,
    tipsOpen = false,
    tipsSubTab = "mine",
    tipsScrollOffset = 0,
    tipsAdminScrollOffset = 0,
    linkerRecipeFocused = false,
    _updatingLevelBoxes = false,
    recipeScrollOffset = 0,
    crafterScrollOffset = 0,
    lastFilterSig = nil,
    lastQueryResult = nil,
    lastCrafterRows = {},
    lastStatusRecipe = nil,
}

NS.UIState = uiState

function NS.GetSearchScope()
    return uiState.searchScope or "all"
end

local function sortCrafterRows(rows, sortMode)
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

local function lookupRecipeMeta(shard, recipeName)
    if type(recipeName) ~= "string" or recipeName == "" then
        return nil
    end
    local live = shard and shard.recipes and shard.recipes[recipeName] or nil
    if not live and shard and type(shard.recipes) == "table" then
        local targetLower = recipeName:lower()
        for rName, rMeta in pairs(shard.recipes) do
            if type(rMeta) == "table" and tostring(rName):lower() == targetLower then
                live = rMeta
                break
            end
        end
    end
    local cat = (type(NS.GetCatalogRecipe) == "function") and NS.GetCatalogRecipe(recipeName) or nil
    if not live and not cat then
        return nil
    end
    local liveMats = (live and type(live.reagents) == "table" and #live.reagents > 0) and live.reagents or nil
    local catMats = (cat and type(cat.reagents) == "table" and #cat.reagents > 0) and cat.reagents or nil
    return {
        name = (live and live.name) or (cat and cat.name) or recipeName,
        profession = (live and live.profession and live.profession ~= "" and live.profession) or (cat and cat.profession) or "",
        link = live and live.link or nil,
        reagents = liveMats or catMats or {},
        spellID = (live and live.spellID) or (cat and cat.spellID) or nil,
        itemID = (live and live.itemID) or (cat and cat.itemID) or nil,
        minSkill = (live and live.minSkill) or (cat and cat.minSkill) or 1,
        reqLevel = (live and live.reqLevel ~= nil and live.reqLevel) or (cat and cat.reqLevel) or 0,
        effectiveLevel = (live and live.effectiveLevel ~= nil and live.effectiveLevel) or (cat and cat.effectiveLevel) or 1,
        quality = (live and live.quality ~= nil and live.quality) or (cat and cat.quality) or 1,
        addedAt = (live and tonumber(live.addedAt)) or 0,
        isCatalog = (cat ~= nil),
    }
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
    local recipeMeta = lookupRecipeMeta(shard, targetRecipe)
    local recipeProf = recipeMeta and recipeMeta.profession or nil

    local onlineOnly = opts.onlineOnly == true
    local sortMode = opts.sortMode or "online_first"

    local minLevel = tonumber(opts.minLevel)
    local maxLevel = tonumber(opts.maxLevel)
    if minLevel == nil then
        minLevel = uiState.minLevel or 1
    end
    if maxLevel == nil then
        maxLevel = uiState.maxLevel or 60
    end
    minLevel = math.max(1, math.min(60, math.floor(minLevel)))
    maxLevel = math.max(1, math.min(60, math.floor(maxLevel)))
    if minLevel > maxLevel then
        minLevel, maxLevel = maxLevel, minLevel
    end
    local applyLevelFilter = (minLevel > 1 or maxLevel < 60)

    local qualityFilter
    if opts.quality ~= nil then
        qualityFilter = normalizeQualityFilter(opts.quality)
    elseif opts.qualityFilter ~= nil then
        qualityFilter = normalizeQualityFilter(opts.qualityFilter)
    else
        qualityFilter = uiState.qualityFilter
    end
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
                    local isTradeOffline = isOffline and (crafter.source == "trade")
                    if isOffline then
                        locationText = isTradeOffline and "Offline (Trade)" or "Offline"
                    end
                    local row = {
                        name = normName,
                        displayName = (NS.FormatDisplayName and NS.FormatDisplayName(normName)) or normName,
                        crafter = crafter,
                        status = status,
                        statusRank = statusRank,
                        isOnline = (status == "online"),
                        isTrade = (status == "trade"),
                        isTradeOffline = isTradeOffline,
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

    return sortCrafterRows(rows, sortMode)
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
                minLevel = opts.minLevel,
                maxLevel = opts.maxLevel,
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
    local filterProfLower = filterProf and filterProf:lower() or nil

    local onlineOnly = opts.onlineOnly == true
    local sortMode = opts.sortMode or "online_first"

    local minLevel = tonumber(opts.minLevel)
    local maxLevel = tonumber(opts.maxLevel)
    if minLevel == nil then
        minLevel = uiState.minLevel or 1
    end
    if maxLevel == nil then
        maxLevel = uiState.maxLevel or 60
    end
    minLevel = math.max(1, math.min(60, math.floor(minLevel)))
    maxLevel = math.max(1, math.min(60, math.floor(maxLevel)))
    if minLevel > maxLevel then
        minLevel, maxLevel = maxLevel, minLevel
    end
    local applyLevelFilter = (minLevel > 1 or maxLevel < 60)

    local qualityFilter
    if opts.quality ~= nil then
        qualityFilter = normalizeQualityFilter(opts.quality)
    elseif opts.qualityFilter ~= nil then
        qualityFilter = normalizeQualityFilter(opts.qualityFilter)
    else
        qualityFilter = uiState.qualityFilter
    end

    local playerMapID, playerX, playerY = 0, 0, 0
    if NS.GetPlayerLocation then
        playerMapID, playerX, playerY = NS.GetPlayerLocation()
    end

    -- 1. Single-pass index of all shard crafters by recipeLower for fast O(N) queries across 2,376+ recipes
    local craftersByRecipeLower = {}
    local crafterExtraRecipes = {}
    local spotlightCache = {}

    local function getCachedSpotlight(normName, profKey)
        local ck = normName .. "|" .. tostring(profKey or "")
        local cached = spotlightCache[ck]
        if cached ~= nil then
            return cached.isSpot, cached.entry
        end
        local isSpot, spotEntry = false, nil
        if NS.IsCrafterSpotlighted then
            isSpot, spotEntry = NS.IsCrafterSpotlighted(normName, profKey, currentTime)
        end
        spotlightCache[ck] = { isSpot = isSpot, entry = spotEntry }
        return isSpot, spotEntry
    end

    for normName, crafter in pairs(shard.crafters or {}) do
        if type(crafter) == "table" and type(crafter.recipes) == "table" then
            local status, statusRank = NS.GetCrafterStatus(crafter, currentTime)
            local isOffline = (status == "offline")
            if (not onlineOnly) or (not isOffline) then
                local sameZone, distance, locationText = NS.GetCrafterLocationInfo(crafter, playerMapID, playerX, playerY)
                local isTradeOffline = isOffline and (crafter.source == "trade")
                if isOffline then
                    locationText = isTradeOffline and "Offline (Trade)" or "Offline"
                end
                local displayName = (NS.FormatDisplayName and NS.FormatDisplayName(normName)) or normName
                local baseInfo = {
                    name = normName,
                    nameLower = normName:lower(),
                    displayName = displayName,
                    displayLower = displayName:lower(),
                    crafter = crafter,
                    status = status,
                    statusRank = statusRank,
                    isOnline = (status == "online"),
                    isTrade = (status == "trade"),
                    isTradeOffline = isTradeOffline,
                    isOffline = isOffline,
                    sameZone = sameZone,
                    distance = distance,
                    locationText = locationText,
                    canWhisper = not isOffline,
                    colorPrefix = isOffline and "|cff777777" or "|cffffffff",
                }
                for rName, enabled in pairs(crafter.recipes) do
                    if enabled then
                        local rk = tostring(rName):lower()
                        local bucket = craftersByRecipeLower[rk]
                        if not bucket then
                            bucket = {}
                            craftersByRecipeLower[rk] = bucket
                        end
                        bucket[#bucket + 1] = baseInfo
                        if not crafterExtraRecipes[rk] then
                            crafterExtraRecipes[rk] = {
                                name = tostring(rName),
                                profession = crafter.profession or "",
                                addedAt = crafter.lastSeen or 0,
                            }
                        end
                    end
                end
            end
        end
    end

    -- 2. Index live shard.recipes by lowercase key
    local liveRecipesByLower = {}
    for rName, rMeta in pairs(shard.recipes or {}) do
        if type(rMeta) == "table" then
            local displayName = (type(rMeta.name) == "string" and rMeta.name ~= "") and rMeta.name or tostring(rName)
            liveRecipesByLower[displayName:lower()] = rMeta
        end
    end

    -- 3. Merge full WoW: Forever RecipesCatalog (2,376 recipes) + live shard.recipes + crafter-only recipes
    local mergedList = {}
    local seenLower = {}

    if type(NS.BuildCatalogIndex) == "function" then
        local _, catalogList = NS.BuildCatalogIndex()
        for i = 1, #catalogList do
            local cat = catalogList[i]
            local rk = cat.key
            local live = liveRecipesByLower[rk]
            seenLower[rk] = true

            local prof = (live and live.profession and live.profession ~= "" and live.profession) or cat.profession or ""
            local useLiveMats = (live and type(live.reagents) == "table" and #live.reagents > 0)
            local reagents = useLiveMats and live.reagents or cat.reagents
            mergedList[#mergedList + 1] = {
                key = rk,
                name = (live and live.name and live.name ~= "" and live.name) or cat.name,
                profession = prof,
                link = live and live.link or nil,
                reagents = reagents,
                reagentsSearch = (not useLiveMats) and cat.reagentsSearch or nil,
                spellID = (live and live.spellID) or cat.spellID,
                itemID = (live and live.itemID) or cat.itemID,
                minSkill = (live and live.minSkill) or cat.minSkill or 1,
                reqLevel = (live and live.reqLevel ~= nil and live.reqLevel) or cat.reqLevel or 0,
                effectiveLevel = (live and live.effectiveLevel ~= nil and live.effectiveLevel) or cat.effectiveLevel or 1,
                quality = (live and live.quality ~= nil and live.quality) or cat.quality or 1,
                addedAt = (live and tonumber(live.addedAt)) or 0,
                isCatalog = true,
            }
        end
    end

    for rk, live in pairs(liveRecipesByLower) do
        if not seenLower[rk] then
            seenLower[rk] = true
            local name = (type(live.name) == "string" and live.name ~= "") and live.name or rk
            local liveReq = tonumber(live.reqLevel) or 0
            local liveEff = tonumber(live.effectiveLevel) or math.max(1, liveReq)
            mergedList[#mergedList + 1] = {
                key = rk,
                name = name,
                profession = live.profession or "",
                link = live.link,
                reagents = live.reagents or {},
                spellID = live.spellID,
                itemID = live.itemID,
                minSkill = live.minSkill or 1,
                reqLevel = liveReq,
                effectiveLevel = liveEff,
                quality = tonumber(live.quality) or 1,
                addedAt = tonumber(live.addedAt) or 0,
                isCatalog = false,
            }
        end
    end

    for rk, extra in pairs(crafterExtraRecipes) do
        if not seenLower[rk] then
            seenLower[rk] = true
            mergedList[#mergedList + 1] = {
                key = rk,
                name = extra.name,
                profession = extra.profession or "",
                link = nil,
                reagents = {},
                minSkill = 1,
                reqLevel = 0,
                effectiveLevel = 1,
                quality = 1,
                addedAt = tonumber(extra.addedAt) or 0,
                isCatalog = false,
            }
        end
    end

    -- 4. Filter, match & score all merged recipes
    local matchedPlayersMap = {}
    local results = {}
    local checkRecipes = (scope == "all" or scope == "recipes")
    local checkMaterials = (scope == "all" or scope == "materials")
    local checkPlayers = (scope == "all" or scope == "players")

    for i = 1, #mergedList do
        local rMeta = mergedList[i]
        local prof = rMeta.profession or ""
        local profLower = prof:lower()
        local profOk = (filterProfLower == nil) or (profLower == filterProfLower)
        local effLevel = tonumber(rMeta.effectiveLevel) or 1
        local levelOk = (not applyLevelFilter) or (effLevel >= minLevel and effLevel <= maxLevel)
        local recQuality = tonumber(rMeta.quality) or 1
        local qualityOk = (qualityFilter == nil) or (recQuality == qualityFilter)

        if profOk and levelOk and qualityOk then
            local rawCrafters = craftersByRecipeLower[rMeta.key]
            local hasAnyCrafter = (rawCrafters ~= nil and #rawCrafters > 0)

            -- If onlineOnly is true, skip recipes with 0 online/trade crafters immediately
            if (not onlineOnly) or hasAnyCrafter then
                local matchRecipe = false
                local matchMaterial = false
                local matchPlayer = false
                local matchedMaterialName = nil

                if q == "" then
                    matchRecipe = true
                else
                    -- 1. Match recipe name (and profession when scope == "all")
                    if checkRecipes then
                        if rMeta.key:find(q, 1, true) then
                            matchRecipe = true
                        elseif scope == "all" and profLower:find(q, 1, true) then
                            matchRecipe = true
                        end
                    end

                    -- 2. Match crafting material name
                    if checkMaterials and type(rMeta.reagents) == "table" and #rMeta.reagents > 0 then
                        local maybeMat = (not rMeta.reagentsSearch) or (rMeta.reagentsSearch:find(q, 1, true) ~= nil)
                        if maybeMat then
                            for j = 1, #rMeta.reagents do
                                local mat = rMeta.reagents[j]
                                if type(mat) == "table" and type(mat.name) == "string" and mat.name:lower():find(q, 1, true) then
                                    matchMaterial = true
                                    matchedMaterialName = mat.name
                                    break
                                end
                            end
                        end
                    end

                    -- 3. Match any player who crafts this recipe
                    if checkPlayers and hasAnyCrafter then
                        for j = 1, #rawCrafters do
                            local bc = rawCrafters[j]
                            if bc.nameLower:find(q, 1, true) or bc.displayLower:find(q, 1, true) then
                                matchPlayer = true
                            end
                        end
                    end
                end

                if matchRecipe or matchMaterial or matchPlayer then
                    local allCrafters = {}
                    local onlineCount = 0
                    local tradeCount = 0
                    local hasOnlineSpotlight = false

                    if hasAnyCrafter then
                        for j = 1, #rawCrafters do
                            local bc = rawCrafters[j]
                            local isSpot, spotEntry = getCachedSpotlight(bc.name, prof ~= "" and prof or bc.crafter.profession)
                            local row = {
                                name = bc.name,
                                displayName = bc.displayName,
                                crafter = bc.crafter,
                                status = bc.status,
                                statusRank = bc.statusRank,
                                isOnline = bc.isOnline,
                                isTrade = bc.isTrade,
                                isTradeOffline = bc.isTradeOffline,
                                isOffline = bc.isOffline,
                                isSpotlight = isSpot,
                                spotlight = spotEntry,
                                sameZone = bc.sameZone,
                                distance = bc.distance,
                                locationText = bc.locationText,
                                canWhisper = bc.canWhisper,
                                colorPrefix = bc.colorPrefix,
                            }
                            row.formattedText = NS.FormatCrafterRow(row)
                            allCrafters[#allCrafters + 1] = row

                            if row.isOnline then
                                onlineCount = onlineCount + 1
                                if row.isSpotlight then
                                    hasOnlineSpotlight = true
                                end
                            elseif row.isTrade then
                                tradeCount = tradeCount + 1
                            end
                            if matchPlayer and (bc.nameLower:find(q, 1, true) or bc.displayLower:find(q, 1, true)) then
                                matchedPlayersMap[row.name] = row
                            end
                        end
                        sortCrafterRows(allCrafters, sortMode)
                    end

                    results[#results + 1] = {
                        name = rMeta.name,
                        profession = prof,
                        link = rMeta.link,
                        spellID = rMeta.spellID,
                        itemID = rMeta.itemID,
                        minSkill = rMeta.minSkill or 1,
                        reqLevel = tonumber(rMeta.reqLevel) or 0,
                        effectiveLevel = effLevel,
                        quality = tonumber(rMeta.quality) or 1,
                        isCatalog = rMeta.isCatalog,
                        reagents = rMeta.reagents or {},
                        reagentsSummary = NS.FormatReagentsSummary(rMeta.reagents, checkMaterials and q or ""),
                        matchedMaterial = matchedMaterialName,
                        matchReasons = {
                            recipe = matchRecipe,
                            material = matchMaterial,
                            player = matchPlayer,
                        },
                        hasOnlineSpotlight = hasOnlineSpotlight,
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
        if a.hasOnlineSpotlight ~= b.hasOnlineSpotlight then
            return a.hasOnlineSpotlight
        end
        if a.onlineCount ~= b.onlineCount then
            return a.onlineCount > b.onlineCount
        end
        if a.tradeCount ~= b.tradeCount then
            return a.tradeCount > b.tradeCount
        end
        if a.totalCount ~= b.totalCount then
            return a.totalCount > b.totalCount
        end
        local aSkill = tonumber(a.minSkill) or 1
        local bSkill = tonumber(b.minSkill) or 1
        if aSkill ~= bSkill then
            return aSkill < bSkill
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
        minLevel = minLevel,
        maxLevel = maxLevel,
    }
end

-- ============================================================================
-- Modern 3-Column WoW UI (900 x 540 Dark-Slate + Warm Gold/Amber)
-- ============================================================================

local mainFrame = nil
local minimapButton = nil
local recipeRows = {}
local crafterRows = {}
local linkHookInstalled = false
local pendingMyProfRefresh = false

local MAX_MY_PROF_SLOTS = 7
local MY_PROF_MAX_TOTAL_WIDTH = 378
local TIPS_LEDGER_VISIBLE_ROWS = 6
local TIPS_ADMIN_FEED_ROWS = 5

local function getSecureBackdropTemplate()
    if BackdropTemplateMixin then
        return "SecureActionButtonTemplate,BackdropTemplate"
    end
    return "SecureActionButtonTemplate"
end

local function createMyProfPillButton(parent, slotIndex)
    local okCreate, btn = pcall(CreateFrame, "Button", nil, parent, getSecureBackdropTemplate())
    if not okCreate or not btn then
        btn = CreateFrame("Button", nil, parent, getBackdropTemplate())
    end
    btn:SetSize(110, 22)
    btn._slotIndex = slotIndex
    btn._hovered = false
    btn._labelText = ""
    btn._profName = nil
    btn._profRank = 0
    btn._profMaxRank = 0

    if type(parent.GetFrameLevel) == "function" and type(btn.SetFrameLevel) == "function" then
        btn:SetFrameLevel((tonumber(parent:GetFrameLevel()) or 1) + 4)
    end

    NS.ApplyBackdrop(btn, THEME.btnPillBg, THEME.btnPillBorder)

    if type(btn.RegisterForClicks) == "function" then
        btn:RegisterForClicks("AnyUp")
    end

    if type(btn.CreateTexture) == "function" then
        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        if btn.icon then
            btn.icon:SetSize(14, 14)
            btn.icon:SetPoint("LEFT", btn, "LEFT", 5, 0)
            if type(btn.icon.SetTexCoord) == "function" then
                btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
        end
    end

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if btn.icon then
        btn.label:SetPoint("LEFT", btn.icon, "RIGHT", 4, 0)
    else
        btn.label:SetPoint("LEFT", btn, "LEFT", 23, 0)
    end
    btn.label:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
    if type(btn.label.SetJustifyH) == "function" then
        btn.label:SetJustifyH("LEFT")
    end
    if type(btn.label.SetWordWrap) == "function" then
        btn.label:SetWordWrap(false)
    end
    if type(btn.label.SetShadowOffset) == "function" then
        btn.label:SetShadowOffset(1, -1)
    end

    function btn:SetText(text)
        local s = tostring(text or "")
        self._labelText = s
        if self.label and type(self.label.SetText) == "function" then
            self.label:SetText(s)
        end
    end

    function btn:GetText()
        if self._labelText ~= nil then
            return self._labelText
        end
        if self.label and type(self.label.GetText) == "function" then
            return self.label:GetText() or ""
        end
        return ""
    end

    function btn:SetIcon(texturePath)
        if self.icon and type(self.icon.SetTexture) == "function" then
            self.icon:SetTexture(texturePath)
            if type(self.icon.SetTexCoord) == "function" then
                self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
        end
        self._iconTexture = texturePath
    end

    btn:SetScript("OnEnter", function(self)
        self._hovered = true
        updateBackdropColors(self, THEME.btnPillHoverBg, THEME.goldBorder)
        if self._profName and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine("|cffffd100Open " .. tostring(self._profName) .. "|r")
            if self._profRank and self._profRank > 0 then
                if self._profMaxRank and self._profMaxRank > 0 then
                    GameTooltip:AddLine(string.format("Skill: %d / %d", self._profRank, self._profMaxRank), 0.80, 0.84, 0.90)
                else
                    GameTooltip:AddLine(string.format("Skill: %d", self._profRank), 0.80, 0.84, 0.90)
                end
            end
            GameTooltip:AddLine("Click to open your profession window & auto-scan recipes", 0.45, 0.85, 0.60)
            GameTooltip:Show()
        end
    end)

    btn:SetScript("OnLeave", function(self)
        self._hovered = false
        updateBackdropColors(self, THEME.btnPillBg, THEME.btnPillBorder)
        if type(GameTooltip) == "table" and type(GameTooltip.Hide) == "function" then
            GameTooltip:Hide()
        end
    end)

    btn:Hide()
    return btn
end

local function estimatePillWidth(plainLabel)
    -- 5px left pad + 14px icon + 4px gap + text width (~5.5px/char in GameFontHighlightSmall) + 3px right pad
    return math.max(60, math.floor((#plainLabel * 5.5) + 0.5) + 26)
end

function NS.IsMyProfRefreshPending()
    return pendingMyProfRefresh == true
end

function NS.RefreshMyProfessionButtons()
    if not mainFrame or not mainFrame.headerBar then
        return false, "no_frame"
    end

    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        pendingMyProfRefresh = true
        uiState.pendingMyProfRefresh = true
        return false, "combat_lockdown"
    end

    pendingMyProfRefresh = false
    uiState.pendingMyProfRefresh = false

    local profs = (type(NS.GetPlayerCraftingProfessions) == "function" and NS.GetPlayerCraftingProfessions()) or {}
    local count = math.min(#profs, MAX_MY_PROF_SLOTS)

    if type(mainFrame.myProfButtons) ~= "table" then
        mainFrame.myProfButtons = {}
    end

    for slot = 1, MAX_MY_PROF_SLOTS do
        if not mainFrame.myProfButtons[slot] then
            mainFrame.myProfButtons[slot] = createMyProfPillButton(mainFrame.headerBar, slot)
        end
    end

    if count == 0 then
        for slot = 1, MAX_MY_PROF_SLOTS do
            local btn = mainFrame.myProfButtons[slot]
            if btn then
                btn._profName = nil
                btn._profRank = 0
                btn._profMaxRank = 0
                btn._plainLabel = nil
                if type(btn.SetAttribute) == "function" then
                    btn:SetAttribute("type", nil)
                    btn:SetAttribute("spell", nil)
                end
                btn:Hide()
            end
        end
        if mainFrame.myProfEmptyText then
            mainFrame.myProfEmptyText:Show()
        end
        return true, profs
    end

    if mainFrame.myProfEmptyText then
        mainFrame.myProfEmptyText:Hide()
    end

    local gap = 6
    local fullLabels = {}
    local compactLabels = {}
    local fullWidths = {}
    local compactWidths = {}
    local totalFull = 0
    local totalCompact = 0

    for i = 1, count do
        local p = profs[i]
        local rankNum = tonumber(p.rank) or 0
        local fullPlain = (rankNum > 0) and string.format("%s (%d)", p.name, rankNum) or p.name
        local compactPlain = p.name
        fullLabels[i] = fullPlain
        compactLabels[i] = compactPlain
        local fw = estimatePillWidth(fullPlain)
        local cw = estimatePillWidth(compactPlain)
        fullWidths[i] = fw
        compactWidths[i] = cw
        totalFull = totalFull + fw
        totalCompact = totalCompact + cw
    end

    local totalGaps = (count - 1) * gap
    local useCompact = (totalFull + totalGaps) > MY_PROF_MAX_TOTAL_WIDTH
    local chosenLabels = useCompact and compactLabels or fullLabels
    local chosenWidths = useCompact and compactWidths or fullWidths
    local totalChosen = (useCompact and totalCompact or totalFull) + totalGaps

    local maxEach = nil
    if totalChosen > MY_PROF_MAX_TOTAL_WIDTH then
        gap = 4
        local budget = MY_PROF_MAX_TOTAL_WIDTH - ((count - 1) * gap)
        maxEach = math.max(54, math.floor(budget / count))
    end

    for slot = 1, MAX_MY_PROF_SLOTS do
        local btn = mainFrame.myProfButtons[slot]
        if slot <= count then
            local p = profs[slot]
            local rankNum = tonumber(p.rank) or 0
            local maxRankNum = tonumber(p.maxRank) or 0
            local plainLabel = chosenLabels[slot]
            local displayText
            if (not useCompact) and rankNum > 0 then
                displayText = "|cfff1f5f9" .. p.name .. "|r |cff94a3b8(" .. tostring(rankNum) .. ")|r"
            else
                displayText = "|cfff1f5f9" .. p.name .. "|r"
            end

            btn._profName = p.name
            btn._profRank = rankNum
            btn._profMaxRank = maxRankNum
            btn._plainLabel = plainLabel
            btn:SetIcon(PROFESSION_ICONS[p.name] or PROFESSION_ICONS.All)
            btn:SetText(displayText)

            local width = chosenWidths[slot]
            if btn.label and type(btn.label.GetStringWidth) == "function" then
                local measured = tonumber(btn.label:GetStringWidth()) or 0
                if measured > 0 then
                    width = math.max(width, math.ceil(measured) + 30)
                end
            end
            if maxEach and width > maxEach then
                width = maxEach
            end
            width = math.max(54, width)
            btn:SetSize(width, 22)
            if type(mainFrame.headerBar.GetFrameLevel) == "function" and type(btn.SetFrameLevel) == "function" then
                btn:SetFrameLevel((tonumber(mainFrame.headerBar:GetFrameLevel()) or 1) + 4)
            end

            if type(btn.ClearAllPoints) == "function" then
                btn:ClearAllPoints()
            end
            if slot == 1 then
                btn:SetPoint("LEFT", mainFrame.myProfsLabel, "RIGHT", 8, 0)
            else
                btn:SetPoint("LEFT", mainFrame.myProfButtons[slot - 1], "RIGHT", gap, 0)
            end

            if type(btn.SetAttribute) == "function" then
                btn:SetAttribute("type", "spell")
                btn:SetAttribute("spell", p.name)
            end

            updateBackdropColors(
                btn,
                btn._hovered and THEME.btnPillHoverBg or THEME.btnPillBg,
                btn._hovered and THEME.goldBorder or THEME.btnPillBorder
            )
            btn:Show()
        elseif btn then
            btn._profName = nil
            btn._profRank = 0
            btn._profMaxRank = 0
            btn._plainLabel = nil
            if type(btn.SetAttribute) == "function" then
                btn:SetAttribute("type", nil)
                btn:SetAttribute("spell", nil)
            end
            btn:Hide()
        end
    end

    return true, profs
end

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
    if btn._style then
        applyFlatButtonVisuals(btn)
    end
end

local function updateRecipeRowVisual(row)
    if not row then
        return
    end
    local baseBg = ((row._rowIndex or 1) % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg
    if row._isSelected then
        updateBackdropColors(row, THEME.rowSelectedBg, THEME.goldBorder)
        if row.accentBar and type(row.accentBar.Show) == "function" then
            row.accentBar:Show()
        end
    elseif row._hovered then
        updateBackdropColors(row, THEME.rowHoverBg, THEME.cardBorder)
        if row.accentBar and type(row.accentBar.Hide) == "function" then
            row.accentBar:Hide()
        end
    else
        updateBackdropColors(row, baseBg, THEME.btnGhostBorder)
        if row.accentBar and type(row.accentBar.Hide) == "function" then
            row.accentBar:Hide()
        end
    end
end

local function createRecipeRow(parent, index)
    local row = CreateFrame("Button", nil, parent, getBackdropTemplate())
    row:SetSize(452, 36)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * 38))
    row._rowIndex = index
    row._hovered = false
    row._isSelected = false

    applyBackdrop(row, (index % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder)

    row.accentBar = createColorBar(row, "OVERLAY", THEME.goldBar)
    if row.accentBar then
        row.accentBar:SetSize(3, 36)
        row.accentBar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.accentBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
        row.accentBar:Hide()
    end

    row.countText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.countText:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -4)
    row.countText:SetSize(54, 14)
    if type(row.countText.SetJustifyH) == "function" then
        row.countText:SetJustifyH("RIGHT")
    end
    if type(row.countText.SetWordWrap) == "function" then
        row.countText:SetWordWrap(false)
    end
    if type(row.countText.SetMaxLines) == "function" then
        row.countText:SetMaxLines(1)
    end

    row.titleText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.titleText:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -4)
    row.titleText:SetPoint("TOPRIGHT", row, "TOPRIGHT", -66, -4)
    row.titleText:SetHeight(14)
    if type(row.titleText.SetJustifyH) == "function" then
        row.titleText:SetJustifyH("LEFT")
    end
    if type(row.titleText.SetWordWrap) == "function" then
        row.titleText:SetWordWrap(false)
    end
    if type(row.titleText.SetMaxLines) == "function" then
        row.titleText:SetMaxLines(1)
    end

    row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.subText:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 10, 4)
    row.subText:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 4)
    row.subText:SetHeight(13)
    if type(row.subText.SetJustifyH) == "function" then
        row.subText:SetJustifyH("LEFT")
    end
    if type(row.subText.SetWordWrap) == "function" then
        row.subText:SetWordWrap(false)
    end
    if type(row.subText.SetMaxLines) == "function" then
        row.subText:SetMaxLines(1)
    end

    row:SetScript("OnEnter", function(self)
        self._hovered = true
        updateRecipeRowVisual(self)
        if self._recipeEntry and type(NS.ShowRecipeTooltip) == "function" then
            NS.ShowRecipeTooltip(self, self._recipeEntry)
        end
    end)
    row:SetScript("OnLeave", function(self)
        self._hovered = false
        updateRecipeRowVisual(self)
        if type(GameTooltip) == "table" and type(GameTooltip.Hide) == "function" then
            GameTooltip:Hide()
        end
    end)
    row:SetScript("OnClick", function(self)
        local entry = self._recipeEntry or self.recipeData
        if not entry then
            return
        end
        if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
            if type(NS.GetRecipeHyperlink) == "function" and type(NS.InsertLinkIntoChat) == "function" then
                NS.InsertLinkIntoChat(NS.GetRecipeHyperlink(entry))
            end
            return
        end
        NS.SelectRecipe(entry.name)
    end)

    return row
end

local function createCrafterRow(parent, index)
    local row = CreateFrame("Button", nil, parent, getBackdropTemplate())
    row:SetSize(452, 22)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * 23))
    row._rowIndex = index
    row._hovered = false
    if type(row.RegisterForClicks) == "function" then
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    end

    applyBackdrop(row, (index % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder)

    row.statusDot = createColorBar(row, "OVERLAY", THEME.statusOffline)
    if row.statusDot then
        row.statusDot:SetSize(8, 8)
        row.statusDot:SetPoint("LEFT", row, "LEFT", 8, 0)
    end

    row.infoText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.infoText:SetPoint("LEFT", row, "LEFT", 22, 0)
    row.infoText:SetPoint("RIGHT", row, "RIGHT", -82, 0)
    row.infoText:SetHeight(14)
    if type(row.infoText.SetJustifyH) == "function" then
        row.infoText:SetJustifyH("LEFT")
    end
    if type(row.infoText.SetWordWrap) == "function" then
        row.infoText:SetWordWrap(false)
    end
    if type(row.infoText.SetMaxLines) == "function" then
        row.infoText:SetMaxLines(1)
    end

    row.whisperBtn = createFlatButton(row, 72, 18, "pill")
    row.whisperBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.whisperBtn:SetText("Whisper")

    row:SetScript("OnClick", function(self, mouseButton)
        local entry = self.entryData
        if not entry then
            return
        end
        if mouseButton == "RightButton" then
            if entry.canWhisper and not entry.isOffline then
                NS.PrefillWhisper(entry.name, self.recipeName)
            end
        end
    end)

    row:SetScript("OnEnter", function(self)
        self._hovered = true
        local entry = self.entryData
        if entry and not entry.isOffline then
            updateBackdropColors(self, THEME.rowHoverBg, THEME.cardBorder)
        end
        if entry and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local dName = entry.displayName or entry.name or ""
            if entry.isOnline then
                GameTooltip:AddLine("|cffffffff" .. dName .. " (Online)|r")
                if entry.locationText and entry.locationText ~= "" then
                    GameTooltip:AddLine(entry.locationText, 0.65, 0.75, 0.85)
                end
                GameTooltip:AddLine("Right-click to whisper", 0.10, 0.85, 0.42)
            elseif entry.isTrade then
                GameTooltip:AddLine("|cffffd27f" .. dName .. " (Seen in Trade)|r")
                GameTooltip:AddLine("Right-click to whisper", 0.95, 0.68, 0.14)
            elseif entry.isTradeOffline or (type(entry.crafter) == "table" and entry.crafter.source == "trade") then
                GameTooltip:AddLine("|cff777777" .. dName .. " (Offline (Trade))|r")
                GameTooltip:AddLine("Previously seen in Trade chat (local directory)", 0.50, 0.55, 0.62)
            else
                GameTooltip:AddLine("|cff777777" .. dName .. " (Offline)|r")
                GameTooltip:AddLine("Crafter is currently offline", 0.50, 0.55, 0.62)
            end
            GameTooltip:Show()
        end
    end)

    row:SetScript("OnLeave", function(self)
        self._hovered = false
        local baseBg = ((self._rowIndex or 1) % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg
        updateBackdropColors(self, baseBg, THEME.btnGhostBorder)
        if type(GameTooltip) == "table" and type(GameTooltip.Hide) == "function" then
            GameTooltip:Hide()
        end
    end)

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
    if type(hooksecurefunc) == "function" and type(ChatEdit_InsertLink) == "function" then
        local ok = pcall(hooksecurefunc, "ChatEdit_InsertLink", function(link)
            NS.HandleInsertedLink(link)
        end)
        if ok then
            linkHookInstalled = true
            return true
        end
    elseif type(ChatEdit_InsertLink) == "function" then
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

    -- Highlight active profession button with 3px gold accent bar & gold label
    if mainFrame.professionsHeaderBtn then
        local isAll = (uiState.selectedProfession == nil)
        if type(mainFrame.professionsHeaderBtn.SetActive) == "function" then
            mainFrame.professionsHeaderBtn:SetActive(isAll)
        end
        if isAll then
            mainFrame.professionsHeaderBtn:SetText("|cffffd100All Professions|r")
        else
            mainFrame.professionsHeaderBtn:SetText("|cffcbd5e1All Professions|r")
        end
    end

    for i = 1, #NS.PROFESSIONS do
        local prof = NS.PROFESSIONS[i]
        local btn = mainFrame.professionButtons and mainFrame.professionButtons[prof]
        if btn then
            local isActive = (uiState.selectedProfession == prof)
            if type(btn.SetActive) == "function" then
                btn:SetActive(isActive)
            end
            if isActive then
                btn:SetText("|cffffd100" .. prof .. "|r")
            else
                btn:SetText("|cffcbd5e1" .. prof .. "|r")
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
    local headerLabel = "PROFESSION SPOTLIGHT"
    if activeProf then
        headerLabel = string.upper(activeProf) .. " SPOTLIGHT"
        spot = NS.GetActiveProfessionSpotlight and NS.GetActiveProfessionSpotlight(activeProf)
    else
        -- When viewing All Professions, show first available profession spotlight or Main #3 fallback
        local shard = NS.GetActiveShard and NS.GetActiveShard()
        if shard and type(shard.spotlights) == "table" then
            for i = 1, #NS.PROFESSIONS do
                local s = NS.GetActiveProfessionSpotlight and NS.GetActiveProfessionSpotlight(NS.PROFESSIONS[i])
                if s then
                    spot = s
                    headerLabel = string.upper(NS.PROFESSIONS[i]) .. " SPOTLIGHT"
                    break
                end
            end
            if not spot and NS.GetActiveMainSpotlights then
                local mains = NS.GetActiveMainSpotlights()
                spot = mains[3] or mains[1]
                if spot then
                    headerLabel = "FEATURED CRAFTER"
                end
            end
        end
    end

    card.titleText:SetText("|cffffd100" .. headerLabel .. "|r")
    card.spotlightData = spot

    if spot then
        local shard = NS.GetActiveShard and NS.GetActiveShard()
        local crafterRec = shard and shard.crafters[spot.norm]
        local status = NS.GetCrafterStatus(crafterRec)
        local indicator = NS.FormatStatusIndicator(status, true)
        local displayName = (NS.FormatDisplayName and NS.FormatDisplayName(spot.norm)) or spot.player
        card.playerText:SetText(indicator .. " |cfff1f5f9" .. displayName .. "|r")
        card.profText:SetText("|cff7dd3fc" .. tostring(spot.profession or activeProf or "") .. "|r")
        card.noteText:SetText("|cff94a3b8" .. tostring(spot.note or "") .. "|r")
        if type(card.actionBtn.SetActiveStyle) == "function" then
            card.actionBtn:SetActiveStyle(status ~= "offline")
        end
        setButtonEnabled(card.actionBtn, true)
        card.actionBtn:SetText(status ~= "offline" and "Whisper / Inspect" or "Inspect Crafter")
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
        card.playerText:SetText("|cff64748bNo spotlight set|r")
        card.profText:SetText("|cff94a3b8" .. tostring(activeProf or "Select a profession") .. "|r")
        card.noteText:SetText("")
        if type(card.actionBtn.SetActiveStyle) == "function" then
            card.actionBtn:SetActiveStyle(false)
        end
        card.actionBtn:SetText("|cff64748bWhisper / Inspect|r")
        setButtonEnabled(card.actionBtn, false)
        card.actionBtn:SetScript("OnClick", nil)
    end
end

function NS.RefreshRightColumn()
    if not mainFrame then
        return
    end

    -- 1. SPOTLIGHT - NEW RECIPES card
    local newRecipes = NS.GetNewRecipesSpotlight and NS.GetNewRecipesSpotlight(4) or {}
    mainFrame.lastNewRecipes = newRecipes
    if mainFrame.newRecipeButtons then
        for i = 1, 4 do
            local btn = mainFrame.newRecipeButtons[i]
            local item = newRecipes[i]
            if btn then
                if item then
                    local profTag = (item.profession and item.profession ~= "") and (" |cff94a3b8(" .. item.profession .. ")|r") or ""
                    btn:SetText("|cffffd100+|r |cfff1f5f9" .. item.name .. "|r" .. profTag)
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

    -- 2. MAIN SPOTLIGHT #1, #2, #3 cards
    local mains = NS.GetActiveMainSpotlights and NS.GetActiveMainSpotlights() or {}
    mainFrame.lastMainSpotlights = mains
    local shard = NS.GetActiveShard and NS.GetActiveShard()
    local now = nowTime()
    local pqcBlob = shard and shard.signedSpotBlob
    local pqcActive = (type(pqcBlob) == "table" and pqcBlob.verifiedPQC == true
        and (tonumber(pqcBlob.expires) == 0 or (tonumber(pqcBlob.expires) or 0) > now))
    if mainFrame.newRecipesCard and mainFrame.newRecipesCard.pqcBadge then
        if pqcActive then
            mainFrame.newRecipesCard.pqcBadge:SetText("|cff22c55e[PQC]|r")
            mainFrame.newRecipesCard.pqcBadge:Show()
        else
            mainFrame.newRecipesCard.pqcBadge:SetText("")
            mainFrame.newRecipesCard.pqcBadge:Hide()
        end
    end
    if mainFrame.adminPqcStatusText then
        if pqcActive then
            mainFrame.adminPqcStatusText:SetText("|cff22c55ePQC Verified (LMS v" .. tostring(pqcBlob.version) .. ")|r")
        else
            mainFrame.adminPqcStatusText:SetText("|cff64748bNo active PQC Spotlight|r")
        end
    end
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

                    card._isPopulated = true
                    updateBackdropColors(card, THEME.cardBg, THEME.cardBorder)
                    if card.accentBar and type(card.accentBar.Show) == "function" then
                        card.accentBar:Show()
                    end
                    card.titleText:SetText("|cffffd100MAIN SPOTLIGHT #" .. tostring(slot) .. "|r")
                    card.playerText:SetText(indicator .. " |cfff1f5f9" .. displayName .. "|r")
                    card.profText:SetText("|cff7dd3fc" .. tostring(spot.profession or "") .. "|r")
                    card.topRecipesText:SetText(topStr ~= "" and ("|cff94a3b8Top: " .. topStr .. "|r") or "")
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
                    card._isPopulated = false
                    updateBackdropColors(card, THEME.cardMutedBg, THEME.cardMutedBorder)
                    if card.accentBar and type(card.accentBar.Hide) == "function" then
                        card.accentBar:Hide()
                    end
                    card.titleText:SetText("|cff64748bMAIN SPOTLIGHT #" .. tostring(slot) .. "|r")
                    card.playerText:SetText("|cff64748bOpen Slot|r")
                    card.profText:SetText("")
                    card.topRecipesText:SetText("")
                    card:SetScript("OnClick", nil)
                end
            end
        end
    end
end

function NS.GetRecipeScrollState()
    local recipes = (uiState.lastQueryResult and uiState.lastQueryResult.recipes) or {}
    local total = #recipes
    local maxOffset = math.max(0, total - RECIPE_VISIBLE_ROWS)
    local offset = math.max(0, math.min(uiState.recipeScrollOffset or 0, maxOffset))
    local firstVisible = total > 0 and (offset + 1) or 0
    local lastVisible = total > 0 and math.min(total, offset + RECIPE_VISIBLE_ROWS) or 0
    return {
        offset = offset,
        recipeScrollOffset = offset,
        visibleRows = RECIPE_VISIBLE_ROWS,
        total = total,
        maxOffset = maxOffset,
        firstVisible = firstVisible,
        lastVisible = lastVisible,
        poolSize = #recipeRows,
    }
end

function NS.RenderRecipeList()
    if not mainFrame then
        return NS.GetRecipeScrollState()
    end

    local recipes = (uiState.lastQueryResult and uiState.lastQueryResult.recipes) or {}
    local total = #recipes
    local maxOffset = math.max(0, total - RECIPE_VISIBLE_ROWS)
    local offset = math.max(0, math.min(uiState.recipeScrollOffset or 0, maxOffset))
    uiState.recipeScrollOffset = offset

    local firstVisible = total > 0 and (offset + 1) or 0
    local lastVisible = total > 0 and math.min(total, offset + RECIPE_VISIBLE_ROWS) or 0

    if mainFrame.recipeHeaderLabel then
        if total > 0 then
            mainFrame.recipeHeaderLabel:SetText(string.format("|cff94a3b8Recipes (%d-%d of %d)|r", firstVisible, lastVisible, total))
        else
            mainFrame.recipeHeaderLabel:SetText("|cff94a3b8Recipes (0)|r")
        end
    end
    if mainFrame.recipeCountLabel then
        if total > 0 then
            mainFrame.recipeCountLabel:SetText(string.format("|cff94a3b8%d-%d / %d|r", firstVisible, lastVisible, total))
        else
            mainFrame.recipeCountLabel:SetText("|cff94a3b80 recipe(s)|r")
        end
    end

    local sbShown = false
    if mainFrame.recipeScrollbar and type(mainFrame.recipeScrollbar.UpdateState) == "function" then
        sbShown = mainFrame.recipeScrollbar:UpdateState(total, RECIPE_VISIBLE_ROWS, offset)
    end
    local rowWidth = sbShown and 440 or 452

    local selectedName = uiState.selectedRecipe
    local visibleCount = math.min(RECIPE_VISIBLE_ROWS, total - offset)
    if visibleCount < 0 then
        visibleCount = 0
    end

    for slot = 1, RECIPE_VISIBLE_ROWS do
        local row = recipeRows[slot]
        if slot <= visibleCount then
            local dataIdx = offset + slot
            local item = recipes[dataIdx]
            if not row then
                row = createRecipeRow(mainFrame.recipeContent, slot)
                recipeRows[slot] = row
            end
            row:SetWidth(rowWidth)

            local isSelected = (selectedName ~= nil and selectedName == item.name)
            row._isSelected = (isSelected == true)
            updateRecipeRowVisual(row)

            local qHex = (type(NS.GetQualityHex) == "function" and NS.GetQualityHex(item.quality))
                or (type(NS.QUALITY_COLORS) == "table" and NS.QUALITY_COLORS[tonumber(item.quality) or 1])
                or "ffffff"
            local nameColor = "|cff" .. qHex
            local profTag = (item.profession ~= "") and (" |cff7dd3fc[" .. item.profession .. "]|r") or ""
            local lvlTag = " |cff64748bLv " .. tostring(tonumber(item.effectiveLevel) or 1) .. "|r"
            row.titleText:SetText(nameColor .. item.name .. "|r" .. profTag .. lvlTag)

            local countColor = (item.onlineCount > 0) and "|cff22c55e" or "|cff64748b"
            row.countText:SetText(string.format("%s%d|r |cff64748b/ %d|r", countColor, item.onlineCount, item.totalCount))

            local sub = item.reagentsSummary ~= "" and item.reagentsSummary or "No materials recorded"
            row.subText:SetText("|cff94a3b8" .. sub .. "|r")

            row.recipeData = item
            row._recipeEntry = item
            row:Show()
        elseif row then
            row.recipeData = nil
            row._recipeEntry = nil
            row:Hide()
        end
    end

    mainFrame.recipeRows = recipeRows
    return NS.GetRecipeScrollState()
end

function NS.ScrollRecipes(delta)
    local d = tonumber(delta) or 0
    local recipes = (uiState.lastQueryResult and uiState.lastQueryResult.recipes) or {}
    local maxOffset = math.max(0, #recipes - RECIPE_VISIBLE_ROWS)
    local nextOffset = math.max(0, math.min((uiState.recipeScrollOffset or 0) + d, maxOffset))
    uiState.recipeScrollOffset = nextOffset
    NS.RenderRecipeList()
    return nextOffset
end

local function getEffectiveCrafterVisibleRows()
    local cur = uiState.crafterVisibleRows or CRAFTER_VISIBLE_ROWS
    return math.max(1, math.min(CRAFTER_VISIBLE_ROWS, cur))
end

function NS.GetCrafterScrollState()
    local rows = uiState.lastCrafterRows or {}
    local total = #rows
    local vis = getEffectiveCrafterVisibleRows()
    local maxOffset = math.max(0, total - vis)
    local offset = math.max(0, math.min(uiState.crafterScrollOffset or 0, maxOffset))
    return {
        offset = offset,
        crafterScrollOffset = offset,
        visibleRows = vis,
        total = total,
        maxOffset = maxOffset,
        poolSize = #crafterRows,
    }
end

function NS.RenderCrafterList()
    if not mainFrame then
        return NS.GetCrafterScrollState()
    end

    local rows = uiState.lastCrafterRows or {}
    local selectedName = uiState.selectedRecipe
    local total = #rows
    local vis = getEffectiveCrafterVisibleRows()
    local maxOffset = math.max(0, total - vis)
    local offset = math.max(0, math.min(uiState.crafterScrollOffset or 0, maxOffset))
    uiState.crafterScrollOffset = offset

    local sbShown = false
    if mainFrame.crafterScrollbar and type(mainFrame.crafterScrollbar.UpdateState) == "function" then
        sbShown = mainFrame.crafterScrollbar:UpdateState(total, vis, offset)
    end
    local rowWidth = sbShown and 440 or 452

    if total == 0 then
        for i = 1, #crafterRows do
            crafterRows[i].entryData = nil
            crafterRows[i].recipeName = nil
            crafterRows[i]:Hide()
        end
        if mainFrame.crafterEmptyText then
            if selectedName and selectedName ~= "" then
                mainFrame.crafterEmptyText:SetText("|cff94a3b8No directory crafters synced for this recipe yet.|r")
                mainFrame.crafterEmptyText:Show()
            else
                mainFrame.crafterEmptyText:Hide()
            end
        end
        mainFrame.crafterRows = crafterRows
        return NS.GetCrafterScrollState()
    end

    if mainFrame.crafterEmptyText then
        mainFrame.crafterEmptyText:Hide()
    end

    local visibleCount = math.min(vis, total - offset)
    if visibleCount < 0 then
        visibleCount = 0
    end

    for slot = 1, CRAFTER_VISIBLE_ROWS do
        local row = crafterRows[slot]
        if slot <= visibleCount then
            local entry = rows[offset + slot]
            if not row then
                row = createCrafterRow(mainFrame.crafterContent, slot)
                crafterRows[slot] = row
            end
            row:SetWidth(rowWidth)
            if row.statusDot then
                if entry.status == "online" then
                    setTextureColor(row.statusDot, THEME.statusOnline)
                elseif entry.status == "trade" then
                    setTextureColor(row.statusDot, THEME.statusTrade)
                else
                    setTextureColor(row.statusDot, THEME.statusOffline)
                end
            end
            row.infoText:SetText(entry.formattedText)
            row.entryData = entry
            row.recipeName = selectedName
            if type(row.whisperBtn.SetActiveStyle) == "function" then
                row.whisperBtn:SetActiveStyle(entry.canWhisper == true)
            end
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
        elseif row then
            row.entryData = nil
            row.recipeName = nil
            row:Hide()
        end
    end

    mainFrame.crafterRows = crafterRows
    return NS.GetCrafterScrollState()
end

function NS.ScrollCrafters(delta)
    local d = tonumber(delta) or 0
    local rows = uiState.lastCrafterRows or {}
    local vis = getEffectiveCrafterVisibleRows()
    local maxOffset = math.max(0, #rows - vis)
    local nextOffset = math.max(0, math.min((uiState.crafterScrollOffset or 0) + d, maxOffset))
    uiState.crafterScrollOffset = nextOffset
    NS.RenderCrafterList()
    return nextOffset
end

local function formatRecipePricingLine(pricing)
    local settings = (type(NS.GetSettings) == "function" and NS.GetSettings())
        or (type(ZTRealmDirDB) == "table" and ZTRealmDirDB.settings)
        or {}
    if settings.showAuctionatorPrices == false then
        return "|cff64748bAuctionator pricing hidden in Settings|r"
    end
    if not pricing or not pricing.available then
        return "|cff64748bAuctionator: Not detected (install Auctionator for live AH pricing)|r"
    end
    if not pricing.enabled then
        return "|cff64748bAuctionator: Disabled in Settings|r"
    end

    local parts = {}
    if pricing.pricedCount > 0 then
        local partial = (pricing.missingCount > 0)
            and string.format(" |cff64748b(%d/%d)|r", pricing.pricedCount, pricing.totalReagents)
            or ""
        parts[#parts + 1] = "|cffffd100To Craft:|r " .. NS.FormatCopper(pricing.totalMatsCopper) .. partial
    end
    if pricing.profitCopper ~= nil then
        local pCol = (pricing.profitCopper >= 0) and "|cff22c55e" or "|cffff5555"
        local sign = (pricing.profitCopper > 0) and "+" or ""
        parts[#parts + 1] = "|cffffd100Profit:|r " .. pCol .. sign .. NS.FormatCopper(pricing.profitCopper) .. "|r"
    elseif pricing.craftCopper then
        parts[#parts + 1] = "|cffffd100AH:|r " .. NS.FormatCopper(pricing.craftCopper)
    end
    if #parts == 0 then
        return "|cff64748bAuctionator: No AH price data for this recipe yet|r"
    end
    return table.concat(parts, "   ")
end

local function layoutCrafterSectionByReagentRows(reagentRowCount)
    if not mainFrame or not mainFrame.crafterSection then
        return
    end
    local rows = math.max(0, math.min(4, tonumber(reagentRowCount) or 0))
    local gridH = (rows > 0) and (rows * 21) or 16
    local pricingY = -(28 + gridH)
    local dividerY = -(45 + gridH)
    local scrollY = -(48 + gridH)
    local cardH = (type(mainFrame.crafterSection.GetHeight) == "function" and tonumber(mainFrame.crafterSection:GetHeight())) or 215
    local bottomReserve = 33
    local scrollH = math.max(46, cardH - (48 + gridH) - bottomReserve)

    if mainFrame.reagentGrid then
        mainFrame.reagentGrid:SetHeight(gridH)
    end
    if mainFrame.selectedPricingText then
        if type(mainFrame.selectedPricingText.ClearAllPoints) == "function" then
            mainFrame.selectedPricingText:ClearAllPoints()
        end
        mainFrame.selectedPricingText:SetPoint("TOPLEFT", mainFrame.crafterSection, "TOPLEFT", 10, pricingY)
        mainFrame.selectedPricingText:SetPoint("TOPRIGHT", mainFrame.crafterSection, "TOPRIGHT", -10, pricingY)
    end
    if mainFrame.crafterDivider then
        if type(mainFrame.crafterDivider.ClearAllPoints) == "function" then
            mainFrame.crafterDivider:ClearAllPoints()
        end
        mainFrame.crafterDivider:SetPoint("TOPLEFT", mainFrame.crafterSection, "TOPLEFT", 8, dividerY)
        mainFrame.crafterDivider:SetPoint("TOPRIGHT", mainFrame.crafterSection, "TOPRIGHT", -8, dividerY)
    end
    if mainFrame.crafterScroll then
        if type(mainFrame.crafterScroll.ClearAllPoints) == "function" then
            mainFrame.crafterScroll:ClearAllPoints()
        end
        mainFrame.crafterScroll:SetPoint("TOPLEFT", mainFrame.crafterSection, "TOPLEFT", 7, scrollY)
        mainFrame.crafterScroll:SetSize(454, scrollH)
    end
    if mainFrame.crafterContent then
        mainFrame.crafterContent:SetSize(454, scrollH)
    end

    local fitRows = math.max(1, math.min(CRAFTER_VISIBLE_ROWS, math.floor((scrollH + 1) / 23)))
    uiState.crafterVisibleRows = fitRows
end

local function refreshReagentTiles(reagents, highlightQuery)
    if not mainFrame or not mainFrame.reagentTiles then
        return 0
    end
    local count = (type(reagents) == "table") and #reagents or 0
    if count == 0 then
        for i = 1, #mainFrame.reagentTiles do
            mainFrame.reagentTiles[i]._reagent = nil
            mainFrame.reagentTiles[i]:Hide()
        end
        if mainFrame.reagentGrid then mainFrame.reagentGrid:Hide() end
        if mainFrame.selectedMaterialsText then mainFrame.selectedMaterialsText:Show() end
        layoutCrafterSectionByReagentRows(0)
        return 0
    end

    if mainFrame.reagentGrid then mainFrame.reagentGrid:Show() end
    if mainFrame.selectedMaterialsText then mainFrame.selectedMaterialsText:Hide() end

    local hq = trim(highlightQuery or ""):lower()
    local maxTiles = #mainFrame.reagentTiles
    local shown = math.min(count, maxTiles)

    for i = 1, maxTiles do
        local tile = mainFrame.reagentTiles[i]
        local mat = (i <= shown) and reagents[i] or nil
        if mat and type(mat.name) == "string" and mat.name ~= "" then
            local need = math.max(1, math.floor(tonumber(mat.count) or 1))
            local itemID = tonumber(mat.itemID) or 0
            if itemID <= 0 and type(NS.GetCatalogReagentItemID) == "function" then
                itemID = tonumber(NS.GetCatalogReagentItemID(mat.name)) or 0
            end
            local resolvedMat = {
                name = mat.name,
                count = need,
                itemID = itemID,
                link = mat.link,
            }
            tile._reagent = resolvedMat

            local iconPath = (type(NS.GetItemIconPath) == "function" and NS.GetItemIconPath(itemID))
                or "Interface\\Icons\\INV_Misc_QuestionMark"
            if tile.icon and type(tile.icon.SetTexture) == "function" then
                tile.icon:SetTexture(iconPath)
                if type(tile.icon.SetTexCoord) == "function" then
                    tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                end
            end
            tile._iconTexture = iconPath

            local quality = (type(NS.GetItemQualityByID) == "function" and NS.GetItemQualityByID(itemID, 1)) or 1
            local borderColor = (type(NS.GetQualityColorRGB) == "function" and NS.GetQualityColorRGB(quality))
                or THEME.cardBorder
            if tile.iconBorder then
                updateBackdropColors(tile.iconBorder, THEME.insetBg, borderColor)
            end
            tile._qualityBorder = borderColor

            local have = (type(NS.GetPlayerItemCount) == "function" and NS.GetPlayerItemCount(itemID)) or 0
            local countCol = (have >= need) and "|cff22c55e" or "|cff94a3b8"
            local nameCol = (hq ~= "" and mat.name:lower():find(hq, 1, true)) and "|cffffd700" or "|cffe2e8f0"
            local labelText = string.format("%s%d/%d|r %s%s|r", countCol, have, need, nameCol, mat.name)
            tile._haveCount = have
            tile._needCount = need
            if tile.text and type(tile.text.SetText) == "function" then
                tile.text:SetText(labelText)
            end
            tile._labelText = labelText
            tile:Show()
        else
            tile._reagent = nil
            tile:Hide()
        end
    end

    local rowCount = math.ceil(shown / 2)
    layoutCrafterSectionByReagentRows(rowCount)
    return shown
end

function NS.RefreshSelectedRecipeCrafters(recipeEntry)
    if not mainFrame then
        return {}
    end

    local selectedName = recipeEntry and recipeEntry.name or uiState.selectedRecipe
    local shard = NS.GetActiveShard and NS.GetActiveShard() or { recipes = {} }
    local meta = selectedName and lookupRecipeMeta(shard, selectedName) or nil

    if not selectedName or selectedName == "" then
        if mainFrame.selectedRecipeHeader then
            mainFrame.selectedRecipeHeader:SetText("|cff94a3b8Select a recipe above to view all crafters|r")
        end
        if mainFrame.selectedRecipeIconBorder then
            mainFrame.selectedRecipeIconBorder:Hide()
        end
        if mainFrame.selectedRecipeLinkBtn then
            mainFrame.selectedRecipeLinkBtn._recipeEntry = nil
            mainFrame.selectedRecipeLinkBtn._pricing = nil
        end
        if mainFrame.selectedMaterialsText then
            mainFrame.selectedMaterialsText:SetText("")
            mainFrame.selectedMaterialsText:Show()
        end
        refreshReagentTiles({}, "")
        if mainFrame.selectedPricingText then
            mainFrame.selectedPricingText:SetText("")
        end
        if mainFrame.auctionatorShopBtn then
            mainFrame.auctionatorShopBtn._recipeEntry = nil
            setButtonEnabled(mainFrame.auctionatorShopBtn, false)
        end
        if mainFrame.linkRecipeChatBtn then
            mainFrame.linkRecipeChatBtn._recipeEntry = nil
            setButtonEnabled(mainFrame.linkRecipeChatBtn, false)
        end
        if mainFrame.auctionatorStatusText then
            mainFrame.auctionatorStatusText:SetText("")
        end
        uiState.lastStatusRecipe = nil
        uiState.lastCrafterRows = {}
        mainFrame.lastCrafterRows = {}
        NS.RenderCrafterList()
        return {}
    end

    local prof = (recipeEntry and recipeEntry.profession and recipeEntry.profession ~= "" and recipeEntry.profession)
        or (meta and meta.profession)
        or ""
    local reagents = (recipeEntry and type(recipeEntry.reagents) == "table" and #recipeEntry.reagents > 0 and recipeEntry.reagents)
        or (meta and meta.reagents)
        or {}
    local matsSummary = NS.FormatReagentsSummary(reagents, uiState.query)

    local fullEntry = {
        name = selectedName,
        profession = prof,
        link = (recipeEntry and recipeEntry.link) or (meta and meta.link) or nil,
        reagents = reagents,
        spellID = (recipeEntry and recipeEntry.spellID) or (meta and meta.spellID) or nil,
        itemID = (recipeEntry and recipeEntry.itemID) or (meta and meta.itemID) or nil,
        minSkill = (recipeEntry and recipeEntry.minSkill) or (meta and meta.minSkill) or 1,
        reqLevel = (recipeEntry and recipeEntry.reqLevel ~= nil and recipeEntry.reqLevel) or (meta and meta.reqLevel) or 0,
        effectiveLevel = (recipeEntry and recipeEntry.effectiveLevel ~= nil and recipeEntry.effectiveLevel) or (meta and meta.effectiveLevel) or 1,
        quality = (recipeEntry and recipeEntry.quality ~= nil and recipeEntry.quality) or (meta and meta.quality) or 1,
    }

    local pricing = (type(NS.CalculateRecipePricing) == "function") and NS.CalculateRecipePricing(fullEntry) or nil

    local rows = (recipeEntry and recipeEntry.crafters) or NS.GetRecipeCrafters(selectedName, {
        onlineOnly = uiState.onlineOnly,
        sortMode = uiState.sortMode,
    })

    local onlineCnt = 0
    for i = 1, #rows do
        if rows[i].isOnline then
            onlineCnt = onlineCnt + 1
        end
    end

    -- Crafted item icon (20x20 quality-bordered) beside selected recipe header
    if mainFrame.selectedRecipeIconBorder and mainFrame.selectedRecipeIcon then
        local craftItemID = tonumber(fullEntry.itemID) or 0
        local iconPath = (craftItemID > 0 and type(NS.GetItemIconPath) == "function" and NS.GetItemIconPath(craftItemID))
            or PROFESSION_ICONS[prof]
            or PROFESSION_ICONS.All
        if type(mainFrame.selectedRecipeIcon.SetTexture) == "function" then
            mainFrame.selectedRecipeIcon:SetTexture(iconPath)
            if type(mainFrame.selectedRecipeIcon.SetTexCoord) == "function" then
                mainFrame.selectedRecipeIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
        end
        mainFrame.selectedRecipeIcon._iconTexture = iconPath
        local qBorder = (type(NS.GetQualityColorRGB) == "function" and NS.GetQualityColorRGB(fullEntry.quality))
            or THEME.goldBorder
        updateBackdropColors(mainFrame.selectedRecipeIconBorder, THEME.insetBg, qBorder)
        mainFrame.selectedRecipeIconBorder:Show()
    end

    if mainFrame.selectedRecipeHeader then
        local qHex = (type(NS.GetQualityHex) == "function" and NS.GetQualityHex(fullEntry.quality)) or "ffffff"
        local profTag = (prof ~= "") and ("  |cff7dd3fc[" .. prof .. "]|r") or ""
        local lvlTag = " |cff64748bLv " .. tostring(tonumber(fullEntry.effectiveLevel) or 1) .. "|r"
        local cntTag = string.format("  |cff94a3b8(%d online / %d total)|r", onlineCnt, #rows)
        mainFrame.selectedRecipeHeader:SetText("|cff" .. qHex .. selectedName .. "|r" .. profTag .. lvlTag .. cntTag)
    end
    if mainFrame.selectedRecipeLinkBtn then
        mainFrame.selectedRecipeLinkBtn._recipeEntry = fullEntry
        mainFrame.selectedRecipeLinkBtn._pricing = pricing
    end
    if mainFrame.selectedMaterialsText then
        mainFrame.selectedMaterialsText:SetText(
            matsSummary ~= "" and ("|cff94a3b8Materials:|r |cffcbd5e1" .. matsSummary .. "|r")
                or "|cff64748bMaterials: (not listed)|r"
        )
    end
    refreshReagentTiles(reagents, uiState.query)

    if mainFrame.selectedPricingText then
        mainFrame.selectedPricingText:SetText(formatRecipePricingLine(pricing))
    end

    local aucEnabled = (type(NS.IsAuctionatorEnabled) == "function") and NS.IsAuctionatorEnabled() == true
    local canShop = aucEnabled and (#reagents > 0)
    if mainFrame.auctionatorShopBtn then
        mainFrame.auctionatorShopBtn._recipeEntry = fullEntry
        setButtonEnabled(mainFrame.auctionatorShopBtn, canShop)
    end
    if mainFrame.linkRecipeChatBtn then
        mainFrame.linkRecipeChatBtn._recipeEntry = fullEntry
        setButtonEnabled(mainFrame.linkRecipeChatBtn, true)
    end
    if uiState.lastStatusRecipe ~= selectedName then
        uiState.lastStatusRecipe = selectedName
        if mainFrame.auctionatorStatusText then
            mainFrame.auctionatorStatusText:SetText("")
        end
    end

    mainFrame.lastSelectedPricing = pricing
    uiState.lastCrafterRows = rows
    mainFrame.lastCrafterRows = rows
    NS.RenderCrafterList()
    return rows
end

local function formatHeaderVersionText()
    local curVer = tostring(NS.VERSION or "0.8.1")
    if type(NS.HasUpdateAvailable) == "function" and NS.HasUpdateAvailable() then
        local latest = tostring((type(NS.GetLatestSeenVersion) == "function" and NS.GetLatestSeenVersion()) or curVer)
        return "|cffffd100v" .. curVer .. " (Update: v" .. latest .. ")|r"
    end
    return "|cff64748b" .. "v" .. curVer .. "|r"
end

function NS.RefreshVersionText()
    if mainFrame and mainFrame.versionText then
        mainFrame.versionText:SetText(formatHeaderVersionText())
    end
end

function NS.RefreshDirectory()
    if not mainFrame then
        return { recipes = {}, matchedPlayers = {}, totalRecipes = 0 }
    end

    -- Keep header title, shard pill badge & zero-noise version indicator fresh
    local shardLabel = (NS.FormatShardLabel and NS.FormatShardLabel()) or "Normal - Horde"
    if mainFrame.TitleText then
        mainFrame.TitleText:SetText("|cffffd100ZT-realm-dir|r")
    end
    if mainFrame.shardBadgeText then
        mainFrame.shardBadgeText:SetText("|cffcbd5e1" .. shardLabel .. "|r")
    end
    NS.RefreshVersionText()

    -- Filter & Search Scope bar labels
    if mainFrame.searchScopeBtn then
        mainFrame.searchScopeBtn:SetText(formatScopeButtonLabel(uiState.searchScope))
    end
    if mainFrame.searchScopeOptionButtons then
        for i = 1, #NS.SEARCH_SCOPES do
            local sk = NS.SEARCH_SCOPES[i]
            local ob = mainFrame.searchScopeOptionButtons[sk]
            if ob and type(ob.SetActive) == "function" then
                ob:SetActive(sk == (uiState.searchScope or "all"))
            end
        end
    end
    if mainFrame.onlineOnlyBtn then
        if type(mainFrame.onlineOnlyBtn.SetActiveStyle) == "function" then
            mainFrame.onlineOnlyBtn:SetActiveStyle(uiState.onlineOnly == true)
        end
        mainFrame.onlineOnlyBtn:SetText(uiState.onlineOnly and "Online Only: ON" or "Online Only: OFF")
    end
    if mainFrame.sortBtn then
        mainFrame.sortBtn:SetText(SORT_LABELS[uiState.sortMode] or "Sort: Online First")
    end
    if mainFrame.linkerToggleBtn and type(mainFrame.linkerToggleBtn.SetActive) == "function" then
        mainFrame.linkerToggleBtn:SetActive(uiState.linkerOpen == true)
    end
    if mainFrame.adminToggleBtn and type(mainFrame.adminToggleBtn.SetActive) == "function" then
        mainFrame.adminToggleBtn:SetActive(uiState.adminOpen == true)
    end
    if mainFrame.settingsBtn and type(mainFrame.settingsBtn.SetActive) == "function" then
        mainFrame.settingsBtn:SetActive(uiState.settingsOpen == true)
    end
    if mainFrame.tipsBtn and type(mainFrame.tipsBtn.SetActive) == "function" then
        mainFrame.tipsBtn:SetActive(uiState.tipsOpen == true)
    end
    if uiState.tipsOpen and type(NS.RefreshTipsPanel) == "function" then
        NS.RefreshTipsPanel()
    end
    if mainFrame.levelResetBtn then
        if (uiState.minLevel or 1) > 1 or (uiState.maxLevel or 60) < 60 or uiState.qualityFilter ~= nil then
            mainFrame.levelResetBtn:Show()
        else
            mainFrame.levelResetBtn:Hide()
        end
    end

    local query = uiState.query or ""
    if mainFrame.searchBox and type(mainFrame.searchBox.GetText) == "function" then
        query = mainFrame.searchBox:GetText() or ""
        uiState.query = query
    end
    if mainFrame.searchClearBtn then
        if query ~= "" then
            mainFrame.searchClearBtn:Show()
        else
            mainFrame.searchClearBtn:Hide()
        end
    end

    local filterSig = table.concat({
        query,
        tostring(uiState.searchScope or "all"),
        tostring(uiState.selectedProfession or ""),
        tostring(uiState.onlineOnly == true),
        tostring(uiState.sortMode or "online_first"),
        tostring(uiState.minLevel or 1),
        tostring(uiState.maxLevel or 60),
        tostring(uiState.qualityFilter or "all"),
    }, "|")
    if uiState.lastFilterSig ~= filterSig then
        uiState.recipeScrollOffset = 0
        uiState.lastFilterSig = filterSig
    end

    local result = NS.QueryDirectory({
        query = query,
        scope = uiState.searchScope,
        profession = uiState.selectedProfession,
        onlineOnly = uiState.onlineOnly,
        sortMode = uiState.sortMode,
        minLevel = uiState.minLevel or 1,
        maxLevel = uiState.maxLevel or 60,
        quality = uiState.qualityFilter,
    })
    uiState.lastQueryResult = result
    mainFrame.lastQueryResult = result

    local prevSelected = uiState.selectedRecipe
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

    if prevSelected ~= uiState.selectedRecipe then
        uiState.crafterScrollOffset = 0
    end

    NS.RenderRecipeList()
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
        mainFrame.searchScopeBtn:SetText(formatScopeButtonLabel(norm))
    end
    NS.RefreshDirectory()
    return true, norm
end

local function updateLevelQualityResetButton()
    if mainFrame and mainFrame.levelResetBtn then
        local hasLevel = (uiState.minLevel or 1) > 1 or (uiState.maxLevel or 60) < 60
        local hasQuality = (uiState.qualityFilter ~= nil)
        if hasLevel or hasQuality then
            mainFrame.levelResetBtn:Show()
        else
            mainFrame.levelResetBtn:Hide()
        end
    end
end

function NS.GetQualityFilter()
    return uiState.qualityFilter
end

function NS.SetQualityFilter(qualityOrKey)
    local qVal = normalizeQualityFilter(qualityOrKey)
    uiState.qualityFilter = qVal
    if mainFrame and mainFrame.qualityFilterMenu then
        mainFrame.qualityFilterMenu:Hide()
    end
    if mainFrame and mainFrame.qualityFilterBtn then
        mainFrame.qualityFilterBtn:SetText(formatQualityButtonLabel(qVal))
    end
    updateLevelQualityResetButton()
    NS.RefreshDirectory()
    return qVal
end

function NS.GetLevelRange()
    return uiState.minLevel or 1, uiState.maxLevel or 60
end

function NS.SetLevelRange(minLvl, maxLvl)
    local minV = tonumber(minLvl)
    local maxV = tonumber(maxLvl)
    if minV == nil then minV = 1 end
    if maxV == nil then maxV = 60 end
    minV = math.max(1, math.min(60, math.floor(minV)))
    maxV = math.max(1, math.min(60, math.floor(maxV)))
    if minV > maxV then
        minV, maxV = maxV, minV
    end
    uiState.minLevel = minV
    uiState.maxLevel = maxV

    if mainFrame then
        uiState._updatingLevelBoxes = true
        if mainFrame.minLevelBox and type(mainFrame.minLevelBox.SetText) == "function" then
            if mainFrame.minLevelBox:GetText() ~= tostring(minV) then
                mainFrame.minLevelBox:SetText(tostring(minV))
            end
        end
        if mainFrame.maxLevelBox and type(mainFrame.maxLevelBox.SetText) == "function" then
            if mainFrame.maxLevelBox:GetText() ~= tostring(maxV) then
                mainFrame.maxLevelBox:SetText(tostring(maxV))
            end
        end
        uiState._updatingLevelBoxes = false
        updateLevelQualityResetButton()
    end

    NS.RefreshDirectory()
    return minV, maxV
end

function NS.ApplyMinimapVisibility()
    local s = (type(NS.GetSettings) == "function" and NS.GetSettings())
        or (type(ZTRealmDirDB) == "table" and ZTRealmDirDB.settings)
        or {}
    local show = (s.showMinimap ~= false)
    local btn = minimapButton or NS.MinimapButton or _G.ZTRealmDirMinimapButton
    if btn then
        if show then
            if type(btn.Show) == "function" then btn:Show() end
        else
            if type(btn.Hide) == "function" then btn:Hide() end
        end
    end
    return show
end

function NS.RefreshSettingsPanel()
    if not mainFrame or not mainFrame.settingsPanel then
        return false
    end
    local s = (type(NS.GetSettings) == "function" and NS.GetSettings())
        or (type(ZTRealmDirDB) == "table" and ZTRealmDirDB.settings)
        or {}
    local status = (type(NS.GetAuctionatorStatus) == "function" and NS.GetAuctionatorStatus())
        or { available = false, enabled = false, label = "Not Detected" }

    if mainFrame.optAuctionatorStatusText then
        if status.enabled then
            mainFrame.optAuctionatorStatusText:SetText("|cff22c55e" .. tostring(status.label) .. "|r")
        elseif status.available then
            mainFrame.optAuctionatorStatusText:SetText("|cff94a3b8" .. tostring(status.label) .. "|r")
        else
            mainFrame.optAuctionatorStatusText:SetText("|cfff59e0b" .. tostring(status.label) .. "|r")
        end
    end

    local function syncToggle(btn, label, active)
        if not btn then return end
        if type(btn.SetActive) == "function" then
            btn:SetActive(active == true)
        end
        btn:SetText(label .. ": " .. (active and "ON" or "OFF"))
    end

    syncToggle(mainFrame.optEnableAuctionator, "Auctionator Connector", s.enableAuctionator ~= false)
    syncToggle(mainFrame.optShowPrices, "Show Active Pricing", s.showAuctionatorPrices ~= false)
    syncToggle(mainFrame.optEnableTooltips, "Item/Spell Tooltips", s.enableTooltips ~= false)
    syncToggle(mainFrame.optShowMinimap, "Minimap Button", s.showMinimap ~= false)
    syncToggle(mainFrame.optAutoJoin, "Auto-Join ZTRealmDir", s.autoJoinChannel ~= false)
    syncToggle(mainFrame.optParseTrade, "Passive Trade Parser", s.parseTradeChat ~= false)

    if mainFrame.optListPrefixBox and type(mainFrame.optListPrefixBox.SetText) == "function" then
        local desired = type(s.shoppingListPrefix) == "string" and s.shoppingListPrefix or "ZT-realm-dir: "
        if mainFrame.optListPrefixBox:GetText() ~= desired then
            mainFrame.optListPrefixBox._syncing = true
            mainFrame.optListPrefixBox:SetText(desired)
            mainFrame.optListPrefixBox._syncing = false
        end
    end
    return true
end

function NS.ToggleSettingsPanel(forceState)
    if not mainFrame or not mainFrame.settingsPanel then
        return false
    end
    local open = (forceState ~= nil) and (forceState == true) or (not uiState.settingsOpen)
    uiState.settingsOpen = open
    if mainFrame.searchScopeMenu then
        mainFrame.searchScopeMenu:Hide()
    end
    if mainFrame.qualityFilterMenu then
        mainFrame.qualityFilterMenu:Hide()
    end
    if open then
        uiState.linkerOpen = false
        uiState.adminOpen = false
        uiState.tipsOpen = false
        if mainFrame.linkerPanel then mainFrame.linkerPanel:Hide() end
        if mainFrame.adminPanel then mainFrame.adminPanel:Hide() end
        if mainFrame.tipsPanel then mainFrame.tipsPanel:Hide() end
        if mainFrame.searchBarContainer then mainFrame.searchBarContainer:Hide() end
        if mainFrame.filterBar then mainFrame.filterBar:Hide() end
        if mainFrame.levelFilterBar then mainFrame.levelFilterBar:Hide() end
        if mainFrame.centerDirPanel then mainFrame.centerDirPanel:Hide() end
        NS.RefreshSettingsPanel()
        mainFrame.settingsPanel:Show()
    else
        mainFrame.settingsPanel:Hide()
        if not uiState.tipsOpen then
            if mainFrame.searchBarContainer then mainFrame.searchBarContainer:Show() end
            if mainFrame.filterBar then mainFrame.filterBar:Show() end
            if mainFrame.levelFilterBar then mainFrame.levelFilterBar:Show() end
            if mainFrame.centerDirPanel then mainFrame.centerDirPanel:Show() end
        end
    end
    if mainFrame.settingsBtn and type(mainFrame.settingsBtn.SetActive) == "function" then
        mainFrame.settingsBtn:SetActive(uiState.settingsOpen == true)
    end
    if mainFrame.tipsBtn and type(mainFrame.tipsBtn.SetActive) == "function" then
        mainFrame.tipsBtn:SetActive(uiState.tipsOpen == true)
    end
    NS.RefreshDirectory()
    return uiState.settingsOpen
end

local function formatKindBadge(kind)
    if kind == "enchant" then
        return "|cffa855f7[Ench]|r"
    elseif kind == "spike" then
        return "|cfff59e0b[Spike]|r"
    end
    return "|cff38bdf8[Craft]|r"
end

local function formatTipCoin(copper)
    local val = tonumber(copper) or 0
    if type(NS.FormatCopper) == "function" then
        return NS.FormatCopper(val)
    end
    return tostring(val) .. "c"
end

function NS.RefreshTipsPanel()
    if not mainFrame or not mainFrame.tipsPanel then
        return false
    end

    local isAdmin = (NS.IsLocalAdmin and NS.IsLocalAdmin()) == true
    if (not isAdmin) or (uiState.tipsSubTab ~= "admin") or (not mainFrame.tipsAdminView) then
        uiState.tipsSubTab = "mine"
    end

    if mainFrame.tipsTabMineBtn and type(mainFrame.tipsTabMineBtn.SetActive) == "function" then
        mainFrame.tipsTabMineBtn:SetActive(uiState.tipsSubTab == "mine")
    end
    if mainFrame.tipsTabAdminBtn and type(mainFrame.tipsTabAdminBtn.SetActive) == "function" then
        mainFrame.tipsTabAdminBtn:SetActive(uiState.tipsSubTab == "admin")
    end

    if uiState.tipsSubTab == "admin" and isAdmin and mainFrame.tipsAdminView then
        if mainFrame.tipsMineView then mainFrame.tipsMineView:Hide() end
        mainFrame.tipsAdminView:Show()

        local summary = (type(NS.GetAdminTipSummary) == "function" and NS.GetAdminTipSummary()) or {
            todayCopper = 0,
            weekCopper = 0,
            allTimeCopper = 0,
            totalCount = 0,
            uniqueCrafters = 0,
            viaProfDirCopper = 0,
            viaProfDirCount = 0,
            viaProfDirPct = 0,
            byKind = {
                craft = { count = 0, copper = 0 },
                enchant = { count = 0, copper = 0 },
                spike = { count = 0, copper = 0 },
            },
            topCrafters = {},
            topRecipes = {},
            recent = {},
        }
        mainFrame.lastAdminTipSummary = summary

        if mainFrame.tipsAdminTotalsText then
            mainFrame.tipsAdminTotalsText:SetText(string.format(
                "|cff94a3b8Today:|r %s   |cff94a3b87d:|r %s   |cff94a3b8All:|r %s",
                formatTipCoin(summary.todayCopper),
                formatTipCoin(summary.weekCopper),
                formatTipCoin(summary.allTimeCopper)
            ))
        end
        if mainFrame.tipsAdminProfDirText then
            mainFrame.tipsAdminProfDirText:SetText(string.format(
                "|cff22c55evia ZT-realm-dir:|r %s (%d%%)   |cff94a3b8Crafters:|r |cfff1f5f9%d|r   |cff94a3b8Tips:|r |cfff1f5f9%d|r",
                formatTipCoin(summary.viaProfDirCopper),
                tonumber(summary.viaProfDirPct) or 0,
                tonumber(summary.uniqueCrafters) or 0,
                tonumber(summary.totalCount) or 0
            ))
        end
        if mainFrame.tipsAdminKindText then
            local bk = summary.byKind or {}
            local c = bk.craft or { count = 0, copper = 0 }
            local e = bk.enchant or { count = 0, copper = 0 }
            local s = bk.spike or { count = 0, copper = 0 }
            mainFrame.tipsAdminKindText:SetText(string.format(
                "|cff38bdf8Craft:|r %d (%s)  |cffa855f7Ench:|r %d (%s)  |cfff59e0bSpike:|r %d (%s)",
                c.count, formatTipCoin(c.copper),
                e.count, formatTipCoin(e.copper),
                s.count, formatTipCoin(s.copper)
            ))
        end

        if mainFrame.tipsAdminCrafterLines then
            local topC = summary.topCrafters or {}
            for i = 1, #mainFrame.tipsAdminCrafterLines do
                local fs = mainFrame.tipsAdminCrafterLines[i]
                local entry = topC[i]
                if entry then
                    fs:SetText(string.format(
                        "|cffffd100%d.|r |cfff1f5f9%s|r  %s |cff94a3b8(%d, avg %s)|r",
                        i, entry.name, formatTipCoin(entry.totalCopper), entry.count, formatTipCoin(entry.avgCopper)
                    ))
                elseif i == 1 then
                    fs:SetText("|cff64748bNo shard crafter tips reported yet.|r")
                else
                    fs:SetText("")
                end
            end
        end

        if mainFrame.tipsAdminRecipeLines then
            local topR = summary.topRecipes or {}
            for i = 1, #mainFrame.tipsAdminRecipeLines do
                local fs = mainFrame.tipsAdminRecipeLines[i]
                local entry = topR[i]
                if entry then
                    fs:SetText(string.format(
                        "|cffffd100%d.|r |cfff1f5f9%s|r  avg %s |cff94a3b8(%dx, %s)|r",
                        i, entry.recipe, formatTipCoin(entry.avgCopper), entry.count, formatTipCoin(entry.totalCopper)
                    ))
                elseif i == 1 then
                    fs:SetText("|cff64748bNo recipe tip data yet.|r")
                else
                    fs:SetText("")
                end
            end
        end

        local feed = summary.recent or {}
        local totalFeed = #feed
        local maxOffset = math.max(0, totalFeed - TIPS_ADMIN_FEED_ROWS)
        local offset = math.max(0, math.min(uiState.tipsAdminScrollOffset or 0, maxOffset))
        uiState.tipsAdminScrollOffset = offset

        if mainFrame.tipsAdminFeedHeader then
            mainFrame.tipsAdminFeedHeader:SetText(string.format("|cffffd100RECENT SHARD TIP FEED|r |cff94a3b8(%d)|r", totalFeed))
        end
        local sbShown = false
        if mainFrame.tipsAdminScrollbar and type(mainFrame.tipsAdminScrollbar.UpdateState) == "function" then
            sbShown = mainFrame.tipsAdminScrollbar:UpdateState(totalFeed, TIPS_ADMIN_FEED_ROWS, offset)
        end
        local rowWidth = sbShown and 420 or 432
        if mainFrame.tipsAdminEmptyText then
            if totalFeed == 0 then
                mainFrame.tipsAdminEmptyText:Show()
            else
                mainFrame.tipsAdminEmptyText:Hide()
            end
        end
        if mainFrame.tipsAdminRows then
            for slot = 1, TIPS_ADMIN_FEED_ROWS do
                local row = mainFrame.tipsAdminRows[slot]
                local item = feed[offset + slot]
                if row then
                    if item then
                        row:SetWidth(rowWidth)
                        local badge = formatKindBadge(item.kind)
                        local pdTag = item.viaProfDir and " |cff22c55e[ZT-realm-dir]|r" or ""
                        row.leftText:SetText(string.format(
                            "%s |cfff1f5f9%s|r |cff94a3b8-|r |cffcbd5e1%s|r%s",
                            badge, tostring(item.crafterName or ""), tostring(item.recipe or ""), pdTag
                        ))
                        row.rightText:SetText(formatTipCoin(item.tipCopper))
                        row:Show()
                    else
                        row:Hide()
                    end
                end
            end
        end
        return true
    end

    -- Default / Regular User View: My Tips & Creations (strictly local to this character)
    if mainFrame.tipsAdminView then mainFrame.tipsAdminView:Hide() end
    if mainFrame.tipsMineView then mainFrame.tipsMineView:Show() end

    local summary = (type(NS.GetLocalTipSummary) == "function" and NS.GetLocalTipSummary()) or {
        todayCopper = 0,
        weekCopper = 0,
        allTimeCopper = 0,
        totalCount = 0,
        viaProfDirCopper = 0,
        viaProfDirCount = 0,
        byKind = {
            craft = { count = 0, copper = 0 },
            enchant = { count = 0, copper = 0 },
            spike = { count = 0, copper = 0 },
        },
        topRecipes = {},
        recent = {},
    }
    local crafted = (type(NS.GetLocalCraftedSummary) == "function" and NS.GetLocalCraftedSummary()) or {
        totalCreated = 0,
        totalTipped = 0,
        totalTipCopper = 0,
        recipes = {},
        recent = {},
    }
    mainFrame.lastLocalTipSummary = summary
    mainFrame.lastLocalCraftedSummary = crafted

    if mainFrame.tipsMineEarningsText then
        mainFrame.tipsMineEarningsText:SetText(string.format(
            "|cff94a3b8Today:|r %s   |cff94a3b87d:|r %s   |cff94a3b8All-Time:|r %s",
            formatTipCoin(summary.todayCopper),
            formatTipCoin(summary.weekCopper),
            formatTipCoin(summary.allTimeCopper)
        ))
    end
    if mainFrame.tipsMineProfDirText then
        mainFrame.tipsMineProfDirText:SetText(string.format(
            "|cff22c55evia ZT-realm-dir:|r %s (%d)   |cff94a3b8Items Created:|r |cfff1f5f9%d|r |cff94a3b8(%d tipped)|r",
            formatTipCoin(summary.viaProfDirCopper),
            tonumber(summary.viaProfDirCount) or 0,
            tonumber(crafted.totalCreated) or 0,
            tonumber(crafted.totalTipped) or 0
        ))
    end
    if mainFrame.tipsMineKindText then
        local bk = summary.byKind or {}
        local c = bk.craft or { count = 0, copper = 0 }
        local e = bk.enchant or { count = 0, copper = 0 }
        local s = bk.spike or { count = 0, copper = 0 }
        mainFrame.tipsMineKindText:SetText(string.format(
            "|cff38bdf8Crafts:|r %d (%s)  |cffa855f7Enchants:|r %d (%s)  |cfff59e0bSpikes/Kits:|r %d (%s)",
            c.count, formatTipCoin(c.copper),
            e.count, formatTipCoin(e.copper),
            s.count, formatTipCoin(s.copper)
        ))
    end

    if mainFrame.tipsMineTopLines then
        local topList = crafted.recipes or {}
        for i = 1, #mainFrame.tipsMineTopLines do
            local fs = mainFrame.tipsMineTopLines[i]
            local entry = topList[i]
            if entry then
                local tipStr = (entry.tippedCount > 0)
                    and string.format("  |cff94a3b8Tips:|r %s (%d, avg %s)", formatTipCoin(entry.totalTipCopper), entry.tippedCount, formatTipCoin(entry.avgTipCopper))
                    or "  |cff64748bNo tips yet|r"
                fs:SetText(string.format(
                    "%s |cfff1f5f9%s|r |cff94a3b8x%d created|r%s",
                    formatKindBadge(entry.kind), entry.name, entry.count, tipStr
                ))
            elseif i == 1 then
                fs:SetText("|cff64748bCraft an item, apply an enchant/spike, or receive a trade tip to start tracking.|r")
            else
                fs:SetText("")
            end
        end
    end

    local ledger = summary.recent or {}
    local totalLedger = #ledger
    local maxOffset = math.max(0, totalLedger - TIPS_LEDGER_VISIBLE_ROWS)
    local offset = math.max(0, math.min(uiState.tipsScrollOffset or 0, maxOffset))
    uiState.tipsScrollOffset = offset

    if mainFrame.tipsMineLedgerHeader then
        mainFrame.tipsMineLedgerHeader:SetText(string.format("|cffffd100RECENT TIP LEDGER|r |cff94a3b8(%d)|r", totalLedger))
    end
    local sbShown = false
    if mainFrame.tipsMineScrollbar and type(mainFrame.tipsMineScrollbar.UpdateState) == "function" then
        sbShown = mainFrame.tipsMineScrollbar:UpdateState(totalLedger, TIPS_LEDGER_VISIBLE_ROWS, offset)
    end
    local rowWidth = sbShown and 420 or 432
    if mainFrame.tipsMineEmptyText then
        if totalLedger == 0 then
            mainFrame.tipsMineEmptyText:Show()
        else
            mainFrame.tipsMineEmptyText:Hide()
        end
    end
    if mainFrame.tipsMineRows then
        for slot = 1, TIPS_LEDGER_VISIBLE_ROWS do
            local row = mainFrame.tipsMineRows[slot]
            local item = ledger[offset + slot]
            if row then
                if item then
                    row:SetWidth(rowWidth)
                    row._tipId = item.id
                    local badge = formatKindBadge(item.kind)
                    local custPart = (type(item.customer) == "string" and item.customer ~= "")
                        and (" |cff94a3b8(" .. item.customer .. ")|r") or ""
                    local pdTag = item.viaProfDir and " |cff22c55e[ZT-realm-dir]|r" or ""
                    local mailTag = (item.source == "mail") and " |cff7dd3fc[Mail]|r" or ""
                    row.leftText:SetText(badge .. " |cfff1f5f9" .. tostring(item.recipe or "") .. "|r" .. custPart .. pdTag .. mailTag)
                    row.rightText:SetText(formatTipCoin(item.tipCopper))
                    row:Show()
                else
                    row._tipId = nil
                    row:Hide()
                end
            end
        end
    end
    return true
end

function NS.SetTipsSubTab(tab)
    if tab == "admin" and NS.IsLocalAdmin and NS.IsLocalAdmin() and mainFrame and mainFrame.tipsAdminView then
        uiState.tipsSubTab = "admin"
    else
        uiState.tipsSubTab = "mine"
    end
    NS.RefreshTipsPanel()
    return uiState.tipsSubTab
end

function NS.ScrollTipsLedger(delta)
    local summary = (type(NS.GetLocalTipSummary) == "function" and NS.GetLocalTipSummary()) or { recent = {} }
    local maxOffset = math.max(0, #(summary.recent or {}) - TIPS_LEDGER_VISIBLE_ROWS)
    uiState.tipsScrollOffset = math.max(0, math.min((uiState.tipsScrollOffset or 0) + (tonumber(delta) or 0), maxOffset))
    NS.RefreshTipsPanel()
    return uiState.tipsScrollOffset
end

function NS.ScrollAdminTipsFeed(delta)
    if not (NS.IsLocalAdmin and NS.IsLocalAdmin()) then
        return 0
    end
    local summary = (type(NS.GetAdminTipSummary) == "function" and NS.GetAdminTipSummary()) or { recent = {} }
    local maxOffset = math.max(0, #(summary.recent or {}) - TIPS_ADMIN_FEED_ROWS)
    uiState.tipsAdminScrollOffset = math.max(0, math.min((uiState.tipsAdminScrollOffset or 0) + (tonumber(delta) or 0), maxOffset))
    NS.RefreshTipsPanel()
    return uiState.tipsAdminScrollOffset
end

function NS.ToggleTipsPanel(forceState)
    if not mainFrame or not mainFrame.tipsPanel then
        return false
    end
    local open = (forceState ~= nil) and (forceState == true) or (not uiState.tipsOpen)
    uiState.tipsOpen = open
    if mainFrame.searchScopeMenu then
        mainFrame.searchScopeMenu:Hide()
    end
    if mainFrame.qualityFilterMenu then
        mainFrame.qualityFilterMenu:Hide()
    end
    if open then
        uiState.linkerOpen = false
        uiState.adminOpen = false
        uiState.settingsOpen = false
        if mainFrame.linkerPanel then mainFrame.linkerPanel:Hide() end
        if mainFrame.adminPanel then mainFrame.adminPanel:Hide() end
        if mainFrame.settingsPanel then mainFrame.settingsPanel:Hide() end
        if mainFrame.searchBarContainer then mainFrame.searchBarContainer:Hide() end
        if mainFrame.filterBar then mainFrame.filterBar:Hide() end
        if mainFrame.levelFilterBar then mainFrame.levelFilterBar:Hide() end
        if mainFrame.centerDirPanel then mainFrame.centerDirPanel:Hide() end
        NS.RefreshTipsPanel()
        mainFrame.tipsPanel:Show()
    else
        mainFrame.tipsPanel:Hide()
        if not uiState.settingsOpen then
            if mainFrame.searchBarContainer then mainFrame.searchBarContainer:Show() end
            if mainFrame.filterBar then mainFrame.filterBar:Show() end
            if mainFrame.levelFilterBar then mainFrame.levelFilterBar:Show() end
            if mainFrame.centerDirPanel then mainFrame.centerDirPanel:Show() end
        end
    end
    if mainFrame.tipsBtn and type(mainFrame.tipsBtn.SetActive) == "function" then
        mainFrame.tipsBtn:SetActive(uiState.tipsOpen == true)
    end
    if mainFrame.settingsBtn and type(mainFrame.settingsBtn.SetActive) == "function" then
        mainFrame.settingsBtn:SetActive(uiState.settingsOpen == true)
    end
    NS.RefreshDirectory()
    return uiState.tipsOpen
end

function NS.SelectProfession(prof)
    if prof == nil or prof == "" or tostring(prof):lower() == "all" then
        uiState.selectedProfession = nil
    else
        uiState.selectedProfession = (NS.NormalizeProfession and NS.NormalizeProfession(prof)) or tostring(prof)
    end
    uiState.selectedRecipe = nil
    if uiState.settingsOpen then
        NS.ToggleSettingsPanel(false)
    end
    if uiState.tipsOpen then
        NS.ToggleTipsPanel(false)
    end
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
        uiState.settingsOpen = false
        uiState.tipsOpen = false
        if mainFrame.adminPanel then mainFrame.adminPanel:Hide() end
        if mainFrame.settingsPanel then mainFrame.settingsPanel:Hide() end
        if mainFrame.tipsPanel then mainFrame.tipsPanel:Hide() end
        if mainFrame.searchBarContainer then mainFrame.searchBarContainer:Show() end
        if mainFrame.filterBar then mainFrame.filterBar:Show() end
        if mainFrame.levelFilterBar then mainFrame.levelFilterBar:Hide() end
        mainFrame.centerDirPanel:Hide()
        mainFrame.linkerPanel:Show()
        if mainFrame.linkerProfBox and uiState.selectedProfession then
            mainFrame.linkerProfBox:SetText(uiState.selectedProfession)
        end
    else
        mainFrame.linkerPanel:Hide()
        if not uiState.settingsOpen and not uiState.tipsOpen then
            if mainFrame.levelFilterBar then mainFrame.levelFilterBar:Show() end
            mainFrame.centerDirPanel:Show()
        end
    end
    NS.RefreshDirectory()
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
        uiState.settingsOpen = false
        uiState.tipsOpen = false
        if mainFrame.linkerPanel then mainFrame.linkerPanel:Hide() end
        if mainFrame.settingsPanel then mainFrame.settingsPanel:Hide() end
        if mainFrame.tipsPanel then mainFrame.tipsPanel:Hide() end
        if mainFrame.searchBarContainer then mainFrame.searchBarContainer:Show() end
        if mainFrame.filterBar then mainFrame.filterBar:Show() end
        if mainFrame.levelFilterBar then mainFrame.levelFilterBar:Hide() end
        mainFrame.centerDirPanel:Hide()
        mainFrame.adminPanel:Show()
    else
        mainFrame.adminPanel:Hide()
        if not uiState.settingsOpen and not uiState.tipsOpen then
            if mainFrame.levelFilterBar then mainFrame.levelFilterBar:Show() end
            mainFrame.centerDirPanel:Show()
        end
    end
    NS.RefreshDirectory()
    return uiState.adminOpen
end

-- ============================================================================
-- Draggable Minimap Button (Pure Lua, Persists ZTRealmDirDB.settings.minimapAngle)
-- ============================================================================

local function getSavedMinimapAngle()
    if type(ZTRealmDirDB) == "table" and type(ZTRealmDirDB.settings) == "table"
        and type(ZTRealmDirDB.settings.minimapAngle) == "number"
    then
        return ZTRealmDirDB.settings.minimapAngle
    end
    return 220
end

local function saveMinimapAngle(angle)
    if NS.EnsureDB then
        NS.EnsureDB()
    end
    if type(ZTRealmDirDB) ~= "table" then
        ZTRealmDirDB = {}
    end
    if type(ZTRealmDirDB.settings) ~= "table" then
        ZTRealmDirDB.settings = {}
    end
    ZTRealmDirDB.settings.minimapAngle = angle
end

function NS.UpdateMinimapButtonPosition(angle)
    if not minimapButton or type(Minimap) ~= "table" then
        return false
    end
    local deg = tonumber(angle) or getSavedMinimapAngle()
    local rad = math.rad(deg)
    local radius = 80
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    if type(minimapButton.ClearAllPoints) == "function" then
        minimapButton:ClearAllPoints()
    end
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
    minimapButton._angle = deg
    return true
end

function NS.BuildMinimapButton(forceRebuild)
    if type(Minimap) ~= "table" then
        return nil
    end
    if minimapButton and not forceRebuild then
        NS.UpdateMinimapButtonPosition(getSavedMinimapAngle())
        return minimapButton
    end

    local btn = CreateFrame("Button", "ZTRealmDirMinimapButton", Minimap)
    btn:SetSize(31, 31)
    if type(btn.SetFrameStrata) == "function" then
        btn:SetFrameStrata("MEDIUM")
    end
    if type(btn.SetFrameLevel) == "function" then
        btn:SetFrameLevel(8)
    end
    btn:SetMovable(true)
    btn:EnableMouse(true)
    if type(btn.RegisterForClicks) == "function" then
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    end
    btn:RegisterForDrag("LeftButton")

    if type(btn.SetHighlightTexture) == "function" then
        btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    end

    if type(btn.CreateTexture) == "function" then
        btn.bg = btn:CreateTexture(nil, "BACKGROUND")
        if btn.bg then
            btn.bg:SetSize(22, 22)
            btn.bg:SetPoint("CENTER", btn, "CENTER", 0, 0)
            setTextureColor(btn.bg, THEME.windowBg)
        end

        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        if btn.icon then
            btn.icon:SetSize(20, 20)
            btn.icon:SetPoint("CENTER", btn, "CENTER", 0, 1)
            if type(btn.icon.SetTexture) == "function" then
                btn.icon:SetTexture(NS.ICON_TEXTURE or "Interface\\AddOns\\ZT-realm-dir\\Media\\Icon")
            end
            if type(btn.icon.SetTexCoord) == "function" then
                btn.icon:SetTexCoord(0, 1, 0, 1)
            end
        end

        btn.border = btn:CreateTexture(nil, "OVERLAY")
        if btn.border then
            btn.border:SetSize(53, 53)
            btn.border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
            if type(btn.border.SetTexture) == "function" then
                btn.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
            end
        end
    end

    btn:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            local res = NS.TriggerManualSync and NS.TriggerManualSync()
            if res then
                printMsg("Synced shard " .. tostring(res.shardKey) .. " (" .. tostring(res.scannedPackets) .. " delta packet(s) queued).")
            end
        else
            NS.ToggleUI()
        end
    end)

    btn:SetScript("OnDragStart", function(self)
        self._isDragging = true
        self:SetScript("OnUpdate", function()
            if type(GetCursorPosition) ~= "function" or type(Minimap.GetCenter) ~= "function" then
                return
            end
            local cx, cy = GetCursorPosition()
            local scale = (type(Minimap.GetEffectiveScale) == "function" and Minimap:GetEffectiveScale()) or 1
            if scale == 0 then scale = 1 end
            cx, cy = cx / scale, cy / scale
            local mx, my = Minimap:GetCenter()
            if mx and my then
                local deg = math.deg(math.atan2(cy - my, cx - mx))
                saveMinimapAngle(deg)
                NS.UpdateMinimapButtonPosition(deg)
            end
        end)
    end)

    btn:SetScript("OnDragStop", function(self)
        self._isDragging = false
        self:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnEnter", function(self)
        if type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("|cffffd100ZT-realm-dir|r")
            GameTooltip:AddLine("Shard: " .. ((NS.FormatShardLabel and NS.FormatShardLabel()) or "Normal - Horde"), 0.80, 0.84, 0.90)
            GameTooltip:AddLine("Left-Click: Toggle Directory", 0.95, 0.80, 0.25)
            GameTooltip:AddLine("Right-Click: Sync Directory", 0.45, 0.85, 0.60)
            GameTooltip:AddLine("Drag: Move Button", 0.60, 0.65, 0.72)
            GameTooltip:Show()
        end
    end)

    btn:SetScript("OnLeave", function()
        if type(GameTooltip) == "table" and type(GameTooltip.Hide) == "function" then
            GameTooltip:Hide()
        end
    end)

    minimapButton = btn
    NS.MinimapButton = btn
    NS.UpdateMinimapButtonPosition(getSavedMinimapAngle())
    NS.ApplyMinimapVisibility()
    return btn
end

-- ============================================================================
-- Frame Construction (900 x 540 Modern 3-Column Layout)
-- ============================================================================

local function registerEscapeClose(frameName)
    if type(UISpecialFrames) ~= "table" then
        return false
    end
    for i = 1, #UISpecialFrames do
        if UISpecialFrames[i] == frameName then
            return true
        end
    end
    table.insert(UISpecialFrames, frameName)
    return true
end

function NS.BuildUI(forceRebuild)
    if mainFrame and not forceRebuild then
        return mainFrame
    end

    recipeRows = {}
    crafterRows = {}
    uiState.linkerOpen = false
    uiState.adminOpen = false
    uiState.settingsOpen = false
    uiState.tipsOpen = false
    uiState.tipsSubTab = "mine"
    uiState.tipsScrollOffset = 0
    uiState.tipsAdminScrollOffset = 0
    uiState.minLevel = 1
    uiState.maxLevel = 60
    uiState.linkerRecipeFocused = false
    uiState.recipeScrollOffset = 0
    uiState.crafterScrollOffset = 0
    uiState.lastFilterSig = nil
    uiState.lastStatusRecipe = nil

    -- Custom frameless dark-slate BackdropTemplate window (zero BasicFrameTemplateWithInset!)
    local f = CreateFrame("Frame", "ZTRealmDirFrame", UIParent, getBackdropTemplate())
    f:SetSize(900, 540)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    if type(f.SetFrameStrata) == "function" then
        f:SetFrameStrata("HIGH")
    end
    applyBackdrop(f, THEME.windowBg, THEME.windowBorder)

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

    registerEscapeClose("ZTRealmDirFrame")

    -- Crisp 2px warm gold top accent bar
    f.topGoldBar = createColorBar(f, "OVERLAY", THEME.goldAccent)
    if f.topGoldBar then
        f.topGoldBar:SetHeight(2)
        f.topGoldBar:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
        f.topGoldBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    end

    -- Header Bar (34px tall)
    f.headerBar = CreateFrame("Frame", nil, f, getBackdropTemplate())
    f.headerBar:SetHeight(34)
    f.headerBar:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -3)
    f.headerBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -3)
    applyBackdrop(f.headerBar, THEME.headerBg, THEME.headerBorder)

    f.TitleText = f.headerBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.TitleText:SetPoint("LEFT", f.headerBar, "LEFT", 14, 0)
    f.TitleText:SetText("|cffffd100ZT-realm-dir|r")

    -- Dark pill badge for active shard (WoW-safe ASCII "Normal - Horde")
    f.shardBadge = CreateFrame("Frame", nil, f.headerBar, getBackdropTemplate())
    f.shardBadge:SetSize(134, 20)
    f.shardBadge:SetPoint("LEFT", f.TitleText, "RIGHT", 12, 0)
    applyBackdrop(f.shardBadge, THEME.insetBg, THEME.btnDefaultBorder)

    local shardLabel = (NS.FormatShardLabel and NS.FormatShardLabel()) or "Normal - Horde"
    f.shardBadgeText = f.shardBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.shardBadgeText:SetPoint("CENTER", f.shardBadge, "CENTER", 0, 0)
    f.shardBadgeText:SetText("|cffcbd5e1" .. shardLabel .. "|r")

    f.versionText = f.headerBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.versionText:SetPoint("LEFT", f.shardBadge, "RIGHT", 8, 0)
    f.versionText:SetText(formatHeaderVersionText())

    -- Top-header "My Professions" quick-launch secure pills (non-gathering crafting professions)
    f.myProfsLabel = f.headerBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.myProfsLabel:SetPoint("LEFT", f.versionText, "RIGHT", 14, 0)
    f.myProfsLabel:SetText("|cff94a3b8My Profs:|r")

    f.myProfEmptyText = f.headerBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.myProfEmptyText:SetPoint("LEFT", f.myProfsLabel, "RIGHT", 8, 0)
    f.myProfEmptyText:SetText("|cff64748bNo crafting profs|r")
    f.myProfEmptyText:Hide()

    f.myProfButtons = {}

    -- Custom flat close button (X) in top-right header
    f.closeBtn = createFlatButton(f.headerBar, 24, 22, "close")
    f.closeBtn:SetPoint("RIGHT", f.headerBar, "RIGHT", -8, 0)
    f.closeBtn:SetText("X")
    f.closeBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    -- Compact Settings pill button directly to the left of Close (X)
    f.settingsBtn = createFlatButton(f.headerBar, 64, 22, "pill")
    f.settingsBtn:SetPoint("RIGHT", f.closeBtn, "LEFT", -6, 0)
    f.settingsBtn:SetText("Settings")
    f.settingsBtn:SetScript("OnClick", function()
        NS.ToggleSettingsPanel()
    end)

    -- Compact Tips pill button directly to the left of Settings
    f.tipsBtn = createFlatButton(f.headerBar, 46, 22, "pill")
    f.tipsBtn:SetPoint("RIGHT", f.settingsBtn, "LEFT", -6, 0)
    f.tipsBtn:SetText("Tips")
    f.tipsBtn:SetScript("OnClick", function()
        NS.ToggleTipsPanel()
    end)

    -- ========================================================================
    -- LEFT COLUMN (180px): Professions Icon Sidebar Card + Profession Spotlight
    -- ========================================================================
    f.leftColumn = CreateFrame("Frame", nil, f)
    f.leftColumn:SetSize(180, 482)
    f.leftColumn:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -46)

    f.sidebarCard = createElevatedCard(f.leftColumn, 180, 288, nil)
    f.sidebarCard:SetPoint("TOPLEFT", f.leftColumn, "TOPLEFT", 0, 0)

    local sideHdr = f.sidebarCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sideHdr:SetPoint("TOPLEFT", f.sidebarCard, "TOPLEFT", 10, -8)
    sideHdr:SetText("|cff94a3b8PROFESSIONS|r")

    f.professionsHeaderBtn = createFlatButton(f.sidebarCard, 166, 28, "nav")
    f.professionsHeaderBtn:SetPoint("TOPLEFT", f.sidebarCard, "TOPLEFT", 7, -24)
    f.professionsHeaderBtn:SetIcon(PROFESSION_ICONS.All)
    f.professionsHeaderBtn:SetText("|cffffd100All Professions|r")
    f.professionsHeaderBtn:SetActive(true)
    f.professionsHeaderBtn:SetScript("OnClick", function()
        NS.SelectProfession(nil)
    end)

    local sideDivider = createColorBar(f.sidebarCard, "ARTWORK", THEME.divider)
    if sideDivider then
        sideDivider:SetHeight(1)
        sideDivider:SetPoint("TOPLEFT", f.sidebarCard, "TOPLEFT", 10, -56)
        sideDivider:SetPoint("TOPRIGHT", f.sidebarCard, "TOPRIGHT", -10, -56)
    end

    f.professionButtons = {}
    for i = 1, #NS.PROFESSIONS do
        local profName = NS.PROFESSIONS[i]
        local btn = createFlatButton(f.sidebarCard, 166, 28, "nav")
        btn:SetPoint("TOPLEFT", f.sidebarCard, "TOPLEFT", 7, -(62 + (i - 1) * 31))
        btn:SetIcon(PROFESSION_ICONS[profName] or PROFESSION_ICONS.All)
        btn:SetText("|cffcbd5e1" .. profName .. "|r")
        btn:SetScript("OnClick", function()
            NS.SelectProfession(profName)
        end)
        f.professionButtons[profName] = btn
        f.professionButtons[i] = btn
    end

    -- Bottom-left Per-Profession Player Spotlight card (with 2px gold top bar)
    f.profSpotlightCard = createElevatedCard(f.leftColumn, 180, 184, "top")
    f.profSpotlightCard:SetPoint("BOTTOMLEFT", f.leftColumn, "BOTTOMLEFT", 0, 0)

    f.profSpotlightCard.titleText = f.profSpotlightCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.profSpotlightCard.titleText:SetPoint("TOPLEFT", f.profSpotlightCard, "TOPLEFT", 10, -10)
    f.profSpotlightCard.titleText:SetPoint("RIGHT", f.profSpotlightCard, "RIGHT", -10, 0)
    if type(f.profSpotlightCard.titleText.SetJustifyH) == "function" then
        f.profSpotlightCard.titleText:SetJustifyH("LEFT")
    end

    f.profSpotlightCard.playerText = f.profSpotlightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.profSpotlightCard.playerText:SetPoint("TOPLEFT", f.profSpotlightCard.titleText, "BOTTOMLEFT", 0, -8)
    f.profSpotlightCard.playerText:SetPoint("RIGHT", f.profSpotlightCard, "RIGHT", -10, 0)
    if type(f.profSpotlightCard.playerText.SetJustifyH) == "function" then
        f.profSpotlightCard.playerText:SetJustifyH("LEFT")
    end

    f.profSpotlightCard.profText = f.profSpotlightCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.profSpotlightCard.profText:SetPoint("TOPLEFT", f.profSpotlightCard.playerText, "BOTTOMLEFT", 0, -5)
    f.profSpotlightCard.profText:SetPoint("RIGHT", f.profSpotlightCard, "RIGHT", -10, 0)
    if type(f.profSpotlightCard.profText.SetJustifyH) == "function" then
        f.profSpotlightCard.profText:SetJustifyH("LEFT")
    end

    f.profSpotlightCard.noteText = f.profSpotlightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.profSpotlightCard.noteText:SetPoint("TOPLEFT", f.profSpotlightCard.profText, "BOTTOMLEFT", 0, -6)
    f.profSpotlightCard.noteText:SetPoint("RIGHT", f.profSpotlightCard, "RIGHT", -10, 0)
    if type(f.profSpotlightCard.noteText.SetJustifyH) == "function" then
        f.profSpotlightCard.noteText:SetJustifyH("LEFT")
    end
    if type(f.profSpotlightCard.noteText.SetWordWrap) == "function" then
        f.profSpotlightCard.noteText:SetWordWrap(true)
    end

    f.profSpotlightCard.actionBtn = createFlatButton(f.profSpotlightCard, 160, 24, "pill")
    f.profSpotlightCard.actionBtn:SetPoint("BOTTOM", f.profSpotlightCard, "BOTTOM", 0, 10)
    f.profSpotlightCard.actionBtn:SetText("Whisper / Inspect")

    -- ========================================================================
    -- CENTER COLUMN (468px): Unified Search + Filter Strip + Elevated Cards
    -- ========================================================================
    f.centerColumn = CreateFrame("Frame", nil, f)
    f.centerColumn:SetSize(468, 482)
    f.centerColumn:SetPoint("TOPLEFT", f.leftColumn, "TOPRIGHT", 8, 0)

    -- Unified Search Bar Container (#05070d, 1px border, gold focus highlight)
    f.searchBarContainer = CreateFrame("Frame", nil, f.centerColumn, getBackdropTemplate())
    f.searchBarContainer:SetSize(468, 26)
    f.searchBarContainer:SetPoint("TOPLEFT", f.centerColumn, "TOPLEFT", 0, 0)
    applyBackdrop(f.searchBarContainer, THEME.searchBg, THEME.insetBorder)

    -- Scope Dropdown Button attached directly to LEFT edge of Search input
    f.searchScopeBtn = createFlatButton(f.searchBarContainer, 140, 24, "ghost")
    f.searchScopeBtn:SetPoint("TOPLEFT", f.searchBarContainer, "TOPLEFT", 1, -1)
    f.searchScopeBtn:SetText(formatScopeButtonLabel(uiState.searchScope))

    -- Vertical 1px divider between Scope Dropdown and Search Input
    f.searchDivider = createColorBar(f.searchBarContainer, "OVERLAY", THEME.divider)
    if f.searchDivider then
        f.searchDivider:SetSize(1, 16)
        f.searchDivider:SetPoint("LEFT", f.searchScopeBtn, "RIGHT", 0, 0)
    end

    -- Flat Search Input anchored directly to searchScopeBtn
    f.searchBox = createModernInput(
        f.searchBarContainer,
        300,
        24,
        "Search recipes, players, or materials...",
        { borderless = true, focusFrame = f.searchBarContainer, rightInset = 24 }
    )
    f.searchBox:SetPoint("LEFT", f.searchScopeBtn, "RIGHT", 2, 0)
    f.searchBox._onTextChanged = function()
        NS.RefreshDirectory()
    end
    f.searchBox._onFocusGained = function()
        if f.searchScopeMenu then
            f.searchScopeMenu:Hide()
        end
    end

    -- Quick Clear "X" button inside search bar
    f.searchClearBtn = createFlatButton(f.searchBarContainer, 22, 22, "ghost")
    f.searchClearBtn:SetPoint("RIGHT", f.searchBarContainer, "RIGHT", -4, 0)
    f.searchClearBtn:SetText("|cff94a3b8X|r")
    f.searchClearBtn:SetScript("OnClick", function()
        f.searchBox:SetText("")
        if type(f.searchBox.ClearFocus) == "function" then
            f.searchBox:ClearFocus()
        end
    end)
    f.searchClearBtn:Hide()

    -- Floating Elevated Scope Dropdown Menu (DIALOG strata, Level 50, gold border)
    f.searchScopeMenu = CreateFrame("Frame", nil, f.centerColumn, getBackdropTemplate())
    f.searchScopeMenu:SetSize(160, 108)
    f.searchScopeMenu:SetPoint("TOPLEFT", f.searchScopeBtn, "BOTTOMLEFT", -1, -3)
    applyBackdrop(f.searchScopeMenu, THEME.menuBg, THEME.goldBorder)
    if type(f.searchScopeMenu.SetFrameStrata) == "function" then
        f.searchScopeMenu:SetFrameStrata("DIALOG")
    end
    if type(f.searchScopeMenu.SetFrameLevel) == "function" then
        f.searchScopeMenu:SetFrameLevel(50)
    end
    f.searchScopeMenu:Hide()

    f.searchScopeOptionButtons = {}
    for i = 1, #NS.SEARCH_SCOPES do
        local scopeKey = NS.SEARCH_SCOPES[i]
        local scopeLabel = SEARCH_SCOPE_LABELS[scopeKey]
        local optBtn = createFlatButton(f.searchScopeMenu, 148, 22, "ghost")
        optBtn:SetPoint("TOPLEFT", f.searchScopeMenu, "TOPLEFT", 6, -(6 + (i - 1) * 24))
        optBtn:SetText(scopeLabel)
        optBtn.scopeKey = scopeKey
        optBtn:SetScript("OnClick", function()
            NS.SetSearchScope(scopeKey)
        end)
        f.searchScopeOptionButtons[scopeKey] = optBtn
        f.searchScopeOptionButtons[i] = optBtn
    end

    f.searchScopeBtn:SetScript("OnClick", function()
        if f.qualityFilterMenu then
            f.qualityFilterMenu:Hide()
        end
        if f.searchScopeMenu:IsShown() then
            f.searchScopeMenu:Hide()
        else
            f.searchScopeMenu:Show()
        end
    end)

    -- Filter Options Toolbar Strip directly below Search (y=-30, 24px tall)
    f.filterBar = CreateFrame("Frame", nil, f.centerColumn)
    f.filterBar:SetSize(468, 24)
    f.filterBar:SetPoint("TOPLEFT", f.centerColumn, "TOPLEFT", 0, -30)

    f.onlineOnlyBtn = createFlatButton(f.filterBar, 116, 22, "pill")
    f.onlineOnlyBtn:SetPoint("LEFT", f.filterBar, "LEFT", 0, 0)
    f.onlineOnlyBtn:SetText("Online Only: OFF")
    f.onlineOnlyBtn:SetScript("OnClick", function()
        NS.SetOnlineOnly(not uiState.onlineOnly)
    end)

    f.sortBtn = createFlatButton(f.filterBar, 132, 22, "pill")
    f.sortBtn:SetPoint("LEFT", f.onlineOnlyBtn, "RIGHT", 6, 0)
    f.sortBtn:SetText("Sort: Online First")
    f.sortBtn:SetScript("OnClick", function()
        NS.CycleSortMode()
    end)

    f.linkerToggleBtn = createFlatButton(f.filterBar, 106, 22, "default")
    f.linkerToggleBtn:SetPoint("LEFT", f.sortBtn, "RIGHT", 6, 0)
    f.linkerToggleBtn:SetText("+ Link Recipe")
    f.linkerToggleBtn:SetScript("OnClick", function()
        NS.ToggleLinkerPanel()
    end)

    -- Row 3 (y=-58): Level Range Filter Bar (Level 1 - 60) directly below + Link Recipe row
    f.levelFilterBar = CreateFrame("Frame", nil, f.centerColumn, getBackdropTemplate())
    f.levelFilterBar:SetSize(468, 22)
    f.levelFilterBar:SetPoint("TOPLEFT", f.centerColumn, "TOPLEFT", 0, -58)
    applyBackdrop(f.levelFilterBar, THEME.cardBg, THEME.cardBorder)

    f.levelFilterLabel = f.levelFilterBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.levelFilterLabel:SetPoint("LEFT", f.levelFilterBar, "LEFT", 10, 0)
    f.levelFilterLabel:SetText("|cff94a3b8Level:|r")

    local function applyLevelBoxesFromInput()
        if uiState._updatingLevelBoxes then
            return
        end
        local minTxt = trim(f.minLevelBox:GetText() or "")
        local maxTxt = trim(f.maxLevelBox:GetText() or "")
        local minNum = tonumber(minTxt) or 1
        local maxNum = tonumber(maxTxt) or 60
        NS.SetLevelRange(minNum, maxNum)
    end

    f.minLevelBox = createModernInput(f.levelFilterBar, 34, 18, "1")
    f.minLevelBox:SetPoint("LEFT", f.levelFilterLabel, "RIGHT", 8, 0)
    if type(f.minLevelBox.SetNumeric) == "function" then
        f.minLevelBox:SetNumeric(true)
    end
    if type(f.minLevelBox.SetMaxLetters) == "function" then
        f.minLevelBox:SetMaxLetters(2)
    end
    if type(f.minLevelBox.SetJustifyH) == "function" then
        f.minLevelBox:SetJustifyH("CENTER")
    end
    if type(f.minLevelBox.SetTextInsets) == "function" then
        f.minLevelBox:SetTextInsets(4, 4, 0, 0)
    end
    uiState._updatingLevelBoxes = true
    f.minLevelBox:SetText("1")
    uiState._updatingLevelBoxes = false
    f.minLevelBox._onFocusLost = function()
        applyLevelBoxesFromInput()
    end
    f.minLevelBox:SetScript("OnEnterPressed", function(self)
        applyLevelBoxesFromInput()
        if type(self.ClearFocus) == "function" then self:ClearFocus() end
    end)

    f.levelDashLabel = f.levelFilterBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.levelDashLabel:SetPoint("LEFT", f.minLevelBox, "RIGHT", 6, 0)
    f.levelDashLabel:SetText("|cff94a3b8-|r")

    f.maxLevelBox = createModernInput(f.levelFilterBar, 34, 18, "60")
    f.maxLevelBox:SetPoint("LEFT", f.levelDashLabel, "RIGHT", 6, 0)
    if type(f.maxLevelBox.SetNumeric) == "function" then
        f.maxLevelBox:SetNumeric(true)
    end
    if type(f.maxLevelBox.SetMaxLetters) == "function" then
        f.maxLevelBox:SetMaxLetters(2)
    end
    if type(f.maxLevelBox.SetJustifyH) == "function" then
        f.maxLevelBox:SetJustifyH("CENTER")
    end
    if type(f.maxLevelBox.SetTextInsets) == "function" then
        f.maxLevelBox:SetTextInsets(4, 4, 0, 0)
    end
    uiState._updatingLevelBoxes = true
    f.maxLevelBox:SetText("60")
    uiState._updatingLevelBoxes = false
    f.maxLevelBox._onFocusLost = function()
        applyLevelBoxesFromInput()
    end
    f.maxLevelBox:SetScript("OnEnterPressed", function(self)
        applyLevelBoxesFromInput()
        if type(self.ClearFocus) == "function" then self:ClearFocus() end
    end)

    f.levelRangeHint = f.levelFilterBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.levelRangeHint:SetPoint("LEFT", f.maxLevelBox, "RIGHT", 6, 0)
    f.levelRangeHint:SetText("|cff64748b(1-60)|r")

    -- Horizontal Quality Filter Dropdown (Legendary -> Common) on the same bar
    f.qualityDivider = createColorBar(f.levelFilterBar, "OVERLAY", THEME.btnDefaultBorder)
    if f.qualityDivider then
        f.qualityDivider:SetSize(1, 14)
        f.qualityDivider:SetPoint("LEFT", f.levelRangeHint, "RIGHT", 10, 0)
    end

    f.qualityFilterLabel = f.levelFilterBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.qualityFilterLabel:SetPoint("LEFT", f.levelRangeHint, "RIGHT", 20, 0)
    f.qualityFilterLabel:SetText("|cff94a3b8Quality:|r")

    f.qualityFilterBtn = createFlatButton(f.levelFilterBar, 108, 18, "pill")
    f.qualityFilterBtn:SetPoint("LEFT", f.qualityFilterLabel, "RIGHT", 6, 0)
    f.qualityFilterBtn:SetText(formatQualityButtonLabel(uiState.qualityFilter))

    f.qualityFilterMenu = CreateFrame("Frame", nil, f.centerColumn, getBackdropTemplate())
    f.qualityFilterMenu:SetSize(124, 152)
    f.qualityFilterMenu:SetPoint("TOPLEFT", f.qualityFilterBtn, "BOTTOMLEFT", 0, -3)
    applyBackdrop(f.qualityFilterMenu, THEME.menuBg, THEME.goldBorder)
    if type(f.qualityFilterMenu.SetFrameStrata) == "function" then
        f.qualityFilterMenu:SetFrameStrata("DIALOG")
    end
    if type(f.qualityFilterMenu.SetFrameLevel) == "function" then
        f.qualityFilterMenu:SetFrameLevel(52)
    end
    f.qualityFilterMenu:Hide()

    f.qualityOptionButtons = {}
    for i = 1, #NS.QUALITY_FILTERS do
        local qf = NS.QUALITY_FILTERS[i]
        local optBtn = createFlatButton(f.qualityFilterMenu, 112, 21, "ghost")
        optBtn:SetPoint("TOPLEFT", f.qualityFilterMenu, "TOPLEFT", 6, -(6 + (i - 1) * 23))
        optBtn:SetText("|cff" .. qf.color .. qf.label .. "|r")
        optBtn.qualityKey = qf.key
        optBtn.qualityValue = qf.value
        optBtn:SetScript("OnClick", function()
            NS.SetQualityFilter(qf.value)
        end)
        f.qualityOptionButtons[qf.key] = optBtn
        f.qualityOptionButtons[i] = optBtn
    end

    f.qualityFilterBtn:SetScript("OnClick", function()
        if f.searchScopeMenu then
            f.searchScopeMenu:Hide()
        end
        if f.qualityFilterMenu:IsShown() then
            f.qualityFilterMenu:Hide()
        else
            f.qualityFilterMenu:Show()
        end
    end)

    f.levelResetBtn = createFlatButton(f.levelFilterBar, 48, 16, "ghost")
    f.levelResetBtn:SetPoint("RIGHT", f.levelFilterBar, "RIGHT", -8, 0)
    f.levelResetBtn:SetText("|cffffd100Reset|r")
    f.levelResetBtn:SetScript("OnClick", function()
        uiState.qualityFilter = nil
        if f.qualityFilterBtn then
            f.qualityFilterBtn:SetText(formatQualityButtonLabel(nil))
        end
        if f.qualityFilterMenu then
            f.qualityFilterMenu:Hide()
        end
        NS.SetLevelRange(1, 60)
    end)
    f.levelResetBtn:Hide()

    -- Main Center Directory Panel (Recipes Card 178px + 5px gap + Crafters Card 215px = 398px)
    f.centerDirPanel = CreateFrame("Frame", nil, f.centerColumn)
    f.centerDirPanel:SetSize(468, 398)
    f.centerDirPanel:SetPoint("TOPLEFT", f.centerColumn, "TOPLEFT", 0, -84)

    -- Elevated Recipe Results Card (y=-84, height 178px, 4 visible 36px rows in 152px viewport)
    f.recipeListCard = createElevatedCard(f.centerDirPanel, 468, 178, nil)
    f.recipeListCard:SetPoint("TOPLEFT", f.centerDirPanel, "TOPLEFT", 0, 0)

    f.recipeHeaderLabel = f.recipeListCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.recipeHeaderLabel:SetPoint("TOPLEFT", f.recipeListCard, "TOPLEFT", 10, -5)
    f.recipeHeaderLabel:SetText("|cff94a3b8Recipes (0)|r")

    f.recipeCountLabel = f.recipeListCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.recipeCountLabel:SetPoint("TOPRIGHT", f.recipeListCard, "TOPRIGHT", -10, -5)
    if type(f.recipeCountLabel.SetJustifyH) == "function" then
        f.recipeCountLabel:SetJustifyH("RIGHT")
    end
    f.recipeCountLabel:SetText("|cff94a3b80 recipe(s)|r")

    local recDivider = createColorBar(f.recipeListCard, "ARTWORK", THEME.divider)
    if recDivider then
        recDivider:SetHeight(1)
        recDivider:SetPoint("TOPLEFT", f.recipeListCard, "TOPLEFT", 8, -20)
        recDivider:SetPoint("TOPRIGHT", f.recipeListCard, "TOPRIGHT", -8, -20)
    end

    f.recipeScroll = CreateFrame("Frame", nil, f.recipeListCard)
    f.recipeScroll:SetSize(454, 152)
    f.recipeScroll:SetPoint("TOPLEFT", f.recipeListCard, "TOPLEFT", 7, -23)
    if type(f.recipeScroll.EnableMouseWheel) == "function" then
        f.recipeScroll:EnableMouseWheel(true)
    end
    f.recipeScroll:SetScript("OnMouseWheel", function(_, wheelDelta)
        NS.ScrollRecipes(-(wheelDelta or 0) * 2)
    end)

    f.recipeContent = CreateFrame("Frame", nil, f.recipeScroll)
    f.recipeContent:SetSize(454, 152)
    f.recipeContent:SetPoint("TOPLEFT", f.recipeScroll, "TOPLEFT", 0, 0)

    f.recipeScrollbar = createSleekScrollbar(f.recipeScroll, function(newOffset)
        local recipes = (uiState.lastQueryResult and uiState.lastQueryResult.recipes) or {}
        local maxOffset = math.max(0, #recipes - RECIPE_VISIBLE_ROWS)
        uiState.recipeScrollOffset = math.max(0, math.min(newOffset, maxOffset))
        NS.RenderRecipeList()
    end)

    -- Elevated Selected Recipe & Crafters Card (height 215px, 2px gold top bar)
    f.crafterSection = createElevatedCard(f.centerDirPanel, 468, 215, "top")
    f.crafterSection:SetPoint("BOTTOMLEFT", f.centerDirPanel, "BOTTOMLEFT", 0, 0)

    -- Compact 20x20 quality-bordered crafted item icon next to selected recipe header
    f.selectedRecipeIconBorder = CreateFrame("Frame", nil, f.crafterSection, getBackdropTemplate())
    f.selectedRecipeIconBorder:SetSize(20, 20)
    f.selectedRecipeIconBorder:SetPoint("TOPLEFT", f.crafterSection, "TOPLEFT", 10, -5)
    applyBackdrop(f.selectedRecipeIconBorder, THEME.insetBg, THEME.goldBorder)
    f.selectedRecipeIconBorder:Hide()

    if type(f.selectedRecipeIconBorder.CreateTexture) == "function" then
        f.selectedRecipeIcon = f.selectedRecipeIconBorder:CreateTexture(nil, "ARTWORK")
        if f.selectedRecipeIcon then
            f.selectedRecipeIcon:SetSize(18, 18)
            f.selectedRecipeIcon:SetPoint("CENTER", f.selectedRecipeIconBorder, "CENTER", 0, 0)
            if type(f.selectedRecipeIcon.SetTexCoord) == "function" then
                f.selectedRecipeIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
        end
    end

    -- Clickable Recipe Link header button (hover shows native WoW item/spell tooltip; Shift-click links in chat)
    f.selectedRecipeLinkBtn = CreateFrame("Button", nil, f.crafterSection)
    f.selectedRecipeLinkBtn:SetHeight(20)
    f.selectedRecipeLinkBtn:SetPoint("TOPLEFT", f.crafterSection, "TOPLEFT", 35, -5)
    f.selectedRecipeLinkBtn:SetPoint("TOPRIGHT", f.crafterSection, "TOPRIGHT", -10, -5)
    f.selectedRecipeLinkBtn:SetScript("OnEnter", function(self)
        if self._recipeEntry and type(NS.ShowRecipeTooltip) == "function" then
            NS.ShowRecipeTooltip(self, self._recipeEntry, self._pricing)
        end
    end)
    f.selectedRecipeLinkBtn:SetScript("OnLeave", function()
        if type(GameTooltip) == "table" and type(GameTooltip.Hide) == "function" then
            GameTooltip:Hide()
        end
    end)
    f.selectedRecipeLinkBtn:SetScript("OnClick", function(self)
        if not self._recipeEntry then
            return
        end
        if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
            if type(NS.GetRecipeHyperlink) == "function" and type(NS.InsertLinkIntoChat) == "function" then
                NS.InsertLinkIntoChat(NS.GetRecipeHyperlink(self._recipeEntry))
            end
        end
    end)

    f.selectedRecipeHeader = f.selectedRecipeLinkBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.selectedRecipeHeader:SetPoint("LEFT", f.selectedRecipeLinkBtn, "LEFT", 0, 0)
    f.selectedRecipeHeader:SetPoint("RIGHT", f.selectedRecipeLinkBtn, "RIGHT", 0, 0)
    f.selectedRecipeHeader:SetHeight(16)
    if type(f.selectedRecipeHeader.SetJustifyH) == "function" then
        f.selectedRecipeHeader:SetJustifyH("LEFT")
    end
    if type(f.selectedRecipeHeader.SetWordWrap) == "function" then
        f.selectedRecipeHeader:SetWordWrap(false)
    end
    if type(f.selectedRecipeHeader.SetMaxLines) == "function" then
        f.selectedRecipeHeader:SetMaxLines(1)
    end

    -- Fallback Materials summary text (always updated; hidden when reagent icon tiles are shown)
    f.selectedMaterialsText = f.crafterSection:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.selectedMaterialsText:SetPoint("TOPLEFT", f.crafterSection, "TOPLEFT", 10, -28)
    f.selectedMaterialsText:SetPoint("TOPRIGHT", f.crafterSection, "TOPRIGHT", -10, -28)
    f.selectedMaterialsText:SetHeight(14)
    if type(f.selectedMaterialsText.SetJustifyH) == "function" then
        f.selectedMaterialsText:SetJustifyH("LEFT")
    end
    if type(f.selectedMaterialsText.SetWordWrap) == "function" then
        f.selectedMaterialsText:SetWordWrap(false)
    end
    if type(f.selectedMaterialsText.SetMaxLines) == "function" then
        f.selectedMaterialsText:SetMaxLines(1)
    end

    -- Compact 2-Column Reagent Icon Tile Grid (pool of 8 tiles, 4 rows x 2 cols, each 218x20px)
    f.reagentGrid = CreateFrame("Frame", nil, f.crafterSection)
    f.reagentGrid:SetSize(448, 63)
    f.reagentGrid:SetPoint("TOPLEFT", f.crafterSection, "TOPLEFT", 10, -27)
    f.reagentGrid:Hide()

    f.reagentTiles = {}
    for rIdx = 1, 8 do
        local col = (rIdx - 1) % 2
        local rowIdx = math.floor((rIdx - 1) / 2)
        local tile = CreateFrame("Button", nil, f.reagentGrid, getBackdropTemplate())
        tile:SetSize(218, 20)
        tile:SetPoint("TOPLEFT", f.reagentGrid, "TOPLEFT", col * 230, -(rowIdx * 21))
        tile._hovered = false
        applyBackdrop(tile, THEME.insetBg, THEME.btnNavBorder)

        tile.iconBorder = CreateFrame("Frame", nil, tile, getBackdropTemplate())
        tile.iconBorder:SetSize(20, 20)
        tile.iconBorder:SetPoint("LEFT", tile, "LEFT", 0, 0)
        applyBackdrop(tile.iconBorder, THEME.insetBg, THEME.cardBorder)

        if type(tile.iconBorder.CreateTexture) == "function" then
            tile.icon = tile.iconBorder:CreateTexture(nil, "ARTWORK")
            if tile.icon then
                tile.icon:SetSize(18, 18)
                tile.icon:SetPoint("CENTER", tile.iconBorder, "CENTER", 0, 0)
                if type(tile.icon.SetTexCoord) == "function" then
                    tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                end
            end
        end

        tile.text = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.text:SetPoint("LEFT", tile.iconBorder, "RIGHT", 5, 0)
        tile.text:SetPoint("RIGHT", tile, "RIGHT", -4, 0)
        tile.text:SetHeight(14)
        if type(tile.text.SetJustifyH) == "function" then
            tile.text:SetJustifyH("LEFT")
        end
        if type(tile.text.SetWordWrap) == "function" then
            tile.text:SetWordWrap(false)
        end
        if type(tile.text.SetMaxLines) == "function" then
            tile.text:SetMaxLines(1)
        end

        tile:SetScript("OnEnter", function(self)
            self._hovered = true
            updateBackdropColors(self, THEME.cardHoverBg, THEME.goldBorder)
            if self._reagent and type(NS.ShowReagentTooltip) == "function" then
                NS.ShowReagentTooltip(self, self._reagent)
            end
        end)
        tile:SetScript("OnLeave", function(self)
            self._hovered = false
            updateBackdropColors(self, THEME.insetBg, THEME.btnNavBorder)
            if type(GameTooltip) == "table" and type(GameTooltip.Hide) == "function" then
                GameTooltip:Hide()
            end
        end)
        tile:SetScript("OnClick", function(self)
            if self._reagent and type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                if type(NS.GetReagentHyperlink) == "function" and type(NS.InsertLinkIntoChat) == "function" then
                    NS.InsertLinkIntoChat(NS.GetReagentHyperlink(self._reagent))
                end
            end
        end)

        tile:Hide()
        f.reagentTiles[rIdx] = tile
    end

    -- Active Auctionator Pricing Line ("To Craft: ...   Profit: ...") positioned dynamically below reagent tiles
    f.selectedPricingText = f.crafterSection:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.selectedPricingText:SetPoint("TOPLEFT", f.crafterSection, "TOPLEFT", 10, -45)
    f.selectedPricingText:SetPoint("TOPRIGHT", f.crafterSection, "TOPRIGHT", -10, -45)
    f.selectedPricingText:SetHeight(15)
    if type(f.selectedPricingText.SetJustifyH) == "function" then
        f.selectedPricingText:SetJustifyH("LEFT")
    end
    if type(f.selectedPricingText.SetWordWrap) == "function" then
        f.selectedPricingText:SetWordWrap(false)
    end
    if type(f.selectedPricingText.SetMaxLines) == "function" then
        f.selectedPricingText:SetMaxLines(1)
    end

    f.crafterDivider = createColorBar(f.crafterSection, "ARTWORK", THEME.divider)
    if f.crafterDivider then
        f.crafterDivider:SetHeight(1)
        f.crafterDivider:SetPoint("TOPLEFT", f.crafterSection, "TOPLEFT", 8, -62)
        f.crafterDivider:SetPoint("TOPRIGHT", f.crafterSection, "TOPRIGHT", -8, -62)
    end

    f.crafterScroll = CreateFrame("Frame", nil, f.crafterSection)
    f.crafterScroll:SetSize(454, 110)
    f.crafterScroll:SetPoint("TOPLEFT", f.crafterSection, "TOPLEFT", 7, -65)
    if type(f.crafterScroll.EnableMouseWheel) == "function" then
        f.crafterScroll:EnableMouseWheel(true)
    end
    f.crafterScroll:SetScript("OnMouseWheel", function(_, wheelDelta)
        NS.ScrollCrafters(-(wheelDelta or 0))
    end)

    f.crafterContent = CreateFrame("Frame", nil, f.crafterScroll)
    f.crafterContent:SetSize(454, 110)
    f.crafterContent:SetPoint("TOPLEFT", f.crafterScroll, "TOPLEFT", 0, 0)

    f.crafterScrollbar = createSleekScrollbar(f.crafterScroll, function(newOffset)
        local rows = uiState.lastCrafterRows or {}
        local vis = getEffectiveCrafterVisibleRows()
        local maxOffset = math.max(0, #rows - vis)
        uiState.crafterScrollOffset = math.max(0, math.min(newOffset, maxOffset))
        NS.RenderCrafterList()
    end)

    f.crafterEmptyText = f.crafterContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.crafterEmptyText:SetPoint("CENTER", f.crafterContent, "CENTER", 0, 0)
    f.crafterEmptyText:SetText("|cff94a3b8No directory crafters synced for this recipe yet.|r")
    f.crafterEmptyText:Hide()

    -- Bottom Action Bar (strictly anchored BOTTOMLEFT (8, 6) / BOTTOMRIGHT (-8, 6), height 24px)
    f.crafterActionBar = CreateFrame("Frame", nil, f.crafterSection)
    f.crafterActionBar:SetHeight(24)
    f.crafterActionBar:SetPoint("BOTTOMLEFT", f.crafterSection, "BOTTOMLEFT", 8, 6)
    f.crafterActionBar:SetPoint("BOTTOMRIGHT", f.crafterSection, "BOTTOMRIGHT", -8, 6)

    f.auctionatorShopBtn = createFlatButton(f.crafterActionBar, 210, 24, "primary")
    f.auctionatorShopBtn:SetPoint("LEFT", f.crafterActionBar, "LEFT", 0, 0)
    f.auctionatorShopBtn:SetText("Create Auctionator Shopping List")
    setButtonEnabled(f.auctionatorShopBtn, false)
    f.auctionatorShopBtn:SetScript("OnEnter", function(self)
        self._hovered = true
        applyFlatButtonVisuals(self)
        if type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("|cffffd100Auctionator Shopping List|r")
            local entry = self._recipeEntry
            if not entry then
                GameTooltip:AddLine("Select a recipe to create a shopping list.", 0.70, 0.75, 0.82)
            elseif not (NS.IsAuctionatorAvailable and NS.IsAuctionatorAvailable()) then
                GameTooltip:AddLine("Auctionator addon not detected.", 0.95, 0.68, 0.14)
            elseif not (NS.IsAuctionatorEnabled and NS.IsAuctionatorEnabled()) then
                GameTooltip:AddLine("Enable Auctionator Connector in Settings.", 0.95, 0.68, 0.14)
            elseif type(entry.reagents) ~= "table" or #entry.reagents == 0 then
                GameTooltip:AddLine("No materials recorded for this recipe.", 0.70, 0.75, 0.82)
            else
                local s = (type(NS.GetSettings) == "function" and NS.GetSettings()) or {}
                local listName = (s.shoppingListPrefix or "ZT-realm-dir: ") .. tostring(entry.name)
                GameTooltip:AddLine("Creates '" .. listName .. "' with exact quantities.", 0.45, 0.85, 0.60)
            end
            GameTooltip:Show()
        end
    end)
    f.auctionatorShopBtn:SetScript("OnLeave", function(self)
        self._hovered = false
        applyFlatButtonVisuals(self)
        if type(GameTooltip) == "table" and type(GameTooltip.Hide) == "function" then
            GameTooltip:Hide()
        end
    end)
    f.auctionatorShopBtn:SetScript("OnClick", function(self)
        local entry = self._recipeEntry
        if not entry or type(NS.CreateAuctionatorShoppingList) ~= "function" then
            return
        end
        local ok, listNameOrErr, matCount = NS.CreateAuctionatorShoppingList(entry)
        if ok then
            local msg = string.format("Created Auctionator shopping list '%s' (%d mats)", tostring(listNameOrErr), tonumber(matCount) or 0)
            if f.auctionatorStatusText then
                f.auctionatorStatusText:SetText("|cff22c55eList created (" .. tostring(matCount) .. " mats)|r")
            end
            printMsg(msg)
        else
            local errText = tostring(listNameOrErr or "Failed to create list")
            if f.auctionatorStatusText then
                f.auctionatorStatusText:SetText("|cfff59e0b" .. errText .. "|r")
            end
            printMsg(errText)
        end
    end)

    f.linkRecipeChatBtn = createFlatButton(f.crafterActionBar, 52, 24, "default")
    f.linkRecipeChatBtn:SetPoint("LEFT", f.auctionatorShopBtn, "RIGHT", 6, 0)
    f.linkRecipeChatBtn:SetText("Link")
    setButtonEnabled(f.linkRecipeChatBtn, false)
    f.linkRecipeChatBtn:SetScript("OnClick", function(self)
        local entry = self._recipeEntry
        if entry and type(NS.GetRecipeHyperlink) == "function" and type(NS.InsertLinkIntoChat) == "function" then
            NS.InsertLinkIntoChat(NS.GetRecipeHyperlink(entry))
        end
    end)

    f.auctionatorStatusText = f.crafterActionBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.auctionatorStatusText:SetPoint("LEFT", f.linkRecipeChatBtn, "RIGHT", 8, 0)
    f.auctionatorStatusText:SetPoint("RIGHT", f.crafterActionBar, "RIGHT", 0, 0)
    f.auctionatorStatusText:SetHeight(16)
    if type(f.auctionatorStatusText.SetJustifyH) == "function" then
        f.auctionatorStatusText:SetJustifyH("LEFT")
    end
    if type(f.auctionatorStatusText.SetWordWrap) == "function" then
        f.auctionatorStatusText:SetWordWrap(false)
    end
    if type(f.auctionatorStatusText.SetMaxLines) == "function" then
        f.auctionatorStatusText:SetMaxLines(1)
    end
    f.auctionatorStatusText:SetText("")

    -- ========================================================================
    -- Dedicated Settings Page (f.settingsPanel, covers Center Column 468x482)
    -- ========================================================================
    f.settingsPanel = createElevatedCard(f.centerColumn, 468, 482, "top")
    f.settingsPanel:SetPoint("TOPLEFT", f.centerColumn, "TOPLEFT", 0, 0)
    f.settingsPanel:Hide()

    local settingsHeader = f.settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    settingsHeader:SetPoint("TOPLEFT", f.settingsPanel, "TOPLEFT", 12, -12)
    settingsHeader:SetText("|cffffd100Settings|r |cff94a3b8(ZT-realm-dir v" .. tostring(NS.VERSION or "0.8.1") .. ")|r")

    f.settingsCloseBtn = createFlatButton(f.settingsPanel, 58, 22, "default")
    f.settingsCloseBtn:SetPoint("TOPRIGHT", f.settingsPanel, "TOPRIGHT", -10, -10)
    f.settingsCloseBtn:SetText("Close")
    f.settingsCloseBtn:SetScript("OnClick", function()
        NS.ToggleSettingsPanel(false)
    end)

    local settingsDivider = createColorBar(f.settingsPanel, "ARTWORK", THEME.divider)
    if settingsDivider then
        settingsDivider:SetHeight(1)
        settingsDivider:SetPoint("TOPLEFT", f.settingsPanel, "TOPLEFT", 10, -38)
        settingsDivider:SetPoint("TOPRIGHT", f.settingsPanel, "TOPRIGHT", -10, -38)
    end

    -- Section 1: Auctionator Connector Card
    f.settingsAuctionatorCard = createElevatedCard(f.settingsPanel, 444, 192, "left")
    f.settingsAuctionatorCard:SetPoint("TOPLEFT", f.settingsPanel, "TOPLEFT", 12, -48)

    local aucSecHdr = f.settingsAuctionatorCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    aucSecHdr:SetPoint("TOPLEFT", f.settingsAuctionatorCard, "TOPLEFT", 12, -10)
    aucSecHdr:SetText("|cffffd100AUCTIONATOR CONNECTOR|r")

    f.optAuctionatorStatusBadge = CreateFrame("Frame", nil, f.settingsAuctionatorCard, getBackdropTemplate())
    f.optAuctionatorStatusBadge:SetSize(210, 20)
    f.optAuctionatorStatusBadge:SetPoint("TOPRIGHT", f.settingsAuctionatorCard, "TOPRIGHT", -10, -7)
    applyBackdrop(f.optAuctionatorStatusBadge, THEME.insetBg, THEME.btnDefaultBorder)

    f.optAuctionatorStatusText = f.optAuctionatorStatusBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.optAuctionatorStatusText:SetPoint("CENTER", f.optAuctionatorStatusBadge, "CENTER", 0, 0)
    f.optAuctionatorStatusText:SetText("|cfff59e0bNot Detected|r")

    f.optEnableAuctionator = createFlatButton(f.settingsAuctionatorCard, 206, 26, "pill")
    f.optEnableAuctionator:SetPoint("TOPLEFT", f.settingsAuctionatorCard, "TOPLEFT", 12, -38)
    f.optEnableAuctionator:SetText("Auctionator Connector: ON")
    f.optEnableAuctionator:SetScript("OnClick", function()
        local s = NS.GetSettings()
        s.enableAuctionator = not (s.enableAuctionator ~= false)
        NS.RefreshSettingsPanel()
        NS.RefreshDirectory()
    end)

    f.optShowPrices = createFlatButton(f.settingsAuctionatorCard, 206, 26, "pill")
    f.optShowPrices:SetPoint("LEFT", f.optEnableAuctionator, "RIGHT", 8, 0)
    f.optShowPrices:SetText("Show Active Pricing: ON")
    f.optShowPrices:SetScript("OnClick", function()
        local s = NS.GetSettings()
        s.showAuctionatorPrices = not (s.showAuctionatorPrices ~= false)
        NS.RefreshSettingsPanel()
        NS.RefreshDirectory()
    end)

    local prefixLbl = f.settingsAuctionatorCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    prefixLbl:SetPoint("TOPLEFT", f.optEnableAuctionator, "BOTTOMLEFT", 0, -14)
    prefixLbl:SetText("|cffcbd5e1Shopping List Prefix:|r")

    local function saveShoppingListPrefix()
        if not f.optListPrefixBox or f.optListPrefixBox._syncing then
            return
        end
        local s = NS.GetSettings()
        local val = f.optListPrefixBox:GetText()
        if type(val) == "string" then
            s.shoppingListPrefix = val
        end
    end

    f.optListPrefixBox = createModernInput(f.settingsAuctionatorCard, 220, 24, "ZT-realm-dir: ")
    f.optListPrefixBox:SetPoint("TOPLEFT", prefixLbl, "BOTTOMLEFT", 0, -6)
    f.optListPrefixBox:SetText("ZT-realm-dir: ")
    f.optListPrefixBox._onFocusLost = function()
        saveShoppingListPrefix()
    end
    f.optListPrefixBox:SetScript("OnEnterPressed", function(self)
        saveShoppingListPrefix()
        if type(self.ClearFocus) == "function" then self:ClearFocus() end
    end)

    f.optSavePrefixBtn = createFlatButton(f.settingsAuctionatorCard, 66, 24, "default")
    f.optSavePrefixBtn:SetPoint("LEFT", f.optListPrefixBox, "RIGHT", 8, 0)
    f.optSavePrefixBtn:SetText("Save")
    f.optSavePrefixBtn:SetScript("OnClick", function()
        saveShoppingListPrefix()
        if f.optTestResultText then
            f.optTestResultText:SetText("|cff22c55ePrefix saved.|r")
        end
    end)

    f.optTestAuctionatorBtn = createFlatButton(f.settingsAuctionatorCard, 128, 24, "default")
    f.optTestAuctionatorBtn:SetPoint("TOPLEFT", f.optListPrefixBox, "BOTTOMLEFT", 0, -14)
    f.optTestAuctionatorBtn:SetText("Test Connector")
    f.optTestAuctionatorBtn:SetScript("OnClick", function()
        NS.RefreshSettingsPanel()
        local st = NS.GetAuctionatorStatus()
        if f.optTestResultText then
            if st.enabled then
                local priceFlag = st.hasPricing and "Pricing OK" or "No Pricing API"
                local listFlag = st.hasShoppingList and "Lists OK" or "No List API"
                f.optTestResultText:SetText("|cff22c55eConnected: " .. priceFlag .. ", " .. listFlag .. "|r")
            elseif st.available then
                f.optTestResultText:SetText("|cff94a3b8Detected, currently disabled in Settings.|r")
            else
                f.optTestResultText:SetText("|cfff59e0bAuctionator API v1 not detected.|r")
            end
        end
    end)

    f.optTestResultText = f.settingsAuctionatorCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.optTestResultText:SetPoint("LEFT", f.optTestAuctionatorBtn, "RIGHT", 10, 0)
    f.optTestResultText:SetPoint("RIGHT", f.settingsAuctionatorCard, "RIGHT", -10, 0)
    if type(f.optTestResultText.SetJustifyH) == "function" then
        f.optTestResultText:SetJustifyH("LEFT")
    end
    f.optTestResultText:SetText("")

    -- Section 2: General & Sync Card
    f.settingsGeneralCard = createElevatedCard(f.settingsPanel, 444, 174, "left")
    f.settingsGeneralCard:SetPoint("TOPLEFT", f.settingsAuctionatorCard, "BOTTOMLEFT", 0, -12)

    local genSecHdr = f.settingsGeneralCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    genSecHdr:SetPoint("TOPLEFT", f.settingsGeneralCard, "TOPLEFT", 12, -10)
    genSecHdr:SetText("|cffffd100GENERAL & SYNC|r")

    f.optEnableTooltips = createFlatButton(f.settingsGeneralCard, 206, 26, "pill")
    f.optEnableTooltips:SetPoint("TOPLEFT", f.settingsGeneralCard, "TOPLEFT", 12, -36)
    f.optEnableTooltips:SetText("Item/Spell Tooltips: ON")
    f.optEnableTooltips:SetScript("OnClick", function()
        local s = NS.GetSettings()
        s.enableTooltips = not (s.enableTooltips ~= false)
        NS.RefreshSettingsPanel()
    end)

    f.optShowMinimap = createFlatButton(f.settingsGeneralCard, 206, 26, "pill")
    f.optShowMinimap:SetPoint("LEFT", f.optEnableTooltips, "RIGHT", 8, 0)
    f.optShowMinimap:SetText("Minimap Button: ON")
    f.optShowMinimap:SetScript("OnClick", function()
        local s = NS.GetSettings()
        s.showMinimap = not (s.showMinimap ~= false)
        NS.ApplyMinimapVisibility()
        NS.RefreshSettingsPanel()
    end)

    f.optAutoJoin = createFlatButton(f.settingsGeneralCard, 206, 26, "pill")
    f.optAutoJoin:SetPoint("TOPLEFT", f.optEnableTooltips, "BOTTOMLEFT", 0, -10)
    f.optAutoJoin:SetText("Auto-Join ZTRealmDir: ON")
    f.optAutoJoin:SetScript("OnClick", function()
        local s = NS.GetSettings()
        local nextVal = not (s.autoJoinChannel ~= false)
        s.autoJoinChannel = nextVal
        local sh = NS.GetActiveShard and NS.GetActiveShard()
        if sh and type(sh.settings) == "table" then
            sh.settings.autoJoinChannel = nextVal
        end
        NS.RefreshSettingsPanel()
    end)

    f.optParseTrade = createFlatButton(f.settingsGeneralCard, 206, 26, "pill")
    f.optParseTrade:SetPoint("LEFT", f.optAutoJoin, "RIGHT", 8, 0)
    f.optParseTrade:SetText("Passive Trade Parser: ON")
    f.optParseTrade:SetScript("OnClick", function()
        local s = NS.GetSettings()
        local nextVal = not (s.parseTradeChat ~= false)
        s.parseTradeChat = nextVal
        local sh = NS.GetActiveShard and NS.GetActiveShard()
        if sh and type(sh.settings) == "table" then
            sh.settings.parseTradeChat = nextVal
        end
        NS.RefreshSettingsPanel()
    end)

    local settingsFooter = f.settingsGeneralCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    settingsFooter:SetPoint("BOTTOMLEFT", f.settingsGeneralCard, "BOTTOMLEFT", 12, 12)
    settingsFooter:SetText("|cff64748bAll preferences save automatically to ZTRealmDirDB.settings.|r")

    -- ========================================================================
    -- Dedicated Tips & Creations Page (f.tipsPanel, covers Center Column 468x482)
    -- ========================================================================
    f.tipsPanel = createElevatedCard(f.centerColumn, 468, 482, "top")
    f.tipsPanel:SetPoint("TOPLEFT", f.centerColumn, "TOPLEFT", 0, 0)
    f.tipsPanel:Hide()

    f.tipsHeaderText = f.tipsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.tipsHeaderText:SetPoint("TOPLEFT", f.tipsPanel, "TOPLEFT", 12, -12)
    f.tipsHeaderText:SetText("|cffffd100My Tips & Creations|r")

    f.tipsCloseBtn = createFlatButton(f.tipsPanel, 58, 22, "default")
    f.tipsCloseBtn:SetPoint("TOPRIGHT", f.tipsPanel, "TOPRIGHT", -10, -10)
    f.tipsCloseBtn:SetText("Close")
    f.tipsCloseBtn:SetScript("OnClick", function()
        NS.ToggleTipsPanel(false)
    end)

    -- 2-pill sub-tab switcher ONLY created when local player is a verified shard admin!
    if NS.IsLocalAdmin and NS.IsLocalAdmin() then
        f.tipsHeaderText:SetText("|cffffd100Tips|r")

        f.tipsTabMineBtn = createFlatButton(f.tipsPanel, 76, 22, "pill")
        f.tipsTabMineBtn:SetPoint("LEFT", f.tipsHeaderText, "RIGHT", 12, 0)
        f.tipsTabMineBtn:SetText("My Tips")
        f.tipsTabMineBtn:SetActive(true)
        f.tipsTabMineBtn:SetScript("OnClick", function()
            NS.SetTipsSubTab("mine")
        end)

        f.tipsTabAdminBtn = createFlatButton(f.tipsPanel, 152, 22, "pill")
        f.tipsTabAdminBtn:SetPoint("LEFT", f.tipsTabMineBtn, "RIGHT", 6, 0)
        f.tipsTabAdminBtn:SetText("Shard Economy (Admin)")
        f.tipsTabAdminBtn:SetActive(false)
        f.tipsTabAdminBtn:SetScript("OnClick", function()
            NS.SetTipsSubTab("admin")
        end)
    end

    local tipsDivider = createColorBar(f.tipsPanel, "ARTWORK", THEME.divider)
    if tipsDivider then
        tipsDivider:SetHeight(1)
        tipsDivider:SetPoint("TOPLEFT", f.tipsPanel, "TOPLEFT", 10, -38)
        tipsDivider:SetPoint("TOPRIGHT", f.tipsPanel, "TOPRIGHT", -10, -38)
    end

    -- Private Character View: My Tips & Creations
    f.tipsMineView = CreateFrame("Frame", nil, f.tipsPanel)
    f.tipsMineView:SetSize(468, 440)
    f.tipsMineView:SetPoint("TOPLEFT", f.tipsPanel, "TOPLEFT", 0, -40)

    f.tipsMineSummaryCard = createElevatedCard(f.tipsMineView, 444, 86, "left")
    f.tipsMineSummaryCard:SetPoint("TOPLEFT", f.tipsMineView, "TOPLEFT", 12, -8)

    local mineSumHdr = f.tipsMineSummaryCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mineSumHdr:SetPoint("TOPLEFT", f.tipsMineSummaryCard, "TOPLEFT", 12, -8)
    mineSumHdr:SetText("|cffffd100MY TIPS & EARNINGS (PRIVATE TO THIS CHARACTER)|r")

    f.tipsMineEarningsText = f.tipsMineSummaryCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.tipsMineEarningsText:SetPoint("TOPLEFT", mineSumHdr, "BOTTOMLEFT", 0, -6)
    f.tipsMineEarningsText:SetPoint("RIGHT", f.tipsMineSummaryCard, "RIGHT", -10, 0)
    if type(f.tipsMineEarningsText.SetJustifyH) == "function" then f.tipsMineEarningsText:SetJustifyH("LEFT") end

    f.tipsMineProfDirText = f.tipsMineSummaryCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.tipsMineProfDirText:SetPoint("TOPLEFT", f.tipsMineEarningsText, "BOTTOMLEFT", 0, -5)
    f.tipsMineProfDirText:SetPoint("RIGHT", f.tipsMineSummaryCard, "RIGHT", -10, 0)
    if type(f.tipsMineProfDirText.SetJustifyH) == "function" then f.tipsMineProfDirText:SetJustifyH("LEFT") end

    f.tipsMineKindText = f.tipsMineSummaryCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.tipsMineKindText:SetPoint("TOPLEFT", f.tipsMineProfDirText, "BOTTOMLEFT", 0, -5)
    f.tipsMineKindText:SetPoint("RIGHT", f.tipsMineSummaryCard, "RIGHT", -10, 0)
    if type(f.tipsMineKindText.SetJustifyH) == "function" then f.tipsMineKindText:SetJustifyH("LEFT") end

    -- Top Crafted & Tipped Recipes card
    f.tipsMineTopCard = createElevatedCard(f.tipsMineView, 444, 112, "left")
    f.tipsMineTopCard:SetPoint("TOPLEFT", f.tipsMineSummaryCard, "BOTTOMLEFT", 0, -8)

    local mineTopHdr = f.tipsMineTopCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mineTopHdr:SetPoint("TOPLEFT", f.tipsMineTopCard, "TOPLEFT", 12, -8)
    mineTopHdr:SetText("|cffffd100TOP RECIPES (CREATED & TIPS)|r")

    f.tipsMineTopLines = {}
    for i = 1, 4 do
        local ln = f.tipsMineTopCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ln:SetPoint("TOPLEFT", f.tipsMineTopCard, "TOPLEFT", 12, -(26 + (i - 1) * 20))
        ln:SetPoint("RIGHT", f.tipsMineTopCard, "RIGHT", -10, 0)
        if type(ln.SetJustifyH) == "function" then ln:SetJustifyH("LEFT") end
        if type(ln.SetWordWrap) == "function" then ln:SetWordWrap(false) end
        if type(ln.SetMaxLines) == "function" then ln:SetMaxLines(1) end
        ln:SetText("")
        f.tipsMineTopLines[i] = ln
    end

    -- Scrollable Recent Tip Ledger card with X delete button per row
    f.tipsMineLedgerCard = createElevatedCard(f.tipsMineView, 444, 210, nil)
    f.tipsMineLedgerCard:SetPoint("TOPLEFT", f.tipsMineTopCard, "BOTTOMLEFT", 0, -8)

    f.tipsMineLedgerHeader = f.tipsMineLedgerCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.tipsMineLedgerHeader:SetPoint("TOPLEFT", f.tipsMineLedgerCard, "TOPLEFT", 10, -8)
    f.tipsMineLedgerHeader:SetText("|cffffd100RECENT TIP LEDGER|r")

    f.tipsMineListBox = CreateFrame("Frame", nil, f.tipsMineLedgerCard, getBackdropTemplate())
    f.tipsMineListBox:SetSize(432, 178)
    f.tipsMineListBox:SetPoint("TOPLEFT", f.tipsMineLedgerCard, "TOPLEFT", 6, -26)
    applyBackdrop(f.tipsMineListBox, THEME.insetBg, THEME.insetBorder)
    f.tipsMineListBox:EnableMouse(true)
    if type(f.tipsMineListBox.EnableMouseWheel) == "function" then
        f.tipsMineListBox:EnableMouseWheel(true)
    end
    f.tipsMineListBox:SetScript("OnMouseWheel", function(_, delta)
        NS.ScrollTipsLedger(delta > 0 and -1 or 1)
    end)

    f.tipsMineEmptyText = f.tipsMineListBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.tipsMineEmptyText:SetPoint("CENTER", f.tipsMineListBox, "CENTER", 0, 0)
    f.tipsMineEmptyText:SetText("|cff64748bNo tips recorded yet for this character.|r")

    f.tipsMineScrollbar = createSleekScrollbar(f.tipsMineListBox, function(val)
        uiState.tipsScrollOffset = val
        NS.RefreshTipsPanel()
    end)

    f.tipsMineRows = {}
    for slot = 1, TIPS_LEDGER_VISIBLE_ROWS do
        local row = CreateFrame("Frame", nil, f.tipsMineListBox, getBackdropTemplate())
        row:SetSize(432, 26)
        row:SetPoint("TOPLEFT", f.tipsMineListBox, "TOPLEFT", 2, -(4 + (slot - 1) * 28))
        applyBackdrop(row, (slot % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder)

        row.deleteBtn = createFlatButton(row, 18, 18, "close")
        row.deleteBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row.deleteBtn:SetText("X")
        row.deleteBtn:SetScript("OnClick", function()
            if row._tipId and type(NS.DeleteLocalTip) == "function" then
                NS.DeleteLocalTip(row._tipId)
                NS.RefreshTipsPanel()
            end
        end)

        row.rightText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.rightText:SetPoint("RIGHT", row.deleteBtn, "LEFT", -6, 0)
        row.rightText:SetSize(110, 14)
        if type(row.rightText.SetJustifyH) == "function" then row.rightText:SetJustifyH("RIGHT") end

        row.leftText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.leftText:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.leftText:SetPoint("RIGHT", row.rightText, "LEFT", -6, 0)
        row.leftText:SetHeight(14)
        if type(row.leftText.SetJustifyH) == "function" then row.leftText:SetJustifyH("LEFT") end
        if type(row.leftText.SetWordWrap) == "function" then row.leftText:SetWordWrap(false) end
        if type(row.leftText.SetMaxLines) == "function" then row.leftText:SetMaxLines(1) end

        row:Hide()
        f.tipsMineRows[slot] = row
    end

    -- Admin-Only Shard Economy View (STRICTLY CREATED ONLY FOR VERIFIED SHARD ADMINS)
    if NS.IsLocalAdmin and NS.IsLocalAdmin() then
        f.tipsAdminView = CreateFrame("Frame", nil, f.tipsPanel)
        f.tipsAdminView:SetSize(468, 440)
        f.tipsAdminView:SetPoint("TOPLEFT", f.tipsPanel, "TOPLEFT", 0, -40)
        f.tipsAdminView:Hide()

        f.tipsAdminTotalsCard = createElevatedCard(f.tipsAdminView, 444, 86, "left")
        f.tipsAdminTotalsCard:SetPoint("TOPLEFT", f.tipsAdminView, "TOPLEFT", 12, -8)

        local adminSumHdr = f.tipsAdminTotalsCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        adminSumHdr:SetPoint("TOPLEFT", f.tipsAdminTotalsCard, "TOPLEFT", 12, -8)
        adminSumHdr:SetText("|cffffd100SHARD TIP ECONOMY (" .. shardLabel .. ") - ADMIN ONLY|r")

        f.tipsAdminTotalsText = f.tipsAdminTotalsCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.tipsAdminTotalsText:SetPoint("TOPLEFT", adminSumHdr, "BOTTOMLEFT", 0, -6)
        f.tipsAdminTotalsText:SetPoint("RIGHT", f.tipsAdminTotalsCard, "RIGHT", -10, 0)
        if type(f.tipsAdminTotalsText.SetJustifyH) == "function" then f.tipsAdminTotalsText:SetJustifyH("LEFT") end

        f.tipsAdminProfDirText = f.tipsAdminTotalsCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.tipsAdminProfDirText:SetPoint("TOPLEFT", f.tipsAdminTotalsText, "BOTTOMLEFT", 0, -5)
        f.tipsAdminProfDirText:SetPoint("RIGHT", f.tipsAdminTotalsCard, "RIGHT", -10, 0)
        if type(f.tipsAdminProfDirText.SetJustifyH) == "function" then f.tipsAdminProfDirText:SetJustifyH("LEFT") end

        f.tipsAdminKindText = f.tipsAdminTotalsCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.tipsAdminKindText:SetPoint("TOPLEFT", f.tipsAdminProfDirText, "BOTTOMLEFT", 0, -5)
        f.tipsAdminKindText:SetPoint("RIGHT", f.tipsAdminTotalsCard, "RIGHT", -10, 0)
        if type(f.tipsAdminKindText.SetJustifyH) == "function" then f.tipsAdminKindText:SetJustifyH("LEFT") end

        -- Leaderboards row: Top Crafters (left) + Top Recipes (right)
        f.tipsAdminCraftersCard = createElevatedCard(f.tipsAdminView, 218, 134, "left")
        f.tipsAdminCraftersCard:SetPoint("TOPLEFT", f.tipsAdminTotalsCard, "BOTTOMLEFT", 0, -8)

        local tcHdr = f.tipsAdminCraftersCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tcHdr:SetPoint("TOPLEFT", f.tipsAdminCraftersCard, "TOPLEFT", 10, -8)
        tcHdr:SetText("|cffffd100TOP CRAFTERS|r")

        f.tipsAdminCrafterLines = {}
        for i = 1, 5 do
            local ln = f.tipsAdminCraftersCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            ln:SetPoint("TOPLEFT", f.tipsAdminCraftersCard, "TOPLEFT", 10, -(26 + (i - 1) * 20))
            ln:SetPoint("RIGHT", f.tipsAdminCraftersCard, "RIGHT", -6, 0)
            if type(ln.SetJustifyH) == "function" then ln:SetJustifyH("LEFT") end
            if type(ln.SetWordWrap) == "function" then ln:SetWordWrap(false) end
            if type(ln.SetMaxLines) == "function" then ln:SetMaxLines(1) end
            ln:SetText("")
            f.tipsAdminCrafterLines[i] = ln
        end

        f.tipsAdminRecipesCard = createElevatedCard(f.tipsAdminView, 218, 134, "left")
        f.tipsAdminRecipesCard:SetPoint("LEFT", f.tipsAdminCraftersCard, "RIGHT", 8, 0)

        local trHdr = f.tipsAdminRecipesCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        trHdr:SetPoint("TOPLEFT", f.tipsAdminRecipesCard, "TOPLEFT", 10, -8)
        trHdr:SetText("|cffffd100TOP RECIPES & AVG TIP|r")

        f.tipsAdminRecipeLines = {}
        for i = 1, 5 do
            local ln = f.tipsAdminRecipesCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            ln:SetPoint("TOPLEFT", f.tipsAdminRecipesCard, "TOPLEFT", 10, -(26 + (i - 1) * 20))
            ln:SetPoint("RIGHT", f.tipsAdminRecipesCard, "RIGHT", -6, 0)
            if type(ln.SetJustifyH) == "function" then ln:SetJustifyH("LEFT") end
            if type(ln.SetWordWrap) == "function" then ln:SetWordWrap(false) end
            if type(ln.SetMaxLines) == "function" then ln:SetMaxLines(1) end
            ln:SetText("")
            f.tipsAdminRecipeLines[i] = ln
        end

        -- Recent Shard Tip Feed card
        f.tipsAdminFeedCard = createElevatedCard(f.tipsAdminView, 444, 188, nil)
        f.tipsAdminFeedCard:SetPoint("TOPLEFT", f.tipsAdminCraftersCard, "BOTTOMLEFT", 0, -8)

        f.tipsAdminFeedHeader = f.tipsAdminFeedCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        f.tipsAdminFeedHeader:SetPoint("TOPLEFT", f.tipsAdminFeedCard, "TOPLEFT", 10, -8)
        f.tipsAdminFeedHeader:SetText("|cffffd100RECENT SHARD TIP FEED|r")

        f.tipsAdminListBox = CreateFrame("Frame", nil, f.tipsAdminFeedCard, getBackdropTemplate())
        f.tipsAdminListBox:SetSize(432, 154)
        f.tipsAdminListBox:SetPoint("TOPLEFT", f.tipsAdminFeedCard, "TOPLEFT", 6, -26)
        applyBackdrop(f.tipsAdminListBox, THEME.insetBg, THEME.insetBorder)
        f.tipsAdminListBox:EnableMouse(true)
        if type(f.tipsAdminListBox.EnableMouseWheel) == "function" then
            f.tipsAdminListBox:EnableMouseWheel(true)
        end
        f.tipsAdminListBox:SetScript("OnMouseWheel", function(_, delta)
            NS.ScrollAdminTipsFeed(delta > 0 and -1 or 1)
        end)

        f.tipsAdminEmptyText = f.tipsAdminListBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.tipsAdminEmptyText:SetPoint("CENTER", f.tipsAdminListBox, "CENTER", 0, 0)
        f.tipsAdminEmptyText:SetText("|cff64748bNo shard tip telemetry received yet.|r")

        f.tipsAdminScrollbar = createSleekScrollbar(f.tipsAdminListBox, function(val)
            uiState.tipsAdminScrollOffset = val
            NS.RefreshTipsPanel()
        end)

        f.tipsAdminRows = {}
        for slot = 1, TIPS_ADMIN_FEED_ROWS do
            local row = CreateFrame("Frame", nil, f.tipsAdminListBox, getBackdropTemplate())
            row:SetSize(432, 26)
            row:SetPoint("TOPLEFT", f.tipsAdminListBox, "TOPLEFT", 2, -(4 + (slot - 1) * 28))
            applyBackdrop(row, (slot % 2 == 0) and THEME.rowEvenBg or THEME.rowOddBg, THEME.btnGhostBorder)

            row.rightText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.rightText:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            row.rightText:SetSize(110, 14)
            if type(row.rightText.SetJustifyH) == "function" then row.rightText:SetJustifyH("RIGHT") end

            row.leftText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.leftText:SetPoint("LEFT", row, "LEFT", 6, 0)
            row.leftText:SetPoint("RIGHT", row.rightText, "LEFT", -6, 0)
            row.leftText:SetHeight(14)
            if type(row.leftText.SetJustifyH) == "function" then row.leftText:SetJustifyH("LEFT") end
            if type(row.leftText.SetWordWrap) == "function" then row.leftText:SetWordWrap(false) end
            if type(row.leftText.SetMaxLines) == "function" then row.leftText:SetMaxLines(1) end

            row:Hide()
            f.tipsAdminRows[slot] = row
        end
    end

    -- ========================================================================
    -- Inline "+ Link Recipe" Panel (Modern Elevated Card, Shift-click aware)
    -- ========================================================================
    f.linkerPanel = createElevatedCard(f.centerColumn, 468, 412, "top")
    f.linkerPanel:SetPoint("TOPLEFT", f.filterBar, "BOTTOMLEFT", 0, -6)
    f.linkerPanel:Hide()

    local linkerHeader = f.linkerPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    linkerHeader:SetPoint("TOPLEFT", f.linkerPanel, "TOPLEFT", 12, -12)
    linkerHeader:SetText("|cffffd100Link Recipe|r |cff94a3b8(Shift-click link or type name)|r")

    f.linkerCloseBtn = createFlatButton(f.linkerPanel, 58, 22, "default")
    f.linkerCloseBtn:SetPoint("TOPRIGHT", f.linkerPanel, "TOPRIGHT", -10, -10)
    f.linkerCloseBtn:SetText("Close")
    f.linkerCloseBtn:SetScript("OnClick", function()
        NS.ToggleLinkerPanel(false)
    end)

    local linkerDivider = createColorBar(f.linkerPanel, "ARTWORK", THEME.divider)
    if linkerDivider then
        linkerDivider:SetHeight(1)
        linkerDivider:SetPoint("TOPLEFT", f.linkerPanel, "TOPLEFT", 10, -38)
        linkerDivider:SetPoint("TOPRIGHT", f.linkerPanel, "TOPRIGHT", -10, -38)
    end

    local lRecLbl = f.linkerPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lRecLbl:SetPoint("TOPLEFT", f.linkerPanel, "TOPLEFT", 12, -50)
    lRecLbl:SetText("|cffcbd5e1Recipe Name or Shift-Click Link:|r")

    f.linkerRecipeBox = createModernInput(f.linkerPanel, 444, 26, "Shift-click item/spell link or type recipe name...")
    f.linkerRecipeBox:SetPoint("TOPLEFT", lRecLbl, "BOTTOMLEFT", 0, -6)
    f.linkerRecipeBox._onFocusGained = function()
        uiState.linkerRecipeFocused = true
    end
    f.linkerRecipeBox._onFocusLost = function()
        uiState.linkerRecipeFocused = false
    end

    local lProfLbl = f.linkerPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lProfLbl:SetPoint("TOPLEFT", f.linkerRecipeBox, "BOTTOMLEFT", 0, -14)
    lProfLbl:SetText("|cffcbd5e1Profession (Alchemy, Blacksmithing, Enchanting, ...):|r")

    f.linkerProfBox = createModernInput(f.linkerPanel, 240, 26, "Blacksmithing")
    f.linkerProfBox:SetPoint("TOPLEFT", lProfLbl, "BOTTOMLEFT", 0, -6)
    f.linkerProfBox:SetText("Blacksmithing")

    local lMatLbl = f.linkerPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lMatLbl:SetPoint("TOPLEFT", f.linkerProfBox, "BOTTOMLEFT", 0, -14)
    lMatLbl:SetText("|cffcbd5e1Crafting Materials (e.g. Arcanite Bar x12, Thorium Bar x80):|r")

    f.linkerMatsBox = createModernInput(f.linkerPanel, 444, 26, "Arcanite Bar x12, Thorium Bar x80")
    f.linkerMatsBox:SetPoint("TOPLEFT", lMatLbl, "BOTTOMLEFT", 0, -6)

    f.linkerAddBtn = createFlatButton(f.linkerPanel, 138, 28, "primary")
    f.linkerAddBtn:SetPoint("TOPLEFT", f.linkerMatsBox, "BOTTOMLEFT", 0, -18)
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

    f.linkerScanBtn = createFlatButton(f.linkerPanel, 120, 28, "default")
    f.linkerScanBtn:SetPoint("LEFT", f.linkerAddBtn, "RIGHT", 10, 0)
    f.linkerScanBtn:SetText("Scan Open")
    f.linkerScanBtn:SetScript("OnClick", function()
        local queued = NS.ScanOpenProfession(false)
        printMsg("Scanned open profession (" .. tostring(queued) .. " delta packet(s) queued).")
        NS.ToggleLinkerPanel(false)
    end)

    -- ========================================================================
    -- Inline Admin Spotlights & Snapshot Panel (CREATED ONLY FOR SHARD ADMINS)
    -- ========================================================================
    if NS.IsLocalAdmin and NS.IsLocalAdmin() then
        f.adminToggleBtn = createFlatButton(f.filterBar, 96, 24, "default")
        f.adminToggleBtn:SetPoint("LEFT", f.linkerToggleBtn, "RIGHT", 6, 0)
        f.adminToggleBtn:SetText("|cffffd100Admin|r")
        f.adminToggleBtn:SetScript("OnClick", function()
            NS.ToggleAdminPanel()
        end)

        f.adminPanel = createElevatedCard(f.centerColumn, 468, 412, "top")
        f.adminPanel:SetPoint("TOPLEFT", f.filterBar, "BOTTOMLEFT", 0, -6)
        f.adminPanel:Hide()

        local adminHeader = f.adminPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        adminHeader:SetPoint("TOPLEFT", f.adminPanel, "TOPLEFT", 12, -12)
        adminHeader:SetText("|cffffd100Admin Hub|r |cff94a3b8(" .. shardLabel .. ")|r")

        f.adminCloseBtn = createFlatButton(f.adminPanel, 58, 22, "default")
        f.adminCloseBtn:SetPoint("TOPRIGHT", f.adminPanel, "TOPRIGHT", -10, -10)
        f.adminCloseBtn:SetText("Close")
        f.adminCloseBtn:SetScript("OnClick", function()
            NS.ToggleAdminPanel(false)
        end)

        local adminDivider = createColorBar(f.adminPanel, "ARTWORK", THEME.divider)
        if adminDivider then
            adminDivider:SetHeight(1)
            adminDivider:SetPoint("TOPLEFT", f.adminPanel, "TOPLEFT", 10, -38)
            adminDivider:SetPoint("TOPRIGHT", f.adminPanel, "TOPRIGHT", -10, -38)
        end

        -- Main Spotlight #1-#3 controls
        local mLbl = f.adminPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        mLbl:SetPoint("TOPLEFT", f.adminPanel, "TOPLEFT", 12, -46)
        mLbl:SetText("|cffcbd5e1Main Spotlight (Slot 1-3 | Player | Profession | Top Recipes):|r")

        f.adminMainSlotBox = createModernInput(f.adminPanel, 34, 22, "1")
        f.adminMainSlotBox:SetPoint("TOPLEFT", mLbl, "BOTTOMLEFT", 0, -4)
        f.adminMainSlotBox:SetText("1")

        f.adminMainPlayerBox = createModernInput(f.adminPanel, 120, 22, "Player-Realm")
        f.adminMainPlayerBox:SetPoint("LEFT", f.adminMainSlotBox, "RIGHT", 6, 0)

        f.adminMainProfBox = createModernInput(f.adminPanel, 108, 22, "Profession")
        f.adminMainProfBox:SetPoint("LEFT", f.adminMainPlayerBox, "RIGHT", 6, 0)

        f.adminMainTopBox = createModernInput(f.adminPanel, 164, 22, "Top Recipes")
        f.adminMainTopBox:SetPoint("LEFT", f.adminMainProfBox, "RIGHT", 6, 0)

        f.adminMainNoteBox = createModernInput(f.adminPanel, 316, 22, "Spotlight note (optional)")
        f.adminMainNoteBox:SetPoint("TOPLEFT", f.adminMainSlotBox, "BOTTOMLEFT", 0, -5)

        f.adminMainSaveBtn = createFlatButton(f.adminPanel, 122, 22, "default")
        f.adminMainSaveBtn:SetPoint("LEFT", f.adminMainNoteBox, "RIGHT", 6, 0)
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
        pLbl:SetPoint("TOPLEFT", f.adminMainNoteBox, "BOTTOMLEFT", 0, -10)
        pLbl:SetText("|cffcbd5e1Per-Profession Spotlight (Profession | Player | Note):|r")

        f.adminProfNameBox = createModernInput(f.adminPanel, 114, 22, "Blacksmithing")
        f.adminProfNameBox:SetPoint("TOPLEFT", pLbl, "BOTTOMLEFT", 0, -4)
        f.adminProfNameBox:SetText("Blacksmithing")

        f.adminProfPlayerBox = createModernInput(f.adminPanel, 124, 22, "Player-Realm")
        f.adminProfPlayerBox:SetPoint("LEFT", f.adminProfNameBox, "RIGHT", 6, 0)

        f.adminProfNoteBox = createModernInput(f.adminPanel, 194, 22, "Note")
        f.adminProfNoteBox:SetPoint("LEFT", f.adminProfPlayerBox, "RIGHT", 6, 0)

        f.adminProfSaveBtn = createFlatButton(f.adminPanel, 148, 22, "default")
        f.adminProfSaveBtn:SetPoint("TOPLEFT", f.adminProfNameBox, "BOTTOMLEFT", 0, -5)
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
        nLbl:SetPoint("TOPLEFT", f.adminProfSaveBtn, "BOTTOMLEFT", 0, -10)
        nLbl:SetText("|cffcbd5e1New Recipes Spotlight (comma-separated recipe names):|r")

        f.adminNewRecipesBox = createModernInput(f.adminPanel, 316, 22, "Lionheart Helm, Flask of the Titans")
        f.adminNewRecipesBox:SetPoint("TOPLEFT", nLbl, "BOTTOMLEFT", 0, -4)

        f.adminNewRecipesSaveBtn = createFlatButton(f.adminPanel, 122, 22, "default")
        f.adminNewRecipesSaveBtn:SetPoint("LEFT", f.adminNewRecipesBox, "RIGHT", 6, 0)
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

        -- Signed Spotlight Blob (NIST PQC) paste box + Verify & Broadcast
        local sLbl = f.adminPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        sLbl:SetPoint("TOPLEFT", f.adminNewRecipesBox, "BOTTOMLEFT", 0, -12)
        sLbl:SetText("|cffcbd5e1Signed Spotlight Blob (NIST PQC):|r")

        f.adminPqcStatusText = f.adminPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.adminPqcStatusText:SetPoint("RIGHT", f.adminPanel, "RIGHT", -12, 0)
        f.adminPqcStatusText:SetPoint("TOP", sLbl, "TOP", 0, 0)
        f.adminPqcStatusText:SetText("|cff64748bNo active PQC Spotlight|r")

        f.adminSignedBlobBox = createModernInput(f.adminPanel, 316, 24, "<ver>|<expires>|<lmsSigB64>|<entries>")
        f.adminSignedBlobBox:SetPoint("TOPLEFT", sLbl, "BOTTOMLEFT", 0, -4)
        if type(f.adminSignedBlobBox.SetMaxLetters) == "function" then
            f.adminSignedBlobBox:SetMaxLetters(0)
        end

        f.adminSignedApplyBtn = createFlatButton(f.adminPanel, 122, 24, "primary")
        f.adminSignedApplyBtn:SetPoint("LEFT", f.adminSignedBlobBox, "RIGHT", 6, 0)
        f.adminSignedApplyBtn:SetText("Verify & Broadcast")
        f.adminSignedApplyBtn:SetScript("OnClick", function()
            local blob = trim(f.adminSignedBlobBox:GetText() or "")
            local ok, verOrErr, pktCount = NS.ApplySignedSpotlightBlob(blob, true)
            if ok then
                f.adminSignedBlobBox:SetText("")
                printMsg("Verified NIST PQC Spotlight v" .. tostring(verOrErr) .. " (" .. tostring(pktCount or 0) .. " SPOTSC packet(s) queued).")
                NS.RefreshDirectory()
            else
                printMsg("Signed Spotlight rejected: " .. tostring(verOrErr or "invalid_signature") .. ".")
            end
        end)

        -- Broadcast & Build Snapshot buttons
        f.adminBroadcastBtn = createFlatButton(f.adminPanel, 166, 28, "primary")
        f.adminBroadcastBtn:SetPoint("BOTTOMLEFT", f.adminPanel, "BOTTOMLEFT", 12, 14)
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

        f.adminSnapshotBtn = createFlatButton(f.adminPanel, 150, 28, "default")
        f.adminSnapshotBtn:SetPoint("LEFT", f.adminBroadcastBtn, "RIGHT", 10, 0)
        f.adminSnapshotBtn:SetText("Build Snapshot")
        f.adminSnapshotBtn:SetScript("OnClick", function()
            local payload, err = NS.BuildShardSnapshotPayload()
            if payload then
                printMsg("Built signed snapshot v" .. tostring(payload.version) .. " [" .. tostring(payload.checksum) .. "] for " .. tostring(payload.shard) .. ".")
            else
                printMsg(err or "Failed to build snapshot.")
            end
        end)

        f.adminSpotPasteBtn = createFlatButton(f.adminPanel, 118, 28, "default")
        f.adminSpotPasteBtn:SetPoint("LEFT", f.adminSnapshotBtn, "RIGHT", 10, 0)
        f.adminSpotPasteBtn:SetText("Paste PQC Blob")
        f.adminSpotPasteBtn:SetScript("OnClick", function()
            NS.OpenSpotPasteModal()
        end)
    end

    -- ========================================================================
    -- RIGHT COLUMN (212px): Sync + Spotlight New Recipes + Main Spotlights #1-#3
    -- ========================================================================
    f.rightColumn = CreateFrame("Frame", nil, f)
    f.rightColumn:SetSize(212, 482)
    f.rightColumn:SetPoint("TOPLEFT", f.centerColumn, "TOPRIGHT", 8, 0)

    f.syncBtn = createFlatButton(f.rightColumn, 212, 30, "primary")
    f.syncBtn:SetPoint("TOPLEFT", f.rightColumn, "TOPLEFT", 0, 0)
    f.syncBtn:SetText("Sync")
    f.syncBtn:SetScript("OnClick", function()
        local res = NS.TriggerManualSync()
        if f.syncStatusText and res then
            local msg = res.statusText or "Synced - open a prof to scan"
            f.syncStatusText:SetText("|cff94a3b8" .. msg .. "|r")
        end
        NS.RefreshDirectory()
    end)

    f.syncStatusText = f.rightColumn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.syncStatusText:SetPoint("TOP", f.syncBtn, "BOTTOM", 0, -4)
    f.syncStatusText:SetText("|cff64748bReady|r")

    -- SPOTLIGHT - NEW RECIPES elevated card (2px gold top bar)
    f.newRecipesCard = createElevatedCard(f.rightColumn, 212, 116, "top")
    f.newRecipesCard:SetPoint("TOPLEFT", f.rightColumn, "TOPLEFT", 0, -48)

    f.newRecipesCard.titleText = f.newRecipesCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.newRecipesCard.titleText:SetPoint("TOPLEFT", f.newRecipesCard, "TOPLEFT", 10, -9)
    f.newRecipesCard.titleText:SetText("|cffffd100SPOTLIGHT - NEW RECIPES|r")

    f.newRecipesCard.pqcBadge = f.newRecipesCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.newRecipesCard.pqcBadge:SetPoint("TOPRIGHT", f.newRecipesCard, "TOPRIGHT", -8, -9)
    f.newRecipesCard.pqcBadge:SetText("")
    f.newRecipesCard.pqcBadge:Hide()

    f.newRecipeButtons = {}
    for i = 1, 4 do
        local rb = createFlatButton(f.newRecipesCard, 196, 20, "ghost")
        rb:SetPoint("TOPLEFT", f.newRecipesCard, "TOPLEFT", 8, -(26 + (i - 1) * 21))
        if rb.label then
            if type(rb.label.ClearAllPoints) == "function" then
                rb.label:ClearAllPoints()
            end
            rb.label:SetPoint("LEFT", rb, "LEFT", 4, 0)
            rb.label:SetPoint("RIGHT", rb, "RIGHT", -4, 0)
            if type(rb.label.SetJustifyH) == "function" then
                rb.label:SetJustifyH("LEFT")
            end
        end
        rb:SetText("")
        f.newRecipeButtons[i] = rb
    end

    -- MAIN SPOTLIGHT #1, #2, #3 elevated cards (3px gold left accent bar when active)
    f.mainSpotlightCards = {}
    for slot = 1, 3 do
        local card = createElevatedCard(f.rightColumn, 212, 98, "left", "Button")
        card:SetPoint("TOPLEFT", f.rightColumn, "TOPLEFT", 0, -(172 + (slot - 1) * 106))
        if type(card.RegisterForClicks) == "function" then
            card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        end

        card.titleText = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        card.titleText:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -9)
        card.titleText:SetPoint("RIGHT", card, "RIGHT", -8, 0)
        if type(card.titleText.SetJustifyH) == "function" then
            card.titleText:SetJustifyH("LEFT")
        end
        card.titleText:SetText("|cffffd100MAIN SPOTLIGHT #" .. tostring(slot) .. "|r")

        card.playerText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        card.playerText:SetPoint("TOPLEFT", card.titleText, "BOTTOMLEFT", 0, -6)
        card.playerText:SetPoint("RIGHT", card, "RIGHT", -8, 0)
        if type(card.playerText.SetJustifyH) == "function" then
            card.playerText:SetJustifyH("LEFT")
        end

        card.profText = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        card.profText:SetPoint("TOPLEFT", card.playerText, "BOTTOMLEFT", 0, -4)
        card.profText:SetPoint("RIGHT", card, "RIGHT", -8, 0)
        if type(card.profText.SetJustifyH) == "function" then
            card.profText:SetJustifyH("LEFT")
        end

        card.topRecipesText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        card.topRecipesText:SetPoint("TOPLEFT", card.profText, "BOTTOMLEFT", 0, -4)
        card.topRecipesText:SetPoint("RIGHT", card, "RIGHT", -8, 0)
        if type(card.topRecipesText.SetJustifyH) == "function" then
            card.topRecipesText:SetJustifyH("LEFT")
        end

        card:SetScript("OnEnter", function(self)
            if self._isPopulated then
                updateBackdropColors(self, THEME.cardHoverBg, THEME.goldBorder)
            end
        end)
        card:SetScript("OnLeave", function(self)
            if self._isPopulated then
                updateBackdropColors(self, THEME.cardBg, THEME.cardBorder)
            else
                updateBackdropColors(self, THEME.cardMutedBg, THEME.cardMutedBorder)
            end
        end)

        f.mainSpotlightCards[slot] = card
    end

    -- ========================================================================
    -- Floating Multi-Line NIST PQC Spotlight Paste Modal (/ztrd spotpaste)
    -- Solves WoW's 255-char chat editbox limit for ~3,500-char LMS blobs
    -- ========================================================================
    local modal = CreateFrame("Frame", "ZTRealmDirSpotPasteModal", UIParent, getBackdropTemplate())
    modal:SetSize(560, 260)
    modal:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    modal:SetFrameStrata("DIALOG")
    modal:SetFrameLevel(80)
    modal:SetMovable(true)
    modal:EnableMouse(true)
    modal:SetClampedToScreen(true)
    modal:RegisterForDrag("LeftButton")
    modal:SetScript("OnDragStart", modal.StartMoving)
    modal:SetScript("OnDragStop", modal.StopMovingOrSizing)
    applyBackdrop(modal, THEME.windowBg, THEME.goldBorder)

    local modalHeader = CreateFrame("Frame", nil, modal, getBackdropTemplate())
    modalHeader:SetHeight(32)
    modalHeader:SetPoint("TOPLEFT", modal, "TOPLEFT", 1, -1)
    modalHeader:SetPoint("TOPRIGHT", modal, "TOPRIGHT", -1, -1)
    applyBackdrop(modalHeader, THEME.headerBg, THEME.headerBorder)

    local modalAccent = createColorBar(modalHeader, "OVERLAY", THEME.goldBar)
    if modalAccent then
        modalAccent:SetHeight(2)
        modalAccent:SetPoint("TOPLEFT", modalHeader, "TOPLEFT", 0, 0)
        modalAccent:SetPoint("TOPRIGHT", modalHeader, "TOPRIGHT", 0, 0)
    end

    local modalTitle = modalHeader:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    modalTitle:SetPoint("LEFT", modalHeader, "LEFT", 12, 0)
    modalTitle:SetText("|cffffd100ZT-realm-dir|r |cffcbd5e1- Paste Signed Spotlight Blob (NIST SP 800-208 PQC)|r")

    local modalClose = createFlatButton(modalHeader, 24, 22, "close")
    modalClose:SetPoint("RIGHT", modalHeader, "RIGHT", -6, 0)
    modalClose:SetText("X")
    modalClose:SetScript("OnClick", function()
        modal:Hide()
    end)

    local modalHint = modal:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    modalHint:SetPoint("TOPLEFT", modalHeader, "BOTTOMLEFT", 12, -8)
    modalHint:SetText("|cff94a3b8Press Ctrl+V to paste the full <ver>|<expires>|<sigB64>|<entries> blob (supports 10,000+ chars):|r")

    local boxWrap = CreateFrame("Frame", nil, modal, getBackdropTemplate())
    boxWrap:SetPoint("TOPLEFT", modalHint, "BOTTOMLEFT", 0, -6)
    boxWrap:SetPoint("TOPRIGHT", modal, "TOPRIGHT", -12, -54)
    boxWrap:SetHeight(144)
    applyBackdrop(boxWrap, THEME.searchBg, THEME.insetBorder)

    local pasteBox = CreateFrame("EditBox", nil, boxWrap)
    pasteBox:SetPoint("TOPLEFT", boxWrap, "TOPLEFT", 6, -6)
    pasteBox:SetPoint("BOTTOMRIGHT", boxWrap, "BOTTOMRIGHT", -6, 6)
    pasteBox:SetFontObject("ChatFontNormal")
    pasteBox:SetAutoFocus(false)
    if type(pasteBox.SetMultiLine) == "function" then
        pasteBox:SetMultiLine(true)
    end
    if type(pasteBox.SetMaxLetters) == "function" then
        pasteBox:SetMaxLetters(0)
    end
    pasteBox:SetText("")

    local statusText = modal:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("BOTTOMLEFT", modal, "BOTTOMLEFT", 12, 16)
    statusText:SetPoint("RIGHT", modal, "RIGHT", -240, 0)
    statusText:SetJustifyH("LEFT")
    statusText:SetText("|cff94a3b80 chars ready (Ctrl+V to paste)|r")

    pasteBox:SetScript("OnTextChanged", function(self)
        local raw = self:GetText() or ""
        statusText:SetText(string.format("|cff94a3b8%d chars ready (Ctrl+V to paste)|r", #raw))
    end)
    pasteBox:SetScript("OnEscapePressed", function()
        modal:Hide()
    end)

    local applyBtn = createFlatButton(modal, 146, 26, "primary")
    applyBtn:SetPoint("BOTTOMRIGHT", modal, "BOTTOMRIGHT", -12, 12)
    applyBtn:SetText("Verify & Broadcast")
    applyBtn:SetScript("OnClick", function()
        local raw = pasteBox:GetText() or ""
        local cleaned = trim(raw:gsub("[\r\n]+", ""))
        if cleaned == "" then
            statusText:SetText("|cfff87171Paste a signed Spotlight blob first.|r")
            return
        end
        local ok, verOrErr, pktCount = NS.ApplySignedSpotlightBlob(cleaned, true, nil, modal._pubKeyHexOverride)
        if ok then
            pasteBox:SetText("")
            statusText:SetText("|cff22c55eVerified v" .. tostring(verOrErr) .. " (" .. tostring(pktCount or 0) .. " SPOTSC pkts queued)|r")
            printMsg("Verified NIST PQC Spotlight v" .. tostring(verOrErr) .. " (" .. tostring(pktCount or 0) .. " SPOTSC packet(s) queued).")
            if mainFrame and mainFrame:IsShown() then
                NS.RefreshDirectory()
            end
        else
            statusText:SetText("|cfff87171Rejected: " .. tostring(verOrErr or "invalid_signature") .. "|r")
            printMsg("Signed Spotlight rejected: " .. tostring(verOrErr or "invalid_signature") .. ".")
        end
    end)

    local clearBtn = createFlatButton(modal, 68, 26, "default")
    clearBtn:SetPoint("RIGHT", applyBtn, "LEFT", -8, 0)
    clearBtn:SetText("Clear")
    clearBtn:SetScript("OnClick", function()
        pasteBox:SetText("")
        statusText:SetText("|cff94a3b80 chars ready (Ctrl+V to paste)|r")
        pasteBox:SetFocus()
    end)

    modal:Hide()
    f.spotPasteModal = modal
    f.spotPasteBox = pasteBox
    f.spotPasteStatus = statusText
    f.spotPasteApplyBtn = applyBtn
    f.spotPasteClearBtn = clearBtn
    f.spotPasteCloseBtn = modalClose

    f:SetScript("OnShow", function()
        NS.RefreshMyProfessionButtons()
        NS.RefreshDirectory()
    end)
    f:SetScript("OnHide", function()
        if f.searchScopeMenu then
            f.searchScopeMenu:Hide()
        end
        if f.qualityFilterMenu then
            f.qualityFilterMenu:Hide()
        end
    end)

    f:Hide()
    mainFrame = f
    NS.MainFrame = f
    NS.InstallLinkHook()
    NS.BuildMinimapButton(false)
    NS.RefreshMyProfessionButtons()
    return f
end

function NS.OpenSpotPasteModal(pubKeyHexOverride)
    local f = NS.BuildUI(false)
    if f and f.spotPasteModal then
        f.spotPasteModal._pubKeyHexOverride = pubKeyHexOverride
        f.spotPasteModal:Show()
        if f.spotPasteBox and type(f.spotPasteBox.SetFocus) == "function" then
            f.spotPasteBox:SetFocus()
        end
        return f.spotPasteModal
    end
    return nil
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
    if mainFrame then
        NS.RefreshVersionText()
        if mainFrame:IsShown() then
            NS.RefreshDirectory()
        end
    end
end

-- ============================================================================
-- Slash Commands (/ztrealmdir, /ztrd, /rd, /profdir, /pd)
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

function NS.HandleSlashCommand(msg, pubKeyHexOverride)
    local input = trim(msg or "")
    if input == "" then
        NS.ToggleUI()
        return true
    end

    local cmd, rest = input:match("^(%S+)%s*(.*)$")
    cmd = (cmd or ""):lower()

    if cmd == "settings" or cmd == "config" or cmd == "options" then
        local frame = NS.BuildUI(false)
        if not frame:IsShown() then
            frame:Show()
        end
        NS.ToggleSettingsPanel(true)
        return true
    elseif cmd == "tips" or cmd == "tip" then
        local frame = NS.BuildUI(false)
        if not frame:IsShown() then
            frame:Show()
        end
        NS.ToggleTipsPanel(true)
        return true
    elseif cmd == "spotpaste" then
        local modal = NS.OpenSpotPasteModal(pubKeyHexOverride)
        return modal ~= nil, modal
    elseif cmd == "join" then
        local chId, ok = NS.JoinDirectoryChannel()
        if ok then
            printMsg("Joined channel '" .. tostring(NS.CUSTOM_CHANNEL_NAME) .. "'" .. (chId and (" (#" .. tostring(chId) .. ")") or "") .. ".")
        else
            printMsg("Unable to join channel '" .. tostring(NS.CUSTOM_CHANNEL_NAME) .. "'.")
        end
        return ok
    elseif cmd == "scan" then
        local res = NS.TriggerManualSync()
        local statusMsg = (res and res.statusText) or "Synced - open a prof to scan"
        if mainFrame and mainFrame.syncStatusText then
            mainFrame.syncStatusText:SetText("|cff94a3b8" .. statusMsg .. "|r")
        end
        printMsg(statusMsg .. " [" .. tostring(res.shardKey) .. ", " .. tostring(res.scannedPackets) .. " delta packet(s) queued].")
        return true
    elseif cmd == "link" then
        local recipePart, profPart, matsPart = parseLinkSlashArgs(rest)
        if recipePart == "" then
            printMsg("Usage: /ztrd link <link or name> [prof: <Profession>] [mats: <mat1 xN, mat2 xM>]")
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
        local sub, subRest = trim(rest or ""):match("^(%S+)%s*(.*)$")
        sub = (sub or ""):lower()
        if sub == "signed" then
            if trim(subRest or "") == "" then
                printMsg("Usage: /ztrd spot signed <version>|<expires>|<sigB64>|<entries>")
                return false
            end
            local ok, verOrErr, pktCount = NS.ApplySignedSpotlightBlob(subRest, true, nil, pubKeyHexOverride)
            if ok then
                printMsg("Applied NIST PQC signed spotlights v" .. tostring(verOrErr) .. " (" .. tostring(pktCount or 0) .. " SPOTSC packet(s) queued).")
                if mainFrame and mainFrame:IsShown() then
                    NS.RefreshDirectory()
                end
                return true, verOrErr, pktCount
            else
                printMsg("Signed spotlight rejected: " .. tostring(verOrErr or "invalid_signature") .. ".")
                return false, verOrErr
            end
        end
        if not NS.IsLocalAdmin or not NS.IsLocalAdmin() then
            printMsg("Unauthorized: only ZT-realm-dir admins for this shard can manage spotlights.")
            return false
        end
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
                printMsg("Usage: /ztrd spot main <1-3> <Player-Realm> <Profession> [Top1,Top2 | Note]")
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
                printMsg("Usage: /ztrd spot prof <Profession> <Player-Realm> [Note]")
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
            printMsg("Usage: /ztrd spot signed <ver>|<exp>|<sigB64>|<entries> | main <1-3> <player> <prof> [top | note] | prof <prof> <player> [note] | new <r1, r2> | broadcast")
            return false
        end
    else
        printMsg("Commands: /ztrealmdir (/ztrd, /rd) | /ztrd tips | /ztrd settings | /ztrd spotpaste | /ztrd link <link/name> [mats: ...] | /ztrd scan | /ztrd join | /ztrd spot ...")
        return false
    end
end

SLASH_ZTREALMDIR1 = "/ztrealmdir"
SLASH_ZTREALMDIR2 = "/ztrd"
SLASH_ZTREALMDIR3 = "/rd"
SLASH_ZTREALMDIR4 = "/profdir"
SLASH_ZTREALMDIR5 = "/pd"
if type(SlashCmdList) ~= "table" then
    SlashCmdList = {}
end
SlashCmdList["ZTREALMDIR"] = function(msg)
    NS.HandleSlashCommand(msg)
end

-- Initialize UI frame, minimap button & profession quick-launch listeners
local uiInitFrame = CreateFrame("Frame")
uiInitFrame:RegisterEvent("PLAYER_LOGIN")
uiInitFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
uiInitFrame:RegisterEvent("SKILL_LINES_CHANGED")
uiInitFrame:RegisterEvent("SPELLS_CHANGED")
uiInitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
uiInitFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        NS.BuildUI(false)
        NS.BuildMinimapButton(false)
        NS.RefreshMyProfessionButtons()
    elseif event == "PLAYER_ENTERING_WORLD"
        or event == "SKILL_LINES_CHANGED"
        or event == "SPELLS_CHANGED"
        or event == "PLAYER_REGEN_ENABLED"
    then
        if mainFrame then
            NS.RefreshMyProfessionButtons()
        end
    end
end)
NS.UIInitFrame = uiInitFrame

return NS
