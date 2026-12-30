local _, ns = ...
local L, Skin, Media, Style = ns.L, ns.Skin, ns.Media, ns.Style

--[[ Minimap: shape (round, square or a rectangle band), a Vortex border from the style library, themed zone,
    clock and coordinate texts, Blizzard's minimap buttons shown or tucked away, mouse wheel zoom with an
    automatic zoom-out, ping names and world map coordinates.
    Size, position and scale stay with Blizzard Edit Mode (the page shows the Edit Mode size and opens it):
    MinimapCluster is an Edit Mode system and is never moved, scaled or reparented. Blizzard's own buttons are
    "tucked" by reparenting them to a hidden frame and given back the same way; nothing protected is touched.
    The button bin (other addons' minimap buttons behind one button) is Bin.lua. ]]
local M = ns:NewModule("Minimap", {
    label = "MINIMAP", desc = "MINIMAP_DESC", category = "interface", order = 80, reloadOnToggle = true,
    defaults = {
        shape = "SQUARE", rectHeight = 80, -- (the owner, 28 Dec: a square in the theme's colour is the look Vortex starts with)
        border = Style.Border({ style = "ember", size = 2 }),
        header = true, -- (Header.lua: the bar, the small buttons and the ring in Vortex's look)
        wheelZoom = true, autoZoom = 0, zoomButtons = true,
        zoneText = true, zone = Style.Text(12, { outline = "OUTLINE" }), zonePvP = true,
        clock = true, clockText = Style.Text(11, { outline = "OUTLINE" }),
        coords = true, coordDecimals = 1,
        coordsText = Style.Text(11, { outline = "OUTLINE", anchor = "BOTTOM", y = 8 }),
        calendar = true, tracking = true, mail = true, craftingOrder = true, difficulty = true, expansion = true,
        compartment = true,
        bin = true, binColumns = 4, binSize = 28, binIgnore = "", binMouseover = false, binMode = "vortex",
        binLook = true, binCorner = "TOPRIGHT",
        pingNames = true, worldMapCoords = true, worldMapScale = 1, worldMapAlpha = 1, zoneLevels = true,
        mapReveal = true, revealTint = false, revealAlpha = 0.85, -- (untinted: the map keeps its own colours)
        -- Extras.lua: info line, difficulty text, vault button, clicks, fade, mouse-over texts
        info = false, infoLatency = "world", infoInterval = 2,
        infoText = Style.Text(10, { outline = "OUTLINE", anchor = "TOP" }),
        difficultyText = false, difficultyFont = Style.Text(12, { outline = "OUTLINE", anchor = "TOPLEFT", x = 2, y = -4 }),
        vaultButton = false, clockTip = true, rightTracking = true, middleCalendar = true,
        fadeCombat = false, fadeMounted = false, fadeAlpha = 0.3, zoneMouseover = false, coordsMouseover = false,
    },
})

M.SHAPES = { ROUND = true, SQUARE = true, RECTANGLE = true }
M.RECTS = { 50, 60, 70, 80, 90 }
local RECT_MASK = {
    [50] = Media.textures.MINIMAP_RECT50, [60] = Media.textures.MINIMAP_RECT60, [70] = Media.textures.MINIMAP_RECT70,
    [80] = Media.textures.MINIMAP_RECT80, [90] = Media.textures.MINIMAP_RECT90,
}

---------------------------------------------------------------- pure helpers (shared with the preview and tests)
-- The rectangle height the page offers nearest to `pct` (saved values from other builds snap to a mask we ship).
function M.SnapRect(pct)
    local best, dist = 80, math.huge
    for _, v in ipairs(M.RECTS) do
        local d = math.abs(v - (tonumber(pct) or 80))
        if d < dist then best, dist = v, d end
    end
    return best
end

-- Vertical inset (each side) of the visible band for a map `height` tall.
function M.BandInset(shape, pct, height)
    if shape ~= "RECTANGLE" then return 0 end
    return math.floor((height or 0) * (100 - M.SnapRect(pct)) / 200 + 0.5)
end

function M.MaskFor(shape, pct)
    if shape == "RECTANGLE" then return RECT_MASK[M.SnapRect(pct)] end
    if shape == "SQUARE" then return Media.textures.WHITE end
end

local COORD_FORMAT = { [0] = "%d  %d", [1] = "%.1f  %.1f", [2] = "%.2f  %.2f" }
-- x, y are 0..1 map fractions; decimals 0..2.
function M.FormatCoords(x, y, decimals)
    local d = math.max(0, math.min(2, math.floor(tonumber(decimals) or 1)))
    if d == 0 then return COORD_FORMAT[0]:format(math.floor(x * 100 + 0.5), math.floor(y * 100 + 0.5)) end
    return COORD_FORMAT[d]:format(x * 100, y * 100)
end

-- "Alpha, beta ,Gamma" -> { alpha = true, beta = true, gamma = true }
function M.ParseIgnore(text)
    local out = {}
    for word in tostring(text or ""):gmatch("[^,;]+") do
        word = word:gsub("^%s+", ""):gsub("%s+$", ""):lower()
        if word ~= "" then out[word] = true end
    end
    return out
end

function M:Shape() return M.SHAPES[self.db.shape] and self.db.shape or "SQUARE" end

---------------------------------------------------------------- Blizzard's minimap buttons
-- Each element: a resolver (frames differ between Midnight and WoW Forever, and some load on demand).
local function cluster(key) return MinimapCluster and MinimapCluster[key] end
local function indicator(key) local f = cluster("IndicatorFrame"); return f and f[key] end
M.ELEMENTS = {
    { key = "calendar", get = function() return GameTimeFrame end },
    { key = "tracking", get = function() return cluster("Tracking") end },
    { key = "mail", get = function() return indicator("MailFrame") end },
    { key = "craftingOrder", get = function() return indicator("CraftingOrderFrame") end },
    { key = "difficulty", get = function() return cluster("InstanceDifficulty") end },
    { key = "expansion", get = function() return ExpansionLandingPageMinimapButton end },
    { key = "compartment", get = function() return AddonCompartmentFrame end },
    { key = "zoomButtons", get = function() return Minimap.ZoomIn end },
    { key = "zoomButtons", get = function() return Minimap.ZoomOut end },
    { key = "clock", get = function() return TimeManagerClockButton end },
    { key = "zoneText", get = function() return cluster("ZoneTextButton") end },
}
local tucked = {} -- [frame] = original parent
local tuckParent

local function tuck(frame, show)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    if show then
        local parent = tucked[frame]
        if parent then
            tucked[frame] = nil
            frame:SetParent(parent)
        end
    elseif not tucked[frame] then
        tuckParent = tuckParent or CreateFrame("Frame")
        tuckParent:Hide()
        tucked[frame] = frame:GetParent()
        frame:SetParent(tuckParent)
    end
end

function M:IsTucked(frame) return tucked[frame] ~= nil end

function M:ApplyElements()
    local on = self:IsEnabled()
    for _, e in ipairs(M.ELEMENTS) do
        local frame = e.get()
        -- the difficulty text (Extras.lua) stands in for Blizzard's badge
        local keep = self.db[e.key] ~= false and not (e.key == "difficulty" and self.db.difficultyText)
        if frame then tuck(frame, not on or keep) end
    end
    local ind = cluster("IndicatorFrame")
    if ind and ind.Layout then ind:Layout() end
end

---------------------------------------------------------------- shape and border
local holder -- the visible area: the whole map, or the rectangle band; carries the border and our texts

local function band()
    if not holder then
        holder = CreateFrame("Frame", nil, Minimap)
        holder:SetFrameLevel(Minimap:GetFrameLevel() + 2)
    end
    local inset = M.BandInset(M:Shape(), M.db.rectHeight, Minimap:GetHeight())
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 0, -inset)
    holder:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 0, inset)
    -- the hidden strips of a rectangle neither ping nor show tooltips
    Minimap:SetHitRectInsets(0, 0, inset, inset)
    return holder
end
M.Band = band
M.Holder = function() return holder end

-- The ring around a round map: Vortex's own dark line and soft shade, unless the ember ring art or "None" is picked.
local function paintRing(h, on)
    local t = h.ring
    if not on then if t then t:Hide() end return end
    if not t then
        t = h:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.Media.textures.MAP_RING)
        h.ring = t
    end
    local out = (Minimap:GetWidth() or 140) * (256 / 224 - 1) / 2 -- the art's map is 224 of its 256 pixels wide
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", -out, out)
    t:SetPoint("BOTTOMRIGHT", out, -out)
    t:Show()
end

local function styleBorder()
    local h = band()
    paintRing(h, M:Shape() == "ROUND" and Skin:ResolveBorder(M.db.border) ~= "none")
    if M:Shape() == "ROUND" then
        Skin:BorderSpec(h, { style = "none", shadow = "none" })
        ns.Flame:Detach(h) -- (flames stand on straight edges)
    else
        Skin:BorderSpec(h, M.db.border, "border.black")
        ns.Flame:Attach(h, "minimap")
    end
end

local function hybridMask()
    local mask = M.MaskFor(M:Shape(), M.db.rectHeight)
    if mask and HybridMinimap and HybridMinimap.CircleMask then HybridMinimap.CircleMask:SetTexture(mask) end
end

-- A round mask, put back when the shape is switched to Round without a reload (the one Blizzard's HybridMinimap uses).
M.ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local masked -- Vortex changed the mask this session (round with no change leaves Blizzard's own mask alone)
local function applyShape(self)
    local shape = self:Shape()
    local mask = M.MaskFor(shape, self.db.rectHeight)
    if mask then Minimap:SetMaskTexture(mask); masked = true
    elseif masked then Minimap:SetMaskTexture(M.ROUND_MASK) end
    -- Community convention read by LibDBIcon and other minimap-button addons to lay buttons out
    -- along the edge. The one global Vortex defines besides its SavedVariables; it follows the live shape.
    function GetMinimapShape() return M:Shape() == "ROUND" and "ROUND" or "SQUARE" end
    if HybridMinimap then hybridMask() end
    if HybridMinimap and HybridMinimap.CircleMask and not mask and masked then HybridMinimap.CircleMask:SetTexture(M.ROUND_MASK) end
    if MinimapCompassTexture then
        if mask or M.OwnRing() then Skin:HideRegion(MinimapCompassTexture) else MinimapCompassTexture:SetAlpha(1) end
    end
    Skin:Register(band(), styleBorder)
end

---------------------------------------------------------------- texts
local coords, ticker

M.CoordsText = function() return coords end

local function updateCoords()
    local x, y = ns.Util.PlayerMapXY()
    coords:SetText(x and M.FormatCoords(x, y, M.db.coordDecimals) or "")
end

local function setupCoords(self)
    if not coords then coords = band():CreateFontString(nil, "OVERLAY", "GameFontHighlight") end
    Skin:TextSpec(coords, self.db.coordsText, "number", "text.primary")
    Skin:Place(coords, band(), self.db.coordsText)
    if ticker then ticker:Cancel(); ticker = nil end
    coords:SetShown(self.db.coords)
    -- Blizzard's own coordinates (Edit Mode "Show coordinates") would sit right under ours
    local blizz = MinimapCluster and MinimapCluster.MinimapContainer and MinimapCluster.MinimapContainer.PlayerCoords
    if blizz then blizz:SetAlpha(self.db.coords and 0 or 1) end
    -- Polls only while the minimap is on screen (the position has no event).
    if self.db.coords and Minimap:IsVisible() then
        updateCoords()
        ticker = ns.Ticker(0.25, updateCoords)
    end
end

-- Zone text: Blizzard colours it by PvP status in Minimap_Update; without "PvP colours" ours wins.
local function styleZone()
    if not (M:IsEnabled() and MinimapZoneText) then return end
    local spec = M.db.zone
    Skin:TextSpec(MinimapZoneText, spec, "heading", (not M.db.zonePvP) and "accent.primary" or nil)
end

local function styleClock()
    if not (M:IsEnabled() and TimeManagerClockTicker) then return end
    Skin:TextSpec(TimeManagerClockTicker, M.db.clockText, "number", "text.primary")
    if TimeManagerClockButton then tuck(TimeManagerClockButton, M.db.clock) end
end

---------------------------------------------------------------- zoom
local zoomTimer
local function scheduleZoomOut()
    if zoomTimer then zoomTimer:Cancel(); zoomTimer = nil end
    local delay = M.db.autoZoom or 0
    if not M:IsEnabled() or delay <= 0 or Minimap:GetZoom() == 0 then return end
    zoomTimer = C_Timer.NewTimer(delay, function()
        zoomTimer = nil
        if Minimap:GetZoom() > 0 then
            Minimap:SetZoom(0)
            if Minimap.ZoomIn then Minimap.ZoomIn:Enable() end
            if Minimap.ZoomOut then Minimap.ZoomOut:Disable() end
        end
    end)
end

---------------------------------------------------------------- ping names
local pingText, pingTimer
local function onPing(_, unit)
    if not (M:IsEnabled() and M.db.pingNames) then return end
    local isSecret = ns.Secret.IsSecret -- in a restricted fight the unit and its name are secret; the text takes them as they are
    if not isSecret(unit) and not unit then return end
    local name = UnitName(unit)
    if not isSecret(name) and not name then return end
    if not pingText then pingText = band():CreateFontString(nil, "OVERLAY", "GameFontHighlight") end
    Skin:Text(pingText, "small", "accent.secondary", 11, "OUTLINE")
    pingText:ClearAllPoints()
    pingText:SetPoint("TOP", band(), "TOP", 0, -6)
    local _, classFile = UnitClass(unit)
    if not isSecret(classFile) and classFile then pingText:SetTextColor(ns.Util.ClassColor(classFile)) end
    M.pingText = pingText
    pingText:SetText(name)
    pingText:Show()
    if pingTimer then pingTimer:Cancel() end
    pingTimer = C_Timer.NewTimer(3, function() pingTimer = nil; pingText:Hide() end)
end

---------------------------------------------------------------- world map coordinates
local mapCoords
local function updateMapCoords()
    local map = WorldMapFrame
    if not (mapCoords and map and map:IsShown()) then return end
    local text = ""
    local mapID = map.GetMapID and map:GetMapID()
    local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    local d = M.db.coordDecimals
    if pos then
        local x, y = pos:GetXY()
        if not ns.Secret.IsSecret(x) and x and y and not (x == 0 and y == 0) then
            text = L.MINIMAP_MAP_PLAYER:format(M.FormatCoords(x, y, d))
        end
    end
    if map.ScrollContainer and map.ScrollContainer:IsMouseOver() and map.GetNormalizedCursorPosition then
        local cx, cy = map:GetNormalizedCursorPosition()
        if cx and cy and cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1 then
            text = text .. "     " .. L.MINIMAP_MAP_CURSOR:format(M.FormatCoords(cx, cy, d))
        end
    end
    mapCoords.text:SetText(text)
end

local function setupMapCoords()
    local map = WorldMapFrame
    if not (map and map.ScrollContainer) then return end
    if not mapCoords then
        mapCoords = CreateFrame("Frame", nil, map.ScrollContainer)
        mapCoords:SetSize(320, 18)
        mapCoords:SetPoint("BOTTOM", map.ScrollContainer, "BOTTOM", 0, 6)
        mapCoords:SetFrameLevel(map.ScrollContainer:GetFrameLevel() + 20)
        mapCoords.text = mapCoords:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        mapCoords.text:SetPoint("CENTER")
        local elapsed = 0
        ns.OnUpdate(mapCoords, function(_, dt)
            elapsed = elapsed + dt
            if elapsed > 0.1 then elapsed = 0; updateMapCoords() end
        end)
    end
    Skin:Text(mapCoords.text, "number", "text.primary", 12, "OUTLINE")
    mapCoords:SetShown(M:IsEnabled() and M.db.worldMapCoords and ns:Supports("worldMapCoords"))
end

---------------------------------------------------------------- world map scale (windowed map only)
-- The windowed world map takes this scale; the maximized (full screen) map stays the game's. Out of combat.
local mapScaled = false
local function applyMapScale()
    local map = WorldMapFrame
    if not (map and map.SetScale) then return end
    local want = (M:IsEnabled() and ns:Supports("worldMapCoords")) and (tonumber(M.db.worldMapScale) or 1) or 1
    if map.IsMaximized and map:IsMaximized() then want = 1 end
    if want == 1 and not mapScaled then return end
    mapScaled = want ~= 1
    ns.Combat:Run("minimap.mapScale", map.SetScale, map, want)
end
M.ApplyMapScale = applyMapScale

-- A map you can see through, windowed or not. The game fades the whole map while you walk; this is the map's own picture and its
-- frame, so the two work together.
local mapClear = false
local function applyMapAlpha()
    local map = WorldMapFrame
    if not (map and map.ScrollContainer) then return end
    local want = (M:IsEnabled() and ns:Supports("worldMapCoords")) and (tonumber(M.db.worldMapAlpha) or 1) or 1
    if want == 1 and not mapClear then return end
    mapClear = want ~= 1
    map.ScrollContainer:SetAlpha(want)
    if map.BorderFrame then map.BorderFrame:SetAlpha(math.min(1, want + 0.25)) end
end
M.ApplyMapAlpha = applyMapAlpha

local mapHooked = false
local function hookMapScale()
    if mapHooked or not WorldMapFrame then return end
    mapHooked = true
    ns.HookScript(WorldMapFrame, "OnShow", applyMapScale)
    ns.HookScript(WorldMapFrame, "OnShow", applyMapAlpha)
    EventRegistry:RegisterCallback("WorldMapMinimized", applyMapScale, M)
    EventRegistry:RegisterCallback("WorldMapMaximized", applyMapScale, M)
end

---------------------------------------------------------------- lifecycle
local function onAddOn(_, name)
    if name == "Blizzard_HybridMinimap" then hybridMask()
    elseif name == "Blizzard_TimeManager" then styleClock(); M:HookClockTip()
    elseif name == "Blizzard_WorldMap" then
        setupMapCoords(); hookMapScale(); applyMapScale(); applyMapAlpha(); M:SetupZoneLevels(); M:SetupReveal()
    end
    if M.db.bin then M.ScanBinSoon() end
end

function M:OnEnable()
    applyShape(self) -- 2.0 builds saved a plain "square" switch; Migrations step 5 turns it into `shape`
    Skin:Register(MinimapZoneText, styleZone)
    if not self.hooked then
        self.hooked = true
        ns.HookScript(Minimap, "OnShow", function() if M:IsEnabled() then setupCoords(M) end end)
        ns.HookScript(Minimap, "OnHide", function() if ticker then ticker:Cancel(); ticker = nil end end)
        ns.HookScript(Minimap, "OnSizeChanged", function() if M:IsEnabled() then styleBorder() end end)
        if Minimap_Update then ns.Hook("Minimap_Update", styleZone) end
    end
    if self.db.bin then self:StartBin() end
    ns.Events:On("PLAYER_ENTERING_WORLD", self, function()
        if M.db.bin then M.ScanBinSoon() end
        M:ApplyElements()
        M:ApplyHeader()
    end)
    ns.Events:On("ADDON_LOADED", self, onAddOn)
    ns.Events:On("CVAR_UPDATE", self, function(_, _, name) if name == "rotateMinimap" then applyShape(M) end end)
    ns.Events:On("MINIMAP_UPDATE_ZOOM", self, scheduleZoomOut)
    ns.Events:On("MINIMAP_PING", self, onPing)
    self:Refresh()
end

function M:Refresh()
    Minimap:EnableMouseWheel(self.db.wheelZoom)
    applyShape(self) -- shape and band height apply live
    styleBorder()
    setupCoords(self)
    styleZone()
    styleClock()
    setupMapCoords()
    hookMapScale()
    applyMapScale()
    applyMapAlpha()
    self:SetupZoneLevels() -- ZoneLevels.lua
    self:DrawZoneLevels()
    self:SetupReveal() -- Reveal.lua
    self:DrawReveal()
    self:ApplyElements()
    self:ApplyHeader() -- Header.lua
    scheduleZoomOut()
    self.LayoutBin() -- Bin.lua
    self:SetupExtras() -- Extras.lua
end

-- Edit Mode's Minimap "Size" setting as a percentage, or nil before Edit Mode has initialized.
-- EditModeSystemMixin:GetSettingValue only reads the system's settingMap.
function M:GetEditModeSize()
    if not (MinimapCluster and MinimapCluster.GetSettingValue and MinimapCluster:IsInitialized()) then return nil end
    return MinimapCluster:GetSettingValue(Enum.EditModeMinimapSetting.Size)
end

function M:OnDisable()
    if ticker then ticker:Cancel(); ticker = nil end
    if coords then coords:Hide() end
    if mapCoords then mapCoords:Hide() end
    applyMapScale()
    self:HideReveal()
    self:HideExtras()
    for frame in pairs(tucked) do tuck(frame, true) end
    self:ApplyHeader()
    if holder then ns.Flame:Detach(holder) end
    if MinimapCompassTexture and not masked then MinimapCompassTexture:SetAlpha(1) end
    Minimap:EnableMouseWheel(true)
end
