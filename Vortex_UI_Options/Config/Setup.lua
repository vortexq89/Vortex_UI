local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin
local Config = ns.Config
local I = Config.Setup
local Screen = Config.SetupScreen

--[[ The setup's window: five steps (layout, size, what you play, theme, done), a rail with their names on the left and a
    picture of the whole screen beside every choice that changes it. The choices themselves are in
    Config/SetupChoices.lua. Opens by itself on a first install, and with /vortex install, Home or General > Behaviour.
    The window keeps its size on the screen while the interface scale changes behind it. ]]
local WIN_W, WIN_H, RAIL_W, PAD, FOOT_H = 1000, 610, 190, 24, 56
local TOP = 112                                  -- where a step's own content begins
local CONTENT_W = WIN_W - RAIL_W - 2 * PAD
local GAP = 12
local LEFT_W = 372
local SIDE_W = CONTENT_W - LEFT_W - 24           -- the picture beside the choices
local PICTURE_H = 216                            -- (a 16:10 screen as wide as that)

local win

---------------------------------------------------------------- pieces
local function text(parent, role, token, x, y, width, str)
    local fs = W.Text(parent, role, token, "LEFT")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetWidth(width)
    fs:SetWordWrap(true)
    if str then fs:SetText(str) end
    return fs
end

-- One of several answers: the whole card is the button; the chosen one has the accent's border and a check.
local function card(parent, width, height, onClick)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(width, height)
    c.title = W.Text(c, "heading", "text.primary", "LEFT")
    c.desc = W.Text(c, "small", "text.secondary", "LEFT")
    c.desc:SetWordWrap(true)
    c.value = W.Text(c, "number", "text.secondary", "RIGHT")
    c.check = W.Icon(c, "check", 14, "accent.primary")
    c.check:SetPoint("TOPRIGHT", -14, -14)
    c.value:SetPoint("RIGHT", c.check, "LEFT", -8, 0)
    c.title:SetWordWrap(false)
    function c:SetPicked(on)
        self.picked = on
        self:Paint()
    end
    function c:Paint()
        Skin:Panel(self, self.picked and "hover" or "raised",
            { border = (self.picked or self.hover) and "accent.primary" or "border.subtle", round = W.Metrics.radius.card })
        self.check:SetShown(self.picked and true or false)
        Skin:Text(self.title, "heading", self.picked and "accent.text" or "text.primary")
    end
    Skin:Register(c, c.Paint)
    ns.Script(c, "OnEnter", function(self) self.hover = true; self:Paint() end)
    ns.Script(c, "OnLeave", function(self) self.hover = false; self:Paint() end)
    ns.Script(c, "OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        onClick()
        I:Refresh()
    end)
    return c
end

-- A question over its row of chips; above: the chips it comes under, wherever those end (they take a second line in some languages).
local function chips(parent, above, label, items, multi, onChange)
    local c = W:Chips(parent, items, multi)
    c.label = text(parent, "body", "text.primary", 0, 0, LEFT_W, label)
    if above then
        c.label:ClearAllPoints()
        c.label:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -14)
    end
    c:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -7)
    c:SetWidth(LEFT_W)
    c.onChange = function(_, v) onChange(v); I:Refresh() end
    return c
end

local function toggle(parent, width, label, desc, onChange)
    local r = CreateFrame("Frame", nil, parent)
    r:SetSize(width, 32)
    r:EnableMouse(true)
    r.toggle = W:Toggle(r)
    r.toggle:SetPoint("LEFT", 0, 0)
    r.toggle.onChange = function(_, v) onChange(v); I:Refresh() end
    r.label = W.Text(r, "body", "text.primary", "LEFT")
    r.label:SetPoint("LEFT", r.toggle, "RIGHT", 12, 0)
    r.label:SetPoint("RIGHT", 0, 0)
    r.label:SetWordWrap(false)
    r.label:SetText(label)
    if desc then W.AttachTooltip(r, label, desc) end
    return r
end

---------------------------------------------------------------- the picture
local function percent(v) return ("%d%%"):format(math.floor((v or 1) * 100 + 0.5)) end

-- Vortex's layout as it will be, at a scale.
local function planned(scale)
    local uw, uh = I:Room(scale)
    local st = I:State()
    local meters = 1
    for _, h in ipairs(I.HELPERS) do
        if h.key == "meters" and st.played and I:Offers(h) and I:HelperOn(h) then meters = uh >= 1200 and 3 or 2 end
    end
    return Screen.Plan(I:Set(), uw, uh, { meters = meters, raid = st.play.raids and not st.play.dungeons }), uw, uh
end
-- The player's own layout. On a first install that is the game's.
local function own()
    if I:State().first then
        local uw, uh = I:Room(I:ScaleOf("game"))
        return Screen.Game(uw, uh), uw, uh
    end
    return Screen.Now()
end
local function drawChosen(p)
    if I:State().layout == "vortex" then p:Draw(planned(I:ScaleOf(I:Size()))) else p:Draw(own()) end
end

---------------------------------------------------------------- steps
-- { key, label, desc, icon, build(body) -> refresh function }
local STEPS = {}
I.STEPS = STEPS
local function step(t) STEPS[#STEPS + 1] = t end

step({ key = "layout", label = "INST_LAYOUT", desc = "INST_LAYOUT_DESC", icon = "layout", build = function(body)
    local w = (CONTENT_W - GAP) / 2
    local cards = {}
    for i, kind in ipairs({ "vortex", "own" }) do
        local c = card(body, w, 84 + PICTURE_H + 16, function() I:UseLayout(kind) end)
        c:SetPoint("TOPLEFT", (i - 1) * (w + GAP), 0)
        c.screen = Screen:New(c, w - 32, PICTURE_H)
        c.screen:SetPoint("BOTTOM", 0, 16)
        c.title:SetPoint("TOPLEFT", 16, -14)
        c.desc:SetPoint("TOPLEFT", 16, -42); c.desc:SetPoint("TOPRIGHT", -16, -42)
        cards[kind] = c
        body[kind] = c
    end
    cards.vortex.title:SetText(L.INST_VORTEX)
    cards.vortex.desc:SetText(L.INST_VORTEX_DESC)
    cards.own.title:SetText(L.INST_OWN)
    body.note = text(body, "small", "text.muted", 0, -PICTURE_H - 116, CONTENT_W, L.INST_LAYOUT_NOTE)
    local seen
    return function()
        local st = I:State()
        cards.own.desc:SetText(st.first and L.INST_OWN_FIRST or L.INST_OWN_DESC)
        for kind, c in pairs(cards) do c:SetPicked(st.layout == kind) end
        cards.vortex.screen:Draw(planned(st.layout == "vortex" and I:ScaleOf(I:Size()) or I:ScaleOf("auto")))
        -- (once Vortex's layout is on, the frames no longer stand where the player had them)
        if st.first or st.layout == "own" then seen = { own() } end
        if seen then cards.own.screen:Draw(unpack(seen)) end
    end
end })

local SIZES = { "auto", "small", "game", "custom" }
local function sizeName(key) return L["GEN_SCALE_MODE_" .. key:upper()] end
step({ key = "size", label = "INST_SIZE", desc = "INST_SIZE_DESC", icon = "resize", build = function(body)
    local G = ns.modules.General
    local cards = {}
    for i, s in ipairs(SIZES) do
        local c = card(body, LEFT_W, 74, function() I:UseSize(s) end)
        c:SetPoint("TOPLEFT", 0, -(i - 1) * (74 + 10))
        c.title:SetPoint("TOPLEFT", 16, -13)
        c.desc:SetPoint("TOPLEFT", 16, -36); c.desc:SetPoint("TOPRIGHT", -16, -36)
        c.title:SetText(sizeName(s))
        cards[s] = c
    end
    body.cards = cards
    local slider = W:Slider(body, G.SCALE_MIN, G.SCALE_MAX, 0.01, true)
    slider:SetPoint("TOPLEFT", 0, -344)
    slider:SetWidth(LEFT_W)
    slider.onChange = function(_, v) I:UseSize("custom", v); I:Refresh() end
    body.slider = slider
    body.screen = Screen:New(body, SIDE_W, PICTURE_H)
    body.screen:SetPoint("TOPRIGHT", 0, 0)
    body.room = text(body, "small", "text.secondary", LEFT_W + 24, -PICTURE_H - 12, SIDE_W)
    body.icon = W.Icon(body, "success", 16, "state.success")
    body.icon:SetPoint("TOPLEFT", body.room, "BOTTOMLEFT", 0, -10)
    body.fit = text(body, "body", "text.primary", 0, 0, SIDE_W - 26)
    body.fit:ClearAllPoints()
    body.fit:SetPoint("TOPLEFT", body.icon, "TOPRIGHT", 10, 1)
    return function()
        local now = I:Size()
        local auto = I:ScaleOf("auto")
        for _, s in ipairs(SIZES) do
            local c, v = cards[s], I:ScaleOf(s)
            c:SetPicked(now == s)
            c.value:SetText(percent(v))
            c.desc:SetText(s == "small" and math.abs(v - auto) < 0.005 and L.INST_SIZE_SAME or L["INST_SIZE_" .. s:upper()])
        end
        slider:SetShown(now == "custom")
        slider:SetValue(I:ScaleOf("custom"))
        drawChosen(body.screen)
        local scale = I:ScaleOf(now)
        local pw, ph = G.ScreenInfo()
        local uw, uh = I:Room(scale)
        body.room:SetText(L.GEN_FIT_SCREEN_VALUE:format(pw, ph, uw, uh, math.floor(scale * 100 + 0.5)))
        local fit, largest = I:FitOf(scale)
        local planning = I:State().layout == "vortex"
        body.icon:SetShown(planning); body.fit:SetShown(planning)
        ns.Icons:Apply(body.icon, fit == "tight" and "warning" or "success", 16)
        ns.Icons:Tint(body.icon, fit == "tight" and "state.warning" or "state.success")
        body.fit:SetText(fit == "tight" and L.INST_FIT_TIGHT:format(math.floor(largest * 100))
            or fit == "compact" and L.INST_FIT_COMPACT or L.INST_FIT_ALL)
    end
end })

local SETS = { "classic", "wide", "healer", "low" }
step({ key = "play", label = "INST_PLAY", desc = "INST_PLAY_DESC", icon = "play", build = function(body)
    local roles, play, sets = {}, {}, {}
    for i, r in ipairs(I.ROLES) do roles[i] = { value = r, label = L["INST_ROLE_" .. r] } end
    for i, p in ipairs(I.PLAY) do play[i] = { value = p, label = L["INST_PLAY_" .. p:upper()] } end
    for i, s in ipairs(SETS) do sets[i] = { value = s, label = L["GEN_SET_" .. s:upper()] } end
    body.role = chips(body, nil, L.INST_ROLE, roles, false, function(v) I:UseRole(v) end)
    body.play = chips(body, body.role, L.INST_PLAY_WHAT, play, true, function(v) I:UsePlay(v) end)
    body.set = chips(body, body.play, L.GEN_LAYOUT_SET, sets, false, function(v) I:UseSet(v) end)
    body.screen = Screen:New(body, SIDE_W, PICTURE_H)
    body.screen:SetPoint("TOPRIGHT", 0, 0)
    body.head = text(body, "heading", "text.primary", 0, 0, CONTENT_W, L.INST_HELPERS)
    body.head:ClearAllPoints()
    body.head:SetPoint("TOPLEFT", body.set, "BOTTOMLEFT", 0, -24)
    local about = text(body, "small", "text.muted", 0, 0, CONTENT_W, L.INST_HELPERS_DESC)
    about:ClearAllPoints()
    about:SetPoint("TOPLEFT", body.head, "BOTTOMLEFT", 0, -4)
    body.rows = {}
    for _, h in ipairs(I.HELPERS) do
        if I:Offers(h) or h.key == "meters" then
            local n = #body.rows
            local r = toggle(body, CONTENT_W / 2 - 16, L[h.label], L[h.desc], function(v) I:UseHelper(h, v) end)
            r:SetPoint("TOPLEFT", about, "BOTTOMLEFT", n % 2 * (CONTENT_W / 2), -8 - math.floor(n / 2) * 32)
            r.helper = h
            body.rows[n + 1] = r
        end
    end
    return function()
        local st = I:State()
        if st.first and not st.played then st.play = { dungeons = true, quests = true }; I:Suggest() end
        body.role:SetValue(I:Role())
        body.play:SetValue(CopyTable(st.play))
        body.set:SetShown(st.layout == "vortex"); body.set.label:SetShown(st.layout == "vortex")
        body.set:SetValue(I:Set())
        for _, r in ipairs(body.rows) do
            local can = I:Offers(r.helper)
            r.toggle:SetValue(can and I:HelperOn(r.helper))
            W.SetEnabledState(r, can)
        end
        drawChosen(body.screen)
    end
end })

local CARD_H = 146
step({ key = "theme", label = "INST_LOOK", desc = "INST_LOOK_DESC", icon = "palette", build = function(body)
    local cw = math.floor((CONTENT_W - 3 * GAP) / 4)
    body.cards = {}
    for i, p in ipairs(Config.PRESETS) do
        local at = i == 1 and 0 or i -- the addon's own look takes two places
        local c = Config.LookCard(body, p, i == 1 and 2 * cw + GAP or cw, function(choice) I:UseTheme(choice.key); I:Refresh() end)
        c:SetPoint("TOPLEFT", at % 4 * (cw + GAP), -math.floor(at / 4) * (CARD_H + GAP))
        body.cards[i] = c
    end
    -- the player's and the target's frame, drawn by the module itself: they follow the theme
    local UF = ns:GetModule("UnitFrames")
    for i, unit in ipairs(UF and { "player", "target" } or {}) do
        local w = CONTENT_W / 2 - 20
        local box = CreateFrame("Frame", nil, body)
        box:SetSize(w, 110)
        box:SetPoint("TOPLEFT", (i - 1) * CONTENT_W / 2 + 10, -2 * (CARD_H + GAP) - 4)
        local page = { scope = { unit = unit }, portrait = true }
        local pane = ns.Previews:Create("unitframe", box, UF, page)
        pane:SetPoint("LEFT"); pane:SetPoint("RIGHT")
        function page.Layout() pane:Fit(w) end
    end
    return function() for _, c in ipairs(body.cards) do c:Paint() end end
end })

-- What was chosen at each step, in a few words.
local ANSWERS = {
    layout = function(st) return st.layout == "vortex" and L.INST_VORTEX or L.INST_OWN end,
    size = function()
        local now = I:Size()
        return sizeName(now) .. ", " .. percent(I:ScaleOf(now))
    end,
    play = function(st)
        local out, helpers = { L["INST_ROLE_" .. I:Role()] }, 0
        for _, p in ipairs(I.PLAY) do if st.play[p] then out[#out + 1] = L["INST_PLAY_" .. p:upper()] end end
        for _, h in ipairs(I.HELPERS) do if I:Offers(h) and I:HelperOn(h) then helpers = helpers + 1 end end
        out[#out + 1] = L.INST_HELPERS_ON:format(helpers)
        return table.concat(out, ", ")
    end,
    theme = function()
        local key = Config:CurrentTheme()
        for _, p in ipairs(Config.PRESETS) do if p.key == key then return L[p.label] end end
        return L.INST_THEME_OWN
    end,
}
step({ key = "done", label = "INST_FINISH", desc = "INST_FINISH_DESC", icon = "check", build = function(body)
    body.rows = {}
    for i = 1, #STEPS - 1 do
        local s = STEPS[i]
        local c = card(body, LEFT_W, 58, function() I:Go(i) end)
        c:SetPoint("TOPLEFT", 0, -(i - 1) * 66)
        c.icon = W.Icon(c, s.icon, 18, "accent.primary")
        c.icon:SetPoint("LEFT", 16, 0)
        c.title:SetPoint("TOPLEFT", 48, -11)
        c.title:SetText(L[s.label])
        c.desc:SetPoint("TOPLEFT", 48, -33); c.desc:SetPoint("TOPRIGHT", -16, -33)
        c.desc:SetWordWrap(false)
        c.step = s.key
        body.rows[i] = c
    end
    body.screen = Screen:New(body, SIDE_W, PICTURE_H)
    body.screen:SetPoint("TOPRIGHT", 0, 0)
    body.arrange = W:Button(body, L.SETUP_ARRANGE, "secondary", "movers", SIDE_W)
    body.arrange:SetPoint("TOPRIGHT", 0, -PICTURE_H - 14)
    body.arrange.onClick = function() I:Finish(true) end
    body.game = toggle(body, LEFT_W, L.GEN_GAME_LAYOUT_USE, nil, function(v) I:State().game = v end)
    body.game:SetPoint("TOPLEFT", 0, -276)
    body.gameText = text(body, "small", "text.muted", 50, -308, LEFT_W - 50, L.GEN_GAME_LAYOUT_USE_DESC)
    body.reload = text(body, "small", "text.secondary", LEFT_W + 24, -PICTURE_H - 56, SIDE_W, L.INST_FINISH_RELOAD)
    return function()
        local st = I:State()
        for _, c in ipairs(body.rows) do c.desc:SetText(ANSWERS[c.step](st)); c:SetPicked(false) end
        local offered = I:OffersGameLayout()
        body.game:SetShown(offered); body.gameText:SetShown(offered)
        body.game.toggle:SetValue(I:GameLayout())
        body.reload:SetShown(I:NeedsReload())
        drawChosen(body.screen)
    end
end })

---------------------------------------------------------------- window
local function buildRail(f)
    f.rail = CreateFrame("Frame", nil, f)
    f.rail:SetPoint("TOPLEFT", 1, -44); f.rail:SetPoint("BOTTOMLEFT", 1, 1)
    f.rail:SetWidth(RAIL_W)
    f.rail.items = {}
    for i, s in ipairs(STEPS) do
        local b = CreateFrame("Button", nil, f.rail)
        b:SetHeight(44)
        b:SetPoint("TOPLEFT", 8, -10 - (i - 1) * 48); b:SetPoint("TOPRIGHT", -8, -10 - (i - 1) * 48)
        b.icon = W.Icon(b, s.icon, 16, "text.secondary"); b.icon:SetPoint("LEFT", 14, 0)
        b.label = W.Text(b, "body", "text.primary", "LEFT")
        b.label:SetPoint("LEFT", 42, 0); b.label:SetPoint("RIGHT", -28, 0)
        b.label:SetWordWrap(false)
        b.label:SetText(L[s.label])
        b.check = W.Icon(b, "check", 12, "state.success"); b.check:SetPoint("RIGHT", -10, 0)
        ns.Script(b, "OnEnter", function(self) self.hover = true; I:PaintRail() end)
        ns.Script(b, "OnLeave", function(self) self.hover = false; I:PaintRail() end)
        ns.Script(b, "OnClick", function() I:Go(i) end)
        f.rail.items[i] = b
    end
    Skin:Register(f.rail, function(self) Skin:Panel(self, "sunken"); if I.index then I:PaintRail() end end)
end

function I:PaintRail()
    for i, b in ipairs(win and win.rail.items or {}) do
        local cur, done = i == self.index, self.visited[i] and i ~= self.index
        Skin:Panel(b, cur and "hover" or b.hover and "raised" or "sunken",
            { border = cur and "accent.primary" or nil, round = W.Metrics.radius.nav })
        ns.Icons:Tint(b.icon, cur and "accent.primary" or done and "text.primary" or "text.muted")
        Skin:Text(b.label, "body", cur and "accent.text" or done and "text.primary" or "text.secondary")
        b.check:SetShown(done and i < #STEPS)
    end
end

local function build()
    local f = W:Popup(L.INST_TITLE, WIN_W, WIN_H, "presets")
    win, I.window = f, f
    buildRail(f)
    f.stepTitle = text(f, "title", "text.primary", RAIL_W + PAD, -54, CONTENT_W)
    f.stepDesc = text(f, "body", "text.secondary", RAIL_W + PAD, -82, CONTENT_W)
    f.pages = {}
    f.next = W:Button(f, L.INST_NEXT, "primary", "arrow-right", 180); f.next:SetPoint("BOTTOMRIGHT", -PAD, 16)
    f.back = W:Button(f, L.INST_BACK, "secondary", "arrow-left", 120); f.back:SetPoint("RIGHT", f.next, "LEFT", -8, 0)
    f.cancel = W:Button(f, L.INST_CANCEL, "ghost", "close", 170); f.cancel:SetPoint("BOTTOMLEFT", RAIL_W + PAD, 16)
    W.AttachTooltip(f.cancel, L.INST_CANCEL, L.INST_CANCEL_DESC)
    f.next.onClick = function() if I.index >= #STEPS then I:Finish(false) else I:Go(I.index + 1) end end
    f.back.onClick = function() I:Go(I.index - 1) end
    f.cancel.onClick = function() I:Cancel() end
    f.close.onClick = function() I:Close() end
    return f
end

-- The same size on the screen whatever the interface scale is, and never larger than the screen.
local function fitWindow()
    if not (win and win:IsShown()) then return end
    local G = ns.modules.General
    local pw, ph = G.ScreenInfo()
    local want = math.max(0.64, G.ScaleFor("auto") or 0.71)
    if pw > 0 and ph > 0 then want = math.min(want, 768 * 0.95 / WIN_H, pw / ph * 768 * 0.95 / WIN_W) end
    win:SetScale(want / UIParent:GetEffectiveScale())
end

function I:Refresh()
    if not (win and win:IsShown() and self:State()) then return end
    fitWindow()
    win.pages[self.index].refresh()
    local last = self.index == #STEPS
    win.next:SetText(last and (self:NeedsReload() and L.INST_DONE_RELOAD or L.INST_DONE) or L.INST_NEXT)
end

function I:Go(i)
    if not win then return end
    i = math.max(1, math.min(#STEPS, i))
    self.index = i
    self.visited[i] = true
    self:State().step = i
    if not win.pages[i] then
        local body = CreateFrame("Frame", nil, win)
        body:SetPoint("TOPLEFT", RAIL_W + PAD, -TOP); body:SetPoint("BOTTOMRIGHT", -PAD, FOOT_H + 8)
        body.refresh = STEPS[i].build(body)
        win.pages[i] = body
    end
    for k, p in pairs(win.pages) do p:SetShown(k == i) end
    win.stepTitle:SetText(L[STEPS[i].label])
    win.stepDesc:SetText(L[STEPS[i].desc])
    win.back:SetShown(i > 1)
    self:Refresh()
    self:PaintRail()
    return win.pages[i]
end

--[[ Opens the setup: at a step, where it was left, or at the first. A first install starts with Vortex's layout chosen;
    later the profile stands as it is until something is picked. ]]
function Config:ShowSetup(index)
    if InCombatLockdown() then ns:Print(L.INST_COMBAT) return end
    I:NoteLoaded()
    I:Begin()
    ns.SafeCall(ns.Previews.UseRealIcons)
    if not win then
        build()
        ns.Events:On("UI_SCALE_CHANGED", I, fitWindow)
        ns.Events:On("DISPLAY_SIZE_CHANGED", I, function() I:Refresh() end)
    end
    I.visited = I.visited or {}
    local st = I:State()
    if not st.layout then
        if st.first then I:UseLayout("vortex") else st.layout = "own" end
    end
    win:Show()
    for i = 1, (st.step or 1) - 1 do I.visited[i] = true end
    I:Go(index or st.step or 1)
    return win
end
