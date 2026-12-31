local _, ns = ...
local Opt = ns.Opt

local L = ns.L
local scaleGet = ns.Combat.CVarAccessors("uiScale", "number")
local _, rawScaleSet = ns.Combat.CVarAccessors("uiScale", "number")
local _, useScaleSet = ns.Combat.CVarAccessors("useUiScale")
-- uiScale only applies while useUiScale is on; the client keeps it between 0.64 and 1
local function scaleSet(m, v) useScaleSet(m, true); rawScaleSet(m, math.max(0.64, math.min(1, v))) end

-- Screen fit: what the screen gives Vortex (pixels, UI units, scale) and, on a short screen, the two answers.
local function screenText()
    local G = ns.modules.General
    local pw, ph, uw, uh, sc = G.ScreenInfo()
    local line = L.GEN_FIT_SCREEN_VALUE:format(pw, ph, uw, uh, math.floor(sc * 100 + 0.5))
    if G.IsShort() then line = line .. "\n" .. L.GEN_FIT_SHORT end
    return line
end
local function screenReadout(row)
    local f = CreateFrame("Frame", nil, row)
    f:SetSize(300, 48) -- three lines on a short screen: the numbers and the hint (it was cut there, 8 Dec report)
    f.text = ns.Widgets.Text(f, "small", "text.secondary", "RIGHT")
    f.text:SetPoint("RIGHT")
    f.text:SetWidth(300)
    f.text:SetWordWrap(true)
    function f:SetValue(v) self.text:SetText(v) end
    f:SetValue(screenText())
    return f
end
local SCALE_MODES = {
    { value = "auto", label = "GEN_SCALE_MODE_AUTO" },
    { value = "small", label = "GEN_SCALE_MODE_SMALL" },
    { value = "pixel", label = "GEN_SCALE_MODE_PIXEL" },
    { value = "game", label = "GEN_SCALE_MODE_GAME" },
    { value = "custom", label = "GEN_SCALE_MODE_CUSTOM" },
}
local FITS = { { value = "auto", label = "GEN_FIT_AUTO" },
    { value = "standard", label = "GEN_FIT_STANDARD" }, { value = "compact", label = "GEN_FIT_COMPACT" } }
local CHANNELS = {
    { value = "Master", label = "GEN_CHANNEL_MASTER" }, { value = "SFX", label = "GEN_CHANNEL_SFX" },
    { value = "Music", label = "GEN_CHANNEL_MUSIC" }, { value = "Ambience", label = "GEN_CHANNEL_AMBIENCE" },
    { value = "Dialog", label = "GEN_CHANNEL_DIALOG" },
}

local presets = {}
for _, p in ipairs(ns.Theme.presets) do presets[#presets + 1] = { value = p.key, label = p.label } end

-- Class colour overrides; right-click a swatch to return to the game's colour.
local function classColors(first, last)
    local keys, tokens, labels = {}, {}, {}
    for i = first, last do
        local cf = ns.Theme.CLASSES[i]
        if not cf then break end -- (WoW Forever lists fewer classes)
        keys[#keys + 1] = "theme.classColors." .. cf
        tokens[#tokens + 1] = "class." .. cf
        labels[#labels + 1] = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cf] or cf
    end
    -- a row left with no swatch (Forever) is not offered
    return { type = "colors", keys = keys, tokens = tokens, labels = labels, keywords = "class colour color override custom",
        feature = #keys == 0 and "retailClasses" or nil }
end

-- Power and dispel colour overrides: swatch rows like the class colours (right-click returns to the game's colour).
local function powerColors(first, last)
    local keys, tokens, labels = {}, {}, {}
    for i = first, last do
        local p = ns.Theme.POWERS[i]
        if not p then break end -- (and fewer powers)
        keys[#keys + 1] = "theme.powerColors." .. p
        tokens[#tokens + 1] = "power." .. p
        labels[#labels + 1] = ns.Theme.PowerName(p)
    end
    return { type = "colors", keys = keys, tokens = tokens, labels = labels, keywords = "power colour color mana rage energy override",
        feature = #keys == 0 and "retailClasses" or nil }
end
local DISPEL_LABEL = { Magic = ns.L.GEN_DISPEL_MAGIC, Curse = ns.L.GEN_DISPEL_CURSE, Disease = ns.L.GEN_DISPEL_DISEASE,
    Poison = ns.L.GEN_DISPEL_POISON, Bleed = ns.L.GEN_DISPEL_BLEED }
local function dispelColors()
    local keys, tokens, labels = {}, {}, {}
    for _, d in ipairs(ns.Theme.DISPELS) do
        keys[#keys + 1] = "theme.dispelColors." .. d
        tokens[#tokens + 1] = "dispel." .. d
        labels[#labels + 1] = DISPEL_LABEL[d]
    end
    return { type = "colors", keys = keys, tokens = tokens, labels = labels, label = "GEN_DISPEL_COLORS",
      desc = "GEN_DISPEL_COLORS_DESC", keywords = "dispel debuff colour color magic curse poison disease bleed" }
end

local function stillScreen(m) return m.db.theme.effects == "off" end
-- One place of the theme's edge (UI/Flame.lua): its switch, and behind the cog an edge of its own.
local function noEdge(m) return m.db.theme.flame.look == "none" end
local function edgeRow(o)
    return { type = "toggle", key = "theme.flame." .. o.part, label = o.label, desc = o.desc, disabled = noEdge,
        keywords = "theme edge border flame fire frost light hide " .. o.words,
        cog = { { type = "select", key = "theme.flame.own." .. o.part, label = "GEN_EDGE_HERE", desc = "GEN_EDGE_HERE_DESC",
            values = Opt.EDGES_HERE, disabled = noEdge } } }
end

-- The global rows of Vortex › Colors, Fonts and Textures. They stay General's settings
-- (module = "General"), so profiles, reset and presets keep working; the pages are built in Config/Appearance.lua.
local function owned(list)
    for _, item in ipairs(list) do item.module = "General" end
    return list
end
ns.GlobalRows = {
    colors = owned({
    { type = "header", label = "INST_ACCENT", icon = "theme" },
    { type = "select", key = "theme.preset", label = "GEN_ACCENT", desc = "THEME_DESC", values = presets,
      keywords = "theme color colour accent" },
    { type = "color", key = "theme.custom", label = "THEME_CUSTOM_COLOR",
      hidden = function(m) return m.db.theme.preset ~= "custom" end },
    { type = "toggle", key = "theme.liveEdge", label = "GEN_LIVE_EDGE", desc = "GEN_LIVE_EDGE_DESC",
      keywords = "gradient ember edge bar glow light signature" },
    { type = "toggle", key = "theme.softColors", label = "GEN_SOFT_COLORS", desc = "GEN_SOFT_COLORS_DESC",
      keywords = "class colour color bright pastel muted readable contrast" },
    { type = "header", label = "GEN_VISION_HEAD", icon = "eye" },
    { type = "select", key = "theme.vision", label = "GEN_VISION", desc = "GEN_VISION_DESC", values = Opt.VISION,
      keywords = "colour color blind blindness deuteranopia protanopia tritanopia accessibility red green see eyes" },
    { type = "toggle", key = "theme.contrast", label = "GEN_CONTRAST", desc = "GEN_CONTRAST_DESC",
      keywords = "high contrast readable accessibility dark black bright text eyes" },
    { type = "header", label = "GEN_CLASS_COLORS", icon = "palette", desc = "GEN_CLASS_COLORS_DESC" },
    Opt.With(classColors(1, #ns.Theme.CLASSES), { label = "GEN_CLASS_COLORS" }),
    { type = "header", label = "GEN_POWER_COLORS", icon = "palette", desc = "GEN_POWER_COLORS_DESC" },
    Opt.With(powerColors(1, 10), { label = "GEN_POWER_COLORS" }),
    Opt.With(powerColors(11, 16), { label = "GEN_POWER_COLORS_C" }),
    { type = "header", label = "GEN_DISPEL_COLORS", icon = "palette", desc = "GEN_DISPEL_COLORS_DESC" },
    dispelColors(),
    }),
    font = owned({
    { type = "header", label = "TYPOGRAPHY", icon = "fonts" },
    { type = "toggle", key = "theme.expressway", label = "GEN_EXPRESSWAY", desc = "GEN_EXPRESSWAY_DESC",
      keywords = "font expressway elvui ellesmere vortex" },
    { type = "font", key = "theme.uiFont", label = "UI_FONT", desc = "UI_FONT_DESC", allowDefault = true },
    { type = "font", key = "theme.unitFont", label = "UNIT_FONT", desc = "UNIT_FONT_DESC", allowDefault = true },
    { type = "range", key = "theme.fontScale", label = "FONT_SCALE", desc = "FONT_SCALE_DESC", min = 0.8, max = 1.4, step = 0.05,
      percent = true, keywords = "size accessibility" },
    { type = "select", key = "theme.outline", label = "GEN_OUTLINE", desc = "GEN_OUTLINE_DESC", values = ns.Opt.OUTLINE,
      keywords = "font outline thick monochrome global" },
    { type = "toggle", key = "blizzardFonts", label = "GEN_BLIZZARD_FONTS", desc = "GEN_BLIZZARD_FONTS_DESC",
      keywords = "replace blizzard game fonts names world" },
    }),
    edges = owned({
    { type = "header", label = "GEN_EDGES", icon = "palette", desc = "GEN_EDGES_DESC" },
    { type = "select", key = "theme.borderStyle", label = "BORDER", desc = "GEN_BORDER_DESC", values = Opt.BORDER_GLOBAL,
      keywords = "border edge glow outline shadow pixel inset ember global" },
    { type = "select", key = "theme.corners", label = "CORNERS", desc = "CORNERS_DESC", values = Opt.CORNERS_GLOBAL,
      keywords = "corner radius rounded round square shape" },
    { type = "select", key = "theme.cornerShape", label = "CORNER_SHAPE", desc = "CORNER_SHAPE_DESC", values = Opt.CORNER_SHAPES,
      disabled = function() return ns.Theme.settings.corners == 0 end, keywords = "corner cut bevel chamfer scoop angled round" },
    { type = "range", key = "theme.borderSize", label = "BORDER_SIZE", min = 1, max = 6, step = 1 },
    { type = "color", key = "theme.borderColor", label = "BORDER_COLOR", token = "border.black", alpha = true, reset = true,
      classToken = true },
    { type = "range", key = "theme.shadowAlpha", label = "GEN_SHADOW_ALPHA", min = 0, max = 1, step = 0.05, percent = true,
      keywords = "shadow strength depth dark" },
    { type = "header", label = "GEN_ICONS", icon = "presets" },
    { type = "select", key = "theme.icons", label = "GEN_ICONS_LOOK", desc = "GEN_ICONS_LOOK_DESC", values = Opt.ICONS,
      keywords = "icon icons 3d depth relief flat line colour color glyph set collection" },
    { type = "header", label = "GEN_WINDOW_LOOK", icon = "window" },
    { type = "toggle", key = "theme.windowArt", label = "WINDOW_ART", desc = "WINDOW_ART_DESC",
      keywords = "background art image design glass rounded embers forge window" },
    { type = "toggle", key = "theme.emblemFX", label = "EMBLEM_FX", desc = "EMBLEM_FX_DESC", keywords = "logo glow embers animation" },
    }),
    texture = owned({
    { type = "header", label = "BAR_TEXTURE", icon = "textures" },
    { type = "texture", key = "theme.barTexture", label = "BAR_TEXTURE", desc = "BAR_TEXTURE_DESC" },
    }),
    -- what moves on the game screen (UI/Effects.lua); shown at the top of Vortex › Glows and effects
    effects = owned({
    { type = "header", label = "GEN_EFFECTS", icon = "theme", desc = "GEN_EFFECTS_DESC" },
    { type = "select", key = "theme.effects", label = "GEN_EFFECTS_LEVEL", desc = "GEN_EFFECTS_LEVEL_DESC", values = Opt.EFFECTS,
      keywords = "effects animation motion moving glow flame fire calm still quiet performance" },
    { type = "header", label = "GEN_MOMENTS", icon = "bolt", desc = "GEN_MOMENTS_DESC" },
    { type = "toggle", key = "theme.moments.cast", label = "GEN_MOMENT_CAST", desc = "GEN_MOMENT_CAST_DESC", disabled = stillScreen,
      keywords = "effects moments short animation cast done finish" },
    { type = "toggle", key = "theme.moments.stop", label = "GEN_MOMENT_STOP", desc = "GEN_MOMENT_STOP_DESC", disabled = stillScreen,
      keywords = "effects moments short animation interrupt kick shake" },
    { type = "toggle", key = "theme.moments.press", label = "GEN_MOMENT_PRESS", desc = "GEN_MOMENT_PRESS_DESC", disabled = stillScreen,
      keywords = "effects moments short animation key press cast flash cooldown manager" },
    { type = "toggle", key = "theme.moments.ready", label = "GEN_MOMENT_READY", desc = "GEN_MOMENT_READY_DESC", disabled = stillScreen,
      keywords = "effects moments short animation cooldown ready back" },
    { type = "toggle", key = "theme.moments.point", label = "GEN_MOMENT_POINT", desc = "GEN_MOMENT_POINT_DESC", disabled = stillScreen,
      keywords = "effects moments short animation combo point holy power chi class" },
    { type = "toggle", key = "theme.moments.target", label = "GEN_MOMENT_TARGET", desc = "GEN_MOMENT_TARGET_DESC", disabled = stillScreen,
      keywords = "effects moments short animation target change select" },
    { type = "toggle", key = "theme.moments.fight", label = "GEN_MOMENT_FIGHT", desc = "GEN_MOMENT_FIGHT_DESC", disabled = stillScreen,
      keywords = "effects moments short animation combat start pull" },
    { type = "header", label = "GEN_EDGE", icon = "presets", desc = "GEN_EDGE_DESC" },
    { type = "select", key = "theme.flame.look", label = "GEN_EDGE_LOOK", desc = "GEN_EDGE_LOOK_DESC", values = Opt.EDGES,
      keywords = "theme edge border flame fire sparks embers frost ice lightning vines thorns mist stars" },
    { type = "select", key = "theme.flame.color", label = "GEN_FLAME_COLOR", desc = "GEN_FLAME_COLOR_DESC", values = Opt.FLAMES,
      keywords = "flame fire colour color red blue class phoenix vortex fel arcane holy edge border" },
    edgeRow({ part = "bars", label = "GEN_FLAME_BARS", desc = "GEN_FLAME_BARS_DESC", words = "action bar" }),
    edgeRow({ part = "units", label = "GEN_FLAME_UNITS", words = "player target focus unit frame" }),
    edgeRow({ part = "group", label = "GEN_FLAME_GROUP", desc = "GEN_FLAME_GROUP_DESC", words = "party raid" }),
    edgeRow({ part = "cast", label = "GEN_FLAME_CAST", desc = "GEN_FLAME_CAST_DESC", words = "cast bar" }),
    edgeRow({ part = "minimap", label = "GEN_FLAME_MINIMAP", desc = "GEN_FLAME_MINIMAP_DESC", words = "minimap map" }),
    edgeRow({ part = "chat", label = "GEN_FLAME_CHAT", words = "chat" }),
    edgeRow({ part = "meter", label = "GEN_FLAME_METER", words = "damage meter healing" }),
    edgeRow({ part = "menu", label = "GEN_FLAME_MENU", words = "micro menu game menu escape" }),
    edgeRow({ part = "window", label = "GEN_FLAME_WINDOW", words = "settings window gui" }),
    }),
}

local LAYOUTS = {
    { value = "dps", label = "GEN_SET_DPS" },
    { value = "tank", label = "GEN_SET_TANK" },
    { value = "heal", label = "GEN_SET_HEAL" },
    { value = "classic", label = "GEN_SET_CLASSIC" },
    { value = "wide", label = "GEN_SET_WIDE" },
    { value = "healer", label = "GEN_SET_HEALER" },
    { value = "low", label = "GEN_SET_LOW" },
}

-- the game's own Edit Mode layout: Vortex's, or back to the one before; both need a reload (Core/EditMode.lua)
local function switchGameLayout(use)
    local ok, why
    if use then ok, why = ns.EditMode:UseVortexLayout() else ok, why = ns.EditMode:LeaveVortexLayout() end
    if ok then ns.Widgets:AskReload() else ns:Print(why) end
end
local LAYOUT_WORDS = "edit mode layout quest tracker objective cooldown manager micro menu bags experience minimap overlap position"

local generalRows = {
    { type = "tab", label = "TAB_DISPLAY" },
    { type = "header", label = "GEN_SCALE", icon = "size", desc = "GEN_SCALE_HEADER_DESC" },
    { type = "custom", label = "GEN_FIT_SCREEN", desc = "GEN_FIT_SCREEN_DESC", height = 54, get = screenText,
      build = screenReadout, keywords = "screen resolution size units fit" },
    { type = "select", label = "GEN_SCALE_MODE", desc = "GEN_SCALE_MODE_DESC", values = SCALE_MODES, combat = true,
      get = function(m) return m:ScaleMode() end, set = function(m, v) m:SetScaleMode(v) end,
      keywords = "ui scale size uiparent pixel perfect crisp 768 custom game" },
    -- custom: Vortex's own scale, also below the game's 64 % floor
    { type = "range", key = "scale.value", label = "GEN_SCALE_VALUE", desc = "GEN_SCALE_VALUE_DESC", min = 0.4, max = 1.15,
      step = 0.01, percent = true, combat = true, keywords = "ui scale size",
      hidden = function(m) return m:ScaleMode() ~= "custom" end },
    -- the game's own: its UI scale setting (CVar, 64 % to 100 %)
    { type = "range", label = "GEN_UI_SCALE", desc = "GEN_UI_SCALE_DESC", min = 0.64, max = 1, step = 0.01, percent = true, combat = true,
      get = scaleGet, set = scaleSet, keywords = "ui scale size resolution uiscale",
      hidden = function(m) return m:ScaleMode() ~= "game" end },
    { type = "select", label = "GEN_LAYOUT_SET", desc = "GEN_LAYOUT_SET_DESC", values = LAYOUTS, combat = true,
      get = function(m) return m.db.layoutSet end, set = function(m, v) m:ApplyLayoutSet(v) end,
      keywords = "layout set preset role tank healer dps damage classic wide ultrawide low profile arrangement" },
    { type = "toggle", label = "INST_TWO_CHATS", desc = "INST_TWO_CHATS_DESC", combat = true,
      get = function(m) return m.db.chatRight end, set = function(m, v)
          m:SetChatRight(v)
          local due = m.ChatPanels.Apply()
          if ns.EditMode:TrackerOff() then due = ns.EditMode:UseVortexLayout() or due end -- (the bags and the quests make room)
          if due then ns.Widgets:AskReload() end
      end,
      hidden = function(m)
          local _, _, uw, uh = m.ScreenInfo()
          local role = m.db.layoutSet == "dps" or m.db.layoutSet == "tank" or m.db.layoutSet == "heal"
          return not (role and m.HasChatRoom(uw, uh)) and not m.db.chatRight
      end, keywords = "chat window right corner loot trade second panel" },
    { type = "select", label = "GEN_FIT_LAYOUT", desc = "GEN_FIT_LAYOUT_DESC", values = FITS, combat = true,
      get = function(m) return m.db.fitAuto and "auto" or m.db.fit end,
      set = function(m, v)
          ns.DB:Set(m, "fitAuto", v == "auto")
          if v == "auto" then m:FitToScreen() else m:ApplyFit(v) end
      end,
      keywords = "compact layout short screen fit 768 laptop" },
    { type = "header", label = "GEN_GAME_LAYOUT", icon = "editmode", desc = "GEN_GAME_LAYOUT_DESC" },
    { type = "custom", label = "GEN_GAME_LAYOUT_NOW", height = 30, build = screenReadout, keywords = LAYOUT_WORDS,
      get = function() return ns.EditMode:ActiveLayout() end },
    { type = "button", label = "ABOUT_EDIT_MODE", button = "ABOUT_OPEN", icon = "editmode", keywords = LAYOUT_WORDS, combat = true,
      func = function() ns.EditMode:Open() end },
    { type = "button", label = "GEN_GAME_LAYOUT_USE", desc = "GEN_GAME_LAYOUT_USE_DESC", button = "GEN_GAME_LAYOUT_USE",
      icon = "editmode", variant = "primary", combat = true, keywords = LAYOUT_WORDS,
      hidden = function() return ns.EditMode:VortexLayoutActive() end, func = function() switchGameLayout(true) end },
    { type = "button", label = "GEN_GAME_LAYOUT_BACK", desc = "GEN_GAME_LAYOUT_BACK_DESC", button = "GEN_GAME_LAYOUT_BACK",
      icon = "reset", combat = true, keywords = LAYOUT_WORDS,
      hidden = function() return not ns.EditMode:VortexLayoutActive() end, func = function() switchGameLayout(false) end },
    { type = "header", label = "SPECICON_HEADER", icon = "specicon", desc = "SPECICON_HEADER_DESC",
      descWithout = { feature = "arena", desc = "SPECICON_HEADER_DESC_PLAIN" } },
    { type = "select", key = "specIconStyle", label = "SPECICON_STYLE", desc = "SPECICON_STYLE_DESC",
      values = ns.SpecIcon.Values(false), keywords = "spec icon round hex diamond shield glossy" },
    { type = "custom", label = "SPECICON_SAMPLES", height = 64, build = function(row) return ns.SpecIcon.Strip(row) end },
    { type = "tab", label = "TAB_BEHAVIOUR" },
    { type = "header", label = "GEN_ACCESS", icon = "home" },
    { type = "toggle", label = "GEN_MINIMAP_BUTTON", desc = "GEN_MINIMAP_BUTTON_DESC", keywords = "minimap icon launcher button open",
      get = function() return ns.Launcher:IsShown() end, set = function(_, v) ns.Launcher:SetShown(v) end },
    { type = "toggle", label = "GEN_MENU_ROWS", desc = "GEN_MENU_ROWS_DESC", keywords = "escape game menu reload button",
      get = function() return ns.Launcher:MenuShown() end, set = function(_, v) ns.Launcher:SetMenuShown(v) end },
    { type = "header", label = "GEN_SOUND", icon = "sound" },
    { type = "select", key = "theme.soundChannel", label = "GEN_CHANNEL", desc = "GEN_CHANNEL_DESC", values = CHANNELS,
      keywords = "sound channel master sfx volume" },
    { type = "input", key = "mute", label = "GEN_MUTE", desc = "GEN_MUTE_DESC",
      keywords = "mute sound file id silence annoying" },
    { type = "header", label = "ACCESSIBILITY", icon = "access" },
    { type = "toggle", key = "theme.reduceMotion", label = "REDUCE_MOTION", desc = "REDUCE_MOTION_DESC", keywords = "animation" },
    -- clean restore: every game setting Vortex changed goes back to its value from before Vortex
    { type = "header", label = "GEN_RESTORE", icon = "reset", desc = "GEN_RESTORE_DESC" },
    { type = "custom", label = "GEN_RESTORE_COUNT", height = 30, keywords = "uninstall remove restore cvar clean game settings",
      get = function() return ns.L.GEN_RESTORE_COUNT_N:format(ns.Combat.ChangedCVars()) end, build = screenReadout },
    { type = "button", label = "GEN_RESTORE_BUTTON", desc = "GEN_RESTORE_BUTTON_DESC", button = "GEN_RESTORE_BUTTON",
      icon = "reset", variant = "danger", combat = true, keywords = "uninstall remove restore cvar clean game settings",
      func = function()
          local n = ns.Combat.RestoreCVars()
          ns:Print(ns.L.GEN_RESTORE_DONE:format(n))
          if ns.Config.RebuildPage then ns.Config:RebuildPage("General") end
      end },
}
-- the setup tools open Behaviour (Config/Presets.lua)
for i, item in ipairs(generalRows) do
    if item.type == "tab" and item.label == "TAB_BEHAVIOUR" then
        for n, row in ipairs(ns.Config and ns.Config.SetupRows or {}) do table.insert(generalRows, i + n, row) end
        break
    end
end
ns:RegisterOptions("General", generalRows)
