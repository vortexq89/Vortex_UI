local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin
local M = ns:GetModule("Movers")

--[[ Unlock-mode toolbar: which frame is selected, cycle frames, nudge, scale, opacity, reset, grid/snap,
    done. A Vortex-owned, draggable frame; built on first unlock. ]]
local WIDTH, HEIGHT = 1010, 148 -- three rows: which frame, which boxes, what to do with it

-- The options page that holds a frame's settings, from its mover key: the prefix ("uf.player" -> Unit Frames),
-- or for frames placed through ns.EditMode ("em.<key>") the key itself (every box in Layout opens its page).
local PAGES = { ab = "ActionBars", auras = "Auras", bags = "Bags", bank = "Bags", cb = "CastBars", cdm = "Tracker",
    gf = "GroupFrames", pvp = "PvP", quests = "Quests", tooltip = "Tooltip", uf = "UnitFrames", dm = "DamageMeter",
    fct = "CombatText", quality = "Quality", auto = "Automation", mplus = "MythicPlus", mail = "Skins",
    BugIndicator = "Bugs" }
local EM_PAGES = { MythicPlusTimer = "MythicPlus", EncounterBars = "Encounters", EncounterBarsBig = "Encounters",
    EncounterTimerBars = "Encounters", EncounterWarnings = "Encounters", DataTexts = "DataTexts",
    DataTexts2 = "DataTexts", DataTextsXP = "DataTexts", SpellHistory = "SpellHistory", ChatBar = "Chat",
    MinimapButtons = "Minimap" }
-- The setting a box opens on when its page has no element chips for it (looked up at open time; a key the page
-- does not have just opens the page).
local FOCUS = { ["em.EncounterWarnings"] = "warnings.width", ["em.EncounterBars"] = "timeline.max",
    ["em.EncounterBarsBig"] = "timeline.big.width", ["em.EncounterTimerBars"] = "timeline.timerBars.width",
    ["dm.threat"] = "threat.enabled", ["dm.group"] = "group.enabled", ["ab.vehicle"] = "vehicle.enabled",
    ["em.ChatBar"] = "chatBar", ["em.MinimapButtons"] = "binMode" }

function M.SettingsPageOf(e)
    if not e or not e.key then return nil end
    local em = e.key:match("^em%.(.+)$")
    if em then return EM_PAGES[em] end
    -- Blizzard's own frames on the verified list (zone text, alerts, ready check ...) live on the Layout page
    return PAGES[e.key:match("^([%a]+)%.") or e.key] or "Movers"
end

-- Opens a frame's settings scoped to it: its page, the element chip for it ("uf.target" picks Target, "ab.bar4"
-- Bar 4), or the row it is about. Returns the page.
function M.OpenSettings(e)
    local key = M.SettingsPageOf(e)
    if not (key and ns.Config and ns.Config.Show and ns.Launcher:Now()) then return false end -- (the page is needed here and now)
    local page = ns.Config:Show(key)
    if not page then return false end
    local element = e.key:match("^[%a]+%.([%w]+)$")
    if element and page.SelectUnit and page:SelectUnit(element) then return page end
    local want = FOCUS[e.key]
    if want and page.FocusKey then page:FocusKey(want) end
    return page
end

local function cycle(dir)
    local list, cur = {}, M:GetSelected()
    for _, e in ipairs(M:GetEntries()) do if M.Usable(e) and M.InGroup(e) then list[#list + 1] = e end end
    if #list == 0 then return end
    local index = 1
    for i, e in ipairs(list) do if e == cur then index = i end end
    M:Select(list[(index - 1 + dir) % #list + 1])
end

function M:BuildToolbar()
    local t = CreateFrame("Frame", nil, UIParent)
    t:SetSize(WIDTH, HEIGHT)
    t:SetPoint("TOP", 0, -40)
    t:SetFrameStrata("FULLSCREEN_DIALOG")
    t:SetClampedToScreen(true)
    t:SetMovable(true)
    t:EnableMouse(true)
    t:RegisterForDrag("LeftButton")
    ns.Script(t, "OnDragStart", t.StartMoving)
    ns.Script(t, "OnDragStop", t.StopMovingOrSizing)
    t.accent = W.Texture(t, "ARTWORK", 2)
    t.accent:SetPoint("TOPLEFT", 12, 0); t.accent:SetPoint("TOPRIGHT", -12, 0); t.accent:SetHeight(2) -- between the round corners

    t.icon = W.Icon(t, "movers", 16, "accent.primary")
    t.icon:SetPoint("TOPLEFT", 16, -16)
    t.title = W.Text(t, "heading", "text.secondary")
    t.title:SetPoint("LEFT", t.icon, "RIGHT", 8, 0)
    t.title:SetText(L.MOVERS)
    t.prev = W:IconButton(t, "chevron-left", 24, L.MOVERS_PREV_FRAME)
    t.prev:SetPoint("LEFT", t.title, "RIGHT", 14, 0)
    t.prev.onClick = function() cycle(-1) end
    -- the selected frame, and every other one to pick from, by group and with a search
    t.name = W:Dropdown(t, function() return M:Choices() end, nil, 270)
    t.name.placeholder = L.MOVERS_CHOOSE
    t.name:SetPoint("LEFT", t.prev, "RIGHT", 4, 0)
    t.name.onChange = function(_, key)
        local e = M:GetEntry(key)
        if not e then return end
        if not M.InGroup(e) then M:ShowGroup("all") end
        M:Select(e)
    end
    t.next = W:IconButton(t, "chevron-right", 24, L.MOVERS_NEXT_FRAME)
    t.next:SetPoint("LEFT", t.name, "RIGHT", 4, 0)
    t.next.onClick = function() cycle(1) end
    t.pos = W.Text(t, "number", "text.muted")
    t.pos:SetPoint("LEFT", t.next, "RIGHT", 10, 0)

    t.done = W:Button(t, L.MOVERS_DONE, "primary", "check", 96)
    t.done:SetPoint("TOPRIGHT", -12, -10)
    t.done.onClick = function() M:SetUnlocked(false) end
    t.snap = W:IconButton(t, "snap", 28, L.MOVERS_SNAP, L.MOVERS_SNAP_DESC)
    t.snap:SetPoint("RIGHT", t.done, "LEFT", -8, 0)
    t.snap.onClick = function() ns.DB:Set(M, "snap", not M.db.snap) end
    t.grid = W:IconButton(t, "grid", 28, L.MOVERS_GRID, L.MOVERS_GRID_DESC)
    t.grid:SetPoint("RIGHT", t.snap, "LEFT", -4, 0)
    -- undo / redo every move, scale, opacity and reset of this session (Ctrl+Z / Ctrl+Y over a box)
    t.redo = W:IconButton(t, "reload", 28, L.MOVERS_REDO, L.MOVERS_REDO_DESC)
    t.redo:SetPoint("RIGHT", t.grid, "LEFT", -12, 0)
    t.redo.onClick = function() M:Redo() end
    t.undo = W:IconButton(t, "reset", 28, L.UNDO, L.MOVERS_UNDO_DESC)
    t.undo:SetPoint("RIGHT", t.redo, "LEFT", -4, 0)
    t.undo.onClick = function() M:Undo() end
    t.grid.onClick = function() M:ShowGrid(not M.db.grid) end
    -- off: boxes only for frames on screen; on: also hidden ones (empty party frames, Blizzard message frames)
    t.hidden = W:IconButton(t, "preview", 28, L.MOVERS_SHOW_HIDDEN, L.MOVERS_SHOW_HIDDEN_DESC)
    t.hidden:SetPoint("RIGHT", t.undo, "LEFT", -12, 0) -- (it sat on Redo: both hung on the grid button)
    t.hidden.onClick = function()
        M.db.showHidden = not M.db.showHidden
        M:SetUnlocked(true)
    end
    -- the way to the game's own Edit Mode, for the parts Vortex does not place (their dimmed boxes offer it too)
    t.game = W:IconButton(t, "editmode", 28, L.MOVERS_GAME_EDIT, L.MOVERS_GAME_EDIT_DESC)
    t.game:SetPoint("RIGHT", t.hidden, "LEFT", -4, 0)
    t.game.onClick = function() M:OpenGameEditMode() end

    -- second row: which boxes stand there, a frame that has none yet, the light of the game behind them
    t.groups = W:Segmented(t)
    local list = {}
    for i, g in ipairs(M.GROUPS) do list[i] = { value = g.value, label = L[g.label] } end
    t.groups:SetItems(list)
    t.groups:SetPoint("TOPLEFT", 12, -56)
    t.groups.onChange = function(_, v) M:ShowGroup(v) end
    t.pick = W:Button(t, L.MOVERS_ANY_PICK, "secondary", "add", 150)
    t.pick:SetPoint("TOPRIGHT", -12, -56)
    t.pick.onClick = function() M:PickNew() end
    W.AttachTooltip(t.pick, L.MOVERS_ANY_PICK, L.MOVERS_PICK_BAR_DESC)
    t.veil = W:IconButton(t, "opacity", 28, L.MOVERS_VEIL, L.MOVERS_VEIL_DESC)
    t.veil:SetPoint("RIGHT", t.pick, "LEFT", -10, 0)
    t.veil.onClick = function() -- off, a little, much
        local v = M.db.veil
        ns.DB:Set(M, "veil", v <= 0 and 0.35 or v < 0.5 and 0.65 or 0)
    end

    -- third row: nudge, the middle, the mirror, scale, opacity, reset
    local arrows = {}
    local dirs = { { "arrow-left", -1, 0, L.DIR_LEFT }, { "arrow-up", 0, 1, L.DIR_UP },
        { "arrow-down", 0, -1, L.DIR_DOWN }, { "arrow-right", 1, 0, L.DIR_RIGHT } }
    for i, d in ipairs(dirs) do
        local b = W:IconButton(t, d[1], 26, d[4], L.MOVERS_NUDGE_DESC)
        b:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 28, 12)
        b.onClick = function()
            local e = M:GetSelected()
            local step = IsShiftKeyDown() and 10 or 1
            if e then M.Nudge(e, d[2] * step, d[3] * step) end
        end
        arrows[i] = b
    end
    t.arrows = arrows
    t.tools, t.many = {}, {} -- what works on one frame, and on several of them
    t.scaleName = W.Text(t, "desc", "text.secondary")
    t.scaleName:SetText(L.SCALE)
    local last = arrows[4]
    for i, b in ipairs({ { "center", L.MOVERS_MIDDLE_X, function(e) M.ToMiddle(e, true) end, L.MOVERS_MIDDLE_X_DESC },
        { "middle", L.MOVERS_MIDDLE_Y, function(e) M.ToMiddle(e, false) end, L.MOVERS_MIDDLE_Y_DESC },
        { "mirror", L.MOVERS_MIRROR, M.Mirror, L.MOVERS_MIRROR_DESC } }) do
        local k = W:IconButton(t, b[1], 26, b[2], b[4])
        k:SetPoint("LEFT", last, "RIGHT", i == 1 and 14 or 2, 0)
        k.onClick = function() local e = M:GetSelected(); if e then b[3](e) end end
        last = k
        t.tools[#t.tools + 1] = k
    end
    t.scaleName:SetPoint("LEFT", last, "RIGHT", 16, 0)
    t.scale = W:Slider(t, 0.5, 2, 0.05, true)
    t.scale:SetWidth(170)
    t.scale:SetPoint("LEFT", t.scaleName, "RIGHT", 8, 0)
    t.scale.onChange = function(_, v) local e = M:GetSelected(); if e then M.SetFrameScale(e, v) end end
    t.alphaName = W.Text(t, "desc", "text.secondary")
    t.alphaName:SetText(L.MOVERS_OPACITY)
    t.alphaName:SetPoint("LEFT", t.scale, "RIGHT", 16, 0)
    t.alpha = W:Slider(t, 0.2, 1, 0.05, true)
    t.alpha:SetWidth(150)
    t.alpha:SetPoint("LEFT", t.alphaName, "RIGHT", 8, 0)
    t.alpha.onChange = function(_, v) local e = M:GetSelected(); if e then M.SetFrameAlpha(e, v) end end
    W.AttachTooltip(t.scale.bar, L.SCALE, L.MOVERS_OVERLAY_TIP)
    W.AttachTooltip(t.alpha.bar, L.MOVERS_OPACITY, L.MOVERS_OVERLAY_TIP)
    t.reset = W:Button(t, L.RESET, "secondary", "reset", 96)
    t.reset:SetPoint("BOTTOMRIGHT", -12, 12)
    t.reset.onClick = function() local e = M:GetSelected(); if e then M:ResetFrame(e.key) end end
    -- open the selected frame's own settings (size, layout, visibility) next to the movers
    t.settings = W:Button(t, L.MOVERS_SETTINGS, "secondary", "cog", 110)
    t.settings:SetPoint("RIGHT", t.reset, "LEFT", -8, 0)
    t.settings.onClick = function() M.OpenSettings(M:GetSelected()) end
    for _, part in ipairs({ t.scaleName, t.scale, t.alphaName, t.alpha, t.reset, t.settings }) do t.tools[#t.tools + 1] = part end
    -- in their place while several frames are chosen: their edges or middles on one line with the first, the same gap between them
    last = arrows[4]
    for i, b in ipairs({ { "align-left", L.MOVERS_ALIGN_LEFT, "left" }, { "center", L.MOVERS_ALIGN_X, "x" },
        { "align-right", L.MOVERS_ALIGN_RIGHT, "right" }, { "align-top", L.MOVERS_ALIGN_TOP, "top" },
        { "middle", L.MOVERS_ALIGN_Y, "y" }, { "align-bottom", L.MOVERS_ALIGN_BOTTOM, "bottom" } }) do
        local k = W:IconButton(t, b[1], 26, b[2], L.MOVERS_ALIGN_DESC)
        k:SetPoint("LEFT", last, "RIGHT", (i == 1 or i == 4) and 14 or 2, 0)
        k.onClick = function() M.AlignChosen(b[3]) end
        last = k
        t.many[i] = k
    end
    t.even = {}
    for i, b in ipairs({ { "even-x", L.MOVERS_EVEN_X, true }, { "even-y", L.MOVERS_EVEN_Y, false } }) do
        local k = W:IconButton(t, b[1], 26, b[2], L.MOVERS_EVEN_DESC)
        k:SetPoint("LEFT", last, "RIGHT", i == 1 and 14 or 2, 0)
        k.onClick = function() M.SpaceChosen(b[3]) end
        last = k
        t.many[#t.many + 1], t.even[i] = k, k
    end
    t.count = W.Text(t, "desc", "text.secondary")
    t.count:SetPoint("LEFT", last, "RIGHT", 18, 0)
    t.many[#t.many + 1] = t.count
    -- in their place while no frame is chosen
    t.hint = W.Text(t, "desc", "text.secondary")
    t.hint:SetPoint("BOTTOMLEFT", 16, 18)
    t.hint:SetText(L.MOVERS_HINT)

    Skin:Register(t, function(self)
        Skin:Panel(self, "raised", { border = "border.strong", round = W.Metrics.radius.card, shadow = 18 })
        self.accent:SetVertexColor(1, 1, 1, 1)
        Skin:Gradient(self.accent, "HORIZONTAL", "accent.primary", "accent.secondary")
        Skin:Text(self.title, "heading", "text.primary", W.TITLE_SIZE)
        Skin:Text(self.pos, "number", "text.muted")
        for _, fs in ipairs({ self.scaleName, self.alphaName, self.hint, self.count }) do Skin:Text(fs, "desc", "text.secondary") end
    end)

    function t:Update()
        local e = M:GetSelected()
        local f = e and M.Usable(e)
        self.name:SetValue(e and e.key or "")
        self.groups:SetValue(M.ShownGroup())
        local s = e and M.db.frames[e.key]
        self.pos:SetText(not e and "" or s and s.point and ("%s %d, %d"):format(s.point, s.x, s.y) or L.MOVERS_DEFAULT_POS)
        local several = M.HasMarks()
        for _, part in ipairs(self.arrows) do part:SetShown(e ~= nil) end
        for _, part in ipairs(self.tools) do part:SetShown(e ~= nil and not several) end
        for _, part in ipairs(self.many) do part:SetShown(several) end
        if several then
            local n = #M.Marks() + 1
            self.count:SetText(L.MOVERS_SEVERAL:format(n, tostring(M:LabelOf(e))))
            for _, b in ipairs(self.even) do W.SetEnabledState(b, n > 2) end
        end
        self.hint:SetShown(e == nil)
        self.grid.active, self.snap.active = M.db.grid, M.db.snap
        ns.Icons:SetState(self.grid.icon, M.db.grid and "active" or nil)
        ns.Icons:SetState(self.snap.icon, M.db.snap and "active" or nil)
        ns.Icons:SetState(self.veil.icon, M.db.veil > 0 and "active" or nil)
        W.SetEnabledState(self.scale, f ~= nil and not e.noScale)
        W.SetEnabledState(self.alpha, f ~= nil and not e.noAlpha)
        W.SetEnabledState(self.reset, s ~= nil)
        W.SetEnabledState(self.undo, M:CanUndo())
        W.SetEnabledState(self.redo, M:CanRedo())
        if f then
            self.scale:SetValue((s and s.scale) or f:GetScale())
            self.alpha:SetValue((s and s.alpha) or f:GetAlpha())
        end
    end
    t:Hide()
    return t
end
