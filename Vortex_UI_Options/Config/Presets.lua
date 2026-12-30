local _, ns = ...
local L = ns.L
local W, Skin, Media, Theme = ns.Widgets, ns.Skin, ns.Media, ns.Theme
local Config = ns.Config
local U = ns.Util

--[[ Vortex › Appearance: seven complete themes, put on in one click, with Undo for the session. A theme only writes
    settings that already exist (the same values you could pick by hand); it never adds or renames saved keys. It
    also puts every font and texture row that allows it back to Default, so the whole interface follows the theme.
    Resting the mouse on a card shows the theme on this window first (Config/Fade.lua). The setup offers the same cards. ]]
local PRESETS = {
    { key = "vortex", label = "PRESET_VORTEX", desc = "PRESET_VORTEX_DESC",
      general = { preset = "vortex", barTexture = "Light", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 4 } },
    { key = "phoenix", label = "PRESET_PHOENIX", desc = "PRESET_PHOENIX_DESC",
      general = { preset = "phoenix", barTexture = "Light", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 4 } },
    { key = "clean", label = "PRESET_CLEAN", desc = "PRESET_CLEAN_DESC",
      general = { preset = "azure", barTexture = "Flat", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 2 } },
    { key = "vivid", label = "PRESET_VIVID", desc = "PRESET_VIVID_DESC",
      general = { preset = "violet", barTexture = "Smooth", uiFont = "", unitFont = "VortexFontBold",
          borderStyle = "glow", corners = 7 } },
    { key = "grove", label = "PRESET_GROVE", desc = "PRESET_GROVE_DESC",
      general = { preset = "emerald", barTexture = "Soft", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 11 } },
    { key = "crimson", label = "PRESET_CRIMSON", desc = "PRESET_CRIMSON_DESC",
      general = { preset = "crimson", barTexture = "Gradient", uiFont = "", unitFont = "", borderStyle = "ember", corners = 2 } },
    { key = "moonlight", label = "PRESET_MOONLIGHT", desc = "PRESET_MOONLIGHT_DESC",
      general = { preset = "silver", barTexture = "Satin", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 7 } },
}
-- (the themes other addons brought: VortexUI:RegisterTheme)
for _, t in ipairs(Theme.presets) do
    if t.plugin then PRESETS[#PRESETS + 1] = { key = t.key, label = t.label, desc = t.desc, general = t.look } end
end
Config.PRESETS = PRESETS

-- Border rows a theme sets to follow it (module, path); the style itself is General's theme.borderStyle.
local BORDERS = {
    { "Auras", "border.style" }, { "NamePlates", "border.style" }, { "GroupFrames", "border.style" },
    { "CastBars", "bars.player.border.style" }, { "CastBars", "bars.target.border.style" },
    { "CastBars", "bars.focus.border.style" },
    { "Tracker", "viewers.essential.border.style" }, { "Tracker", "viewers.utility.border.style" },
    { "Tracker", "viewers.buffs.border.style" }, { "Tracker", "viewers.bars.border.style" },
}

local undo -- { { m, path, old }, ... } of the last preset applied this session

local function set(changes, m, path, value)
    if not (m and m.db) then return end
    local old = U.GetPath(m.db, path)
    if old == nil or U.Equal(old, value) then return end
    changes[#changes + 1] = { m, path, U.DeepCopy(old) }
    ns.DB:Set(m, path, value)
end

-- Every font/texture row that can follow the theme, as (module, path) pairs.
local function followRows()
    local out = {}
    if not Config.MirrorCollect then return out end
    for _, kind in ipairs({ "font", "texture" }) do
        for _, e in ipairs(Config.MirrorCollect(kind)) do
            if e.item.allowDefault then
                if e.units then
                    for _, u in ipairs(e.units) do out[#out + 1] = { e.m, (e.item.key:gsub("@", u)) } end
                else
                    out[#out + 1] = { e.m, e.item.key }
                end
            end
        end
    end
    return out
end

function Config:ApplyPreset(key)
    local p
    for _, it in ipairs(PRESETS) do if it.key == key then p = it end end
    if not p then return 0 end
    local changes = {}
    local general = ns.modules.General
    Theme:Hold() -- everything repaints once, at the end
    for k, v in pairs(p.general) do set(changes, general, "theme." .. k, v) end
    for _, b in ipairs(BORDERS) do
        local m = ns.modules[b[1]]
        if m and U.GetPath(m.defaults, b[2]) ~= nil then set(changes, m, b[2], "theme") end
    end
    for _, r in ipairs(followRows()) do set(changes, r[1], r[2], "") end
    if #changes > 0 then undo = changes end
    Theme:Release()
    return #changes
end

--[[ Somebody's look (Config/Look.lua) over yours, undone like a theme. values: { { m, path, value }, ... }.
    Returns how many settings changed. ]]
function Config:ApplyLookValues(values)
    local changes = {}
    Theme:Hold()
    for _, v in ipairs(values) do set(changes, v[1], v[2], v[3]) end
    if #changes > 0 then undo = changes end
    Theme:Release()
    return #changes
end

-- The theme in use: the one whose colours, bars, fonts and borders are all as it sets them (nil: a look of your own).
function Config:CurrentTheme()
    for _, p in ipairs(PRESETS) do
        local all = true
        for k, v in pairs(p.general) do if Theme.settings[k] ~= v then all = false end end
        if all then return p.key end
    end
end

function Config:UndoPreset()
    if not undo then return 0 end
    local n = #undo
    Theme:Hold()
    for i = n, 1, -1 do
        local c = undo[i]
        ns.DB:Set(c[1], c[2], c[3])
    end
    undo = nil
    Theme:Release()
    return n
end

function Config:CanUndoPreset() return undo ~= nil end

---------------------------------------------------------------- the theme card
-- One theme, drawn in its own colours, texture, fonts and border whatever the window wears. The whole card is the
-- button; resting on it shows the theme on the window. small: no description (the setup's narrow column).
-- A theme without a key (somebody's look, Config/ShareWindow.lua: title, custom) is only a picture.
local function lookCard(parent, p, width, onApply, small)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(width, small and 88 or 146)
    c.theme = p
    c.accent = W.Texture(c, "ARTWORK", 2)
    c.accent:SetPoint("TOPLEFT", 12, 0); c.accent:SetPoint("TOPRIGHT", -12, 0)
    c.accent:SetHeight(2)
    c.title = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.title:SetPoint("TOPLEFT", 14, -13); c.title:SetPoint("TOPRIGHT", -34, -13)
    c.title:SetJustifyH("LEFT"); c.title:SetWordWrap(false)
    c.check = W.Icon(c, "check", 14, "accent.primary")
    c.check:SetPoint("TOPRIGHT", -12, -13)
    if not small then
        c.desc = W.Text(c, "small", "text.secondary", "LEFT")
        c.desc:SetPoint("TOPLEFT", 14, -36); c.desc:SetPoint("TOPRIGHT", -14, -36)
        c.desc:SetWordWrap(true)
        c.desc:SetJustifyV("TOP")
        c.desc:SetMaxLines(3) -- the full text is the card's tooltip
    end
    c.bars = {}
    for i, v in ipairs({ 0.86, 0.6, 0.34 }) do
        local b = CreateFrame("StatusBar", nil, c)
        b:SetMinMaxValues(0, 1); b:SetValue(v)
        b:SetHeight(i == 1 and 16 or 8)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.edge = CreateFrame("Frame", nil, b)
        b.edge:SetAllPoints()
        Skin:Clip(b.edge, b.bg, true)
        c.bars[i] = b
    end
    c.bars[1]:SetPoint("BOTTOMLEFT", 14, 40); c.bars[1]:SetPoint("BOTTOMRIGHT", -14, 40)
    c.bars[2]:SetPoint("BOTTOMLEFT", 14, 26); c.bars[2]:SetPoint("BOTTOMRIGHT", -14, 26)
    c.bars[3]:SetPoint("BOTTOMLEFT", 14, 13); c.bars[3]:SetPoint("BOTTOMRIGHT", -14, 13)
    -- the theme's edge around the first bar, in its own colours
    local colors = Theme:PresetColors(p.general.preset, p.custom)
    ns.Flame:Attach(c.bars[1], "window", { preset = p.general.preset, size = 0.45, always = true,
        colors = { colors.primary, colors.glow } })
    c.name = c.bars[1]:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.name:SetPoint("LEFT", 6, 0)
    local function draw(self)
        local g = p.general
        local pr, pg, pb = Theme:Color("accent.primary")
        local lit = self.inUse or self.hover
        Skin:Panel(self, self.hover and "hover" or "raised",
            { border = lit and "accent.primary" or "border.subtle", round = W.Metrics.radius.card })
        self.accent:SetColorTexture(pr, pg, pb, 1)
        ns.Skin.SetFont(self.title, g.uiFont ~= "" and Media:Font(g.uiFont) or Theme:Font("body"), 15, "")
        self.title:SetTextColor(Theme:Color("text.primary"))
        self.title:SetText(p.title or L[p.label])
        if self.desc then self.desc:SetText(L[p.desc]) end
        local tex = Media:Bar(g.barTexture)
        local fills = { { pr, pg, pb }, { Theme:Color("accent.secondary") }, { Theme:Color("accent.glow") } }
        for i, b in ipairs(self.bars) do
            b:SetStatusBarTexture(tex)
            Skin:Clip(b.edge, b:GetStatusBarTexture())
            b:SetStatusBarColor(fills[i][1], fills[i][2], fills[i][3])
            b.bg:SetTexture(tex)
            W.Color(b.bg, "bg.sunken", 0.85)
            Skin:BorderSpec(b.edge, { style = g.borderStyle, size = 1, color = false,
                round = math.min(g.corners or 4, b:GetHeight() / 2) }, "border.black")
        end
        ns.Skin.SetFont(self.name, g.unitFont ~= "" and Media:Font(g.unitFont) or Theme:Font("unit"), 11, "OUTLINE")
        self.name:SetText(L.PREVIEW_UNIT_PLAYER)
    end
    function c:Paint()
        self.inUse = p.key ~= nil and Config:CurrentTheme() == p.key
        self.check:SetShown(self.inUse)
        local shape = Theme.cornerShape -- (the card wears its theme's own corners)
        Theme.cornerShape = Theme:ShapeOf(p.general.preset, p.general.cornerShape or Theme.settings.cornerShape)
        Theme:With(Theme:TokensFor(p.general.preset, p.custom), draw, self)
        Theme.cornerShape = shape
    end
    Skin:Register(c, c.Paint)
    if not p.key then c:EnableMouse(false) return c end
    W.AttachTooltip(c, function(self) return self.inUse and L.THEME_IN_USE:format(L[p.label]) or L[p.label] end,
        function(self) return L[p.desc] .. (self.inUse and "" or "\n" .. L.THEME_CARD_TIP) end)
    ns.HookScript(c, "OnEnter", function(self) self.hover = true; self:Paint(); Config.Fade:Look(p.general.preset) end)
    ns.HookScript(c, "OnLeave", function(self) self.hover = false; self:Paint(); Config.Fade:Look(nil) end)
    ns.Script(c, "OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        onApply(p)
    end)
    return c
end

Config.LookCard = lookCard

---------------------------------------------------------------- page
local function refreshPage()
    local pg = Config.pages and Config.pages[Config.current]
    if pg and pg.Refresh then pg:Refresh() end
end

Config.RefreshPage = refreshPage

local function applied(p)
    local n = Config:ApplyPreset(p.key)
    Config:SetStatus(L.PRESET_APPLIED:format(L[p.label], n), "state.success", "presets")
    refreshPage()
end

local COLUMNS, CARD_GAP, CARD_H = 4, 12, 146 -- the first card, the addon's own look, takes two places
local function cardsRow(row)
    local holder = CreateFrame("Frame", nil, row)
    holder:SetHeight(2 * CARD_H + CARD_GAP)
    holder.natural = true
    holder.cards = {}
    local function layout()
        local w = holder:GetWidth()
        if not w or w <= 0 then return end
        local cw = math.floor((w - (COLUMNS - 1) * CARD_GAP) / COLUMNS)
        for i, c in ipairs(holder.cards) do
            local at = i == 1 and 0 or i
            c:SetWidth(i == 1 and 2 * cw + CARD_GAP or cw)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", (at % COLUMNS) * (cw + CARD_GAP), -math.floor(at / COLUMNS) * (CARD_H + CARD_GAP))
        end
    end
    for i, p in ipairs(PRESETS) do holder.cards[i] = lookCard(holder, p, 220, applied) end
    ns.Script(holder, "OnSizeChanged", layout)
    layout()
    return holder
end

local schema = {
    { type = "header", label = "APPEARANCE_THEMES", icon = "presets" },
    { type = "description", text = "PRESETS_INTRO" },
    { type = "custom", label = "", fullWidth = true, build = cardsRow,
      keywords = "theme look preset ember clean vivid grove crimson moonlight blue violet green red silver" },
    { type = "button", label = "PRESETS_UNDO", desc = "PRESETS_UNDO_DESC", button = "PRESETS_UNDO_BUTTON", icon = "reset",
      disabled = function() return not Config:CanUndoPreset() end,
      func = function()
          local n = Config:UndoPreset()
          Config:SetStatus(n > 0 and L.PRESET_UNDONE:format(n) or L.PRESET_NOTHING, n > 0 and "state.success" or nil, "reset")
          refreshPage()
      end },
}
Config.ThemeRows = schema

-- General › Behaviour: the setup again (Options/General.lua adds these rows).
Config.SetupRows = {
    { type = "header", label = "SETUP_HEADER", icon = "presets" },
    { type = "button", label = "SETUP_WIZARD", desc = "SETUP_WIZARD_DESC", button = "SETUP_WIZARD_BUTTON", icon = "presets",
      keywords = "first install setup wizard start welcome layout scale role", func = function() Config:ShowSetup(1) end },
}

function Config:ShowLooks() return self:Show("appearance") end
