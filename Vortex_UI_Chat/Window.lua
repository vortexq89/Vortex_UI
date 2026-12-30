local _, ns = ...
local styledBox = setmetatable({}, { __mode = "k" }) -- edit boxes we dressed (no field on Blizzard's frame)
local L, W, Skin = ns.L, ns.Widgets, ns.Skin

--[[ Chat windows: Vortex backdrop and border (style library) instead of Blizzard's window textures, line fading,
    kept lines, side buttons tucked away, a jump-to-bottom button, hide in combat, tab fading and the selected
    tab's colour, and the edit box (above or below, Vortex style and font). Chat frames are not protected;
    positions and sizes stay Blizzard's (Edit Mode / the chat menu). Everything is undone on disable. ]]
local M = ns:GetModule("Chat")

local state = setmetatable({}, { __mode = "k" }) -- [chatFrame] = { bg, jump, hidden = { tex }, points = {...} }
local tuckParent
local tucked = {}

local function tuck(frame, show)
    if not frame then return end
    if show then
        if tucked[frame] then frame:SetParent(tucked[frame]); tucked[frame] = nil end
    elseif not tucked[frame] then
        tuckParent = tuckParent or CreateFrame("Frame")
        tuckParent:Hide()
        tucked[frame] = frame:GetParent()
        frame:SetParent(tuckParent)
    end
end

local function st(cf)
    local s = state[cf]
    if not s then s = { hidden = {} }; state[cf] = s end
    return s
end

-- Blizzard's window textures (CHAT_FRAME_TEXTURES: background and the eight border pieces). They are faded
-- with UIFrameFade only while shown, so a hidden piece stays hidden.
local function windowTextures(cf, show)
    local s = st(cf)
    for _, piece in ipairs(CHAT_FRAME_TEXTURES or {}) do
        local tex = _G[cf:GetName() .. piece]
        if tex then
            if show then
                if s.hidden[tex] then tex:Show(); s.hidden[tex] = nil end
            elseif tex:IsShown() then
                s.hidden[tex] = true
                tex:Hide()
            end
        end
    end
end

local EDITBOX_TEXTURES = { "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }

local function editBoxTextures(box, show)
    local name = box:GetName()
    for _, piece in ipairs(name and EDITBOX_TEXTURES or {}) do
        local tex = _G[name .. piece]
        if tex then tex:SetAlpha(show and 1 or 0) end
    end
end

-- Edit box above the tabs, or Blizzard's own place under the window.
local function placeEditBox(cf, s, restore)
    local box = cf.editBox
    if not box then return end
    if not s.points then
        s.points = {}
        for i = 1, box:GetNumPoints() do s.points[i] = { box:GetPoint(i) } end
    end
    box:ClearAllPoints()
    if not restore and M.db.editBoxTop then
        box:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", -5, 24)
        box:SetPoint("BOTTOMRIGHT", cf, "TOPRIGHT", 5, 24)
    else
        for _, p in ipairs(s.points) do box:SetPoint(unpack(p)) end
    end
end

local function styleEditBox(cf, restore)
    local box = cf.editBox
    if not box then return end
    local db, on = M.db, not restore
    if on and db.skinEditBox then
        editBoxTextures(box, false)
        Skin:Backdrop(box, db.background, "bg.sunken")
        Skin:BorderSpec(box, db.border, "border.strong")
    elseif styledBox[box] then
        editBoxTextures(box, true)
        Skin:Backdrop(box, { alpha = 0 })
        Skin:BorderSpec(box, { style = "none", shadow = "none" })
    end
    styledBox[box] = on and db.skinEditBox or nil
    if on and db.styleText then
        Skin:TextSpec(box, db.editBox, "body")
        if box.header then Skin:TextSpec(box.header, db.editBox, "body") end
    end
end

---------------------------------------------------------------- jump to bottom
function M:UpdateScrollButton(cf)
    local s = state[cf]
    local b = s and s.jump
    if not b then return end
    b:SetShown(self:IsEnabled() and self.db.scrollButton and not cf:AtBottom())
end

local function jumpButton(cf, s)
    if s.jump then return s.jump end
    local b = W:IconButton(cf, "arrow-down", 18, L.CHAT_JUMP, L.CHAT_JUMP_DESC)
    b:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 2, -2)
    b:SetFrameLevel(cf:GetFrameLevel() + 6)
    b.onClick = function() cf:ScrollToBottom(); b:Hide() end
    b:Hide()
    s.jump = b
    return b
end

---------------------------------------------------------------- quiet ground
-- A window whose lines have faded is an empty box on the world: its ground goes with them, and is back at once with the next
-- line, under the pointer and while you type.
local function awake(cf)
    return not M.db.fade or cf:IsMouseOver() or (cf.editBox and cf.editBox:HasFocus()) or not cf:AtBottom()
end

local function look(cf)
    local s = state[cf]
    s.watch = nil
    if not (s.bg and s.bg:IsShown()) then return end
    local left = (s.rest or 0) - GetTime()
    if left > 0 or awake(cf) then
        s.watch = true
        ns.After(math.max(left, 3), function() look(cf) end)
    elseif InCombatLockdown() then
        s.bg:SetAlpha(0)
    else
        ns.Anim:Tween(s.bg, 0.8, s.bg:GetAlpha(), 0, function(v) s.bg:SetAlpha(v) end)
    end
end

function M.WakeGround(cf)
    local s = state[cf]
    if not (s and s.bg) then return end
    s.rest = GetTime() + math.max(5, M.db.fadeAfter or 120)
    if s.watch then return end -- (up already, and somebody looks after it)
    ns.Anim:Tween(s.bg, 0, 1, 1, function(v) s.bg:SetAlpha(v) end)
    s.watch = true
    ns.After(math.max(5, M.db.fadeAfter or 120), function() look(cf) end)
end

---------------------------------------------------------------- window
-- How many lines the window keeps: another number empties it, so it is set before the first messages come.
-- (its own fading, time visible and line count are kept the first time so Restore gives them back)
function M.WindowLines(cf)
    local lines, s = M.db.maxLines or 0, st(cf)
    if not s.was then
        s.was = { fading = cf:GetFading(), time = cf:GetTimeVisible(), lines = cf:GetMaxLines() }
    end
    if lines > 0 and cf:GetMaxLines() ~= lines then cf:SetMaxLines(lines) end
end

function M:StyleWindow(cf)
    if not (cf and cf.GetName) then return end
    local db, s = self.db, st(cf)
    if db.skinWindows then
        if not s.bg then
            s.bg = CreateFrame("Frame", nil, cf)
            s.bg:SetPoint("TOPLEFT", cf, "TOPLEFT", -4, 4)
            s.bg:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 4, -6)
            ns.Hook(cf, "AddMessage", M.WakeGround)
        end
        s.bg:SetFrameLevel(math.max(0, cf:GetFrameLevel() - 1))
        Skin:Backdrop(s.bg, db.background, "bg.sunken")
        Skin:BorderSpec(s.bg, db.border, "border.strong")
        s.bg:Show()
        ns.Flame:Attach(s.bg, "chat")
        M.WakeGround(cf)
        windowTextures(cf, false)
    else
        if s.bg then s.bg:Hide(); ns.Flame:Detach(s.bg) end
        windowTextures(cf, true)
    end
    M.WindowLines(cf)
    cf:SetFading(db.fade)
    cf:SetTimeVisible(math.max(5, db.fadeAfter or 120))
    tuck(cf.buttonFrame, db.sideButtons)
    jumpButton(cf, s)
    tuck(cf.ScrollToBottomButton, not db.scrollButton)
    self:UpdateScrollButton(cf)
    placeEditBox(cf, s)
    styleEditBox(cf)
    if cf == DEFAULT_CHAT_FRAME then
        for _, name in ipairs(self.SIDE) do tuck(_G[name], db.sideButtons) end
        self:DressSideButtons(true)
    end
end

---------------------------------------------------------------- tabs
-- Selected tab label in its own colour (FCFTab_UpdateColors post-hook, via Chat.lua's tab state).
function M:StyleSelectedTab(tab, cf)
    local color = self.db.selectedTabColor
    local fs = tab.GetFontString and tab:GetFontString()
    if type(color) ~= "table" or not fs then return end
    local selected = not cf.isDocked or (FCFDock_GetSelectedWindow and FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) == cf)
    if selected then fs:SetTextColor(Skin:SpecColor(color, "accent.primary")) end
end

-- Tabs that stay visible: after Blizzard picks a tab's alphas, the idle one becomes the mouse-over one.
-- ChatFrameUtil.SetTabAlphas is the game's addon-safe store for exactly this (kept off the tab frame).
local function tabAlpha(cf)
    if not (M:IsEnabled() and not M.db.fadeTabs and cf and cf.GetName) then return end
    local tab = _G[cf:GetName() .. "Tab"]
    if not tab then return end
    local over = ChatFrameUtil.GetTabAlphas(tab)
    if type(over) ~= "number" then return end
    ChatFrameUtil.SetTabAlphas(tab, over, over)
    tab:SetAlpha(over)
end

---------------------------------------------------------------- hide in combat
local hiddenForCombat = false
local function combatAlpha(hide)
    hiddenForCombat = hide
    ChatFrameUtil.ForEachChatFrame(function(cf)
        local typing = cf.editBox and cf.editBox:HasFocus()
        cf:SetAlpha((hide and not typing) and 0 or 1)
        local tab = _G[cf:GetName() .. "Tab"]
        if tab then tab:SetAlpha(hide and 0 or 1) end
    end)
end

local function onCombat(_, event)
    if not (M:IsEnabled() and M.db.hideInCombat) then
        if hiddenForCombat then combatAlpha(false) end
        return
    end
    combatAlpha(event == "PLAYER_REGEN_DISABLED")
end

function M:HookWindows()
    if FCFTab_UpdateAlpha then ns.Hook("FCFTab_UpdateAlpha", tabAlpha) end
    if FCF_FadeInChatFrame then ns.Hook("FCF_FadeInChatFrame", M.WakeGround) end -- (the pointer came over the window)
    ns.Events:On("PLAYER_REGEN_DISABLED", self, onCombat)
    ns.Events:On("PLAYER_REGEN_ENABLED", self, onCombat)
    -- typing in combat shows the window while its edit box has focus
    ChatFrameUtil.ForEachChatFrame(function(cf)
        local box = cf.editBox
        if box then
            ns.HookScript(box, "OnEditFocusGained", function()
                M.WakeGround(cf)
                if hiddenForCombat then cf:SetAlpha(1) end
            end)
            ns.HookScript(box, "OnEditFocusLost", function() if hiddenForCombat then cf:SetAlpha(0) end end)
        end
    end)
end

function M:RestoreWindows()
    if hiddenForCombat then combatAlpha(false) end
    for cf, s in pairs(state) do
        if s.bg then s.bg:Hide() end
        if s.jump then s.jump:Hide() end
        windowTextures(cf, true)
        placeEditBox(cf, s, true)
        styleEditBox(cf, true)
        if s.was then
            cf:SetFading(s.was.fading)
            cf:SetTimeVisible(s.was.time)
            if s.was.lines and cf:GetMaxLines() ~= s.was.lines then cf:SetMaxLines(s.was.lines) end
            s.was = nil
        end
    end
    for frame in pairs(tucked) do tuck(frame, true) end
    self:DressSideButtons(false)
end
