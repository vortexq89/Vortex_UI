local _, ns = ...
local L = ns.L
local W, Skin, Theme = ns.Widgets, ns.Skin, ns.Theme
local Config = ns.Config
local I = Config.Setup
local Screen = Config.SetupScreen
local P = ns.Previews

--[[ The setup's window: most of the screen with a living vortex in it, the steps in a rail on the left and one page for each: how
    to begin, theme, what you play, every part of the interface with the real thing as a sample (Config/SetupParts.lua),
    features, helpers, layout and size, and what came of it. The choices themselves are in Config/SetupChoices.lua.
    Opens by itself on a first install, and with /vortex install, Home or General > Behaviour.
    Everything stands on a canvas of 1600 x 900 that is scaled to the screen, so it looks the same on every monitor and keeps
    its size while the interface scale changes behind it. The game stays in sight around it, and every choice shows there at
    once; the window can be dragged aside. ]]
local CANVAS_W, CANVAS_H = 1600, 900
local RAIL_X, RAIL_W = 36, 248
local X, WIDTH = 328, 1232      -- where a page begins, and how wide it is
local TOP = 148                 -- under its title and line
local GAP = 14
local PLATE_H = 288             -- the stage a sample stands on
local EYE_X, EYE_Y = 144, 182   -- the vortex turns around the emblem of the first page
local ART = "Interface\\AddOns\\Vortex_UI\\Media\\Window\\"

-- how much of the screen it takes: enough to read it, more on a small monitor
local function share()
    local _, ph = ns.modules.General.ScreenInfo()
    return ph >= 1000 and 0.8 or 0.94
end

local win

---------------------------------------------------------------- pieces
local function text(parent, role, token, x, y, width, str, size)
    local fs = W.Text(parent, role, token, "LEFT")
    if size then Skin:Text(fs, role, token, size) end
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetWidth(width)
    fs:SetWordWrap(true)
    fs:SetJustifyV("TOP")
    if str then fs:SetText(str) end
    return fs
end

-- One of several answers: the whole card is the button; the chosen one glows and has a check.
local function card(parent, width, height, iconName, title, desc, onClick)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(width, height)
    c.glow = W.Texture(c, "BACKGROUND", 1)
    c.glow:SetPoint("TOPLEFT", 1, -1); c.glow:SetPoint("BOTTOMRIGHT", -1, 1)
    c.icon = W.Icon(c, iconName, 28, "accent.primary")
    c.icon:SetPoint("TOPLEFT", 14, -14)
    c.title = text(c, "heading", "text.primary", 54, -14, width - 92, title, 16)
    c.title:SetWordWrap(false)
    c.desc = text(c, "desc", "text.secondary", 54, -37, width - 72, desc)
    c.value = W.Text(c, "number", "text.secondary", "RIGHT")
    c.value:SetPoint("TOPRIGHT", -40, -16)
    c.check = W.Icon(c, "check", 16, "accent.primary")
    c.check:SetPoint("TOPRIGHT", -16, -17)
    function c:SetPicked(on) self.picked = on and true or false; self:Paint() end
    function c:Paint()
        Skin:Panel(self, self.picked and "hover" or "raised",
            { border = (self.picked or self.hover) and "accent.primary" or "border.subtle", round = W.Metrics.radius.card })
        -- (a gradient carries its own transparency: the game ignores SetAlpha on it)
        Skin:Gradient(self.glow, "HORIZONTAL", "accent.primary", "accent.primary", self.picked and 0.22 or self.hover and 0.10 or 0, 0)
        self.check:SetShown(self.picked)
        ns.Icons:Tint(self.icon, (self.picked or self.hover) and "accent.primary" or "text.secondary")
        Skin:Text(self.title, "heading", self.picked and "accent.text" or "text.primary", 16)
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

-- A switch with its name, and a line under it when there is one.
local function switchCard(parent, width, height, iconName, title, desc, onChange)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(width, height)
    r.icon = W.Icon(r, iconName, 28, "accent.primary")
    r.icon:SetPoint("CENTER", r, "LEFT", 27, 0)
    r.title = text(r, "heading", "text.primary", 50, desc and -13 or 0, width - 120, title, 15)
    r.title:SetWordWrap(false)
    if desc then
        r.desc = text(r, "small", "text.secondary", 50, -34, width - 124, desc)
        r.desc:SetMaxLines(2)
        W.AttachTooltip(r, title, desc)
    else
        r.title:ClearAllPoints(); r.title:SetPoint("LEFT", 50, 0)
    end
    r.toggle = W:Toggle(r)
    r.toggle:SetPoint("RIGHT", -16, 0)
    r.toggle.onChange = function(_, v) onChange(v); I:Refresh() end
    function r:Set(on, can)
        self.toggle:SetValue(on)
        self.on, self.can = on, can ~= false
        W.SetEnabledState(self, self.can)
        self:Paint()
    end
    function r:Paint()
        Skin:Panel(self, "raised", { border = self.hover and "accent.primary" or "border.subtle", round = W.Metrics.radius.card })
        ns.Icons:Tint(self.icon, self.on and "accent.primary" or "text.muted")
    end
    Skin:Register(r, r.Paint)
    ns.HookScript(r, "OnEnter", function(self) self.hover = true; self:Paint() end)
    ns.HookScript(r, "OnLeave", function(self) self.hover = false; self:Paint() end)
    ns.Script(r, "OnClick", function(self)
        if self.can then onChange(not self.on); I:Refresh() end
    end)
    return r
end

local function chips(parent, x, y, width, label, items, multi, onChange)
    local c = W:Chips(parent, items, multi)
    c.label = text(parent, "heading", "text.primary", x, y, width, label)
    c:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -8)
    c:SetWidth(width)
    c.onChange = function(_, v) onChange(v); I:Refresh() end
    return c
end

-- The stage a sample stands on: a dark floor with a light from above in the theme's colour.
local function plate(parent, height)
    local p = CreateFrame("Frame", nil, parent)
    p:SetPoint("TOPLEFT"); p:SetSize(WIDTH, height)
    p.light = W.Texture(p, "BACKGROUND", 2, "Interface\\AddOns\\Vortex_UI\\Media\\Textures\\SoftGlow")
    p.light:SetBlendMode("ADD")
    p.light:SetPoint("CENTER", 0, -height * 0.05); p.light:SetSize(WIDTH * 0.9, height * 1.25)
    p:SetClipsChildren(true)
    Skin:Register(p, function(self)
        Skin:Panel(self, "sunken", { border = "border.strong", round = W.Metrics.radius.card })
        W.Color(self.light, "accent.secondary", 0.20)
    end)
    return p
end

-- The samples of a part side by side on its plate, as large as the part says and never wider than its place.
local function samples(on, part, m)
    local list, panes = part.samples, {}
    local cell, high = (WIDTH - 40) / #list, part.height or PLATE_H
    for i, s in ipairs(list) do
        local holder = CreateFrame("Frame", nil, on)
        local pg = { scope = { unit = s[2] }, portrait = true, Targets = function() return { s[2] } end }
        holder:SetScale(part.scale or 1.4)
        holder:SetSize(cell / holder:GetScale(), high / holder:GetScale())
        holder:SetPoint("CENTER", on, "LEFT", (20 + cell * (i - 0.5)) / holder:GetScale(), 0)
        local pane = P:Create(s[1], holder, m, pg)
        function pg.Layout()
            local scale = pane:Fit(cell / holder:GetScale() - 20)
            local tall = (pane.contentH or 0) * scale * holder:GetScale()
            if tall > high - 24 then pane:SetScale(scale * (high - 24) / tall); scale = pane:GetScale() end
            pane:ClearAllPoints()
            pane:SetPoint("CENTER", -(pane.contentShift or 0), -(pane.contentRise or 0))
            pane:SetWidth(math.max(60, cell / holder:GetScale() / math.max(0.05, scale)))
        end
        if pane.scaleText then pane.scaleText:Hide() end
        pg.Layout()
        panes[i] = pane
    end
    function on:Redraw() for _, p in ipairs(panes) do if p:IsVisible() then p:Redraw() end end end
    function on:Dim(alpha) for _, p in ipairs(panes) do p:SetAlpha(alpha) end end
    return panes
end

---------------------------------------------------------------- steps
-- { key, group, icon, title, desc, module?, build(body) -> refresh function }
local STEPS = {}
I.STEPS = STEPS
local function step(t) STEPS[#STEPS + 1] = t end
local function percent(v) return ("%d%%"):format(math.floor((v or 1) * 100 + 0.5)) end

step({ key = "start", group = L.INST_GROUP_YOU, icon = "home", label = "INST_START", title = "INST_WELCOME", desc = "INST_WELCOME_DESC",
    build = function(body)
        body.emblem = body:CreateTexture(nil, "ARTWORK")
        body.emblem:SetSize(232, 232)
        body.emblem:SetPoint("TOP", 0, -4)
        ns.Icons:Brand(body.emblem, "emblem", 232)
        ns.EmblemFX:Attach(body.emblem, 232)
        local w = (WIDTH - 2 * GAP) / 3
        body.ways = {}
        for i, way in ipairs({ { "all", "presets", L.INST_WAY_ALL, L.INST_WAY_ALL_DESC }, { "parts", "sliders", L.INST_WAY_PARTS,
            L.INST_WAY_PARTS_DESC },
            { "own", "user", L.INST_OWN, "" } }) do
            local c = card(body, w, 182, way[2], way[3], way[4], function() I:Way(way[1]) end)
            c:SetPoint("TOPLEFT", (i - 1) * (w + GAP), -330)
            Skin:Text(c.desc, "body", "text.secondary")
            c.desc:SetPoint("TOPLEFT", 54, -46)
            c.go = W.Text(c, "body", "accent.text", "LEFT"); c.go:SetPoint("BOTTOMLEFT", 54, 18)
            c.go:SetText(({ all = L.INST_GO_ALL, parts = L.INST_GO_PARTS, own = L.INST_GO_OWN })[way[1]])
            c.arrow = W.Icon(c, "arrow-right", 14, "accent.primary"); c.arrow:SetPoint("LEFT", c.go, "RIGHT", 8, 0)
            body.ways[way[1]] = c
        end
        body.note = text(body, "body", "text.muted", 0, -540, WIDTH, L.INST_LAYOUT_NOTE)
        body.note:SetJustifyH("CENTER")
        return function()
            local st = I:State()
            body.ways.own.desc:SetText(st.first and L.INST_OWN_FIRST or L.INST_OWN_DESC)
            body.note:SetText(I:AnyNew() and L.INST_NEW_NOTE:format(ns.version) or L.INST_LAYOUT_NOTE)
            for key, c in pairs(body.ways) do c:SetPicked(st.way == key) end
        end
    end })

local CARD_H, LOOK_H = 146, PLATE_H - 84 -- a theme card; the stage under them, with three rows of choices below it
step({ key = "theme", group = L.INST_GROUP_YOU, icon = "palette", label = "INST_LOOK", title = "INST_LOOK", desc = "INST_LOOK_DESC",
    build = function(body)
    local cw = math.floor((WIDTH - 3 * GAP) / 4)
    body.cards = {}
    for i, p in ipairs(Config.PRESETS) do
        local at = i == 1 and 0 or i -- the addon's own look takes two places
        local c = Config.LookCard(body, p, i == 1 and 2 * cw + GAP or cw, function(choice) I:UseTheme(choice.key); I:Refresh() end)
        c:SetPoint("TOPLEFT", at % 4 * (cw + GAP), -math.floor(at / 4) * (CARD_H + GAP))
        body.cards[i] = c
    end
    -- the frames of the player and the target, drawn by the module itself: they follow the theme
    local UF = ns:GetModule("UnitFrames")
    if UF then
        local stage = plate(body, LOOK_H)
        stage:SetPoint("TOPLEFT", 0, -2 * (CARD_H + GAP) - 6)
        samples(stage, { samples = { { "unitframe", "player" }, { "unitframe", "target" } }, scale = 1.6, height = LOOK_H }, UF)
    end
    -- under it, what the themes leave to the player: icons, corners, what moves, and colours for every pair of eyes
    local top = -2 * (CARD_H + GAP) - 6 - LOOK_H - GAP + 4
    local general, sets = ns.modules.General, {}
    local column = math.floor((WIDTH + GAP) / 3)
    local function choice(place, label, key, values)
        local x, y = place % 3 * column, top - math.floor(place / 3) * 40
        local list = {}
        for i, v in ipairs(values) do list[i] = { value = v.value, label = L[v.label] } end
        text(body, "heading", "text.primary", x, y - 6, 142, label, 15)
        local d = W:Dropdown(body, list, nil, column - GAP - 150)
        d:SetPoint("TOPLEFT", x + 150, y)
        d.onChange = function(_, v) ns.DB:Set(general, key, v); I:Refresh() end
        sets[#sets + 1] = function() d:SetValue(ns.DB:Get(general, key)) end
    end
    choice(0, L.GEN_ICONS_LOOK, "theme.icons", ns.Opt.ICONS)
    choice(1, L.CORNER_SHAPE, "theme.cornerShape", ns.Opt.CORNER_SHAPES)
    choice(2, L.CORNERS, "theme.corners", ns.Opt.CORNERS_GLOBAL)
    choice(3, L.GEN_EFFECTS_LEVEL, "theme.effects", ns.Opt.EFFECTS)
    choice(4, L.GEN_EDGE, "theme.flame.look", ns.Opt.EDGES)
    choice(5, L.GEN_FLAME_COLOR, "theme.flame.color", ns.Opt.FLAMES)
    choice(6, L.GEN_VISION, "theme.vision", ns.Opt.VISION) -- (colours for eyes that see some of them alike)
    return function()
        for _, c in ipairs(body.cards) do c:Paint() end
        for _, set in ipairs(sets) do set() end
    end
end })

-- Vortex's layout as it will be: the chosen one, or `set`.
local function planned(set)
    local uw, uh = I:Room(I:ScaleOf(I:Size()))
    local st = I:State()
    local meters = 1
    for _, h in ipairs(I.HELPERS) do
        if h.key == "meters" and I:Offers(h) and I:HelperOn(h) then meters = uh >= ns.modules.General.SHORT and 2 or 1 end
    end
    return Screen.Plan(set or I:Set(), uw, uh, { meters = meters, raid = st.play.raids and not st.play.dungeons,
        keys = st.play.dungeons, chat = I:TwoChats() }), uw, uh
end
step({ key = "play", group = L.INST_GROUP_YOU, icon = "play", label = "INST_PLAY", title = "INST_PLAY", desc = "INST_PLAY_DESC",
    build = function(body)
    local w = (WIDTH - 2 * GAP) / 3
    body.roles, body.play = {}, {}
    text(body, "heading", "text.primary", 0, 0, WIDTH, L.INST_ROLE, 17)
    for i, r in ipairs(I.ROLES) do
        local c = card(body, w, 252, ({ TANK = "defensive", HEALER = "heart", DAMAGER = "cat-combat" })[r], L["INST_ROLE_" .. r],
            L["INST_ROLE_" .. r .. "_DESC"],
            function() I:UseRole(r) end)
        c:SetPoint("TOPLEFT", (i - 1) * (w + GAP), -30)
        c.screen = Screen:New(c, w - 36, 172) -- (the layout made for it)
        c.screen:SetPoint("BOTTOM", 0, 14)
        body.roles[r] = c
    end
    text(body, "heading", "text.primary", 0, -304, WIDTH, L.INST_PLAY_WHAT, 17)
    local pw = (WIDTH - 3 * GAP) / 4
    for i, p in ipairs(I.PLAY) do
        local c = card(body, pw, 50, ({ dungeons = "mythicplus", raids = "boss", pvp = "pvp", quests = "quest" })[p],
            L["INST_PLAY_" .. p:upper()], nil, function()
                local now = CopyTable(I:State().play)
                now[p] = not now[p] or nil
                I:UsePlay(now)
            end)
        W.AttachTooltip(c, L["INST_PLAY_" .. p:upper()], L["INST_PLAY_" .. p:upper() .. "_DESC"])
        c.icon:SetPoint("TOPLEFT", 14, -11); c.title:SetPoint("TOPLEFT", 54, -16)
        c:SetPoint("TOPLEFT", (i - 1) * (pw + GAP), -334)
        body.play[p] = c
    end
    text(body, "heading", "text.primary", 0, -404, WIDTH, L.INST_HELPERS, 17)
    text(body, "desc", "text.secondary", 0, -428, WIDTH, L.INST_HELPERS_DESC)
    body.rows = {}
    local shown = {}
    for _, h in ipairs(I.HELPERS) do if I:Offers(h) or h.key == "meters" or h.personal then shown[#shown + 1] = h end end
    local pitch = math.min(43, math.floor((CANVAS_H - TOP - 84 - 454) / math.ceil(#shown / 3))) -- (above the buttons)
    for n, h in ipairs(shown) do
        n = n - 1
        local r = switchCard(body, w, pitch - 5, h.icon, L[h.label], nil, function(v) I:UseHelper(h, v) end)
        W.AttachTooltip(r, L[h.label], L[h.desc])
        r:SetPoint("TOPLEFT", n % 3 * (w + GAP), -454 - math.floor(n / 3) * pitch)
        r.helper = h
        body.rows[n + 1] = r
    end
    return function()
        local st = I:State()
        if st.first and not st.played then st.play = { dungeons = true, quests = true }; I:Suggest() end
        for r, c in pairs(body.roles) do
            c:SetPicked(I:Role() == r)
            c.screen:Draw(planned(ns.modules.General.ROLE_LAYOUT[r]))
        end
        for p, c in pairs(body.play) do c:SetPicked(st.play[p]) end
        for _, r in ipairs(body.rows) do
            local can = I:Offers(r.helper)
            r:Set(can and I:HelperOn(r.helper), can)
        end
    end
end })

local WHO = { { "vortex", "cat-vortex", L.INST_WHO_VORTEX, L.INST_WHO_VORTEX_DESC },
    { "game", "palette", L.INST_WHO_GAME, L.INST_WHO_GAME_DESC }, { "off", "interface", L.INST_WHO_OFF, L.INST_WHO_OFF_DESC } }
local LEFT_W = 392
for _, part in ipairs(Config.SETUP_PARTS) do
    local m = ns.modules[part.module]
    if I:Exists(part.module) then
        step({ key = part.module, group = L.INST_GROUP_PARTS, module = part.module, icon = m.icon, label = m.label, title = m.label,
            desc = m.desc,
            build = function(body)
                body.plate = plate(body, PLATE_H)
                body.who = {}
                local y = -PLATE_H - GAP
                for _, w in ipairs(WHO) do
                    if w[1] ~= "game" or I:CanDress(part.module) then
                        local c = card(body, LEFT_W, 84, w[2], w[3], w[4], function() I:UsePart(part.module, w[1]) end)
                        c:SetPoint("TOPLEFT", 0, y)
                        body.who[w[1]] = c
                        y = y - 84 - 10
                    end
                end
                body.off = W.Text(body.plate, "title", "text.primary", "CENTER"); body.off:SetPoint("CENTER")
                body.off:SetText(L.INST_OFF)
                return function()
                    local now, live = I:Part(part.module), ns:GetModule(part.module)
                    for who, c in pairs(body.who) do c:SetPicked(who == now) end
                    if live and not body.sample then body.sample = true; samples(body.plate, part, live) end
                    -- (a part that was switched on just now is not loaded before the reload: its settings come with it)
                    if live and not body.rows and ns.options[part.module] then
                        local rows = Config.BuildSchemaPage(body, live, Config.PartRows(part), true)
                        rows:SetPoint("TOPLEFT", LEFT_W + 4, -PLATE_H); rows:SetPoint("BOTTOMRIGHT", 28, 0)
                        if part.units and rows.scope then
                            rows.scope.unit = part.units[1]
                            rows.Targets = function() return part.units end
                        end
                        rows:Refresh()
                        body.rows = rows
                    elseif body.rows then body.rows:Refresh() end
                    if body.rows then body.rows:SetAlpha(now == "vortex" and 1 or 0.35) end
                    body.off:SetShown(now == "off")
                    if body.sample then body.plate:Dim(now == "off" and 0.12 or 1); body.plate:Redraw() end
                end
            end })
    end
end

step({ key = "features", group = L.INST_GROUP_EXTRAS, icon = "addon", label = "INST_FEATURES", title = "INST_FEATURES",
    desc = "INST_FEATURES_DESC", build = function(body)
    local w = (WIDTH - GAP) / 2
    body.rows = {}
    for _, key in ipairs(Config.SETUP_FEATURES) do
        local m = ns.modules[key]
        if I:Exists(key) then
            local n = #body.rows
            local r = switchCard(body, w, 96, m.icon or "addon", L[m.label] or m.label, L[m.desc] or "", function(v) I:UsePart(key,
                v and "vortex" or "off") end)
            r:SetPoint("TOPLEFT", n % 2 * (w + GAP), -math.floor(n / 2) * (96 + 12))
            r.key = key
            if I:IsNew(key) then
                r.new = W:Badge(r, L.INST_NEW, "accent.primary")
                r.new:SetPoint("LEFT", r.title, "LEFT", r.title:GetStringWidth() + 10, 0)
            end
            body.rows[n + 1] = r
        end
    end
    return function() for _, r in ipairs(body.rows) do r:Set(I:Part(r.key) == "vortex") end end
end })

---------------------------------------------------------------- layout and size
local function drawChosen(p)
    local st = I:State()
    if st.layout == "vortex" then return p:Draw(planned()) end
    if st.first then
        local uw, uh = I:Room(I:ScaleOf("game"))
        return p:Draw(Screen.Game(uw, uh), uw, uh)
    end
    p:Draw(Screen.Now())
end

local SIZES = { "auto", "small", "game", "custom" }
local function sizeName(key) return L["GEN_SCALE_MODE_" .. key:upper()] end
local SETS = { "dps", "tank", "heal", "classic" }
step({ key = "places", group = L.INST_GROUP_EXTRAS, icon = "layout", label = "INST_PLACES", title = "INST_PLACES",
    desc = "INST_PLACES_DESC", build = function(body)
    local G = ns.modules.General
    body.where, body.sizes = {}, {}
    for i, k in ipairs({ { "vortex", "cat-vortex", L.INST_VORTEX, L.INST_VORTEX_DESC }, { "own", "user", L.INST_MINE,
        L.INST_MINE_DESC } }) do
        local c = card(body, LEFT_W, 84, k[2], k[3], k[4], function() I:UseLayout(k[1]) end)
        c:SetPoint("TOPLEFT", 0, -(i - 1) * 94)
        body.where[k[1]] = c
    end
    text(body, "heading", "text.primary", 0, -200, LEFT_W, L.INST_SIZE, 17)
    for i, k in ipairs(SIZES) do
        local c = card(body, LEFT_W, 42, "resize", sizeName(k), nil, function() I:UseSize(k) end)
        c.icon:Hide()
        c.title:SetPoint("TOPLEFT", 18, -13); c.title:SetWidth(LEFT_W - 130)
        c.value:SetPoint("TOPRIGHT", -44, -14)
        c.check:SetPoint("TOPRIGHT", -16, -13)
        c:SetPoint("TOPLEFT", 0, -228 - (i - 1) * 48)
        body.sizes[k] = c
    end
    local slider = W:Slider(body, G.SCALE_MIN, G.SCALE_MAX, 0.01, true)
    slider:SetPoint("TOPLEFT", 0, -422); slider:SetWidth(LEFT_W)
    slider.onChange = function(_, v) I:UseSize("custom", v); I:Refresh() end
    body.slider = slider
    local sets = {}
    for i, k in ipairs(SETS) do sets[i] = { value = k, label = L["GEN_SET_" .. k:upper()] } end
    body.set = chips(body, 0, -464, LEFT_W, L.GEN_LAYOUT_SET, sets, false, function(v) I:UseSet(v) end)
    body.about = text(body, "small", "text.muted", 0, -534, LEFT_W, L.GEN_LAYOUT_SET_DESC)
    local sw = WIDTH - LEFT_W - 28
    body.screen = Screen:New(body, sw, 500)
    body.screen:SetPoint("TOPRIGHT")
    body.icon = W.Icon(body, "success", 18, "state.success")
    body.icon:SetPoint("TOPLEFT", body.screen.glass, "BOTTOMLEFT", 0, -18)
    body.fit = text(body, "body", "text.primary", 0, 0, sw - 30)
    body.fit:ClearAllPoints(); body.fit:SetPoint("TOPLEFT", body.icon, "TOPRIGHT", 10, 1)
    body.room = text(body, "small", "text.muted", 0, 0, sw - 30)
    body.room:ClearAllPoints(); body.room:SetPoint("TOPLEFT", body.fit, "BOTTOMLEFT", 0, -6)
    body.corners = chips(body, LEFT_W + 28, -534, sw, L.INST_CORNERS, {
        { value = "chat", label = L.INST_TWO_CHATS, tip = L.INST_TWO_CHATS_DESC },
        { value = "meters", label = L.INST_METERS, tip = L.INST_METERS_DESC } }, true, function(set)
        if (set.chat or false) ~= I:TwoChats() then I:UseTwoChats(set.chat) end
        for _, h in ipairs(I.HELPERS) do
            if h.key == "meters" and I:Offers(h) and I:HelperOn(h) ~= (set.meters or false) then I:UseHelper(h, set.meters or false) end
        end
    end)
    return function()
        local st, now = I:State(), I:Size()
        for k, c in pairs(body.where) do c:SetPicked(st.layout == k) end
        for s, c in pairs(body.sizes) do c:SetPicked(now == s); c.value:SetText(percent(I:ScaleOf(s))) end
        slider:SetShown(now == "custom"); slider:SetValue(I:ScaleOf("custom"))
        local planning = st.layout == "vortex"
        body.set:SetShown(planning); body.set.label:SetShown(planning); body.about:SetShown(planning)
        body.set:SetValue(I:Set())
        local roomy = planning and I:ChatRoom()
        body.corners:SetShown(roomy); body.corners.label:SetShown(roomy)
        local meters
        for _, h in ipairs(I.HELPERS) do if h.key == "meters" then meters = I:Offers(h) and I:HelperOn(h) end end
        body.corners:SetValue({ chat = I:TwoChats() or nil, meters = meters or nil })
        drawChosen(body.screen)
        local scale = I:ScaleOf(now)
        local pw, ph = G.ScreenInfo()
        local uw, uh = I:Room(scale)
        body.room:SetText(L.GEN_FIT_SCREEN_VALUE:format(pw, ph, uw, uh, math.floor(scale * 100 + 0.5)))
        local fit, largest = I:FitOf(scale)
        local tight = planning and fit == "tight"
        ns.Icons:Apply(body.icon, tight and "warning" or "success", 18)
        ns.Icons:Tint(body.icon, tight and "state.warning" or "state.success")
        body.fit:SetText(not planning and L.INST_MINE_DESC or tight and L.INST_FIT_TIGHT:format(math.floor(largest * 100))
            or fit == "compact" and L.INST_FIT_COMPACT or L.INST_FIT_ALL)
    end
end })

---------------------------------------------------------------- what came of it
local function count(keys, want)
    local n = 0
    for _, k in ipairs(keys) do if I:Part(k) == want then n = n + 1 end end
    return n
end
local PART_KEYS = {}
for i, part in ipairs(Config.SETUP_PARTS) do PART_KEYS[i] = part.module end
local ANSWERS = {
    theme = function()
        local key = Config:CurrentTheme()
        for _, p in ipairs(Config.PRESETS) do if p.key == key then return L[p.label] end end
        return L.INST_THEME_OWN
    end,
    play = function(st)
        local out, helpers = { L["INST_ROLE_" .. I:Role()] }, 0
        for _, p in ipairs(I.PLAY) do if st.play[p] then out[#out + 1] = L["INST_PLAY_" .. p:upper()] end end
        for _, h in ipairs(I.HELPERS) do if I:Offers(h) and I:HelperOn(h) then helpers = helpers + 1 end end
        out[#out + 1] = L.INST_HELPERS_ON:format(helpers)
        return table.concat(out, ", ")
    end,
    parts = function() return L.INST_PARTS_COUNT:format(count(PART_KEYS, "vortex"), count(PART_KEYS, "game"), count(PART_KEYS,
        "off")) end,
    features = function() return L.INST_FEATURES_ON:format(count(Config.SETUP_FEATURES, "vortex")) end,
    places = function(st)
        return (st.layout == "vortex" and L.INST_VORTEX or L.INST_MINE) .. ", " .. sizeName(I:Size()) .. " " .. percent(I:ScaleOf(I:Size()))
    end,
}
step({ key = "done", group = L.INST_GROUP_EXTRAS, icon = "check", label = "INST_FINISH", title = "INST_FINISH",
    desc = "INST_FINISH_DESC", build = function(body)
    body.rows = {}
    for i, a in ipairs({ { "theme", "palette", "INST_LOOK" }, { "play", "play", "INST_PLAY" }, { "parts", "interface",
        "INST_GROUP_PARTS" },
        { "features", "addon", "INST_FEATURES" }, { "places", "layout", "INST_PLACES" } }) do
        local c = card(body, LEFT_W, 72, a[2], L[a[3]], "", function() I:Open(a[1]) end)
        c:SetPoint("TOPLEFT", 0, -(i - 1) * 82)
        c.answer = a[1]
        body.rows[i] = c
    end
    local sw = WIDTH - LEFT_W - 28
    body.screen = Screen:New(body, sw, 440)
    body.screen:SetPoint("TOPRIGHT")
    body.game = switchCard(body, LEFT_W, 122, "editmode", L.GEN_GAME_LAYOUT_USE, L.GEN_GAME_LAYOUT_USE_DESC,
        function(v) I:State().game = v end)
    body.game.desc:SetMaxLines(6)
    body.game:SetPoint("TOPLEFT", 0, -422)
    body.arrange = W:Button(body, L.SETUP_ARRANGE, "secondary", "movers", 220)
    body.arrange:SetPoint("TOPRIGHT", 0, -456)
    body.arrange.onClick = function() I:Finish(true) end
    body.reload = text(body, "body", "text.secondary", LEFT_W + 28, -462, sw - 240, L.INST_FINISH_RELOAD)
    return function()
        local st = I:State()
        for _, c in ipairs(body.rows) do c.desc:SetText(ANSWERS[c.answer](st)); c:SetPicked(false) end
        body.game:SetShown(I:OffersGameLayout()); body.game:Set(I:GameLayout())
        body.reload:SetShown(I:NeedsReload())
        drawChosen(body.screen)
    end
end })

---------------------------------------------------------------- the way through
function I:Index(key)
    for i, s in ipairs(STEPS) do if s.key == key or key == "parts" and s.module then return i end end
    return 1
end
function I:Open(key) return self:Go(self:Index(key)) end

-- The first page's three ways: everything at once, part by part, or what the player has.
function I:Way(way)
    local st = self:State()
    if way == "all" then
        if self:UseEverything() then self:Open("done") end
        return
    end
    if self:UseLayout(way == "own" and "own" or "vortex") == false and st.layout ~= (way == "own" and "own" or "vortex") then return end
    st.way = way
    self:Go(2)
end

---------------------------------------------------------------- window
local TAG = { vortex = { L.INST_TAG_VORTEX, "accent.text" }, game = { L.INST_TAG_GAME, "text.secondary" },
    off = { L.INST_TAG_OFF, "text.muted" } }
local function buildRail(c)
    c.rail = CreateFrame("Frame", nil, c)
    c.rail:SetPoint("TOPLEFT", RAIL_X, -92)
    c.rail:SetSize(RAIL_W, 780)
    c.rail.items = {}
    local y, group = 0, nil
    for i, s in ipairs(STEPS) do
        if s.group ~= group then
            group = s.group
            text(c.rail, "small", "text.muted", 12, y - (i > 1 and 12 or 0), RAIL_W - 20, group)
            y = y - (i > 1 and 36 or 24)
        end
        local b = CreateFrame("Button", nil, c.rail)
        b:SetSize(RAIL_W, 30)
        b:SetPoint("TOPLEFT", 0, y)
        y = y - 32
        b.icon = W.Icon(b, s.icon, 15, "text.secondary"); b.icon:SetPoint("LEFT", 12, 0)
        b.tag = W.Text(b, "small", "text.muted", "RIGHT"); b.tag:SetPoint("RIGHT", -10, 0)
        b.label = W.Text(b, "body", "text.primary", "LEFT")
        b.label:SetPoint("LEFT", 38, 0); b.label:SetPoint("RIGHT", b.tag, "LEFT", -6, 0)
        b.label:SetText(L[s.label] or s.label)
        ns.Script(b, "OnEnter", function(self) self.hover = true; I:PaintRail() end)
        ns.Script(b, "OnLeave", function(self) self.hover = false; I:PaintRail() end)
        ns.Script(b, "OnClick", function() I:Go(i) end)
        c.rail.items[i] = b
    end
    c.rail.high = -y
    Skin:Register(c.rail, function() if I.index then I:PaintRail() end end)
end

function I:PaintRail()
    for i, b in ipairs(win and win.rail.items or {}) do
        local cur, s = i == self.index, STEPS[i]
        Skin:Panel(b, (cur or b.hover) and "hover" or nil, { border = cur and "accent.primary" or nil, round = W.Metrics.radius.nav })
        local tag = s.module and TAG[self:Part(s.module)]
        local fresh = not self.visited[i] and self:IsNew(s.key) -- (until it has been looked at)
        b.tag:SetText(fresh and L.INST_NEW or tag and tag[1] or "")
        if fresh or tag then Skin:Text(b.tag, "small", fresh and "state.success" or tag[2]) end
        ns.Icons:Tint(b.icon, cur and "accent.primary" or self.visited[i] and "text.primary" or "text.muted")
        Skin:Text(b.label, "body", cur and "accent.text" or self.visited[i] and "text.primary" or "text.secondary")
    end
end

-- The vortex behind it all: two pictures of light that turn at different speeds. Still with Reduce motion.
local function buildSky(f)
    f.sky = CreateFrame("Frame", nil, f)
    f.sky:SetPoint("TOPLEFT", 1, -1); f.sky:SetPoint("BOTTOMRIGHT", -1, 1)
    f.sky:SetClipsChildren(true)
    f.ground = W.Texture(f.sky, "BACKGROUND", 0); f.ground:SetAllPoints()
    f.lights = {}
    for i, l in ipairs({ { "SetupArms", 420, "accent.secondary", 0.55 }, { "SetupDust", 260, "accent.primary", 0.75 } }) do
        local t = f.sky:CreateTexture(nil, "BACKGROUND", nil, i)
        t:SetTexture(ART .. l[1] .. ".png")
        t:SetBlendMode("ADD")
        t:SetPoint("CENTER", f.sky, "CENTER", 0, 0)
        t.spin = f.sky:CreateAnimationGroup()
        t.spin:SetLooping("REPEAT")
        local a = t.spin:CreateAnimation("Rotation")
        a:SetTarget(t); a:SetDegrees(360); a:SetDuration(l[2])
        t.token, t.alpha = l[3], l[4]
        f.lights[i] = t
    end
    Skin:Register(f.sky, function()
        Skin:Panel(f, "sunken", { border = "accent.primary", shadow = 40 })
        W.Color(f.ground, "bg.sunken", 0.985)
        for _, t in ipairs(f.lights) do W.Color(t, t.token, t.alpha) end
    end)
end
local function turnSky()
    for _, t in ipairs(win.lights) do
        if win:IsShown() and not Theme.settings.reduceMotion then t.spin:Play() else t.spin:Stop() end
    end
end

local function build()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
    f:SetPoint("CENTER")
    f:EnableMouse(true); f:EnableMouseWheel(true)
    f:SetMovable(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton")
    ns.Script(f, "OnDragStart", f.StartMoving); ns.Script(f, "OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    win, I.window = f, f
    buildSky(f)
    local c = CreateFrame("Frame", nil, f)
    c:SetSize(CANVAS_W, CANVAS_H); c:SetPoint("CENTER")
    f.canvas = c
    c.emblem = c:CreateTexture(nil, "ARTWORK")
    c.emblem:SetSize(40, 40); c.emblem:SetPoint("TOPLEFT", RAIL_X + 6, -32)
    ns.Icons:Brand(c.emblem, "emblem", 40)
    c.name = W.Text(c, "brand", "text.primary", "LEFT"); c.name:SetPoint("LEFT", c.emblem, "RIGHT", 12, 0)
    c.name:SetText(ns.title or "Vortex UI")
    f.title = text(c, "title", "text.primary", X, -44, WIDTH - 200, nil, 32)
    f.title:SetWordWrap(false)
    f.desc = text(c, "body", "text.secondary", X, -88, WIDTH - 40, nil, 16)
    f.desc:SetMaxLines(2)
    buildRail(c)
    f.rail = c.rail
    f.page = CreateFrame("Frame", nil, c)
    f.page:SetPoint("TOPLEFT", X, -TOP); f.page:SetSize(WIDTH, CANVAS_H - TOP - 84)
    f.pages = {}

    f.next = W:Button(c, L.INST_NEXT, "primary", "arrow-right", 210); f.next:SetHeight(38); f.next:SetPoint("BOTTOMRIGHT", -40, 28)
    f.back = W:Button(c, L.INST_BACK, "secondary", "arrow-left", 130); f.back:SetHeight(38); f.back:SetPoint("RIGHT", f.next, "LEFT",
        -10, 0)
    f.cancel = W:Button(c, L.INST_CANCEL, "ghost", "close", 190); f.cancel:SetHeight(38); f.cancel:SetPoint("BOTTOMLEFT", X, 28)
    W.AttachTooltip(f.cancel, L.INST_CANCEL, L.INST_CANCEL_DESC)
    f.track = W.Texture(c, "ARTWORK", 1); f.track:SetPoint("BOTTOMLEFT", X, 82); f.track:SetSize(WIDTH, 2)
    f.progress = W.Texture(c, "ARTWORK", 2); f.progress:SetPoint("BOTTOMLEFT", X, 82); f.progress:SetHeight(2)
    f.close = W:IconButton(c, "close", 30, L.CLOSE); f.close:SetPoint("TOPRIGHT", -36, -34)
    -- resting on the eye lets the game show through, as it is now
    f.eye = W:Button(f, L.INST_SEE_GAME, "secondary", "eye", 200)
    f.eye:SetIgnoreParentAlpha(true)
    ns.HookScript(f.eye, "OnEnter", function() f:SetAlpha(0) end)
    ns.HookScript(f.eye, "OnLeave", function() f:SetAlpha(1) end)
    Skin:Register(c, function()
        W.Color(f.track, "border.strong")
        Skin:Gradient(f.progress, "HORIZONTAL", "accent.primary", "accent.secondary")
    end)
    f.next.onClick = function() if I.index >= #STEPS then I:Finish(false) else I:Go(I.index + 1) end end
    f.back.onClick = function() I:Go(I.index - 1) end
    f.cancel.onClick = function() I:Cancel() end
    -- (the setup never just closes: leaving it early is a question, and going on is the easy answer)
    f.close.onClick = function()
        W.Ask({ title = L.INST_LEAVE, text = L.INST_LEAVE_TEXT, ok = L.INST_LEAVE_STAY, cancel = L.INST_LEAVE_GO, icon = "question",
            onCancel = function() I:Close() end })
    end
    ns.HookScript(f, "OnShow", turnSky); ns.HookScript(f, "OnHide", turnSky)
    return f
end

local function fitWindow()
    if not (win and win:IsShown()) then return end
    local w, h = UIParent:GetSize()
    if not (w and h and w > 0 and h > 0) then return end
    local s = math.min(w / CANVAS_W, h / CANVAS_H) * share()
    win:SetSize(CANVAS_W * s, CANVAS_H * s)
    if math.abs((win.canvas:GetScale() or 1) - s) > 0.0005 then win.canvas:SetScale(s); Skin:Reapply(win.canvas) end
    win.eye:SetScale(s)
    win.eye:ClearAllPoints()
    win.eye:SetPoint("TOPRIGHT", win.canvas, "TOPRIGHT", -80, -35)
    local side = CANVAS_W * s * 1.12
    for _, t in ipairs(win.lights) do
        t:SetSize(side, side)
        t:ClearAllPoints(); t:SetPoint("CENTER", win.canvas, "CENTER", EYE_X * s, EYE_Y * s)
    end
end

function I:Refresh()
    if not (win and win:IsShown() and self:State()) then return end
    fitWindow()
    win.pages[self.index].refresh()
    local last = self.index == #STEPS
    win.next:SetText(last and (self:NeedsReload() and L.INST_DONE_RELOAD or L.INST_DONE) or L.INST_NEXT)
    self:PaintRail()
end

function I:Go(i)
    if not win then return end
    i = math.max(1, math.min(#STEPS, i))
    local s = STEPS[i]
    W.HidePopover()
    self.index = i
    self.visited[i] = true
    self:State().step = s.key
    if not win.pages[i] then
        local body = CreateFrame("Frame", nil, win.page)
        body:SetAllPoints()
        win.pages[i] = body
        body.refresh = s.build(body)
    end
    for k, p in pairs(win.pages) do p:SetShown(k == i) end
    win.title:SetText(L[s.title] or s.title)
    win.desc:SetText(L[s.desc] or "")
    win.back:SetShown(i > 1)
    win.progress:SetWidth(math.max(2, WIDTH * (i - 1) / (#STEPS - 1)))
    self:Refresh()
    if not Theme.settings.reduceMotion then ns.Anim:FadeIn(win.pages[i], 0.18) end
    return win.pages[i]
end

--[[ Opens the setup: at a step (its number or key), where it was left, or at the first. A first install starts with Vortex's
    layout on; later the profile stands as it is until something is picked. ]]
function Config:ShowSetup(at)
    if InCombatLockdown() then ns:Print(L.INST_COMBAT) return end
    I:NoteLoaded()
    I:Begin()
    ns.SafeCall(P.UseRealIcons)
    if not win then
        build()
        ns.Events:On("UI_SCALE_CHANGED", I, fitWindow)
        ns.Events:On("DISPLAY_SIZE_CHANGED", I, function() I:Refresh() end)
        -- a fight needs the screen: the setup steps aside and is back at the same page when it is over
        ns.Events:On("PLAYER_REGEN_DISABLED", I, function()
            if not win:IsShown() then return end
            win:Hide()
            ns:Print(L.INST_FIGHT)
            ns.Combat:Run("setup", function() if I:State() then Config:ShowSetup() end end)
        end)
    end
    I.visited = I.visited or {}
    local st = I:State()
    if not st.layout then
        if st.first then I:UseLayout("vortex") else st.layout = "own" end
    end
    win:Show()
    at = at or st.step or 1
    local i = type(at) == "number" and at or I:Index(at)
    for n = 1, i - 1 do if st.step then I.visited[n] = true end end
    I:Go(i)
    return win
end
