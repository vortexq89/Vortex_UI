local _, ns = ...

--[[ General: the theme and typography shared by the config window and every skinned frame.
    Locked (always on). Its db.theme table *is* ns.Theme.settings.
    With it, the account-wide extras of Appearance & General: Blizzard's own fonts (font objects, never the
    STANDARD_TEXT_FONT global, which secure code reads) and the sound mute list. The floating damage font is
    the Combat Text page's, the chat font the Chat page's. Power and dispel colours can be overridden. ]]
-- false = the game's colour for that class
local CLASS_DEFAULTS = {}
for _, cf in ipairs(ns.Theme.CLASSES) do CLASS_DEFAULTS[cf] = false end
-- false = the game's colour for that power type / dispel type
local POWER_DEFAULTS, DISPEL_DEFAULTS = {}, {}
for _, p in ipairs(ns.Theme.POWERS) do POWER_DEFAULTS[p] = false end
-- Blizzard's mana is pure blue (0, 0, 1), the harshest bar on screen; Vortex's default is a softer azure
-- (any power colour can still be picked, and Reset comes back here)
POWER_DEFAULTS.MANA = { r = 0.16, g = 0.50, b = 0.98 }
for _, d in ipairs(ns.Theme.DISPELS) do DISPEL_DEFAULTS[d] = false end

local M = ns:NewModule("General", {
    label = "GENERAL", desc = "GENERAL_DESC", category = "system", order = 1, icon = "general", locked = true,
    defaults = {
        theme = {
            preset = "vortex", custom = { r = 1, g = 0.490, b = 0.039 }, fontScale = 1,
            uiFont = "", unitFont = "", expressway = false, barTexture = "Light", reduceMotion = false, emblemFX = true, windowArt = true,
            -- the style library defaults every module border set to "Follow Appearance" uses (Core/Style.lua)
            corners = 4, cornerShape = "theme", softColors = true, liveEdge = true, -- the look of every bar and frame
            borderStyle = "vortex", borderSize = 1, borderColor = false, shadowAlpha = 0.75,
            outline = "NONE", soundChannel = "Master", classColors = CLASS_DEFAULTS,
            powerColors = POWER_DEFAULTS, dispelColors = DISPEL_DEFAULTS,
            vision = "none", contrast = false,
            icons = "color", effects = "subtle",
            moments = { cast = true, stop = true, ready = true, point = true, target = true, fight = true },
            flame = { bars = true, minimap = true, cast = true, units = true, group = true, chat = true, meter = true, menu = true,
                window = true, color = "theme", look = "theme",
                own = { bars = "", minimap = "", cast = "", units = "", group = "", chat = "", meter = "", menu = "", window = "" } },
        },
        -- (6 Dec: re-fonting ~50 Blizzard font objects changed every menu and cut text: off by default)
        blizzardFonts = false, mute = "",
        specIconStyle = "zoomed", -- the shared spec icon look (UI/SpecIcon.lua); sites may override it
        -- Vortex's UI scale (UIParent), below the game's 64 % floor too. Off: the game's own setting rules.
        -- fit: which size "auto" works out (M.ScaleFor)
        scale = { enabled = false, auto = true, value = 0.71, fit = "pixel" },
        -- layout fit (Layouts.lua): "standard" or "compact" (for screens under M.SHORT UI units tall)
        fit = "standard",
        fitAuto = false, -- the fit and the layout set follow the screen and the scale by themselves (the setup turns it on)
        layoutSet = "classic", -- the layout of the whole screen (Layouts.lua)
        layoutWidth = 0, layoutHeight = 0, -- the screen it was worked out for (taken off again with the same numbers)
        chatRight = false, -- a second chat panel in the bottom right corner (ChatPanels.lua; the setup turns it on)
        layoutChat = false, -- whether the layout that stands was worked out with it
    },
})

-- Blizzard font objects re-faced by "Replace Blizzard fonts" (size and flags kept). Chat is not here.
M.FONT_OBJECTS = {
    "GameFontNormal", "GameFontHighlight", "GameFontDisable", "GameFontNormalSmall", "GameFontHighlightSmall",
    "GameFontDisableSmall", "GameFontNormalLarge", "GameFontHighlightLarge", "GameFontNormalMed3",
    "GameFontHighlightMedium", "GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall",
    "SystemFont_Shadow_Small", "SystemFont_Shadow_Med1", "SystemFont_Shadow_Med2", "SystemFont_Shadow_Large",
    "SystemFont_Med1", "SystemFont_Med2", "SystemFont_Small", "QuestFont", "NumberFontNormal",
    -- the faces the skinned windows use (Collections, Achievements, Group Finder, Character, Game Menu)
    "GameFontNormalLeft", "GameFontHighlightLeft", "GameFontHighlightSmallLeft", "GameFontNormalSmall2",
    "GameFontHighlightSmall2", "GameFontNormalHuge", "GameFontNormalMed1", "GameFontNormalMed2", "GameFontHighlightMed2",
    "GameFontNormalLarge2", "GameFontDisableLarge", "SystemFont_Large", "SystemFont_Huge1", "SystemFont_Shadow_Med3",
    "QuestFont_Large", "QuestFont_Huge", "Game12Font", "Game13Font", "Game15Font", "Game18Font", "Game20Font",
}

local originals = {}

local function faceFonts(on)
    local path = on and ns.Theme:Font("body")
    for _, name in ipairs(M.FONT_OBJECTS) do
        local obj = _G[name]
        if type(obj) == "table" and obj.GetFont then
            local p, size, flags = obj:GetFont()
            if not originals[name] and p then originals[name] = p end
            if not size or size <= 0 then size = nil end -- (it has no font of its own yet)
            if on and size then ns.Skin.SetFont(obj, path, size, flags or "")
            elseif originals[name] and size then obj:SetFont(originals[name], size, flags or "") end
        end
    end
    -- world names are drawn by the client from this global (read by C only, at login: "needs relog")
    if on and ns.Theme.settings.unitFont ~= "" then UNIT_NAME_FONT = ns.Media:Font(ns.Theme.settings.unitFont) end -- luacheck: ignore 121
end

-- "123, 456 789": sound file IDs from the mute list.
function M.ParseMute(text)
    local out, seen = {}, {}
    for id in tostring(text or ""):gmatch("%d+") do
        local n = tonumber(id)
        if n and n > 0 and not seen[n] then seen[n] = true; out[#out + 1] = n end
    end
    return out
end

local muted = {}
local function applyMute(list)
    local want = {}
    for _, id in ipairs(list) do want[id] = true end
    for id in pairs(muted) do
        if not want[id] then UnmuteSoundFile(id); muted[id] = nil end
    end
    for id in pairs(want) do
        if not muted[id] then MuteSoundFile(id); muted[id] = true end
    end
end

---------------------------------------------------------------- UI scale
M.SCALE_MIN, M.SCALE_MAX = 0.4, 1.15
local gameScale -- UIParent's scale before Vortex first changed it (restored when the setting is turned off)

--[[ The size that suits this screen (docs/SETUP_PLAN.md has the measurements).
    pixel: 768 / physical height, one UI unit per screen pixel.
    auto:  the same, but on a screen of many pixels not so small that text is hard to read.
    small: the smallest that is still readable, for the most room.
    The last two never leave Vortex's layout less than the room it needs. ]]
M.ROOM_W, M.ROOM_H = 1365, 768 -- UI units; every layout set was measured free of overlaps from here up
local FLOOR = { auto = 0.64, small = 0.53 }
function M.LargestScale()
    local w, h = GetPhysicalScreenSize()
    w, h = tonumber(w), tonumber(h)
    if not (w and h) or w <= 0 or h <= 0 then return nil end
    return math.min(768 / M.ROOM_H, w / h * 768 / M.ROOM_W)
end
function M.ScaleFor(kind)
    local _, h = GetPhysicalScreenSize()
    h = tonumber(h)
    if not h or h <= 0 then return nil end
    local pixel = 768 / h
    if not FLOOR[kind] then return pixel end
    return math.min(M.LargestScale(), math.max(FLOOR[kind], pixel))
end

function M.GameScale() return gameScale or UIParent:GetScale() end

-- The scale Vortex wants, or nil when the game's own setting applies.
function M:WantedScale()
    local s = self.db.scale
    if not (s and s.enabled) then return nil end
    local v = s.auto and M.ScaleFor(s.fit) or tonumber(s.value)
    if not v then return nil end
    return math.max(M.SCALE_MIN, math.min(M.SCALE_MAX, v))
end

-- UIParent is the parent of protected frames: scaled out of combat only (deferred until combat ends).
local function applyScale()
    local v = M:WantedScale()
    if v then
        gameScale = gameScale or UIParent:GetScale()
        if math.abs(UIParent:GetScale() - v) > 0.0005 then UIParent:SetScale(v) end
    elseif gameScale then
        UIParent:SetScale(gameScale)
        gameScale = nil
    end
    M:FitToScreen()
end
function M:ApplyScale() ns.Combat:Run("general.scale", applyScale) end

-- The UI scale as one choice: "game" (the game's own setting), "auto", "small" or "pixel" (M.ScaleFor), or "custom".
function M:ScaleMode()
    local s = self.db.scale
    if not s.enabled then return "game" end
    return s.auto and s.fit or "custom"
end
function M:SetScaleMode(mode)
    ns.Theme:Hold() -- (three settings, one repaint)
    if mode ~= "game" and mode ~= "custom" then ns.DB:Set(self, "scale.fit", mode) end
    if mode ~= "game" then ns.DB:Set(self, "scale.auto", mode ~= "custom") end
    ns.DB:Set(self, "scale.enabled", mode ~= "game")
    ns.Theme:Release()
end

function M:OnInitialize()
    ns.Theme:Apply(self.db.theme)
    if self.db.blizzardFonts then faceFonts(true) end
    applyMute(M.ParseMute(self.db.mute))
    -- a module enabled after the layout was chosen takes its part of it
    ns.Events:On("VUI_MODULE_STATE", self, function(_, _, key, state)
        if state == "enabled" and key ~= self.key then self:HoldLayout(key) end
    end)
    -- the client resets UIParent's scale on these; Vortex's setting is put back each time
    for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
        ns.Events:On(ev, self, function() if self.db.scale.enabled or self.db.fitAuto then self:ApplyScale() end end)
    end
end

function M:OnSettingChanged(path)
    if path == "specIconStyle" then return ns.Events:Fire("VUI_SPECICON_STYLE") end
    if path == "theme.soundChannel" or path == "theme.reduceMotion" then return end -- (asked when a sound plays or something moves)
    if path == "fit" or path == "fitAuto" or path:find("^layout") or path == "chatRight" then
        return
    end -- (notes about what was laid out already)
    self:Refresh()
end

function M:Refresh()
    self:ApplyScale()
    ns.Theme:Apply(self.db.theme)
    if self.db.blizzardFonts or next(originals) then faceFonts(self.db.blizzardFonts) end
    applyMute(M.ParseMute(self.db.mute))
end
