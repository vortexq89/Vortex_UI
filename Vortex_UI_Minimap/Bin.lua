local _, ns = ...
local L, Skin, W = ns.L, ns.Skin, ns.Widgets
local M = ns.modules.Minimap

--[[ Button bin: the minimap buttons of other addons behind one button on the map's corner, or as a bar under the map.
    By default that button is Vortex's own on the edge of the map: pointing at it opens the bin, so one icon is all there is.
    Two kinds are gathered:
      LibDBIcon buttons (the library most addons use, embedded in theirs), by the library's own list;
      buttons an addon made by itself: named, clickable, of a button's size, lying on the map, and not the game's
      (issecurevariable knows who made a global). Pins on the map have no name, or one with a number.
    With "Vortex look" their round gold rim makes way for the corners and line of the theme; everything is put back when
    a button leaves the bin. Only addon-owned buttons are moved, never the game's frames or a protected one; a button
    its addon hides stays hidden. ]]
local PAD, GLYPH = 8, 22
local MIN, MAX = 20, 48 -- a button's size on the map
local RIM, GROUND = 136430, 136467 -- MiniMap-TrackingBorder, UI-Minimap-Background
local bin -- { toggle, flyout, buttons = { [button] = name }, list = { button }, home = { [button] = points } }
local placing -- recursion guard for the SetPoint hook

local function libIcon() return LibStub and LibStub("LibDBIcon-1.0", true) end

---------------------------------------------------------------- Vortex look
local dressed = {} -- button -> { frame, icon, points, size, hidden = { texture } }

local function parts(b)
    local icon, hidden = b.icon, {}
    if type(icon) ~= "table" or not icon.SetTexture then icon = nil end
    for _, r in ipairs({ b:GetRegions() }) do
        if r:IsObjectType("Texture") and r ~= icon then
            local file = r:GetTexture()
            if file == RIM or file == GROUND then hidden[#hidden + 1] = r
            elseif not icon and file and r:GetDrawLayer() ~= "HIGHLIGHT" then icon = r end
        end
    end
    return icon, hidden
end

local function points(region)
    local out = {}
    for i = 1, region:GetNumPoints() do out[i] = { region:GetPoint(i) } end
    return out
end
local function setPoints(region, list)
    region:ClearAllPoints()
    for _, p in ipairs(list) do region:SetPoint(unpack(p)) end
end

local function undress(b)
    local d = dressed[b]
    if not (d and d.on) then return end
    d.on = nil
    for _, r in ipairs(d.hidden) do r:SetAlpha(1) end
    setPoints(d.icon, d.points)
    d.icon:SetSize(d.w, d.h)
    Skin:Unclip(d.icon)
    d.frame:Hide()
end

local function dress(b)
    if not M.db.binLook then return undress(b) end
    local d = dressed[b]
    if not d then
        local icon, hidden = parts(b)
        if not icon or #hidden == 0 then return end -- (a picture of its own making stays as it is)
        d = { icon = icon, hidden = hidden, points = points(icon), w = icon:GetWidth(), h = icon:GetHeight() }
        d.frame = CreateFrame("Frame", nil, b)
        d.frame:SetPoint("TOPLEFT", 2, -2); d.frame:SetPoint("BOTTOMRIGHT", -2, 2)
        d.frame:EnableMouse(false)
        dressed[b] = d
    end
    d.on = true
    for _, r in ipairs(d.hidden) do r:SetAlpha(0) end
    d.icon:ClearAllPoints()
    d.icon:SetAllPoints(d.frame)
    d.frame:Show()
    Skin:ClipIcon(d.frame, d.icon)
    Skin:Border(d.frame, "border.strong", 1)
end

---------------------------------------------------------------- places
-- "vortex": the bin opens under the pointer from Vortex's own minimap button (from the glyph while that one is switched off).
-- "flyout": the bin opens from the glyph. "bar": the buttons sit in a strip under the minimap, always shown. "free": the same
-- strip as a bar of its own, placed in Layout mode.
local function strip() return M.db.binMode == "bar" or M.db.binMode == "free" end
local function launcher()
    if M.db.binMode ~= "vortex" or not ns.Launcher:IsShown() then return end
    return ns.Launcher:Button()
end
function M.PlaceBin(bar)
    if not bin then return end
    local from = launcher()
    local f, corner = bin.flyout, M.db.binCorner
    local x, y = corner:find("RIGHT") and -4 or 4, corner:find("TOP") and -4 or 4
    bin.toggle:ClearAllPoints()
    bin.toggle:SetPoint(corner, M.Band(), corner, x, y)
    f:ClearAllPoints()
    if M.db.binMode == "free" then
        f:SetFrameStrata("MEDIUM")
        -- (asked again on every layout: the second time it only puts the strip back at its saved place)
        ns.EditMode:Register(f, { key = "MinimapButtons", name = L.MINIMAP_BIN, default = { point = "TOPRIGHT", x = -30, y = -260 },
            docked = true, active = function() return M:IsEnabled() and M.db.bin and M.db.binMode == "free" end })
    elseif bar then
        f:SetFrameStrata("MEDIUM")
        f:SetPoint("TOP", M.Band(), "BOTTOM", 0, -6)
    elseif from then
        f:SetFrameStrata("DIALOG")
        if ns.Launcher:IsLow() then f:SetPoint("BOTTOM", from, "TOP", 0, 2) else f:SetPoint("TOP", from, "BOTTOM", 0, -2) end
    else
        f:SetFrameStrata("DIALOG")
        local side = corner:find("RIGHT") and "RIGHT" or "LEFT"
        if corner:find("TOP") then f:SetPoint("TOP" .. side, bin.toggle, "BOTTOM" .. side, 0, -4)
        else f:SetPoint("BOTTOM" .. side, bin.toggle, "TOP" .. side, 0, 4) end
    end
end

-- A button kept on the minimap goes back to where its addon or the library puts it.
local function sendHome(b, name)
    undress(b)
    b:SetParent(Minimap)
    b:SetScale(1)
    local home, lib = bin.home[b], libIcon()
    if home then setPoints(b, home)
    elseif lib and lib.Refresh then pcall(lib.Refresh, lib, name) end
end

-- The bin under the pointer: open while the mouse is on Vortex's button or on the bin, gone a moment after it left both.
local watch
local function stopWatch() if watch then watch:Cancel(); watch = nil end end
local function point(button)
    if not (M.db.bin and (bin.count or 0) > 0 and launcher() == button) then return end
    M.PlaceBin(false)
    if watch and bin.flyout:IsShown() then return end
    stopWatch() -- (the bin was put away by something else)
    bin.flyout:Show()
    local away = 0
    watch = ns.Ticker(0.15, function()
        away = (button:IsMouseOver() or bin.flyout:IsMouseOver(6, -6, -6, 6)) and 0 or away + 1
        if away >= 3 or not bin.flyout:IsShown() then stopWatch(); bin.flyout:Hide() end
    end)
end
M.PointAtBin = point

local function layout()
    if not bin then return end
    local from = launcher()
    if from and bin.from ~= from then
        bin.from = from
        ns.HookScript(from, "OnEnter", point)
        ns.HookScript(from, "OnDragStart", function() stopWatch(); if not strip() then bin.flyout:Hide() end end)
    end
    local cols = math.max(1, M.db.binColumns or 4)
    local size = math.max(16, M.db.binSize or 28)
    local cell = size + 4
    local ignore = M.ParseIgnore(M.db.binIgnore)
    local shown = {}
    placing = true
    for _, b in ipairs(bin.list) do
        local name = bin.buttons[b]
        if ignore[name:lower()] then
            if b:GetParent() == bin.flyout then sendHome(b, name) end
        elseif bin.home[b] and not b:IsShown() or b.db and b.db.hide then
            undress(b)
        else
            shown[#shown + 1] = b
        end
    end
    table.sort(shown, function(a, b) return bin.buttons[a]:lower() < bin.buttons[b]:lower() end)
    for i, b in ipairs(shown) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        local scale = ns.Util.SafeScale(size / math.max(1, b:GetWidth() or 31))
        b:SetParent(bin.flyout)
        b:SetScale(scale)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", bin.flyout, "TOPLEFT", (PAD + col * cell) / scale, (-PAD - row * cell) / scale)
        b:SetFrameLevel(bin.flyout:GetFrameLevel() + 2)
        b:SetAlpha(1)
        ns.SafeCall(dress, b)
    end
    placing = nil
    local rows = math.max(1, math.ceil(#shown / cols))
    bin.flyout:SetSize(PAD * 2 + math.min(#shown, cols) * cell - 4, PAD * 2 + rows * cell - 4)
    bin.count = #shown
    local bar = strip()
    bin.toggle:SetShown(M.db.bin and #shown > 0 and not bar and not from)
    bin.toggle:SetAlpha((M.db.binMouseover and not Minimap:IsMouseOver()) and 0 or 1)
    M.PlaceBin(bar)
    if #shown == 0 or not M.db.bin then bin.flyout:Hide() elseif bar then bin.flyout:Show() end
end
M.LayoutBin = layout

---------------------------------------------------------------- gathering
local pending
local function layoutSoon()
    if placing or pending or not M.db.bin then return end
    pending = true
    ns.After(0, function() pending = nil; layout() end)
end

local function collect(name, button)
    if not (bin and button) or bin.buttons[button] then return end
    bin.buttons[button] = name
    bin.list[#bin.list + 1] = button
    -- the library and the addons place a button again on a drag, on show and on a refresh: back into its cell
    for _, method in ipairs({ "SetPoint", "Show", "Hide", "SetShown" }) do
        if button[method] then ns.Hook(button, method, layoutSoon) end
    end
    button:RegisterForDrag() -- dragging around the minimap edge makes no sense inside the bin
end

-- A button some addon made without the library: its name in the bin (the addon's title), or nil for anything else.
function M.LooseButton(f)
    if f:IsForbidden() or f:IsProtected() or not f:IsObjectType("Button") or not f:IsShown() then return end
    local name = f:GetName()
    if not name or name:find("^LibDBIcon") or name:find("^VortexUI") or name:find("%d$") or name:lower():find("pin") then return end
    if _G[name] ~= f then return end
    local secure, addon = issecurevariable(name)
    if secure then return end
    local w, h = f:GetSize()
    if w < MIN or w > MAX or h < MIN or h > MAX or not f:GetScript("OnClick") then return end
    local title = addon and C_AddOns.GetAddOnMetadata(addon, "Title")
    return title and title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("[,;]", " ") or name
end

local function scanLoose()
    for _, parent in ipairs({ Minimap, MinimapBackdrop, MinimapCluster }) do
        for _, f in ipairs({ parent:GetChildren() }) do
            local name = not bin.buttons[f] and M.LooseButton(f)
            if name then
                bin.home[f] = points(f)
                collect(name, f)
            end
        end
    end
end

local function scan()
    pending = nil
    if not bin then return end
    ns.SafeCall(scanLoose)
    local lib = libIcon()
    if lib then
        for _, name in ipairs(lib:GetButtonList()) do collect(name, lib:GetMinimapButton(name)) end
        if not bin.registered then
            bin.registered = true
            lib.RegisterCallback(M, "LibDBIcon_IconCreated", function(_, button, name) collect(name, button); layoutSoon() end)
        end
    end
    layout()
end
M.ScanBin = scan

local scanning
function M.ScanBinSoon()
    if scanning then return end
    scanning = true
    ns.After(0.5, function() scanning = nil; scan() end)
end

-- The addon buttons Vortex knows (in the bin or kept out of it), sorted: the settings page offers them as chips.
function M:BinNames()
    local out, seen = {}, {}
    local function add(name)
        if type(name) == "string" and name ~= "" and not seen[name:lower()] then
            seen[name:lower()] = true
            out[#out + 1] = name
        end
    end
    if bin then for _, b in ipairs(bin.list) do add(bin.buttons[b]) end end
    local lib = libIcon()
    if lib and lib.GetButtonList then for _, name in ipairs(lib:GetButtonList()) do add(name) end end
    table.sort(out, function(a, b) return a:lower() < b:lower() end)
    return out
end

-- Buttons currently in the bin, and a way to show it from the settings page.
function M:BinCount() return bin and bin.count or 0 end
function M:OpenBin() if bin and (bin.count or 0) > 0 then M.PlaceBin(strip()); bin.flyout:Show() end end

---------------------------------------------------------------- frames
local function build()
    bin = { buttons = {}, list = {}, home = {} }
    local glyph = CreateFrame("Frame", nil, Minimap)
    glyph:SetSize(GLYPH, GLYPH)
    glyph:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    Skin:Register(glyph, function(self) Skin:Panel(self, "raised", { border = "border.strong" }) end)
    glyph:Hide()
    local t = W:IconButton(glyph, "bin", GLYPH, L.MINIMAP_BIN, L.MINIMAP_BIN_TIP)
    t:SetAllPoints()
    local f = CreateFrame("Frame", "VortexUIMinimapBin", UIParent)
    f:SetClampedToScreen(true)
    f:Hide()
    Skin:Register(f, function(self) Skin:Panel(self, "raised", { border = "border.strong", shadow = true }) end)
    tinsert(UISpecialFrames, "VortexUIMinimapBin") -- Escape closes it
    t.onClick = function()
        f:SetShown(not f:IsShown())
        W.HideTooltip() -- (the button's own would lie over what it opens)
    end
    local function state(open) t.active = open; ns.Icons:SetState(t.icon, open and "active" or nil) end
    ns.Script(f, "OnShow", function() state(true) end)
    ns.Script(f, "OnHide", function() state(false) end)
    -- "only on mouse-over": the glyph shows while the pointer is over the map, the glyph or the open bin
    local function hover()
        if not M.db.binMouseover then glyph:SetAlpha(1); return end
        glyph:SetAlpha((Minimap:IsMouseOver() or glyph:IsMouseOver() or f:IsShown()) and 1 or 0)
    end
    ns.HookScript(Minimap, "OnEnter", hover)
    ns.HookScript(Minimap, "OnLeave", function() ns.After(0.2, hover) end)
    ns.HookScript(t, "OnLeave", function() ns.After(0.2, hover) end)
    ns.HookScript(f, "OnHide", hover)
    -- bar mode keeps the strip up (Escape and other closers only hide the flyout)
    ns.HookScript(f, "OnHide", function() if strip() then layoutSoon() end end)
    bin.toggle, bin.flyout = glyph, f
end

function M:StartBin()
    if not bin then build() end
    scan()
end
