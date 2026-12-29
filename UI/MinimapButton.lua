local ADDON, ns = ...
local L = ns.L

--[[ More ways into the settings besides /vortex (UI/Launcher.lua already adds the AddOns compartment entry and
    the Options → AddOns landing page):
    * a minimap button (our own: a dark disc with a fine rim that takes the accent under the pointer, on the minimap
      edge, drag to move around it, left-click opens, right-click opens Movers mode); its angle and visibility live in
      VortexUIDB.launcher
    * "Vortex UI" and "Reload UI" on the Game Menu (Esc)
    ]]
local Launcher = ns.Launcher -- UI/Launcher.lua
local Skin, W = ns.Skin, ns.Widgets
local owner = {}

local ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Textures\\Emblem64"
local RADIUS_PAD, SIDE_PAD = 10, 2 -- the button's centre sits this far outside the edge of a round and of a square map
local button, dragTicker

local function store()
    local sv = ns.DB and ns.DB.sv
    if not sv then return { angle = 225, hide = false } end
    if type(sv.launcher) ~= "table" then sv.launcher = { angle = 225, hide = false } end
    return sv.launcher
end

local function open() ns.Config:Toggle() end
local function movers()
    local m = ns.modules.Movers
    if m and m:IsEnabled() then m:SetUnlocked(not m:IsUnlocked()) else ns.Config:Show("Movers") end
end

---------------------------------------------------------------- minimap button
local function place()
    local a = math.rad(store().angle or 225)
    local x, y, half = math.cos(a), math.sin(a), Minimap:GetWidth() / 2
    local r = half + RADIUS_PAD
    -- (a square map is followed along its sides)
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        r = (half + SIDE_PAD) / math.max(math.abs(x), math.abs(y))
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * r, y * r)
end

-- While dragging: follow the cursor around the minimap edge (a short ticker, stopped on release).
local function follow()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    if not (mx and cx) then return end
    store().angle = math.floor(math.deg(math.atan2(cy / s - my, cx / s - mx)) + 0.5) % 360
    place()
end

local function paint()
    W.Color(button.rim, button.hover and "accent.primary" or "border.strong")
    W.Color(button.bg, "bg.base")
end

local function build()
    button = CreateFrame("Button", "VortexUI_MinimapButton", Minimap)
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button.rim = button:CreateTexture(nil, "BACKGROUND", nil, 0)
    button.rim:SetPoint("CENTER")
    button.bg = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    button.bg:SetPoint("CENTER")
    Skin:Disc(button.rim, 28); Skin:Disc(button.bg, 26)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(20, 20)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture(ICON)
    Skin:Register(button, paint)
    paint()
    ns.Script(button, "OnClick", function(_, b) if b == "RightButton" then movers() else open() end end)
    ns.Script(button, "OnDragStart", function(self)
        self.icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
        if dragTicker then dragTicker:Cancel() end
        dragTicker = ns.Ticker(0.02, follow)
    end)
    ns.Script(button, "OnDragStop", function(self)
        self.icon:SetTexCoord(0, 1, 0, 1)
        if dragTicker then dragTicker:Cancel(); dragTicker = nil end
        follow()
    end)
    ns.Script(button, "OnEnter", function(self)
        self.hover = true; paint()
        GameTooltip:SetOwner(self, Launcher:IsLow() and "ANCHOR_BOTTOMLEFT" or "ANCHOR_LEFT")
        GameTooltip:AddLine(L.LAUNCHER_TITLE)
        GameTooltip:AddLine(L.LAUNCHER_LEFT, 1, 1, 1)
        GameTooltip:AddLine(L.LAUNCHER_RIGHT, 1, 1, 1)
        GameTooltip:AddLine(L.LAUNCHER_DRAG, 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    ns.Script(button, "OnLeave", function(self) self.hover = nil; paint(); GameTooltip:Hide() end)
end

function Launcher:IsShown() return not store().hide end
function Launcher:Button() return button end -- (the button bin can open from it: Vortex_UI_Minimap/Bin.lua)
-- In the lower half of the screen: what opens from the button opens upwards, its help text goes below.
function Launcher:IsLow()
    local _, y = button:GetCenter()
    return y ~= nil and y * button:GetEffectiveScale() < UIParent:GetHeight() * UIParent:GetEffectiveScale() / 2
end

function Launcher:SetShown(on)
    store().hide = not on
    self:Refresh()
end

function Launcher:Refresh()
    if store().hide then
        if button then button:Hide() end
        return
    end
    if not button then build() end
    place()
    button:Show()
end

---------------------------------------------------------------- Game Menu (Esc)
-- A section of its own at the end of the menu, made with the menu's own calls (hooked: the menu makes its rows anew every time).
local function addMenuRows(menu)
    if store().noMenu then return end
    menu:AddSection()
    menu:AddButton(L.LAUNCHER_TITLE, function()
        HideUIPanel(GameMenuFrame)
        ns.Config:Show()
    end)
    menu:AddButton(L.RELOAD_UI, function() ReloadUI() end) -- (straight from the click: the game takes it no other way)
end

function Launcher:MenuShown() return not store().noMenu end
function Launcher:SetMenuShown(on) store().noMenu = not on or nil end

ns.Hook(GameMenuFrame, "InitButtons", addMenuRows) -- (hooked before the Skins plugin's own, which dresses the rows)

ns.Events:On("PLAYER_LOGIN", owner, function() ns.SafeCall(Launcher.Refresh, Launcher) end)
