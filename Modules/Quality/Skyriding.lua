local _, ns = ...
local L, Skin = ns.L, ns.Skin
local M = ns.modules.Quality

--[[ Skyriding bar (retail): your vigor as a bar in parts that fills up again, how fast you fly in percent, Second Wind as points
    under it and Whirling Surge as an icon beside it. Vigor is the charges of Surge Forward. Where the game keeps charges to itself
    the bar still takes the number, only the part that is filling stands still. ]]
local OWNER = {}
local VIGOR, WIND, SURGE = 372608, 425782, 361584 -- spellIDs(retail): Surge Forward, Second Wind, Whirling Surge
local RUN = 7        -- yards per second on foot: 100 %
local FULL_SPEED = 85 -- about as fast as a dive gets
local TICK = 0.05
local box

function M.BuildSkyriding(parent, name)
    local f = CreateFrame("Frame", name, parent)
    f.bar = CreateFrame("StatusBar", nil, f)
    f.bar:SetPoint("TOPLEFT"); f.bar:SetPoint("TOPRIGHT")
    f.marks, f.winds = {}, {}
    f.lid = CreateFrame("Frame", nil, f.bar)
    f.lid:SetAllPoints()
    f.speed = CreateFrame("StatusBar", nil, f)
    f.speed:SetMinMaxValues(0, FULL_SPEED)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("BOTTOM", f.bar, "TOP", 0, 4)
    f.surge = CreateFrame("Frame", nil, f)
    f.surge.Icon = f.surge:CreateTexture(nil, "ARTWORK")
    f.surge.Icon:SetAllPoints()
    f.surge.Icon:SetTexture(C_Spell.GetSpellTexture(SURGE))
    f.surge.Cooldown = CreateFrame("Cooldown", nil, f.surge, "CooldownFrameTemplate")
    f.surge.Cooldown:SetAllPoints()
    f.surge.Cooldown:SetDrawEdge(false)
    f.surge.Cooldown:SetHideCountdownNumbers(true) -- (as high as the bar: too small for a number)
    return f
end

local function marks(f, n)
    local w = f.bar:GetWidth()
    for i = 1, math.max(n - 1, #f.marks) do
        local t = f.marks[i]
        if not t then
            t = f.lid:CreateTexture(nil, "OVERLAY")
            t:SetTexture(ns.Media.textures.WHITE)
            t:SetVertexColor(0, 0, 0, 0.9)
            f.marks[i] = t
        end
        t:SetShown(i < n)
        t:ClearAllPoints()
        t:SetPoint("TOP", f.lid, "TOPLEFT", Skin.Snap(f, w * i / n), 0)
        t:SetPoint("BOTTOM", f.lid, "BOTTOMLEFT", Skin.Snap(f, w * i / n), 0)
        t:SetWidth(2 * Skin.Pixels(f))
    end
    f.parts = n
end

function M:StyleSkyriding(f)
    local d = self.db.skyriding
    local below = d.speed and 4 or 0
    f:SetSize(d.width, d.height + (below > 0 and below + 3 or 0))
    f.bar:SetSize(d.width, d.height)
    for _, b in ipairs({ f.bar, f.speed }) do
        b:SetStatusBarTexture(ns.Theme:Bar())
        Skin:Backdrop(b, { alpha = 0.75, color = false, style = "solid" }, "bg.sunken")
        Skin:BorderSpec(b, ns.Style.Border(), "border.black")
    end
    f.bar:SetStatusBarColor(Skin:SpecColor(d.color, "accent.primary"))
    f.speed:SetStatusBarColor(ns.Theme:Color("accent.secondary"))
    f.speed:ClearAllPoints()
    f.speed:SetPoint("TOPLEFT", f.bar, "BOTTOMLEFT", 0, -3)
    f.speed:SetPoint("TOPRIGHT", f.bar, "BOTTOMRIGHT", 0, -3)
    f.speed:SetHeight(4)
    f.speed:SetShown(d.speed); f.text:SetShown(d.speed)
    Skin:TextSpec(f.text, d.text, "number", "text.primary")
    local side = d.height + (d.speed and 7 or 0) + 6
    f.surge:SetSize(side, side)
    f.surge:ClearAllPoints()
    f.surge:SetPoint("LEFT", f, "RIGHT", 6, 0)
    f.surge:SetShown(d.surge)
    Skin:IconFrame(f.surge, f.surge.Icon, ns.Style.Border(), 0.08)
    f.parts, f.windMax = nil, nil
end

local function winds(f, now, max)
    if f.windNow == now and f.windMax == max then return end -- (asked many times a second, changed a few times a minute)
    f.windNow, f.windMax = now, max
    for i = 1, math.max(max, #f.winds) do
        local t = f.winds[i]
        if not t then t = f.lid:CreateTexture(nil, "OVERLAY"); f.winds[i] = t end
        Skin:Disc(t, 7)
        t:SetShown(i <= max)
        t:ClearAllPoints()
        t:SetPoint("BOTTOMRIGHT", f.bar, "TOPRIGHT", -(max - i) * 10, 5)
        t:SetVertexColor(ns.Theme:Color(i <= now and "accent.secondary" or "border.strong"))
    end
end

-- vigor: charges with the part that is filling, their most; speed in yards per second; wind and its most
function M.PaintSkyriding(f, vigor, most, speed, wind, windMost)
    if f.parts ~= most then f.bar:SetMinMaxValues(0, most); marks(f, most) end
    f.bar:SetValue(vigor)
    if M.db.skyriding.speed then
        f.speed:SetValue(speed)
        f.text:SetFormattedText("%d%%", speed / RUN * 100 + 0.5)
    end
    winds(f, wind, M.db.skyriding.secondWind and windMost or 0)
end

local function filled(info)
    local now = info.currentCharges
    if ns.Secret.IsSecret(now) or ns.Secret.IsSecret(info.cooldownStartTime) then return now end
    if now >= info.maxCharges or info.cooldownDuration <= 0 then return now end
    return now + math.min(1, math.max(0, (GetTime() - info.cooldownStartTime) / info.cooldownDuration))
end

local function tick(self, elapsed)
    self.at = (self.at or 0) + elapsed
    if self.at < TICK then return end
    self.at = 0
    local vigor, wind = C_Spell.GetSpellCharges(VIGOR), C_Spell.GetSpellCharges(WIND)
    local gliding, _, speed = C_PlayerInfo.GetGlidingInfo()
    if not vigor then return end
    local left = wind and wind.currentCharges
    if ns.Secret.IsSecret(left) then left = nil end
    M.PaintSkyriding(self, filled(vigor), vigor.maxCharges, gliding and speed or 0, left or 0, left and wind.maxCharges or 0)
    local cd = M.db.skyriding.surge and C_Spell.GetSpellCooldownDuration(SURGE, true)
    if cd then self.surge.Cooldown:SetCooldownFromDurationObject(cd) else self.surge.Cooldown:Clear() end
end

function M.SampleSkyriding(f)
    M.PaintSkyriding(f, 4.4, 6, 58, 2, 3)
    f.surge.Cooldown:SetCooldown(GetTime() - 12, 30)
    f.surge.Cooldown:Pause()
end

function M:ApplySkyriding()
    local d = self.db.skyriding
    local sample = self:ShowsSamples()
    local on = self:IsEnabled() and d.enabled and ns:Supports("skyriding")
    local gliding, can = false, false
    if on then gliding, can = C_PlayerInfo.GetGlidingInfo() end
    if not (on and (sample or (d.hideGround and gliding) or (can and not d.hideGround))) then
        if box then box:Hide() end
        return
    end
    if not box then
        box = M.BuildSkyriding(UIParent, "VortexUI_Skyriding")
        self:Movable("quality.skyriding", box, L.QUALITY_SKYRIDING, "skyriding", function() M:ApplySkyriding() end)
    end
    self:StyleSkyriding(box)
    self.Put(box, d)
    ns.OnUpdate(box, not sample and tick or nil)
    box.surge.Cooldown:Resume()
    box:Show()
    if sample then M.SampleSkyriding(box) end
end

function M:SetupSkyriding()
    if not ns:Supports("skyriding") then return end
    for _, e in ipairs({ "PLAYER_CAN_GLIDE_CHANGED", "PLAYER_IS_GLIDING_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        ns.Events:On(e, OWNER, function() M:ApplySkyriding() end)
    end
end
