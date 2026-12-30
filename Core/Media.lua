local _, ns = ...

--[[ ns.Media — fonts, textures and icons shipped with Vortex_UI, registered with LibSharedMedia under
    "Vortex …" so other addons can use them, and users can pick third-party media in our options.
    The bundled sets are generated: Core/FontData.lua (tools/media/gen_fonts.py, OFL / UFL fonts subset to
    Latin, Greek and Cyrillic) and Core/TextureData.lua (tools/media/gen_textures.py, original art). ]]
local LSM = LibStub("LibSharedMedia-3.0")
local M = {}
ns.Media = M

local F, T = ns.C.FONTS, ns.C.TEXTURES

-- Roboto and Roboto Condensed (Apache 2.0) predate the generated set and keep their names and keys.
-- label: what a picker calls it. The saved names say "Vortex Condensed" and "Vortex Font"; without their first word a
-- picker listed a "Condensed" and a "Font" (seen in the game), so these are called by family and weight.
local function core(key, name, file, family, weight)
    return { key = key, name = name, file = file, family = family, weight = weight,
        label = weight == "Regular" and family or (family .. " " .. weight) }
end
M.fonts = {
    core("Roboto", "Vortex Roboto", "Roboto-Regular.ttf", "Roboto", "Regular"),
    core("RobotoMedium", "Vortex Roboto Medium", "Roboto-Medium.ttf", "Roboto", "Medium"),
    core("RobotoBold", "Vortex Roboto Bold", "Roboto-Bold.ttf", "Roboto", "Bold"),
    core("Condensed", "Vortex Condensed", "Roboto_Condensed-Regular.ttf", "Roboto Condensed", "Regular"),
    core("CondensedMedium", "Vortex Condensed Medium", "Roboto_Condensed-Medium.ttf", "Roboto Condensed", "Medium"),
    core("CondensedSemiBold", "Vortex Condensed SemiBold", "Roboto_Condensed-SemiBold.ttf", "Roboto Condensed", "SemiBold"),
    core("CondensedBold", "Vortex Condensed Bold", "Roboto_Condensed-Bold.ttf", "Roboto Condensed", "Bold"),
}
for _, m in ipairs(M.fonts) do m.category, m.cyrillic = "core", true end
-- Vortex Font, the face of every text role, and Vortex Classic, which was it up to 2.7. Both are OFL and made by
-- tools/media/vortex_font/build.py (Modified Versions of Inter Tight and Sofia Sans Semi Condensed): Latin, Greek, Cyrillic.
for _, w in ipairs({ { "VortexFont", "Vortex Font", "VortexFont-Regular.ttf", "Regular", true },
    { "VortexFontSemiBold", "Vortex Font SemiBold", "VortexFont-SemiBold.ttf", "SemiBold", true },
    { "VortexFontBold", "Vortex Font Bold", "VortexFont-Bold.ttf", "Bold", true },
    { "VortexClassic", "Vortex Classic", "VortexClassic-Regular.ttf", "Regular" },
    { "VortexClassicSemiBold", "Vortex Classic SemiBold", "VortexClassic-SemiBold.ttf", "SemiBold" },
    { "VortexClassicBold", "Vortex Classic Bold", "VortexClassic-Bold.ttf", "Bold" } }) do
    local f = core(w[1], w[2], w[3], w[5] and "Vortex Font" or "Vortex Classic", w[4])
    f.category, f.cyrillic, f.vortex = "core", true, w[5] or nil
    M.fonts[#M.fonts + 1] = f
end
for _, m in ipairs(ns.FontData) do M.fonts[#M.fonts + 1] = m end

M.bars = ns.TextureData.bars

-- CC0 sounds (Media/Sounds/SOUNDS.md). Keys are saved settings; names are the LibSharedMedia names.
local S = ns.C.MEDIA .. "Sounds\\"
M.sounds = {
    { key = "AlertOnYou", name = "Vortex: Alert (on you)", label = "SOUND_ALERT_ON_YOU", path = S .. "AlertOnYou.ogg" },
    { key = "AlertUnderYou", name = "Vortex: Alert (under you)", label = "SOUND_ALERT_UNDER_YOU", path = S .. "AlertUnderYou.ogg" },
    -- our own (tools/media/gen_sounds.py)
    { key = "VortexCrystal", name = "Vortex: Crystal", label = "SOUND_V_CRYSTAL", path = S .. "Vortex\\Crystal.ogg" },
    { key = "VortexBell", name = "Vortex: Bell", label = "SOUND_V_BELL", path = S .. "Vortex\\Bell.ogg" },
    { key = "VortexReady", name = "Vortex: Ready", label = "SOUND_V_READY", path = S .. "Vortex\\Ready.ogg" },
    { key = "VortexWarning", name = "Vortex: Warning", label = "SOUND_V_WARNING", path = S .. "Vortex\\Warning.ogg" },
    { key = "VortexAlarm", name = "Vortex: Alarm", label = "SOUND_V_ALARM", path = S .. "Vortex\\Alarm.ogg" },
    { key = "VortexPop", name = "Vortex: Pop", label = "SOUND_V_POP", path = S .. "Vortex\\Pop.ogg" },
    { key = "VortexWhoosh", name = "Vortex: Whoosh", label = "SOUND_V_WHOOSH", path = S .. "Vortex\\Whoosh.ogg" },
    { key = "VortexGong", name = "Vortex: Gong", label = "SOUND_V_GONG", path = S .. "Vortex\\Gong.ogg" },
}
-- Countdown voices: M:Voice(key, n) -> the file that says n (1-10).
M.voices = { { key = "Jim", name = "Jim" }, { key = "David", name = "David" } }
function M:Voice(key, n)
    if not (n and n >= 1 and n <= 10) then return nil end
    for _, v in ipairs(self.voices) do
        if v.key == key then return S .. "Countdown\\" .. key .. "\\" .. n .. ".ogg" end
    end
end

M.textures = {
    WHITE = "Interface\\Buttons\\WHITE8X8",
    FADE_V = T .. "FadeV",
    -- action button shapes: alpha masks for the icon and swipe, and the matching outline for the border
    MASK_ROUNDED = T .. "MaskRounded",
    MASK_CIRCLE = T .. "MaskCircle",
    MASK_HEX = T .. "MaskHex",
    RING_ROUNDED = T .. "RingRounded",
    RING_CIRCLE = T .. "RingCircle",
    RING_HEX = T .. "RingHex",
    -- minimap rectangle masks: the percent of the map's height that stays visible
    MINIMAP_RECT50 = T .. "MinimapRect50", MINIMAP_RECT60 = T .. "MinimapRect60", MINIMAP_RECT70 = T .. "MinimapRect70",
    MINIMAP_RECT80 = T .. "MinimapRect80", MINIMAP_RECT90 = T .. "MinimapRect90",
    EDGE = T .. "Edge",              -- <thickness>_<corner>: a tooltip's edge for the game to draw (Vortex_UI_Tooltip/Auras.lua)
    -- a box with shaped corners, sliced: <shape>1 to <shape>30, and drawn whole for the game's icons: 1 to 32 (Core/Corners.lua)
    ROUND = T .. "Round", CUT = T .. "Cut", SCOOP = T .. "Scoop", BLADE = T .. "Blade",
    ICON_ROUND = T .. "Icon", ICON_CUT = T .. "IconCut", ICON_SCOOP = T .. "IconScoop",
    ICON_BLADE = T .. "IconBlade",
    MAP_RING = T .. "MapRing",       -- the round minimap's frame
    SHAPES_ROUND = T .. "Shapes", SHAPES_CUT = T .. "ShapesCut", SHAPES_SCOOP = T .. "ShapesScoop",
    SHAPES_SQUARE = T .. "ShapesSquare",
    -- (corners, corner strokes and discs, one picture per size: tools/media/gen_shapes.py)
    CURSOR = T .. "Cursor",          -- <Thin|Normal|Bold>_<size>: the ring around the cursor (Modules/Quality/Cursor.lua)
    SOFT_GLOW = T .. "SoftGlow", -- a soft pool of light (tools/media/gen_window_art.py)
    -- what glows and flames are made of (tools/media/gen_effects.py)
    FX_DASH = T .. "FxDash", FX_COMET = T .. "FxComet", FX_SWEEP = T .. "FxSweep", FX_RING = T .. "FxRing",
    FX_FLAME = T .. "FxFlame", FX_EMBERS = T .. "FxEmbers", FX_FROST = T .. "FxFrost", FX_ARCS = T .. "FxArcs",
    FX_WISPS = T .. "FxWisps", FX_THORNS = T .. "FxThorns", FX_MIST = T .. "FxMist",
    -- borders around icons (Core/Borders.lua; tools/media/gen_borders.py)
    FRAME_BEVEL = T .. "FrameBevel", FRAME_DOUBLE = T .. "FrameDouble", FRAME_CORNERS = T .. "FrameCorners",
    FRAME_NEON = T .. "FrameNeon", FRAME_STUDS = T .. "FrameStuds", FRAME_ROPE = T .. "FrameRope",
    FRAME_ONYX = T .. "FrameOnyx", FRAME_IRON = T .. "FrameIron", FRAME_STEEL = T .. "FrameSteel",
    FRAME_SILVER = T .. "FrameSilver", FRAME_GOLD = T .. "FrameGold", FRAME_ROYAL = T .. "FrameRoyal",
    FRAME_BRONZE = T .. "FrameBronze", FRAME_BLADES = T .. "FrameBlades", FRAME_CRYSTAL = T .. "FrameCrystal",
    FRAME_STORM = T .. "FrameStorm", FRAME_PHOENIX = T .. "FramePhoenix", FRAME_EMBERS = T .. "FrameEmbers",
    FRAME_FEATHER = T .. "FrameFeather", FRAME_FROST = T .. "FrameFrost", FRAME_FEL = T .. "FrameFel",
    FRAME_VOID = T .. "FrameVoid", FRAME_ARCANE = T .. "FrameArcane", FRAME_BLOOD = T .. "FrameBlood",
    FRAME_GROVE = T .. "FrameGrove", FRAME_HOLY = T .. "FrameHoly", FRAME_SWIPE = T .. "FrameSwipe",
}

-- The settings window's art (tools/media/gen_window_art.py): graphite surfaces, and white
-- accent pieces the window tints with the theme's accent.
local WIN = ns.C.MEDIA .. "Window\\"
M.window = {
    SURFACE = WIN .. "Surface.png", SURFACE_PHOENIX = WIN .. "SurfacePhoenix.png",
    RAIL = WIN .. "Rail.png", HEADER_GLOW = WIN .. "HeaderGlow.png",
    CORNER = WIN .. "Corner.png",
}

-- Keys saved by earlier builds, kept working.
local ALIASES = { Inter = "InterBold", Cinzel = "CinzelBold", VortexFontRegular = "VortexFont" }

local byKey, halos = {}, {}
for _, m in ipairs(M.fonts) do m.path = F .. m.file; byKey[m.key] = m end
for _, m in ipairs(M.bars) do m.path = T .. m.file; byKey[m.key] = m end
for _, h in ipairs(ns.TextureData.halos) do halos[h.key] = T .. h.file end
for alias, key in pairs(ALIASES) do byKey[alias] = byKey[key] end

-- Locales whose glyphs our bundled Latin/Greek/Cyrillic fonts don't cover use the game font.
local CJK = { koKR = true, zhCN = true, zhTW = true }
M.needsFallbackFont = CJK[GetLocale()] == true
-- On Russian clients a font without Cyrillic would draw boxes: it is hidden from the pickers and replaced.
M.needsCyrillic = GetLocale() == "ruRU"

for _, m in ipairs(M.sounds) do byKey[m.key] = m end

function M:Get(key) return byKey[key] end

-- Plays one of our sounds or any LibSharedMedia sound on the chosen channel; "" or unknown keys stay silent.
function M:Sound(key)
    local m = byKey[key]
    if m and m.path and m.path:find("%.ogg$") then return m.path end
    return key and key ~= "" and LSM:Fetch("sound", key, true) or nil
end

function M:PlaySound(key, channel)
    local words = self:PhraseOf(key) -- (Core/Speech.lua)
    if words then return self:Say(words) end
    local path = self:Sound(key)
    if path then PlaySoundFile(path, channel or ns.Theme.settings.soundChannel or "Master") end
end

--[[ Expressway by reference. Its licence forbids redistribution, so Vortex never ships or
    copies it: when another installed addon already provides it (LibSharedMedia "Expressway", or EllesmereUI's / ElvUI's
    media folder), the Vortex Font keys draw with that file instead. M.external = { regular, bold, source } or nil.
    Only when the player asks for it: General > Text "Use Expressway when installed" (theme.expressway). ]]
local function prefers() return ns.Theme and ns.Theme.settings and ns.Theme.settings.expressway == true end
local EXTERNAL = {
    { addon = "EllesmereUI", regular = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway.TTF",
      bold = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway Bold.ttf" },
    { addon = "ElvUI", regular = "Interface\\AddOns\\ElvUI\\Game\\Shared\\Media\\Fonts\\Expressway.ttf" },
    { addon = "ElvUI", regular = "Interface\\AddOns\\ElvUI\\Media\\Fonts\\Expressway.ttf" },
}
local probe
-- true when the client can draw text with the font file at path (a missing file fails SetFont)
local function loads(path)
    if type(path) ~= "string" or path == "" then return false end
    probe = probe or UIParent:CreateFontString(nil, "BACKGROUND")
    M._probe = probe
    local ok, set = pcall(probe.SetFont, probe, path, 12, "")
    if not ok or set == false then return false end
    local got = probe:GetFont()
    return got ~= nil and got:lower() == path:lower()
end
M.FontLoads = loads
local function installed(name)
    local info = C_AddOns and C_AddOns.GetAddOnInfo and select(1, C_AddOns.GetAddOnInfo(name))
    return info ~= nil
end
-- Finds Expressway; returns true when the result changed (callers re-skin).
function M:ResolveExternal()
    local found
    local reg = LSM:Fetch("font", "Expressway", true)
    if reg and loads(reg) then
        local bold = LSM:Fetch("font", "Expressway Bold", true)
        found = { regular = reg, bold = (bold and loads(bold)) and bold or reg, source = "LibSharedMedia" }
    else
        for _, c in ipairs(EXTERNAL) do
            if installed(c.addon) and loads(c.regular) then
                found = { regular = c.regular, bold = (c.bold and loads(c.bold)) and c.bold or c.regular, source = c.addon }
                break
            end
        end
    end
    local old = self.external
    self.external = found
    return (old and old.regular) ~= (found and found.regular)
end
-- What the Vortex Font keys draw with now: "expressway", source | "vortex" | "game".
function M:DefaultFontSource()
    if self.needsFallbackFont then return "game" end
    if prefers() and self.external then return "expressway", self.external.source end
    return "vortex"
end

local BOLD = { Bold = true, SemiBold = true, ExtraBold = true, Black = true }
-- key may be one of ours or any LibSharedMedia name. latinOnly: the text is always Latin (the "VORTEX" brand).
function M:Font(key, latinOnly)
    if self.needsFallbackFont then return STANDARD_TEXT_FONT end
    local m = byKey[key]
    if m then
        if self.needsCyrillic and not m.cyrillic and not latinOnly then
            return (BOLD[m.weight] and byKey.PTSansNarrowBold or byKey.PTSansNarrowRegular).path
        end
        if m.vortex and self.external and prefers() then
            return BOLD[m.weight] and self.external.bold or self.external.regular
        end
        return m.path
    end
    return LSM:Fetch("font", key, true) or STANDARD_TEXT_FONT
end

-- The face for the Cyrillic letters of a text in this one: itself, a Vortex face that has them, or nil (a face of another addon,
-- which nobody knows: the game's own).
local byPath
local function plainPath(path) return (path:lower():gsub("/", "\\")) end -- (the client may hand a path back in other letters)
function M:Cyrillic(path)
    if not byPath then
        byPath = {}
        for _, m in ipairs(self.fonts) do byPath[plainPath(m.path)] = m end
    end
    local m = byPath[plainPath(path)]
    if not m then return nil end
    return m.cyrillic and path or (BOLD[m.weight] and byKey.PTSansNarrowBold or byKey.PTSansNarrowRegular).path
end

function M:Bar(key)
    local m = byKey[key]
    if m then return m.path end
    return LSM:Fetch("statusbar", key, true) or self.textures.WHITE
end

-- The sheet of a shadow or glow (Core/Skin.lua, halos): "Soft", "Tight" or "Wide".
function M:Halo(kind) return halos[kind] or halos.Soft end

-- The addon a shared file comes from, read from its path ("Interface\\AddOns\\ElvUI\\…" gives "ElvUI"); the
-- game's own files say "Blizzard". The pickers show it beside the name, and search finds it.
local function sourceOf(path)
    if type(path) ~= "string" then return nil end
    local addon = path:gsub("/", "\\"):match("^[Ii]nterface\\[Aa][Dd][Dd][Oo][Nn][Ss]\\([^\\]+)\\")
    if addon then return addon end
    if path:find("^[Ii]nterface\\") or type(tonumber(path)) == "number" then return "Blizzard" end
    return nil
end
M.SourceOf = sourceOf

--[[ Lists for the font and texture pickers: our media first, then everything other addons registered.
    Items carry what the picker needs to draw a live sample: font = path, texture = path, say = words, group = heading.
    files: only sounds that are files, for what the game plays by itself. ]]
function M:List(kind, files)
    local out, seen = {}, {}
    if kind == "sound" then
        out[1] = { value = "", label = ns.L.MEDIA_SOUND_NONE, group = "Vortex" } -- "" = silent (the default)
        for _, m in ipairs(self.sounds) do
            out[#out + 1] = { value = m.key, label = ns.L[m.label], sound = m.path, group = "Vortex" }
            seen[m.name] = true
        end
        if not files then self:Phrases(out) end
        for _, name in ipairs(LSM:List("sound")) do
            if not seen[name] and name ~= "None" then
                local path = LSM:Fetch("sound", name, true)
                out[#out + 1] = { value = name, label = name, sound = path, group = "LibSharedMedia", source = sourceOf(path) }
            end
        end
        return out
    end
    if kind == "font" then
        for _, m in ipairs(self.fonts) do
            if not (self.needsCyrillic and not m.cyrillic) then
                out[#out + 1] = { value = m.key, label = m.label or m.name:gsub("^Vortex ", ""), font = m.path, group = m.family,
                    category = m.category }
            end
            seen[m.name] = true
        end
    else
        for _, m in ipairs(self.bars) do
            out[#out + 1] = { value = m.key, label = m.name:gsub("^Vortex ", ""), texture = m.path, group = "Vortex", style = m.style }
            seen[m.name] = true
        end
    end
    local lsmKind = kind == "font" and "font" or "statusbar"
    for _, name in ipairs(LSM:List(lsmKind)) do
        if not seen[name] then
            local path = LSM:Fetch(lsmKind, name, true)
            out[#out + 1] = { value = name, label = name, font = kind == "font" and path or nil,
                texture = kind ~= "font" and path or nil, group = "LibSharedMedia", source = sourceOf(path) }
        end
    end
    return out
end

local WESTERN, RUSSIAN = LSM.LOCALE_BIT_western, LSM.LOCALE_BIT_ruRU
for _, m in ipairs(M.fonts) do LSM:Register("font", m.name, m.path, m.cyrillic and WESTERN + RUSSIAN or WESTERN) end
for _, m in ipairs(M.bars) do LSM:Register("statusbar", m.name, m.path) end
for _, b in ipairs(ns.TextureData.borders) do LSM:Register("border", b.name, T .. b.file) end
LSM:Register("background", "Vortex Base", M.textures.WHITE)
for _, m in ipairs(M.sounds) do LSM:Register("sound", m.name, m.path) end

-- Expressway can be registered or loaded after Vortex: resolve at login and whenever a font is registered.
local function reresolve()
    if M:ResolveExternal() and ns.Theme and ns.Theme.Apply then ns.Theme:Apply() end
end
ns.Events:On("PLAYER_LOGIN", M, reresolve)
LSM.RegisterCallback(M, "LibSharedMedia_Registered", function(_, mediatype, key)
    if mediatype == "font" and (key == "Expressway" or key == "Expressway Bold") then reresolve() end
end)
