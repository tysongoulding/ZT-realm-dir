-- Comprehensive Lua 5.1 simulation test suite for ZT-yellowpages v1.0.0 (WoW: Forever Interface 16001)

local passed = 0
local failed = 0

local function assertTrue(cond, msg)
    if not cond then
        error("ASSERTION FAILED: " .. tostring(msg), 2)
    end
end

local function assertEqual(actual, expected, msg)
    if actual ~= expected then
        error(string.format("ASSERTION FAILED (%s): expected [%s], got [%s]",
            tostring(msg), tostring(expected), tostring(actual)), 2)
    end
end

local function runTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("[PASS] " .. name)
    else
        failed = failed + 1
        print("[FAIL] " .. name .. "\n  -> " .. tostring(err))
    end
end

-- ============================================================================
-- WoW 1.60.1 API Mock Harness
-- ============================================================================
local mockState = {
    now = 2000000,
    playerName = "Zertier",
    playerRealm = "Forever Normal",
    normalizedRealm = "ForeverNormal",
    playerFaction = "Horde",
    inGuild = true,
    channels = {},
    nextChannelId = 4,
    mapID = 1454, -- Orgrimmar
    posX = 0.50,
    posY = 0.50,
    mapNames = {
        [1454] = "Orgrimmar",
        [1453] = "Stormwind City",
        [1456] = "Thunder Bluff",
        [1455] = "Ironforge",
    },
    registeredPrefixes = {},
    sentMessages = {},
    joinTempCalls = {},
    joinByNameCalls = {},
    tickers = {},
    afterTimers = {},
    chatMessages = {},
    openedChats = {},
    insertedLinks = {},
    tradeSkills = {},
    tradeSkillLine = "Blacksmithing",
    crafts = {},
    craftLine = "Enchanting",
    guildMembers = {},
    inCombat = false,
    skillLines = {},
    expandCalls = 0,
    collapseCalls = 0,
    professionsSlots = nil,
    professionInfos = {},
    spellTabs = {},
    spellBook = {},
    spellInfo = {},
    playerSpells = {},
    modernSpellLines = {},
    modernSpellBook = {},
    modernSpellInfo = {},
    modernSpellKnown = {},
    modernItemNames = {},
    itemIcons = {},
    itemCounts = {},
    shiftDown = false,
    itemInfos = {},
    spellLinks = {},
    modernTradeSkill = {
        ready = false,
        baseProfession = nil,
        childProfession = nil,
        recipeIDs = {},
        recipes = {},
        schematics = {},
        listLink = nil,
    },
    setItemRefCalls = {},
    trade = {
        partner = nil,
        myGold = 0,
        targetGold = 0,
        myItems = {},
        targetItems = {},
    },
    inbox = {},
    takeInboxMoneyCalls = {},
}

local function resetMockEvents()
    mockState.sentMessages = {}
    mockState.joinTempCalls = {}
    mockState.joinByNameCalls = {}
    mockState.chatMessages = {}
    mockState.openedChats = {}
    mockState.insertedLinks = {}
end

local function createMockWidget(widgetType, name, parent, template)
    local w = {
        _type = widgetType,
        _name = name,
        _parent = parent,
        _template = template,
        _shown = true,
        _enabled = true,
        _focused = false,
        _text = "",
        _events = {},
        _scripts = {},
        _children = {},
        _points = {},
        _attributes = {},
        _width = 0,
        _height = 0,
    }
    if widgetType == "Frame" and template == "BasicFrameTemplateWithInset" then
        w.TitleText = createMockWidget("FontString", nil, w, nil)
    end
    function w:SetSize(width, height) self._width = width; self._height = height end
    function w:SetHeight(h) self._height = h end
    function w:SetWidth(width) self._width = width end
    function w:GetWidth() return self._width end
    function w:GetHeight() return self._height end
    function w:SetAttribute(k, v)
        if type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown() then
            error("Blocked protected SetAttribute during combat lockdown: " .. tostring(k))
        end
        self._attributes[k] = v
    end
    function w:GetAttribute(k) return self._attributes[k] end
    function w:SetPoint(...) self._points[#self._points + 1] = { ... } end
    function w:ClearAllPoints() self._points = {} end
    function w:SetAllPoints(target) self._allPoints = target or true end
    function w:SetMovable(v) self._movable = v end
    function w:EnableMouse(v) self._mouse = v end
    function w:EnableMouseWheel(v) self._mouseWheel = v end
    function w:SetClampedToScreen(v) self._clamped = v end
    function w:RegisterForDrag(...) self._drag = { ... } end
    function w:RegisterForClicks(...) self._clicks = { ... } end
    function w:StartMoving() self._moving = true end
    function w:StopMovingOrSizing() self._moving = false end
    function w:SetAutoFocus(v) self._autoFocus = v end
    function w:SetMultiLine(v) self._multiLine = v end
    function w:SetNumeric(v) self._numeric = v end
    function w:SetMaxLetters(n) self._maxLetters = n end
    function w:SetFontObject(f) self._fontObject = f end
    function w:SetTextInsets(...) self._textInsets = { ... } end
    function w:SetJustifyH(j) self._justifyH = j end
    function w:SetWordWrap(v) self._wordWrap = v end
    function w:SetMaxLines(n) self._maxLines = n end
    function w:SetShadowOffset(x, y) self._shadowOffset = { x, y } end
    function w:SetFrameStrata(s) self._strata = s end
    function w:SetFrameLevel(l) self._level = l end
    function w:GetFrameLevel() return self._level or 1 end
    function w:SetScrollChild(child) self._scrollChild = child end
    function w:SetBackdrop(b) self._backdrop = b end
    function w:SetBackdropColor(r, g, b, a) self._backdropColor = { r, g, b, a } end
    function w:SetBackdropBorderColor(r, g, b, a) self._backdropBorderColor = { r, g, b, a } end
    function w:SetHighlightTexture(t) self._highlightTexture = t end
    function w:SetTexture(...) self._texture = { ... } end
    function w:SetColorTexture(r, g, b, a) self._colorTexture = { r, g, b, a } end
    function w:SetVertexColor(r, g, b, a) self._vertexColor = { r, g, b, a } end
    function w:SetTexCoord(...) self._texCoord = { ... } end
    function w:SetOrientation(o) self._orientation = o end
    function w:SetValueStep(s) self._valueStep = s end
    function w:SetObeyStepOnDrag(v) self._obeyStep = v end
    function w:SetMinMaxValues(mn, mx) self._minVal = mn; self._maxVal = mx end
    function w:GetMinMaxValues() return self._minVal or 0, self._maxVal or 0 end
    function w:SetValue(v)
        self._value = v
        if self._scripts["OnValueChanged"] then
            self._scripts["OnValueChanged"](self, v)
        end
    end
    function w:GetValue() return self._value or 0 end
    function w:SetThumbTexture(texPath)
        local tex = createMockWidget("Texture", nil, self, nil)
        tex:SetTexture(texPath)
        self._thumbTexture = tex
        return tex
    end
    function w:GetThumbTexture() return self._thumbTexture end
    function w:GetCenter() return 500, 500 end
    function w:GetEffectiveScale() return 1 end
    function w:Enable() self._enabled = true end
    function w:Disable() self._enabled = false end
    function w:IsEnabled() return self._enabled end
    function w:Show()
        local wasHidden = not self._shown
        self._shown = true
        if wasHidden and self._scripts["OnShow"] then
            self._scripts["OnShow"](self)
        end
    end
    function w:Hide()
        local wasShown = self._shown
        self._shown = false
        if wasShown and self._scripts["OnHide"] then
            self._scripts["OnHide"](self)
        end
    end
    function w:IsShown() return self._shown end
    function w:SetText(t)
        self._text = tostring(t or "")
        if self._type == "EditBox" and self._scripts["OnTextChanged"] then
            self._scripts["OnTextChanged"](self)
        end
    end
    function w:GetText() return self._text end
    function w:SetFocus()
        self._focused = true
        if self._scripts["OnEditFocusGained"] then
            self._scripts["OnEditFocusGained"](self)
        end
    end
    function w:ClearFocus()
        self._focused = false
        if self._scripts["OnEditFocusLost"] then
            self._scripts["OnEditFocusLost"](self)
        end
    end
    function w:RegisterEvent(ev) self._events[ev] = true end
    function w:SetScript(scriptName, fn) self._scripts[scriptName] = fn end
    function w:GetScript(scriptName) return self._scripts[scriptName] end
    function w:FireEvent(ev, ...)
        if self._events[ev] and self._scripts["OnEvent"] then
            self._scripts["OnEvent"](self, ev, ...)
        end
    end
    function w:Click(btn)
        if not self._enabled then
            return
        end
        if self._scripts["OnClick"] then
            self._scripts["OnClick"](self, btn or "LeftButton")
        end
    end
    function w:CreateFontString(fsName, layer, inherits)
        local fs = createMockWidget("FontString", fsName, self, inherits)
        self._children[#self._children + 1] = fs
        return fs
    end
    function w:CreateTexture(texName, layer, inherits)
        local tex = createMockWidget("Texture", texName, self, inherits)
        self._children[#self._children + 1] = tex
        return tex
    end
    if parent and parent._children then
        parent._children[#parent._children + 1] = w
    end
    return w
end

-- Install global WoW API mocks
_G.UIParent = createMockWidget("Frame", "UIParent", nil, nil)
_G.Minimap = createMockWidget("Frame", "Minimap", _G.UIParent, nil)
_G.BackdropTemplateMixin = {}
_G.UISpecialFrames = {}
_G.GameTooltip = {
    lines = {},
    SetOwner = function(self, owner, anchor)
        self.owner = owner
        self.anchor = anchor
        self.lines = {}
        self.itemID = nil
        self.spellID = nil
        self.hyperlink = nil
        self.title = nil
    end,
    SetItemByID = function(self, itemID) self.itemID = itemID end,
    SetSpellByID = function(self, spellID) self.spellID = spellID end,
    SetHyperlink = function(self, link) self.hyperlink = link end,
    SetText = function(self, text) self.title = text; self.lines[#self.lines + 1] = text end,
    AddLine = function(self, text) self.lines[#self.lines + 1] = text end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown = false end,
}
_G.CreateFrame = function(frameType, name, parent, template)
    local w = createMockWidget(frameType, name, parent, template)
    if type(name) == "string" and name ~= "" then
        _G[name] = w
    end
    return w
end
_G.IsShiftKeyDown = function()
    return mockState.shiftDown == true
end
_G.GetItemInfo = function(itemID)
    local info = mockState.itemInfos[itemID]
    if type(info) == "table" then
        return info.name, info.link, info.quality
    end
    return nil
end
_G.GetSpellLink = function(spellID)
    return mockState.spellLinks[spellID]
end
_G.time = function() return mockState.now end
_G.UnitName = function(unit)
    if unit == "player" then
        return mockState.playerName, nil
    end
    if unit == "NPC" then
        return mockState.trade.partner, nil
    end
    return nil, nil
end
_G.ERR_TRADE_COMPLETE = "Trade complete."
_G.GetPlayerTradeMoney = function()
    return mockState.trade.myGold or 0
end
_G.GetTargetTradeMoney = function()
    return mockState.trade.targetGold or 0
end
_G.GetTradePlayerItemInfo = function(slot)
    local item = mockState.trade.myItems[slot]
    if not item then return nil end
    return item.name, item.texture or "", item.qty or 1, item.quality or 1, true, item.enchantment
end
_G.GetTradePlayerItemLink = function(slot)
    local item = mockState.trade.myItems[slot]
    return item and item.link or nil
end
_G.GetTradeTargetItemInfo = function(slot)
    local item = mockState.trade.targetItems[slot]
    if not item then return nil end
    return item.name, item.texture or "", item.qty or 1, item.quality or 1, true, item.enchantment
end
_G.GetTradeTargetItemLink = function(slot)
    local item = mockState.trade.targetItems[slot]
    return item and item.link or nil
end
_G.GetInboxNumItems = function()
    return #mockState.inbox, #mockState.inbox
end
_G.GetInboxHeaderInfo = function(index)
    local m = mockState.inbox[index]
    if not m then return nil end
    local itemCnt = m.hasItem
    if itemCnt == nil and type(m.items) == "table" then itemCnt = #m.items end
    return "", "", m.sender, m.subject, m.money or 0, m.cod or 0, 30, itemCnt or 0, false, false, false, true, false
end
_G.GetInboxItem = function(mailIndex, attachIndex)
    local m = mockState.inbox[mailIndex]
    if not m or type(m.items) ~= "table" then return nil end
    local it = m.items[attachIndex or 1]
    if not it then return nil end
    if it.legacy then
        return it.name, it.texture or "", it.count or 1, it.quality or 1, true
    end
    return it.name, it.itemID or 0, it.texture or "", it.count or 1, it.quality or 1, true
end
_G.GetInboxItemLink = function(mailIndex, attachIndex)
    local m = mockState.inbox[mailIndex]
    if not m or type(m.items) ~= "table" then return nil end
    local it = m.items[attachIndex or 1]
    return it and it.link or nil
end
_G.TakeInboxMoney = function(index)
    mockState.takeInboxMoneyCalls[#mockState.takeInboxMoneyCalls + 1] = index
end
_G.hooksecurefunc = function(targetOrFunc, funcNameOrHook, maybeHook)
    if type(targetOrFunc) == "string" and type(funcNameOrHook) == "function" then
        local orig = _G[targetOrFunc]
        if type(orig) == "function" then
            _G[targetOrFunc] = function(...)
                local r1, r2, r3 = orig(...)
                funcNameOrHook(...)
                return r1, r2, r3
            end
        end
    elseif type(targetOrFunc) == "table" and type(funcNameOrHook) == "string" and type(maybeHook) == "function" then
        local orig = targetOrFunc[funcNameOrHook]
        if type(orig) == "function" then
            targetOrFunc[funcNameOrHook] = function(...)
                local r1, r2, r3 = orig(...)
                maybeHook(...)
                return r1, r2, r3
            end
        end
    end
end
_G.UnitFactionGroup = function(unit)
    if unit == "player" then
        return mockState.playerFaction, mockState.playerFaction
    end
    return nil, nil
end
_G.GetNormalizedRealmName = function() return mockState.normalizedRealm end
_G.GetRealmName = function() return mockState.playerRealm end
_G.IsInGuild = function() return mockState.inGuild end
_G.GetChannelName = function(name)
    return mockState.channels[name] or 0
end
_G.JoinTemporaryChannel = function(name)
    mockState.joinTempCalls[#mockState.joinTempCalls + 1] = name
    if not mockState.channels[name] then
        mockState.channels[name] = mockState.nextChannelId
        mockState.nextChannelId = mockState.nextChannelId + 1
    end
end
_G.JoinChannelByName = function(name)
    mockState.joinByNameCalls[#mockState.joinByNameCalls + 1] = name
    if not mockState.channels[name] then
        mockState.channels[name] = mockState.nextChannelId
        mockState.nextChannelId = mockState.nextChannelId + 1
    end
end
_G.C_ChatInfo = {
    RegisterAddonMessagePrefix = function(prefix)
        mockState.registeredPrefixes[prefix] = true
        return true
    end,
    SendAddonMessage = function(prefix, payload, chatType, target)
        mockState.sentMessages[#mockState.sentMessages + 1] = {
            prefix = prefix,
            payload = payload,
            chatType = chatType,
            target = target,
        }
        return true
    end,
}
_G.C_Map = {
    GetBestMapForUnit = function(unit)
        if unit == "player" then return mockState.mapID end
        return nil
    end,
    GetPlayerMapPosition = function(mapID, unit)
        if unit == "player" and mapID == mockState.mapID then
            return {
                GetXY = function() return mockState.posX, mockState.posY end
            }
        end
        return nil
    end,
    GetMapInfo = function(mapID)
        local n = mockState.mapNames[mapID]
        if n then return { name = n } end
        return nil
    end,
}
_G.C_Timer = {
    NewTicker = function(interval, callback)
        local t = { interval = interval, callback = callback, cancelled = false }
        function t:Cancel() self.cancelled = true end
        mockState.tickers[#mockState.tickers + 1] = t
        return t
    end,
    After = function(delay, callback)
        local t = { delay = delay, callback = callback, fired = false }
        mockState.afterTimers[#mockState.afterTimers + 1] = t
        return t
    end,
}

-- TradeSkill API mocks (including links + reagents)
_G.GetTradeSkillLine = function() return mockState.tradeSkillLine end
_G.GetNumTradeSkills = function() return #mockState.tradeSkills end
_G.GetTradeSkillInfo = function(i)
    local row = mockState.tradeSkills[i]
    if not row then return nil end
    return row.name, row.skillType
end
_G.GetTradeSkillRecipeLink = function(i)
    local row = mockState.tradeSkills[i]
    return row and row.recipeLink or nil
end
_G.GetTradeSkillItemLink = function(i)
    local row = mockState.tradeSkills[i]
    return row and row.itemLink or nil
end
_G.GetTradeSkillNumReagents = function(i)
    local row = mockState.tradeSkills[i]
    return (row and row.reagents) and #row.reagents or 0
end
_G.GetTradeSkillReagentInfo = function(i, j)
    local row = mockState.tradeSkills[i]
    local mat = row and row.reagents and row.reagents[j]
    if not mat then return nil end
    return mat.name, "Interface\\Icons\\INV_Misc_QuestionMark", mat.count
end

-- Craft (Enchanting) API mocks (including links + reagents)
_G.GetCraftDisplaySkillLine = function() return mockState.craftLine end
_G.GetNumCrafts = function() return #mockState.crafts end
_G.GetCraftInfo = function(i)
    local row = mockState.crafts[i]
    if not row then return nil end
    return row.name, row.subSpell, row.craftType
end
_G.GetCraftItemLink = function(i)
    local row = mockState.crafts[i]
    return row and row.itemLink or nil
end
_G.GetCraftRecipeLink = function(i)
    local row = mockState.crafts[i]
    return row and row.recipeLink or nil
end
_G.GetCraftNumReagents = function(i)
    local row = mockState.crafts[i]
    return (row and row.reagents) and #row.reagents or 0
end
_G.GetCraftReagentInfo = function(i, j)
    local row = mockState.crafts[i]
    local mat = row and row.reagents and row.reagents[j]
    if not mat then return nil end
    return mat.name, "Interface\\Icons\\INV_Misc_QuestionMark", mat.count
end

-- Guild Roster mocks
_G.GetNumGuildMembers = function() return #mockState.guildMembers end
_G.GetGuildRosterInfo = function(i)
    local m = mockState.guildMembers[i]
    if not m then return nil end
    return m.name, m.rank or "Member", 1, 60, m.class or "Warrior", m.zone or "Orgrimmar", "", "", m.isOnline
end

-- Combat Lockdown & Profession Detection mocks
_G.InCombatLockdown = function() return mockState.inCombat == true end
_G.GetNumSkillLines = function() return #mockState.skillLines end
_G.GetSkillLineInfo = function(i)
    local row = mockState.skillLines[i]
    if not row then return nil end
    return row.name, row.isHeader, row.isExpanded, row.rank, row.numTempPoints, row.modifier, row.maxRank
end
_G.ExpandSkillHeader = function(i)
    local row = mockState.skillLines[i]
    if not row or not row.isHeader or row.isExpanded then
        return
    end
    mockState.expandCalls = mockState.expandCalls + 1
    row.isExpanded = true
    if type(row._hiddenChildren) == "table" and #row._hiddenChildren > 0 then
        for c = #row._hiddenChildren, 1, -1 do
            table.insert(mockState.skillLines, i + 1, row._hiddenChildren[c])
        end
    end
end
_G.CollapseSkillHeader = function(i)
    local row = mockState.skillLines[i]
    if not row or not row.isHeader or not row.isExpanded then
        return
    end
    mockState.collapseCalls = mockState.collapseCalls + 1
    row.isExpanded = false
    if type(row._hiddenChildren) == "table" and #row._hiddenChildren > 0 then
        local count = #row._hiddenChildren
        for _ = 1, count do
            if mockState.skillLines[i + 1] and not mockState.skillLines[i + 1].isHeader then
                table.remove(mockState.skillLines, i + 1)
            end
        end
    end
end
_G.Enum = {
    SpellBookSpellBank = {
        Player = 0,
    },
}
_G.C_SpellBook = {
    GetNumSpellBookSkillLines = function()
        return #mockState.modernSpellLines
    end,
    GetSpellBookSkillLineInfo = function(lineIdx)
        return mockState.modernSpellLines[lineIdx]
    end,
    GetSpellBookItemName = function(slot, bank)
        if bank ~= nil and bank ~= 0 then return nil end
        return mockState.modernSpellBook[slot]
    end,
    IsSpellKnown = function(spellID)
        return mockState.modernSpellKnown[spellID] == true
    end,
}
_G.C_Spell = {
    GetSpellInfo = function(query)
        return mockState.modernSpellInfo[query]
    end,
}
_G.C_Item = {
    GetItemNameByID = function(itemID)
        return mockState.modernItemNames[itemID]
    end,
    GetItemIconByID = function(itemID)
        return mockState.itemIcons[itemID]
    end,
    GetItemCount = function(itemID, includeBank)
        return mockState.itemCounts[itemID] or 0
    end,
}
_G.GetItemIcon = function(itemID)
    return mockState.itemIcons[itemID]
end
_G.GetItemCount = function(itemID, includeBank)
    return mockState.itemCounts[itemID] or 0
end
_G.C_TradeSkillUI = {
    IsTradeSkillReady = function()
        return mockState.modernTradeSkill.ready == true
    end,
    GetBaseProfessionInfo = function()
        return mockState.modernTradeSkill.baseProfession
    end,
    GetChildProfessionInfo = function()
        return mockState.modernTradeSkill.childProfession
    end,
    GetAllRecipeIDs = function()
        return mockState.modernTradeSkill.recipeIDs
    end,
    GetRecipeInfo = function(recipeID)
        return mockState.modernTradeSkill.recipes[recipeID]
    end,
    GetRecipeLink = function(recipeID)
        local r = mockState.modernTradeSkill.recipes[recipeID]
        return r and r.hyperlink or nil
    end,
    GetRecipeSchematic = function(recipeID, isRecraft)
        return mockState.modernTradeSkill.schematics[recipeID]
    end,
    GetTradeSkillListLink = function()
        return mockState.modernTradeSkill.listLink
    end,
}
_G.SetItemRef = function(link, text, button)
    mockState.setItemRefCalls[#mockState.setItemRefCalls + 1] = { link = link, text = text, button = button }
end
_G.GetProfessions = function()
    if type(mockState.professionsSlots) ~= "table" then
        return nil, nil, nil, nil, nil, nil
    end
    local s = mockState.professionsSlots
    return s[1], s[2], s[3], s[4], s[5], s[6]
end
_G.GetProfessionInfo = function(idx)
    local info = mockState.professionInfos[idx]
    if not info then return nil end
    return info.name, info.icon, info.rank, info.maxRank
end
_G.BOOKTYPE_SPELL = "spell"
_G.GetNumSpellTabs = function() return #mockState.spellTabs end
_G.GetSpellTabInfo = function(t)
    local tab = mockState.spellTabs[t]
    if not tab then return nil end
    return tab.name, tab.texture, tab.offset, tab.numSlots
end
_G.GetSpellBookItemName = function(slot, bookType)
    if bookType ~= nil and bookType ~= "spell" then return nil end
    return mockState.spellBook[slot]
end
_G.GetSpellInfo = function(query)
    local info = mockState.spellInfo[query]
    if not info then return nil end
    return info.name, info.rank or "", info.icon or "", 0, 0, 0, info.spellID
end
_G.IsPlayerSpell = function(spellID)
    return mockState.playerSpells[spellID] == true
end

_G.DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, text)
        mockState.chatMessages[#mockState.chatMessages + 1] = text
    end,
    editBox = createMockWidget("EditBox", "ChatFrame1EditBox", nil, nil),
}
_G.ChatFrame_OpenChat = function(text)
    mockState.openedChats[#mockState.openedChats + 1] = text
end
_G.ChatEdit_InsertLink = function(link)
    mockState.insertedLinks[#mockState.insertedLinks + 1] = link
    return true
end
_G.SlashCmdList = {}

-- Load addon files in exact .toc order sharing the same (ADDON_NAME, NS) pair
local function resolveBaseDir()
    local src = (debug and debug.getinfo and debug.getinfo(1, "S").source) or (arg and arg[0]) or ""
    if src:sub(1, 1) == "@" then
        src = src:sub(2)
    end
    local normalized = src:gsub("\\", "/")
    local testsDir = normalized:match("^(.*)/[^/]+$")
    if testsDir and testsDir ~= "" then
        if testsDir == "tests" then
            return "."
        end
        local parent = testsDir:match("^(.*)/tests$")
        if parent and parent ~= "" then
            return parent
        end
        return testsDir
    end
    return "."
end
local baseDir = resolveBaseDir()
local NS = {}
local function loadAddonFile(relPath)
    local chunk, err = loadfile(baseDir .. "/" .. relPath)
    if not chunk then
        error("Failed to load " .. relPath .. ": " .. tostring(err))
    end
    return chunk("zt-yellow-pages", NS)
end

loadAddonFile("Config.lua")
loadAddonFile("Crypto.lua")
loadAddonFile("RecipesCatalog.lua")
loadAddonFile("Connectors.lua")
loadAddonFile("Snapshot.lua")
loadAddonFile("Sync.lua")
loadAddonFile("Services.lua")
loadAddonFile("Tips.lua")
loadAddonFile("UI_Widgets.lua")
loadAddonFile("UI_Main.lua")
loadAddonFile("UI_Panels.lua")

local function resetAddonState()
    ZTYellowPagesDB = nil
    ZTYellowPagesCharDB = nil
    ZTYellowPagesSnapshot = nil
    NS.ResetSyncRuntime()
    mockState.playerName = "Zertier"
    mockState.playerRealm = "Forever Normal"
    mockState.normalizedRealm = "ForeverNormal"
    mockState.playerFaction = "Horde"
    mockState.inGuild = true
    mockState.channels = { ZTYellowPages = 4 }
    mockState.mapID = 1454
    mockState.posX = 0.50
    mockState.posY = 0.50
    mockState.now = 2000000
    mockState.tradeSkills = {}
    mockState.crafts = {}
    mockState.guildMembers = {}
    mockState.inCombat = false
    mockState.skillLines = {}
    mockState.expandCalls = 0
    mockState.collapseCalls = 0
    mockState.professionsSlots = nil
    mockState.professionInfos = {}
    mockState.spellTabs = {}
    mockState.spellBook = {}
    mockState.spellInfo = {}
    mockState.playerSpells = {}
    mockState.modernSpellLines = {}
    mockState.modernSpellBook = {}
    mockState.modernSpellInfo = {}
    mockState.modernSpellKnown = {}
    mockState.modernItemNames = {}
    mockState.itemIcons = {}
    mockState.itemCounts = {}
    mockState.shiftDown = false
    mockState.itemInfos = {}
    mockState.spellLinks = {}
    mockState.afterTimers = {}
    _G.Auctionator = nil
    if NS.UIState then
        NS.UIState.query = ""
        NS.UIState.searchScope = "all"
        NS.UIState.selectedProfession = nil
        NS.UIState.selectedRecipe = nil
        NS.UIState.onlineOnly = false
        NS.UIState.haveMatsOnly = false
        NS.UIState.stockOnly = false
        NS.UIState.sortMode = "online_first"
        NS.UIState.minLevel = 1
        NS.UIState.maxLevel = 60
        NS.UIState.settingsOpen = false
        NS.UIState.tipsOpen = false
        NS.UIState.stockOpen = false
        NS.UIState.stockTab = "craftable"
        NS.UIState.stockQuery = ""
        NS.UIState.stockScrollOffset = 0
        NS.UIState.tourOpen = false
        NS.UIState.tourStep = 1
        NS.UIState.myProgressOpen = false
        NS.UIState.myProgressProf = nil
        NS.UIState.myProgressMode = "missing"
        NS.UIState.myProgressQuality = nil
        NS.UIState.myProgressSource = "all"
        NS.UIState.myProgressQuery = ""
        NS.UIState.myProgressScrollOffset = 0
        NS.UIState.tipsSubTab = "mine"
        NS.UIState.activeMode = "professions"
        NS.UIState.selectedServiceCategory = nil
        NS.UIState.serviceRoleFilter = "All"
        NS.UIState.serviceQuery = ""
        NS.UIState.serviceOnlineOnly = false
        NS.UIState.serviceSortMode = "online_first"
        NS.UIState.serviceScrollOffset = 0
        NS.UIState.serviceCatScrollOffset = 0
        NS.UIState.serviceLinkerOpen = false
        NS.UIState.serviceFormCategory = "Dungeons"
        NS.UIState.serviceFormRole = "All"
        NS.UIState.tipsScrollOffset = 0
        NS.UIState.tipsAdminScrollOffset = 0
    end
    mockState.trade = {
        partner = nil,
        myGold = 0,
        targetGold = 0,
        myItems = {},
        targetItems = {},
    }
    mockState.inbox = {}
    mockState.takeInboxMoneyCalls = {}
    mockState.modernTradeSkill = {
        ready = false,
        baseProfession = nil,
        childProfession = nil,
        recipeIDs = {},
        recipes = {},
        schematics = {},
    }
    resetMockEvents()
    NS.EnsureDB()
end

-- ============================================================================
-- Test Suite
-- ============================================================================

runTest("1. Config constants, 7 exact professions, shard helpers & FNV-1a 32-bit vectors", function()
    assertEqual(NS.ADDON_NAME, "zt-yellow-pages", "ADDON_NAME")
    assertEqual(NS.DISPLAY_NAME, "ZT Yellow Pages", "DISPLAY_NAME")
    assertTrue(type(NS.VERSION) == "string" and NS.VERSION:match("^%d+%.%d+%.%d+") ~= nil, "VERSION is valid SemVer")
    local tocHandle = assert(io.open(baseDir .. "/zt-yellow-pages.toc", "r"), "zt-yellow-pages.toc readable")
    local tocContent = tocHandle:read("*a")
    tocHandle:close()
    local tocVer = tocContent:match("##%s*Version:%s*([^\r\n]+)")
    assertEqual(NS.VERSION, tocVer, "Config NS.VERSION matches zt-yellow-pages.toc Version")
    assertTrue(tocContent:find("## Title: ZT Yellow Pages", 1, true) ~= nil, "TOC Title is ZT Yellow Pages")
    assertTrue(tocContent:find("## IconTexture: Interface\\AddOns\\zt-yellow-pages\\Media\\Icon", 1, true) ~= nil, "TOC declares minimal IconTexture")
    assertEqual(NS.PREFIX, "ZTYELP", "PREFIX")
    assertEqual(NS.CUSTOM_CHANNEL_NAME, "ZTYellowPages", "CUSTOM_CHANNEL_NAME")
    assertEqual(NS.MAX_PACKET_LEN, 200, "MAX_PACKET_LEN")
    assertEqual(NS.REQUIRE_SIGNED_SPOTLIGHTS, true, "production default enforces NIST PQC signed spotlights")
    assertEqual(NS.MAX_SEND_QUEUE, 120, "MAX_SEND_QUEUE")
    assertEqual(NS.MAX_RELAY_CRAFTERS, 25, "MAX_RELAY_CRAFTERS")
    assertEqual(NS.DREQ_DEBOUNCE_WINDOW, 60, "DREQ_DEBOUNCE_WINDOW")
    assertTrue(type(NS.QUALITY_COLORS) == "table", "QUALITY_COLORS table exists")
    assertEqual(NS.QUALITY_COLORS[0], "9d9d9d", "quality 0 poor")
    assertEqual(NS.QUALITY_COLORS[1], "ffffff", "quality 1 common")
    assertEqual(NS.QUALITY_COLORS[2], "1eff00", "quality 2 uncommon")
    assertEqual(NS.QUALITY_COLORS[3], "0070dd", "quality 3 rare")
    assertEqual(NS.QUALITY_COLORS[4], "a335ee", "quality 4 epic")
    assertEqual(NS.QUALITY_COLORS[5], "ff8000", "quality 5 legendary")
    assertEqual(#NS.PROFESSIONS, 7, "7 professions")
    local expectedProfs = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring", "Cooking" }
    for i = 1, 7 do
        assertEqual(NS.PROFESSIONS[i], expectedProfs[i], "prof #" .. i)
    end

    assertEqual(NS.GetServerType("ForeverNormal"), "normal", "mapped normal")
    assertEqual(NS.GetServerType("ForeverPvP"), "pvp", "mapped pvp")
    assertEqual(NS.GetServerType("ForeverRP"), "rp", "mapped rp")
    assertEqual(NS.GetServerType("ForeverHardcore"), "hardcore", "mapped hardcore")
    -- Heuristics for unmapped realms
    assertEqual(NS.GetServerType("My Custom PvP"), "pvp", "heuristic pvp")
    assertEqual(NS.GetServerType("Bloodsail RP"), "rp", "heuristic rp")
    assertEqual(NS.GetServerType("Defias Hardcore"), "hardcore", "heuristic hardcore")
    assertEqual(NS.GetServerType("Classic Realm"), "normal", "heuristic normal")

    assertEqual(NS.GetShardKey("ForeverNormal", "Horde"), "normal:horde", "shard normal:horde")
    assertEqual(NS.GetShardKey("ForeverPvP", "Alliance"), "pvp:alliance", "shard pvp:alliance")
    assertEqual(NS.FormatShardLabel("normal:horde"), "Normal - Horde", "format normal:horde")
    assertEqual(NS.FormatShardLabel("pvp:alliance"), "PvP - Alliance", "format pvp:alliance")
    assertEqual(NS.FormatShardLabel("rp:horde"), "RP - Horde", "format rp:horde")
    assertEqual(NS.FormatShardLabel("hardcore:alliance"), "Hardcore - Alliance", "format hardcore:alliance")

    -- Official 32-bit FNV-1a standard test vectors
    assertEqual(NS.HashString(""), "811c9dc5", "FNV-1a empty string")
    assertEqual(NS.HashString("a"), "e40c292c", "FNV-1a 'a'")
    assertEqual(NS.HashString("foobar"), "bf9cf968", "FNV-1a 'foobar'")
end)

runTest("2. All 8 ServerType x Faction shards: strict cross-shard admin isolation & read-only metatables", function()
    local expectedShardAdmins = {
        ["normal:alliance"]   = "adminnormala-forevernormal",
        ["normal:horde"]      = "zertier-forevernormal",
        ["pvp:alliance"]      = "adminpvpa-foreverpvp",
        ["pvp:horde"]         = "adminpvph-foreverpvp",
        ["rp:alliance"]       = "adminrpa-foreverrp",
        ["rp:horde"]          = "adminrph-foreverrp",
        ["hardcore:alliance"] = "adminhca-foreverhardcore",
        ["hardcore:horde"]    = "adminhch-foreverhardcore",
    }

    local shardCount = 0
    for shardKey, adminName in pairs(expectedShardAdmins) do
        shardCount = shardCount + 1
        assertTrue(NS.IsAdmin(adminName, shardKey), adminName .. " is admin on " .. shardKey)
        -- Verify this admin is NOT an admin on any of the other 7 shards
        for otherShard in pairs(expectedShardAdmins) do
            if otherShard ~= shardKey then
                assertEqual(NS.IsAdmin(adminName, otherShard), false,
                    adminName .. " must NOT be admin on " .. otherShard)
            end
        end

        -- Read-only inner proxy metatable verification
        local innerProxy = NS.ADMINS_BY_SHARD[shardKey]
        assertTrue(type(innerProxy) == "table", "inner proxy table exists for " .. shardKey)
        assertEqual(getmetatable(innerProxy), false, "inner metatable protected for " .. shardKey)
        innerProxy["hacker-forevernormal"] = true
        assertEqual(innerProxy["hacker-forevernormal"], nil, "inner write ignored")
        rawset(innerProxy, "rawsethacker-forevernormal", true)
        assertEqual(NS.IsAdmin("rawsethacker-forevernormal", shardKey), false, "IsAdmin immune to inner rawset")
        rawset(innerProxy, "rawsethacker-forevernormal", nil)
    end
    assertEqual(shardCount, 8, "all 8 shards tested")

    -- Outer table metatable verification & global isolation
    assertEqual(getmetatable(NS.ADMINS_BY_SHARD), false, "outer metatable protected")
    assertEqual(pcall(setmetatable, NS.ADMINS_BY_SHARD, {}), false, "outer setmetatable blocked")
    NS.ADMINS_BY_SHARD["fake:shard"] = { ["hacker-x"] = true }
    assertEqual(NS.ADMINS_BY_SHARD["fake:shard"], nil, "outer write ignored")
    assertEqual(_G.ADMINS_BY_SHARD, nil, "not exposed in _G")
    assertEqual(_G.RAW_ADMINS_BY_SHARD, nil, "raw table not exposed in _G")
end)

runTest("3. Snapshot.lua: checksum determinism, BuildShardSnapshotPayload, validation & live-state preservation", function()
    resetAddonState()
    local shard = NS.GetActiveShard("normal:horde")

    -- Seed shard with recipes, crafter, and structured spotlights
    NS.LinkRecipe("Lionheart Helm", "Blacksmithing", "Arcanite Bar x12, Thorium Bar x80")
    NS.SetMainSpotlight(1, { player = "Zertier-ForeverNormal", profession = "Blacksmithing", topRecipes = "Lionheart Helm", note = "Free crafts" })
    NS.SetProfessionSpotlight("Blacksmithing", { player = "Zertier-ForeverNormal", note = "Master Armorsmith" })
    NS.SetNewRecipesSpotlight({ { name = "Lionheart Helm", profession = "Blacksmithing", addedAt = mockState.now } })
    shard.spotVersion = 3

    -- Non-admin blocked from building snapshot
    mockState.playerName = "RandomGuy"
    local deniedSnap, deniedErr = NS.BuildShardSnapshotPayload()
    assertEqual(deniedSnap, nil, "non-admin cannot build snapshot")
    assertTrue(type(deniedErr) == "string", "error returned for non-admin")

    -- Wrong-shard admin blocked from building snapshot for normal:horde
    mockState.playerName = "AdminPvPH"
    mockState.normalizedRealm = "ForeverPvP"
    local crossSnap = NS.BuildShardSnapshotPayload(1, "normal:horde")
    assertEqual(crossSnap, nil, "pvp:horde admin cannot build normal:horde snapshot")

    -- Valid shard admin builds signed snapshot
    mockState.playerName = "Zertier"
    mockState.normalizedRealm = "ForeverNormal"
    mockState.playerFaction = "Horde"
    local exported = NS.BuildShardSnapshotPayload(5)
    assertTrue(type(exported) == "table", "admin exported snapshot")
    assertEqual(exported.shard, "normal:horde", "exported shard")
    assertEqual(exported.version, 5, "exported version")
    assertEqual(exported.checksum, NS.ComputeSnapshotChecksum(exported), "checksum matches")
    assertEqual(ZTYellowPagesDB.exportedSnapshots["normal:horde"], exported, "stored in exportedSnapshots")

    -- Import into a fresh client DB that ALREADY has a fresher live online crafter
    ZTYellowPagesDB = nil
    ZTYellowPagesCharDB = nil
    NS.EnsureDB()
    local freshShard = NS.GetActiveShard("normal:horde")
    freshShard.crafters["zertier-forevernormal"] = {
        source = "addon",
        profession = "Blacksmithing",
        zoneID = 1456, -- Thunder Bluff (fresher!)
        x = 0.33,
        y = 0.44,
        lastSeen = mockState.now + 500,
        online = true,
        recipes = {},
    }

    -- 1. Reject wrong shard
    local wrongShardSnap = {}
    for k, v in pairs(exported) do wrongShardSnap[k] = v end
    wrongShardSnap.shard = "pvp:horde"
    local ok1, r1 = NS.ImportSignedSnapshot(wrongShardSnap, "normal:horde")
    assertEqual(ok1, false, "wrong shard rejected")
    assertEqual(r1, "shard_mismatch", "reason shard_mismatch")

    -- 2. Reject spoofed admin
    local spoofSnap = {}
    for k, v in pairs(exported) do spoofSnap[k] = v end
    spoofSnap.admin = "hacker-forevernormal"
    spoofSnap.checksum = NS.ComputeSnapshotChecksum(spoofSnap)
    local ok2, r2 = NS.ImportSignedSnapshot(spoofSnap, "normal:horde")
    assertEqual(ok2, false, "spoofed admin rejected")
    assertEqual(r2, "unauthorized_admin", "reason unauthorized_admin")

    -- 3. Reject tampered checksum
    local tamperedSnap = {}
    for k, v in pairs(exported) do tamperedSnap[k] = v end
    tamperedSnap.spotVersion = 999
    local ok3, r3 = NS.ImportSignedSnapshot(tamperedSnap, "normal:horde")
    assertEqual(ok3, false, "tampered checksum rejected")
    assertEqual(r3, "checksum_mismatch", "reason checksum_mismatch")

    -- 4. Valid import succeeds AND preserves fresher live online state
    local ok4, stats = NS.ImportSignedSnapshot(exported, "normal:horde")
    assertEqual(ok4, true, "valid snapshot imported")
    assertEqual(stats.version, 5, "imported version 5")
    assertEqual(stats.spotlightsUpdated, true, "spotlights updated")
    assertTrue(freshShard.recipes["Lionheart Helm"] ~= nil, "recipe merged")
    assertEqual(#freshShard.recipes["Lionheart Helm"].reagents, 2, "reagents preserved in snapshot")
    assertEqual(freshShard.crafters["zertier-forevernormal"].online, true, "fresher online=true preserved")
    assertEqual(freshShard.crafters["zertier-forevernormal"].zoneID, 1456, "fresher zoneID preserved")
    assertTrue(freshShard.crafters["zertier-forevernormal"].recipes["Lionheart Helm"] == true, "recipe merged into live crafter")

    -- 5. Reject stale version replay (version 5 again, and version 4)
    local ok5, r5 = NS.ImportSignedSnapshot(exported, "normal:horde")
    assertEqual(ok5, false, "duplicate version rejected")
    assertEqual(r5, "stale_version", "reason stale_version")
end)

runTest("4. Reagent-aware TRADE_SKILL_SHOW + CRAFT_SHOW scanning, <=200B rate-limited queue & zero-spam hash dedupe", function()
    resetAddonState()

    mockState.tradeSkillLine = "Blacksmithing"
    mockState.tradeSkills = {
        { name = "Helms", skillType = "header" },
        {
            name = "Lionheart Helm",
            skillType = "optimal",
            recipeLink = "|cffffd000|Henchant:20001|h[Lionheart Helm]|h|r",
            reagents = {
                { name = "Thorium Bar", count = 80 },
                { name = "Arcanite Bar", count = 12 },
                { name = "Wicked Claw", count = 40 },
                { name = "Blue Sapphire", count = 10 },
                { name = "Azerothian Diamond", count = 4 },
            },
        },
        {
            name = "Titanic Leggings",
            skillType = "medium",
            reagents = {
                { name = "Arcanite Bar", count = 12 },
                { name = "Enchanted Thorium Bar", count = 20 },
                { name = "Essence of Earth", count = 10 },
            },
        },
    }

    NS.SyncFrame:FireEvent("TRADE_SKILL_SHOW")
    assertTrue(NS.GetSendQueueLength() > 0, "packets queued (rate-limited, not blasted synchronously)")
    assertEqual(#mockState.sentMessages, 0, "nothing sent before queue drains")

    local flushed = NS.FlushSendQueue()
    assertTrue(flushed > 0, "queue flushed")
    for i = 1, #mockState.sentMessages do
        local p = mockState.sentMessages[i].payload
        assertTrue(#p <= 200, "packet strictly <= 200 bytes: len=" .. #p .. " -> " .. p)
    end

    local shard = NS.GetActiveShard()
    assertTrue(shard.recipes["Lionheart Helm"] ~= nil, "Lionheart Helm stored")
    assertEqual(#shard.recipes["Lionheart Helm"].reagents, 5, "all 5 reagents captured")
    assertEqual(shard.recipes["Helms"], nil, "header skipped")

    -- Re-open Blacksmithing with zero changes -> ZERO spam packets queued!
    resetMockEvents()
    local q2 = NS.ScanTradeSkill()
    assertEqual(q2, 0, "reopen with identical catalog queues 0 packets")
    assertEqual(NS.GetSendQueueLength(), 0, "send queue stays empty on unchanged reopen")

    -- Now open Enchanting (CRAFT_SHOW) with reagents
    mockState.craftLine = "Enchanting"
    mockState.crafts = {
        { name = "Weapon Enchants", subSpell = "header", craftType = "header" },
        {
            name = "Enchant Weapon - Crusader",
            subSpell = "",
            craftType = "optimal",
            itemLink = "|cffffd000|Henchant:20034|h[Enchant Weapon - Crusader]|h|r",
            reagents = {
                { name = "Large Brilliant Shard", count = 4 },
                { name = "Righteous Orb", count = 2 },
            },
        },
    }
    NS.SyncFrame:FireEvent("CRAFT_SHOW")
    assertTrue(NS.GetSendQueueLength() > 0, "Enchanting delta queued")
    NS.FlushSendQueue()
    for i = 1, #mockState.sentMessages do
        assertTrue(#mockState.sentMessages[i].payload <= 200, "Enchanting packet <= 200B")
    end
    assertTrue(shard.recipes["Enchant Weapon - Crusader"] ~= nil, "Crusader captured")
    assertEqual(shard.recipes["Enchant Weapon - Crusader"].profession, "Enchanting", "Enchanting profession")
    assertEqual(#shard.recipes["Enchant Weapon - Crusader"].reagents, 2, "Crusader reagents captured")
end)

runTest("5. Manual & Shift-click recipe linking (NS.LinkRecipe, UnlinkRecipe, /profdir link, ChatEdit_InsertLink hook)", function()
    resetAddonState()

    -- Test ParseReagentsText variants
    local mats1 = NS.ParseReagentsText("Arcanite Bar x12, Thorium Bar x80")
    assertEqual(#mats1, 2, "parsed 2 mats (Name xCount)")
    assertEqual(mats1[1].name, "Arcanite Bar", "mat1 name")
    assertEqual(mats1[1].count, 12, "mat1 count")
    assertEqual(mats1[2].name, "Thorium Bar", "mat2 name")
    assertEqual(mats1[2].count, 80, "mat2 count")

    local mats2 = NS.ParseReagentsText("2x Righteous Orb, 4 Large Brilliant Shard")
    assertEqual(#mats2, 2, "parsed 2 mats (Countx Name & Count Name)")
    assertEqual(mats2[1].name, "Righteous Orb", "orb name")
    assertEqual(mats2[1].count, 2, "orb count")
    assertEqual(mats2[2].name, "Large Brilliant Shard", "shard name")
    assertEqual(mats2[2].count, 4, "shard count")

    -- Link via WoW hyperlink + materials
    local prevRev = ZTYellowPagesCharDB.catalogRev
    local linkStr = "|cffa335ee|Hitem:13510:0:0:0|h[Flask of the Titans]|h|r"
    local ok, entry = NS.LinkRecipe(linkStr, "Alchemy", "Gromsblood x30, Stonescale Oil x10, Black Lotus x1")
    assertEqual(ok, true, "LinkRecipe succeeded")
    assertEqual(entry.name, "Flask of the Titans", "extracted hyperlink name")
    assertEqual(entry.profession, "Alchemy", "profession normalized")
    assertEqual(#entry.reagents, 3, "3 reagents parsed")
    assertTrue(ZTYellowPagesCharDB.catalogRev > prevRev, "catalogRev bumped")
    assertTrue(ZTYellowPagesCharDB.linkedRecipes["Flask of the Titans"] ~= nil, "persisted in ZTYellowPagesCharDB.linkedRecipes")

    -- Flush and verify delta packets <= 200B
    NS.FlushSendQueue()
    local sawRec, sawMat = false, false
    for i = 1, #mockState.sentMessages do
        local p = mockState.sentMessages[i].payload
        assertTrue(#p <= 200, "delta packet <= 200B")
        if p:find("^REC:Alchemy%^Flask of the Titans") then sawRec = true end
        if p:find("^MAT:Flask of the Titans%^") then sawMat = true end
    end
    assertTrue(sawRec, "queued compact REC delta")
    assertTrue(sawMat, "queued compact MAT delta")

    -- Slash command /profdir link <link> mats: ...
    local okSlash = NS.HandleSlashCommand("link |cffffd000|Henchant:20034|h[Enchant Weapon - Crusader]|h|r mats: 2x Righteous Orb, 4 Large Brilliant Shard")
    assertEqual(okSlash, true, "/profdir link succeeded")
    local shard = NS.GetActiveShard()
    assertTrue(shard.recipes["Enchant Weapon - Crusader"] ~= nil, "slash linked Crusader")
    assertEqual(shard.recipes["Enchant Weapon - Crusader"].profession, "Enchanting", "enchant link auto-detected Enchanting")

    -- Shift-click ChatEdit_InsertLink hook (taint-free hooksecurefunc) when linker input is focused
    local frame = NS.BuildUI(true)
    frame:Show()
    NS.ToggleLinkerPanel(true)
    frame.linkerRecipeBox:SetFocus()
    ChatEdit_InsertLink("|cffa335ee|Hitem:12640:0:0:0|h[Lionheart Helm]|h|r")
    assertEqual(frame.linkerRecipeBox:GetText(), "|cffa335ee|Hitem:12640:0:0:0|h[Lionheart Helm]|h|r", "Shift-click inserted link into focused box")

    -- Unfocused does not overwrite linkerRecipeBox
    frame.linkerRecipeBox:ClearFocus()
    frame.linkerRecipeBox:SetText("KeepMe")
    ChatEdit_InsertLink("|cffa335ee|Hitem:12640:0:0:0|h[Lionheart Helm]|h|r")
    assertEqual(frame.linkerRecipeBox:GetText(), "KeepMe", "unfocused Shift-click does not overwrite linker box")
    assertTrue(#mockState.insertedLinks >= 1, "unfocused Shift-click passes through to chat")

    -- UnlinkRecipe removes from ZTYellowPagesCharDB.linkedRecipes & crafters[me]
    local unOk = NS.UnlinkRecipe("flask of the titans")
    assertEqual(unOk, true, "case-insensitive UnlinkRecipe succeeded")
    assertEqual(ZTYellowPagesCharDB.linkedRecipes["Flask of the Titans"], nil, "removed from linkedRecipes")
    assertEqual(shard.crafters["zertier-forevernormal"].recipes["Flask of the Titans"], nil, "removed from local crafter")
end)

runTest("6. Dynamic login refresh, HB hash-mismatch -> targeted WHISPER NEED -> REC/MAT sync, BYE & GUILD_ROSTER_UPDATE", function()
    resetAddonState()

    -- Pre-populate ZTYellowPagesCharDB (simulating returning character on login)
    ZTYellowPagesCharDB.linkedRecipes["Lionheart Helm"] = {
        name = "Lionheart Helm",
        profession = "Blacksmithing",
        reagents = { { name = "Arcanite Bar", count = 12 } },
        addedAt = mockState.now - 100,
    }
    ZTYellowPagesCharDB.catalogRev = 2

    -- Fire PLAYER_ENTERING_WORLD: should hydrate ZTYellowPagesCharDB immediately & send HB:<hash> + REQ:<spotVer>
    NS.SyncFrame:FireEvent("PLAYER_ENTERING_WORLD")
    local shard = NS.GetActiveShard()
    assertTrue(shard.crafters["zertier-forevernormal"].recipes["Lionheart Helm"] == true, "hydrated ZTYellowPagesCharDB on login")
    assertTrue(ZTYellowPagesCharDB.catalogHash ~= "", "computed catalogHash on login")

    NS.FlushSendQueue()
    local sawHB, sawReq = false, false
    local expectedHB = "HB:1454:0.5000:0.5000:" .. ZTYellowPagesCharDB.catalogHash .. ":2:" .. tostring(NS.VERSION)
    for i = 1, #mockState.sentMessages do
        local p = mockState.sentMessages[i].payload
        if p == expectedHB then sawHB = true end
        if p == "REQ:0" then sawReq = true end
    end
    assertTrue(sawHB, "sent compact HB with catalogHash and rev")
    assertTrue(sawReq, "sent REQ:<spotVersion>")

    -- Incoming HB from peer Kael with a new hash -> triggers targeted WHISPER NEED:kael-forevernormal
    resetMockEvents()
    NS.HandleAddonMessage("ZTYELP", "HB:1454:0.5200:0.5100:abcdef12:1", "GUILD", "Kael-ForeverNormal")
    NS.FlushSendQueue()
    assertEqual(#mockState.sentMessages, 1, "exactly 1 targeted NEED whisper sent")
    assertEqual(mockState.sentMessages[1].chatType, "WHISPER", "NEED uses WHISPER")
    assertEqual(mockState.sentMessages[1].target, "Kael-ForeverNormal", "NEED targets peer")
    assertEqual(mockState.sentMessages[1].payload, "NEED:kael-forevernormal", "NEED payload")

    -- Duplicate HB with same hash does NOT re-send NEED
    resetMockEvents()
    NS.HandleAddonMessage("ZTYELP", "HB:1454:0.5200:0.5100:abcdef12:1", "GUILD", "Kael-ForeverNormal")
    NS.FlushSendQueue()
    assertEqual(#mockState.sentMessages, 0, "no duplicate NEED spam for same hash")

    -- Peer receives NEED:<me> -> whispers back compact REC: and MAT: chunks
    resetMockEvents()
    NS.HandleAddonMessage("ZTYELP", "NEED:zertier-forevernormal", "WHISPER", "Kael-ForeverNormal")
    NS.FlushSendQueue()
    local whisperedRec, whisperedMat = false, false
    for i = 1, #mockState.sentMessages do
        local m = mockState.sentMessages[i]
        assertEqual(m.chatType, "WHISPER", "catalog response is targeted WHISPER")
        assertEqual(m.target, "Kael-ForeverNormal", "targeted to requester")
        assertTrue(#m.payload <= 200, "whisper chunk <= 200B")
        if m.payload:find("^REC:Blacksmithing%^Lionheart Helm") then whisperedRec = true end
        if m.payload:find("^MAT:Lionheart Helm%^Arcanite Bar%*12") then whisperedMat = true end
    end
    assertTrue(whisperedRec, "whispered REC chunk")
    assertTrue(whisperedMat, "whispered MAT chunk")

    -- Peer sends REC + MAT to us
    NS.HandleAddonMessage("ZTYELP", "REC:Alchemy^Flask of Supreme Power", "WHISPER", "Kael-ForeverNormal")
    NS.HandleAddonMessage("ZTYELP", "MAT:Flask of Supreme Power^Dreamfoil*30~Black Lotus*1", "WHISPER", "Kael-ForeverNormal")
    assertTrue(shard.crafters["kael-forevernormal"].recipes["Flask of Supreme Power"] == true, "peer recipe synced")
    assertEqual(#shard.recipes["Flask of Supreme Power"].reagents, 2, "peer reagents synced")
    assertEqual(NS.GetCrafterStatus(shard.crafters["kael-forevernormal"]), "online", "Kael currently online")

    -- Peer logs out (BYE:) -> immediately marked offline!
    NS.HandleAddonMessage("ZTYELP", "BYE:", "GUILD", "Kael-ForeverNormal")
    assertEqual(shard.crafters["kael-forevernormal"].online, false, "BYE marks offline immediately")
    assertEqual(NS.GetCrafterStatus(shard.crafters["kael-forevernormal"]), "offline", "status is offline after BYE")

    -- GUILD_ROSTER_UPDATE reconciles live online/offline status
    mockState.guildMembers = {
        { name = "Kael-ForeverNormal", zone = "Orgrimmar", isOnline = true },
    }
    NS.SyncFrame:FireEvent("GUILD_ROSTER_UPDATE")
    assertEqual(NS.GetCrafterStatus(shard.crafters["kael-forevernormal"]), "online", "guild roster marks Kael online")
    mockState.guildMembers = {
        { name = "Kael-ForeverNormal", zone = "Orgrimmar", isOnline = false },
    }
    NS.SyncFrame:FireEvent("GUILD_ROSTER_UPDATE")
    assertEqual(NS.GetCrafterStatus(shard.crafters["kael-forevernormal"]), "offline", "guild roster marks Kael offline")

    -- Local PLAYER_LOGOUT transmits BYE: immediately
    resetMockEvents()
    NS.SyncFrame:FireEvent("PLAYER_LOGOUT")
    local sawBye = false
    for i = 1, #mockState.sentMessages do
        if mockState.sentMessages[i].payload == "BYE:" then sawBye = true end
    end
    assertTrue(sawBye, "PLAYER_LOGOUT transmitted BYE:")
end)

runTest("7. Structured Spotlights (Main #1-#3, Per-Prof, New Recipes), chunked SPOTC <=200B, anti-spoof/replay & expiry", function()
    resetAddonState()
    -- Temporarily allow legacy unsigned admin SPOT:/SPOTC: inside this legacy test; restored at end
    NS.REQUIRE_SIGNED_SPOTLIGHTS = false

    -- Admin configures all 3 spotlight categories (long enough to trigger multi-packet SPOTC chunking!)
    assertTrue(NS.SetMainSpotlight(1, {
        player = "Forgeking-ForeverNormal",
        profession = "Blacksmithing",
        topRecipes = "Lionheart Helm, Titanic Leggings, Annihilator",
        note = "24/7 Orgrimmar Anvil",
        expires = mockState.now + 7200,
    }))
    assertTrue(NS.SetMainSpotlight(2, {
        player = "Potmaster-ForeverNormal",
        profession = "Alchemy",
        topRecipes = "Flask of the Titans, Flask of Supreme Power",
        note = "Free with your mats",
        expires = 0,
    }))
    assertTrue(NS.SetMainSpotlight(3, {
        player = "Glowhands-ForeverNormal",
        profession = "Enchanting",
        topRecipes = "Enchant Weapon - Crusader, +4 Stats Chest",
        note = "Instant whispers",
        expires = mockState.now + 3600,
    }))
    assertTrue(NS.SetProfessionSpotlight("Blacksmithing", {
        player = "Forgeking-ForeverNormal",
        note = "Top Armorsmith",
        expires = 0,
    }))
    assertTrue(NS.SetProfessionSpotlight("Alchemy", {
        player = "Potmaster-ForeverNormal",
        note = "All Raid Flasks",
        expires = mockState.now + 60, -- expires soon
    }))
    assertTrue(NS.SetNewRecipesSpotlight({
        { name = "Lionheart Helm", profession = "Blacksmithing", addedAt = mockState.now },
        { name = "Flask of the Titans", profession = "Alchemy", addedAt = mockState.now },
    }))

    resetMockEvents()
    local okB, ver, pktCount = NS.BroadcastAllSpotlights()
    assertEqual(okB, true, "BroadcastAllSpotlights succeeded")
    assertEqual(ver, 1, "spotVersion bumped to 1")
    assertTrue(pktCount >= 2, "large structured payload chunked into SPOTC packets (got " .. tostring(pktCount) .. ")")
    NS.FlushSendQueue()

    -- Collect GUILD packets to replay on a fresh peer client
    local wirePackets = {}
    for i = 1, #mockState.sentMessages do
        local m = mockState.sentMessages[i]
        assertTrue(#m.payload <= 200, "spotlight packet <= 200B: " .. #m.payload)
        if m.chatType == "GUILD" then
            wirePackets[#wirePackets + 1] = m.payload
        end
    end
    assertEqual(#wirePackets, pktCount, "all spotlight packets emitted to GUILD")

    -- Fresh non-admin peer on normal:horde
    ZTYellowPagesDB = nil
    NS.ResetSyncRuntime()
    mockState.playerName = "RegularPeer"
    NS.EnsureDB()

    -- 1. Spoofed non-admin sender MUST be rejected
    local spoofOk = NS.HandleAddonMessage("ZTYELP", "SPOT:99|M1~Hacker-ForeverNormal~Alchemy~Flask~Fake~0", "GUILD", "Hacker-ForeverNormal")
    assertEqual(spoofOk, false, "non-admin SPOT rejected")

    -- 2. Cross-shard admin (pvp:horde admin trying to alter normal:horde) MUST be rejected
    local crossOk = NS.HandleAddonMessage("ZTYELP", "SPOT:99|M1~Hacker-ForeverNormal~Alchemy~Flask~CrossShard~0", "GUILD", "AdminPvPH-ForeverPvP")
    assertEqual(crossOk, false, "cross-shard admin SPOT rejected")

    -- 3. Legitimate normal:horde admin chunked packets reassemble cleanly
    for i = 1, #wirePackets do
        local rOk = NS.HandleAddonMessage("ZTYELP", wirePackets[i], "GUILD", "Zertier-ForeverNormal")
        assertEqual(rOk, true, "accepted SPOTC chunk #" .. i)
    end
    local peerShard = NS.GetActiveShard()
    assertEqual(peerShard.spotVersion, 1, "peer updated to spotVersion 1")
    local mains = NS.GetActiveMainSpotlights()
    assertEqual(mains[1].player, "Forgeking-ForeverNormal", "Main #1 synced")
    assertEqual(mains[2].player, "Potmaster-ForeverNormal", "Main #2 synced")
    assertEqual(mains[3].player, "Glowhands-ForeverNormal", "Main #3 synced")
    assertEqual(NS.GetActiveProfessionSpotlight("Blacksmithing").player, "Forgeking-ForeverNormal", "BS prof spotlight synced")
    assertEqual(NS.GetActiveProfessionSpotlight("Alchemy").player, "Potmaster-ForeverNormal", "Alchemy prof spotlight synced")
    local newRecs = NS.GetNewRecipesSpotlight(5)
    assertEqual(#newRecs, 2, "2 curated new recipes synced")
    assertEqual(newRecs[1].curated, true, "curated flag true")

    -- 4. Replay of stale version 1 rejected
    local replayOk = NS.HandleAddonMessage("ZTYELP", "SPOT:1|M1~Other-ForeverNormal~Alchemy~X~Y~0", "GUILD", "Zertier-ForeverNormal")
    assertEqual(replayOk, false, "stale version replay rejected")

    -- 5. Expiry pruning removes expired Alchemy spotlight after 120s while keeping permanent Blacksmithing
    mockState.now = mockState.now + 120
    local pruned = NS.PruneExpiredSpotlights()
    assertEqual(pruned, 1, "1 expired spotlight pruned")
    assertEqual(NS.GetActiveProfessionSpotlight("Alchemy"), nil, "expired Alchemy spotlight removed")
    assertTrue(NS.GetActiveProfessionSpotlight("Blacksmithing") ~= nil, "permanent BS spotlight retained")

    -- 6. Automatic fallback for New Recipes Spotlight when admin list is empty
    peerShard.spotlights.newRecipes = {}
    peerShard.recipes["Older Recipe"] = { name = "Older Recipe", profession = "Cooking", addedAt = 100 }
    peerShard.recipes["Newest Recipe"] = { name = "Newest Recipe", profession = "Engineering", addedAt = 999 }
    local fallback = NS.GetNewRecipesSpotlight(2)
    assertEqual(fallback[1].name, "Newest Recipe", "fallback sorts newest first")
    assertEqual(fallback[1].curated, false, "fallback curated=false")
    -- Restore strict production PQC default
    NS.REQUIRE_SIGNED_SPOTLIGHTS = true
end)

runTest("8. Wireframe 3-Column UI: Unified Search (Recipe/Material/Player), 7-Prof Sidebar, Offline Graying & Admin Gating", function()
    resetAddonState()
    local shard = NS.GetActiveShard()

    -- Populate recipes with reagents
    shard.recipes["Lionheart Helm"] = {
        name = "Lionheart Helm",
        profession = "Blacksmithing",
        reagents = {
            { name = "Arcanite Bar", count = 12 },
            { name = "Thorium Bar", count = 80 },
        },
        addedAt = mockState.now - 10,
    }
    shard.recipes["Flask of the Titans"] = {
        name = "Flask of the Titans",
        profession = "Alchemy",
        reagents = {
            { name = "Gromsblood", count = 30 },
            { name = "Black Lotus", count = 1 },
        },
        addedAt = mockState.now - 5,
    }
    shard.recipes["Enchant Weapon - Crusader"] = {
        name = "Enchant Weapon - Crusader",
        profession = "Enchanting",
        reagents = {
            { name = "Righteous Orb", count = 2 },
            { name = "Large Brilliant Shard", count = 4 },
        },
        addedAt = mockState.now - 2,
    }

    -- Populate online, trade, and offline crafters
    shard.crafters["forgeking-forevernormal"] = {
        source = "addon",
        profession = "Blacksmithing",
        zoneID = 1454,
        x = 0.51,
        y = 0.50,
        lastSeen = mockState.now,
        online = true,
        recipes = { ["Lionheart Helm"] = true },
    }
    shard.crafters["oldsmith-forevernormal"] = {
        source = "addon",
        profession = "Blacksmithing",
        zoneID = 1456,
        x = 0.20,
        y = 0.20,
        lastSeen = mockState.now - 9000,
        online = false,
        recipes = { ["Lionheart Helm"] = true },
    }
    shard.crafters["tradesmith-forevernormal"] = {
        source = "trade",
        profession = "Blacksmithing",
        tradeSeen = mockState.now - 60,
        recipes = { ["Lionheart Helm"] = true },
    }
    shard.crafters["kael-forevernormal"] = {
        source = "addon",
        profession = "Alchemy",
        zoneID = 1454,
        x = 0.60,
        y = 0.60,
        lastSeen = mockState.now,
        online = true,
        recipes = { ["Flask of the Titans"] = true },
    }

    -- Configure structured spotlights as admin
    NS.SetMainSpotlight(1, { player = "Forgeking-ForeverNormal", profession = "Blacksmithing", topRecipes = "Lionheart Helm" })
    NS.SetMainSpotlight(2, { player = "Kael-ForeverNormal", profession = "Alchemy", topRecipes = "Flask of the Titans" })
    NS.SetMainSpotlight(3, { player = "Oldsmith-ForeverNormal", profession = "Blacksmithing", topRecipes = "Lionheart Helm" })
    NS.SetProfessionSpotlight("Blacksmithing", { player = "Forgeking-ForeverNormal", note = "Master Smith" })
    NS.SetProfessionSpotlight("Alchemy", { player = "Kael-ForeverNormal", note = "Raid Alchemist" })

    -- Build UI as Admin first
    local adminFrame = NS.BuildUI(true)
    adminFrame:Show()
    assertEqual(adminFrame._width, 900, "frame width 900")
    assertEqual(adminFrame._height, 540, "frame height 540")
    assertTrue(adminFrame.TitleText:GetText():find("Yellow Pages", 1, true) ~= nil, "title shows Yellow Pages")
    assertEqual(adminFrame.shardBadge:IsShown(), false, "server-realm shard badge hidden in top header")
    assertTrue(adminFrame.shardBadgeText:GetText():find("Normal - Horde", 1, true) ~= nil, "shard metadata still tracks active shard")
    assertTrue(adminFrame.adminToggleBtn ~= nil, "Admin button exists for shard admin")
    assertTrue(adminFrame.adminPanel ~= nil, "Admin panel exists for shard admin")
    assertEqual(#NS.PROFESSIONS, 7, "7 profession sidebar buttons")

    -- Test 1: Search by CRAFTING MATERIAL ("Arcanite Bar") matches "Lionheart Helm" at #1 with gold highlight!
    adminFrame.searchBox:SetText("Arcanite Bar")
    local matRes = adminFrame.lastQueryResult
    assertTrue(#matRes.recipes >= 1, "material search matches Lionheart Helm (and catalog recipes)")
    assertEqual(matRes.recipes[1].name, "Lionheart Helm", "matched Lionheart Helm first by online spotlighted crafter")
    assertEqual(matRes.recipes[1].matchReasons.material, true, "matchReasons.material is true")
    assertEqual(matRes.recipes[1].matchedMaterial, "Arcanite Bar", "matchedMaterial captured")
    assertTrue(matRes.recipes[1].reagentsSummary:find("|cffffd700Arcanite Bar x12|r", 1, true) ~= nil, "matched material highlighted in gold")

    -- Verify ALL 3 crafters (online, trade, offline) appear with Online Only default OFF
    local cRows = adminFrame.lastCrafterRows
    assertEqual(#cRows, 3, "all 3 crafters shown when Online Only is OFF")
    assertEqual(cRows[1].name, "forgeking-forevernormal", "spotlighted online crafter first")
    assertEqual(cRows[1].isOnline, true, "Forgeking online")
    assertEqual(cRows[1].canWhisper, true, "Forgeking whisper enabled")
    assertTrue(cRows[1].formattedText:find("[Online]", 1, true) ~= nil, "green [Online] tag for online")
    assertTrue(cRows[1].formattedText:find("UI-RaidTargetingIcon_1", 1, true) ~= nil, "WoW gold star texture for spotlight")
    assertEqual(cRows[2].name, "tradesmith-forevernormal", "trade crafter second")
    assertEqual(cRows[2].status, "trade", "trade status")
    assertEqual(cRows[2].canWhisper, true, "trade crafter whisper enabled")
    assertEqual(cRows[3].name, "oldsmith-forevernormal", "offline crafter third")
    assertEqual(cRows[3].isOffline, true, "Oldsmith offline")
    assertEqual(cRows[3].canWhisper, false, "offline crafter whisper disabled")
    assertTrue(cRows[3].formattedText:find("|cff64748b", 1, true) ~= nil, "offline crafter grayed out")
    assertTrue(cRows[3].formattedText:find("Offline", 1, true) ~= nil, "offline label present")

    -- Toggle Online Only ON -> hides offline crafter
    adminFrame.onlineOnlyBtn:Click()
    assertEqual(NS.UIState.onlineOnly, true, "Online Only toggled ON")
    assertEqual(#adminFrame.lastCrafterRows, 2, "offline crafter hidden when Online Only ON")
    adminFrame.onlineOnlyBtn:Click() -- back to OFF

    -- Test 2: Search by PLAYER NAME ("Kael") matches Kael's craftable recipe
    adminFrame.searchBox:SetText("Kael")
    local playerRes = adminFrame.lastQueryResult
    assertEqual(#playerRes.recipes, 1, "player search matches Kael's recipe")
    assertEqual(playerRes.recipes[1].name, "Flask of the Titans", "Kael crafts Flask of the Titans")
    assertEqual(playerRes.recipes[1].matchReasons.player, true, "matchReasons.player is true")
    assertEqual(adminFrame.lastCrafterRows[1].name, "kael-forevernormal", "Kael shown in crafters list")

    -- Test 3: Search by RECIPE NAME ("Enchant Weapon - Crusader")
    adminFrame.searchBox:SetText("Enchant Weapon - Crusader")
    assertEqual(adminFrame.lastQueryResult.recipes[1].name, "Enchant Weapon - Crusader", "recipe name search")

    -- Clear search & test 7-profession sidebar + dynamic bottom-left Per-Profession Spotlight card
    adminFrame.searchBox:SetText("")
    adminFrame.professionButtons["Blacksmithing"]:Click()
    assertEqual(NS.UIState.selectedProfession, "Blacksmithing", "selected Blacksmithing")
    assertEqual(#adminFrame.lastQueryResult.recipes, 487, "filtered to all 487 WoW: Forever Blacksmithing recipes")
    assertEqual(adminFrame.lastQueryResult.recipes[1].name, "Lionheart Helm", "crafter-backed Blacksmithing recipe ranked #1")
    assertTrue(adminFrame.profSpotlightCard.playerText:GetText():find("Forgeking", 1, true) ~= nil, "BS spotlight shows Forgeking")

    adminFrame.professionButtons["Alchemy"]:Click()
    assertEqual(NS.UIState.selectedProfession, "Alchemy", "selected Alchemy")
    assertEqual(#adminFrame.lastQueryResult.recipes, 196, "filtered to all 196 WoW: Forever Alchemy recipes")
    assertEqual(adminFrame.lastQueryResult.recipes[1].name, "Flask of the Titans", "crafter-backed Alchemy recipe ranked #1")
    assertTrue(adminFrame.profSpotlightCard.playerText:GetText():find("Kael", 1, true) ~= nil, "Alchemy spotlight switches to Kael")

    adminFrame.professionButtons["Cooking"]:Click()
    assertTrue(adminFrame.profSpotlightCard.playerText:GetText():find("No spotlight set", 1, true) ~= nil, "empty profession spotlight handled")

    -- Clicking Professions header resets filter to All
    adminFrame.professionsHeaderBtn:Click()
    assertEqual(NS.UIState.selectedProfession, nil, "Professions header resets to All")
    assertEqual(#adminFrame.lastQueryResult.recipes, 2376, "all 2376 WoW: Forever catalog recipes visible")

    -- Right column: New Recipes card click selects recipe; Main Spotlights #1-#3 populated; Sync button works
    assertTrue(adminFrame.newRecipeButtons[1]:IsShown(), "New Recipes card populated")
    adminFrame.newRecipeButtons[1]:Click()
    assertEqual(NS.UIState.selectedRecipe, adminFrame.newRecipeButtons[1].recipeName, "clicking New Recipe selects it")

    assertTrue(adminFrame.mainSpotlightCards[1].playerText:GetText():find("Forgeking", 1, true) ~= nil, "Main #1 shows Forgeking")
    assertTrue(adminFrame.mainSpotlightCards[2].playerText:GetText():find("Kael", 1, true) ~= nil, "Main #2 shows Kael")
    assertTrue(adminFrame.mainSpotlightCards[3].playerText:GetText():find("Oldsmith", 1, true) ~= nil, "Main #3 shows Oldsmith")
    assertTrue(adminFrame.mainSpotlightCards[3].playerText:GetText():find("[Offline]", 1, true) ~= nil, "Main #3 shows offline indicator for Oldsmith")

    -- Clicking Main Spotlight #2 filters search to Kael
    adminFrame.mainSpotlightCards[2]:Click()
    assertEqual(adminFrame.searchBox:GetText(), "Kael", "clicking Main Spotlight #2 searches Kael")

    -- Right-column Sync button triggers manual sync
    resetMockEvents()
    adminFrame.syncBtn:Click()
    assertTrue(adminFrame.syncStatusText:GetText():find("Synced", 1, true) ~= nil, "Sync status updated")
    assertTrue(NS.GetSendQueueLength() > 0, "Sync queued HB/REQ")

    -- Non-admin UI build MUST NOT create admin button or admin panel
    mockState.playerName = "NotAnAdmin"
    local userFrame = NS.BuildUI(true)
    assertEqual(userFrame.adminToggleBtn, nil, "Admin button nil for non-admin")
    assertEqual(userFrame.adminPanel, nil, "Admin panel nil for non-admin")
    assertEqual(NS.ToggleAdminPanel(true), false, "ToggleAdminPanel blocked for non-admin")

    -- Cross-shard admin (admin on pvp:horde logging into normal:horde) MUST NOT see Admin button
    mockState.playerName = "AdminPvPH"
    mockState.normalizedRealm = "ForeverNormal"
    mockState.playerFaction = "Horde"
    local crossFrame = NS.BuildUI(true)
    assertEqual(crossFrame.adminToggleBtn, nil, "Admin button nil for cross-shard admin")
end)

runTest("9. Persistent, user-locked Trade chat parser, Offline (Trade) UI, zero relay/export & clean addon upgrade", function()
    resetAddonState()
    local shard = NS.GetActiveShard()

    -- Addon-verified crafter
    shard.crafters["verified-forevernormal"] = {
        source = "addon",
        profession = "Blacksmithing",
        zoneID = 1454,
        x = 0.5,
        y = 0.5,
        lastSeen = mockState.now,
        online = true,
        recipes = { ["Lionheart Helm"] = true },
    }

    -- Non-trade channel ignored
    assertEqual(NS.ParseTradeMessage("LFW crafting |Hitem:12640:0:0:0|h[Lionheart Helm]|h your mats", "Trader-ForeverNormal", "General"), false, "General channel ignored")

    -- Trade chat without crafting intent ignored
    assertEqual(NS.ParseTradeMessage("WTS |Hitem:12640:0:0:0|h[Lionheart Helm]|h 500g", "Seller-ForeverNormal", "Trade - City"), false, "WTS ignored")

    -- Valid trade chat crafting ad captured with localOnly = true
    assertEqual(NS.ParseTradeMessage("LFW crafting |Hitem:12640:0:0:0|h[Lionheart Helm]|h your mats free tip", "Trader-ForeverNormal", "Trade - City"), true, "Trade craft captured")
    local tRec = shard.crafters["trader-forevernormal"]
    assertEqual(tRec.source, "trade", "source is trade")
    assertEqual(tRec.localOnly, true, "trade crafter marked localOnly = true")
    assertEqual(tRec.tradeExpired, nil, "fresh trade crafter not expired")
    assertTrue(tRec.recipes["Lionheart Helm"] == true, "trade recipe recorded")

    -- Fresh trade crafter renders amber Seen in Trade and allows whisper
    local freshRows = NS.GetRecipeCrafters("Lionheart Helm", { now = mockState.now })
    local freshTradeRow = nil
    for i = 1, #freshRows do
        if freshRows[i].name == "trader-forevernormal" then freshTradeRow = freshRows[i] end
    end
    assertTrue(freshTradeRow ~= nil, "fresh trade crafter visible in recipe list")
    assertEqual(freshTradeRow.status, "trade", "fresh trade status is trade")
    assertEqual(freshTradeRow.canWhisper, true, "fresh trade crafter can be whispered")
    assertTrue(freshTradeRow.formattedText:find("Seen in Trade", 1, true) ~= nil, "fresh trade row shows Seen in Trade")

    -- Trade chat from verified addon crafter merges missing recipe WITHOUT downgrading source
    assertEqual(NS.ParseTradeMessage("Can make |Hitem:12784:0:0:0|h[Arcanite Reaper]|h your mats", "Verified-ForeverNormal", "Trade - City"), true, "verified trade merge")
    assertEqual(shard.crafters["verified-forevernormal"].source, "addon", "verified source NOT downgraded")
    assertEqual(shard.crafters["verified-forevernormal"].localOnly, nil, "verified addon crafter NOT marked localOnly")
    assertTrue(shard.crafters["verified-forevernormal"].recipes["Arcanite Reaper"] == true, "new recipe merged")

    -- Strictly locked to local user: BuildCompactCrafterPackets & BuildShardSnapshotPayload NEVER emit Trade crafters!
    local tradePkts = NS.BuildCompactCrafterPackets("trader-forevernormal", tRec)
    assertEqual(#tradePkts, 0, "BuildCompactCrafterPackets returns 0 packets for trade/localOnly crafter")
    local snapPayload = NS.BuildShardSnapshotPayload(10)
    assertTrue(type(snapPayload) == "table", "admin snapshot built")
    assertEqual(snapPayload.crafters["trader-forevernormal"], nil, "Trade/localOnly crafter NEVER exported in Snapshot")
    assertTrue(snapPayload.crafters["verified-forevernormal"] ~= nil, "verified addon crafter exported in Snapshot")

    -- After TRADE_WINDOW: Trade crafter is NEVER deleted! Marked offline + tradeExpired = true, renders muted grey Offline (Trade) and right-click does NOT whisper
    local expiredAt = mockState.now + NS.TRADE_WINDOW + 1
    local expiredCount = NS.PruneExpiredTradeCrafters(expiredAt)
    assertEqual(expiredCount, 1, "expired trade crafter transitioned to offline")
    assertTrue(shard.crafters["trader-forevernormal"] ~= nil, "PERSISTENT: expired trade crafter NEVER deleted from SavedVariables")
    assertEqual(shard.crafters["trader-forevernormal"].source, "trade", "source stays trade")
    assertEqual(shard.crafters["trader-forevernormal"].localOnly, true, "localOnly stays true")
    assertEqual(shard.crafters["trader-forevernormal"].online, false, "expired trade crafter marked online = false")
    assertEqual(shard.crafters["trader-forevernormal"].tradeExpired, true, "expired trade crafter marked tradeExpired = true")
    assertTrue(shard.crafters["trader-forevernormal"].recipes["Lionheart Helm"] == true, "recipes preserved permanently")
    assertTrue(shard.crafters["verified-forevernormal"] ~= nil, "verified addon crafter untouched")

    -- Calling PruneExpiredTradeCrafters again is idempotent (0 transitions)
    assertEqual(NS.PruneExpiredTradeCrafters(expiredAt + 60), 0, "repeat prune is idempotent")

    -- UI renders expired Trade crafter as grey Offline (Trade) with whisper disabled & right-click blocked
    local expiredRows = NS.GetRecipeCrafters("Lionheart Helm", { now = expiredAt })
    local expTradeRow = nil
    for i = 1, #expiredRows do
        if expiredRows[i].name == "trader-forevernormal" then expTradeRow = expiredRows[i] end
    end
    assertTrue(expTradeRow ~= nil, "expired trade crafter remains visible in local directory")
    assertEqual(expTradeRow.status, "offline", "expired trade crafter status is offline")
    assertEqual(expTradeRow.isOffline, true, "expired trade crafter isOffline true")
    assertEqual(expTradeRow.isTradeOffline, true, "expired trade crafter isTradeOffline true")
    assertEqual(expTradeRow.canWhisper, false, "expired trade crafter whisper disabled")
    assertEqual(expTradeRow.locationText, "Offline (Trade)", "expired trade locationText is Offline (Trade)")
    assertTrue(expTradeRow.formattedText:find("Offline (Trade)", 1, true) ~= nil, "formattedText shows Offline (Trade)")
    assertTrue(expTradeRow.formattedText:find("|cff777777", 1, true) ~= nil, "expired trade row is grayed out")

    local fTrade = NS.BuildUI(true)
    fTrade:Show()
    NS.SelectRecipe("Lionheart Helm")
    resetMockEvents()
    local targetRowWidget = nil
    for i = 1, #(fTrade.crafterRows or {}) do
        local rw = fTrade.crafterRows[i]
        if rw and rw.entryData and rw.entryData.name == "trader-forevernormal" then
            targetRowWidget = rw
            break
        end
    end
    assertTrue(targetRowWidget ~= nil, "expired trade crafter widget rendered")
    targetRowWidget:Click("RightButton")
    assertEqual(#mockState.openedChats, 0, "right-clicking Offline (Trade) crafter does NOT open whisper")

    -- Clean upgrade: if Trader later installs ZT-yellowpages and sends HB:/REC:, upgrade to source="addon", localOnly=nil, tradeExpired=nil!
    NS.HandleAddonMessage(NS.PREFIX, "HB:1454:0.5100:0.4900:deadbeef:1:0.8.0", "CHANNEL", "Trader-ForeverNormal")
    local upgraded = shard.crafters["trader-forevernormal"]
    assertEqual(upgraded.source, "addon", "upgraded from trade to addon on HB:")
    assertEqual(upgraded.localOnly, nil, "localOnly cleared on addon upgrade")
    assertEqual(upgraded.tradeExpired, nil, "tradeExpired cleared on addon upgrade")
    assertEqual(upgraded.online, true, "upgraded crafter marked online")
    local upgradedPkts = NS.BuildCompactCrafterPackets("trader-forevernormal", upgraded)
    assertTrue(#upgradedPkts >= 1, "upgraded addon crafter CAN now be relayed via CREC:")
end)

runTest("10. Search Scope Dropdown Menu (All, Recipes, Players, Crafting Materials) attached left of Search", function()
    resetAddonState()
    local shard = NS.GetActiveShard()

    shard.recipes["Lionheart Helm"] = {
        name = "Lionheart Helm",
        profession = "Blacksmithing",
        reagents = {
            { name = "Arcanite Bar", count = 12 },
            { name = "Thorium Bar", count = 80 },
        },
        addedAt = mockState.now - 10,
    }
    shard.recipes["Arcanite Reaper"] = {
        name = "Arcanite Reaper",
        profession = "Blacksmithing",
        reagents = {
            { name = "Arcanite Bar", count = 20 },
            { name = "Enchanted Leather", count = 6 },
        },
        addedAt = mockState.now - 8,
    }
    shard.recipes["Flask of the Titans"] = {
        name = "Flask of the Titans",
        profession = "Alchemy",
        reagents = {
            { name = "Black Lotus", count = 1 },
            { name = "Gromsblood", count = 30 },
        },
        addedAt = mockState.now - 5,
    }

    shard.crafters["forgeking-forevernormal"] = {
        source = "addon",
        profession = "Blacksmithing",
        zoneID = 1454,
        x = 0.50,
        y = 0.50,
        lastSeen = mockState.now,
        online = true,
        recipes = { ["Lionheart Helm"] = true, ["Arcanite Reaper"] = true },
    }
    shard.crafters["kael-forevernormal"] = {
        source = "addon",
        profession = "Alchemy",
        zoneID = 1454,
        x = 0.55,
        y = 0.55,
        lastSeen = mockState.now,
        online = true,
        recipes = { ["Flask of the Titans"] = true },
    }

    -- Verify exposed constants and default scope
    assertEqual(#NS.SEARCH_SCOPES, 4, "4 search scopes exposed")
    assertEqual(NS.SEARCH_SCOPES[1], "all", "scope 1 all")
    assertEqual(NS.SEARCH_SCOPES[2], "recipes", "scope 2 recipes")
    assertEqual(NS.SEARCH_SCOPES[3], "players", "scope 3 players")
    assertEqual(NS.SEARCH_SCOPES[4], "materials", "scope 4 materials")

    local frame = NS.BuildUI(true)
    NS.SetSearchScope("all")
    frame:Show()

    -- Verify dropdown button sits directly to the left of searchBox & has all 4 options
    assertTrue(frame.searchScopeBtn ~= nil, "searchScopeBtn exists")
    assertTrue(frame.searchScopeMenu ~= nil, "searchScopeMenu exists")
    assertEqual(frame.searchScopeMenu:IsShown(), false, "dropdown menu hidden initially")
    assertTrue(frame.searchScopeBtn:GetText():find("^All ") ~= nil, "default dropdown label starts with 'All '")
    assertTrue(frame.searchScopeBtn:GetText():find("UI-ChatIcon-ScrollDown-Up", 1, true) ~= nil, "dropdown uses WoW scroll-down texture")
    assertEqual(frame.searchScopeBtn:GetText():find("\226\150\190", 1, true), nil, "dropdown has zero broken Unicode arrow glyph")
    assertEqual(frame.searchBox._points[1][2], frame.searchScopeBtn, "searchBox anchored directly to searchScopeBtn")
    assertEqual(frame.searchScopeOptionButtons["all"]:GetText(), "All", "option 1 text")
    assertEqual(frame.searchScopeOptionButtons["recipes"]:GetText(), "Recipes", "option 2 text")
    assertEqual(frame.searchScopeOptionButtons["players"]:GetText(), "Players", "option 3 text")
    assertEqual(frame.searchScopeOptionButtons["materials"]:GetText(), "Crafting Materials", "option 4 text")

    -- Clicking dropdown toggles menu open; selecting option updates scope & closes menu
    frame.searchScopeBtn:Click()
    assertEqual(frame.searchScopeMenu:IsShown(), true, "dropdown menu opens on click")
    frame.searchScopeOptionButtons["materials"]:Click()
    assertEqual(NS.GetSearchScope(), "materials", "scope switched to materials via menu click")
    assertTrue(frame.searchScopeBtn:GetText():find("^Crafting Materials ") ~= nil, "dropdown label updated to Crafting Materials")
    assertEqual(frame.searchScopeMenu:IsShown(), false, "dropdown menu closes after selection")

    -- Test QueryDirectory(query, opts) signature AND strict filtering across all 4 scopes:
    -- 1. Term "Arcanite" appears in recipe name ("Arcanite Reaper") AND material ("Arcanite Bar" in both Lionheart Helm & Arcanite Reaper + catalog)
    local allArc = NS.QueryDirectory("Arcanite", { scope = "all" }).recipes
    assertTrue(#allArc >= 2, "Arcanite matches >= 2 under all")
    local matArc = NS.QueryDirectory("Arcanite", { scope = "materials" }).recipes
    assertTrue(#matArc >= 2, "Arcanite matches >= 2 under materials")
    local recOnlyArc = NS.QueryDirectory("Arcanite", { scope = "recipes" }).recipes
    assertTrue(#recOnlyArc >= 1, "Arcanite matches recipe names under recipes scope")
    assertEqual(recOnlyArc[1].name, "Arcanite Reaper", "Arcanite Reaper ranked #1 by online crafter under recipes scope")
    for i = 1, #recOnlyArc do
        assertTrue(recOnlyArc[i].name ~= "Lionheart Helm", "Lionheart Helm not matched under recipes scope for Arcanite")
    end
    assertEqual(#NS.QueryDirectory("Arcanite", { scope = "players" }).recipes, 0, "Arcanite matches 0 under players scope")

    -- 2. Material-only term ("Black Lotus"): matches under "all" & "materials", NOT under "recipes" or "players"
    local blAll = NS.QueryDirectory("Black Lotus", { scope = "all" }).recipes
    local blMat = NS.QueryDirectory("Black Lotus", { scope = "materials" }).recipes
    assertTrue(#blAll >= 1 and blAll[1].name == "Flask of the Titans", "Black Lotus under all ranks Flask of the Titans #1")
    assertTrue(#blMat >= 1 and blMat[1].name == "Flask of the Titans", "Black Lotus under materials ranks Flask of the Titans #1")
    assertEqual(#NS.QueryDirectory("Black Lotus", { scope = "recipes" }).recipes, 0, "Black Lotus NOT under recipes")
    assertEqual(#NS.QueryDirectory("Black Lotus", { scope = "players" }).recipes, 0, "Black Lotus NOT under players")

    -- 3. Crafter-only term ("Kael"): matches under "all" & "players", NOT under "recipes" or "materials"
    assertEqual(#NS.QueryDirectory("Kael", { scope = "all" }).recipes, 1, "Kael under all")
    assertEqual(#NS.QueryDirectory("Kael", { scope = "players" }).recipes, 1, "Kael under players")
    assertEqual(#NS.QueryDirectory("Kael", { scope = "recipes" }).recipes, 0, "Kael NOT under recipes")
    assertEqual(#NS.QueryDirectory("Kael", { scope = "materials" }).recipes, 0, "Kael NOT under materials")

    -- 4. Recipe-only term ("Lionheart"): matches under "all" & "recipes", NOT under "players" or "materials"
    assertEqual(#NS.QueryDirectory("Lionheart", { scope = "all" }).recipes, 1, "Lionheart under all")
    assertEqual(#NS.QueryDirectory("Lionheart", { scope = "recipes" }).recipes, 1, "Lionheart under recipes")
    assertEqual(#NS.QueryDirectory("Lionheart", { scope = "players" }).recipes, 0, "Lionheart NOT under players")
    assertEqual(#NS.QueryDirectory("Lionheart", { scope = "materials" }).recipes, 0, "Lionheart NOT under materials")

    -- 5. Live UI refresh respects active dropdown scope
    frame.searchBox:SetText("Kael")
    assertEqual(#frame.lastQueryResult.recipes, 0, "UI search for Kael returns 0 while scope is materials")
    NS.SetSearchScope("players")
    assertTrue(frame.searchScopeBtn:GetText():find("^Players ") ~= nil, "button updated to Players")
    assertEqual(#frame.lastQueryResult.recipes, 1, "UI search for Kael immediately returns 1 after switching to players")
    NS.SetSearchScope("all")
end)

runTest("11. Modern v0.3.1 Dark-Slate Theme, Helpers, Zero Legacy Templates/Unicode, UISpecialFrames, /pd & Minimap Button", function()
    resetAddonState()

    -- 1. Verify /ztyellowpages, /yellowpages, /ztyp, /yp plus backward-compatible /ztrd, /pd slash aliases
    assertEqual(_G.SLASH_ZTYELLOWPAGES1, "/ztyellowpages", "primary slash /ztyellowpages")
    assertEqual(_G.SLASH_ZTYELLOWPAGES2, "/yellowpages", "slash alias /yellowpages")
    assertEqual(_G.SLASH_ZTYELLOWPAGES3, "/ztyp", "short slash alias /ztyp")
    assertEqual(_G.SLASH_ZTYELLOWPAGES4, "/yp", "short slash alias /yp")
    assertEqual(_G.SLASH_ZTYELLOWPAGES5, "/ztrd", "backward-compatible slash /ztrd")
    assertEqual(_G.SLASH_ZTYELLOWPAGES6, "/pd", "backward-compatible slash /pd")
    assertTrue(type(_G.SlashCmdList["ZTYELLOWPAGES"]) == "function", "SlashCmdList.ZTYELLOWPAGES registered")

    -- 2. Verify modern styling helpers & headless fallback without SetBackdrop
    assertTrue(type(NS.ApplyBackdrop) == "function", "NS.ApplyBackdrop exposed")
    assertTrue(type(NS.CreateFlatButton) == "function", "NS.CreateFlatButton exposed")
    assertTrue(type(NS.CreateModernInput) == "function", "NS.CreateModernInput exposed")
    assertTrue(type(NS.CreateElevatedCard) == "function", "NS.CreateElevatedCard exposed")

    local noBackdropFrame = createMockWidget("Frame", nil, _G.UIParent, nil)
    noBackdropFrame.SetBackdrop = nil
    noBackdropFrame.SetBackdropColor = nil
    noBackdropFrame.SetBackdropBorderColor = nil
    NS.ApplyBackdrop(noBackdropFrame, { 0.04, 0.05, 0.09, 0.96 }, { 0.18, 0.23, 0.34, 1 })
    assertTrue(noBackdropFrame._fallbackBg ~= nil, "ApplyBackdrop creates ColorTexture fallback when SetBackdrop absent")

    local testInput = NS.CreateModernInput(_G.UIParent, 200, 24, "Search...")
    assertEqual(testInput.placeholder:IsShown(), true, "placeholder shown when empty")
    testInput:SetFocus()
    assertEqual(testInput._borderColor[1], NS.Theme.goldFocusBorder[1], "input highlights gold border on focus")
    testInput:SetText("Arcanite")
    assertEqual(testInput.placeholder:IsShown(), false, "placeholder hides when non-empty")
    testInput:ClearFocus()
    assertEqual(testInput._borderColor[1], NS.Theme.insetBorder[1], "input resets border on focus lost")

    -- 3. Build UI as Admin and walk full widget tree to verify ZERO legacy templates
    _G.UISpecialFrames = {}
    local f = NS.BuildUI(true)
    f:Show()

    assertEqual(f._template, "BackdropTemplate", "Main frame uses BackdropTemplate")
    assertEqual(f._backdrop.bgFile, "Interface\\Buttons\\WHITE8X8", "Main frame uses WHITE8X8 backdrop")
    assertEqual(f._backdrop.edgeSize, 1, "Main frame uses 1px border")
    assertTrue(f.topGoldBar ~= nil, "2px top gold accent bar created")
    assertTrue(f.closeBtn ~= nil, "Custom flat close button created")
    assertTrue(f.searchClearBtn ~= nil, "Quick search clear button created")
    assertEqual(f.searchScopeMenu._strata, "DIALOG", "Scope menu uses DIALOG strata")
    assertEqual(f.searchScopeMenu._level, 50, "Scope menu uses level 50")

    local forbiddenTemplates = {
        BasicFrameTemplateWithInset = true,
        UIPanelButtonTemplate = true,
        InputBoxTemplate = true,
    }
    local function verifyNoLegacyTemplates(node)
        if type(node) ~= "table" then return end
        if node._template and forbiddenTemplates[node._template] then
            error("Found forbidden legacy template: " .. tostring(node._template))
        end
        if type(node._children) == "table" then
            for i = 1, #node._children do
                verifyNoLegacyTemplates(node._children[i])
            end
        end
    end
    verifyNoLegacyTemplates(f)

    -- 4. Verify UISpecialFrames Escape-to-close registration (deduplicated across rebuilds)
    NS.BuildUI(true)
    local specialCount = 0
    for i = 1, #_G.UISpecialFrames do
        if _G.UISpecialFrames[i] == "ZTYellowPagesFrame" then
            specialCount = specialCount + 1
        end
    end
    assertEqual(specialCount, 1, "ZTYellowPagesFrame registered exactly once in UISpecialFrames")

    -- 5. Verify real cropped WoW profession icons on sidebar buttons
    assertEqual(NS.MainFrame.professionsHeaderBtn._iconTexture, "Interface\\Icons\\INV_Misc_Book_09", "All Professions book icon")
    for i = 1, #NS.PROFESSIONS do
        local p = NS.PROFESSIONS[i]
        local b = NS.MainFrame.professionButtons[p]
        assertEqual(b._iconTexture, NS.PROFESSION_ICONS[p], p .. " sidebar icon set")
        assertTrue(b.icon ~= nil and b.icon._texCoord ~= nil and b.icon._texCoord[1] == 0.08, p .. " icon cropped 0.08..0.92")
        assertTrue(b.accentBar ~= nil, p .. " sidebar button has gold accent bar")
    end

    -- 6. Verify ZERO non-ASCII bytes across all modular UI & core addon source files
    local function verifyPureAscii(path)
        local fh = assert(io.open(path, "rb"))
        local src = fh:read("*a")
        fh:close()
        for idx = 1, #src do
            local b = string.byte(src, idx)
            if b >= 128 then
                error(path .. " contains non-ASCII byte " .. tostring(b) .. " at offset " .. tostring(idx))
            end
        end
    end
    verifyPureAscii(baseDir .. "/UI_Widgets.lua")
    verifyPureAscii(baseDir .. "/UI_Main.lua")
    verifyPureAscii(baseDir .. "/UI_Panels.lua")
    verifyPureAscii(baseDir .. "/Config.lua")
    verifyPureAscii(baseDir .. "/Crypto.lua")
    verifyPureAscii(baseDir .. "/RecipesCatalog.lua")
    verifyPureAscii(baseDir .. "/Connectors.lua")
    verifyPureAscii(baseDir .. "/Snapshot.lua")
    verifyPureAscii(baseDir .. "/Sync.lua")
    verifyPureAscii(baseDir .. "/Services.lua")
    verifyPureAscii(baseDir .. "/Tips.lua")

    -- 7. Verify Draggable Minimap Button creation, clicks, tooltip & angle persistence
    local mmBtn = NS.BuildMinimapButton(true)
    assertTrue(mmBtn ~= nil, "ZTYellowPagesMinimapButton created when Minimap exists")
    assertEqual(mmBtn._name, "ZTYellowPagesMinimapButton", "Minimap button name")
    assertEqual(mmBtn.icon._texture[1], "Interface\\AddOns\\zt-yellow-pages\\Media\\Icon", "Minimap button uses custom minimal zt-yellow-pages icon")
    assertEqual(mmBtn.icon._points[1][4], 0, "Minimap icon X offset centered (0)")
    assertEqual(mmBtn.icon._points[1][5], 0, "Minimap icon Y offset centered (0)")
    assertEqual(mmBtn.border._texture[1], "Interface\\Minimap\\MiniMap-TrackingBorder", "Minimap button uses MiniMap-TrackingBorder")
    assertEqual(mmBtn.border._points[1][4], -2, "Minimap tracking ring X offset aligned (-2)")
    assertEqual(mmBtn.border._points[1][5], 2, "Minimap tracking ring Y offset aligned (2)")

    -- Left-click toggles UI
    NS.MainFrame:Hide()
    mmBtn:Click("LeftButton")
    assertEqual(NS.MainFrame:IsShown(), true, "Minimap Left-Click opens ZTYellowPagesFrame")
    mmBtn:Click("LeftButton")
    assertEqual(NS.MainFrame:IsShown(), false, "Minimap Left-Click hides ZTYellowPagesFrame")

    -- Right-click triggers manual sync
    resetMockEvents()
    NS.ClearSendQueue()
    mmBtn:Click("RightButton")
    assertTrue(NS.GetSendQueueLength() > 0, "Minimap Right-Click triggers manual sync")

    -- Angle positioning & safe guard when Minimap is nil
    ZTYellowPagesDB.settings.minimapAngle = 135
    NS.BuildMinimapButton(true)
    assertEqual(NS.MinimapButton._angle, 135, "Minimap button loads persisted minimapAngle")

    local savedMinimap = _G.Minimap
    _G.Minimap = nil
    assertEqual(NS.BuildMinimapButton(true), nil, "BuildMinimapButton safely returns nil without Minimap")
    _G.Minimap = savedMinimap
end)

runTest("12. Full WoW: Forever 2,376 Recipe Catalog, Material Search, Auto-Backfill, Virtual Scrolling & Right-Click Whisper", function()
    resetAddonState()

    -- 1. Verify exact total count (2,376) and exact per-profession counts across all 7 professions
    assertEqual(NS.GetCatalogCount(), 2376, "NS.GetCatalogCount() == 2376")
    local expectedCounts = {
        Alchemy = 196,
        Blacksmithing = 487,
        Enchanting = 261,
        Engineering = 276,
        Leatherworking = 571,
        Tailoring = 453,
        Cooking = 132,
    }
    local sumProfs = 0
    for prof, expectedCnt in pairs(expectedCounts) do
        local qRes = NS.QueryDirectory("", { profession = prof, onlineOnly = false })
        assertEqual(#qRes.recipes, expectedCnt, prof .. " exact WoW: Forever catalog count")
        sumProfs = sumProfs + #qRes.recipes
    end
    assertEqual(sumProfs, 2376, "sum of all 7 professions == 2376")

    -- 2. Verify searching "Mote of Magic" with scope = "materials" returns real WoW: Forever Enchanting recipes
    local moteRes = NS.QueryDirectory("Mote of Magic", { scope = "materials" })
    assertTrue(#moteRes.recipes >= 2, "Mote of Magic material search returns real Enchanting recipes")
    local foundInfStam, foundCopperRod = false, false
    for i = 1, #moteRes.recipes do
        local r = moteRes.recipes[i]
        assertEqual(r.profession, "Enchanting", "Mote of Magic recipe is Enchanting")
        assertEqual(r.matchReasons.material, true, "matched via material scope")
        if r.name == "Enchant Bracer - Inferior Stamina" then foundInfStam = true end
        if r.name == "Runed Copper Rod" then foundCopperRod = true end
    end
    assertTrue(foundInfStam, "found Enchant Bracer - Inferior Stamina via Mote of Magic")
    assertTrue(foundCopperRod, "found Runed Copper Rod via Mote of Magic")

    -- 3. Verify NS.LinkRecipe("Lionheart Helm") with NO manual mats/prof automatically backfills WoW: Forever catalog data
    local okLink, linkedEntry = NS.LinkRecipe("Lionheart Helm")
    assertEqual(okLink, true, "NS.LinkRecipe('Lionheart Helm') succeeded without manual mats")
    assertEqual(linkedEntry.profession, "Blacksmithing", "auto-backfilled profession Blacksmithing")
    assertEqual(linkedEntry.spellID, 16729, "auto-backfilled spellID 16729")
    assertEqual(linkedEntry.itemID, 12640, "auto-backfilled itemID 12640")
    assertEqual(#linkedEntry.reagents, 5, "auto-backfilled all 5 WoW: Forever reagents")
    local hasArcBar, hasBlueSapphire = false, false
    for i = 1, #linkedEntry.reagents do
        if linkedEntry.reagents[i].name == "Arcanite Bar" and linkedEntry.reagents[i].count == 12 then
            hasArcBar = true
        elseif linkedEntry.reagents[i].name == "Blue Sapphire" and linkedEntry.reagents[i].count == 10 then
            hasBlueSapphire = true
        end
    end
    assertTrue(hasArcBar, "backfilled Arcanite Bar x12")
    assertTrue(hasBlueSapphire, "backfilled Blue Sapphire x10")

    -- Verify REC: ingest and passive Trade chat parsing also backfill from catalog when missing
    local shard = NS.GetActiveShard()
    NS.HandleAddonMessage("ZTYELP", "REC:Flask of the Titans", "GUILD", "Alchpeer-ForeverNormal")
    assertEqual(shard.recipes["Flask of the Titans"].profession, "Alchemy", "REC: backfilled profession Alchemy")
    assertTrue(#shard.recipes["Flask of the Titans"].reagents > 0, "REC: backfilled catalog reagents")
    assertTrue(shard.recipes["Flask of the Titans"].spellID ~= nil, "REC: backfilled spellID")

    assertEqual(NS.ParseTradeMessage("LFW making |Hitem:12784:0:0:0|h[Arcanite Reaper]|h your mats", "Tradebs-ForeverNormal", "Trade - City"), true, "Trade chat parsed")
    assertEqual(shard.recipes["Arcanite Reaper"].profession, "Blacksmithing", "Trade chat backfilled profession Blacksmithing")
    assertTrue(#shard.recipes["Arcanite Reaper"].reagents > 0, "Trade chat backfilled catalog reagents")

    -- 4. Verify virtual scrolling across 487 Blacksmithing recipes caps rendered row frames (<= 10)
    --    and NS.ScrollRecipes advances & clamps recipeScrollOffset cleanly
    local f = NS.BuildUI(true)
    NS.SetSearchScope("all")
    f:Show()
    f.professionButtons["Blacksmithing"]:Click()
    assertEqual(#f.lastQueryResult.recipes, 487, "Blacksmithing loaded all 487 recipes")
    local st0 = NS.GetRecipeScrollState()
    assertEqual(st0.total, 487, "scroll state total == 487")
    assertEqual(st0.offset, 0, "initial scroll offset == 0")
    assertTrue(st0.poolSize <= 10 and st0.poolSize == NS.RECIPE_VISIBLE_ROWS, "rendered row pool capped at " .. tostring(st0.poolSize) .. " <= 10")
    assertTrue(#f.recipeRows <= 10, "frame recipeRows pool strictly <= 10")
    assertTrue(f.recipeHeaderLabel:GetText():find("Recipes (1-" .. tostring(NS.RECIPE_VISIBLE_ROWS) .. " of 487)", 1, true) ~= nil, "header shows Recipes (1-N of 487)")

    local firstPageTop = f.recipeRows[1].recipeData.name
    NS.ScrollRecipes(10)
    local st1 = NS.GetRecipeScrollState()
    assertEqual(st1.offset, 10, "NS.ScrollRecipes(10) advanced offset to 10")
    assertTrue(f.recipeRows[1].recipeData.name ~= firstPageTop, "visible row 1 updated after scrolling")
    assertTrue(f.recipeHeaderLabel:GetText():find("Recipes (11-" .. tostring(10 + NS.RECIPE_VISIBLE_ROWS) .. " of 487)", 1, true) ~= nil, "header updated to scrolled slice")

    -- Clamp at bottom and top
    NS.ScrollRecipes(9999)
    local stMax = NS.GetRecipeScrollState()
    assertEqual(stMax.offset, 487 - NS.RECIPE_VISIBLE_ROWS, "NS.ScrollRecipes clamps at maxOffset")
    assertTrue(#f.recipeRows <= 10, "frame pool still capped <= 10 after scrolling to bottom")

    NS.ScrollRecipes(-9999)
    assertEqual(NS.GetRecipeScrollState().offset, 0, "NS.ScrollRecipes clamps at 0")

    -- 5. Verify Crafter Row dot colors & Right-Click Whisper behavior (Online vs Offline)
    shard.crafters["onlinebs-forevernormal"] = {
        source = "addon",
        profession = "Blacksmithing",
        zoneID = 1454,
        x = 0.50,
        y = 0.50,
        lastSeen = mockState.now,
        online = true,
        recipes = { ["Lionheart Helm"] = true },
    }
    shard.crafters["offlinebs-forevernormal"] = {
        source = "addon",
        profession = "Blacksmithing",
        zoneID = 1456,
        x = 0.25,
        y = 0.25,
        lastSeen = mockState.now - 9000,
        online = false,
        recipes = { ["Lionheart Helm"] = true },
    }

    NS.SetOnlineOnly(false)
    NS.SelectRecipe("Lionheart Helm")

    local onlineRowWidget, offlineRowWidget = nil, nil
    for i = 1, #f.crafterRows do
        local rw = f.crafterRows[i]
        if rw:IsShown() and rw.entryData then
            if rw.entryData.name == "onlinebs-forevernormal" then
                onlineRowWidget = rw
            elseif rw.entryData.name == "offlinebs-forevernormal" then
                offlineRowWidget = rw
            end
        end
    end
    assertTrue(onlineRowWidget ~= nil, "online crafter row widget rendered")
    assertTrue(offlineRowWidget ~= nil, "offline crafter row widget rendered")

    -- Online crafter dot must be vivid green (g > 0.7, r < 0.2)
    local onCol = onlineRowWidget.statusDot._colorTexture or onlineRowWidget.statusDot._color
    assertTrue(onCol ~= nil, "online dot color set")
    assertTrue(onCol[2] > 0.7 and onCol[1] < 0.2, "online dot is vivid green")

    -- Right-clicking online crafter row opens whisper via ChatFrame_OpenChat
    resetMockEvents()
    onlineRowWidget:Click("RightButton")
    assertEqual(#mockState.openedChats, 1, "right-clicking online crafter opens whisper")
    assertTrue(mockState.openedChats[1]:find("^/w onlinebs%-forevernormal %[via zt%-yp%] Looking for .*Lionheart Helm") ~= nil, "whisper prefilled correctly for online crafter")

    -- Offline crafter dot must be muted grey (r, g, b muted grey)
    local offCol = offlineRowWidget.statusDot._colorTexture or offlineRowWidget.statusDot._color
    assertTrue(offCol ~= nil, "offline dot color set")
    assertTrue(offCol[1] >= 0.35 and offCol[1] <= 0.65 and offCol[2] >= 0.35 and offCol[2] <= 0.65 and offCol[3] >= 0.35 and offCol[3] <= 0.65, "offline dot is muted grey")
    assertTrue(offlineRowWidget.entryData.formattedText:find("|cff777777", 1, true) ~= nil, "offline text grayed out with |cff777777")

    -- Right-clicking offline crafter row MUST NOT open whisper!
    resetMockEvents()
    offlineRowWidget:Click("RightButton")
    assertEqual(#mockState.openedChats, 0, "right-clicking offline crafter does NOT open whisper")

    -- Selecting a catalog recipe with 0 synced crafters shows clean empty message
    NS.SelectProfession("Enchanting")
    NS.SelectRecipe("Runed Copper Rod")
    assertEqual(NS.UIState.selectedRecipe, "Runed Copper Rod", "selected Runed Copper Rod in Enchanting")
    assertEqual(#f.lastCrafterRows, 0, "0 crafters for unsynced catalog recipe")
    assertEqual(f.crafterEmptyText:IsShown(), true, "empty crafter message shown")
    assertTrue(f.crafterEmptyText:GetText():find("No directory crafters synced for this recipe yet.", 1, true) ~= nil, "exact empty crafter copy displayed")
end)

runTest("13. Top-Header 'My Profs' Secure Quick-Launch Pills, Non-Gathering Filter, Combat Lockdown Safety & Dynamic Events", function()
    resetAddonState()

    -- 1. Skill lines containing crafting + gathering + secondary + class skills (in unsorted order)
    mockState.skillLines = {
        { name = "Professions", isHeader = true },
        { name = "Mining", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Herbalism", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Skinning", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Enchanting", isHeader = false, rank = 275, maxRank = 300 },
        { name = "Blacksmithing", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Secondary Skills", isHeader = true },
        { name = "Fishing", isHeader = false, rank = 300, maxRank = 300 },
        { name = "First Aid", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Cooking", isHeader = false, rank = 225, maxRank = 300 },
        { name = "Lockpicking", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Poisons", isHeader = false, rank = 300, maxRank = 300 },
    }

    local detected = NS.GetPlayerCraftingProfessions()
    assertEqual(#detected, 3, "exactly 3 non-gathering crafting professions detected")
    -- Canonical NS.PROFESSIONS order: Blacksmithing, Enchanting, Cooking
    assertEqual(detected[1].name, "Blacksmithing", "prof 1 canonical Blacksmithing")
    assertEqual(detected[1].rank, 300, "Blacksmithing rank 300")
    assertEqual(detected[1].maxRank, 300, "Blacksmithing maxRank 300")
    assertEqual(detected[2].name, "Enchanting", "prof 2 canonical Enchanting")
    assertEqual(detected[2].rank, 275, "Enchanting rank 275")
    assertEqual(detected[2].maxRank, 300, "Enchanting maxRank 300")
    assertEqual(detected[3].name, "Cooking", "prof 3 canonical Cooking")
    assertEqual(detected[3].rank, 225, "Cooking rank 225")
    assertEqual(detected[3].maxRank, 300, "Cooking maxRank 300")

    -- Verify GetProfessions() + GetProfessionInfo() and Spellbook fallback detection
    mockState.skillLines = {
        { name = "Professions", isHeader = true }, -- simulated collapsed header
    }
    mockState.professionsSlots = { 1, 2, nil, 4, nil, 6 }
    mockState.professionInfos = {
        [1] = { name = "Alchemy", rank = 300, maxRank = 300 },
        [2] = { name = "Herbalism", rank = 300, maxRank = 300 },
        [4] = { name = "Fishing", rank = 300, maxRank = 300 },
        [6] = { name = "First Aid", rank = 300, maxRank = 300 },
    }
    mockState.spellTabs = {
        { name = "General", texture = "", offset = 0, numSlots = 4 },
    }
    mockState.spellBook = {
        [1] = "Mining",
        [2] = "Find Herbs",
        [3] = "Tailoring",
        [4] = "First Aid",
    }
    mockState.spellInfo = {
        ["Engineering"] = { name = "Engineering", spellID = 4036 },
        ["Leatherworking"] = { name = "Leatherworking", spellID = 2108 },
    }
    mockState.playerSpells = {
        [4036] = true,
        [2108] = false, -- unlearned spell must NOT be included
    }
    local fallbackDetected = NS.GetPlayerCraftingProfessions()
    assertEqual(#fallbackDetected, 3, "detected Alchemy (GetProfessions), Engineering (GetSpellInfo+IsPlayerSpell), Tailoring (SpellBook)")
    assertEqual(fallbackDetected[1].name, "Alchemy", "fallback 1 Alchemy")
    assertEqual(fallbackDetected[1].rank, 300, "Alchemy rank 300")
    assertEqual(fallbackDetected[2].name, "Engineering", "fallback 2 Engineering")
    assertEqual(fallbackDetected[3].name, "Tailoring", "fallback 3 Tailoring")

    -- Reset back to clean 3-prof Classic skillLines for UI pill checks
    mockState.professionsSlots = nil
    mockState.professionInfos = {}
    mockState.spellTabs = {}
    mockState.spellBook = {}
    mockState.spellInfo = {}
    mockState.playerSpells = {}
    mockState.skillLines = {
        { name = "Professions", isHeader = true },
        { name = "Mining", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Blacksmithing", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Enchanting", isHeader = false, rank = 275, maxRank = 300 },
        { name = "Secondary Skills", isHeader = true },
        { name = "Cooking", isHeader = false, rank = 225, maxRank = 300 },
        { name = "Fishing", isHeader = false, rank = 300, maxRank = 300 },
        { name = "First Aid", isHeader = false, rank = 300, maxRank = 300 },
    }

    -- 2. Verify top-header f.myProfButtons pool: compact icon-only Lucide pills (ranked only), hover tooltip & My Progress modal
    local f = NS.BuildUI(true)
    f:Show()

    assertTrue(f.myProfsLabel ~= nil, "f.myProfsLabel created")
    assertEqual(f.myProfsLabel._points[1][2], f.versionText, "myProfsLabel anchored to versionText")
    assertTrue(f.myProfEmptyText ~= nil, "f.myProfEmptyText created")
    assertEqual(f.myProfEmptyText:IsShown(), false, "myProfEmptyText hidden when ranked crafting profs learned")
    assertEqual(#f.myProfButtons, 7, "7-slot icon pill pool created")

    local expected = {
        { name = "Blacksmithing", rank = 300 },
        { name = "Enchanting", rank = 275 },
        { name = "Cooking", rank = 225 },
    }
    for i = 1, 7 do
        local btn = f.myProfButtons[i]
        assertTrue(btn._clicks ~= nil and btn._clicks[1] == "LeftButtonUp", "pill " .. i .. " registers LeftButtonUp")
        if i <= 3 then
            assertEqual(btn:IsShown(), true, "pill " .. i .. " visible")
            assertEqual(btn._profName, expected[i].name, "pill " .. i .. " prof=" .. expected[i].name)
            assertEqual(btn._profRank, expected[i].rank, "pill " .. i .. " rank=" .. expected[i].rank)
            assertEqual(btn._iconTexture, NS.GetProfessionLucideIcon(expected[i].name), "pill " .. i .. " Lucide icon")
            assertEqual(btn:GetWidth(), 26, "pill " .. i .. " compact icon width 26px")
            assertEqual(btn:GetHeight(), 22, "pill " .. i .. " height 22px")
            assertEqual(btn.label:IsShown(), false, "pill " .. i .. " icon-only (text label hidden)")
        else
            assertEqual(btn:IsShown(), false, "unused pill slot " .. i .. " hidden")
            assertEqual(btn._profName, nil, "unused pill slot " .. i .. " cleared _profName")
        end
    end

    -- Verify hover highlight + GameTooltip on pill 1
    local pill1 = f.myProfButtons[1]
    _G.GameTooltip.lines = {}
    pill1:GetScript("OnEnter")(pill1)
    assertEqual(pill1._borderColor[1], NS.Theme.goldBorder[1], "pill hover highlights warm gold border")
    assertEqual(_G.GameTooltip.shown, true, "pill OnEnter shows GameTooltip")
    local p1Tip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(p1Tip:find("Blacksmithing", 1, true) ~= nil, "tooltip header says Blacksmithing")
    assertTrue(p1Tip:find("(300 / 300)", 1, true) ~= nil, "tooltip shows skill rank (300 / 300)")
    assertTrue(p1Tip:find("Click to view progress & how to get missing recipes", 1, true) ~= nil, "tooltip hint matches")
    pill1:GetScript("OnLeave")(pill1)
    assertEqual(pill1._borderColor[1], NS.Theme.btnPillBorder[1], "pill OnLeave restores default border")
    assertEqual(_G.GameTooltip.shown, false, "pill OnLeave hides GameTooltip")

    -- Verify pool frame reuse across refreshes
    local savedBtn1 = f.myProfButtons[1]
    NS.RefreshMyProfessionButtons()
    assertEqual(f.myProfButtons[1], savedBtn1, "RefreshMyProfessionButtons reuses existing button frames")

    -- 3. Combat lockdown safety: defer during InCombatLockdown() without error, apply on PLAYER_REGEN_ENABLED
    mockState.skillLines = {
        { name = "Alchemy", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Tailoring", isHeader = false, rank = 300, maxRank = 300 },
    }
    mockState.inCombat = true
    local okCombat, reasonCombat = NS.RefreshMyProfessionButtons()
    assertEqual(okCombat, false, "RefreshMyProfessionButtons defers in combat")
    assertEqual(reasonCombat, "combat_lockdown", "reason is combat_lockdown")
    assertEqual(NS.IsMyProfRefreshPending(), true, "pendingMyProfRefresh marked true")
    -- Previous state untouched during combat
    assertEqual(f.myProfButtons[1]._profName, "Blacksmithing", "pill state untouched during combat")

    -- Exit combat and fire PLAYER_REGEN_ENABLED -> deferred refresh applies cleanly!
    mockState.inCombat = false
    NS.UIInitFrame:FireEvent("PLAYER_REGEN_ENABLED")
    assertEqual(NS.IsMyProfRefreshPending(), false, "pendingMyProfRefresh cleared after PLAYER_REGEN_ENABLED")
    assertEqual(f.myProfButtons[1]:IsShown(), true, "slot 1 shown after regen")
    assertEqual(f.myProfButtons[1]._profName, "Alchemy", "slot 1 updated to Alchemy")
    assertEqual(f.myProfButtons[2]:IsShown(), true, "slot 2 shown after regen")
    assertEqual(f.myProfButtons[2]._profName, "Tailoring", "slot 2 updated to Tailoring")
    assertEqual(f.myProfButtons[3]:IsShown(), false, "slot 3 hidden after dropping from 3 to 2 profs")

    -- 4. SKILL_LINES_CHANGED dynamically adds/removes pills, and 0 ranked crafting profs shows f.myProfEmptyText
    mockState.skillLines = {
        { name = "Engineering", isHeader = false, rank = 300, maxRank = 300 },
    }
    NS.UIInitFrame:FireEvent("SKILL_LINES_CHANGED")
    assertEqual(f.myProfButtons[1]:IsShown(), true, "SKILL_LINES_CHANGED shows Engineering")
    assertEqual(f.myProfButtons[1]._profName, "Engineering", "slot 1 updated to Engineering")
    assertEqual(f.myProfButtons[2]:IsShown(), false, "slot 2 hidden after SKILL_LINES_CHANGED")
    assertEqual(f.myProfEmptyText:IsShown(), false, "empty text hidden when 1 ranked crafting prof learned")

    -- Character with ONLY gathering/secondary professions (0 crafting profs)
    mockState.skillLines = {
        { name = "Mining", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Skinning", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Fishing", isHeader = false, rank = 300, maxRank = 300 },
        { name = "First Aid", isHeader = false, rank = 300, maxRank = 300 },
    }
    NS.UIInitFrame:FireEvent("SKILL_LINES_CHANGED")
    for i = 1, 7 do
        assertEqual(f.myProfButtons[i]:IsShown(), false, "all pill slots hidden when 0 crafting profs (slot " .. i .. ")")
    end
    assertEqual(f.myProfEmptyText:IsShown(), true, "f.myProfEmptyText shown when 0 crafting profs")
    assertTrue(f.myProfEmptyText:GetText():find("No crafting profs", 1, true) ~= nil, "empty text says No crafting profs")

    -- Verify compact icon layout fits 4 ranked professions easily with plenty of room before Tips/Settings
    mockState.skillLines = {
        { name = "Blacksmithing", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Enchanting", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Leatherworking", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Cooking", isHeader = false, rank = 300, maxRank = 300 },
    }
    NS.UIInitFrame:FireEvent("SPELLS_CHANGED")
    local totalW = 0
    for i = 1, 4 do
        assertEqual(f.myProfButtons[i]:IsShown(), true, "4-prof icon pill " .. i .. " shown")
        totalW = totalW + f.myProfButtons[i]:GetWidth()
    end
    assertTrue(totalW + (3 * 5) <= 260, "4 compact icon pills stay well clear of Tips/Settings (totalW=" .. tostring(totalW) .. ")")
end)

runTest("14. v0.4.2 Fixes: Non-Overlapping Rows, Sleek Yellow Auto-Hiding Scrollbars, ExpandSkillHeader/C_SpellBook & C_TradeSkillUI", function()
    resetAddonState()
    local shard = NS.GetActiveShard()

    -- 1. Verify RECIPE_VISIBLE_ROWS == 4, CRAFTER_VISIBLE_ROWS == 3 & strict non-overlapping row anchors + single-line truncation
    assertEqual(NS.RECIPE_VISIBLE_ROWS, 4, "RECIPE_VISIBLE_ROWS == 4")
    assertEqual(NS.CRAFTER_VISIBLE_ROWS, 3, "CRAFTER_VISIBLE_ROWS == 3")
    assertTrue(type(NS.CreateSleekScrollbar) == "function", "NS.CreateSleekScrollbar exposed")

    local f = NS.BuildUI(true)
    f:Show()

    -- Verify NO Up/Down buttons exist anywhere on the frame
    assertEqual(f.recipePrevBtn, nil, "recipePrevBtn removed")
    assertEqual(f.recipeNextBtn, nil, "recipeNextBtn removed")
    assertEqual(f.recipeUpBtn, nil, "recipeUpBtn absent")
    assertEqual(f.recipeDownBtn, nil, "recipeDownBtn absent")
    assertEqual(f.crafterPrevBtn, nil, "crafterPrevBtn removed")
    assertEqual(f.crafterNextBtn, nil, "crafterNextBtn removed")
    assertEqual(f.crafterUpBtn, nil, "crafterUpBtn absent")
    assertEqual(f.crafterDownBtn, nil, "crafterDownBtn absent")

    -- Verify recipe row layout: 36px height, 38px vertical pitch, matching TOP/BOTTOM anchors, wordWrap=false, maxLines=1
    f.professionButtons["Blacksmithing"]:Click()
    assertEqual(#f.recipeRows, 4, "4 pooled recipe rows created")
    local r1 = f.recipeRows[1]
    local r2 = f.recipeRows[2]
    assertEqual(r1:GetHeight(), 36, "recipe row height 36px")
    assertEqual(r1._points[1][5], 0, "row 1 y offset 0")
    assertEqual(r2._points[1][5], -38, "row 2 y offset -38 (38px pitch)")
    assertEqual(f.recipeScroll:GetHeight(), 152, "recipeScroll height 152px")

    -- titleText: TOPLEFT (10, -4) and TOPRIGHT (-66, -4), height 14, wordWrap=false, maxLines=1
    assertEqual(r1.titleText._points[1][1], "TOPLEFT", "titleText anchor 1 TOPLEFT")
    assertEqual(r1.titleText._points[2][1], "TOPRIGHT", "titleText anchor 2 TOPRIGHT (matches TOP edge)")
    assertEqual(r1.titleText:GetHeight(), 14, "titleText height 14")
    assertEqual(r1.titleText._wordWrap, false, "titleText SetWordWrap(false)")
    assertEqual(r1.titleText._maxLines, 1, "titleText SetMaxLines(1)")

    -- countText: TOPRIGHT (-8, -4), size 54x14, wordWrap=false, maxLines=1
    assertEqual(r1.countText._points[1][1], "TOPRIGHT", "countText anchor TOPRIGHT")
    assertEqual(r1.countText:GetWidth(), 54, "countText width 54")
    assertEqual(r1.countText:GetHeight(), 14, "countText height 14")
    assertEqual(r1.countText._wordWrap, false, "countText SetWordWrap(false)")
    assertEqual(r1.countText._maxLines, 1, "countText SetMaxLines(1)")

    -- subText: BOTTOMLEFT (10, 4) and BOTTOMRIGHT (-10, 4), height 13, wordWrap=false, maxLines=1
    assertEqual(r1.subText._points[1][1], "BOTTOMLEFT", "subText anchor 1 BOTTOMLEFT")
    assertEqual(r1.subText._points[2][1], "BOTTOMRIGHT", "subText anchor 2 BOTTOMRIGHT (matches BOTTOM edge)")
    assertEqual(r1.subText:GetHeight(), 13, "subText height 13")
    assertEqual(r1.subText._wordWrap, false, "subText SetWordWrap(false)")
    assertEqual(r1.subText._maxLines, 1, "subText SetMaxLines(1)")

    -- 2. Verify sleek yellow/gold right-aligned scrollbars & CRITICAL AUTO-HIDE RULE
    assertTrue(f.recipeScrollbar ~= nil, "f.recipeScrollbar exposed")
    assertTrue(f.crafterScrollbar ~= nil, "f.crafterScrollbar exposed")
    assertEqual(f.recipeScrollbar._type, "Slider", "recipeScrollbar is Slider")
    assertEqual(f.recipeScrollbar._orientation, "VERTICAL", "recipeScrollbar is VERTICAL")
    assertEqual(f.recipeScrollbar:GetWidth(), 6, "recipeScrollbar width 6px")
    assertEqual(f.recipeScrollbar._points[1][1], "TOPRIGHT", "recipeScrollbar anchored TOPRIGHT")
    assertEqual(f.recipeScrollbar._points[2][1], "BOTTOMRIGHT", "recipeScrollbar anchored BOTTOMRIGHT")

    -- Blacksmithing has 487 > 5 recipes -> recipeScrollbar MUST be SHOWN, rows inset to 440px, yellow/gold thumb
    assertEqual(f.recipeScrollbar:IsShown(), true, "recipeScrollbar SHOWN when 487 > 5")
    assertEqual(r1:GetWidth(), 440, "recipe row inset to 440px when scrollbar visible")
    local thumbCol = f.recipeScrollbar._thumbColor or (f.recipeScrollbar.thumb and f.recipeScrollbar.thumb._vertexColor)
    assertTrue(thumbCol ~= nil, "thumb color set")
    assertTrue(thumbCol[1] > 0.85 and thumbCol[2] > 0.70 and thumbCol[3] < 0.35, "scrollbar thumb is warm yellow/gold")
    assertTrue(f.recipeScrollbar.thumb:GetHeight() >= 22, "thumb height clamped >= 22px")

    -- Hover brightens yellow/gold thumb
    f.recipeScrollbar:GetScript("OnEnter")(f.recipeScrollbar)
    assertTrue(f.recipeScrollbar._thumbColor[1] >= 0.99 and f.recipeScrollbar._thumbColor[2] >= 0.85, "thumb brightens on hover")
    f.recipeScrollbar:GetScript("OnLeave")(f.recipeScrollbar)

    -- Dragging recipeScrollbar via SetValue / OnValueChanged updates recipeScrollOffset cleanly
    f.recipeScrollbar:SetValue(15)
    assertEqual(NS.GetRecipeScrollState().offset, 15, "recipeScrollbar OnValueChanged updated offset to 15")
    NS.ScrollRecipes(-15)
    assertEqual(f.recipeScrollbar:GetValue(), 0, "NS.ScrollRecipes synced slider value back to 0")

    -- Filter down to <= 5 recipes ("Lionheart Helm") -> recipeScrollbar MUST HIDE and row expands to 452px!
    f.searchBox:SetText("Lionheart Helm")
    assertEqual(#f.lastQueryResult.recipes, 1, "1 recipe matched for Lionheart Helm")
    assertEqual(f.recipeScrollbar:IsShown(), false, "recipeScrollbar HIDDEN when total (1) <= visible (5)")
    assertEqual(f.recipeRows[1]:GetWidth(), 452, "recipe row expands to full 452px when scrollbar hidden")

    -- Crafter scrollbar auto-hide: <= 5 crafters -> HIDDEN + 452px rows; > 5 crafters -> SHOWN + 440px rows + slider scroll
    for c = 1, 3 do
        shard.crafters["smith" .. c .. "-forevernormal"] = {
            source = "addon",
            profession = "Blacksmithing",
            zoneID = 1454,
            x = 0.5,
            y = 0.5,
            lastSeen = mockState.now,
            online = true,
            recipes = { ["Lionheart Helm"] = true },
        }
    end
    NS.SelectRecipe("Lionheart Helm")
    assertEqual(#f.lastCrafterRows, 3, "3 crafters for Lionheart Helm")
    assertEqual(f.crafterScrollbar:IsShown(), false, "crafterScrollbar HIDDEN when 3 <= 5")
    assertEqual(f.crafterRows[1]:GetWidth(), 452, "crafter row 452px when scrollbar hidden")
    assertEqual(f.crafterRows[1].infoText._wordWrap, false, "crafter infoText SetWordWrap(false)")
    assertEqual(f.crafterRows[1].infoText._maxLines, 1, "crafter infoText SetMaxLines(1)")

    -- Add 5 more crafters (total 8 > 5) -> crafterScrollbar MUST SHOW + rows inset to 440px
    for c = 4, 8 do
        shard.crafters["smith" .. c .. "-forevernormal"] = {
            source = "addon",
            profession = "Blacksmithing",
            zoneID = 1454,
            x = 0.5,
            y = 0.5,
            lastSeen = mockState.now,
            online = true,
            recipes = { ["Lionheart Helm"] = true },
        }
    end
    NS.SelectRecipe("Lionheart Helm")
    assertEqual(#f.lastCrafterRows, 8, "8 crafters for Lionheart Helm")
    assertEqual(f.crafterScrollbar:IsShown(), true, "crafterScrollbar SHOWN when 8 > 5")
    assertEqual(f.crafterRows[1]:GetWidth(), 440, "crafter row inset to 440px when scrollbar visible")
    local cThumbCol = f.crafterScrollbar._thumbColor
    assertTrue(cThumbCol[1] > 0.85 and cThumbCol[2] > 0.70 and cThumbCol[3] < 0.35, "crafterScrollbar thumb is yellow/gold")
    f.crafterScrollbar:SetValue(3)
    assertEqual(NS.GetCrafterScrollState().offset, 3, "crafterScrollbar OnValueChanged updated offset to 3")

    -- 3. Verify ExpandSkillHeader + CollapseSkillHeader, C_SpellBook, C_Spell.GetSpellInfo & ZTYellowPagesCharDB cache in GetPlayerCraftingProfessions()
    resetAddonState()
    mockState.skillLines = {
        {
            name = "Professions",
            isHeader = true,
            isExpanded = false,
            _hiddenChildren = {
                { name = "Mining", isHeader = false, rank = 300, maxRank = 300 },
                { name = "Blacksmithing", isHeader = false, rank = 300, maxRank = 300 },
            },
        },
    }
    mockState.modernSpellLines = {
        { name = "General", itemIndexOffset = 0, numSpellBookItems = 3 },
    }
    mockState.modernSpellBook = {
        [1] = "Herbalism",
        [2] = "Alchemy",
        [3] = "First Aid",
    }
    mockState.modernSpellInfo = {
        ["Tailoring"] = { name = "Tailoring", spellID = 3908 },
        ["Engineering"] = { name = "Engineering", spellID = 4036 },
    }
    mockState.modernSpellKnown = {
        [3908] = true,
        [4036] = false, -- unlearned must NOT appear
    }
    ZTYellowPagesCharDB.professions["Cooking"] = {
        recipes = { ["Smoked Desert Dumplings"] = { name = "Smoked Desert Dumplings", profession = "Cooking" } },
        scannedAt = mockState.now,
    }

    local detected = NS.GetPlayerCraftingProfessions()
    assertEqual(mockState.expandCalls, 1, "collapsed skill header expanded once")
    assertEqual(mockState.collapseCalls, 1, "collapsed skill header restored once afterwards")
    assertEqual(mockState.skillLines[1].isExpanded, false, "header remains collapsed after restoration")
    assertEqual(#detected, 4, "detected Alchemy (C_SpellBook), Blacksmithing (ExpandSkillHeader), Tailoring (C_Spell), Cooking (CharDB cache)")
    assertEqual(detected[1].name, "Alchemy", "detected 1 Alchemy")
    assertEqual(detected[2].name, "Blacksmithing", "detected 2 Blacksmithing")
    assertEqual(detected[2].rank, 300, "Blacksmithing rank 300 read from expanded header")
    assertEqual(detected[3].name, "Tailoring", "detected 3 Tailoring")
    assertEqual(detected[4].name, "Cooking", "detected 4 Cooking")

    -- Verify pill frame level sits cleanly above headerBar
    f = NS.BuildUI(true)
    f:Show()
    assertTrue(f.myProfButtons[1]:IsShown(), "pill 1 shown")
    assertTrue(f.myProfButtons[1]:GetWidth() >= 24, "pill 1 has non-zero compact icon width")
    assertTrue(f.myProfButtons[1]:GetFrameLevel() > f.headerBar:GetFrameLevel(), "pill frameLevel > headerBar frameLevel")

    -- 4. Verify C_TradeSkillUI modern profession scanning + TRADE_SKILL_UPDATE / CRAFT_UPDATE / 0.25s retry & TriggerManualSync status
    resetAddonState()
    local syncResEmpty = NS.TriggerManualSync()
    assertEqual(syncResEmpty.cachedRecipeCount, 0, "0 cached recipes initially")
    assertEqual(syncResEmpty.statusText, "Synced - open a prof to scan", "empty sync status message")

    mockState.modernItemNames = {
        [12360] = "Arcanite Bar",
        [12359] = "Thorium Bar",
    }
    mockState.modernTradeSkill = {
        ready = true,
        baseProfession = { professionName = "Blacksmithing" },
        recipeIDs = { 16729, 99999 },
        recipes = {
            [16729] = {
                name = "Lionheart Helm",
                learned = true,
                hyperlink = "|cffffd000|Henchant:16729|h[Lionheart Helm]|h|r",
                outputItemID = 12640,
            },
            [99999] = {
                name = "Unlearned Pattern",
                learned = false,
            },
        },
        schematics = {
            [16729] = {
                outputItemID = 12640,
                reagentSlotSchematics = {
                    { quantityRequired = 12, reagents = { { itemID = 12360 } } },
                    { quantityRequired = 80, reagents = { { itemID = 12359 } } },
                },
            },
        },
    }

    -- Fire TRADE_SKILL_DATA_SOURCE_CHANGED -> scans via C_TradeSkillUI
    resetMockEvents()
    NS.SyncFrame:FireEvent("TRADE_SKILL_DATA_SOURCE_CHANGED")
    local activeShard = NS.GetActiveShard()
    assertTrue(activeShard.recipes["Lionheart Helm"] ~= nil, "C_TradeSkillUI scanned learned Lionheart Helm")
    assertEqual(activeShard.recipes["Unlearned Pattern"], nil, "C_TradeSkillUI skipped unlearned recipe")
    assertEqual(#activeShard.recipes["Lionheart Helm"].reagents, 2, "C_TradeSkillUI resolved 2 reagents via C_Item.GetItemNameByID")
    assertEqual(NS.lastScanSummary, "Scanned Blacksmithing: 1 recipes", "lastScanSummary recorded")
    assertEqual(#mockState.chatMessages, 1, "printed concise chat confirmation once on new scan")

    -- Firing TRADE_SKILL_UPDATE with identical recipes MUST NOT spam chat or duplicate packets
    resetMockEvents()
    NS.ClearSendQueue()
    NS.SyncFrame:FireEvent("TRADE_SKILL_UPDATE")
    assertEqual(#mockState.chatMessages, 0, "duplicate TRADE_SKILL_UPDATE does not spam chat")
    assertEqual(NS.GetSendQueueLength(), 0, "duplicate TRADE_SKILL_UPDATE queues 0 packets")

    -- Fire CRAFT_SHOW schedules 0.25s retry, and CRAFT_UPDATE captures async Enchanting craft data
    mockState.crafts = {}
    mockState.afterTimers = {}
    NS.SyncFrame:FireEvent("CRAFT_SHOW")
    assertEqual(#mockState.afterTimers, 3, "CRAFT_SHOW scheduled 0.25s/0.75s/1.50s retry timers")
    assertEqual(mockState.afterTimers[1].delay, 0.25, "first retry delay is 0.25s")

    -- Simulate async payload arriving just before CRAFT_UPDATE / timer callback
    mockState.craftLine = "Enchanting"
    mockState.crafts = {
        {
            name = "Enchant Weapon - Crusader",
            subSpell = "",
            craftType = "optimal",
            reagents = { { name = "Righteous Orb", count = 2 } },
        },
    }
    NS.SyncFrame:FireEvent("CRAFT_UPDATE")
    assertTrue(activeShard.recipes["Enchant Weapon - Crusader"] ~= nil, "CRAFT_UPDATE captured Crusader")

    -- TriggerManualSync now reports total cached recipe count (2 recipes)
    local syncResFull = NS.TriggerManualSync()
    assertEqual(syncResFull.cachedRecipeCount, 2, "2 total cached recipes across BS + Enchanting")
    assertEqual(syncResFull.statusText, "Synced (2 recipes)", "statusText shows Synced (2 recipes)")
end)

runTest("15. v0.5.0: Level Range Filter (1-60), Real Links & Tooltips, Auctionator Connector & Settings Page", function()
    resetAddonState()

    local f = NS.BuildUI(true)
    f:Show()

    -- 1. Level Range Filter (1-60) directly below + Link Recipe row
    assertTrue(f.levelFilterBar ~= nil, "levelFilterBar created")
    assertTrue(f.minLevelBox ~= nil and f.maxLevelBox ~= nil, "min/max level inputs created")
    assertEqual(f.minLevelBox._numeric, true, "minLevelBox numeric")
    assertEqual(f.maxLevelBox._numeric, true, "maxLevelBox numeric")
    assertEqual(f.minLevelBox:GetText(), "1", "default minLevelBox 1")
    assertEqual(f.maxLevelBox:GetText(), "60", "default maxLevelBox 60")
    assertEqual(f.levelResetBtn:IsShown(), false, "Reset button hidden at default 1-60")

    local minL, maxL = NS.GetLevelRange()
    assertEqual(minL, 1, "GetLevelRange min=1")
    assertEqual(maxL, 60, "GetLevelRange max=60")
    assertEqual(#f.lastQueryResult.recipes, 2376, "full 2,376 catalog shown at Level 1-60")

    -- Filter to 55-60: strictly excludes low-level recipes and retains endgame recipes like Lionheart Helm
    NS.SetLevelRange(55, 60)
    minL, maxL = NS.GetLevelRange()
    assertEqual(minL, 55, "minLevel updated to 55")
    assertEqual(maxL, 60, "maxLevel updated to 60")
    assertEqual(f.minLevelBox:GetText(), "55", "minLevelBox synced to 55")
    assertEqual(f.maxLevelBox:GetText(), "60", "maxLevelBox synced to 60")
    assertEqual(f.levelResetBtn:IsShown(), true, "Reset button shown when filtered")
    local endgameRecipes = f.lastQueryResult.recipes
    assertTrue(#endgameRecipes > 0 and #endgameRecipes < 2376, "55-60 strictly subsets catalog (" .. tostring(#endgameRecipes) .. ")")
    local foundLionheart = false
    for i = 1, #endgameRecipes do
        local r = endgameRecipes[i]
        assertTrue(r.effectiveLevel >= 55 and r.effectiveLevel <= 60, "recipe " .. r.name .. " effectiveLevel=" .. tostring(r.effectiveLevel) .. " in [55,60]")
        if r.name == "Lionheart Helm" then
            foundLionheart = true
        end
    end
    assertTrue(foundLionheart, "Lionheart Helm retained in Level 55-60 filter")

    -- Verify minLevelBox/maxLevelBox live edit + auto-swap when min > max
    f.minLevelBox:SetText("40")
    f.maxLevelBox:SetText("20")
    f.maxLevelBox:ClearFocus()
    minL, maxL = NS.GetLevelRange()
    assertEqual(minL, 20, "auto-swapped min=20")
    assertEqual(maxL, 40, "auto-swapped max=40")

    -- Clicking Reset restores 1-60 & full 2,376 catalog
    f.levelResetBtn:Click()
    minL, maxL = NS.GetLevelRange()
    assertEqual(minL, 1, "Reset restored min=1")
    assertEqual(maxL, 60, "Reset restored max=60")
    assertEqual(f.levelResetBtn:IsShown(), false, "Reset button hidden after reset")
    assertEqual(#f.lastQueryResult.recipes, 2376, "full 2,376 catalog restored")

    -- 2. Auctionator Connector: graceful behavior when Auctionator is NOT detected
    assertEqual(NS.IsAuctionatorAvailable(), false, "Auctionator unavailable initially")
    assertEqual(NS.IsAuctionatorEnabled(), false, "Auctionator disabled when unavailable")
    local stOff = NS.GetAuctionatorStatus()
    assertEqual(stOff.available, false, "status.available false")
    assertEqual(stOff.enabled, false, "status.enabled false")
    assertEqual(stOff.label, "Not Detected", "status.label Not Detected")

    f.searchBox:SetText("Lionheart Helm")
    NS.SelectRecipe("Lionheart Helm")
    assertEqual(f.auctionatorShopBtn:IsEnabled(), false, "shopping list button disabled when Auctionator missing")
    local okNoAuc, errNoAuc = NS.CreateAuctionatorShoppingList(f.recipeRows[1]._recipeEntry)
    assertEqual(okNoAuc, false, "CreateAuctionatorShoppingList fails gracefully without Auctionator")
    assertTrue(errNoAuc:find("not detected", 1, true) ~= nil, "clear error message without Auctionator")

    -- 3. Auctionator Connector: active API v1 pricing, FormatCopper (native WoW coin icons), profit math & Shopping List creation
    local gIcon = "|TInterface\\MoneyFrame\\UI-GoldIcon:11:11:2:0|t"
    local sIcon = "|TInterface\\MoneyFrame\\UI-SilverIcon:11:11:2:0|t"
    local cIcon = "|TInterface\\MoneyFrame\\UI-CopperIcon:11:11:2:0|t"
    assertEqual(NS.FormatCopper(421500), "|cffffd70042|r" .. gIcon .. " |cffc7c7cf15|r" .. sIcon .. " |cffeda55f00|r" .. cIcon, "FormatCopper 42g 15s 00c with WoW coin icons")
    assertEqual(NS.FormatCopper(500), "|cffc7c7cf5|r" .. sIcon .. " |cffeda55f00|r" .. cIcon, "FormatCopper 5s 00c with WoW coin icons")
    assertEqual(NS.FormatCopper(25), "|cffeda55f25|r" .. cIcon, "FormatCopper 25c with WoW coin icon")
    assertEqual(NS.FormatCopper(-15000), "-|cffffd7001|r" .. gIcon .. " |cffc7c7cf50|r" .. sIcon .. " |cffeda55f00|r" .. cIcon, "FormatCopper negative profit with WoW coin icons")
    -- Verify FormatCopper output contains strictly 0 non-ASCII bytes
    local sampleCopper = NS.FormatCopper(421500)
    for bi = 1, #sampleCopper do
        assertTrue(string.byte(sampleCopper, bi) < 128, "FormatCopper pure ASCII at byte " .. bi)
    end

    local aucCalls = { convert = {}, create = {}, alter = {} }
    local mockPrices = {
        [12359] = 10000,   -- Thorium Bar (x80 = 800,000c = 80g)
        [12360] = 500000,  -- Arcanite Bar (x12 = 6,000,000c = 600g)
        [8146]  = 5000,    -- Wicked Claw (x40 = 200,000c = 20g)
        [12361] = 100000,  -- Blue Sapphire (x10 = 1,000,000c = 100g)
        [12800] = 250000,  -- Azerothian Diamond (x4 = 1,000,000c = 100g)
        [12640] = 10000000, -- Lionheart Helm AH Value (1000g -> +100g profit)
    }
    _G.Auctionator = {
        API = {
            v1 = {
                GetAuctionPriceByItemID = function(caller, itemID)
                    assertEqual(caller, "zt-yellow-pages", "caller ID is zt-yellow-pages")
                    return mockPrices[itemID]
                end,
                GetAuctionPriceByItemLink = function(caller, link)
                    return nil
                end,
                ConvertToSearchString = function(caller, opts)
                    aucCalls.convert[#aucCalls.convert + 1] = { caller = caller, opts = opts }
                    return string.format('"%s";;;;;;;;%d', opts.searchString, opts.quantity or 1)
                end,
                CreateShoppingList = function(caller, listName, terms)
                    aucCalls.create[#aucCalls.create + 1] = { caller = caller, listName = listName, terms = terms }
                end,
                AlterShoppingList = function(caller, listName, terms)
                    aucCalls.alter[#aucCalls.alter + 1] = { caller = caller, listName = listName, terms = terms }
                end,
            },
        },
    }

    assertEqual(NS.IsAuctionatorAvailable(), true, "Auctionator detected")
    assertEqual(NS.IsAuctionatorEnabled(), true, "Auctionator enabled")
    local stOn = NS.GetAuctionatorStatus()
    assertEqual(stOn.available, true, "status.available true")
    assertEqual(stOn.enabled, true, "status.enabled true")
    assertEqual(stOn.hasPricing, true, "status.hasPricing true")
    assertEqual(stOn.hasShoppingList, true, "status.hasShoppingList true")
    assertEqual(stOn.label, "Connected (Auctionator API v1)", "status.label connected")

    local lhRecipe = NS.GetCatalogRecipe("Lionheart Helm")
    local pricing = NS.CalculateRecipePricing(lhRecipe)
    assertEqual(pricing.enabled, true, "pricing enabled")
    assertEqual(pricing.totalReagents, 5, "5 Lionheart reagents")
    assertEqual(pricing.pricedCount, 5, "all 5 reagents priced")
    assertEqual(pricing.missingCount, 0, "0 missing prices")
    assertEqual(pricing.totalMatsCopper, 9000000, "exact total mats copper 900g")
    assertEqual(pricing.craftCopper, 10000000, "exact craft AH value 1000g")
    assertEqual(pricing.profitCopper, 1000000, "exact profit +100g")

    -- Mock icons, quality, and player bag counts for Lionheart Helm & its 5 reagents
    mockState.itemIcons = {
        [12640] = "Interface\\Icons\\INV_Helmet_36",
        [12359] = "Interface\\Icons\\INV_Ingot_07",
        [12360] = "Interface\\Icons\\INV_Misc_StoneTablet_05",
        [8146]  = "Interface\\Icons\\INV_Misc_MonsterClaw_01",
        [12361] = "Interface\\Icons\\INV_Misc_Gem_Sapphire_02",
        [12800] = "Interface\\Icons\\INV_Misc_Gem_Diamond_01",
    }
    mockState.itemCounts = {
        [12360] = 12, -- exact match (have >= need -> emerald green!)
        [12359] = 20, -- partial (have < need -> muted slate!)
    }

    -- Refresh UI and verify To Craft:/Profit: pricing line + crafted item icon + 2-column reagent tiles + Shopping List button
    NS.RefreshDirectory()
    assertTrue(f.selectedPricingText:GetText():find("To Craft:", 1, true) ~= nil, "selectedPricingText shows To Craft:")
    assertTrue(f.selectedPricingText:GetText():find("900|r|TInterface\\MoneyFrame\\UI-GoldIcon", 1, true) ~= nil, "selectedPricingText shows 900g with UI-GoldIcon")
    assertTrue(f.selectedPricingText:GetText():find("Profit:", 1, true) ~= nil, "selectedPricingText shows Profit:")
    assertTrue(f.selectedPricingText:GetText():find("+|cffffd700100|r|TInterface\\MoneyFrame\\UI-GoldIcon", 1, true) ~= nil, "selectedPricingText shows +100g profit with UI-GoldIcon")
    assertEqual(f.auctionatorShopBtn:IsEnabled(), true, "shopping list button enabled with Auctionator")
    assertTrue(f.selectedRecipeIconBorder:IsShown(), "crafted item icon border visible")
    assertEqual(f.selectedRecipeIcon._iconTexture, "Interface\\Icons\\INV_Helmet_36", "crafted item icon loaded for Lionheart Helm")

    -- Verify all 5 Lionheart Helm reagents rendered in compact 2-column f.reagentTiles with have/need colors
    assertEqual(#f.reagentTiles, 8, "reusable pool of 8 reagent tiles")
    local shownTileCount = 0
    local arcTile, thorTile = nil, nil
    for ti = 1, 8 do
        local tile = f.reagentTiles[ti]
        if tile:IsShown() then
            shownTileCount = shownTileCount + 1
            assertEqual(tile:GetWidth(), 218, "reagent tile width 218px")
            assertEqual(tile:GetHeight(), 20, "reagent tile height 20px")
            if tile._reagent.name == "Arcanite Bar" then arcTile = tile end
            if tile._reagent.name == "Thorium Bar" then thorTile = tile end
        end
    end
    assertEqual(shownTileCount, 5, "all 5 Lionheart Helm reagents rendered as compact icon tiles")
    assertTrue(arcTile ~= nil and thorTile ~= nil, "Arcanite Bar and Thorium Bar tiles present")
    assertEqual(arcTile._iconTexture, "Interface\\Icons\\INV_Misc_StoneTablet_05", "Arcanite Bar icon texture resolved")
    assertTrue(arcTile._labelText:find("|cff22c55e12/12|r", 1, true) ~= nil, "Arcanite Bar 12/12 colored emerald green when have >= need")
    assertTrue(thorTile._labelText:find("|cff94a3b820/80|r", 1, true) ~= nil, "Thorium Bar 20/80 colored muted slate when have < need")

    resetMockEvents()
    f.auctionatorShopBtn:Click()
    assertEqual(#aucCalls.create, 1, "CreateShoppingList called once")
    assertEqual(aucCalls.create[1].caller, "zt-yellow-pages", "CreateShoppingList caller is zt-yellow-pages")
    assertEqual(aucCalls.create[1].listName, "ZT Yellow Pages: Lionheart Helm", "listName uses default prefix")
    assertEqual(#aucCalls.create[1].terms, 5, "5 exact reagent search terms passed")
    assertEqual(#aucCalls.convert, 5, "ConvertToSearchString called for each reagent")
    assertEqual(aucCalls.convert[1].opts.isExact, true, "ConvertToSearchString uses isExact=true")
    assertTrue(f.auctionatorStatusText:GetText():find("5 mats", 1, true) ~= nil, "inline status feedback updated")
    assertTrue(#mockState.chatMessages >= 1 and mockState.chatMessages[1]:find("Created Auctionator shopping list 'ZT Yellow Pages: Lionheart Helm' (5 mats)", 1, true) ~= nil, "chat confirmation printed")

    -- Verify fallback to AlterShoppingList if CreateShoppingList errors (e.g. list already exists)
    _G.Auctionator.API.v1.CreateShoppingList = function() error("already exists") end
    local okAlt, altName, altCnt = NS.CreateAuctionatorShoppingList(lhRecipe)
    assertEqual(okAlt, true, "falls back to AlterShoppingList cleanly")
    assertEqual(altName, "ZT Yellow Pages: Lionheart Helm", "AlterShoppingList list name matches")
    assertEqual(altCnt, 5, "AlterShoppingList mat count matches")
    assertEqual(#aucCalls.alter, 1, "AlterShoppingList invoked once")

    -- 4. Real Item/Spell Hyperlinks & Native GameTooltip Mouseovers
    local lhLink = NS.GetRecipeHyperlink(lhRecipe)
    assertTrue(lhLink:find("|cffa335ee|Hitem:12640:", 1, true) ~= nil, "Lionheart Helm hyperlink uses Epic color & item:12640")
    assertTrue(lhLink:find("[Lionheart Helm]", 1, true) ~= nil, "Lionheart Helm hyperlink includes name")

    -- Shift-clicking recipe row inserts real item link into chat
    resetMockEvents()
    mockState.shiftDown = true
    f.recipeRows[1]:Click("LeftButton")
    mockState.shiftDown = false
    assertEqual(#mockState.insertedLinks, 1, "Shift-clicking recipe row inserted link into chat")
    assertTrue(mockState.insertedLinks[1]:find("|Hitem:12640:", 1, true) ~= nil, "inserted real |Hitem:12640 link")

    -- Clicking Link button in bottom action bar also inserts hyperlink into chat
    resetMockEvents()
    f.linkRecipeChatBtn:Click("LeftButton")
    assertEqual(#mockState.insertedLinks, 1, "Link button inserted link into chat")

    -- Hovering Lionheart Helm row populates GameTooltip via SetItemByID + Auctionator lines
    f.recipeRows[1]:GetScript("OnEnter")(f.recipeRows[1])
    assertEqual(_G.GameTooltip.shown, true, "recipe row hover shows GameTooltip")
    assertEqual(_G.GameTooltip.itemID, 12640, "SetItemByID called with 12640")
    local sawEstMats, sawProfit, sawShiftHint = false, false, false
    for i = 1, #_G.GameTooltip.lines do
        local ln = _G.GameTooltip.lines[i]
        if ln:find("Est. Mats:", 1, true) then sawEstMats = true end
        if ln:find("Profit:", 1, true) then sawProfit = true end
        if ln:find("Shift-click to link in chat", 1, true) then sawShiftHint = true end
    end
    assertTrue(sawEstMats, "GameTooltip appended Est. Mats")
    assertTrue(sawProfit, "GameTooltip appended Profit")
    assertTrue(sawShiftHint, "GameTooltip appended Shift-click hint")
    f.recipeRows[1]:GetScript("OnLeave")(f.recipeRows[1])
    assertEqual(_G.GameTooltip.shown, false, "OnLeave hides GameTooltip")

    -- Hovering a reagent tile populates GameTooltip via SetItemByID + AH Unit & Stack price, and Shift-click links it
    assertTrue(arcTile:IsShown(), "Arcanite Bar reagent tile visible")
    arcTile:GetScript("OnEnter")(arcTile)
    assertEqual(_G.GameTooltip.shown, true, "reagent tile hover shows GameTooltip")
    assertEqual(_G.GameTooltip.itemID, 12360, "reagent tile hover calls SetItemByID(12360)")
    local sawUnitPrice = false
    for i = 1, #_G.GameTooltip.lines do
        if _G.GameTooltip.lines[i]:find("AH Unit:", 1, true) then sawUnitPrice = true end
    end
    assertTrue(sawUnitPrice, "reagent tile tooltip appended AH Unit price")
    arcTile:GetScript("OnLeave")(arcTile)

    resetMockEvents()
    mockState.shiftDown = true
    arcTile:Click("LeftButton")
    mockState.shiftDown = false
    assertEqual(#mockState.insertedLinks, 1, "Shift-clicking reagent tile inserted link into chat")
    assertTrue(mockState.insertedLinks[1]:find("|Hitem:12360:", 1, true) ~= nil, "inserted real reagent |Hitem:12360 link")

    -- Enchanting spell-only recipe (itemID == 0) uses SetSpellByID & |Henchant: link
    local crusader = NS.GetCatalogRecipe("Enchant Weapon - Crusader")
    assertTrue(crusader ~= nil and (crusader.itemID or 0) == 0 and (crusader.spellID or 0) > 0, "Crusader is spell-only catalog recipe")
    local crusaderLink = NS.GetRecipeHyperlink(crusader)
    assertTrue(crusaderLink:find("|Henchant:" .. tostring(crusader.spellID), 1, true) ~= nil, "Crusader hyperlink uses |Henchant:")
    NS.ShowRecipeTooltip(f.recipeRows[1], crusader)
    assertEqual(_G.GameTooltip.spellID, crusader.spellID, "Enchanting tooltip calls SetSpellByID")

    -- 5. Dedicated Settings Page toggles & live side effects
    assertTrue(f.settingsBtn ~= nil, "header Settings button exists")
    assertEqual(f.settingsPanel:IsShown(), false, "Settings page hidden initially")
    f.settingsBtn:Click()
    assertEqual(f.settingsPanel:IsShown(), true, "Settings page opened on click")
    assertEqual(f.centerDirPanel:IsShown(), false, "directory hidden while Settings open")
    assertTrue(f.optAuctionatorStatusText:GetText():find("Connected", 1, true) ~= nil, "Settings shows Connected status")

    -- Test Connector button
    f.optTestAuctionatorBtn:Click()
    assertTrue(f.optTestResultText:GetText():find("Connected", 1, true) ~= nil, "Test Connector reports Connected")

    -- Custom shopping list prefix
    f.optListPrefixBox:SetText("Craft: ")
    f.optSavePrefixBtn:Click()
    assertEqual(ZTYellowPagesDB.settings.shoppingListPrefix, "Craft: ", "custom shopping list prefix saved")
    local okPref, prefName = NS.CreateAuctionatorShoppingList(lhRecipe)
    assertEqual(okPref, true, "shopping list uses saved prefix")
    assertEqual(prefName, "Craft: Lionheart Helm", "list name starts with 'Craft: '")

    -- Toggle Show Active Pricing OFF
    f.optShowPrices:Click()
    assertEqual(ZTYellowPagesDB.settings.showAuctionatorPrices, false, "showAuctionatorPrices toggled OFF")
    assertTrue(f.optShowPrices:GetText():find("OFF", 1, true) ~= nil, "optShowPrices label OFF")
    assertTrue(f.selectedPricingText:GetText():find("hidden in Settings", 1, true) ~= nil, "pricing line reflects hidden setting")

    -- Toggle Auctionator Connector OFF
    f.optEnableAuctionator:Click()
    assertEqual(ZTYellowPagesDB.settings.enableAuctionator, false, "enableAuctionator toggled OFF")
    assertEqual(NS.IsAuctionatorEnabled(), false, "NS.IsAuctionatorEnabled() false when disabled")
    assertEqual(f.auctionatorShopBtn:IsEnabled(), false, "shopping list button disabled when connector OFF")
    local okDis, errDis = NS.CreateAuctionatorShoppingList(lhRecipe)
    assertEqual(okDis, false, "shopping list blocked when connector disabled")
    assertTrue(errDis:find("disabled", 1, true) ~= nil, "clear disabled error")

    -- Toggle Item/Spell Tooltips OFF -> ShowRecipeTooltip suppressed
    f.optEnableTooltips:Click()
    assertEqual(ZTYellowPagesDB.settings.enableTooltips, false, "enableTooltips toggled OFF")
    _G.GameTooltip.shown = false
    assertEqual(NS.ShowRecipeTooltip(f.recipeRows[1], lhRecipe), false, "ShowRecipeTooltip returns false when disabled")
    assertEqual(_G.GameTooltip.shown, false, "GameTooltip not shown when disabled")

    -- Toggle Minimap Button OFF/ON -> immediately hides/shows ZTYellowPagesMinimapButton!
    assertEqual(NS.MinimapButton:IsShown(), true, "Minimap button initially visible")
    f.optShowMinimap:Click()
    assertEqual(ZTYellowPagesDB.settings.showMinimap, false, "showMinimap toggled OFF")
    assertEqual(NS.MinimapButton:IsShown(), false, "ZTYellowPagesMinimapButton immediately hidden")
    f.optShowMinimap:Click()
    assertEqual(ZTYellowPagesDB.settings.showMinimap, true, "showMinimap toggled ON")
    assertEqual(NS.MinimapButton:IsShown(), true, "ZTYellowPagesMinimapButton immediately shown")

    -- Toggle Auto-Join & Passive Trade Parser
    f.optAutoJoin:Click()
    assertEqual(ZTYellowPagesDB.settings.autoJoinChannel, false, "autoJoinChannel toggled OFF")
    f.optParseTrade:Click()
    assertEqual(ZTYellowPagesDB.settings.parseTradeChat, false, "parseTradeChat toggled OFF")

    -- Close Settings returns cleanly to directory
    f.settingsCloseBtn:Click()
    assertEqual(f.settingsPanel:IsShown(), false, "Settings page closed")
    assertEqual(f.centerDirPanel:IsShown(), true, "directory restored")
    assertEqual(f.levelFilterBar:IsShown(), true, "levelFilterBar restored")

    -- Slash command /profdir settings opens Settings directly
    NS.HandleSlashCommand("settings")
    assertEqual(f.settingsPanel:IsShown(), true, "/profdir settings opens Settings page")
    f.settingsCloseBtn:Click()

    -- 6. Horizontal Quality Dropdown Filter (Legendary -> Common) on levelFilterBar
    assertTrue(f.qualityFilterBtn ~= nil and f.qualityFilterMenu ~= nil, "quality dropdown exists on levelFilterBar")
    assertEqual(#NS.QUALITY_FILTERS, 6, "6 quality filter options (All + Legendary..Common)")
    assertEqual(NS.QUALITY_FILTERS[2].key, "legendary", "Legendary is first rarity option")
    assertEqual(NS.QUALITY_FILTERS[6].key, "common", "Common is last rarity option")
    assertEqual(f.qualityFilterMenu:IsShown(), false, "quality dropdown closed initially")

    f.qualityFilterBtn:Click()
    assertEqual(f.qualityFilterMenu:IsShown(), true, "quality dropdown opens on click")

    -- Select Epic (quality == 4) -> Lionheart Helm matches, low-quality items excluded
    f.qualityOptionButtons.epic:Click()
    assertEqual(f.qualityFilterMenu:IsShown(), false, "quality dropdown closes on selection")
    assertEqual(NS.GetQualityFilter(), 4, "quality filter set to Epic (4)")
    assertTrue(f.levelResetBtn:IsShown(), "Reset button visible when quality filter is active")
    local epicRes = NS.QueryDirectory({ profession = "Blacksmithing", quality = 4 })
    assertTrue(#epicRes.recipes > 0, "Epic Blacksmithing recipes found")
    for i = 1, #epicRes.recipes do
        assertEqual(epicRes.recipes[i].quality, 4, "every Epic-filtered recipe has quality 4")
    end

    -- Select Common (quality == 1) -> only Common recipes returned
    f.qualityOptionButtons.common:Click()
    assertEqual(NS.GetQualityFilter(), 1, "quality filter set to Common (1)")
    local commonRes = NS.QueryDirectory({ profession = "Blacksmithing", quality = 1 })
    assertTrue(#commonRes.recipes > 0, "Common Blacksmithing recipes found")
    for i = 1, #commonRes.recipes do
        assertEqual(commonRes.recipes[i].quality, 1, "every Common-filtered recipe has quality 1")
    end

    -- Reset clears both Level and Quality back to 1-60 / All
    f.levelResetBtn:Click()
    assertEqual(NS.GetQualityFilter(), nil, "Reset clears quality filter back to All")
    assertEqual(f.levelResetBtn:IsShown(), false, "Reset hides after restoring defaults")
end)

runTest("16. v0.6.0: Tip Tracker (Enchants, Spikes/Kits, 1 & 2-Trade Crafts, Mail, Creations) & Private Admin-Only Telemetry", function()
    resetAddonState()
    -- Run first as a regular NON-ADMIN crafter ("Smithy") while shard admin is offline
    mockState.playerName = "Smithy"
    mockState.normalizedRealm = "ForeverNormal"
    mockState.playerFaction = "Horde"
    assertEqual(NS.IsLocalAdmin(), false, "Smithy is NOT a shard admin")

    -- 1. Classification tests
    assertEqual(NS.ClassifyTipKind("Enchant Weapon - Crusader"), "enchant", "Crusader classified as enchant")
    assertEqual(NS.ClassifyTipKind("Thorium Shield Spike"), "spike", "Thorium Shield Spike classified as spike")
    assertEqual(NS.ClassifyTipKind("Iron Counterweight"), "spike", "Iron Counterweight classified as spike")
    assertEqual(NS.ClassifyTipKind("Mithril Spurs"), "spike", "Mithril Spurs classified as spike")
    assertEqual(NS.ClassifyTipKind("Rugged Armor Kit"), "spike", "Rugged Armor Kit classified as spike")
    assertEqual(NS.ClassifyTipKind("Biznicks 247x128 Accurascope"), "spike", "Scope classified as spike")
    assertEqual(NS.ClassifyTipKind("Lionheart Helm"), "craft", "Lionheart Helm classified as craft")

    -- 2. Slot 7 Enchant tip (15g) with Whisper (via ZT-yellowpages) + legacy (via ProfDir) attribution & Cancelled trade guard
    local wEnch = NS.BuildWhisperText("Smithy-ForeverNormal", "Enchant Weapon - Crusader")
    assertTrue(wEnch:find("^/w Smithy%-ForeverNormal %[via zt%-yp%] Looking for .*Enchant Weapon %- Crusader.*in Orgrimmar, can you make this%?$", 1) ~= nil,
        "BuildWhisperText uses [via zt-yp] prefix, recipe & zone")
    NS.TipEventFrame:FireEvent("CHAT_MSG_WHISPER", "[via zt-yp] Looking for Enchant Weapon - Crusader in Orgrimmar, can you make this?", "BuyerOne-ForeverNormal")
    -- Also verify legacy (via ProfDir) whisper is recognized cleanly!
    assertEqual(NS.OnIncomingWhisper("Hey, saw you can craft Lionheart Helm (via ProfDir)", "LegacyBuyer-ForeverNormal"), true,
        "Tips.lua recognizes legacy (via ProfDir) whisper")

    -- Cancelled trade MUST NOT record tip or creation!
    mockState.trade = {
        partner = "BuyerOne",
        myGold = 0,
        targetGold = 150000,
        myItems = {},
        targetItems = {
            [7] = { name = "Dal'Rend's Sacred Charge", qty = 1, enchantment = "" },
        },
    }
    NS.TipEventFrame:FireEvent("TRADE_SHOW")
    NS.TipEventFrame:FireEvent("TRADE_TARGET_ITEM_CHANGED", 7)
    NS.TipEventFrame:FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Enchant Weapon - Crusader")
    NS.TipEventFrame:FireEvent("TRADE_CLOSED") -- Cancelled! No UI_INFO_MESSAGE ERR_TRADE_COMPLETE
    assertEqual(#ZTYellowPagesCharDB.tips, 0, "cancelled trade logs 0 tips")
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Enchant Weapon - Crusader"], nil, "cancelled trade logs 0 creations")

    -- Confirmed Slot 7 Enchant trade (+15g) -> committed on ERR_TRADE_COMPLETE!
    NS.TipEventFrame:FireEvent("TRADE_SHOW")
    NS.TipEventFrame:FireEvent("TRADE_MONEY_CHANGED")
    NS.TipEventFrame:FireEvent("TRADE_TARGET_ITEM_CHANGED", 7)
    NS.TipEventFrame:FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Enchant Weapon - Crusader")
    NS.TipEventFrame:FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    NS.TipEventFrame:FireEvent("UI_INFO_MESSAGE", 1, "Trade complete.")
    NS.TipEventFrame:FireEvent("TRADE_CLOSED")

    assertEqual(#ZTYellowPagesCharDB.tips, 1, "Slot 7 enchant committed 1 tip")
    assertEqual(ZTYellowPagesCharDB.tips[1].kind, "enchant", "tip 1 kind is enchant")
    assertEqual(ZTYellowPagesCharDB.tips[1].recipe, "Enchant Weapon - Crusader", "tip 1 recipe is Crusader")
    assertEqual(ZTYellowPagesCharDB.tips[1].tipCopper, 150000, "tip 1 amount is 15g")
    assertEqual(ZTYellowPagesCharDB.tips[1].viaProfDir, true, "tip 1 tagged viaProfDir from whisper")
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Enchant Weapon - Crusader"].count, 1, "Crusader creation count=1")
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Enchant Weapon - Crusader"].tippedCount, 1, "Crusader tippedCount=1")
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Enchant Weapon - Crusader"].totalTipCopper, 150000, "Crusader totalTipCopper=15g")

    -- 3. Slot 7 Shield Spike tip (Thorium Shield Spike + 5g) classified as "spike"
    mockState.now = mockState.now + 30
    mockState.trade = {
        partner = "TankDude",
        myGold = 0,
        targetGold = 50000,
        myItems = {},
        targetItems = {
            [7] = { name = "Draconian Deflector", qty = 1, enchantment = "" },
        },
    }
    NS.TipEventFrame:FireEvent("TRADE_SHOW")
    NS.TipEventFrame:FireEvent("TRADE_TARGET_ITEM_CHANGED", 7)
    NS.TipEventFrame:FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Thorium Shield Spike")
    NS.TipEventFrame:FireEvent("TRADE_MONEY_CHANGED")
    NS.TipEventFrame:FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    NS.TipEventFrame:FireEvent("UI_INFO_MESSAGE", 1, "Trade complete.")
    NS.TipEventFrame:FireEvent("TRADE_CLOSED")

    assertEqual(#ZTYellowPagesCharDB.tips, 2, "Slot 7 shield spike committed tip #2")
    assertEqual(ZTYellowPagesCharDB.tips[2].kind, "spike", "tip 2 kind is spike")
    assertEqual(ZTYellowPagesCharDB.tips[2].recipe, "Thorium Shield Spike", "tip 2 recipe is Thorium Shield Spike")
    assertEqual(ZTYellowPagesCharDB.tips[2].tipCopper, 50000, "tip 2 amount is 5g")
    assertEqual(ZTYellowPagesCharDB.tips[2].viaProfDir, false, "tip 2 not viaProfDir")

    -- 4. 2-Trade Upfront Tip + Delivery Session Linking (Lionheart Helm + 25g upfront in Trade 1 -> craft -> 0g delivery in Trade 2)
    mockState.now = mockState.now + 30
    -- Trade 1: customer hands over mats + 25g tip upfront
    mockState.trade = {
        partner = "WarrGuy",
        myGold = 0,
        targetGold = 250000,
        myItems = {},
        targetItems = {
            [1] = { name = "Arcanite Bar", qty = 12 },
            [2] = { name = "Thorium Bar", qty = 80 },
        },
    }
    NS.TipEventFrame:FireEvent("TRADE_SHOW")
    NS.TipEventFrame:FireEvent("TRADE_TARGET_ITEM_CHANGED", 1)
    NS.TipEventFrame:FireEvent("TRADE_MONEY_CHANGED")
    NS.TipEventFrame:FireEvent("UI_INFO_MESSAGE", 1, "Trade complete.")
    NS.TipEventFrame:FireEvent("TRADE_CLOSED")
    assertEqual(#ZTYellowPagesCharDB.tips, 2, "Trade 1 upfront mats+gold held in session until crafted delivery")

    -- Player crafts Lionheart Helm (persisted in createdByRecipe & craftedLog)
    mockState.now = mockState.now + 10
    NS.TipEventFrame:FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Lionheart Helm")
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Lionheart Helm"].count, 1, "Lionheart Helm creation recorded once")

    -- Trade 2: player delivers Lionheart Helm for 0g -> retroactively commits 25g tip!
    mockState.now = mockState.now + 10
    mockState.trade = {
        partner = "WarrGuy",
        myGold = 0,
        targetGold = 0,
        myItems = {
            [1] = { name = "Lionheart Helm", qty = 1 },
        },
        targetItems = {},
    }
    NS.TipEventFrame:FireEvent("TRADE_SHOW")
    NS.TipEventFrame:FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
    NS.TipEventFrame:FireEvent("UI_INFO_MESSAGE", 1, "Trade complete.")
    NS.TipEventFrame:FireEvent("TRADE_CLOSED")

    assertEqual(#ZTYellowPagesCharDB.tips, 3, "2-trade upfront tip retroactively committed on Lionheart Helm delivery")
    assertEqual(ZTYellowPagesCharDB.tips[3].kind, "craft", "tip 3 kind is craft")
    assertEqual(ZTYellowPagesCharDB.tips[3].recipe, "Lionheart Helm", "tip 3 recipe is Lionheart Helm")
    assertEqual(ZTYellowPagesCharDB.tips[3].tipCopper, 250000, "tip 3 amount is 25g")
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Lionheart Helm"].count, 1, "Lionheart Helm count NOT double-counted (still 1)")
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Lionheart Helm"].tippedCount, 1, "Lionheart Helm tippedCount=1")
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Lionheart Helm"].totalTipCopper, 250000, "Lionheart Helm totalTipCopper=25g")

    -- 5. Direct 1-trade crafted item + tip (Arcanite Reaper + 10g) & Free/Zero-tip craft persistence
    mockState.now = mockState.now + 20
    NS.TipEventFrame:FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Lionheart Helm") -- 2nd Lionheart Helm, zero-tip free craft!
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Lionheart Helm"].count, 2, "2nd Lionheart Helm free craft increments count to 2")
    assertEqual(ZTYellowPagesCharDB.createdByRecipe["Lionheart Helm"].tippedCount, 1, "free craft does not increment tippedCount")

    mockState.trade = {
        partner = "RogueBro",
        myGold = 0,
        targetGold = 100000,
        myItems = {
            [1] = { name = "Arcanite Reaper", qty = 1 },
        },
        targetItems = {},
    }
    NS.TipEventFrame:FireEvent("TRADE_SHOW")
    NS.TipEventFrame:FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
    NS.TipEventFrame:FireEvent("TRADE_MONEY_CHANGED")
    NS.TipEventFrame:FireEvent("UI_INFO_MESSAGE", 1, "Trade complete.")
    NS.TipEventFrame:FireEvent("TRADE_CLOSED")
    assertEqual(#ZTYellowPagesCharDB.tips, 4, "1-trade crafted item tip committed (#4)")
    assertEqual(ZTYellowPagesCharDB.tips[4].recipe, "Arcanite Reaper", "tip 4 recipe is Arcanite Reaper")
    assertEqual(ZTYellowPagesCharDB.tips[4].tipCopper, 100000, "tip 4 amount is 10g")

    -- 6. Strict False-Positive Guard: plain friend trade of 50g with NO craft/enchant/spike/whisper signal MUST NOT log!
    mockState.now = mockState.now + 20
    mockState.trade = {
        partner = "GuildFriend",
        myGold = 0,
        targetGold = 500000,
        myItems = {},
        targetItems = {},
    }
    NS.TipEventFrame:FireEvent("TRADE_SHOW")
    NS.TipEventFrame:FireEvent("TRADE_MONEY_CHANGED")
    NS.TipEventFrame:FireEvent("UI_INFO_MESSAGE", 1, "Trade complete.")
    NS.TipEventFrame:FireEvent("TRADE_CLOSED")
    assertEqual(#ZTYellowPagesCharDB.tips, 4, "plain friend 50g trade strictly ignored (still 4 tips)")

    -- 7. Mail / CoD Hook (TakeInboxMoney) + Auction House exclusion
    mockState.now = mockState.now + 20
    mockState.inbox = {
        [1] = { sender = "MailBuyer", subject = "COD Payment: Hide of the Wild", money = 80000, cod = 0 },
        [2] = { sender = "Auction House", subject = "Auction successful: Arcanite Bar", money = 300000, cod = 0 },
    }
    _G.TakeInboxMoney(1)
    _G.TakeInboxMoney(2) -- Auction House sale MUST be ignored!
    assertEqual(#ZTYellowPagesCharDB.tips, 5, "CoD mail logged (#5), Auction House mail ignored")
    assertEqual(ZTYellowPagesCharDB.tips[5].source, "mail", "tip 5 source is mail")
    assertEqual(ZTYellowPagesCharDB.tips[5].recipe, "Hide of the Wild", "tip 5 recipe extracted from COD Payment subject")
    assertEqual(ZTYellowPagesCharDB.tips[5].tipCopper, 80000, "tip 5 amount is 8g")

    -- Verify creations summary & craftedLog persistence on ZTYellowPagesCharDB
    local craftSum = NS.GetLocalCraftedSummary()
    assertEqual(craftSum.totalCreated, 6, "6 total creations persisted (Crusader + Spike + 2x Lionheart + Reaper + Hide)")
    assertEqual(craftSum.totalTipped, 5, "5 tipped creations")
    assertEqual(#ZTYellowPagesCharDB.craftedLog, 6, "craftedLog has 6 entries")
    assertEqual(craftSum.recipes[1].name, "Lionheart Helm", "Lionheart Helm is #1 most created (2x)")
    assertEqual(craftSum.recipes[1].count, 2, "Lionheart Helm count=2")
    assertEqual(craftSum.recipes[1].tippedCount, 1, "Lionheart Helm tippedCount=1")

    -- 8. STRICT PRIVACY: Verify ZERO packets sent to GUILD or CHANNEL while admin is offline, and 5 queued in pendingTipReports
    NS.FlushSendQueue()
    for i = 1, #mockState.sentMessages do
        local m = mockState.sentMessages[i]
        if m.payload:sub(1, 4) == "TIP:" then
            assertTrue(false, "TIP packet must NEVER be sent when no shard admin is online")
        end
    end
    assertEqual(#ZTYellowPagesCharDB.pendingTipReports, 5, "5 tips queued in offline FIFO pendingTipReports")

    -- Non-admin UI check: NO admin tab, NO admin view, GetAdminTipSummary unauthorized, incoming TIP: dropped!
    local fUser = NS.BuildUI(true)
    fUser:Show()
    assertTrue(fUser.tipsBtn ~= nil, "header Tips button exists")
    assertEqual(fUser.tipsTabAdminBtn, nil, "non-admin does NOT have Shard Economy (Admin) tab button")
    assertEqual(fUser.tipsAdminView, nil, "non-admin does NOT have tipsAdminView")
    local unauthSum, unauthErr = NS.GetAdminTipSummary()
    assertEqual(unauthSum, nil, "non-admin GetAdminTipSummary returns nil")
    assertEqual(unauthErr, "unauthorized", "non-admin GetAdminTipSummary returns unauthorized")
    local dropOk, dropErr = NS.HandleIncomingTipPacket("99|2000000|craft|1|50000|Lionheart Helm", "OtherCrafter-ForeverNormal")
    assertEqual(dropOk, false, "non-admin drops incoming TIP: packet")
    assertEqual(dropErr, "not_admin", "non-admin drop reason is not_admin")

    -- Open Tips panel via /profdir tips as regular user and verify My Tips displays Items Created & Tips Earned
    NS.HandleSlashCommand("tips")
    assertEqual(fUser.tipsPanel:IsShown(), true, "/profdir tips opens Tips panel")
    assertEqual(fUser.tipsMineView:IsShown(), true, "My Tips view visible")
    assertTrue(fUser.tipsMineProfDirText:GetText():find("Items Created:", 1, true) ~= nil, "My Tips displays Items Created")
    assertTrue(fUser.tipsMineEarningsText:GetText():find("All-Time:", 1, true) ~= nil, "My Tips displays All-Time earnings")

    -- Delete local false-positive tip via row X button (deletes most recent tip #5 = Mail 8g)
    local countBeforeDel = #ZTYellowPagesCharDB.tips
    fUser.tipsMineRows[1].deleteBtn:Click()
    assertEqual(#ZTYellowPagesCharDB.tips, countBeforeDel - 1, "clicking X delete button removed local tip")
    assertEqual(#ZTYellowPagesCharDB.pendingTipReports, 4, "deleted tip also pruned from pendingTipReports")
    fUser.tipsCloseBtn:Click()
    assertEqual(fUser.tipsPanel:IsShown(), false, "Tips panel closed cleanly")

    -- 9. Shard Admin comes online (sends HB:) -> pendingTipReports automatically flush STRICTLY via WHISPER!
    resetMockEvents()
    NS.ClearSendQueue()
    NS.HandleAddonMessage(NS.PREFIX, "HB:1454:0.50:0.50:abc12345:1", "CHANNEL", "Zertier-ForeverNormal")
    NS.FlushSendQueue()

    local sentTipPackets = {}
    for i = 1, #mockState.sentMessages do
        local m = mockState.sentMessages[i]
        if m.payload:sub(1, 4) == "TIP:" then
            assertEqual(m.chatType, "WHISPER", "TIP packet MUST be sent strictly via WHISPER (never GUILD/CHANNEL)")
            assertEqual(m.target, "Zertier-ForeverNormal", "TIP whisper target MUST be verified shard admin")
            assertTrue(#m.payload <= NS.MAX_PACKET_LEN, "TIP packet strictly <= 200 bytes (" .. tostring(#m.payload) .. ")")
            sentTipPackets[#sentTipPackets + 1] = m.payload
        end
    end
    assertEqual(#sentTipPackets, 4, "all 4 remaining pending tips automatically whispered to online shard admin")
    assertEqual(#ZTYellowPagesCharDB.pendingTipReports, 0, "pendingTipReports drained after flush")

    -- 10. Switch to Shard Admin ("Zertier") and receive TIP: packets from Smithy + another crafter ("Enchanta") + duplicate retransmit
    mockState.playerName = "Zertier"
    mockState.normalizedRealm = "ForeverNormal"
    mockState.playerFaction = "Horde"
    assertEqual(NS.IsLocalAdmin(), true, "Zertier is verified normal:horde shard admin")

    for i = 1, #sentTipPackets do
        local okIn = NS.HandleAddonMessage(NS.PREFIX, sentTipPackets[i], "WHISPER", "Smithy-ForeverNormal")
        assertEqual(okIn, true, "admin accepted Smithy TIP packet #" .. i)
    end
    -- Retransmit packet #1 -> MUST deduplicate by (crafter, tipId), never double-count!
    NS.HandleAddonMessage(NS.PREFIX, sentTipPackets[1], "WHISPER", "Smithy-ForeverNormal")

    -- Second crafter whispers a 20g Crusader enchant tip (via ProfDir)
    local okIn2 = NS.HandleAddonMessage(
        NS.PREFIX,
        "TIP:1|" .. tostring(mockState.now) .. "|enchant|1|200000|Enchant Weapon - Crusader",
        "WHISPER",
        "Enchanta-ForeverNormal"
    )
    assertEqual(okIn2, true, "admin accepted Enchanta TIP packet")

    local adminSum = NS.GetAdminTipSummary(mockState.now)
    assertTrue(type(adminSum) == "table", "admin gets Shard Tip Economy summary")
    assertEqual(adminSum.totalCount, 5, "5 deduplicated shard tips (4 Smithy + 1 Enchanta)")
    assertEqual(adminSum.uniqueCrafters, 2, "2 unique reporting crafters")
    -- Total = 15g + 5g + 25g + 10g (Smithy = 55g) + 20g (Enchanta) = 75g (750000c)
    assertEqual(adminSum.allTimeCopper, 750000, "exact shard total 75g")
    assertEqual(adminSum.viaProfDirCopper, 350000, "exact viaProfDir total 35g (15g + 20g)")
    assertEqual(adminSum.viaProfDirCount, 2, "2 viaProfDir tips")
    assertEqual(adminSum.byKind.craft.count, 2, "2 craft tips")
    assertEqual(adminSum.byKind.enchant.count, 2, "2 enchant tips")
    assertEqual(adminSum.byKind.spike.count, 1, "1 spike tip")
    assertEqual(adminSum.topCrafters[1].name, "Smithy", "Smithy #1 top crafter (55g)")
    assertEqual(adminSum.topCrafters[1].totalCopper, 550000, "Smithy total 55g")
    assertEqual(adminSum.topCrafters[2].name, "Enchanta", "Enchanta #2 top crafter (20g)")
    assertEqual(adminSum.topRecipes[1].recipe, "Enchant Weapon - Crusader", "Crusader #1 top recipe (35g total)")
    assertEqual(adminSum.topRecipes[1].totalCopper, 350000, "Crusader total 35g")
    assertEqual(adminSum.topRecipes[1].avgCopper, 175000, "Crusader avg 17.5g")

    -- Admin UI verification: 2-pill sub-tab switcher renders Shard Economy (Admin) cleanly
    local fAdmin = NS.BuildUI(true)
    fAdmin:Show()
    assertTrue(fAdmin.tipsTabMineBtn ~= nil and fAdmin.tipsTabAdminBtn ~= nil, "admin has My Tips + Shard Economy (Admin) tabs")
    fAdmin.tipsBtn:Click()
    assertEqual(fAdmin.tipsPanel:IsShown(), true, "admin opened Tips panel")
    fAdmin.tipsTabAdminBtn:Click()
    assertEqual(fAdmin.tipsAdminView:IsShown(), true, "Shard Economy (Admin) view visible")
    assertEqual(fAdmin.tipsMineView:IsShown(), false, "My Tips view hidden when Admin Economy tab active")
    assertTrue(fAdmin.tipsAdminCrafterLines[1]:GetText():find("Smithy", 1, true) ~= nil, "Top Crafters leaderboard renders Smithy")
    assertTrue(fAdmin.tipsAdminRecipeLines[1]:GetText():find("Crusader", 1, true) ~= nil, "Top Recipes renders Crusader")
    assertTrue(fAdmin.tipsAdminRows[1]:IsShown(), "Recent Shard Tip Feed displays rows")

    -- 11. Verify NS.BuildShardSnapshotPayload() NEVER leaks adminTips!
    local snap = NS.BuildShardSnapshotPayload(10)
    assertTrue(type(snap) == "table", "admin built signed snapshot")
    assertEqual(snap.adminTips, nil, "CRITICAL PRIVACY: BuildShardSnapshotPayload NEVER exports adminTips")
end)

runTest("17. v0.7.0: NIST SP 800-208 / RFC 8554 Pure-Lua LMS Post-Quantum Spotlights & 24/7 Zero-Trust Peer Relay", function()
    resetAddonState()

    -- 1. Official NIST FIPS 180-4 SHA-256 test vectors
    assertEqual(
        NS.SHA256(""),
        "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
        "FIPS 180-4 SHA-256 empty string"
    )
    assertEqual(
        NS.SHA256("abc"),
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
        "FIPS 180-4 SHA-256 'abc'"
    )
    assertEqual(
        NS.SHA256("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
        "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
        "FIPS 180-4 SHA-256 448-bit message"
    )
    assertEqual(#NS.SHA256Bytes("abc"), 32, "SHA256Bytes returns 32 raw bytes")

    -- 2. Strict Base64 decoder checks
    assertEqual(NS.Base64Decode("SGVsbG8="), "Hello", "Base64Decode standard")
    assertEqual(NS.Base64Decode("  SGVs \n bG8= "), "Hello", "Base64Decode strips whitespace")
    local badLen = NS.Base64Decode("abc")
    assertEqual(badLen, nil, "Base64Decode rejects invalid length")
    local badChr = NS.Base64Decode("SGVs$G8=")
    assertEqual(badChr, nil, "Base64Decode rejects invalid character")
    local badPad = NS.Base64Decode("SG=sbG8=")
    assertEqual(badPad, nil, "Base64Decode rejects misplaced padding")

    -- 3. Tamper-proof read-only NS.SPOTLIGHT_PUBLIC_KEY metatable
    local prodPubHex = "00000006000000032a7bb983e366bca81198e68ef5a6b120a055f0e4f8841bf70b28a0b904c1a2ec3eb6687cc64be300d3d7ef6b1f72065e"
    assertEqual(NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex, prodPubHex, "production 56-byte LMS public key stored")
    assertEqual(#NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex, 112, "56-byte public key = 112 hex chars")
    assertEqual(getmetatable(NS.SPOTLIGHT_PUBLIC_KEY), false, "SPOTLIGHT_PUBLIC_KEY metatable locked")
    NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex = "deadbeef"
    NS.SPOTLIGHT_PUBLIC_KEY.algorithm = "tampered"
    assertEqual(NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex, prodPubHex, "SPOTLIGHT_PUBLIC_KEY ignores writes")
    assertTrue(NS.SPOTLIGHT_PUBLIC_KEY.algorithm:find("LMS_SHA256_M32_H10", 1, true) ~= nil, "algorithm preserved")

    -- 4. Real NIST SP 800-208 / RFC 8554 test keypair & signatures generated by lms_signer.py
    local TEST_PUBKEY_HEX = "0000000600000003c35edf16c75e0aa9e720ee059b271d75ff323fdeb3526f7d1e1be566ec7f3a7652ba302cd0945e4a6f4b44e3fbd7b972"
    local TEST_BLOB_V42 = "42|2500000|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|M1~Grom-ForeverNormal~Blacksmithing~Lionheart Helm~Fast crafts~0;P~Enchanting~Vex-ForeverNormal~Crusader ready~0;N~Lionheart Helm~Blacksmithing~2000000"
    local TEST_BLOB_EXPIRED = "50|1999000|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|M1~Grom-ForeverNormal~Blacksmithing~Lionheart Helm~Expired~0"
    local TEST_BLOB_V45 = "45|2600000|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|M1~Thrall-ForeverNormal~Alchemy~Flask of the Titans~24/7 PQC~0;P~Blacksmithing~Grom-ForeverNormal~Master Smith~0;N~Flask of the Titans~Alchemy~2000000"

    local v42, exp42, sig42, entries42 = TEST_BLOB_V42:match("^(%d+)|(%d+)|([^|]+)|(.*)$")
    local t0 = os.clock()
    local vOk, leafQ = NS.VerifySignedSpotlight("normal:horde", tonumber(v42), tonumber(exp42), entries42, sig42, TEST_PUBKEY_HEX)
    local verifyMs = (os.clock() - t0) * 1000
    print(string.format("  [BENCH] Pure-Lua 5.1 NIST SP 800-208 LMS verify latency: %.2f ms (leaf q=%s)", verifyMs, tostring(leafQ)))
    assertEqual(vOk, true, "real lms_signer.py signature verifies cleanly in pure Lua 5.1")
    assertEqual(leafQ, 0, "leaf index q=0 verified")

    -- 5. Strict cryptographic rejections
    -- 5a. 1-byte tamper in player name/note
    local tamperedEntries = entries42:gsub("Fast crafts", "Fost crafts")
    local tOk1 = NS.VerifySignedSpotlight("normal:horde", tonumber(v42), tonumber(exp42), tamperedEntries, sig42, TEST_PUBKEY_HEX)
    assertEqual(tOk1, false, "1-byte tamper in note rejected")

    -- 5b. 1-byte tamper in LMS signature
    local midPos = 400
    local origChar = sig42:sub(midPos, midPos)
    local replChar = (origChar == "A") and "B" or "A"
    local tamperedSig = sig42:sub(1, midPos - 1) .. replChar .. sig42:sub(midPos + 1)
    local tOk2 = NS.VerifySignedSpotlight("normal:horde", tonumber(v42), tonumber(exp42), entries42, tamperedSig, TEST_PUBKEY_HEX)
    assertEqual(tOk2, false, "1-byte tamper in LMS signature rejected")

    -- 5c. Wrong shard (pvp:alliance vs normal:horde)
    local tOk3 = NS.VerifySignedSpotlight("pvp:alliance", tonumber(v42), tonumber(exp42), entries42, sig42, TEST_PUBKEY_HEX)
    assertEqual(tOk3, false, "wrong shard rejected")

    -- 5d. Wrong public key (real production key MUST reject test keypair signature)
    local tOk4 = NS.VerifySignedSpotlight("normal:horde", tonumber(v42), tonumber(exp42), entries42, sig42)
    assertEqual(tOk4, false, "wrong public key (production key vs test key) rejected")

    -- 5e. Expired timestamp (expires < now)
    local expOk, expErr = NS.ApplySignedSpotlightBlob(TEST_BLOB_EXPIRED, false, mockState.now, TEST_PUBKEY_HEX)
    assertEqual(expOk, false, "expired signed spotlight blob rejected")
    assertEqual(expErr, "expired", "rejection reason is expired")

    -- 6. 24/7 Zero-Trust Peer Relay (ALL 8 admins offline!)
    -- Switch local player to non-admin Peer A
    mockState.playerName = "Peera"
    assertEqual(NS.IsLocalAdmin(), false, "Peer A is NOT an admin")
    assertEqual(NS.IsAdmin("Peerb-ForeverNormal"), false, "Peer B is NOT an admin")

    -- Peer B builds SPOTSC: chunks (all <= 200B) and transmits to non-admin Peer A
    local relayPackets = NS.BuildSignedSpotlightPackets(tonumber(v42), tonumber(exp42), sig42, entries42)
    assertTrue(type(relayPackets) == "table" and #relayPackets >= 10 and #relayPackets <= 64,
        "signed spotlight chunked into valid SPOTSC count (" .. tostring(relayPackets and #relayPackets) .. ")")
    for i = 1, #relayPackets do
        assertTrue(#relayPackets[i] <= NS.MAX_PACKET_LEN, "SPOTSC chunk #" .. i .. " <= 200B (" .. #relayPackets[i] .. "B)")
        assertTrue(relayPackets[i]:sub(1, 7) == "SPOTSC:", "SPOTSC prefix on chunk #" .. i)
        local rxOk = NS.HandleAddonMessage(NS.PREFIX, relayPackets[i], "CHANNEL", "Peerb-ForeverNormal", TEST_PUBKEY_HEX)
        assertEqual(rxOk, true, "Peer A accepted SPOTSC chunk #" .. i .. " from non-admin Peer B")
    end

    -- Verify Peer A committed Main #1, Per-Prof, and New Recipes Spotlights + signedSpotBlob cache
    local shardA = NS.GetActiveShard()
    assertEqual(shardA.spotVersion, 42, "Peer A spotVersion updated to 42")
    assertTrue(type(shardA.signedSpotBlob) == "table" and shardA.signedSpotBlob.verifiedPQC == true, "Peer A cached verifiedPQC signedSpotBlob")
    local mainsA = NS.GetActiveMainSpotlights()
    assertEqual(mainsA[1].player, "Grom-ForeverNormal", "Main Spotlight #1 committed from non-admin relay")
    local profSpotA = NS.GetActiveProfessionSpotlight("Enchanting")
    assertEqual(profSpotA.player, "Vex-ForeverNormal", "Per-Prof Enchanting Spotlight committed")
    local newRecsA = NS.GetNewRecipesSpotlight(4)
    assertEqual(newRecsA[1].name, "Lionheart Helm", "New Recipes Spotlight committed")

    -- Replay version rejected (version <= spotVersion)
    local replayOk, replayErr = NS.ApplySignedSpotlightBlob(TEST_BLOB_V42, false, mockState.now, TEST_PUBKEY_HEX)
    assertEqual(replayOk, false, "replay of v42 rejected")
    assertEqual(replayErr, "stale_version", "replay rejected as stale_version")

    -- Non-admin Peer C sends REQ:0 -> non-admin Peer A relays SPOTSC: via WHISPER!
    resetMockEvents()
    NS.ClearSendQueue()
    local reqOk = NS.HandleAddonMessage(NS.PREFIX, "REQ:0", "CHANNEL", "Peerc-ForeverNormal")
    assertEqual(reqOk, true, "Peer A handled REQ:0 from Peer C")
    assertTrue(NS.GetSendQueueLength() == #relayPackets, "Peer A queued all SPOTSC chunks for Peer C")
    NS.FlushSendQueue()
    assertEqual(#mockState.sentMessages, #relayPackets, "Peer A flushed all SPOTSC whispers to Peer C")
    local whisperedChunks = {}
    for i = 1, #mockState.sentMessages do
        local m = mockState.sentMessages[i]
        assertEqual(m.chatType, "WHISPER", "relay chunk #" .. i .. " sent via WHISPER")
        assertEqual(m.target, "Peerc-ForeverNormal", "relay chunk #" .. i .. " targeted Peer C")
        assertTrue(#m.payload <= NS.MAX_PACKET_LEN, "relayed chunk #" .. i .. " <= 200B")
        whisperedChunks[i] = m.payload
    end

    -- Immediate duplicate REQ:0 from Peer C is debounced!
    NS.ClearSendQueue()
    NS.HandleAddonMessage(NS.PREFIX, "REQ:0", "CHANNEL", "Peerc-ForeverNormal")
    assertEqual(NS.GetSendQueueLength(), 0, "duplicate REQ:0 from Peer C debounced")

    -- Peer B tampers 1 byte in a relayed SPOTSC chunk -> fresh Peer C mathematically drops it!
    resetAddonState()
    mockState.playerName = "Peerc"
    local tamperedChunks = {}
    for i = 1, #whisperedChunks do
        tamperedChunks[i] = whisperedChunks[i]
    end
    local lastIdx = #tamperedChunks
    tamperedChunks[lastIdx] = tamperedChunks[lastIdx]:gsub("Fast crafts", "Hacked note")
    if tamperedChunks[lastIdx] == whisperedChunks[lastIdx] then
        -- Fallback: flip 1 char inside chunk #2 (in the signature)
        local c2 = tamperedChunks[2]
        local ch = c2:sub(30, 30)
        tamperedChunks[2] = c2:sub(1, 29) .. ((ch == "A") and "B" or "A") .. c2:sub(31)
    end
    local lastResult = nil
    for i = 1, #tamperedChunks do
        lastResult = NS.HandleAddonMessage(NS.PREFIX, tamperedChunks[i], "WHISPER", "Peerb-ForeverNormal", TEST_PUBKEY_HEX)
    end
    assertEqual(lastResult, false, "Peer C mathematically dropped 1-byte tampered SPOTSC relay")
    assertEqual(NS.GetActiveShard().spotVersion, 0, "Peer C spotVersion untouched after tampered relay")
    assertEqual(NS.GetActiveMainSpotlights()[1], nil, "Peer C Main Spotlight untouched after tampered relay")

    -- 7. Production default NS.REQUIRE_SIGNED_SPOTLIGHTS == true blocks unsigned SPOT:/SPOTC: even from admin!
    assertEqual(NS.REQUIRE_SIGNED_SPOTLIGHTS, true, "production default has REQUIRE_SIGNED_SPOTLIGHTS=true")
    local blockedAdminSpot = NS.HandleAddonMessage(
        NS.PREFIX,
        "SPOT:99|M1~Zertier-ForeverNormal~Blacksmithing~Lionheart Helm~Unsigned~0",
        "GUILD",
        "Zertier-ForeverNormal"
    )
    assertEqual(blockedAdminSpot, false, "REQUIRE_SIGNED_SPOTLIGHTS=true blocks unsigned SPOT: even from admin")
    local blockedAdminSpotC = NS.HandleAddonMessage(
        NS.PREFIX,
        "SPOTC:99:1:1|M1~Zertier-ForeverNormal~Blacksmithing~Lionheart Helm~Unsigned~0",
        "GUILD",
        "Zertier-ForeverNormal"
    )
    assertEqual(blockedAdminSpotC, false, "REQUIRE_SIGNED_SPOTLIGHTS=true blocks unsigned SPOTC: even from admin")

    -- 8. End-to-end /profdir spot signed <blob> + UI PQC indicators + Admin panel controls
    mockState.playerName = "Zertier"
    local fAdmin = NS.BuildUI(true)
    fAdmin:Show()
    assertTrue(fAdmin.adminSignedBlobBox ~= nil, "Admin panel has adminSignedBlobBox")
    assertTrue(fAdmin.adminSignedApplyBtn ~= nil, "Admin panel has adminSignedApplyBtn")
    assertTrue(fAdmin.adminPqcStatusText ~= nil, "Admin panel has adminPqcStatusText")
    assertTrue(fAdmin.newRecipesCard.pqcBadge ~= nil, "Right column has PQC badge")

    NS.ClearSendQueue()
    resetMockEvents()
    local slashOk, slashVer, slashPkts = NS.HandleSlashCommand("spot signed " .. TEST_BLOB_V45, TEST_PUBKEY_HEX)
    assertEqual(slashOk, true, "/profdir spot signed succeeded")
    assertEqual(slashVer, 45, "/profdir spot signed committed v45")
    assertTrue(slashPkts >= 10, "/profdir spot signed queued SPOTSC broadcast chunks")
    NS.FlushSendQueue()
    assertTrue(#mockState.sentMessages >= slashPkts, "SPOTSC broadcast flushed")
    assertEqual(NS.GetActiveMainSpotlights()[1].player, "Thrall-ForeverNormal", "Main #1 updated to Thrall")
    assertEqual(NS.GetActiveProfessionSpotlight("Blacksmithing").player, "Grom-ForeverNormal", "Blacksmithing prof spotlight updated to Grom")
    assertEqual(NS.GetNewRecipesSpotlight(4)[1].name, "Flask of the Titans", "New Recipes updated to Flask of the Titans")
    assertEqual(fAdmin.newRecipesCard.pqcBadge:IsShown(), true, "PQC badge shown when signedSpotBlob active")
    assertTrue(fAdmin.adminPqcStatusText:GetText():find("PQC Verified", 1, true) ~= nil, "Admin PQC status shows PQC Verified")

    -- 9. Regular recipes, heartbeats & Trade chat remain completely unencumbered (Spotlights ONLY!)
    local hbOk = NS.HandleAddonMessage(NS.PREFIX, "HB:1454:0.4200:0.6100:abcd1234:1", "CHANNEL", "RegularJoe-ForeverNormal")
    assertEqual(hbOk, true, "regular HB: still accepted without LMS signature")
    local recOk = NS.HandleAddonMessage(NS.PREFIX, "REC:Blacksmithing^Arcanite Reaper", "CHANNEL", "RegularJoe-ForeverNormal")
    assertEqual(recOk, true, "regular REC: still accepted without LMS signature")
    assertTrue(NS.GetActiveShard().crafters["regularjoe-forevernormal"].recipes["Arcanite Reaper"] == true, "regular recipe stored cleanly")
end)

runTest("18. v0.8.0: Scalable Player A -> B -> C Transitive Relay, Base62 CREC, Trickle DCLAIM, Adaptive HB & Cross-Guild Epidemic Relay", function()
    resetAddonState()
    assertEqual(NS.REQUIRE_SIGNED_SPOTLIGHTS, true, "strict NIST PQC Spotlight default active in v0.8.0")

    local TEST_PUBKEY_HEX = "0000000600000003c35edf16c75e0aa9e720ee059b271d75ff323fdeb3526f7d1e1be566ec7f3a7652ba302cd0945e4a6f4b44e3fbd7b972"
    local TEST_BLOB_V42 = "42|2500000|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|M1~Grom-ForeverNormal~Blacksmithing~Lionheart Helm~Fast crafts~0;P~Enchanting~Vex-ForeverNormal~Crusader ready~0;N~Lionheart Helm~Blacksmithing~2000000"
    local TEST_BLOB_V45 = "45|2600000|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|M1~Thrall-ForeverNormal~Alchemy~Flask of the Titans~24/7 PQC~0;P~Blacksmithing~Grom-ForeverNormal~Master Smith~0;N~Flask of the Titans~Alchemy~2000000"

    -- 1. Bidirectional Catalog ID Lookup + Base62 Fixed-2-Char Codec Roundtrip
    local testIds = { 1, 62, 500, 2376 }
    local enc = NS.EncodeCatalogIds(testIds)
    assertEqual(#enc, 8, "4 catalog IDs encode to exact 8 Base62 ASCII chars")
    local dec = NS.DecodeCatalogIds(enc)
    assertEqual(#dec, 4, "Base62 decoded 4 IDs")
    for i = 1, #testIds do
        assertEqual(dec[i], testIds[i], "Base62 roundtrip ID #" .. i)
        local catRec = NS.GetCatalogRecipeById(testIds[i])
        assertTrue(catRec ~= nil and catRec.catalogId == testIds[i], "GetCatalogRecipeById(" .. testIds[i] .. ") valid")
        assertEqual(NS.GetCatalogIdByName(catRec.name), testIds[i], "GetCatalogIdByName roundtrip for ID " .. testIds[i])
    end

    -- 2. Pack 65 catalog recipes into ONE SINGLE <=200B CREC: packet + custom fallback CRECN: + auto reagent hydration!
    local _, catList = NS.BuildCatalogIndex()
    local bigCrafterRecipes = {}
    local pickedNames = {}
    for i = 1, 65 do
        local cname = catList[i].name
        bigCrafterRecipes[cname] = true
        pickedNames[i] = cname
    end
    bigCrafterRecipes["Custom Guild Brew"] = true
    bigCrafterRecipes["Secret Anvil Polish"] = true

    local compactPkts = NS.BuildCompactCrafterPackets("Bigsmith-ForeverNormal", {
        lastSeen = mockState.now - 10,
        recipes = bigCrafterRecipes,
    })
    local crecPkts, crecnPkts = {}, {}
    for i = 1, #compactPkts do
        assertTrue(#compactPkts[i] <= NS.MAX_PACKET_LEN, "compact packet #" .. i .. " <= 200B (" .. #compactPkts[i] .. "B)")
        if compactPkts[i]:sub(1, 5) == "CREC:" then
            crecPkts[#crecPkts + 1] = compactPkts[i]
        elseif compactPkts[i]:sub(1, 6) == "CRECN:" then
            crecnPkts[#crecnPkts + 1] = compactPkts[i]
        end
    end
    assertEqual(#crecPkts, 1, "all 65 catalog recipes packed into ONE single <=200B CREC: packet!")
    assertEqual(#crecnPkts, 1, "2 custom non-catalog recipes packed into 1 CRECN: fallback packet")

    -- Feed both packets to a fresh peer and verify ZERO MAT: packets needed for full reagent hydration
    mockState.playerName = "FreshReceiver"
    for i = 1, #compactPkts do
        local okRx = NS.HandleAddonMessage(NS.PREFIX, compactPkts[i], "WHISPER", "Relayer-ForeverNormal")
        assertEqual(okRx, true, "receiver accepted compact packet #" .. i)
    end
    local rxShard = NS.GetActiveShard()
    local rxCrafter = rxShard.crafters["bigsmith-forevernormal"]
    assertTrue(type(rxCrafter) == "table", "relayed crafter created")
    assertEqual(rxCrafter.online, false, "relayed crafter defaults to offline (grey dot)")
    local rxCount = 0
    for _ in pairs(rxCrafter.recipes) do rxCount = rxCount + 1 end
    assertEqual(rxCount, 67, "all 65 catalog + 2 custom recipes hydrated")
    local sampleCatRec = rxShard.recipes[pickedNames[1]]
    assertTrue(type(sampleCatRec) == "table" and type(sampleCatRec.reagents) == "table" and #sampleCatRec.reagents > 0,
        "CREC automatically hydrated full reagents from RecipesCatalog without MAT: packets")
    assertTrue(sampleCatRec.spellID ~= nil and sampleCatRec.effectiveLevel ~= nil,
        "CREC automatically hydrated spellID and effectiveLevel from RecipesCatalog")
    assertTrue(rxCrafter.recipes["Custom Guild Brew"] == true and rxCrafter.recipes["Secret Anvil Polish"] == true,
        "CRECN custom non-catalog recipes hydrated")

    -- 3. End-to-End Player A -> Player B -> Player C Offline Relay (Player A & ALL 8 Admins offline!)
    resetAddonState()
    mockState.playerName = "Playerb"
    assertEqual(NS.IsLocalAdmin(), false, "Player B is NOT an admin")
    assertEqual(NS.IsAdmin("Playera-ForeverNormal"), false, "Player A is NOT an admin")
    assertEqual(NS.IsAdmin("Playerc-ForeverNormal"), false, "Player C is NOT an admin")

    -- Player A scans/syncs Lionheart Helm & Arcanite Reaper to Player B, then logs out (BYE:)
    NS.HandleAddonMessage(NS.PREFIX, "REC:Blacksmithing^Lionheart Helm|Arcanite Reaper", "CHANNEL", "Playera-ForeverNormal")
    assertEqual(NS.GetCrafterStatus(NS.GetActiveShard().crafters["playera-forevernormal"]), "online", "Player A online before logout")
    NS.HandleAddonMessage(NS.PREFIX, "BYE:", "CHANNEL", "Playera-ForeverNormal")
    assertEqual(NS.GetActiveShard().crafters["playera-forevernormal"].online, false, "Player A marked offline in Player B DB after BYE")

    -- Player B ALSO sees a local Trade-chat crafter ("Localtrader") -> MUST NEVER be relayed to Player C!
    assertEqual(NS.ParseTradeMessage("LFW crafting |Hitem:12640:0:0:0|h[Lionheart Helm]|h your mats", "Localtrader-ForeverNormal", "Trade - City"), true,
        "Player B captured local Trade crafter")
    assertEqual(NS.GetActiveShard().crafters["localtrader-forevernormal"].localOnly, true, "Localtrader marked localOnly = true")

    -- Player B also holds verified NIST PQC Spotlight v42 (received over CHANNEL while all 8 admins are offline)
    local v42, exp42, sig42, entries42 = TEST_BLOB_V42:match("^(%d+)|(%d+)|([^|]+)|(.*)$")
    local spotChunksV42 = NS.BuildSignedSpotlightPackets(tonumber(v42), tonumber(exp42), sig42, entries42)
    for i = 1, #spotChunksV42 do
        assertEqual(NS.HandleAddonMessage(NS.PREFIX, spotChunksV42[i], "CHANNEL", "Somepeer-ForeverNormal", TEST_PUBKEY_HEX), true,
            "Player B accepted verified SPOTSC chunk #" .. i)
    end
    assertEqual(NS.GetActiveShard().spotVersion, 42, "Player B holds verified NIST PQC Spotlight v42")

    -- Brand-new Player C (0 crafters, 0 spotlights) broadcasts DREQ:0:0
    resetMockEvents()
    NS.ClearSendQueue()
    local dreqOk = NS.HandleAddonMessage(NS.PREFIX, "DREQ:0:0", "CHANNEL", "Playerc-ForeverNormal")
    assertEqual(dreqOk, true, "Player B handled DREQ:0:0 from Player C")
    assertEqual(NS.GetPendingDirectoryReplyCount(), 1, "Player B scheduled 1 Trickle directory reply for Player C")

    -- Duplicate DREQ:0:0 from Player C within 60s is debounced
    NS.HandleAddonMessage(NS.PREFIX, "DREQ:0:0", "CHANNEL", "Playerc-ForeverNormal")
    assertEqual(NS.GetPendingDirectoryReplyCount(), 1, "duplicate DREQ from Player C within 60s debounced")

    -- Player B wins Trickle timer -> broadcasts DCLAIM:playerc-forevernormal + whispers CREC: & SPOTSC: to Player C!
    local execOk, queuedForC = NS.ExecutePendingDirectoryReply("playerc-forevernormal")
    assertEqual(execOk, true, "Player B executed Trickle directory reply for Player C")
    assertTrue(queuedForC >= (#spotChunksV42 + 2), "queued DCLAIM + SPOTSC chunks + CREC packet(s)")
    assertEqual(NS.GetPendingDirectoryReplyCount(), 0, "pending reply cleared after execution")
    NS.FlushSendQueue()

    local sawDclaim = false
    local whispersForC = {}
    local sawCrecToC = false
    local sawSpotscToC = false
    for i = 1, #mockState.sentMessages do
        local m = mockState.sentMessages[i]
        assertTrue(#m.payload <= NS.MAX_PACKET_LEN, "relayed packet #" .. i .. " <= 200B")
        if m.payload == "DCLAIM:playerc-forevernormal" then
            sawDclaim = true
        elseif m.chatType == "WHISPER" and m.target == "Playerc-ForeverNormal" then
            whispersForC[#whispersForC + 1] = m.payload
            if m.payload:sub(1, 5) == "CREC:" then sawCrecToC = true end
            if m.payload:sub(1, 7) == "SPOTSC:" then sawSpotscToC = true end
        end
    end
    assertTrue(sawDclaim, "Player B broadcast DCLAIM:playerc-forevernormal")
    assertTrue(sawCrecToC, "Player B whispered compact CREC: with Player A offline recipes")
    assertTrue(sawSpotscToC, "Player B whispered verified NIST PQC SPOTSC: chunks")

    -- Switch to brand-new Player C (0 crafters, 0 spotlights) and verify DREQ format + delivery!
    resetAddonState()
    mockState.playerName = "Playerc"
    local dSent, dPayload = NS.SendDirectorySyncRequest(true)
    assertEqual(dSent, true, "Player C SendDirectorySyncRequest succeeded")
    assertEqual(dPayload, "DREQ:0:0", "fresh Player C emits DREQ:0:0")
    NS.ClearSendQueue()

    for i = 1, #whispersForC do
        local okC = NS.HandleAddonMessage(NS.PREFIX, whispersForC[i], "WHISPER", "Playerb-ForeverNormal", TEST_PUBKEY_HEX)
        assertEqual(okC, true, "Player C accepted whispered relay packet #" .. i)
    end

    local shardC = NS.GetActiveShard()
    local playerAOnC = shardC.crafters["playera-forevernormal"]
    assertTrue(type(playerAOnC) == "table", "Player C received offline Player A from Player B")
    assertEqual(shardC.crafters["localtrader-forevernormal"], nil, "STRICT PRIVACY: Player B's Trade/localOnly crafter was NEVER relayed to Player C")
    assertEqual(playerAOnC.recipes["Lionheart Helm"], true, "Player C has Player A Lionheart Helm")
    assertEqual(playerAOnC.recipes["Arcanite Reaper"], true, "Player C has Player A Arcanite Reaper")
    assertEqual(NS.GetCrafterStatus(playerAOnC), "offline", "Player C shows Player A as Offline (grey dot)")

    -- Verify full reagent hydration (Thorium Bar & Arcanite Bar) on Player C with ZERO MAT: packets
    local lhMats = shardC.recipes["Lionheart Helm"] and shardC.recipes["Lionheart Helm"].reagents or {}
    local arMats = shardC.recipes["Arcanite Reaper"] and shardC.recipes["Arcanite Reaper"].reagents or {}
    local sawThorium, sawArcaniteLH, sawArcaniteAR = false, false, false
    for i = 1, #lhMats do
        if lhMats[i].name == "Thorium Bar" then sawThorium = true end
        if lhMats[i].name == "Arcanite Bar" then sawArcaniteLH = true end
    end
    for i = 1, #arMats do
        if arMats[i].name == "Arcanite Bar" then sawArcaniteAR = true end
    end
    assertTrue(sawThorium and sawArcaniteLH and sawArcaniteAR,
        "Player C hydrated Thorium Bar & Arcanite Bar locally from RecipesCatalog")
    assertEqual(shardC.spotVersion, 42, "Player C received verified NIST PQC Spotlight v42")
    assertEqual(NS.GetActiveMainSpotlights()[1].player, "Grom-ForeverNormal", "Player C Main Spotlight #1 matches PQC blob")

    -- 4. Trickle DCLAIM: Storm Suppression (Peer B2 stays completely silent when Peer B1 claims Player C!)
    resetAddonState()
    mockState.playerName = "Peerb2"
    NS.HandleAddonMessage(NS.PREFIX, "REC:Blacksmithing^Lionheart Helm", "CHANNEL", "Playera-ForeverNormal")
    resetMockEvents()
    NS.ClearSendQueue()
    mockState.afterTimers = {}

    NS.HandleAddonMessage(NS.PREFIX, "DREQ:0:0", "CHANNEL", "Playerc-ForeverNormal")
    assertEqual(NS.GetPendingDirectoryReplyCount(), 1, "Peer B2 scheduled pending reply for Player C")
    -- Peer B1 broadcasts DCLAIM:playerc-forevernormal first!
    NS.HandleAddonMessage(NS.PREFIX, "DCLAIM:playerc-forevernormal", "CHANNEL", "Peerb1-ForeverNormal")
    assertEqual(NS.GetPendingDirectoryReplyCount(), 0, "Peer B2 immediately cancelled pending reply on DCLAIM")
    -- Even if old timers fire, ZERO packets are queued or sent!
    for i = 1, #mockState.afterTimers do
        if type(mockState.afterTimers[i].callback) == "function" then
            mockState.afterTimers[i].callback()
        end
    end
    assertEqual(NS.GetSendQueueLength(), 0, "cancelled Trickle timer queued 0 packets")
    assertEqual(NS.ExecutePendingDirectoryReply("playerc-forevernormal"), false, "no pending reply remains on Peer B2")

    -- 5. Adaptive Heartbeat Scaling & Effective Online Window
    resetAddonState()
    assertEqual(NS.GetAdaptiveHeartbeatInterval(10), 300, "<50 peers -> 300s heartbeat")
    assertEqual(NS.GetAdaptiveHeartbeatInterval(100), 600, "100 peers -> 600s heartbeat")
    assertEqual(NS.GetAdaptiveHeartbeatInterval(300), 900, "300 peers -> 900s heartbeat")
    assertEqual(NS.GetEffectiveOnlineWindow(10), 660, "<50 peers -> 660s online window")
    assertEqual(NS.GetEffectiveOnlineWindow(100), 1320, "100 peers -> 1320s online window")
    assertEqual(NS.GetEffectiveOnlineWindow(300), 1980, "300 peers -> 1980s online window")

    -- Feed 60 live peer heartbeats -> active peer tracker automatically scales interval to 600s & window to 1320s
    for i = 1, 60 do
        NS.HandleAddonMessage(NS.PREFIX, "HB:1454:0.5000:0.5000", "CHANNEL", "Livepeer" .. i .. "-ForeverNormal")
    end
    assertEqual(NS.GetActivePeerCount(), 60, "active peer tracker counted 60 live peers")
    assertEqual(NS.GetAdaptiveHeartbeatInterval(), 600, "live 60 peers scaled heartbeat to 600s")
    assertEqual(NS.GetEffectiveOnlineWindow(), 1320, "live 60 peers scaled online window to 1320s")
    local livePeer1 = NS.GetActiveShard().crafters["livepeer1-forevernormal"]
    -- At +1000s (> 600s default, <= 1320s adaptive window), Livepeer1 stays online!
    assertEqual(NS.GetCrafterStatus(livePeer1, mockState.now + 1000), "online",
        "UI.GetCrafterStatus uses adaptive GetEffectiveOnlineWindow (online at 1000s <= 1320s)")
    -- After 1200s TTL passes, stale peers prune cleanly and heartbeat returns to 300s
    mockState.now = mockState.now + 1300
    assertEqual(NS.GetActivePeerCount(), 0, "stale peers older than 1200s pruned")
    assertEqual(NS.GetAdaptiveHeartbeatInterval(), 300, "heartbeat scales back down to 300s when quiet")

    -- 6. Cross-Guild Epidemic Spotlight Relay & Guildmate Suppression
    -- 6a. Suppression: receive SPOTSC v42 over CHANNEL -> schedules guild relay -> guildmate sends SPOTSC v42 over GUILD -> cancels!
    resetAddonState()
    mockState.playerName = "Guildpeer1"
    mockState.inGuild = true
    for i = 1, #spotChunksV42 do
        NS.HandleAddonMessage(NS.PREFIX, spotChunksV42[i], "CHANNEL", "Outsiderealm-ForeverNormal", TEST_PUBKEY_HEX)
    end
    local pendingGuild1 = NS.GetPendingGuildSpotRelay()
    assertTrue(pendingGuild1 ~= nil and pendingGuild1.version == 42, "CHANNEL SPOTSC v42 scheduled pending guild relay")
    assertTrue(pendingGuild1.delay >= 2.0 and pendingGuild1.delay <= 6.0, "guild relay Trickle delay in [2.0, 6.0]s")

    -- Guildmate broadcasts chunk 1 of v42 over GUILD before our timer fires -> immediately cancels our pending relay!
    NS.HandleAddonMessage(NS.PREFIX, spotChunksV42[1], "GUILD", "Fastguildmate-ForeverNormal", TEST_PUBKEY_HEX)
    assertEqual(NS.GetPendingGuildSpotRelay(), nil, "guildmate SPOTSC over GUILD immediately cancelled pending guild relay")
    NS.ClearSendQueue()
    assertEqual(NS.ExecutePendingGuildSpotRelay(), false, "no guild relay executes after guildmate suppression")
    assertEqual(NS.GetSendQueueLength(), 0, "0 duplicate guild SPOTSC chunks queued")

    -- 6b. Epidemic Relay Once-Per-Version: receive SPOTSC v45 over WHISPER -> executes once strictly to GUILD!
    local v45, exp45, sig45, entries45 = TEST_BLOB_V45:match("^(%d+)|(%d+)|([^|]+)|(.*)$")
    local spotChunksV45 = NS.BuildSignedSpotlightPackets(tonumber(v45), tonumber(exp45), sig45, entries45)
    for i = 1, #spotChunksV45 do
        NS.HandleAddonMessage(NS.PREFIX, spotChunksV45[i], "WHISPER", "Whisperpeer-ForeverNormal", TEST_PUBKEY_HEX)
    end
    local pendingGuild2 = NS.GetPendingGuildSpotRelay()
    assertTrue(pendingGuild2 ~= nil and pendingGuild2.version == 45, "WHISPER SPOTSC v45 scheduled pending guild relay")
    resetMockEvents()
    NS.ClearSendQueue()
    local gOk, gPkts = NS.ExecutePendingGuildSpotRelay()
    assertEqual(gOk, true, "ExecutePendingGuildSpotRelay succeeded")
    assertEqual(gPkts, #spotChunksV45, "queued all SPOTSC v45 chunks for GUILD")
    assertEqual(NS.GetPendingGuildSpotRelay(), nil, "pending guild relay cleared after firing")
    NS.FlushSendQueue()
    assertEqual(#mockState.sentMessages, #spotChunksV45, "flushed all guild relay SPOTSC chunks")
    for i = 1, #mockState.sentMessages do
        assertEqual(mockState.sentMessages[i].chatType, "GUILD", "epidemic relay chunk #" .. i .. " sent ONLY to GUILD")
        assertTrue(mockState.sentMessages[i].payload:sub(1, 7) == "SPOTSC:", "epidemic relay chunk #" .. i .. " is SPOTSC:")
    end
    -- Calling ExecutePendingGuildSpotRelay again never repeats!
    assertEqual(NS.ExecutePendingGuildSpotRelay(), false, "guild relay is strictly once-per-version")

    -- 7. Anti-Clobber Guard, MAX_RELAY_CRAFTERS = 25 Cap & MAX_SEND_QUEUE = 120 Safety
    resetAddonState()
    mockState.playerName = "Guardpeer"
    local gShard = NS.GetActiveShard()
    -- Fresh online crafter at mockState.now
    NS.HandleAddonMessage(NS.PREFIX, "HB:1454:0.5000:0.5000", "CHANNEL", "Freshsmith-ForeverNormal")
    NS.HandleAddonMessage(NS.PREFIX, "REC:Blacksmithing^Lionheart Helm", "CHANNEL", "Freshsmith-ForeverNormal")
    assertEqual(gShard.crafters["freshsmith-forevernormal"].online, true, "Freshsmith online before stale CREC")
    assertEqual(gShard.crafters["freshsmith-forevernormal"].lastSeen, mockState.now, "Freshsmith has fresh lastSeen")

    -- Stale CREC with older timestamp (now - 500) carrying a different recipe MUST NOT clobber Freshsmith!
    local staleId = NS.GetCatalogIdByName("Arcanite Reaper")
    local stalePkt = "CREC:freshsmith-forevernormal|" .. tostring(mockState.now - 500) .. "|" .. NS.EncodeCatalogIds({ staleId })
    NS.HandleAddonMessage(NS.PREFIX, stalePkt, "WHISPER", "Oldrelayer-ForeverNormal")
    assertEqual(gShard.crafters["freshsmith-forevernormal"].online, true, "anti-clobber: Freshsmith stays online")
    assertEqual(gShard.crafters["freshsmith-forevernormal"].lastSeen, mockState.now, "anti-clobber: lastSeen preserved")
    assertEqual(gShard.crafters["freshsmith-forevernormal"].recipes["Arcanite Reaper"], nil, "anti-clobber: stale CREC did not overwrite fresher crafter")

    -- MAX_RELAY_CRAFTERS = 25: populate 40 crafters with staggered lastSeen and verify only top 25 freshest are relayed
    resetAddonState()
    mockState.playerName = "Richpeer"
    local rShard = NS.GetActiveShard()
    local lhId = NS.GetCatalogIdByName("Lionheart Helm")
    assertTrue(lhId ~= nil, "Lionheart Helm catalogId exists")
    for i = 1, 40 do
        local cname = string.format("crafter%02d-forevernormal", i)
        rShard.crafters[cname] = {
            source = "addon",
            online = false,
            lastSeen = mockState.now - (41 - i) * 10, -- crafter40 is freshest, crafter01 is oldest
            recipes = { ["Lionheart Helm"] = true },
            professions = { Blacksmithing = true },
            profession = "Blacksmithing",
        }
    end
    resetMockEvents()
    NS.ClearSendQueue()
    NS.HandleAddonMessage(NS.PREFIX, "DREQ:0:0", "CHANNEL", "Newbie-ForeverNormal")
    assertEqual(NS.GetPendingDirectoryReplyCount(), 1, "Richpeer scheduled reply for Newbie")
    NS.ExecutePendingDirectoryReply("newbie-forevernormal")
    NS.FlushSendQueue()
    local relayedCrafters = {}
    local relayedCount = 0
    for i = 1, #mockState.sentMessages do
        local m = mockState.sentMessages[i]
        if m.chatType == "WHISPER" and m.target == "Newbie-ForeverNormal" and m.payload:sub(1, 5) == "CREC:" then
            local cn = m.payload:match("^CREC:([^|]+)|")
            if cn and not relayedCrafters[cn] then
                relayedCrafters[cn] = true
                relayedCount = relayedCount + 1
            end
        end
    end
    assertEqual(relayedCount, 25, "DREQ relay strictly capped to MAX_RELAY_CRAFTERS = 25 crafters")
    assertEqual(relayedCrafters["crafter40-forevernormal"], true, "freshest crafter40 included in relay batch")
    assertEqual(relayedCrafters["crafter16-forevernormal"], true, "25th freshest crafter16 included in relay batch")
    assertEqual(relayedCrafters["crafter15-forevernormal"], nil, "26th crafter15 excluded by 25-crafter cap")
    assertEqual(relayedCrafters["crafter01-forevernormal"], nil, "oldest crafter01 excluded by 25-crafter cap")

    -- MAX_SEND_QUEUE = 120 cap + high-priority HB:/DCLAIM: never dropped!
    resetMockEvents()
    NS.ClearSendQueue()
    local sampleB62 = NS.EncodeCatalogIds({ lhId })
    for i = 1, 150 do
        NS.EnqueuePacket("CREC:spam" .. i .. "-forevernormal|2000000|" .. sampleB62, "WHISPER", "Target-ForeverNormal", "SPAM:" .. i)
    end
    assertEqual(NS.GetSendQueueLength(), 120, "send queue strictly capped at MAX_SEND_QUEUE = 120")

    -- High-priority HB: and DCLAIM: succeed even when queue is at 120, keeping queue <= 120, with DCLAIM: at front!
    local hbQueued = NS.EnqueuePacket("HB:1454:0.5000:0.5000:abcd1234:1", "GUILD", nil, "HB")
    local dcQueued = NS.EnqueuePacket("DCLAIM:priority-forevernormal", "GUILD", nil, "DCLAIM:priority-forevernormal")
    assertEqual(hbQueued, true, "high-priority HB: accepted even when queue saturated at 120")
    assertEqual(dcQueued, true, "high-priority DCLAIM: accepted even when queue saturated at 120")
    assertEqual(NS.GetSendQueueLength(), 120, "send queue remains strictly <= 120 after high-priority eviction")
    NS.FlushSendQueue(1)
    assertEqual(mockState.sentMessages[1].payload, "DCLAIM:priority-forevernormal", "DCLAIM: jumps to head of queue to suppress storms immediately")

    -- 8. Invisible Background ZTYellowPages Channel + PARTY/RAID Bonus Transport
    resetAddonState()
    assertEqual(NS.ShouldSuppressChannelMessage("ZTYellowPages"), true, "suppresses exact ZTYellowPages")
    assertEqual(NS.ShouldSuppressChannelMessage("ztyellowpages"), true, "suppresses case-insensitive ztyellowpages")
    assertEqual(NS.ShouldSuppressChannelMessage("4. ZTYellowPages"), true, "suppresses numbered ZTYellowPages channel string")
    assertEqual(NS.ShouldSuppressChannelMessage("Trade - City"), false, "NEVER suppresses Trade - City")
    assertEqual(NS.ShouldSuppressChannelMessage("General"), false, "NEVER suppresses General")

    local removedChannels = {}
    local addedFilters = {}
    _G.NUM_CHAT_WINDOWS = 3
    _G.ChatFrame1 = { _name = "ChatFrame1" }
    _G.ChatFrame2 = { _name = "ChatFrame2" }
    _G.ChatFrame3 = { _name = "ChatFrame3" }
    _G.ChatFrame_RemoveChannel = function(frame, chName)
        removedChannels[#removedChannels + 1] = { frame = frame._name, ch = chName }
    end
    _G.ChatFrame_AddMessageEventFilter = function(ev, fn)
        addedFilters[ev] = fn
    end

    NS.SilenceDirectoryChannel()
    assertEqual(#removedChannels, 3, "ChatFrame_RemoveChannel called across all ChatFrame1..NUM_CHAT_WINDOWS")
    assertEqual(removedChannels[1].ch, "ZTYellowPages", "removed ZTYellowPages from ChatFrame1")
    assertTrue(type(addedFilters["CHAT_MSG_CHANNEL_JOIN"]) == "function", "installed CHAT_MSG_CHANNEL_JOIN filter")
    assertTrue(type(addedFilters["CHAT_MSG_CHANNEL_LEAVE"]) == "function", "installed CHAT_MSG_CHANNEL_LEAVE filter")
    assertTrue(type(addedFilters["CHAT_MSG_CHANNEL_NOTICE"]) == "function", "installed CHAT_MSG_CHANNEL_NOTICE filter")
    assertTrue(type(addedFilters["CHAT_MSG_CHANNEL_NOTICE_USER"]) == "function", "installed CHAT_MSG_CHANNEL_NOTICE_USER filter")
    -- Test filter directly: returns true for ZTYellowPages, false for Trade - City
    local joinFilter = addedFilters["CHAT_MSG_CHANNEL_JOIN"]
    assertEqual(joinFilter(nil, "CHAT_MSG_CHANNEL_JOIN", "", "Player", "", "4. ZTYellowPages", "", "", 0, 4, "ZTYellowPages"), true,
        "event filter suppresses ZTYellowPages join")
    assertEqual(joinFilter(nil, "CHAT_MSG_CHANNEL_JOIN", "", "Player", "", "2. Trade - City", "", "", 0, 2, "Trade - City"), false,
        "event filter allows Trade - City join")

    -- Idempotency: calling SilenceDirectoryChannel again does not re-register duplicate filters
    local filterCount = 0
    _G.ChatFrame_AddMessageEventFilter = function() filterCount = filterCount + 1 end
    NS.SilenceDirectoryChannel()
    assertEqual(filterCount, 0, "SilenceDirectoryChannel installs event filters idempotently once")

    -- PARTY / RAID bonus broadcast transport
    resetMockEvents()
    NS.ClearSendQueue()
    _G.IsInRaid = function() return true end
    _G.IsInGroup = function() return true end
    NS.EnqueuePacket("DREQ:0:0", "BROADCAST", nil, "DREQ_RAID_TEST")
    NS.FlushSendQueue()
    local sawRaid = false
    for i = 1, #mockState.sentMessages do
        if mockState.sentMessages[i].chatType == "RAID" then sawRaid = true end
    end
    assertEqual(sawRaid, true, "BROADCAST includes RAID channel when in raid")

    resetMockEvents()
    NS.ClearSendQueue()
    _G.IsInRaid = function() return false end
    _G.IsInGroup = function() return true end
    NS.EnqueuePacket("DREQ:0:0", "BROADCAST", nil, "DREQ_PARTY_TEST")
    NS.FlushSendQueue()
    local sawParty = false
    for i = 1, #mockState.sentMessages do
        if mockState.sentMessages[i].chatType == "PARTY" then sawParty = true end
    end
    assertEqual(sawParty, true, "BROADCAST includes PARTY channel when in party")
    _G.IsInRaid = nil
    _G.IsInGroup = nil
    _G.ChatFrame_RemoveChannel = nil
    _G.ChatFrame_AddMessageEventFilter = nil

    -- 9. Multi-Key Public Key Rotation (NS.SPOTLIGHT_PUBLIC_KEYS, k<id>: prefix & unknown k99 rejection)
    assertEqual(NS.ACTIVE_PUBLIC_KEY_ID, 1, "ACTIVE_PUBLIC_KEY_ID defaults to 1")
    assertEqual(NS.SPOTLIGHT_PUBLIC_KEYS[1], NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex, "SPOTLIGHT_PUBLIC_KEYS[1] matches production key")
    assertEqual(getmetatable(NS.SPOTLIGHT_PUBLIC_KEYS), false, "SPOTLIGHT_PUBLIC_KEYS metatable locked")
    NS.SPOTLIGHT_PUBLIC_KEYS[1] = "deadbeef"
    NS.SPOTLIGHT_PUBLIC_KEYS[99] = "deadbeef"
    assertEqual(NS.SPOTLIGHT_PUBLIC_KEYS[1], NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex, "SPOTLIGHT_PUBLIC_KEYS ignores overwrite")
    assertEqual(NS.SPOTLIGHT_PUBLIC_KEYS[99], nil, "SPOTLIGHT_PUBLIC_KEYS ignores arbitrary insertion")

    -- k1:<sigB64> verifies cleanly; unknown k99:<sigB64> is strictly rejected!
    local k1Ok, k1Leaf = NS.VerifySignedSpotlight("normal:horde", tonumber(v42), tonumber(exp42), entries42, "k1:" .. sig42, TEST_PUBKEY_HEX)
    assertEqual(k1Ok, true, "k1:<sigB64> prefix verifies cleanly")
    assertEqual(k1Leaf, 0, "k1:<sigB64> returns leaf q=0")
    local k99Ok, k99Err = NS.VerifySignedSpotlight("normal:horde", tonumber(v42), tonumber(exp42), entries42, "k99:" .. sig42, TEST_PUBKEY_HEX)
    assertEqual(k99Ok, false, "unknown k99:<sigB64> prefix strictly rejected")
    assertEqual(k99Err, "unknown_key_id", "unknown k99 rejection reason is unknown_key_id")
    -- Also verify multi-key table lookup (e.g. rotated key k2 alongside k1)
    local k2TableOk = NS.VerifySignedSpotlight("normal:horde", tonumber(v42), tonumber(exp42), entries42, "k2:" .. sig42, {
        [1] = NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex,
        [2] = TEST_PUBKEY_HEX,
    })
    assertEqual(k2TableOk, true, "rotated k2:<sigB64> resolves key 2 from multi-key table")
    local bareTableOk = NS.VerifySignedSpotlight("normal:horde", tonumber(v42), tonumber(exp42), entries42, sig42, {
        [1] = NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex,
        [2] = TEST_PUBKEY_HEX,
    })
    assertEqual(bareTableOk, true, "bare <sigB64> falls back cleanly across registered keys")

    -- 10. /pd spotpaste Multi-Line Ctrl+V Modal (accepts 3,500+ char NIST PQC blob, Verify & Broadcast!)
    resetAddonState()
    mockState.playerName = "Zertier"
    local fModal = NS.BuildUI(true)
    assertTrue(fModal.spotPasteModal ~= nil, "spotPasteModal exists on UI frame")
    assertTrue(fModal.spotPasteBox ~= nil, "spotPasteBox exists on UI frame")
    assertTrue(fModal.spotPasteApplyBtn ~= nil, "spotPasteApplyBtn exists on UI frame")
    assertTrue(fModal.spotPasteStatus ~= nil, "spotPasteStatus exists on UI frame")
    assertTrue(fModal.adminSpotPasteBtn ~= nil, "Admin panel has Paste PQC Blob button")
    assertEqual(fModal.spotPasteModal:IsShown(), false, "spotPasteModal hidden initially")
    assertEqual(fModal.spotPasteBox._multiLine, true, "spotPasteBox has multi-line enabled")
    assertEqual(fModal.spotPasteBox._maxLetters, 0, "spotPasteBox has unlimited maxLetters (0)")

    -- Open via /pd spotpaste
    local spOk = NS.HandleSlashCommand("spotpaste", TEST_PUBKEY_HEX)
    assertEqual(spOk, true, "/pd spotpaste succeeded")
    assertEqual(fModal.spotPasteModal:IsShown(), true, "/pd spotpaste opened f.spotPasteModal")

    -- Paste full 3,500+ char NIST PQC blob (with k1: prefix and wrapped newline!) and click Verify & Broadcast
    local k1BlobV45 = v45 .. "|" .. exp45 .. "|k1:" .. sig45 .. "|" .. entries45
    assertTrue(#k1BlobV45 > 3500, "full NIST PQC blob exceeds 3,500 chars (" .. #k1BlobV45 .. " chars)")
    fModal.spotPasteBox:SetText(k1BlobV45:sub(1, 1200) .. "\n" .. k1BlobV45:sub(1201))
    assertTrue(fModal.spotPasteStatus:GetText():find("chars ready", 1, true) ~= nil, "live char counter updated on paste")

    resetMockEvents()
    NS.ClearSendQueue()
    fModal.spotPasteApplyBtn:Click("LeftButton")
    assertEqual(NS.GetActiveShard().spotVersion, 45, "spotPasteApplyBtn verified & committed v45")
    assertEqual(NS.GetActiveMainSpotlights()[1].player, "Thrall-ForeverNormal", "spotPasteApplyBtn updated Main Spotlight #1")
    assertTrue(NS.GetSendQueueLength() >= 10, "spotPasteApplyBtn queued SPOTSC broadcast chunks")
    NS.FlushSendQueue()
    assertTrue(#mockState.sentMessages >= 10, "spotPasteApplyBtn flushed SPOTSC broadcast packets")
    assertEqual(fModal.spotPasteBox:GetText(), "", "spotPasteBox cleared after successful broadcast")
    assertTrue(fModal.spotPasteStatus:GetText():find("Verified v45", 1, true) ~= nil, "spotPasteStatus shows Verified v45")

    -- 11. Zero-Noise Version Check piggybacked on HB: (NS.CompareSemVer, HasUpdateAvailable, subtle header indicator)
    resetAddonState()
    local fVer = NS.BuildUI(true)
    fVer:Show()
    assertEqual(NS.CompareSemVer("0.9.0", "0.8.0"), 1, "0.9.0 > 0.8.0")
    assertEqual(NS.CompareSemVer("0.8.0", "0.8.0"), 0, "0.8.0 == 0.8.0")
    assertEqual(NS.CompareSemVer("0.7.0", "0.8.0"), -1, "0.7.0 < 0.8.0")
    assertEqual(NS.CompareSemVer("0.10.0", "0.9.0"), 1, "numeric compare 0.10.0 > 0.9.0")
    assertEqual(NS.HasUpdateAvailable(), false, "no update initially")
    assertEqual(fVer.versionText:GetText():find("Update:", 1, true), nil, "header versionText has no Update tag initially")

    resetMockEvents()
    -- Older (0.1.0) and same (NS.VERSION) peer HB versions MUST NOT trigger update available
    local curVer = tostring(NS.VERSION)
    NS.HandleAddonMessage(NS.PREFIX, "HB:1454:0.5000:0.5000:abcd1234:1:0.1.0", "CHANNEL", "Oldpeer-ForeverNormal")
    NS.HandleAddonMessage(NS.PREFIX, "HB:1454:0.5000:0.5000:abcd1234:1:" .. curVer, "CHANNEL", "Samepeer-ForeverNormal")
    assertEqual(NS.HasUpdateAvailable(), false, "older and same versions do NOT trigger update available")
    assertEqual(NS.GetLatestSeenVersion(), curVer, "latestSeenVersion stays current NS.VERSION")
    assertEqual(fVer.versionText:GetText():find("Update:", 1, true), nil, "header versionText still has no Update tag")
    assertEqual(#mockState.chatMessages, 0, "zero chat spam on older/same versions")

    -- Newer peer version (99.0.0) triggers HasUpdateAvailable() & updates header versionText with ZERO chat spam!
    NS.HandleAddonMessage(NS.PREFIX, "HB:1454:0.5000:0.5000:abcd1234:1:99.0.0", "CHANNEL", "Newpeer-ForeverNormal")
    assertEqual(NS.HasUpdateAvailable(), true, "newer version triggers HasUpdateAvailable() == true")
    assertEqual(NS.GetLatestSeenVersion(), "99.0.0", "GetLatestSeenVersion() == 99.0.0")
    assertEqual(fVer.versionText:GetText(), "|cffffd100v" .. curVer .. " (Update: v99.0.0)|r", "header versionText displays subtle gold update indicator")
    assertEqual(#mockState.chatMessages, 0, "ZERO chat spam when newer version detected")
end)

-- ============================================================================
-- Test 19: v1.0.0 Professions & Services Hub
-- ============================================================================
runTest("19. v1.0.0: Professions & Services Hub (12 Categories, Presets, SVC/SVCD P2P, Relay, Role Filter, UI & PQC Service Spotlights)", function()
    resetAddonState()
    assertTrue(type(NS.VERSION) == "string" and NS.VERSION:match("^%d+%.%d+%.%d+$") ~= nil, "NS.VERSION is valid SemVer")

    -- 1. All 5 Streamlined Service Categories, Aliases, Lucide TGA Icons & Curated 1-Click Presets
    local expectedCats = {
        "Dungeons & Raids", "Travel & Water", "Keys & Lockpicking",
        "Cooldowns", "Quests & Escorts",
    }
    assertEqual(#NS.SERVICE_CATEGORIES, 5, "exact 5 streamlined service categories defined")
    assertTrue(type(NS.SERVICE_ICONS.All) == "string" and NS.SERVICE_ICONS.All:find("Media\\Icons\\", 1, true) ~= nil, "All Services uses Lucide TGA icon")
    for i = 1, #expectedCats do
        local cat = expectedCats[i]
        assertEqual(NS.SERVICE_CATEGORIES[i], cat, "category #" .. i .. " matches " .. cat)
        assertEqual(NS.IsKnownServiceCategory(cat), true, cat .. " recognized by IsKnownServiceCategory")
        assertEqual(NS.NormalizeServiceCategory(cat:lower()), cat, cat .. " case-insensitive NormalizeServiceCategory")
        assertEqual(NS.IsKnownSpotlightCategory(cat), true, cat .. " accepted by IsKnownSpotlightCategory")
        assertTrue(type(NS.SERVICE_ICONS[cat]) == "string" and NS.SERVICE_ICONS[cat]:find("Media\\Icons\\", 1, true) ~= nil,
            cat .. " has Lucide TGA icon path")
        local presets = NS.GetServicePresets(cat)
        assertTrue(type(presets) == "table" and #presets >= 3, cat .. " has curated 1-click presets (" .. tostring(#presets) .. ")")
    end
    assertEqual(NS.NormalizeServiceCategory("Dungeons"), "Dungeons & Raids", "legacy alias Dungeons -> Dungeons & Raids")
    assertEqual(NS.NormalizeServiceCategory("Portals"), "Travel & Water", "legacy alias Portals -> Travel & Water")
    assertEqual(NS.NormalizeServiceCategory("Summons"), "Travel & Water", "legacy alias Summons -> Travel & Water")
    assertEqual(NS.NormalizeServiceCategory("Water (55)"), "Travel & Water", "legacy alias Water (55) -> Travel & Water")
    assertEqual(NS.NormalizeServiceCategory("Keys"), "Keys & Lockpicking", "legacy alias Keys -> Keys & Lockpicking")
    assertEqual(NS.IsKnownServiceCategory("World Buffs"), false, "World Buffs removed")
    assertEqual(NS.IsKnownServiceCategory("UnknownCat"), false, "unknown category rejected")
    assertEqual(NS.NormalizeServiceRole("tank"), "Tank", "NormalizeServiceRole tank -> Tank")
    assertEqual(NS.NormalizeServiceRole("healer"), "Healer", "NormalizeServiceRole healer -> Healer")
    assertEqual(NS.NormalizeServiceRole("dps"), "DPS", "NormalizeServiceRole dps -> DPS")
    assertEqual(NS.NormalizeServiceRole("any"), "All", "NormalizeServiceRole any -> All")

    -- 2. AddMyService / RemoveMyService, Compact SVC:/SVCD: (<= 200B), and Login Hydration
    mockState.playerName = "Tankmaster"
    resetMockEvents()
    NS.ClearSendQueue()
    local addOk, svcItem = NS.AddMyService("Dungeons", "Tank for Hire", "Tank", "25g", "Full T2 Prot Warrior, fast Strat Live / Scholo")
    assertEqual(addOk, true, "AddMyService succeeded")
    assertEqual(svcItem.category, "Dungeons & Raids", "service category normalized via alias")
    assertEqual(svcItem.role, "Tank", "service role normalized")
    assertEqual(svcItem.id, "dungeons & raids:tank for hire", "stable normalized service id")
    assertTrue(ZTYellowPagesCharDB.myServices[svcItem.id] ~= nil, "persisted to ZTYellowPagesCharDB.myServices")
    assertTrue(NS.GetActiveShard().services["tankmaster-forevernormal"].items[svcItem.id] ~= nil, "hydrated to shard.services")

    NS.FlushSendQueue()
    local svcBroadcastPkt = nil
    for i = 1, #mockState.sentMessages do
        if mockState.sentMessages[i].payload:sub(1, 4) == "SVC:" then
            svcBroadcastPkt = mockState.sentMessages[i].payload
            break
        end
    end
    assertTrue(svcBroadcastPkt ~= nil, "AddMyService broadcast SVC: packet")
    assertTrue(#svcBroadcastPkt <= NS.MAX_PACKET_LEN, "SVC: packet <= 200 bytes (" .. tostring(#svcBroadcastPkt) .. "B)")

    -- Extreme length clamping: BuildServicePacket NEVER exceeds 200 bytes
    local longPkt = NS.BuildServicePacket("Superlongcharactername-ForeverNormal", mockState.now, {
        category = "Quests & Mounts",
        role = "Tank",
        title = string.rep("A", 120),
        fee = string.rep("9", 40),
        note = string.rep("N", 160),
    })
    assertTrue(longPkt ~= nil and #longPkt <= NS.MAX_PACKET_LEN, "clamped SVC: packet strictly <= 200 bytes")

    -- Login hydration: wipe shard.services, fire PLAYER_ENTERING_WORLD -> ZTYellowPagesCharDB.myServices auto-hydrates & broadcasts
    NS.GetActiveShard().services = {}
    resetMockEvents()
    NS.ClearSendQueue()
    NS.SyncFrame:FireEvent("PLAYER_ENTERING_WORLD")
    assertTrue(NS.GetActiveShard().services["tankmaster-forevernormal"] ~= nil
        and NS.GetActiveShard().services["tankmaster-forevernormal"].items[svcItem.id] ~= nil,
        "PLAYER_ENTERING_WORLD hydrated ZTYellowPagesCharDB.myServices into shard.services")
    NS.FlushSendQueue()
    local sawLoginSvc = false
    for i = 1, #mockState.sentMessages do
        if mockState.sentMessages[i].payload:sub(1, 4) == "SVC:" then sawLoginSvc = true; break end
    end
    assertEqual(sawLoginSvc, true, "PLAYER_ENTERING_WORLD queued SVC: broadcast for local services")

    -- 3. P2P SVC:/SVCD: Handling, Anti-Spoof SVCD: Rejection & Player A -> B -> C Offline Service Relay
    resetAddonState()
    mockState.playerName = "Playerb"

    -- Grant Player A a verified NIST LMS S~ 3-slot unlock so Player A can hold 2 simultaneous listings before deleting 1
    local TEST19_SLOTS_PK = "00000006000000032220cd88eec30e1dde2bb577047da9918f2ff7548ac7be3088bca9cf10cdce19ddaea817c1565f8d4753581477290354"
    local TEST19_SLOTS_BLOB = "40|0|k1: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|S~Playera-ForeverNormal~3~0"
    assertEqual(NS.ApplySignedSpotlightBlob(TEST19_SLOTS_BLOB, false, mockState.now, TEST19_SLOTS_PK), true, "Player B verified Player A S~ 3-slot unlock")

    -- Player A publishes Summon: DM North and Keys, then logs off (BYE:)
    local pktA1 = NS.BuildServicePacket("Playera-ForeverNormal", mockState.now, {
        category = "Summons", role = "All", title = "Summon: DM North", fee = "15g", note = "3/3 clickers ready",
    })
    local pktA2 = NS.BuildServicePacket("Playera-ForeverNormal", mockState.now, {
        category = "Keys", role = "All", title = "UBRS Key (Seal of Ascension)", fee = "10g", note = "At UBRS door",
    })
    assertEqual(NS.HandleAddonMessage(NS.PREFIX, pktA1, "CHANNEL", "Playera-ForeverNormal"), true, "Player B accepted Player A SVC #1")
    assertEqual(NS.HandleAddonMessage(NS.PREFIX, pktA2, "CHANNEL", "Playera-ForeverNormal"), true, "Player B accepted Player A SVC #2")
    assertEqual(NS.QueryServices({ category = "Summons" }).services[1].isOnline, true, "Player A online before BYE:")

    -- Unauthorized SVCD: spoof from Evilguy MUST be rejected!
    local spoofDel = NS.BuildServiceDeletePacket("Playera-ForeverNormal", "travel & water:summon: dm north")
    assertTrue(#spoofDel <= NS.MAX_PACKET_LEN, "SVCD: packet <= 200 bytes")
    local spoofOk = NS.HandleAddonMessage(NS.PREFIX, spoofDel, "CHANNEL", "Evilguy-ForeverNormal")
    assertEqual(spoofOk, false, "unauthorized SVCD: from non-owner strictly rejected")
    assertTrue(NS.GetActiveShard().services["playera-forevernormal"].items["travel & water:summon: dm north"] ~= nil,
        "Player A service intact after spoofed SVCD:")

    -- Authorized SVCD: from Player A removes Keys service cleanly
    local authDel = NS.BuildServiceDeletePacket("Playera-ForeverNormal", "keys & lockpicking:ubrs key (seal of ascension)")
    assertEqual(NS.HandleAddonMessage(NS.PREFIX, authDel, "CHANNEL", "Playera-ForeverNormal"), true, "owner SVCD: accepted")
    assertEqual(NS.GetActiveShard().services["playera-forevernormal"].items["keys & lockpicking:ubrs key (seal of ascension)"], nil,
        "owner SVCD: removed Keys listing")

    -- Player A logs off -> marked offline in shard.services too
    NS.HandleAddonMessage(NS.PREFIX, "BYE:", "CHANNEL", "Playera-ForeverNormal")
    assertEqual(NS.QueryServices({ category = "Summons" }).services[1].isOffline, true, "BYE: marks service provider offline")

    -- Brand-new Player C sends DREQ:0:0 -> Player B relays offline Player A's SVC: via WHISPER!
    resetMockEvents()
    NS.ClearSendQueue()
    NS.HandleAddonMessage(NS.PREFIX, "DREQ:0:0", "CHANNEL", "Playerc-ForeverNormal")
    assertEqual(NS.GetPendingDirectoryReplyCount(), 1, "Player B scheduled Trickle reply for service-only relay")
    local execOk, qCnt = NS.ExecutePendingDirectoryReply("playerc-forevernormal")
    assertEqual(execOk, true, "Player B executed relay reply")
    assertTrue(qCnt >= 2, "queued DCLAIM + relayed SVC: packet")
    NS.FlushSendQueue()

    local svcWhispersForC = {}
    for i = 1, #mockState.sentMessages do
        local m = mockState.sentMessages[i]
        assertTrue(#m.payload <= NS.MAX_PACKET_LEN, "relayed packet <= 200B")
        if m.chatType == "WHISPER" and m.target == "Playerc-ForeverNormal" and m.payload:sub(1, 4) == "SVC:" then
            svcWhispersForC[#svcWhispersForC + 1] = m.payload
        end
    end
    assertEqual(#svcWhispersForC, 1, "Player B whispered Player A's active SVC: packet to Player C")

    -- Switch to brand-new Player C and receive relayed SVC: from Player B -> Player A appears Offline!
    resetAddonState()
    mockState.playerName = "Playerc"
    for i = 1, #svcWhispersForC do
        assertEqual(NS.HandleAddonMessage(NS.PREFIX, svcWhispersForC[i], "WHISPER", "Playerb-ForeverNormal"), true,
            "Player C accepted relayed SVC: packet")
    end
    local cRes = NS.QueryServices({ category = "Summons" })
    assertEqual(#cRes.services, 1, "Player C sees Player A's relayed Summon service")
    assertEqual(cRes.services[1].provider, "playera-forevernormal", "relayed provider is Player A")
    assertEqual(cRes.services[1].isOffline, true, "relayed Player A shows Offline (grey dot) on Player C")

    -- 4. QueryServices Filtering (Category, Role, OnlineOnly, Free-Text) + Online vs Offline Ranking
    resetAddonState()
    mockState.playerName = "Zertier"
    NS.HandleAddonMessage(NS.PREFIX, "HB:1454:0.5100:0.5100:aaaa1111:1:1.0.0", "CHANNEL", "Protbro-ForeverNormal")
    NS.HandleAddonMessage(NS.PREFIX, NS.BuildServicePacket("Protbro-ForeverNormal", mockState.now, {
        category = "Dungeons", role = "Tank", title = "Tank for Hire", fee = "30g", note = "Strat Live Orbs",
    }), "CHANNEL", "Protbro-ForeverNormal")
    NS.HandleAddonMessage(NS.PREFIX, "HB:1456:0.4000:0.4000:bbbb2222:1:1.0.0", "CHANNEL", "Holysis-ForeverNormal")
    NS.HandleAddonMessage(NS.PREFIX, NS.BuildServicePacket("Holysis-ForeverNormal", mockState.now, {
        category = "Dungeons", role = "Healer", title = "Healer for Hire", fee = "20g", note = "Fast Scholo heals",
    }), "CHANNEL", "Holysis-ForeverNormal")
    NS.HandleAddonMessage(NS.PREFIX, NS.BuildServicePacket("Magelord-ForeverNormal", mockState.now, {
        category = "Water (55)", role = "All", title = "Conjured Crystal Water (55)", fee = "2g", note = "6 stacks ready",
    }), "CHANNEL", "Magelord-ForeverNormal")
    -- Offline DPS provider
    NS.HandleAddonMessage(NS.PREFIX, NS.BuildServicePacket("Sleeperdps-ForeverNormal", mockState.now - 10, {
        category = "Dungeons", role = "DPS", title = "DPS for Hire", fee = "15g", note = "Full consumes",
    }), "CHANNEL", "Sleeperdps-ForeverNormal")
    NS.HandleAddonMessage(NS.PREFIX, "BYE:", "CHANNEL", "Sleeperdps-ForeverNormal")

    assertEqual(#NS.QueryServices({ category = "Dungeons" }).services, 3, "3 Dungeon services total")
    assertEqual(#NS.QueryServices({ category = "Dungeons", onlineOnly = true }).services, 2, "2 online Dungeon services")
    local tankOnly = NS.QueryServices({ category = "Dungeons", role = "Tank" }).services
    assertEqual(#tankOnly, 1, "Role: Tank filter returns 1 result")
    assertEqual(tankOnly[1].provider, "protbro-forevernormal", "Role: Tank matches Protbro")
    local healerOnly = NS.QueryServices({ category = "Dungeons", role = "Healer" }).services
    assertEqual(#healerOnly, 1, "Role: Healer filter returns 1 result")
    assertEqual(healerOnly[1].provider, "holysis-forevernormal", "Role: Healer matches Holysis")
    local dpsOnly = NS.QueryServices({ category = "Dungeons", role = "DPS" }).services
    assertEqual(#dpsOnly, 1, "Role: DPS filter returns 1 result")
    assertEqual(dpsOnly[1].isOffline, true, "Sleeperdps is offline")
    -- Free-text search by fee, zone, and title
    assertEqual(#NS.QueryServices({ query = "30g" }).services, 1, "query matches fee '30g'")
    assertEqual(#NS.QueryServices({ query = "Thunder Bluff" }).services, 1, "query matches zone 'Thunder Bluff'")
    assertEqual(#NS.QueryServices({ query = "Crystal Water" }).services, 1, "query matches title 'Crystal Water'")

    -- 5. UI [Professions | Services] Mode Switcher, Scrollable 13-Item Sidebar, Online/Offline Right-Click & + List My Service
    local f = NS.BuildUI(true)
    f:Show()
    assertEqual(NS.GetActiveMode(), "professions", "default mode is professions")
    assertEqual(f.sidebarCard:IsShown(), true, "Professions sidebar shown initially")
    assertEqual(f.servicesSidebarCard:IsShown(), false, "Services sidebar hidden initially")
    assertEqual(f.servicesCenterPanel:IsShown(), false, "Services center panel hidden initially")

    -- Switch to Services via segmented button click
    f.modeServicesBtn:Click("LeftButton")
    assertEqual(NS.GetActiveMode(), "services", "modeServicesBtn switched to services mode")
    assertEqual(f.sidebarCard:IsShown(), false, "Professions sidebar hidden in Services mode")
    assertEqual(f.servicesSidebarCard:IsShown(), true, "Services sidebar shown in Services mode")
    assertEqual(f.servicesCenterPanel:IsShown(), true, "Services center panel shown in Services mode")

    -- Verify 6 sidebar items (All Services + 5 streamlined categories) fit cleanly with auto-hidden scrollbar!
    local catScrollState = NS.GetServiceCategoryScrollState()
    assertEqual(catScrollState.total, 6, "Services sidebar has 6 items (All + 5 streamlined categories)")
    assertEqual(f.serviceCatScrollbar:IsShown(), false, "auto-hiding scrollbar cleanly hidden when all 6 items fit")

    -- Select Dungeons category, verify Online green-dot right-click whispers & Offline grey-dot right-click is blocked
    NS.SelectServiceCategory("Dungeons")
    assertEqual(#f.lastServiceQueryResult.services, 3, "Dungeons view lists 3 services (2 online + 1 offline)")
    local onlineRow, offlineRow = f.serviceRows[1], f.serviceRows[3]
    assertEqual(onlineRow.entryData.isOnline, true, "row 1 is online")
    assertEqual(onlineRow.statusDot._color[2] > 0.7, true, "online service row has vivid green dot")
    assertEqual(offlineRow.entryData.isOffline, true, "row 3 is offline")
    assertEqual(offlineRow.statusDot._color[2] < 0.6, true, "offline service row has muted grey dot")

    resetMockEvents()
    onlineRow:Click("RightButton")
    assertEqual(#mockState.openedChats, 1, "Right-click on online service row opened whisper")
    assertEqual(mockState.openedChats[1],
        "/w protbro-forevernormal [via zt-yp] Looking for Tank for Hire in Orgrimmar, are you available?",
        "service whisper uses (via ZT-yellowpages) attribution format")

    resetMockEvents()
    offlineRow:Click("RightButton")
    assertEqual(#mockState.openedChats, 0, "Right-click on offline service row is strictly blocked")

    -- Cycle Role filter via UI button
    f.serviceRoleBtn:Click("LeftButton")
    assertEqual(NS.UIState.serviceRoleFilter, "Tank", "Role button cycled All -> Tank")
    assertEqual(#f.lastServiceQueryResult.services, 1, "UI filtered to Tank only")
    NS.SetServiceRole("All")

    -- 6. Tips.lua Service Whisper Attribution ((via ZT-yellowpages))
    NS.ResetTipsRuntime()
    mockState.playerName = "Warlocksum"
    NS.OnIncomingWhisper("Hey, interested in your Summon: DM North service (via ZT-yellowpages)", "Buyer-ForeverNormal")
    mockState.trade.partner = "Buyer"
    mockState.trade.myGold = 0
    mockState.trade.targetGold = 150000 -- 15g
    mockState.trade.myItems = {}
    mockState.trade.targetItems = {}
    NS.TipEventFrame:FireEvent("TRADE_SHOW")
    NS.TipEventFrame:FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    NS.TipEventFrame:FireEvent("UI_INFO_MESSAGE", 0, "Trade complete.")
    local tipSum = NS.GetLocalTipSummary()
    assertEqual(tipSum.totalCount, 1, "service tip recorded after (via ZT-yellowpages) whisper + gold trade")
    assertEqual(tipSum.viaProfDirCount, 1, "service tip attributed to via ZT-yellowpages")
    assertEqual(tipSum.viaProfDirCopper, 150000, "15g service tip tracked")
    assertEqual(tipSum.recent[1].recipe, "Summon: DM North", "service title extracted cleanly from whisper")

    -- 7. + List My Service Overlay Panel (Preset Chips, Role Auto-Select, Add & Publish, Remove) & Slash Commands
    mockState.playerName = "Zertier"
    f.serviceAddBtn:Click("LeftButton")
    assertEqual(f.serviceLinkerPanel:IsShown(), true, "+ List My Service panel opened")
    NS.SetServiceFormCategory("Keys")
    assertEqual(f.servicePresetBtns[1]._presetTitle, "UBRS Key (Seal of Ascension)", "Keys preset chip #1 populated")
    f.servicePresetBtns[1]:Click("LeftButton")
    assertEqual(f.serviceTitleBox:GetText(), "UBRS Key (Seal of Ascension)", "clicking preset chip filled title box")
    f.serviceFeeBox:SetText("10g")
    f.serviceNoteBox:SetText("Ready at UBRS")
    f.servicePublishBtn:Click("LeftButton")
    assertEqual(#NS.GetMyServices(), 1, "Add & Publish saved service to ZTYellowPagesCharDB.myServices")
    assertEqual(f.myServicesRows[1]:IsShown(), true, "active service shown in My Active Services list")
    f.myServicesRows[1].removeBtn:Click("LeftButton")
    assertEqual(#NS.GetMyServices(), 0, "Remove button deleted service from ZTYellowPagesCharDB.myServices")
    f.serviceLinkerCloseBtn:Click("LeftButton")
    assertEqual(f.serviceLinkerPanel:IsShown(), false, "Close hid + List My Service panel")

    -- Slash commands: /yp service <cat> | <title> | <role> | <fee> and /yp services
    local sCmdOk, sCmdItem = NS.HandleSlashCommand("service Portals | Portal: Orgrimmar | All | 2g")
    assertEqual(sCmdOk, true, "/yp service published Portal: Orgrimmar")
    assertEqual(sCmdItem.category, "Travel & Water", "/yp service normalized legacy alias Portals -> Travel & Water")
    assertEqual(sCmdItem.fee, "2g", "/yp service parsed fee 2g")
    NS.SetActiveMode("professions")
    assertEqual(NS.HandleSlashCommand("services"), true, "/yp services succeeded")
    assertEqual(NS.GetActiveMode(), "services", "/yp services switched UI directly to Services mode")

    -- 8. NIST SP 800-208 Post-Quantum Per-Category Spotlight for Services (P~Summons~... -> Travel & Water, P~Keys~... -> Keys & Lockpicking)
    local SVC_TEST_PUBKEY = "0000000600000003347b48fb31b5122b44793db45baa8dee9a0ba645e82aba3707954098a378e8118a29712f4b2c828a99f48d9b05cdb07c"
    local SVC_TEST_BLOB = "50|0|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|M1~Grom-ForeverNormal~Dungeons~Tank for Hire~Fast Dungeon Tank~0;P~Summons~Warlocksum-ForeverNormal~3/3 DMN clickers~0;P~Keys~Keymaster-ForeverNormal~UBRS & Scholo keys~0"

    local pqcOk, pqcVer = NS.ApplySignedSpotlightBlob(SVC_TEST_BLOB, false, mockState.now, SVC_TEST_PUBKEY)
    assertEqual(pqcOk, true, "NIST SP 800-208 Service Spotlight blob verified cleanly")
    assertEqual(pqcVer, 50, "Service Spotlight version == 50")
    local sumSpot = NS.GetActiveProfessionSpotlight("Travel & Water")
    local keySpot = NS.GetActiveProfessionSpotlight("Keys & Lockpicking")
    assertTrue(sumSpot ~= nil and sumSpot.player == "Warlocksum-ForeverNormal", "P~Summons~... normalized to Travel & Water Spotlight")
    assertTrue(keySpot ~= nil and keySpot.player == "Keymaster-ForeverNormal", "P~Keys~... normalized to Keys & Lockpicking Spotlight")

    -- Verify spotlighted Travel & Water provider ranks FIRST and shows in bottom-left Spotlight card!
    NS.HandleAddonMessage(NS.PREFIX, NS.BuildServicePacket("Aasummoner-ForeverNormal", mockState.now, {
        category = "Travel & Water", role = "All", title = "Summon: DM North", fee = "15g", note = "Regular",
    }), "CHANNEL", "Aasummoner-ForeverNormal")
    NS.HandleAddonMessage(NS.PREFIX, NS.BuildServicePacket("Warlocksum-ForeverNormal", mockState.now, {
        category = "Travel & Water", role = "All", title = "Summon: DM North", fee = "15g", note = "3/3 clickers",
    }), "CHANNEL", "Warlocksum-ForeverNormal")

    NS.SelectServiceCategory("Travel & Water")
    local sumRows = f.lastServiceQueryResult.services
    assertEqual(#sumRows >= 2, true, "Travel & Water providers listed")
    assertEqual(sumRows[1].provider, "warlocksum-forevernormal", "NIST PQC spotlighted Travel & Water provider ranked #1")
    assertEqual(sumRows[1].isSpotlight, true, "Warlocksum marked isSpotlight == true")
    assertEqual(f.profSpotlightCard.titleText:GetText(), "|cffffd100TRAVEL & WATER SPOTLIGHT|r", "bottom-left card shows TRAVEL & WATER SPOTLIGHT")
    assertTrue(f.profSpotlightCard.playerText:GetText():find("Warlocksum", 1, true) ~= nil, "bottom-left card displays spotlighted Warlocksum")

    NS.SelectServiceCategory("Keys & Lockpicking")
    assertEqual(f.profSpotlightCard.titleText:GetText(), "|cffffd100KEYS & LOCKPICKING SPOTLIGHT|r", "bottom-left card dynamically switches to KEYS & LOCKPICKING SPOTLIGHT")
    assertTrue(f.profSpotlightCard.playerText:GetText():find("Keymaster", 1, true) ~= nil, "bottom-left card displays spotlighted Keymaster")
end)

-- ============================================================================
-- Test 20: v1.0.1 WoW: Forever ProfessionsFrame / C_TradeSkillUI Hardening
-- ============================================================================
runTest("20. v1.0.1: Classic/Forever Prefixed Profession Names, TRADE_SKILL_LIST_UPDATE, C_TradeSkillUI & /yp debug", function()
    resetAddonState()
    mockState.playerName = "Zerotier"
    mockState.realmName = "ForeverNormal"
    mockState.faction = "Horde"

    -- 1. Expansion/rank/spec-prefixed profession names normalize cleanly while excluding gathering
    assertEqual(NS.NormalizeProfession("Classic Blacksmithing"), "Blacksmithing", "Classic Blacksmithing -> Blacksmithing")
    assertEqual(NS.NormalizeProfession("Forever Alchemy"), "Alchemy", "Forever Alchemy -> Alchemy")
    assertEqual(NS.NormalizeProfession("Master Enchanting"), "Enchanting", "Master Enchanting -> Enchanting")
    assertEqual(NS.NormalizeProfession("Armorsmith"), "Blacksmithing", "Armorsmith -> Blacksmithing")
    assertEqual(NS.NormalizeProfession("Goblin Engineering"), "Engineering", "Goblin Engineering -> Engineering")
    assertEqual(NS.IsKnownProfession("Classic Blacksmithing"), true, "IsKnownProfession true for Classic Blacksmithing")
    assertEqual(NS.IsKnownProfession("Classic Mining"), false, "IsKnownProfession false for Classic Mining")
    assertEqual(NS.IsKnownProfession("Herbalism"), false, "IsKnownProfession false for Herbalism")
    assertEqual(NS.IsKnownProfession("First Aid"), false, "IsKnownProfession false for First Aid")

    -- 2. Modern WoW: Forever C_TradeSkillUI scan when:
    --    - GetNumTradeSkills() == 0 (modern ProfessionsFrame only)
    --    - IsTradeSkillReady() returns false even though GetAllRecipeIDs() is populated
    --    - GetBaseProfessionInfo() returns "Classic Blacksmithing" with skillLevel 300/300
    --    - Triggered via TRADE_SKILL_LIST_UPDATE (not TRADE_SKILL_UPDATE)
    --    - Recipe matches by spellID (1252349 = Martyr's Legplates)
    mockState.tradeSkills = {}
    local origC_TradeSkillUI = _G.C_TradeSkillUI
    local origGetProfessions = _G.GetProfessions
    local origGetProfessionInfo = _G.GetProfessionInfo

    _G.GetProfessions = function() return 1, 2 end
    _G.GetProfessionInfo = function(idx)
        if idx == 1 then return "Classic Blacksmithing", nil, 300, 300, 1, 0, 164 end
        if idx == 2 then return "Classic Mining", nil, 300, 300, 1, 0, 186 end
    end

    local profs = NS.GetPlayerCraftingProfessions()
    assertEqual(#profs, 1, "GetPlayerCraftingProfessions detects Classic Blacksmithing and excludes Classic Mining")
    assertEqual(profs[1].name, "Blacksmithing", "Detected canonical Blacksmithing")
    assertEqual(profs[1].rank, 300, "Detected rank 300")
    assertEqual(profs[1].skillLineID, 164, "Captured skillLineID 164")

    _G.C_TradeSkillUI = {
        IsTradeSkillReady = function() return false end,
        IsTradeSkillLinked = function() return false end,
        IsTradeSkillGuild = function() return false end,
        GetBaseProfessionInfo = function()
            return { professionID = 164, professionName = "Classic Blacksmithing", skillLevel = 300, maxSkillLevel = 300 }
        end,
        GetAllRecipeIDs = function() return { 1252349, 16729, 999999 } end,
        GetRecipeInfo = function(id)
            if id == 1252349 then return { recipeID = 1252349, name = "Martyr's Legplates", learned = true, outputItemID = 250600 } end
            if id == 16729 then return { recipeID = 16729, name = "Lionheart Helm", learned = true, outputItemID = 12640 } end
            if id == 999999 then return { recipeID = 999999, name = "Unlearned Pattern", learned = false } end
        end,
    }

    -- Fire TRADE_SKILL_LIST_UPDATE!
    NS.SyncFrame:FireEvent("TRADE_SKILL_LIST_UPDATE")

    local f = NS.BuildUI(true)
    NS.SelectProfession("Blacksmithing")
    local qRes = NS.QueryDirectory({ query = "mart", profession = "Blacksmithing" })
    assertEqual(#qRes.recipes, 1, "Martyr's Legplates found under Blacksmithing sidebar after scanning Classic Blacksmithing")
    assertEqual(qRes.recipes[1].name, "Martyr's Legplates", "Exact recipe name matched")
    assertEqual(qRes.recipes[1].onlineCount, 1, "Local player shows 1 online crafter for Martyr's Legplates")
    assertEqual(qRes.recipes[1].crafters[1].name, "zerotier-forevernormal", "Local player listed as crafter")

    -- Verify unlearned recipe was NOT scanned
    local shard = NS.GetActiveShard()
    assertEqual(shard.crafters["zerotier-forevernormal"].recipes["Unlearned Pattern"], nil, "Unlearned recipe excluded")
    assertEqual(shard.crafters["zerotier-forevernormal"].recipes["Lionheart Helm"], true, "Lionheart Helm scanned")

    -- 3. Verify linked trade skill from another player is NOT scanned as local player's recipes
    _G.C_TradeSkillUI.IsTradeSkillLinked = function() return true end
    _G.C_TradeSkillUI.GetAllRecipeIDs = function() return { 20034 } end
    _G.C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionName = "Classic Enchanting" } end
    _G.C_TradeSkillUI.GetRecipeInfo = function(id)
        if id == 20034 then return { recipeID = 20034, name = "Enchant Weapon - Crusader", learned = true } end
    end
    NS.SyncFrame:FireEvent("TRADE_SKILL_LIST_UPDATE")
    assertEqual(shard.crafters["zerotier-forevernormal"].recipes["Enchant Weapon - Crusader"], nil, "Other player's linked trade skill ignored")

    -- 4. Verify GetFilteredRecipeIDs fallback + nil-learned build fallback + majority-vote catalog profession inference
    _G.C_TradeSkillUI.IsTradeSkillLinked = function() return false end
    _G.C_TradeSkillUI.GetAllRecipeIDs = function() return {} end
    _G.C_TradeSkillUI.GetFilteredRecipeIDs = function() return { 20034 } end
    _G.C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionName = "UNKNOWN" } end
    _G.C_TradeSkillUI.GetRecipeInfo = function(id)
        if id == 20034 then return { recipeID = 20034, name = "Enchant Weapon - Crusader" } end -- learned == nil!
    end
    NS.SyncFrame:FireEvent("TRADE_SKILL_LIST_UPDATE")
    assertEqual(shard.crafters["zerotier-forevernormal"].recipes["Enchant Weapon - Crusader"], true, "GetFilteredRecipeIDs + nil-learned fallback scanned Crusader")
    assertEqual(ZTYellowPagesCharDB.professions["Enchanting"] ~= nil, true, "Profession inferred as Enchanting from RecipesCatalog")

    -- 5. /yp debug diagnostics command works cleanly
    local diagLines = NS.GetScanDiagnostics()
    assertTrue(#diagLines >= 4, "GetScanDiagnostics returns 4 diagnostic lines")
    assertTrue(diagLines[1]:find("charDB=3", 1, true) ~= nil, "Diagnostics reports charDB=3 scanned recipes")
    assertEqual(NS.HandleSlashCommand("debug"), true, "/yp debug succeeded")

    -- Restore mocks
    _G.C_TradeSkillUI = origC_TradeSkillUI
    _G.GetProfessions = origGetProfessions
    _G.GetProfessionInfo = origGetProfessionInfo
end)

-- ============================================================================
-- Test 21: v1.0.2 WoW: Forever Surname Deduplication & Whisper Target Sanitization
-- ============================================================================
runTest("21. v1.0.2: WoW Forever First-Name/Surname Canonicalization, SavedVariables Dedupe & Safe Whisper Targets", function()
    resetAddonState()
    mockState.playerName = "Xerotier"
    mockState.realmName = "ForeverNormal"
    mockState.faction = "Horde"

    -- 1. Surname stripping produces identical canonical key whether "Show Only First Name" is on or off
    assertEqual(NS.NormalizeName("Xerotier"), "xerotier-forevernormal", "First name only normalizes cleanly")
    assertEqual(NS.NormalizeName("Xerotier Templar"), "xerotier-forevernormal", "First + Surname collapses to same key")
    assertEqual(NS.NormalizeName("Xerotier Templar-ForeverNormal"), "xerotier-forevernormal", "First + Surname + Realm collapses to same key")
    assertEqual(NS.NormalizeName("xerotier templar-unknownrealm"), "xerotier-forevernormal", "unknownrealm upgrades to live realm")
    assertEqual(NS.FormatDisplayName("xerotier templar-unknownrealm"), "Xerotier", "FormatDisplayName shows clean First Name")

    -- 2. Whisper targets strip surnames and never emit -unknownrealm
    assertEqual(NS.FormatWhisperTarget("xerotier templar-unknownrealm"), "xerotier", "FormatWhisperTarget strips surname & unknownrealm")
    assertEqual(NS.FormatWhisperTarget("Xerotier Templar-ForeverNormal"), "Xerotier-ForeverNormal", "FormatWhisperTarget keeps real realm without surname")
    assertEqual(NS.FormatWhisperTarget("Smithy-ForeverNormal"), "Smithy-ForeverNormal", "Preserves standard Name-Realm target")
    assertTrue(NS.BuildWhisperText("xerotier templar-unknownrealm", "Acolyte's Chain Shirt"):find("^/w xerotier %[via zt%-yp%] Looking for .*Acolyte's Chain Shirt") ~= nil,
        "BuildWhisperText produces clean clickable whisper without surname or unknownrealm")
    assertEqual(NS.BuildServiceWhisperText("xerotier templar-unknownrealm", "Summon: DM North"),
        "/w xerotier [via zt-yp] Looking for Summon: DM North in Orgrimmar, are you available?",
        "BuildServiceWhisperText produces clean service whisper")

    -- 3. Stale duplicate SavedVariables entry ("xerotier templar-unknownrealm") merges cleanly into canonical key
    local shard = NS.GetActiveShard()
    shard.crafters["xerotier-forevernormal"] = {
        source = "addon", online = true, lastSeen = mockState.now, zoneID = 1411, x = 0.5, y = 0.5,
        profession = "Blacksmithing", professions = { Blacksmithing = true },
        recipes = { ["Acolyte's Chain Shirt"] = true },
    }
    shard.crafters["xerotier templar-unknownrealm"] = {
        source = "addon", online = true, lastSeen = mockState.now - 10, zoneID = 1411, x = 0.5, y = 0.5,
        profession = "Blacksmithing", professions = { Blacksmithing = true },
        recipes = { ["Acolyte's Chain Shirt"] = true, ["Big Black Mace"] = true },
    }
    local merged = NS.DeduplicateShardEntities(shard)
    assertEqual(merged, 1, "DeduplicateShardEntities merged 1 stale duplicate")
    assertEqual(shard.crafters["xerotier templar-unknownrealm"], nil, "Stale duplicate key removed")
    assertEqual(shard.crafters["xerotier-forevernormal"].recipes["Big Black Mace"], true, "Recipes preserved on merge")

    -- 4. Incoming CHAT_MSG_ADDON loopback with full surname updates the SAME single entry (1/1, never 2/2)
    NS.HandleAddonMessage(NS.PREFIX, "REC:Blacksmithing^Acolyte's Chain Shirt", "GUILD", "Xerotier Templar-ForeverNormal")
    local qRes = NS.QueryDirectory({ query = "Acolyte's Chain Shirt" })
    assertEqual(#qRes.recipes, 1, "Acolyte's Chain Shirt matched")
    assertEqual(qRes.recipes[1].totalCount, 1, "Exactly 1 crafter (no duplicate self entry!)")
    assertEqual(qRes.recipes[1].onlineCount, 1, "Exactly 1 online crafter")
    assertEqual(qRes.recipes[1].crafters[1].displayName, "Xerotier", "Single clean Xerotier row")
end)

-- ============================================================================
-- Test 22: v1.0.3 Profession & Specialization Shorthand + Full-Name Mouseover Tooltips
-- ============================================================================
runTest("22. v1.0.3: Profession Shorthand ([BS][AS], [LW][TR], [ENG][GN]), DB2 Specs, Search & Full-Name Tooltips", function()
    resetAddonState()
    mockState.playerName = "Xerotier"
    mockState.realmName = "ForeverNormal"
    mockState.faction = "Horde"

    -- 1. All 7 base profession shorthands & 10 specialization sub-tags
    assertEqual(NS.FormatProfessionShortTag("Alchemy", nil, false), "[ALC]", "Alchemy -> [ALC]")
    assertEqual(NS.FormatProfessionShortTag("Blacksmithing", nil, false), "[BS]", "Blacksmithing -> [BS]")
    assertEqual(NS.FormatProfessionShortTag("Blacksmithing", "AS", false), "[BS][AS]", "Armorsmith -> [BS][AS]")
    assertEqual(NS.FormatProfessionShortTag("Blacksmithing", "AXE", false), "[BS][AXE]", "Master Axesmith -> [BS][AXE]")
    assertEqual(NS.FormatProfessionShortTag("Enchanting", nil, false), "[ENC]", "Enchanting -> [ENC]")
    assertEqual(NS.FormatProfessionShortTag("Engineering", "GN", false), "[ENG][GN]", "Gnomish Engineering -> [ENG][GN]")
    assertEqual(NS.FormatProfessionShortTag("Engineering", "GB", false), "[ENG][GB]", "Goblin Engineering -> [ENG][GB]")
    assertEqual(NS.FormatProfessionShortTag("Leatherworking", "DS", false), "[LW][DS]", "Dragonscale -> [LW][DS]")
    assertEqual(NS.FormatProfessionShortTag("Leatherworking", "EL", false), "[LW][EL]", "Elemental -> [LW][EL]")
    assertEqual(NS.FormatProfessionShortTag("Leatherworking", "TR", false), "[LW][TR]", "Tribal -> [LW][TR]")
    assertEqual(NS.FormatProfessionShortTag("Tailoring", nil, false), "[TAIL]", "Tailoring -> [TAIL]")
    assertEqual(NS.FormatProfessionShortTag("Cooking", nil, false), "[COOK]", "Cooking -> [COOK]")
    assertEqual(NS.FormatProfessionFullLabel("Blacksmithing", "AS"), "Blacksmithing - Armorsmith", "Full label with Armorsmith")
    assertEqual(NS.FormatProfessionFullLabel("Leatherworking", "TR"), "Leatherworking - Tribal Leatherworking", "Full label with Tribal")

    -- 2. Verify live WoW Forever DB2 + trainer specialization mappings in RecipesCatalog
    assertEqual(NS.GetCatalogRecipeSpec("Lionheart Helm"), "AS", "Lionheart Helm -> AS")
    assertEqual(NS.GetCatalogRecipeSpec("Phantom Blade"), "WS", "Phantom Blade -> WS")
    assertEqual(NS.GetCatalogRecipeSpec("Arcanite Reaper"), "AXE", "Arcanite Reaper -> AXE")
    assertEqual(NS.GetCatalogRecipeSpec("Hammer of the Titans"), "HAM", "Hammer of the Titans -> HAM")
    assertEqual(NS.GetCatalogRecipeSpec("Sageblade"), "SWD", "Sageblade -> SWD")
    assertEqual(NS.GetCatalogRecipeSpec("Black Dragonscale Breastplate"), "DS", "Black Dragonscale Breastplate -> DS")
    assertEqual(NS.GetCatalogRecipeSpec("Helm of Fire"), "EL", "Helm of Fire -> EL")
    assertEqual(NS.GetCatalogRecipeSpec("Hide of the Wild"), "TR", "Hide of the Wild -> TR")
    assertEqual(NS.GetCatalogRecipeSpec("Gnomish Death Ray"), "GN", "Gnomish Death Ray -> GN")
    assertEqual(NS.GetCatalogRecipeSpec("Goblin Sapper Charge"), "GB", "Goblin Sapper Charge -> GB")
    assertEqual(NS.GetCatalogRecipeSpec("Martyr's Legplates"), nil, "Non-specialized recipe has nil spec")

    -- 3. UI renders Sky-Blue Profession + Amber Specialization Lucide icons on recipe rows and selected header
    local f = NS.BuildUI(true)
    f:Show()
    f.searchBox:SetText("Lionheart Helm")
    NS.RefreshDirectory()
    local row1 = f.recipeRows[1]
    assertTrue(row1 ~= nil and row1:IsShown(), "Lionheart Helm row visible")
    assertTrue(row1.titleText:GetText():find("Media\\Icons\\anvil", 1, true) ~= nil, "Row title contains Blacksmithing anvil Lucide icon")
    assertTrue(row1.titleText:GetText():find("Media\\Icons\\shield", 1, true) ~= nil, "Row title contains Armorsmith shield Lucide icon")
    assertTrue(f.selectedRecipeHeader:GetText():find("Media\\Icons\\anvil", 1, true) ~= nil, "Selected header contains Blacksmithing anvil Lucide icon")
    assertTrue(f.selectedRecipeHeader:GetText():find("Media\\Icons\\shield", 1, true) ~= nil, "Selected header contains Armorsmith shield Lucide icon")

    -- 4. Hovering recipe row & selected header shows Lucide icons paired with FULL profession + specialization names
    _G.GameTooltip.lines = {}
    row1:GetScript("OnEnter")(row1)
    local joinedTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(joinedTip:find("Media\\Icons\\anvil", 1, true) ~= nil, "Row mouseover tooltip includes Blacksmithing anvil icon")
    assertTrue(joinedTip:find("Blacksmithing", 1, true) ~= nil, "Row mouseover tooltip shows full 'Blacksmithing'")
    assertTrue(joinedTip:find("Media\\Icons\\shield", 1, true) ~= nil, "Row mouseover tooltip includes Armorsmith shield icon")
    assertTrue(joinedTip:find("Armorsmith", 1, true) ~= nil, "Row mouseover tooltip shows full 'Armorsmith'")

    -- Also verify hover on Leatherworking (Tribal) recipe
    f.searchBox:SetText("Hide of the Wild")
    NS.RefreshDirectory()
    _G.GameTooltip.lines = {}
    f.selectedRecipeLinkBtn:GetScript("OnEnter")(f.selectedRecipeLinkBtn)
    local lwTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(lwTip:find("Media\\Icons\\paw-print", 1, true) ~= nil, "Selected header mouseover includes Leatherworking paw-print icon")
    assertTrue(lwTip:find("Leatherworking", 1, true) ~= nil, "Selected header mouseover shows full 'Leatherworking'")
    assertTrue(lwTip:find("Media\\Icons\\feather", 1, true) ~= nil, "Selected header mouseover includes Tribal feather icon")
    assertTrue(lwTip:find("Tribal Leatherworking", 1, true) ~= nil, "Selected header mouseover shows full 'Tribal Leatherworking'")

    -- 5. Search works by shorthand AND full specialization name
    local asRes = NS.QueryDirectory({ query = "[as]" })
    assertTrue(#asRes.recipes >= 20, "Searching '[as]' returns Armorsmith recipes")
    local tribalRes = NS.QueryDirectory({ query = "tribal" })
    assertTrue(#tribalRes.recipes >= 20, "Searching 'tribal' returns Tribal Leatherworking recipes")
end)

-- ============================================================================
-- Test 23: v1.1.0 Category-Unique Service Options, Anti-Spoof 1-Listing Cap,
--          NIST SP 800-208 S~ Extra Slots & R~ Top-5 Recommended Star Ranking
-- ============================================================================
runTest("23. v1.1.0: Category-Unique Service Options, Anti-Spoof 1-Listing Cap, NIST LMS R~ Recommended Star & S~ Extra Slots", function()
    resetAddonState()
    mockState.now = 2000000
    mockState.playerName = "Freebie"
    mockState.realmName = "ForeverNormal"
    mockState.faction = "Horde"

    local f = NS.BuildUI(true)
    f:Show()
    f.modeServicesBtn:Click("LeftButton")
    f.serviceAddBtn:Click("LeftButton")
    assertEqual(f.serviceLinkerPanel:IsShown(), true, "+ List My Service panel opened")

    -- 1. Category-unique listing options across all 5 service categories
    NS.SetServiceFormCategory("Dungeons & Raids")
    assertTrue(f.serviceOptionLabel:GetText():find("Role:", 1, true) ~= nil, "Dungeons & Raids shows Role: label")
    assertEqual(f.serviceOptionBtns[1]._optionValue, "All", "Dungeons option #1 == All")
    assertEqual(f.serviceOptionBtns[2]._optionValue, "Tank", "Dungeons option #2 == Tank")
    assertEqual(f.serviceOptionBtns[3]._optionValue, "Healer", "Dungeons option #3 == Healer")
    assertEqual(f.serviceOptionBtns[4]._optionValue, "DPS", "Dungeons option #4 == DPS")
    assertEqual(f.serviceOptionBtns[4]:IsShown(), true, "Dungeons shows all 4 Role pills")

    NS.SetServiceFormCategory("Travel & Water")
    assertTrue(f.serviceOptionLabel:GetText():find("Type:", 1, true) ~= nil, "Travel & Water shows Type: label")
    assertEqual(f.serviceOptionBtns[1]._optionValue, "All", "Travel option #1 == All")
    assertEqual(f.serviceOptionBtns[2]._optionValue, "Portal", "Travel option #2 == Portal")
    assertEqual(f.serviceOptionBtns[3]._optionValue, "Summon", "Travel option #3 == Summon")
    assertEqual(f.serviceOptionBtns[4]._optionValue, "Water", "Travel option #4 == Water")
    assertTrue(f.serviceNoteBox.placeholder:GetText():find("3/3 clickers", 1, true) ~= nil, "Travel note placeholder updated")

    NS.SetServiceFormCategory("Keys & Lockpicking")
    assertTrue(f.serviceOptionLabel:GetText():find("Type:", 1, true) ~= nil, "Keys & Lockpicking shows Type: label")
    assertEqual(f.serviceOptionBtns[1]._optionValue, "All", "Keys option #1 == All")
    assertEqual(f.serviceOptionBtns[2]._optionValue, "Key", "Keys option #2 == Key")
    assertEqual(f.serviceOptionBtns[3]._optionValue, "Lockpicking", "Keys option #3 == Lockpicking")
    assertEqual(f.serviceOptionBtns[4]:IsShown(), false, "Keys hides unused 4th option pill")

    NS.SetServiceFormCategory("Cooldowns")
    assertTrue(f.serviceOptionLabel:GetText():find("Ready:", 1, true) ~= nil, "Cooldowns shows Ready: label")
    assertEqual(f.serviceOptionBtns[1]._optionValue, "Ready Now", "Cooldowns option #1 == Ready Now")
    assertEqual(f.serviceOptionBtns[2]._optionValue, "Scheduled", "Cooldowns option #2 == Scheduled")
    assertEqual(f.serviceOptionBtns[3]:IsShown(), false, "Cooldowns hides 3rd option pill")
    assertEqual(f.serviceOptionBtns[4]:IsShown(), false, "Cooldowns hides 4th option pill")

    NS.SetServiceFormCategory("Quests & Escorts")
    assertTrue(f.serviceOptionLabel:GetText():find("Role:", 1, true) ~= nil, "Quests & Escorts shows Role: label")
    assertEqual(f.serviceOptionBtns[2]._optionValue, "Tank", "Quests & Escorts restores Tank pill")
    assertEqual(f.serviceOptionBtns[4]:IsShown(), true, "Quests & Escorts shows all 4 Role pills")

    -- Tag pill auto-appends to note on non-role category when publishing
    NS.SetServiceFormCategory("Cooldowns")
    f.serviceOptionBtns[2]:Click("LeftButton") -- Scheduled
    f.serviceTitleBox:SetText("Arcanite Bar Transmute CD")
    f.serviceFeeBox:SetText("10g")
    f.serviceNoteBox:SetText("Your mats")
    f.servicePublishBtn:Click("LeftButton")
    local mySvcs = NS.GetMyServices()
    assertEqual(#mySvcs, 1, "1st free service published cleanly")
    assertEqual(mySvcs[1].role, "All", "tag category publishes role == All")
    assertTrue(mySvcs[1].note:find("[Scheduled]", 1, true) ~= nil, "selected Scheduled tag prepended to note")
    assertTrue(f.serviceSlotStatusText:GetText():find("Slots: 1 / 1", 1, true) ~= nil, "slot counter shows 1 / 1")

    -- 2. Local 1-listing cap: updating same ID allowed, 2nd distinct listing blocked with limit_reached + Contact Admin whisper
    local updOk, updItem = NS.AddMyService("Cooldowns", "Arcanite Bar Transmute CD", "All", "8g", "Discounted")
    assertEqual(updOk, true, "updating existing listing ID succeeds while at cap 1/1")
    assertEqual(updItem.fee, "8g", "existing listing fee updated")

    local blkOk, blkErr, blkMeta = NS.AddMyService("Travel & Water", "Portal: Orgrimmar", "All", "2g", "Org Bank")
    assertEqual(blkOk, false, "2nd distinct listing strictly blocked on free 1-slot cap")
    assertEqual(blkErr, "limit_reached", "returns limit_reached error code")
    assertEqual(blkMeta.current, 1, "meta.current == 1")
    assertEqual(blkMeta.limit, 1, "meta.limit == 1")
    assertEqual(blkMeta.admin, "zerotier-forevernormal", "meta.admin resolves primary shard admin")

    -- UI Unlock 1+ Slots button prefills admin contact whisper
    resetMockEvents()
    assertEqual(f.serviceUnlockBtn:IsShown(), true, "Unlock 1+ Slots button visible at free limit")
    f.serviceUnlockBtn:Click("LeftButton")
    assertEqual(#mockState.openedChats, 1, "Unlock 1+ Slots button prefilled admin whisper")
    assertEqual(mockState.openedChats[1],
        "/w zerotier-forevernormal Hey, I'd like to unlock 1+ service listings (or Preferred/Spotlight) on ZT Yellow Pages",
        "admin contact whisper targets primary shard admin")

    -- 3. Anti-spoof network cap: hacked peer sending 3 different SVC: packets without S~ is strictly capped at 1 newest listing
    local spam1 = NS.BuildServicePacket("Spammer-ForeverNormal", mockState.now, {
        category = "Dungeons & Raids", role = "Tank", title = "Spam Listing 1", fee = "5g", note = "first",
    })
    local spam2 = NS.BuildServicePacket("Spammer-ForeverNormal", mockState.now + 1, {
        category = "Travel & Water", role = "All", title = "Spam Listing 2", fee = "5g", note = "second",
    })
    local spam3 = NS.BuildServicePacket("Spammer-ForeverNormal", mockState.now + 2, {
        category = "Keys & Lockpicking", role = "All", title = "Spam Listing 3", fee = "5g", note = "newest",
    })
    mockState.now = 2000000
    assertEqual(NS.HandleAddonMessage(NS.PREFIX, spam1, "CHANNEL", "Spammer-ForeverNormal"), true, "accepted spam #1")
    mockState.now = 2000001
    assertEqual(NS.HandleAddonMessage(NS.PREFIX, spam2, "CHANNEL", "Spammer-ForeverNormal"), true, "accepted spam #2")
    mockState.now = 2000002
    assertEqual(NS.HandleAddonMessage(NS.PREFIX, spam3, "CHANNEL", "Spammer-ForeverNormal"), true, "accepted spam #3")
    local spamItems, spamCount, spamOnlyTitle = NS.GetActiveShard().services["spammer-forevernormal"].items, 0, nil
    for _, it in pairs(spamItems) do spamCount = spamCount + 1; spamOnlyTitle = it.title end
    assertEqual(spamCount, 1, "anti-spoof cap strictly retains exactly 1 listing for unverified peer")
    assertEqual(spamOnlyTitle, "Spam Listing 3", "anti-spoof cap retains the newest listing")

    -- 4. Real NIST SP 800-208 / RFC 8554 LMS Signed Blob containing R~ (Top 5 Preferred) + S~ (Extra Service Slots)
    local V110_TEST_PK = "00000006000000032220cd88eec30e1dde2bb577047da9918f2ff7548ac7be3088bca9cf10cdce19ddaea817c1565f8d4753581477290354"
    local V110_TEST_BLOB = "75|2003600|k1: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|M1~Spotboss-ForeverNormal~Blacksmithing~Lionheart Helm~Realm #1 Smith~2003600;P~Travel & Water~Spotmage-ForeverNormal~Instant portals~2003600;R~Blacksmithing~Prefsmith1-ForeverNormal~1~Fast BS crafts~2003600;R~Lionheart Helm~Prefsmith2-ForeverNormal~2~Free Lionheart craft~2003600;R~Travel & Water~Prefwarlock1-ForeverNormal~1~3/3 DMN clickers~2003600;R~Travel & Water~Prefmage2-ForeverNormal~2~Org/IF portals~2003600;S~Multiprovider-ForeverNormal~3~2003600"

    -- Tampered S~ slots MUST be cryptographically rejected!
    local tamperedBlob = V110_TEST_BLOB:gsub("S~Multiprovider%-ForeverNormal~3~2003600", "S~Multiprovider-ForeverNormal~9~2003600")
    local tampOk, tampErr = NS.ApplySignedSpotlightBlob(tamperedBlob, false, mockState.now, V110_TEST_PK)
    assertEqual(tampOk, false, "tampered S~ LMS blob strictly rejected")
    assertEqual(tampErr, "signature_mismatch", "tampered blob fails LMS signature check")

    -- Genuine NIST SP 800-208 LMS blob verifies cleanly
    local vOk, vVer = NS.ApplySignedSpotlightBlob(V110_TEST_BLOB, false, mockState.now, V110_TEST_PK)
    assertEqual(vOk, true, "genuine v1.1.0 NIST LMS blob verified")
    assertEqual(vVer, 75, "blob version == 75")

    -- Serialize/Parse round-trip preserves R~ and S~
    local ser = NS.SerializeStructuredSpotlights(NS.GetActiveShard().spotlights)
    assertTrue(ser:find("R~Blacksmithing~Prefsmith1-ForeverNormal~1~", 1, true) ~= nil, "serialized blob includes R~ Preferred")
    assertTrue(ser:find("S~Multiprovider-ForeverNormal~3~2003600", 1, true) ~= nil, "serialized blob includes S~ ServiceSlots")
    local reparsed = NS.ParseStructuredSpotlights(ser, mockState.now)
    assertEqual(reparsed.serviceSlots["multiprovider-forevernormal"].maxSlots, 3, "round-trip parsed S~ maxSlots == 3")
    assertEqual(reparsed.preferred["blacksmithing"][1].norm, "prefsmith1-forevernormal", "round-trip parsed R~ rank 1")

    -- Multiprovider now has 3 verified slots both locally AND on remote peers (4th still capped/blocked)
    local mpLim, mpUnlocked = NS.GetPlayerServiceLimit("Multiprovider-ForeverNormal", mockState.now)
    assertEqual(mpLim, 3, "Multiprovider limit == 3")
    assertEqual(mpUnlocked, true, "Multiprovider isUnlocked == true")

    -- Remote peer test: Multiprovider sends 4 SVC: packets -> strictly capped at 3 newest!
    for idx = 1, 4 do
        mockState.now = 2000010 + idx
        local pkt = NS.BuildServicePacket("Multiprovider-ForeverNormal", mockState.now, {
            category = "Travel & Water", role = "All", title = "Multi Remote Svc " .. idx, fee = "5g", note = "slot " .. idx,
        })
        assertEqual(NS.HandleAddonMessage(NS.PREFIX, pkt, "CHANNEL", "Multiprovider-ForeverNormal"), true, "accepted remote multi svc #" .. idx)
    end
    local mpRemoteCnt = 0
    for _ in pairs(NS.GetActiveShard().services["multiprovider-forevernormal"].items) do mpRemoteCnt = mpRemoteCnt + 1 end
    assertEqual(mpRemoteCnt, 3, "remote peer allows 3 verified slots for Multiprovider and caps 4th")

    -- Local player test as Multiprovider: can publish 3 services locally, 4th blocked with limit_reached (limit=3)
    mockState.playerName = "Multiprovider"
    ZTYellowPagesCharDB.myServices = {}
    assertEqual(NS.AddMyService("Dungeons & Raids", "Tank for Hire", "Tank", "25g", "fast"), true, "Multiprovider local svc #1")
    assertEqual(NS.AddMyService("Travel & Water", "Portal: Orgrimmar", "All", "2g", "Org"), true, "Multiprovider local svc #2")
    assertEqual(NS.AddMyService("Keys & Lockpicking", "UBRS Key (Seal of Ascension)", "All", "10g", "Door"), true, "Multiprovider local svc #3")
    local m4Ok, m4Err, m4Meta = NS.AddMyService("Cooldowns", "Mooncloth CD", "All", "15g", "CD")
    assertEqual(m4Ok, false, "Multiprovider local 4th listing blocked at cap 3")
    assertEqual(m4Err, "limit_reached", "4th listing returns limit_reached")
    assertEqual(m4Meta.limit, 3, "meta.limit == 3")
    NS.RefreshServiceLinkerPanel()
    assertTrue(f.serviceSlotStatusText:GetText():find("Slots: 3 / 3 (Verified Extra Slots)", 1, true) ~= nil, "UI shows Verified Extra Slots 3 / 3")

    -- 5. Professions & Services Top-5 Recommended Ranking + Warm-Gold Lucide Star Icon + Hover Tooltip
    mockState.playerName = "Viewer"
    local shard = NS.GetActiveShard()
    local function seedCrafter(name, online)
        local norm = NS.NormalizeName(name)
        shard.crafters[norm] = {
            source = "addon", online = online, lastSeen = online and mockState.now or (mockState.now - 3600),
            zoneID = 1454, x = 0.50, y = 0.50, profession = "Blacksmithing",
            professions = { Blacksmithing = true }, recipes = { ["Lionheart Helm"] = true },
        }
    end
    seedCrafter("Aaregular-ForeverNormal", true)
    seedCrafter("Prefsmith2-ForeverNormal", true)
    seedCrafter("Prefsmith1-ForeverNormal", true)
    seedCrafter("Spotboss-ForeverNormal", true)
    seedCrafter("Offsmith-ForeverNormal", false)
    NS.TouchShardData(shard)

    local lhCrafters = NS.GetRecipeCrafters("Lionheart Helm", { now = mockState.now })
    assertEqual(#lhCrafters, 5, "5 crafters for Lionheart Helm")
    assertEqual(lhCrafters[1].name, "spotboss-forevernormal", "Rank 1: Spotlighted Spotboss")
    assertEqual(lhCrafters[2].name, "prefsmith1-forevernormal", "Rank 2: Recommended #1 Prefsmith1 (Blacksmithing)")
    assertEqual(lhCrafters[3].name, "prefsmith2-forevernormal", "Rank 3: Recommended #2 Prefsmith2 (Lionheart Helm)")
    assertEqual(lhCrafters[4].name, "aaregular-forevernormal", "Rank 4: Regular online Aaregular")
    assertEqual(lhCrafters[5].name, "offsmith-forevernormal", "Rank 5: Offline Offsmith")

    -- Verify warm-gold Lucide star icon on Recommended crafters (NOT [Preferred] text) + tooltip
    assertTrue(lhCrafters[2].formattedText:find("Media\\Icons\\star", 1, true) ~= nil, "Recommended #1 crafter row renders Lucide star icon")
    assertEqual(lhCrafters[2].formattedText:find("[Preferred]", 1, true), nil, "Crafter row uses Lucide star icon instead of [Preferred] text")
    assertTrue(lhCrafters[3].formattedText:find("Media\\Icons\\star", 1, true) ~= nil, "Recommended #2 crafter row renders Lucide star icon")
    assertEqual(lhCrafters[4].formattedText:find("Media\\Icons\\star", 1, true), nil, "Regular crafter row has no Recommended star icon")

    f.modeProfessionsBtn:Click("LeftButton")
    NS.SelectRecipe("Lionheart Helm")
    local prefCrafterRow = f.crafterRows[2]
    assertTrue(prefCrafterRow ~= nil and prefCrafterRow.entryData.name == "prefsmith1-forevernormal", "UI crafter row #2 is Prefsmith1")
    _G.GameTooltip.lines = {}
    prefCrafterRow:GetScript("OnEnter")(prefCrafterRow)
    local crTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(crTip:find("Media\\Icons\\star", 1, true) ~= nil, "Crafter hover tooltip shows Lucide star icon")
    assertTrue(crTip:find("Recommended (#1)", 1, true) ~= nil, "Crafter hover tooltip shows Recommended (#1)")
    assertTrue(crTip:find("Fast BS crafts", 1, true) ~= nil, "Crafter hover tooltip includes preferred note")

    -- Services ranking & Lucide star icon on Travel & Water
    shard.services = {}
    local function seedSvc(name, title, online)
        local norm = NS.NormalizeName(name)
        shard.services[norm] = {
            name = norm, zoneID = 1454, x = 0.50, y = 0.50,
            lastSeen = online and mockState.now or (mockState.now - 3600),
            online = online,
            items = {
                ["travel & water:" .. title:lower()] = {
                    id = "travel & water:" .. title:lower(), category = "Travel & Water",
                    title = title, role = "All", fee = "5g", note = "fast", updatedAt = mockState.now,
                },
            },
        }
    end
    seedSvc("Aaregularsvc-ForeverNormal", "Summon: DM North", true)
    seedSvc("Prefmage2-ForeverNormal", "Portal: Orgrimmar", true)
    seedSvc("Prefwarlock1-ForeverNormal", "Summon: DM North", true)
    seedSvc("Spotmage-ForeverNormal", "Portal: Ironforge", true)
    seedSvc("Offlinesvc-ForeverNormal", "Summon: BRM", false)
    NS.TouchShardData(shard)

    f.modeServicesBtn:Click("LeftButton")
    NS.SelectServiceCategory("Travel & Water")
    local svcRows = f.lastServiceQueryResult.services
    assertEqual(#svcRows, 5, "5 Travel & Water services")
    assertEqual(svcRows[1].provider, "spotmage-forevernormal", "Service Rank 1: Spotlighted Spotmage")
    assertEqual(svcRows[2].provider, "prefwarlock1-forevernormal", "Service Rank 2: Recommended #1 Prefwarlock1")
    assertEqual(svcRows[3].provider, "prefmage2-forevernormal", "Service Rank 3: Recommended #2 Prefmage2")
    assertEqual(svcRows[4].provider, "aaregularsvc-forevernormal", "Service Rank 4: Regular online Aaregularsvc")
    assertEqual(svcRows[5].provider, "offlinesvc-forevernormal", "Service Rank 5: Offline Offlinesvc")

    local uiPrefSvcRow = f.serviceRows[2]
    local uiRegSvcRow = f.serviceRows[4]
    assertTrue(uiPrefSvcRow.providerText:GetText():find("Media\\Icons\\star", 1, true) ~= nil, "Recommended service row renders Lucide star icon")
    assertEqual(uiPrefSvcRow.providerText:GetText():find("[Preferred]", 1, true), nil, "Service row uses Lucide star icon instead of [Preferred] text")
    assertEqual(uiRegSvcRow.providerText:GetText():find("Media\\Icons\\star", 1, true), nil, "Regular service row has no Recommended star icon")

    _G.GameTooltip.lines = {}
    uiPrefSvcRow:GetScript("OnEnter")(uiPrefSvcRow)
    local svcTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(svcTip:find("Media\\Icons\\star", 1, true) ~= nil, "Service hover tooltip shows Lucide star icon")
    assertTrue(svcTip:find("Recommended (#1)", 1, true) ~= nil, "Service hover tooltip shows Recommended (#1)")
    assertTrue(svcTip:find("3/3 DMN clickers", 1, true) ~= nil, "Service hover tooltip includes preferred note")

    -- 6. Automatic Expiry of S~ & R~ drops Multiprovider back to cap 1 and removes Recommended stars
    -- Re-seed Multiprovider with 3 items in shard.services before advancing past expires (2003600)
    shard.services["multiprovider-forevernormal"] = {
        name = "multiprovider-forevernormal", zoneID = 1454, x = 0.5, y = 0.5, lastSeen = mockState.now, online = true,
        items = {
            ["travel & water:a"] = { id = "travel & water:a", category = "Travel & Water", title = "A", role = "All", fee = "1g", note = "", updatedAt = 2000011 },
            ["travel & water:b"] = { id = "travel & water:b", category = "Travel & Water", title = "B", role = "All", fee = "1g", note = "", updatedAt = 2000012 },
            ["travel & water:c"] = { id = "travel & water:c", category = "Travel & Water", title = "C", role = "All", fee = "1g", note = "", updatedAt = 2000013 },
        },
    }
    mockState.now = 2004000
    NS.PruneExpiredSpotlights(mockState.now)
    local expLim, expUnlocked = NS.GetPlayerServiceLimit("Multiprovider-ForeverNormal", mockState.now)
    assertEqual(expLim, 1, "expired S~ drops Multiprovider back to cap 1")
    assertEqual(expUnlocked, false, "expired S~ clears isUnlocked")
    local afterExpCnt = 0
    for _ in pairs(shard.services["multiprovider-forevernormal"].items) do afterExpCnt = afterExpCnt + 1 end
    assertEqual(afterExpCnt, 1, "expired S~ automatically pruned Multiprovider cached listings from 3 to 1")
    local expPref = NS.GetPreferredEntry("Prefsmith1-ForeverNormal", { "Lionheart Helm", "Blacksmithing", "*" }, mockState.now)
    assertEqual(expPref, false, "expired R~ removes Recommended status")
    local expCrafters = NS.GetRecipeCrafters("Lionheart Helm", { now = mockState.now })
    for i = 1, #expCrafters do
        assertEqual(expCrafters[i].isPreferred, false, "no crafter retains Recommended after expiry")
        assertEqual(expCrafters[i].formattedText:find("Media\\Icons\\star", 1, true), nil, "star icon removed after expiry")
    end
end)

runTest("24. v1.1.0: Character Search 5-Tier Stacked Progress Bar, Inverse #/# Labels & Per-Profession % Tabs", function()
    resetAddonState()
    local shard = NS.GetActiveShard()

    -- Seed a dual-profession crafter (Blacksmithing + Engineering) with recipes across rarities
    local bsCommon, bsUncommon, bsRare, bsEpic = nil, nil, nil, nil
    local engCommon, engRare, engEpic = nil, nil, nil
    local bsCatTotal, engCatTotal = 0, 0
    local _, catList = NS.BuildCatalogIndex()
    for i = 1, #catList do
        local c = catList[i]
        if c.profession == "Blacksmithing" and NS.IsRecipeCraftableBySpec(c, nil) then
            bsCatTotal = bsCatTotal + 1
            if c.quality == 1 and not bsCommon then bsCommon = c.name
            elseif c.quality == 2 and not bsUncommon then bsUncommon = c.name
            elseif c.quality == 3 and not bsRare then bsRare = c.name
            elseif c.quality == 4 and not bsEpic then bsEpic = c.name end
        elseif c.profession == "Engineering" and NS.IsRecipeCraftableBySpec(c, nil) then
            engCatTotal = engCatTotal + 1
            if c.quality == 1 and not engCommon then engCommon = c.name
            elseif c.quality == 3 and not engRare then engRare = c.name
            elseif c.quality == 4 and not engEpic then engEpic = c.name end
        end
    end
    assertTrue(bsCommon and bsUncommon and bsRare and bsEpic, "catalog has BS Common/Uncommon/Rare/Epic recipes")
    assertTrue(engCommon and engRare and engEpic, "catalog has Eng Common/Rare/Epic recipes")

    local norm = NS.NormalizeName("Xerotier-ForeverNormal")
    shard.crafters[norm] = {
        name = norm, profession = "Blacksmithing", zoneID = 1454, x = 0.50, y = 0.50,
        lastSeen = mockState.now, online = true,
        recipes = {
            [bsCommon] = true, [bsUncommon] = true, [bsRare] = true, [bsEpic] = true,
            [engCommon] = true, [engRare] = true, [engEpic] = true,
        },
    }
    NS.TouchShardData(shard)

    -- 1. Pure data helper returns exact per-profession 5-tier breakdown (no Overall tab)
    local prog = NS.GetCharacterRecipeProgress("Xerotier-ForeverNormal", { now = mockState.now })
    assertTrue(prog ~= nil, "GetCharacterRecipeProgress returned progress table")
    assertEqual(#prog.professions, 2, "exactly 2 professions detected (Blacksmithing, Engineering)")
    assertEqual(prog.professions[1].profession, "Blacksmithing", "prof 1 is Blacksmithing")
    assertEqual(prog.professions[1].learned, 4, "Blacksmithing has 4 learned recipes")
    assertEqual(prog.professions[1].total, bsCatTotal, "Blacksmithing catalog total matches catalog")
    assertEqual(#prog.professions[1].tiers, 5, "Blacksmithing has all 5 quality tiers")
    assertEqual(prog.professions[1].tiers[1].key, "Common", "tier 1 Common")
    assertEqual(prog.professions[1].tiers[1].learned, 1, "tier 1 learned == 1")
    assertEqual(prog.professions[1].tiers[5].key, "Legendary", "tier 5 Legendary")
    assertEqual(prog.professions[1].tiers[5].learned, 0, "tier 5 learned == 0")
    assertEqual(prog.professions[1].tiers[5].total, 1, "tier 5 total == 1")
    assertEqual(prog.professions[2].profession, "Engineering", "prof 2 is Engineering")
    assertEqual(prog.professions[2].learned, 3, "Engineering has 3 learned recipes")
    assertEqual(prog.professions[2].total, engCatTotal, "Engineering catalog total matches catalog")

    -- 2. UI hides progress card when no character is searched, and shows it on character search
    local f = NS.BuildUI(true)
    f:Show()
    assertEqual(f.charProgressCard:IsShown(), false, "charProgressCard hidden during normal browsing")
    assertEqual(f.recipeListCard:GetHeight(), 178, "recipeListCard full 178px when card hidden")

    NS.SetSearchScope("players")
    f.searchBox:SetText("xerotier")
    NS.RefreshDirectory()

    assertEqual(f.charProgressCard:IsShown(), true, "charProgressCard shown when searching Xerotier")
    assertEqual(f.recipeListCard:GetHeight(), 120, "recipeListCard shrinks cleanly to 120px below card")
    assertTrue(f.charProgressCard.nameText:GetText():find("Xerotier", 1, true) ~= nil, "card displays player name")

    -- Verify per-profession % tabs only (2 shown, no Overall/All tab)
    local t1, t2, t3 = f.charProgressCard.profTabs[1], f.charProgressCard.profTabs[2], f.charProgressCard.profTabs[3]
    assertEqual(t1:IsShown(), true, "tab 1 shown")
    assertEqual(t2:IsShown(), true, "tab 2 shown")
    assertEqual(t3:IsShown(), false, "tab 3 hidden (no Overall/All tab)")
    assertTrue(t1:GetText():find("Blacksmithing", 1, true) ~= nil and t1:GetText():find("%", 1, true) ~= nil, "tab 1 shows Blacksmithing %")
    assertTrue(t2:GetText():find("Engineering", 1, true) ~= nil and t2:GetText():find("%", 1, true) ~= nil, "tab 2 shows Engineering %")

    -- Verify all 5 stacked segments with inverse-color "#/# #%" labels (no dash)
    local totalSegW = 0
    for i = 1, 5 do
        local seg = f.charProgressCard.barSegments[i]
        assertEqual(seg:IsShown(), true, "tier segment " .. i .. " shown")
        assertTrue(seg.shadowLabel:GetText():find("%d+/%d+ %d+%%") ~= nil, "segment " .. i .. " shadowLabel contains #/# #%")
        assertEqual(seg.shadowLabel:GetText():find(" - ", 1, true), nil, "segment " .. i .. " shadowLabel omits dash")
        assertTrue(seg.solidLabel:GetText():find("|cff05070d", 1, true) ~= nil, "segment " .. i .. " solidLabel uses inverse dark text")
        assertTrue(seg.solidLabel:GetText():find("%d+/%d+ %d+%%") ~= nil, "segment " .. i .. " solidLabel contains #/# #%")
        totalSegW = totalSegW + seg:GetWidth()
    end
    assertTrue(totalSegW <= 452, "all 5 stacked segments fit within 452px barTrack")
    assertEqual(f.charProgressCard.barSegments[5].fillClip:IsShown(), false, "Legendary 0/1 hides solid fillClip")
    assertEqual(f.charProgressCard.barSegments[5]._labelText, "0/1 0%", "Legendary label is 0/1 0%")

    -- Hovering a segment displays profession + rarity learned/missing breakdown in tooltip
    _G.GameTooltip.lines = {}
    f.charProgressCard.barSegments[3]:GetScript("OnEnter")(f.charProgressCard.barSegments[3])
    local segTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(segTip:find("Blacksmithing - Rare", 1, true) ~= nil, "segment tooltip shows Blacksmithing - Rare")
    assertTrue(segTip:find("Learned: 1 /", 1, true) ~= nil, "segment tooltip shows Learned count")
    assertTrue(segTip:find("Missing:", 1, true) ~= nil, "segment tooltip shows Missing count")

    -- 3. Clicking Engineering tab switches stacked bar AND filters recipes underneath to Engineering
    t2:Click("LeftButton")
    assertEqual(NS.UIState.selectedCharProgressProf, "Engineering", "clicking tab 2 switches active card profession to Engineering")
    assertEqual(NS.UIState.selectedProfession, "Engineering", "clicking tab 2 filters recipe list to Engineering")
    assertEqual(#f.lastQueryResult.recipes, 3, "recipe list filtered to Xerotier's 3 Engineering recipes")
    assertEqual(f.charProgressCard.barSegments[2].fillClip:IsShown(), false, "Engineering Uncommon 0 learned hides solid fillClip")

    -- 4. Clearing search hides progress card and restores full 178px recipe list
    f.searchBox:SetText("")
    NS.SelectProfession(nil)
    assertEqual(f.charProgressCard:IsShown(), false, "clearing search hides charProgressCard")
    assertEqual(f.recipeListCard:GetHeight(), 178, "clearing search restores recipeListCard to 178px")
    assertEqual(NS.GetRecipeScrollState().visibleRows, 4, "restores 4 visible recipe rows")
end)

runTest("25. v1.1.3: Character Title Bar Profession + URL Lucide Link Button & PL P2P Profession Link Sync", function()
    resetAddonState()
    mockState.setItemRefCalls = {}
    mockState.modernTradeSkill = {
        ready = true,
        baseProfession = { professionName = "Classic Blacksmithing", skillLevel = 300, maxSkillLevel = 300, professionID = 164 },
        childProfession = nil,
        recipeIDs = { 16729 },
        recipes = {
            [16729] = { recipeID = 16729, name = "Lionheart Helm", learned = true, outputItemID = 12640 },
        },
        schematics = {},
        listLink = "|cffffd000|Htrade:Player-4372-0001A2B3:3100:300:300:ABCDEF1234567890|h[Blacksmithing]|h|r",
    }

    -- 1. Scanning modern profession captures GetTradeSkillListLink(), hydrates shard, and queues <=200B PL: packet(s)
    local queued, scanned = NS.ScanModernTradeSkill(true)
    assertEqual(scanned, 1, "scanned 1 recipe")
    assertTrue(queued >= 2, "queued REC + PL packets")
    local selfLink, selfPayload = NS.GetCharacterProfessionLink("Zertier-ForeverNormal", "Blacksmithing")
    assertTrue(selfLink ~= nil and selfLink:find("|Htrade:Player%-4372%-0001A2B3:3100", 1) ~= nil, "captured & hydrated local Blacksmithing trade link")
    assertEqual(selfPayload, "trade:Player-4372-0001A2B3:3100:300:300:ABCDEF1234567890", "exact trade payload extracted")

    -- 2. Chunked PL: packet builder stays strictly <= 200B even for long bitmaps and reassembles cleanly on peers
    local longBitmap = string.rep("A1B2C3D4", 35) -- 280 chars -> multi-chunk PL:
    local remoteLink = "|cffffd000|Htrade:Player-4372-0009F001:4036:300:300:" .. longBitmap .. "|h[Engineering]|h|r"
    local plPackets = NS.BuildProfessionLinkPackets("Engineering", remoteLink)
    assertTrue(#plPackets >= 2, "long profession link splits into >=2 PL: chunks")
    for i = 1, #plPackets do
        assertTrue(#plPackets[i] <= 200, "PL chunk " .. i .. " strictly <= 200 bytes (" .. #plPackets[i] .. ")")
        assertEqual(NS.HandleAddonMessage(NS.PREFIX, plPackets[i], "GUILD", "Xerotier-ForeverNormal"), true, "peer accepted PL chunk " .. i)
    end
    local rxLink, rxPayload = NS.GetCharacterProfessionLink("Xerotier-ForeverNormal", "Engineering")
    assertTrue(rxLink ~= nil and rxPayload == ("trade:Player-4372-0009F001:4036:300:300:" .. longBitmap), "peer reassembled full multi-chunk Engineering trade link")

    -- Also seed a Blacksmithing recipe + link for Xerotier so both tabs have icons and switch cleanly
    local bsPkts = NS.BuildProfessionLinkPackets("Blacksmithing", "|cffffd000|Htrade:Player-4372-0009F001:3100:300:300:BSBIT001|h[Blacksmithing]|h|r")
    for i = 1, #bsPkts do NS.HandleAddonMessage(NS.PREFIX, bsPkts[i], "GUILD", "Xerotier-ForeverNormal") end
    local shard = NS.GetActiveShard()
    shard.crafters["xerotier-forevernormal"].recipes["Lionheart Helm"] = true
    shard.crafters["xerotier-forevernormal"].recipes["Arcanite Dragonling"] = true
    NS.TouchShardData(shard)

    -- 3. UI Character Progress Card displays BOTH static [Profession + URL] Lucide link buttons and tab Lucide icons
    local f = NS.BuildUI(true)
    f:Show()
    NS.SetSearchScope("players")
    f.searchBox:SetText("xerotier")
    NS.RefreshDirectory()

    local cpc = f.charProgressCard
    assertEqual(cpc:IsShown(), true, "charProgressCard visible")
    assertTrue(cpc.profLinkBtns[1] ~= nil and cpc.profLinkBtns[1]:IsShown(), "static profLinkBtns[1] (Blacksmithing) visible")
    assertTrue(cpc.profLinkBtns[2] ~= nil and cpc.profLinkBtns[2]:IsShown(), "static profLinkBtns[2] (Engineering) visible simultaneously")
    assertEqual(cpc.profLinkBtns[3]:IsShown(), false, "unused profLinkBtns[3] hidden")
    assertEqual(cpc.profLinkBtns[1]._profIconPath, NS.LUCIDE_ICON_BASE .. "anvil", "static button #1 shows Blacksmithing anvil Lucide icon")
    assertEqual(cpc.profLinkBtns[1]._urlIconPath, NS.LUCIDE_ICON_BASE .. "external-link", "static button #1 shows URL external-link Lucide icon")
    assertEqual(cpc.profLinkBtns[2]._profIconPath, NS.LUCIDE_ICON_BASE .. "cog", "static button #2 shows Engineering cog Lucide icon")
    assertEqual(cpc.profLinkBtns[2]._urlIconPath, NS.LUCIDE_ICON_BASE .. "external-link", "static button #2 shows URL external-link Lucide icon")
    assertTrue(cpc.profTabs[1]:GetText():find("Media\\Icons\\anvil", 1, true) ~= nil, "Blacksmithing tab includes anvil Lucide icon")
    assertTrue(cpc.profTabs[2]:GetText():find("Media\\Icons\\cog", 1, true) ~= nil, "Engineering tab includes cog Lucide icon")

    -- Clicking static button #1 opens Blacksmithing in-game profession window via SetItemRef
    mockState.setItemRefCalls = {}
    cpc.profLinkBtns[1]:Click("LeftButton")
    assertEqual(#mockState.setItemRefCalls, 1, "clicking static button #1 invokes SetItemRef")
    assertEqual(mockState.setItemRefCalls[1].link, "trade:Player-4372-0009F001:3100:300:300:BSBIT001", "SetItemRef opened Xerotier's Blacksmithing window")

    -- Clicking static button #2 opens Engineering DIRECTLY without switching tabs first!
    mockState.setItemRefCalls = {}
    cpc.profLinkBtns[2]:Click("LeftButton")
    assertEqual(#mockState.setItemRefCalls, 1, "clicking static button #2 invokes SetItemRef directly")
    assertTrue(mockState.setItemRefCalls[1].link:find("^trade:Player%-4372%-0009F001:4036:") ~= nil, "SetItemRef opened Xerotier's Engineering window directly")

    -- Hovering static button #1 shows tooltip with profession + URL Lucide icons and open/shift hints
    _G.GameTooltip.lines = {}
    cpc.profLinkBtns[1]:GetScript("OnEnter")(cpc.profLinkBtns[1])
    local lTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(lTip:find("Media\\Icons\\anvil", 1, true) ~= nil, "link tooltip shows profession Lucide icon")
    assertTrue(lTip:find("Media\\Icons\\external-link", 1, true) ~= nil, "link tooltip shows external-link Lucide icon")
    assertTrue(lTip:find("Click to open in-game profession window", 1, true) ~= nil, "link tooltip shows open hint")

    -- Switching to Engineering tab keeps BOTH static buttons in place (button #1 stays anvil, button #2 stays cog)
    cpc.profTabs[2]:Click("LeftButton")
    assertEqual(cpc.profLinkBtns[1]._profIconPath, NS.LUCIDE_ICON_BASE .. "anvil", "static button #1 remains Blacksmithing anvil after tab switch")
    assertEqual(cpc.profLinkBtns[2]._profIconPath, NS.LUCIDE_ICON_BASE .. "cog", "static button #2 remains Engineering cog after tab switch")

    -- Shift-clicking static button #2 links Engineering into in-game chat
    resetMockEvents()
    mockState.shiftDown = true
    cpc.profLinkBtns[2]:Click("LeftButton")
    mockState.shiftDown = false
    assertEqual(#mockState.insertedLinks, 1, "Shift-clicking static button #2 inserts trade link into chat")
    assertTrue(mockState.insertedLinks[1]:find("|Htrade:Player%-4372%-0009F001:4036:", 1) ~= nil, "inserted chat link is Xerotier's Engineering link")
end)

runTest("26. v1.1.6: Default Sort Order (Online -> Closest -> Highest Progress -> Alphabetical)", function()
    resetAddonState()
    local shard = NS.GetActiveShard()

    -- Collect real base (unspecialized) Blacksmithing & Engineering recipes from the catalog
    local bsList, engList = {}, {}
    local _, catList = NS.BuildCatalogIndex()
    for i = 1, #catList do
        local c = catList[i]
        if c.profession == "Blacksmithing" and NS.IsRecipeCraftableBySpec(c, nil) and #bsList < 12 then bsList[#bsList + 1] = c.name
        elseif c.profession == "Engineering" and NS.IsRecipeCraftableBySpec(c, nil) and #engList < 12 then engList[#engList + 1] = c.name end
    end
    assertEqual(#bsList, 12, "12 catalog Blacksmithing recipes collected")
    assertEqual(#engList, 12, "12 catalog Engineering recipes collected")

    local function seedDualCrafter(name, bsCount, engCount, online, zoneID, x, y)
        local norm = NS.NormalizeName(name)
        local recMap = {}
        for i = 1, bsCount do recMap[bsList[i]] = true end
        for i = 1, engCount do recMap[engList[i]] = true end
        shard.crafters[norm] = {
            name = norm, profession = "Blacksmithing",
            zoneID = zoneID or 1454, x = x or 0.50, y = y or 0.50,
            lastSeen = online and mockState.now or (mockState.now - 3600),
            online = online,
            recipes = recMap,
        }
    end

    -- Local player is in Orgrimmar (1454) at (0.50, 0.50)
    -- Closecrafter is right next to player (dist 0.00) with only 2 BS -> must beat farther crafters!
    -- At equal distance (0.10 away): Charlie (11 BS, 2 Eng) vs Bravo (6 BS, 5 Eng) vs Alpha (2 BS, 10 Eng)
    -- At equal distance (0.10) & equal BS (6): Aaron (6 BS) vs Bravo (6 BS) -> Alphabetical (Aaron before Bravo)
    -- Offlinehigh (9 BS, offline) vs Offlinelow (1 BS, offline) -> Offline sorted by Highest Progress
    seedDualCrafter("Closecrafter-ForeverNormal", 2, 2, true, 1454, 0.50, 0.50)
    seedDualCrafter("Alpha-ForeverNormal", 2, 10, true, 1454, 0.60, 0.50)
    seedDualCrafter("Bravo-ForeverNormal", 6, 5, true, 1454, 0.60, 0.50)
    seedDualCrafter("Aaron-ForeverNormal", 6, 5, true, 1454, 0.60, 0.50)
    seedDualCrafter("Charlie-ForeverNormal", 11, 2, true, 1454, 0.60, 0.50)
    seedDualCrafter("Farzone-ForeverNormal", 12, 12, true, 1456, 0.50, 0.50) -- Thunder Bluff (different zone)
    seedDualCrafter("Offlinehigh-ForeverNormal", 9, 1, false, 1454, 0.50, 0.50)
    seedDualCrafter("Offlinelow-ForeverNormal", 1, 1, false, 1454, 0.50, 0.50)
    NS.TouchShardData(shard)

    -- 1. Filtered to Blacksmithing:
    -- Online: Closecrafter (closest) -> Charlie (11 BS) -> Aaron (6 BS, A) -> Bravo (6 BS, B) -> Alpha (2 BS) -> Farzone (other zone)
    -- Offline: Offlinehigh (9 BS) -> Offlinelow (1 BS)
    local bsCrafters = NS.GetRecipeCrafters(bsList[1], { profession = "Blacksmithing", now = mockState.now })
    assertEqual(#bsCrafters, 8, "8 crafters for shared BS recipe")
    assertEqual(bsCrafters[1].name, "closecrafter-forevernormal", "Rank 1 (Closest): Closecrafter")
    assertEqual(bsCrafters[2].name, "charlie-forevernormal", "Rank 2 (Equal dist, Highest BS): Charlie (11)")
    assertEqual(bsCrafters[3].name, "aaron-forevernormal", "Rank 3 (Equal dist & BS, Alphabetical): Aaron")
    assertEqual(bsCrafters[4].name, "bravo-forevernormal", "Rank 4 (Equal dist & BS, Alphabetical): Bravo")
    assertEqual(bsCrafters[5].name, "alpha-forevernormal", "Rank 5 (Equal dist, Lowest BS): Alpha (2)")
    assertEqual(bsCrafters[6].name, "farzone-forevernormal", "Rank 6 (Different zone): Farzone")
    assertEqual(bsCrafters[7].name, "offlinehigh-forevernormal", "Offline Rank 1 (Highest BS): Offlinehigh (9)")
    assertEqual(bsCrafters[8].name, "offlinelow-forevernormal", "Offline Rank 2: Offlinelow (1)")
    assertTrue(bsCrafters[2].formattedText:find("%%", 1) ~= nil, "online crafter row displays progress %")
    assertTrue(bsCrafters[7].formattedText:find("%%", 1) ~= nil, "offline crafter row displays progress %")

    -- 2. Filtered to Engineering: equidistant group flips to Alpha (10 Eng) -> Aaron (5) -> Bravo (5) -> Charlie (2)!
    local engCrafters = NS.GetRecipeCrafters(engList[1], { profession = "Engineering", now = mockState.now })
    assertEqual(engCrafters[1].name, "closecrafter-forevernormal", "Eng Rank 1 (Closest): Closecrafter")
    assertEqual(engCrafters[2].name, "alpha-forevernormal", "Eng Rank 2 (Highest Eng): Alpha (10)")
    assertEqual(engCrafters[3].name, "aaron-forevernormal", "Eng Rank 3 (Tie 5, Alphabetical): Aaron")
    assertEqual(engCrafters[4].name, "bravo-forevernormal", "Eng Rank 4 (Tie 5, Alphabetical): Bravo")
    assertEqual(engCrafters[5].name, "charlie-forevernormal", "Eng Rank 5 (Lowest Eng): Charlie (2)")

    -- 3. QueryDirectory matchedPlayers follows identical Online -> Closest -> Highest Progress -> Alphabetical order
    local qBs = NS.QueryDirectory({ query = "a", scope = "players", profession = "Blacksmithing", now = mockState.now })
    assertEqual(qBs.matchedPlayers[1].name, "closecrafter-forevernormal", "matchedPlayers BS #1 (Closest): Closecrafter")
    assertEqual(qBs.matchedPlayers[2].name, "charlie-forevernormal", "matchedPlayers BS #2 (Highest BS): Charlie")
    assertEqual(qBs.matchedPlayers[3].name, "aaron-forevernormal", "matchedPlayers BS #3 (Tie, Alpha): Aaron")
    assertEqual(qBs.matchedPlayers[4].name, "bravo-forevernormal", "matchedPlayers BS #4 (Tie, Alpha): Bravo")
    assertEqual(qBs.matchedPlayers[5].name, "alpha-forevernormal", "matchedPlayers BS #5: Alpha")

    local qEng = NS.QueryDirectory({ query = "a", scope = "players", profession = "Engineering", now = mockState.now })
    assertEqual(qEng.matchedPlayers[1].name, "closecrafter-forevernormal", "matchedPlayers Eng #1 (Closest): Closecrafter")
    assertEqual(qEng.matchedPlayers[2].name, "alpha-forevernormal", "matchedPlayers Eng #2 (Highest Eng): Alpha")
    assertEqual(qEng.matchedPlayers[3].name, "aaron-forevernormal", "matchedPlayers Eng #3 (Tie, Alpha): Aaron")

    -- 4. UI crafter hover tooltip shows exact filtered profession progress
    local f = NS.BuildUI(true)
    f:Show()
    NS.SelectProfession("Blacksmithing")
    NS.SelectRecipe(bsList[1])
    assertEqual(f.crafterRows[2].entryData.name, "charlie-forevernormal", "UI crafter row #2 is Charlie")
    _G.GameTooltip.lines = {}
    f.crafterRows[2]:GetScript("OnEnter")(f.crafterRows[2])
    local tip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(tip:find("Blacksmithing Progress: 11 /", 1, true) ~= nil, "crafter tooltip displays Blacksmithing Progress: 11 / ...")
end)

runTest("27. v1.1.7-v1.2.0: My Profs Ranked-Only Filtering, Compact Icon Pills, Frame-Only Anchors & Phantom Guard", function()
    resetAddonState()
    mockState.playerName = "Xerotier"
    local shard = NS.GetActiveShard()

    -- Seed Xerotier's synced base Blacksmithing recipes in shard (unspecialized -> craftable total = 428)
    local bsNames = {}
    local bsBaseTotal = 0
    local _, catList = NS.BuildCatalogIndex()
    for i = 1, #catList do
        if catList[i].profession == "Blacksmithing" and NS.IsRecipeCraftableBySpec(catList[i], nil) then
            bsBaseTotal = bsBaseTotal + 1
            if #bsNames < 110 then bsNames[#bsNames + 1] = catList[i].name end
        end
    end
    local expectedPctStr = string.format("%.1f%%", (110 / bsBaseTotal) * 100)
    local expectedMiss = bsBaseTotal - 110
    local recMap = {}
    for i = 1, #bsNames do recMap[bsNames[i]] = true end
    local me = NS.NormalizeName("Xerotier-ForeverNormal")
    shard.crafters[me] = {
        name = me, profession = "Blacksmithing", zoneID = 1454, x = 0.50, y = 0.50,
        lastSeen = mockState.now, online = true, recipes = recMap,
    }
    NS.TouchShardData(shard)

    -- 1. GetPlayerCraftingProfessions still detects Blacksmithing from shard fallback with canonical skillLineID=164
    local profs = NS.GetPlayerCraftingProfessions()
    assertEqual(#profs, 1, "detected 1 profession from shard fallback")
    assertEqual(profs[1].name, "Blacksmithing", "detected Blacksmithing")
    assertEqual(profs[1].skillLineID, 164, "canonical Blacksmithing skillLineID=164 attached")

    -- 2. Ranked-only filter: Blacksmithing (300/300) + Cooking (300/300) shown, unranked Tailoring (rank=0) EXCLUDED!
    mockState.skillLines = {
        { name = "Blacksmithing", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Tailoring", isHeader = false, rank = 0, maxRank = 0 },
        { name = "Cooking", isHeader = false, rank = 300, maxRank = 300 },
    }
    local ranked = NS.GetPlayerRankedProfessions()
    assertEqual(#ranked, 2, "GetPlayerRankedProfessions returns strictly ranked (rank > 0) profs")
    assertEqual(ranked[1].name, "Blacksmithing", "ranked[1] == Blacksmithing")
    assertEqual(ranked[2].name, "Cooking", "ranked[2] == Cooking (unranked Tailoring excluded)")

    -- 3. Header My Profs renders compact 26x22 Lucide icon pills with live progress mouseover tooltip
    local f = NS.BuildUI(true)
    f:Show()
    local b1, b2, b3 = f.myProfButtons[1], f.myProfButtons[2], f.myProfButtons[3]
    assertEqual(b1:IsShown(), true, "My Profs icon pill 1 visible")
    assertEqual(b2:IsShown(), true, "My Profs icon pill 2 visible")
    assertEqual(b3:IsShown(), false, "unranked Tailoring NOT shown in header")
    assertEqual(f.myProfEmptyText:IsShown(), false, "No crafting profs hidden")
    assertEqual(b1:GetWidth(), 26, "pill 1 compact 26px icon width")
    assertEqual(b1._iconTexture, NS.GetProfessionLucideIcon("Blacksmithing"), "pill 1 uses Blacksmithing Lucide icon")
    assertEqual(b1._profLearned, 110, "pill tracks learned == 110")
    assertEqual(b1._profTotal, bsBaseTotal, "pill tracks craftable base total == " .. tostring(bsBaseTotal))

    _G.GameTooltip.lines = {}
    b1:GetScript("OnEnter")(b1)
    local pTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(pTip:find("Blacksmithing", 1, true) ~= nil, "pill tooltip shows Blacksmithing")
    assertTrue(pTip:find("(300 / 300)", 1, true) ~= nil, "pill tooltip shows (300 / 300)")
    assertTrue(pTip:find(string.format("Progress: 110 / %d (%s)", bsBaseTotal, expectedPctStr), 1, true) ~= nil, "pill tooltip shows craftable Progress %")
    assertTrue(pTip:find(tostring(expectedMiss) .. " missing", 1, true) ~= nil, "pill tooltip shows missing count")
    assertTrue(pTip:find("Click to view progress & how to get missing recipes", 1, true) ~= nil, "pill tooltip shows click hint")

    -- 4. Left-clicking My Profs icon pill opens My Progress modal directly on Blacksmithing!
    local clickFn = b1:GetScript("OnClick")
    assertTrue(type(clickFn) == "function", "pill has OnClick handler")
    clickFn(b1, "LeftButton")
    assertEqual(f.myProgressPanel:IsShown(), true, "clicking My Profs icon opens f.myProgressPanel modal")
    assertEqual(f.centerDirPanel:IsShown(), false, "center directory hidden while My Progress modal is open")
    assertEqual(NS.UIState.myProgressProf, "Blacksmithing", "My Progress modal focuses Blacksmithing")
    -- Clicking the same icon again toggles the modal closed
    clickFn(b1, "LeftButton")
    assertEqual(f.myProgressPanel:IsShown(), false, "clicking active My Profs icon closes modal")
    assertEqual(f.centerDirPanel:IsShown(), true, "center directory restored after closing modal")

    -- 5. Regression guard: My Profs container & buttons MUST NOT anchor to any FontString/Texture Region
    local function assertFrameOnlyAnchorChain(widget, label)
        local cur = widget
        local hops = 0
        while cur and cur._points and cur._points[1] and hops < 10 do
            local target = cur._points[1][2]
            if not target or target == _G.UIParent then break end
            assertTrue(target._type ~= "FontString" and target._type ~= "Texture",
                label .. " must not anchor to Region (" .. tostring(target._type) .. ")")
            cur = target
            hops = hops + 1
        end
    end
    assertFrameOnlyAnchorChain(f.myProfsContainer, "myProfsContainer")
    assertFrameOnlyAnchorChain(b1, "myProfButtons[1]")

    -- 6. Regression guard: unlearned C_Spell.GetSpellInfo with nil spellID must NOT add phantom Tailoring(0)
    mockState.modernSpellInfo["Tailoring"] = { name = "Tailoring", spellID = nil }
    local profsNoPhantom = NS.GetPlayerRankedProfessions()
    assertEqual(#profsNoPhantom, 2, "unlearned Tailoring with nil spellID is not falsely included")
    mockState.modernSpellInfo["Tailoring"] = nil
end)

runTest("28. v1.2.0: My Profession Progress Modal, Missing Recipes, Interactive 5-Tier Filter & WoW Forever Sources", function()
    resetAddonState()
    mockState.playerName = "Xerotier"
    mockState.skillLines = {
        { name = "Alchemy", isHeader = false, rank = 300, maxRank = 300 },
        { name = "Blacksmithing", isHeader = false, rank = 300, maxRank = 300 },
    }
    local shard = NS.GetActiveShard()
    local me = NS.NormalizeName("Xerotier-ForeverNormal")

    -- Seed a handful of learned Alchemy + Blacksmithing recipes so most are missing
    shard.crafters[me] = {
        name = me, profession = "Alchemy", zoneID = 1454, x = 0.50, y = 0.50,
        lastSeen = mockState.now, online = true,
        recipes = {
            ["Minor Healing Potion"] = true,
            ["Swiftness Potion"] = true,
            ["Rough Sharpening Stone"] = true,
        },
    }
    NS.TouchShardData(shard)

    -- 1. Verify WoW: Forever embedded SRC acquisition data across source categories
    local sBoss = NS.GetCatalogRecipeSource("Major Mana Potion")
    assertTrue(sBoss ~= nil and sBoss.code == "B", "Major Mana Potion source code == B (Boss Drop)")
    assertTrue(sBoss.text:find("Darkmaster Gandling", 1, true) ~= nil, "Major Mana Potion drops from Darkmaster Gandling")
    assertTrue((tonumber(sBoss.recipeItemID) or 0) > 0, "Major Mana Potion has recipeItemID")

    local sVend = NS.GetCatalogRecipeSource("Free Action Potion")
    assertTrue(sVend ~= nil and sVend.code == "V", "Free Action Potion source code == V (Vendor)")
    assertTrue(sVend.text:find("Vendor:", 1, true) ~= nil, "Free Action Potion shows Vendor source")

    local sQuest = NS.GetCatalogRecipeSource("Lesser Stoneshield Potion")
    assertTrue(sQuest ~= nil and sQuest.code == "Q", "Lesser Stoneshield Potion source code == Q (Quest)")
    assertTrue(sQuest.text:find("Liquid Stone", 1, true) ~= nil, "Lesser Stoneshield Potion cites Liquid Stone quest")

    local sTrain = NS.GetCatalogRecipeSource("Minor Healing Potion")
    assertTrue(sTrain ~= nil and sTrain.code == "T", "Minor Healing Potion source code == T (Trainer)")

    -- 2. Seed Auctionator pricing for Major Mana Potion recipe scroll to verify AH price badge
    _G.Auctionator = {
        API = {
            v1 = {
                GetAuctionPriceByItemID = function(_, itemID)
                    if itemID == sBoss.recipeItemID then return 250000 end -- 25g
                    return nil
                end,
            },
        },
    }

    -- 3. Open My Progress modal via slash command (/yp progress)
    local f = NS.BuildUI(true)
    f:Show()
    NS.HandleSlashCommand("progress")
    assertEqual(f.myProgressPanel:IsShown(), true, "/yp progress opens f.myProgressPanel")
    assertEqual(NS.UIState.myProgressProf, "Alchemy", "defaults to first ranked profession (Alchemy)")
    assertEqual(f.myProgressTabs[1]:IsShown(), true, "Alchemy tab visible")
    assertEqual(f.myProgressTabs[2]:IsShown(), true, "Blacksmithing tab visible")
    assertEqual(f.myProgressTabs[3]:IsShown(), false, "unused tab 3 hidden")

    -- Default mode is Missing, sorted by quality DESC
    assertEqual(NS.UIState.myProgressMode, "missing", "default mode is missing")
    local d = f.myProgressData
    assertTrue(d ~= nil and d.learnedCount == 2 and d.missingCount > 100, "Alchemy shows 2 learned and >100 missing recipes")
    assertEqual(f.myProgressRows[1]:IsShown(), true, "row 1 visible")
    assertTrue(f.myProgressRows[1]._entry.learned == false, "row 1 is a missing recipe")
    assertTrue(f.myProgressRows[1].sourceText:GetText() ~= "", "row 1 renders How to Get source line")

    -- 4. Clicking a 5-tier stacked bar segment filters missing recipes strictly to that rarity
    local filterSeg = nil
    for i = 5, 1, -1 do
        if f.myProgressBarSegs[i]:IsShown() and f.myProgressBarSegs[i]._tierData and f.myProgressBarSegs[i]._tierData.total > 0 then
            filterSeg = f.myProgressBarSegs[i]; break
        end
    end
    assertTrue(filterSeg ~= nil, "highest-rarity visible segment present in Alchemy 5-tier stacked bar")
    local targetQ = filterSeg._tierData.quality
    assertTrue(filterSeg._labelText:find("/", 1, true) ~= nil and filterSeg._labelText:find("%", 1, true) ~= nil, "segment uses '#/# #%' format")
    filterSeg:GetScript("OnClick")(filterSeg)
    assertEqual(NS.UIState.myProgressQuality, targetQ, "clicking rarity segment filters quality == " .. tostring(targetQ))
    assertTrue(#f.myProgressData.items > 0, "rarity filter returns matching missing recipes")
    for i = 1, #f.myProgressData.items do
        assertEqual(f.myProgressData.items[i].quality, targetQ, "all filtered items match selected rarity (item " .. i .. ")")
    end
    -- Clicking same segment again clears rarity filter
    filterSeg:GetScript("OnClick")(filterSeg)
    assertEqual(NS.UIState.myProgressQuality, nil, "clicking rarity segment again clears quality filter")

    -- 5. Mode toggle (Learned -> Missing) and Source filter (Boss/Drop) + Search ("Major Mana Potion")
    f.myProgressLearnedBtn:GetScript("OnClick")(f.myProgressLearnedBtn)
    assertEqual(NS.UIState.myProgressMode, "learned", "Learned filter active")
    assertEqual(#f.myProgressData.items, 2, "2 learned Alchemy recipes shown")

    f.myProgressMissingBtn:GetScript("OnClick")(f.myProgressMissingBtn)
    assertEqual(NS.UIState.myProgressMode, "missing", "Missing filter restored")
    -- Cycle Source button once -> "boss" (Boss/Drop)
    f.myProgressSourceBtn:GetScript("OnClick")(f.myProgressSourceBtn)
    assertEqual(NS.UIState.myProgressSource, "boss", "Source cycled to boss (Boss/Drop)")
    assertTrue(f.myProgressSourceBtn:GetText():find("Boss/Drop", 1, true) ~= nil, "Source button label shows Boss/Drop")
    assertTrue(#f.myProgressData.items > 0, "Boss/Drop filter returns missing Alchemy boss drops")
    for i = 1, #f.myProgressData.items do
        local sc = f.myProgressData.items[i].source.code
        assertTrue(sc == "B" or sc == "D", "Boss/Drop item " .. i .. " has code B or D")
    end

    -- Search for "Major Mana Potion" and inspect row tooltip + AH price + Left-click jump to directory
    f.myProgressSearchBox:SetText("Major Mana Potion")
    f.myProgressSearchBox._onTextChanged(f.myProgressSearchBox)
    assertEqual(#f.myProgressData.items, 1, "search narrows to Major Mana Potion")
    assertEqual(f.myProgressRows[1]._entry.name, "Major Mana Potion", "row 1 is Major Mana Potion")
    assertTrue(f.myProgressRows[1].rightText:GetText():find("AH ", 1, true) ~= nil, "row 1 displays Auctionator recipe AH price")
    assertTrue(f.myProgressRows[1].sourceText:GetText():find("Darkmaster Gandling", 1, true) ~= nil, "row 1 displays Boss Drop source")

    _G.GameTooltip.lines = {}
    f.myProgressRows[1]:GetScript("OnEnter")(f.myProgressRows[1])
    local rTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(rTip:find("How to Get:", 1, true) ~= nil, "row tooltip includes How to Get line")
    assertTrue(rTip:find("Darkmaster Gandling", 1, true) ~= nil, "row tooltip names Darkmaster Gandling")
    assertTrue(rTip:find("Recipe AH Price:", 1, true) ~= nil, "row tooltip includes Recipe AH Price")

    -- Switch tab to Blacksmithing inside modal and reset source filter to verify Epic segment + row jump
    f.myProgressSearchBox:SetText("")
    f.myProgressSearchBox._onTextChanged(f.myProgressSearchBox)
    NS.UIState.myProgressSource = "all"
    f.myProgressTabs[2]:GetScript("OnClick")(f.myProgressTabs[2])
    assertEqual(NS.UIState.myProgressProf, "Blacksmithing", "tab 2 switches modal to Blacksmithing")
    assertEqual(f.myProgressData.learnedCount, 1, "Blacksmithing shows 1 learned recipe")
    local bsEpic = nil
    for i = 1, 5 do
        if f.myProgressBarSegs[i]:IsShown() and f.myProgressBarSegs[i]._tierData and f.myProgressBarSegs[i]._tierData.quality == 4 then
            bsEpic = f.myProgressBarSegs[i]; break
        end
    end
    assertTrue(bsEpic ~= nil, "Blacksmithing 5-tier stacked bar includes Epic segment")

    -- Clicking a recipe row jumps straight to that recipe in the main directory
    local targetName = f.myProgressRows[1]._entry.name
    f.myProgressRows[1]:GetScript("OnClick")(f.myProgressRows[1])
    assertEqual(f.myProgressPanel:IsShown(), false, "clicking recipe row closes My Progress modal")
    assertEqual(f.centerDirPanel:IsShown(), true, "clicking recipe row reveals main directory")
    assertEqual(NS.UIState.selectedRecipe, targetName, "main directory selects clicked recipe")

    _G.Auctionator = nil
end)

runTest("29. v1.2.0: Specialization-Aware Completion % (100% Achievable per Spec: BS, LW, Engineering)", function()
    resetAddonState()
    local shard = NS.GetActiveShard()
    local _, catList = NS.BuildCatalogIndex()

    -- Helper: collect all recipes craftable by (prof, spec)
    local function collectCraftable(prof, spec)
        local out, map = {}, {}
        for i = 1, #catList do
            local c = catList[i]
            if c.profession == prof and NS.IsRecipeCraftableBySpec(c, spec) then
                out[#out + 1] = c
                map[c.name] = true
            end
        end
        return out, map
    end

    -- 1. Verify exact specialization craftable counts and cross-profession immunity
    assertEqual(NS.IsRecipeCraftableBySpec({ profession = "Blacksmithing", spec = "GN" }, "AS"), true, "Armorsmith can craft Inlaid Mithril Cylinder (cross-prof GN)")
    assertEqual(NS.IsRecipeCraftableBySpec({ profession = "Alchemy", spec = "GB" }, nil), true, "Any Alchemist can craft Goblin Rocket Fuel (cross-prof GB)")
    assertEqual(NS.IsRecipeCraftableBySpec({ profession = "Blacksmithing", spec = "WS" }, "AS"), false, "Armorsmith CANNOT craft Weaponsmith pattern")
    assertEqual(NS.IsRecipeCraftableBySpec({ profession = "Blacksmithing", spec = "SWD" }, "AS"), false, "Armorsmith CANNOT craft Swordsmith pattern")
    assertEqual(NS.IsRecipeCraftableBySpec({ profession = "Blacksmithing", spec = "WS" }, "SWD"), true, "Master Swordsmith CAN craft Weaponsmith base patterns")
    assertEqual(NS.IsRecipeCraftableBySpec({ profession = "Blacksmithing", spec = "SWD" }, "SWD"), true, "Master Swordsmith CAN craft Swordsmith patterns")
    assertEqual(NS.IsRecipeCraftableBySpec({ profession = "Blacksmithing", spec = "AXE" }, "SWD"), false, "Master Swordsmith CANNOT craft Axesmith patterns")

    local bsBase, _ = collectCraftable("Blacksmithing", nil)
    local bsAS, bsASMap = collectCraftable("Blacksmithing", "AS")
    local bsWS, _ = collectCraftable("Blacksmithing", "WS")
    local bsAXE, _ = collectCraftable("Blacksmithing", "AXE")
    local bsHAM, _ = collectCraftable("Blacksmithing", "HAM")
    local bsSWD, bsSWDMap = collectCraftable("Blacksmithing", "SWD")
    local lwDS, lwDSMap = collectCraftable("Leatherworking", "DS")
    local lwEL, _ = collectCraftable("Leatherworking", "EL")
    local lwTR, _ = collectCraftable("Leatherworking", "TR")
    local engGN, engGNMap = collectCraftable("Engineering", "GN")
    local engGB, _ = collectCraftable("Engineering", "GB")

    assertEqual(#bsBase, 428, "Unspecialized BS craftable == 428")
    assertEqual(#bsAS, 454, "Armorsmith craftable == 454 (428 + 26)")
    assertEqual(#bsWS, 437, "Weaponsmith craftable == 437 (428 + 9)")
    assertEqual(#bsAXE, 443, "Axesmith craftable == 443 (428 + 9 + 6)")
    assertEqual(#bsHAM, 445, "Hammersmith craftable == 445 (428 + 9 + 8)")
    assertEqual(#bsSWD, 447, "Swordsmith craftable == 447 (428 + 9 + 10)")
    assertEqual(#lwDS, 527, "Dragonscale LW craftable == 527 (505 + 22)")
    assertEqual(#lwEL, 526, "Elemental LW craftable == 526 (505 + 21)")
    assertEqual(#lwTR, 528, "Tribal LW craftable == 528 (505 + 23)")
    assertEqual(#engGN, 265, "Gnomish Eng craftable == 265 (254 + 11)")
    assertEqual(#engGB, 265, "Goblin Eng craftable == 265 (254 + 11)")

    -- 2. Armorsmith with all 454 craftable recipes reaches 100.0% (never penalized by Weaponsmith patterns!)
    local armorNorm = NS.NormalizeName("Armorgod-ForeverNormal")
    shard.crafters[armorNorm] = {
        name = armorNorm, profession = "Blacksmithing", zoneID = 1454, x = 0.50, y = 0.50,
        lastSeen = mockState.now, online = true, recipes = bsASMap,
    }
    -- Master Swordsmith with all 447 craftable recipes ALSO reaches 100.0%!
    local swordNorm = NS.NormalizeName("Swordgod-ForeverNormal")
    shard.crafters[swordNorm] = {
        name = swordNorm, profession = "Blacksmithing", zoneID = 1454, x = 0.50, y = 0.50,
        lastSeen = mockState.now, online = true, recipes = bsSWDMap,
    }
    -- Dragonscale LW + Gnomish Engineer with full sets reach 100.0% on BOTH professions!
    local dualMap = {}
    for k in pairs(lwDSMap) do dualMap[k] = true end
    for k in pairs(engGNMap) do dualMap[k] = true end
    local dualNorm = NS.NormalizeName("Dualgod-ForeverNormal")
    shard.crafters[dualNorm] = {
        name = dualNorm, profession = "Leatherworking", zoneID = 1454, x = 0.50, y = 0.50,
        lastSeen = mockState.now, online = true, recipes = dualMap,
    }
    NS.TouchShardData(shard)

    local armorProg = NS.GetCharacterRecipeProgress(armorNorm, { now = mockState.now })
    assertEqual(armorProg.professions[1].spec, "AS", "Armorgod inferred as Armorsmith (AS)")
    assertEqual(armorProg.professions[1].learned, 454, "Armorgod learned == 454")
    assertEqual(armorProg.professions[1].total, 454, "Armorgod total == 454")
    assertEqual(armorProg.professions[1].missing, 0, "Armorgod missing == 0")
    assertEqual(math.floor(armorProg.professions[1].pct + 0.5), 100, "Armorgod reaches 100% completion!")

    local swordProg = NS.GetCharacterRecipeProgress(swordNorm, { now = mockState.now })
    assertEqual(swordProg.professions[1].spec, "SWD", "Swordgod inferred as Master Swordsmith (SWD)")
    assertEqual(swordProg.professions[1].learned, 447, "Swordgod learned == 447")
    assertEqual(swordProg.professions[1].total, 447, "Swordgod total == 447")
    assertEqual(swordProg.professions[1].missing, 0, "Swordgod missing == 0")
    assertEqual(math.floor(swordProg.professions[1].pct + 0.5), 100, "Swordgod reaches 100% completion!")

    local dualProg = NS.GetCharacterRecipeProgress(dualNorm, { now = mockState.now })
    assertEqual(#dualProg.professions, 2, "Dualgod has Engineering + Leatherworking")
    assertEqual(dualProg.professions[1].profession, "Engineering", "Dualgod prof 1 Engineering")
    assertEqual(dualProg.professions[1].spec, "GN", "Dualgod Engineering inferred GN")
    assertEqual(math.floor(dualProg.professions[1].pct + 0.5), 100, "Dualgod Gnomish Engineering == 100%")
    assertEqual(dualProg.professions[2].profession, "Leatherworking", "Dualgod prof 2 Leatherworking")
    assertEqual(dualProg.professions[2].spec, "DS", "Dualgod LW inferred DS")
    assertEqual(math.floor(dualProg.professions[2].pct + 0.5), 100, "Dualgod Dragonscale LW == 100%")

    -- 3. Local player live spell detection (Armorsmith spell 9788) works EVEN BEFORE learning any AS recipe!
    mockState.playerName = "Xerotier"
    mockState.skillLines = { { name = "Blacksmithing", isHeader = false, rank = 300, maxRank = 300 } }
    mockState.modernSpellKnown[9788] = true -- Armorsmith
    assertEqual(NS.DetectLocalProfessionSpec("Blacksmithing"), "AS", "live spell 9788 detects Armorsmith")

    local myData = NS.GetMyProfessionRecipes("Blacksmithing", { mode = "missing" })
    assertEqual(myData.spec, "AS", "GetMyProfessionRecipes detects Armorsmith")
    assertEqual(myData.specName, "Armorsmith", "specName == Armorsmith")
    assertEqual(myData.totalCount, 454, "My Progress total for Armorsmith == 454")
    for i = 1, #myData.items do
        local sp = myData.items[i].spec
        assertTrue(sp ~= "WS" and sp ~= "AXE" and sp ~= "HAM" and sp ~= "SWD",
            "Armorsmith missing list excludes Weaponsmith/Axe/Hammer/Sword pattern: " .. tostring(myData.items[i].name))
    end

    -- Verify UI header tooltip + My Progress modal title display Armorsmith spec!
    local f = NS.BuildUI(true)
    f:Show()
    local b1 = f.myProfButtons[1]
    assertEqual(b1._profSpec, "AS", "header icon tracks AS spec")
    assertEqual(b1._profTotal, 454, "header icon tracks 454 craftable total")
    _G.GameTooltip.lines = {}
    b1:GetScript("OnEnter")(b1)
    assertTrue(table.concat(_G.GameTooltip.lines, "\n"):find("Armorsmith", 1, true) ~= nil, "My Profs tooltip shows Armorsmith")
    b1:GetScript("OnClick")(b1, "LeftButton")
    assertTrue(f.myProgressTitle:GetText():find("Armorsmith", 1, true) ~= nil, "My Progress modal title displays Armorsmith")
end)

runTest("30. v1.3.0: Live Mailbox Crafting Material Tracking (Enchanting Mats) & Have Mats Filter", function()
    resetAddonState()
    local f = NS.BuildUI(true)
    f:Show()

    -- Find a real Enchanting recipe with >= 2 reagents from the catalog
    local targetRec = nil
    local _, catList = NS.BuildCatalogIndex()
    for i = 1, #catList do
        local c = catList[i]
        if c.profession == "Enchanting" and type(c.reagents) == "table" and #c.reagents == 2 then
            local allHaveID = true
            for j = 1, #c.reagents do
                local id = tonumber(c.reagents[j].itemID) or (NS.GetCatalogReagentItemID and NS.GetCatalogReagentItemID(c.reagents[j].name)) or 0
                if id <= 0 then allHaveID = false; break end
            end
            if allHaveID then targetRec = c; break end
        end
    end
    assertTrue(targetRec ~= nil, "found real Enchanting catalog recipe with >=2 reagents")
    local r1, r2 = targetRec.reagents[1], targetRec.reagents[2]
    local id1 = tonumber(r1.itemID) or NS.GetCatalogReagentItemID(r1.name)
    local id2 = tonumber(r2.itemID) or NS.GetCatalogReagentItemID(r2.name)
    local need1, need2 = math.max(1, tonumber(r1.count) or 1), math.max(1, tonumber(r2.count) or 1)

    -- 1. Initially 0 mats in bags/mailbox -> Have Mats: ON excludes targetRec
    NS.SelectProfession("Enchanting")
    assertTrue(f.haveMatsBtn ~= nil, "f.haveMatsBtn exists on levelFilterBar")
    assertEqual(f.haveMatsBtn:GetText(), "Have Mats: OFF", "initial label is Have Mats: OFF")
    f.haveMatsBtn:Click()
    assertEqual(NS.GetHaveMatsOnly(), true, "clicking haveMatsBtn enables Have Mats filter")
    assertEqual(f.haveMatsBtn:GetText(), "Have Mats: ON", "label updates to Have Mats: ON")
    assertEqual(f.levelResetBtn:IsShown(), true, "Reset button shown when Have Mats is ON")
    assertEqual(NS.PlayerHasMaterialsForRecipe(targetRec), false, "player does not have mats yet")
    local hasTargetBefore = false
    for i = 1, #f.lastQueryResult.recipes do
        if f.lastQueryResult.recipes[i].name == targetRec.name then hasTargetBefore = true; break end
    end
    assertEqual(hasTargetBefore, false, "target Enchanting recipe excluded before receiving mats")

    -- 2. Put reagent 1 in bags, buy reagent 2 on AH -> arrives in mailbox (MAIL_SHOW + MAIL_INBOX_UPDATE)!
    mockState.itemCounts[id1] = need1
    mockState.inbox = {
        {
            sender = "Auction House",
            subject = "Auction won: " .. r2.name,
            items = {
                { name = r2.name, itemID = id2, count = need2 },
            },
        },
    }
    -- Fire MAIL_INBOX_UPDATE -> scans mailbox mats & live-refreshes open directory!
    NS.UIInitFrame:FireEvent("MAIL_INBOX_UPDATE")

    local tot2, bag2, mail2 = NS.GetPlayerItemCount(id2, r2.name)
    assertEqual(bag2, 0, "reagent 2 bag count is 0 while in mailbox")
    assertEqual(mail2, need2, "reagent 2 mailbox count == " .. tostring(need2))
    assertEqual(tot2, need2, "GetPlayerItemCount sums bag + mailbox == " .. tostring(need2))
    assertEqual(NS.PlayerHasMaterialsForRecipe(targetRec), true, "PlayerHasMaterialsForRecipe true with bag + mailbox mats")

    local foundAfterMail = false
    for i = 1, #f.lastQueryResult.recipes do
        if f.lastQueryResult.recipes[i].name == targetRec.name then foundAfterMail = true; break end
    end
    assertEqual(foundAfterMail, true, "MAIL_INBOX_UPDATE immediately brings target Enchanting recipe into Have Mats list")

    -- Select target recipe -> verify reagent tile #2 displays green count + "(N mail)" tag!
    NS.SelectRecipe(targetRec.name)
    assertEqual(f.reagentTiles[2]._mailCount, need2, "reagent tile 2 tracks mailCount")
    assertTrue(f.reagentTiles[2]._labelText:find("mail", 1, true) ~= nil, "reagent tile 2 displays (N mail) tag")
    assertTrue(f.reagentTiles[2]._labelText:find("|cff22c55e", 1, true) ~= nil, "reagent tile 2 highlighted green when satisfied")

    -- 3. Player loots reagent 2 from mailbox into bags -> zero double-counting & (N mail) clears!
    mockState.inbox = {}
    mockState.itemCounts[id2] = need2
    NS.UIInitFrame:FireEvent("MAIL_INBOX_UPDATE")
    NS.UIInitFrame:FireEvent("BAG_UPDATE_DELAYED")

    local tot2b, bag2b, mail2b = NS.GetPlayerItemCount(id2, r2.name)
    assertEqual(bag2b, need2, "bag count updated to " .. tostring(need2))
    assertEqual(mail2b, 0, "mailbox count cleared to 0 after looting")
    assertEqual(tot2b, need2, "no double-counting after looting from mailbox")
    assertEqual(f.reagentTiles[2]._mailCount, 0, "reagent tile 2 mailCount cleared to 0")
    assertEqual(f.reagentTiles[2]._labelText:find("mail", 1, true), nil, "(N mail) tag removed once looted")
    assertTrue(f.reagentTiles[2]._labelText:find("|cff22c55e", 1, true) ~= nil, "reagent tile 2 remains green after looting")

    -- 4. Verify legacy 5-return GetInboxItem signature + GetInboxItemLink fallback
    mockState.inbox = {
        {
            sender = "Auction House",
            subject = "Auction won: " .. r1.name,
            items = {
                { name = r1.name, count = 3, legacy = true, link = "|cffffffff|Hitem:" .. tostring(id1) .. ":0:0:0|h[" .. r1.name .. "]|h|r" },
            },
        },
    }
    NS.UIInitFrame:FireEvent("MAIL_SHOW")
    assertEqual(NS.GetMailboxItemCount(id1, r1.name), 3, "legacy 5-return GetInboxItem extracts itemID via GetInboxItemLink")

    -- 5. Clicking Reset clears Have Mats: OFF cleanly
    f.levelResetBtn:Click()
    assertEqual(NS.GetHaveMatsOnly(), false, "Reset button clears Have Mats filter")
    assertEqual(f.haveMatsBtn:GetText(), "Have Mats: OFF", "button label restored to Have Mats: OFF")
    assertEqual(f.levelResetBtn:IsShown(), false, "Reset button hidden after reset")
end)

runTest("31. v1.3.2: All Spotlights (Left Profession + Right Main #1-#3) Have Whisper & Profession Link Buttons", function()
    resetAddonState()
    mockState.setItemRefCalls = {}
    local shard = NS.GetActiveShard()
    local kaelenNorm = NS.NormalizeName("Kaelen-ForeverNormal")
    local vexNorm = NS.NormalizeName("Vexia-ForeverNormal")
    shard.crafters[kaelenNorm] = {
        name = kaelenNorm, profession = "Enchanting", zoneID = 1454, x = 0.50, y = 0.50,
        lastSeen = mockState.now, online = true,
        recipes = { ["Enchant Weapon - Crusader"] = true },
        profLinks = {
            Enchanting = "|cffffd000|Htrade:Player-4372-0001EE01:7411:300:300:ENCBIT01|h[Enchanting]|h|r",
        },
    }
    shard.crafters[vexNorm] = {
        name = vexNorm, profession = "Alchemy", zoneID = 1454, x = 0.50, y = 0.50,
        lastSeen = mockState.now, online = true,
        recipes = { ["Major Mana Potion"] = true },
        profLinks = {
            Alchemy = "|cffffd000|Htrade:Player-4372-0002AA02:2259:300:300:ALCBIT02|h[Alchemy]|h|r",
        },
    }
    NS.SetProfessionSpotlight("Enchanting", { player = "Kaelen-ForeverNormal", note = "Crusader + 30 SP" })
    NS.SetMainSpotlight(1, { player = "Kaelen-ForeverNormal", profession = "Enchanting", topRecipes = "Crusader, +15 Agi" })
    NS.SetMainSpotlight(2, { player = "Vexia-ForeverNormal", profession = "Alchemy", topRecipes = "Flask of the Titans" })
    NS.TouchShardData(shard)

    local f = NS.BuildUI(true)
    f:Show()
    NS.SelectProfession("Enchanting")

    -- 1. Left Profession Spotlight card has exact order: Player -> Profession (%) -> Location + Whisper & Prof Link
    local psc = f.profSpotlightCard
    assertTrue(psc.playerText:GetText():find("Kaelen", 1, true) ~= nil, "left spotlight line 1: Player (Kaelen)")
    assertTrue(psc.profText:GetText():find("Enchanting", 1, true) ~= nil and psc.profText:GetText():find("%%%)") ~= nil, "left spotlight line 2: Profession (%)")
    assertTrue(psc.noteText:GetText():find("Same Zone", 1, true) ~= nil or psc.noteText:GetText():find("Orgrimmar", 1, true) ~= nil, "left spotlight line 3: Location")
    assertTrue(psc.whisperBtn ~= nil and psc.whisperBtn:IsShown(), "left spotlight has Whisper button")
    assertTrue(psc.profLinkBtn ~= nil and psc.profLinkBtn:IsShown(), "left spotlight has Profession Link button")
    assertEqual(psc.whisperBtn:GetText(), "Whisper", "left spotlight Whisper label")
    assertEqual(psc.profLinkBtn._hasLink, true, "left spotlight detects Kaelen's synced Enchanting trade link")

    -- Clicking left spotlight Whisper prefills /w Kaelen
    resetMockEvents()
    psc.whisperBtn:Click("LeftButton")
    assertEqual(#mockState.openedChats, 1, "left spotlight Whisper opens chat")
    assertTrue(mockState.openedChats[1]:lower():find("/w kaelen", 1, true) ~= nil, "left spotlight whispers Kaelen")

    -- Clicking left spotlight Prof Link opens Kaelen's Enchanting trade window
    psc.profLinkBtn:Click("LeftButton")
    assertEqual(#mockState.setItemRefCalls, 1, "left spotlight Prof Link calls SetItemRef")
    assertTrue(mockState.setItemRefCalls[1].link:find("trade:Player%-4372%-0001EE01:7411:", 1) ~= nil, "opens Kaelen Enchanting trade link")

    -- 2. Right Main Spotlight #1 and #2 have Whisper + Prof Link buttons; Open Slot #3 hides both
    local m1, m2, m3 = f.mainSpotlightCards[1], f.mainSpotlightCards[2], f.mainSpotlightCards[3]
    assertEqual(m1.whisperBtn:IsShown(), true, "Main Spotlight #1 Whisper visible")
    assertEqual(m1.profLinkBtn:IsShown(), true, "Main Spotlight #1 Prof Link visible")
    assertEqual(m2.whisperBtn:IsShown(), true, "Main Spotlight #2 Whisper visible")
    assertEqual(m2.profLinkBtn:IsShown(), true, "Main Spotlight #2 Prof Link visible")
    assertEqual(m3.whisperBtn:IsShown(), false, "Main Spotlight #3 (Open Slot) hides Whisper")
    assertEqual(m3.profLinkBtn:IsShown(), false, "Main Spotlight #3 (Open Slot) hides Prof Link")

    -- Clicking Main Spotlight #2 Whisper prefills /w Vexia
    resetMockEvents()
    m2.whisperBtn:Click("LeftButton")
    assertEqual(#mockState.openedChats, 1, "Main Spotlight #2 Whisper opens chat")
    assertTrue(mockState.openedChats[1]:lower():find("/w vexia", 1, true) ~= nil, "Main Spotlight #2 whispers Vexia")

    -- Shift-clicking Main Spotlight #2 Prof Link inserts Vexia's Alchemy trade link into chat
    resetMockEvents()
    mockState.shiftDown = true
    m2.profLinkBtn:Click("LeftButton")
    mockState.shiftDown = false
    assertEqual(#mockState.insertedLinks, 1, "Shift-clicking Main Spotlight #2 Prof Link inserts chat link")
    assertTrue(mockState.insertedLinks[1]:find("|Htrade:Player%-4372%-0002AA02:2259:", 1) ~= nil, "inserted link is Vexia's Alchemy link")

    -- 3. Bottom-left spotlight adapts to Services mode: shows Service Category Spotlight + Listings link to that provider's service listings!
    local warlockNorm = NS.NormalizeName("Warlocksum-ForeverNormal")
    shard.services[warlockNorm] = {
        name = warlockNorm, zoneID = 1454, x = 0.50, y = 0.50, lastSeen = mockState.now, online = true,
        items = {
            ["s1"] = { id = "s1", category = "Travel & Water", role = "All", title = "Summon: DM North", fee = "15g", note = "3/3 clickers" },
            ["s2"] = { id = "s2", category = "Travel & Water", role = "All", title = "Summon: Winterspring", fee = "10g", note = "Fast summon" },
        },
    }
    NS.SetProfessionSpotlight("Travel & Water", { player = "Warlocksum-ForeverNormal", note = "24/7 Dire Maul & Winterspring summons" })
    NS.TouchShardData(shard)

    NS.SetActiveMode("services")
    NS.SelectServiceCategory("Travel & Water")
    assertEqual(psc.titleText:GetText(), "|cffffd100TRAVEL & WATER SPOTLIGHT|r", "bottom-left switches to TRAVEL & WATER SPOTLIGHT in Services mode")
    assertTrue(psc.profLinkBtn:IsShown(), "service spotlight shows Listings link button")
    assertEqual(psc.profLinkBtn._isSvc, true, "service spotlight link button is in service mode")
    assertEqual(psc.profLinkBtn.label:GetText(), "Listings", "service spotlight link button labeled Listings")
    assertEqual(#psc.profLinkBtn._serviceListings, 2, "service spotlight link button tracks provider's 2 active service listings")

    -- Hovering Listings button lists provider's active services in tooltip
    _G.GameTooltip.lines = {}
    psc.profLinkBtn:GetScript("OnEnter")(psc.profLinkBtn)
    local sTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(sTip:find("Service Listings (2)", 1, true) ~= nil, "tooltip shows Service Listings (2)")
    assertTrue(sTip:find("Summon: DM North", 1, true) ~= nil, "tooltip lists Summon: DM North")
    assertTrue(sTip:find("Click to view their service listings", 1, true) ~= nil, "tooltip shows click hint")

    -- Clicking Listings link button filters Services view directly to Warlocksum's listings!
    psc.profLinkBtn:Click("LeftButton")
    assertEqual(NS.GetActiveMode(), "services", "clicking Listings keeps Services mode active")
    assertEqual(NS.UIState.serviceQuery, "Warlocksum", "clicking Listings filters service query to Warlocksum")
    assertEqual(#f.lastServiceQueryResult.services, 2, "shows all 2 of Warlocksum's service listings")

    -- Switching to a service category with NO spotlight does NOT leak a Profession crafter spotlight
    NS.SelectServiceCategory("Cooldowns")
    assertTrue(psc.playerText:GetText():find("No spotlight set", 1, true) ~= nil, "unspotlighted service category shows No spotlight set")
    assertEqual(psc.profLinkBtn:IsShown(), false, "unspotlighted service category hides Listings link button")
end)

runTest("32. v1.3.5: Context-Aware [via zt-yp] Whispers (Recipe, Have Mats, General, Profession, Service) & Tip Attribution", function()
    resetAddonState()

    -- 1. General whisper (no recipe / no profession)
    local wGen = NS.BuildWhisperText("Kaelen-ForeverNormal", nil)
    assertEqual(wGen, "/w Kaelen-ForeverNormal [via zt-yp] Looking for a crafter in Orgrimmar, are you available?", "general crafter whisper")

    -- 2. General profession whisper (e.g., Profession Spotlight card)
    local wProf = NS.BuildWhisperText("Kaelen-ForeverNormal", "Enchanting")
    assertEqual(wProf, "/w Kaelen-ForeverNormal [via zt-yp] Looking for Enchanting in Orgrimmar, are you available?", "general profession whisper")

    -- 3. Recipe selected (missing mats vs have mats -> auto appends "(have mats)")
    local targetRec = NS.GetCatalogRecipe("Enchant Weapon - Crusader")
    assertTrue(targetRec ~= nil, "Enchant Weapon - Crusader exists in catalog")
    local wRecNoMats = NS.BuildWhisperText("Kaelen-ForeverNormal", "Enchant Weapon - Crusader", { useLink = false })
    assertEqual(wRecNoMats, "/w Kaelen-ForeverNormal [via zt-yp] Looking for Enchant Weapon - Crusader in Orgrimmar, can you make this?", "recipe whisper without mats")

    -- Give all required mats for Crusader -> auto includes "(have mats)"!
    for i = 1, #targetRec.reagents do
        local r = targetRec.reagents[i]
        local id = tonumber(r.itemID) or NS.GetCatalogReagentItemID(r.name)
        mockState.itemCounts[id] = tonumber(r.count) or 1
    end
    local wRecHaveMats = NS.BuildWhisperText("Kaelen-ForeverNormal", "Enchant Weapon - Crusader", { useLink = false })
    assertEqual(wRecHaveMats, "/w Kaelen-ForeverNormal [via zt-yp] Looking for Enchant Weapon - Crusader (have mats) in Orgrimmar, can you make this?", "recipe whisper auto-adds (have mats)")

    -- 4. Service listing & general service whispers
    local wSvc = NS.BuildServiceWhisperText("Warlocksum-ForeverNormal", "Summon: DM North")
    assertEqual(wSvc, "/w Warlocksum-ForeverNormal [via zt-yp] Looking for Summon: DM North in Orgrimmar, are you available?", "specific service whisper")
    local wSvcCat = NS.BuildServiceWhisperText("Warlocksum-ForeverNormal", "Travel & Water")
    assertEqual(wSvcCat, "/w Warlocksum-ForeverNormal [via zt-yp] Looking for Travel & Water in Orgrimmar, are you available?", "service spotlight category whisper")
    local wSvcGen = NS.BuildServiceWhisperText("Warlocksum-ForeverNormal", nil)
    assertEqual(wSvcGen, "/w Warlocksum-ForeverNormal [via zt-yp] Looking for a service in Orgrimmar, are you available?", "general service whisper")

    -- 5. Location omitted cleanly when zone unavailable
    local wNoLoc = NS.BuildWhisperText("Kaelen-ForeverNormal", "Enchanting", { location = false })
    assertEqual(wNoLoc, "/w Kaelen-ForeverNormal [via zt-yp] Looking for Enchanting, are you available?", "omits 'in <zone>' when location unavailable")

    -- 6. Tips.lua attributes incoming [via zt-yp] whispers cleanly for both recipes & services!
    assertEqual(NS.OnIncomingWhisper("[via zt-yp] Looking for Enchant Weapon - Crusader (have mats) in Orgrimmar, can you make this?", "ClientA-ForeverNormal"), true, "Tips.lua attributes [via zt-yp] recipe whisper")
    assertEqual(NS.OnIncomingWhisper("[via zt-yp] Looking for Summon: DM North in Orgrimmar, are you available?", "ClientB-ForeverNormal"), true, "Tips.lua attributes [via zt-yp] service whisper")
end)

runTest("33. v1.4.0: Crafter Stock ('My Stock' Modal), Base62 STK P2P Sync, In Stock Filter, Stock Whispers & Spotlight On-Hand", function()
    resetAddonState()
    local shard = NS.GetActiveShard()

    -- Pick two real catalog recipes (Enchanting + Blacksmithing) with known reagents
    local crusaderRec = NS.GetCatalogRecipe("Enchant Weapon - Crusader")
    local lionheartRec = NS.GetCatalogRecipe("Lionheart Helm")
    assertTrue(crusaderRec ~= nil and lionheartRec ~= nil, "catalog recipes exist")
    assertTrue(type(crusaderRec.reagents) == "table" and #crusaderRec.reagents >= 2, "Crusader has reagents")
    assertTrue(type(lionheartRec.reagents) == "table" and #lionheartRec.reagents >= 2, "Lionheart has reagents")

    -- Give local player (Crafter) both recipes in ZTYellowPagesCharDB & shard
    local meNorm = NS.GetLocalPlayerKey()
    local cdb = NS.EnsureCharDB()
    cdb.myRecipes = {
        ["Enchant Weapon - Crusader"] = true,
        ["Lionheart Helm"] = true,
    }
    shard.crafters[meNorm] = {
        source = "addon",
        profession = "Enchanting",
        professions = { Enchanting = true, Blacksmithing = true },
        zoneID = 1454, x = 0.50, y = 0.50,
        lastSeen = mockState.now, online = true,
        recipes = {
            ["Enchant Weapon - Crusader"] = true,
            ["Lionheart Helm"] = true,
        },
    }

    -- Give local player enough reagents for 4x Crusader (3x in bags + 1x in mailbox) AND 2 premade Lionheart Helms + mats for 1 more = 3 total
    local mailItems = {}
    for i = 1, #crusaderRec.reagents do
        local r = crusaderRec.reagents[i]
        local id = tonumber(r.itemID) or NS.GetCatalogReagentItemID(r.name)
        local need = tonumber(r.count) or 1
        mockState.itemCounts[id] = need * 3
        mailItems[#mailItems + 1] = { name = r.name, itemID = id, count = need * 1 }
    end
    mockState.inbox = { { sender = "Auction House", subject = "Enchant mats", items = mailItems } }
    NS.ScanMailboxMaterials()
    for i = 1, #lionheartRec.reagents do
        local r = lionheartRec.reagents[i]
        local id = tonumber(r.itemID) or NS.GetCatalogReagentItemID(r.name)
        mockState.itemCounts[id] = (tonumber(r.count) or 1) * 1
    end
    local lhItemID = tonumber(lionheartRec.itemID)
    assertTrue(lhItemID and lhItemID > 0, "Lionheart Helm has crafted itemID")
    mockState.itemCounts[lhItemID] = 2

    -- 1. Verify GetRecipeCraftableAndPremadeCount computes bags + mailbox craftable + premade accurately
    local cTot, cCraft, cPre = NS.GetRecipeCraftableAndPremadeCount(crusaderRec)
    assertEqual(cCraft, 4, "Crusader craftable count = 4 (3 bags + 1 mailbox)")
    assertEqual(cPre, 0, "Crusader premade count = 0")
    assertEqual(cTot, 4, "Crusader total = 4")

    local lTot, lCraft, lPre = NS.GetRecipeCraftableAndPremadeCount(lionheartRec)
    assertEqual(lCraft, 1, "Lionheart craftable = 1")
    assertEqual(lPre, 2, "Lionheart premade = 2")
    assertEqual(lTot, 3, "Lionheart total = 3")

    -- 2. Default OFF safety: zero stock broadcast when Share Stock is OFF
    assertEqual(NS.IsMyStockEnabled(), false, "Share Stock defaults OFF")
    assertEqual(next(NS.ComputeMyAdvertisedStock()), nil, "no advertised stock while master OFF")

    -- 3. UI Header has 'Stock' button left of 'Tips' and clicking opens 'My Crafter Stock' modal
    local f = NS.BuildUI(true)
    f:Show()
    assertTrue(f.stockBtn ~= nil, "header stockBtn exists")
    assertEqual(f.stockBtn:GetText(), "Stock", "header stockBtn label is Stock")
    assertEqual(f.stockBtn._points[1][2], f.tipsBtn, "stockBtn anchored left of tipsBtn")
    assertEqual(f.stockPanel:IsShown(), false, "stockPanel hidden initially")

    f.stockBtn:Click("LeftButton")
    assertEqual(f.stockPanel:IsShown(), true, "clicking Stock button opens stockPanel")
    assertTrue(f.stockMasterBtn:GetText():find("Share Stock: OFF", 1, true) ~= nil, "master button shows Share Stock: OFF")

    -- Toggle closed & reopen via /yp stock slash command
    NS.ToggleStockPanel(false)
    assertEqual(f.stockPanel:IsShown(), false, "stockPanel closes")
    NS.HandleSlashCommand("stock")
    assertEqual(f.stockPanel:IsShown(), true, "/yp stock opens stockPanel")

    -- 4. Enable Master Share Stock + enable Crusader (cap=2, price="95g") & Lionheart (cap=0 -> Max=3, price="900g")
    resetMockEvents()
    NS.SetMyStockItem("Enchant Weapon - Crusader", true, 2, "95g")
    NS.SetMyStockItem("Lionheart Helm", true, 0, "900g")
    f.stockMasterBtn:Click("LeftButton")
    assertEqual(NS.IsMyStockEnabled(), true, "clicking master button enables Share Stock")
    assertTrue(f.stockMasterBtn:GetText():find("Share Stock: ON", 1, true) ~= nil, "master button updates to Share Stock: ON")

    local adv = NS.ComputeMyAdvertisedStock()
    assertTrue(adv["Enchant Weapon - Crusader"] ~= nil, "Crusader in advertised stock")
    assertEqual(adv["Enchant Weapon - Crusader"].qty, 2, "Crusader clamped by cap=2 (live=4)")
    assertEqual(adv["Enchant Weapon - Crusader"].price, "95g", "Crusader price saved")
    assertTrue(adv["Lionheart Helm"] ~= nil, "Lionheart in advertised stock")
    assertEqual(adv["Lionheart Helm"].qty, 3, "Lionheart cap=0 advertises full liveTotal=3")
    assertEqual(adv["Lionheart Helm"].price, "900g", "Lionheart price saved")

    -- Verify Base62 STK packets are <= MAX_PACKET_LEN and broadcasted over CHANNEL
    local stkPkts = NS.BuildStockPackets(adv)
    assertTrue(#stkPkts >= 1, "at least 1 STK packet built")
    for i = 1, #stkPkts do
        assertTrue(#stkPkts[i] <= NS.MAX_PACKET_LEN, "STK packet within 200B budget")
        assertTrue(stkPkts[i]:find("^STK:1/") ~= nil, "STK packet uses chunked header")
        assertTrue(stkPkts[i]:find("#", 1, true) ~= nil, "STK packet uses compact Base62 #<id> encoding")
    end
    NS.FlushSendQueue()
    local sentStk = false
    for i = 1, #mockState.sentMessages do
        if mockState.sentMessages[i].payload and mockState.sentMessages[i].payload:find("^STK:") then sentStk = true end
    end
    assertEqual(sentStk, true, "enabling Share Stock queued STK: P2P broadcast")

    -- 5. Live decrement on bag update: remove Crusader mats down to 1 craft -> advertised qty drops from 2 to 1 & re-broadcasts
    mockState.inbox = {}
    NS.ScanMailboxMaterials()
    for i = 1, #crusaderRec.reagents do
        local r = crusaderRec.reagents[i]
        local id = tonumber(r.itemID) or NS.GetCatalogReagentItemID(r.name)
        mockState.itemCounts[id] = tonumber(r.count) or 1
    end
    resetMockEvents()
    NS.OnInventoryOrMailboxUpdated()
    NS.FlushSendQueue()
    local advAfter = NS.ComputeMyAdvertisedStock()
    assertEqual(advAfter["Enchant Weapon - Crusader"].qty, 1, "live bag drop clamps advertised qty down to 1")
    local sentDelta = false
    for i = 1, #mockState.sentMessages do
        if mockState.sentMessages[i].payload and mockState.sentMessages[i].payload:find("^STK:") then sentDelta = true end
    end
    assertEqual(sentDelta, true, "bag update auto-broadcasted updated STK: delta")

    -- Close Stock modal to test buyer & spotlight views
    NS.ToggleStockPanel(false)

    -- 6. Remote P2P STK reception: Kaelen sends STK packets for Crusader (qty=4 @ 95g) + Fiery Weapon (qty=2 @ 35g)
    local kaelenNorm = NS.NormalizeName("Kaelen-ForeverNormal")
    shard.crafters[kaelenNorm] = {
        source = "addon",
        profession = "Enchanting",
        professions = { Enchanting = true },
        zoneID = 1454, x = 0.51, y = 0.51,
        lastSeen = mockState.now, online = true,
        recipes = {
            ["Enchant Weapon - Crusader"] = true,
            ["Enchant Weapon - Fiery Weapon"] = true,
        },
    }
    local kaelenPkts = NS.BuildStockPackets({
        ["Enchant Weapon - Crusader"] = { qty = 4, price = "95g" },
        ["Enchant Weapon - Fiery Weapon"] = { qty = 2, price = "35g" },
    })
    for i = 1, #kaelenPkts do
        NS.HandleAddonMessage(NS.PREFIX, kaelenPkts[i], "CHANNEL", "Kaelen-ForeverNormal")
    end
    local kStock = NS.GetCrafterStockForRecipe(kaelenNorm, "Enchant Weapon - Crusader")
    assertTrue(kStock ~= nil, "Kaelen Crusader stock hydrated via STK:")
    assertEqual(kStock.qty, 4, "Kaelen Crusader stock qty = 4")
    assertEqual(kStock.price, "95g", "Kaelen Crusader stock price = 95g")

    -- 7. Buyer view: 3-state filter (Have Mats: OFF -> Have Mats: ON -> In Stock: ON) + emerald [Stock: N] badge + Buy button + stock whisper
    NS.SelectProfession("Enchanting")
    assertEqual(f.haveMatsBtn:GetText(), "Have Mats: OFF", "filter starts Have Mats: OFF")
    f.haveMatsBtn:Click("LeftButton")
    assertEqual(f.haveMatsBtn:GetText(), "Have Mats: ON", "1st click -> Have Mats: ON")
    assertEqual(NS.GetHaveMatsOnly(), true, "haveMatsOnly true")
    assertEqual(NS.GetStockOnly(), false, "stockOnly false")

    f.haveMatsBtn:Click("LeftButton")
    assertEqual(f.haveMatsBtn:GetText(), "In Stock: ON", "2nd click -> In Stock: ON")
    assertEqual(NS.GetHaveMatsOnly(), false, "haveMatsOnly false in In Stock mode")
    assertEqual(NS.GetStockOnly(), true, "stockOnly true")

    local stockedList = f.lastQueryResult and f.lastQueryResult.recipes or {}
    assertEqual(#stockedList, 2, "In Stock filter narrows Enchanting strictly to 2 stocked recipes (Crusader + Fiery Weapon)")

    -- Select Crusader and verify recipe badge + Kaelen's crafter row shows [Stock: 4 - 95g] + Buy button + stock whisper
    NS.SelectRecipe("Enchant Weapon - Crusader")
    local kaelenRow = nil
    for i = 1, #(f.crafterRows or {}) do
        local rw = f.crafterRows[i]
        if rw and rw.entryData and rw.entryData.name == kaelenNorm then kaelenRow = rw; break end
    end
    assertTrue(kaelenRow ~= nil, "Kaelen crafter row rendered")
    assertTrue(kaelenRow.entryData.formattedText:find("[Stock: 4 - 95g]", 1, true) ~= nil, "crafter row shows emerald [Stock: 4 - 95g]")
    assertEqual(kaelenRow.whisperBtn:GetText(), "Buy", "stocked crafter button labeled Buy")

    resetMockEvents()
    kaelenRow.whisperBtn:Click("LeftButton")
    assertEqual(#mockState.openedChats, 1, "clicking Buy opens whisper")
    assertTrue(mockState.openedChats[1]:find("[via zt-yp] Looking to buy ", 1, true) ~= nil, "Buy whisper uses [via zt-yp] Looking to buy prefix")
    assertTrue(mockState.openedChats[1]:find("from your stock (95g)", 1, true) ~= nil, "Buy whisper includes from your stock (95g)")

    -- Verify Tips.lua attributes incoming stock purchase whispers
    assertEqual(NS.OnIncomingWhisper("[via zt-yp] Looking to buy Enchant Weapon - Crusader from your stock (95g) in Orgrimmar, available?", "BuyerX-ForeverNormal"), true, "Tips.lua attributes stock purchase whisper")

    -- 8. Spotlight On-Hand Stock indicator: spotlight Kaelen in Enchanting & Main Spotlight #1
    NS.SetProfessionSpotlight("Enchanting", { player = "Kaelen-ForeverNormal", note = "Crusader ready" })
    NS.SetMainSpotlight(1, { player = "Kaelen-ForeverNormal", profession = "Enchanting", topRecipes = "Crusader", note = "Mats on hand" })
    NS.TouchShardData(shard)
    NS.RefreshDirectory()

    local psc = f.profSpotlightCard
    local m1 = f.mainSpotlightCards[1]
    assertTrue(psc.noteText:GetText():find("On-Hand (6)", 1, true) ~= nil, "Left Profession Spotlight Location line shows On-Hand (6)")
    assertTrue(m1.topRecipesText:GetText():find("On-Hand (6)", 1, true) ~= nil, "Right Main Spotlight #1 Location line shows On-Hand (6)")

    -- Hovering Spotlight card shows Mats On-Hand tooltip with stocked recipes & prices
    _G.GameTooltip.lines = {}
    m1:GetScript("OnEnter")(m1)
    local spotTip = table.concat(_G.GameTooltip.lines, "\n")
    assertTrue(spotTip:find("Mats On-Hand", 1, true) ~= nil, "Spotlight hover tooltip shows Mats On-Hand header")
    assertTrue(spotTip:find("Enchant Weapon - Crusader x4 - 95g", 1, true) ~= nil, "Spotlight hover tooltip lists Crusader x4 - 95g")
    assertTrue(spotTip:find("Enchant Weapon - Fiery Weapon x2 - 35g", 1, true) ~= nil, "Spotlight hover tooltip lists Fiery Weapon x2 - 35g")

    -- 9. Offline & STK:OFF safety: STK:OFF clears Kaelen's stock and removes On-Hand from spotlights
    NS.HandleAddonMessage(NS.PREFIX, "STK:OFF", "CHANNEL", "Kaelen-ForeverNormal")
    assertEqual(NS.GetCrafterStockForRecipe(kaelenNorm, "Enchant Weapon - Crusader"), nil, "STK:OFF clears remote peer stock")
    NS.RefreshDirectory()
    assertEqual(psc.noteText:GetText():find("On-Hand", 1, true), nil, "Left spotlight hides On-Hand after STK:OFF")
    assertEqual(m1.topRecipesText:GetText():find("On-Hand", 1, true), nil, "Main spotlight #1 hides On-Hand after STK:OFF")

    -- 3rd click on filter cycles back to Have Mats: OFF
    f.haveMatsBtn:Click("LeftButton")
    assertEqual(f.haveMatsBtn:GetText(), "Have Mats: OFF", "3rd click returns to Have Mats: OFF")
end)

runTest("34. v1.5.0: First-Time Guided Tour Auto-Start, 7-Step Spotlight Navigation, Persistence, Settings Replay & /yp tour", function()
    resetAddonState()

    -- 1. Fresh install defaults: tourCompleted == false, 7 well-formed tour steps
    assertEqual(NS.IsTourCompleted(), false, "tour defaults to not completed on fresh install")
    local steps = NS.GetTourSteps()
    assertEqual(#steps, 7, "7 guided tour steps defined")

    -- 2. First time opening the main window auto-starts Step 1 (Welcome) without hiding directory
    local f = NS.BuildUI(true)
    assertEqual(f.tourCard:IsShown(), false, "tour card hidden before main window shown")
    f:Show()
    assertEqual(NS.UIState.tourOpen, true, "tour auto-starts on first open")
    assertEqual(NS.UIState.tourStep, 1, "starts on step 1")
    assertEqual(f.tourCard:IsShown(), true, "tour card shown on first open")
    assertEqual(f.tourHighlight:IsShown(), false, "step 1 welcome has no highlight box")
    assertTrue(f.tourStepBadge:GetText():find("STEP 1 OF 7", 1, true) ~= nil, "step 1 badge shows STEP 1 OF 7")
    assertTrue(f.tourTitleText:GetText():find("Welcome to ZT Yellow Pages", 1, true) ~= nil, "step 1 title matches")
    assertEqual(f.tourBackBtn._enabled, false, "Back disabled on step 1")
    assertEqual(f.tourNextBtn:GetText(), "Next", "Next label on step 1")

    -- 3. Walk through all 7 steps using Next/Back buttons and verify every target frame highlight anchors cleanly
    for expected = 2, 7 do
        f.tourNextBtn:Click("LeftButton")
        assertEqual(NS.UIState.tourStep, expected, "advanced to step " .. tostring(expected))
        assertTrue(f.tourStepBadge:GetText():find("STEP " .. tostring(expected) .. " OF 7", 1, true) ~= nil, "step badge updated for step " .. tostring(expected))
        assertEqual(f.tourBackBtn._enabled, true, "Back enabled on step " .. tostring(expected))
        assertEqual(f.tourHighlight:IsShown(), true, "highlight box shown for targeted step " .. tostring(expected))
        assertEqual(f.tourHighlight._mouse, false, "highlight box is click-through (EnableMouse false)")
        local targetField = steps[expected].targetField
        assertTrue(targetField ~= nil and f[targetField] ~= nil, "target frame exists for step " .. tostring(expected))
        assertEqual(f.tourHighlight._points[1][2], f[targetField], "highlight anchored directly to " .. tostring(targetField))
    end
    assertEqual(f.tourNextBtn:GetText(), "Get Started!", "final step CTA says Get Started!")

    -- Step Back works cleanly
    f.tourBackBtn:Click("LeftButton")
    assertEqual(NS.UIState.tourStep, 6, "Back returns from step 7 to step 6")
    f.tourNextBtn:Click("LeftButton")
    assertEqual(NS.UIState.tourStep, 7, "Next returns to step 7")

    -- 4. Clicking Get Started! completes tour and persists tourCompleted = true
    f.tourNextBtn:Click("LeftButton")
    assertEqual(NS.UIState.tourOpen, false, "tour closes on completion")
    assertEqual(f.tourCard:IsShown(), false, "tour card hidden after completion")
    assertEqual(f.tourHighlight:IsShown(), false, "tour highlight hidden after completion")
    assertEqual(NS.IsTourCompleted(), true, "tourCompleted persisted in ZTYellowPagesDB.settings")

    -- Re-opening main window does NOT auto-start tour again
    f:Hide()
    f:Show()
    assertEqual(NS.UIState.tourOpen, false, "completed tour does NOT auto-start on subsequent opens")
    assertEqual(f.tourCard:IsShown(), false, "tour card stays hidden on subsequent opens")

    -- 5. Replay via Settings -> Replay Guided Tour button (closes Settings, opens Step 1)
    NS.ToggleSettingsPanel(true)
    assertEqual(f.settingsPanel:IsShown(), true, "Settings opened")
    assertTrue(f.optReplayTourBtn ~= nil, "Replay Guided Tour button exists in Settings")
    f.optReplayTourBtn:Click("LeftButton")
    assertEqual(f.settingsPanel:IsShown(), false, "Replay Guided Tour closes Settings")
    assertEqual(NS.UIState.tourOpen, true, "Replay Guided Tour starts tour")
    assertEqual(NS.UIState.tourStep, 1, "Replay starts at Step 1")

    -- Opening another modal hides tour cleanly; Skip marks done
    NS.ToggleStockPanel(true)
    assertEqual(f.tourCard:IsShown(), false, "opening Stock modal hides active tour")
    NS.ToggleStockPanel(false)

    -- 6. Replay via /yp tour slash command + Skip button
    NS.HandleSlashCommand("tour")
    assertEqual(NS.UIState.tourOpen, true, "/yp tour starts guided tour")
    assertEqual(f.tourCard:IsShown(), true, "/yp tour shows tour card")
    f.tourSkipBtn:Click("LeftButton")
    assertEqual(NS.UIState.tourOpen, false, "Skip closes tour")
    assertEqual(NS.IsTourCompleted(), true, "Skip persists tourCompleted = true")
end)

-- ============================================================================
-- Summary
-- ============================================================================
print(string.format("\nZT Yellow Pages (zt-yellow-pages) v%s Test Summary: %d passed, %d failed", tostring(NS.VERSION), passed, failed))
if failed > 0 then
    os.exit(1)
end
os.exit(0)
