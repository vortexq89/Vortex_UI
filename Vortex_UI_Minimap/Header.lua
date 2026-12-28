local _, ns = ...
local Skin, W = ns.Skin, ns.Widgets
local M = ns.modules.Minimap

--[[ What stands around the map (the bar with the zone and the clock, the game's small buttons, the ring) in Vortex's look: one
    quiet bar, flat tiles, nothing golden. The game's frames stay where they are and keep their clicks, menus and tooltips; only
    their pictures make way (alpha), and ours stand behind them. ]]
local function cluster(key) return MinimapCluster and MinimapCluster[key] end
local function on() return M:IsEnabled() and M.db.header and true or false end
M.HeaderOn = on

-- A tile of about 18 units behind a button of any size (13 x 14 on Retail, 23 x 23 on WoW Forever).
local function inset(b, want)
    local side = math.min(b:GetWidth() or 0, b:GetHeight() or 0)
    if side <= 0 then return 0 end
    return math.floor((side - (want or 18)) / 2 + 0.5)
end

local function art(b) return { b.StateTexture, b.AddTexture } end
local own = setmetatable({}, { __mode = "k" }) -- a frame of the game's -> what Vortex put on it

---------------------------------------------------------------- the bar with the zone and the clock
local function zoneBar(show)
    local zone = cluster("ZoneTextButton")
    if type(zone) ~= "table" or not zone.CreateTexture then return end
    local top = zone.BorderTop -- Retail: a frame of nine pieces. WoW Forever: two pictures on the button itself.
    if top and top.SetAlpha then top:SetAlpha(show and 0 or 1) end
    for _, tex in ipairs(art(zone)) do if show then Skin:KeepHidden(tex) else Skin:Restore(tex) end end
    local bar = own[zone]
    if not show then
        if bar then bar:Hide() end
        return
    end
    if not bar then
        bar = CreateFrame("Frame", nil, zone)
        bar.isVortex = true
        bar:SetFrameLevel(math.max(0, zone:GetFrameLevel() - 1))
        own[zone] = bar
    end
    bar:ClearAllPoints()
    bar:SetAllPoints(top or zone)
    Skin:Panel(bar, "base", { border = "border.subtle", round = Skin:CornerOf({}), fillA = 0.82 })
    bar:Show()
end
function M.HeaderBar()
    local zone = cluster("ZoneTextButton")
    return zone and own[zone]
end

---------------------------------------------------------------- the day on the calendar button
local armed, arming -- a timer waits for midnight; one is being set (a timer that runs at once must not set the next)
local function today()
    local now = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
    return type(now) == "table" and now or nil
end

-- seconds until the date changes, from the realm's hour and minute
function M.UntilMidnight(hour, minute) return math.max(60, (23 - hour) * 3600 + (60 - minute) * 60) end

local function showDay(fromTimer)
    if fromTimer then armed = nil end
    local day = own[GameTimeFrame]
    if not (day and on()) then return end
    local now = today()
    day:SetText(now and now.monthDay or "")
    if now and not armed and not arming then
        arming = true
        ns.After(M.UntilMidnight(now.hour or 0, now.minute or 0) + 5, function() showDay(true) end)
        arming, armed = nil, true
    end
end

local function calendar(show)
    local b = GameTimeFrame
    if type(b) ~= "table" then return end
    local t = ns.GameTile(b, show, { art = art(b), inset = inset(b) })
    if not t then return end
    local day = own[b]
    if show and not day then
        day = t:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        day:SetPoint("CENTER", 0, 0)
        own[b] = day
    end
    if day then Skin:Text(day, "number", "text.primary", 10) end
    if show then showDay() end
end

---------------------------------------------------------------- tracking, addons, zoom, mail
local function buttons(show)
    local tracking = cluster("Tracking")
    local b = type(tracking) == "table" and tracking.Button
    if b then
        local pieces = art(b)
        pieces[#pieces + 1] = tracking.Background
        ns.GameTile(b, show, { glyph = "search", size = 12, art = pieces, inset = inset(b) })
    end
    local addons = AddonCompartmentFrame
    if type(addons) == "table" and ns.GameTile(addons, show, { art = art(addons), inset = inset(addons) }) and addons.Text then
        if show then Skin:Text(addons.Text, "number", "text.primary", 10) else Skin:Restore(addons.Text) end
    end
    for key, glyph in pairs({ ZoomIn = "add", ZoomOut = "minus" }) do
        local zoom = Minimap[key]
        if type(zoom) == "table" then ns.GameTile(zoom, show, { glyph = glyph, size = 10, inset = inset(zoom, 15) }) end
    end
    -- new mail is news: the accent, in place of the golden envelope
    local frame = cluster("IndicatorFrame") and MinimapCluster.IndicatorFrame.MailFrame
    local icon = type(frame) == "table" and frame.MailIcon
    if icon then
        if show then Skin:KeepHidden(icon) else Skin:Restore(icon) end
        if show and not own[frame] then
            own[frame] = W.Icon(frame, "mail", 14, "accent.primary", "ARTWORK")
            own[frame]:SetPoint("CENTER", icon, "CENTER")
        end
        if own[frame] then own[frame]:SetShown(show) end
    end
    local order = _G.MiniMapCraftingOrderIcon -- (Retail)
    if type(order) == "table" and order.SetDesaturated then
        order:SetDesaturated(show)
        if show then Skin:TintRegion(order, ns.Theme:Color("accent.primary")) else Skin:Restore(order) end
    end
end

---------------------------------------------------------------- rings
-- Vortex's own ring stands alone around a round map. While the map turns the game's ring stays: its pointer is north.
function M.OwnRing()
    return on() and M:Shape() == "ROUND" and Skin:ResolveBorder(M.db.border) ~= "none" and not C_CVar.GetCVarBool("rotateMinimap")
end

-- WoW Forever: the sun or the moon at the map's edge keeps its picture and loses the gold around it.
local function dayAndNight(show)
    local f = cluster("DielFrame")
    if type(f) ~= "table" or not f.GetRegions then return end
    for _, r in ipairs({ f:GetRegions() }) do
        if r ~= f.Background and r.SetDesaturated then
            r:SetDesaturated(show)
            if show then Skin:TintRegion(r, 0.36, 0.38, 0.46) else Skin:Restore(r) end
        end
    end
end

function M:ApplyHeader()
    local show = on()
    zoneBar(show)
    calendar(show)
    buttons(show)
    dayAndNight(show)
end
