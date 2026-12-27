local _, ns = ...
local L, Skin = ns.L, ns.Skin
local M = ns.modules.Quality

-- A crosshair in the middle of the screen, or wherever your character stands: a cross, a cross with a point, a point or a ring.
local OWNER = {}
local box

function M.BuildCrosshair(parent, name)
    local f = CreateFrame("Frame", name, parent)
    f:EnableMouse(false)
    f.arms = {}
    for i = 1, 4 do
        f.arms[i] = { back = f:CreateTexture(nil, "ARTWORK"), tex = f:CreateTexture(nil, "OVERLAY") }
        f.arms[i].back:SetTexture(ns.Media.textures.WHITE)
        f.arms[i].tex:SetTexture(ns.Media.textures.WHITE)
    end
    f.dotBack = f:CreateTexture(nil, "ARTWORK")
    f.dot = f:CreateTexture(nil, "OVERLAY")
    f.ring = f:CreateTexture(nil, "OVERLAY")
    f.dotBack:SetPoint("CENTER"); f.dot:SetPoint("CENTER"); f.ring:SetPoint("CENTER")
    return f
end

local SIDES = { { "BOTTOM", 0, 1 }, { "TOP", 0, -1 }, { "LEFT", 1, 0 }, { "RIGHT", -1, 0 } }
function M:StyleCrosshair(f)
    local d = self.db.crosshair
    local one = Skin.Pixels(f)
    local w, len, gap = Skin.Snap(f, d.width), Skin.Snap(f, d.size / 2), Skin.Snap(f, d.gap)
    local r, g, b = Skin:SpecColor(d.color, "accent.primary")
    f:SetSize(d.size + 2 * d.gap, d.size + 2 * d.gap)
    f:SetAlpha(d.alpha)
    local cross = d.style == "cross" or d.style == "crossdot"
    for i, side in ipairs(SIDES) do
        local arm = f.arms[i]
        local tall = side[2] == 0
        arm.tex:SetShown(cross)
        arm.back:SetShown(cross and d.outline)
        arm.tex:SetVertexColor(r, g, b)
        arm.back:SetVertexColor(0, 0, 0, 0.75)
        arm.tex:SetSize(tall and w or len, tall and len or w)
        arm.tex:ClearAllPoints()
        arm.tex:SetPoint(side[1], f, "CENTER", side[2] * gap, side[3] * gap)
        arm.back:ClearAllPoints()
        arm.back:SetPoint("TOPLEFT", arm.tex, -one, one)
        arm.back:SetPoint("BOTTOMRIGHT", arm.tex, one, -one)
    end
    local dot = d.style == "dot" or d.style == "crossdot"
    local across = math.max(4, d.style == "dot" and d.size / 2 or d.width * 2)
    f.dot:SetShown(dot); f.dotBack:SetShown(dot and d.outline)
    Skin:Disc(f.dot, across); Skin:Disc(f.dotBack, across + 2)
    f.dot:SetVertexColor(r, g, b)
    f.dotBack:SetVertexColor(0, 0, 0, 0.75)
    f.ring:SetShown(d.style == "ring")
    f.ring:SetSize(d.size * 1.5, d.size * 1.5)
    f.ring:SetTexture(M.RingArt(d.size * 1.5, d.width > 3 and "Bold" or d.width > 1 and "Normal" or "Thin", f))
    f.ring:SetVertexColor(r, g, b)
end

function M:ApplyCrosshair()
    local d = self.db.crosshair
    ns.Events:OffAll(OWNER)
    if not (self:IsEnabled() and d.enabled) then if box then box:Hide() end return end
    if not box then
        box = M.BuildCrosshair(UIParent, "VortexUI_Crosshair")
        self:Movable("quality.crosshair", box, L.QUALITY_CROSSHAIR, "crosshair", function() M:ApplyCrosshair() end)
    end
    self:StyleCrosshair(box)
    self.Put(box, d)
    box:SetShown(not d.combatOnly or InCombatLockdown() or self:ShowsSamples())
    if d.combatOnly then
        ns.Events:On("PLAYER_REGEN_DISABLED", OWNER, function() box:Show() end)
        ns.Events:On("PLAYER_REGEN_ENABLED", OWNER, function() box:SetShown(M:ShowsSamples()) end)
    end
end
