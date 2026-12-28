local _, ns = ...

--[[ ns.Glow — Vortex's own button glows (proc alerts, assisted-combat highlight, cooldown ready, reminders, preview).
    A glow is a plain child frame laid over its owner; nothing on the owner is touched, so it is safe on
    Blizzard's secure buttons in combat. Every style moves on the game's own animations: a glow is laid out when it is
    shown or its owner changes size, and from then on no script of Vortex runs for it, however many are lit in a fight.
    With Effects off, or Reduce motion, each style stands still.
      pixel     dashes running around the edge         autocast  sparks circling the edge
      button    a breathing soft glow                  comet     one light with a tail running around the edge
      shimmer   a band of light crossing the icon      ring      an outline that widens and fades
      (slot: several glows per owner, e.g. "proc", "assist") ]]
local G = {}
ns.Glow = G
local Skin, Media = ns.Skin, ns.Media
local TEX = Media.textures
G.STYLES = { "pixel", "autocast", "button", "comet", "shimmer", "ring" }

local glows = setmetatable({}, { __mode = "k" }) -- owner -> { [slot] = frame }
local SPARKS = 4
-- the running lines: how many dashes stand around the edge, and how much of the edge one passes in a second
local RUN = {
    pixel = { tile = Media.textures.FX_DASH, count = 8, perSecond = 0.25, thick = 2 },
    comet = { tile = Media.textures.FX_COMET, count = 1, perSecond = 0.55, thick = 2, blend = "ADD" },
}
local SPARK_SPEED, BREATH, SWEEP, SWEEP_REST, PULSE, PULSE_REST = 0.35, 0.8, 0.7, 1.5, 1.0, 0.3
local RING_ROOM = 64 / 52 -- the outline stands 6 of its picture's 64 texels inside, so the picture is that much larger than the owner

-- A point `d` along the perimeter of a w x h box, clockwise from the top-left: x, y (from TOPLEFT), side.
function G.Perimeter(d, w, h)
    local p = 2 * (w + h)
    d = d % p
    if d < w then return d, 0, "top" end
    d = d - w
    if d < h then return w, d, "right" end
    d = d - h
    if d < w then return w - d, h, "bottom" end
    return 0, h - (d - w), "left"
end

-- Once around from `d`, as straight stretches: { side = 1 top | 2 right | 3 bottom | 4 left, len }. Five at most: a start in
-- the middle of a side ends on that side.
function G.Legs(d, w, h)
    local per = 2 * (w + h)
    local ends = { w, w + h, 2 * w + h, per }
    local left, out = per, {}
    d = d % per
    for _ = 1, 5 do
        if left <= 0.0001 then break end
        if d >= per - 0.0001 then d = 0 end
        local side = 1
        while side < 4 and d >= ends[side] - 0.0001 do side = side + 1 end
        local len = math.min(ends[side] - d, left)
        out[#out + 1] = { side = side, len = len }
        d, left = d + len, left - len
    end
    return out
end
local STEP = { { 1, 0 }, { 0, -1 }, { -1, 0 }, { 0, 1 } } -- the way a light moves along each side, clockwise

---------------------------------------------------------------- the parts of a glow, made when a style first needs them
-- Four frames along the edges. Each cuts what runs inside it to the edge itself, so a row of dashes can be longer than its side.
local function strips(f)
    if f.strips then return f.strips end
    f.strips = {}
    for i = 1, 4 do
        local s = CreateFrame("Frame", nil, f)
        s:SetClipsChildren(true)
        s.tex = s:CreateTexture(nil, "OVERLAY", nil, 7)
        s.run = s.tex:CreateAnimationGroup()
        s.run:SetLooping("REPEAT")
        s.move = s.run:CreateAnimation("Translation")
        f.strips[i] = s
    end
    return f.strips
end

local function placeStrips(f, w, h, thick)
    local s = strips(f)
    for i = 1, 4 do s[i]:ClearAllPoints(); s[i]:Show() end
    s[1]:SetPoint("TOPLEFT"); s[1]:SetSize(w, thick)
    s[2]:SetPoint("TOPRIGHT"); s[2]:SetSize(thick, h)
    s[3]:SetPoint("BOTTOMLEFT"); s[3]:SetSize(w, thick)
    s[4]:SetPoint("TOPLEFT"); s[4]:SetSize(thick, h)
    return s
end

--[[ A row of dashes around the edge. One picture holds a dash and its gap and repeats along each side; the side's texture is
    one gap longer than the side and the game slides it by exactly one gap, over and over. Where a side begins in the row is
    written into what it shows of the picture, so a dash that leaves one side enters the next, and the row closes at the corner
    it started from because a whole number of dashes stands around the edge. ]]
local function runAlong(f, spec, w, h, moving)
    local per = 2 * (w + h)
    local gap, thick = per / spec.count, spec.thick
    local from, len = { 0, w, w + h, 2 * w + h }, { w, h, w, h }
    for i, s in ipairs(placeStrips(f, w, h, thick)) do
        local t = s.tex
        s.run:Stop()
        t:SetTexture(spec.tile, "REPEAT", "REPEAT")
        t:SetBlendMode(spec.blend or "BLEND")
        t:SetVertexColor(f.r, f.g, f.b, f.a)
        t:ClearAllPoints()
        local u0, u1 = (from[i] - gap) / gap, (from[i] + len[i]) / gap -- the row from one gap before the side to its end
        if i == 1 then
            t:SetPoint("TOPLEFT", -gap, 0); t:SetSize(w + gap, thick)
            t:SetTexCoord(u0, u1, 0, 1)
        elseif i == 2 then
            t:SetPoint("TOPLEFT", 0, gap); t:SetSize(thick, h + gap)
            t:SetTexCoord(u0, 0, u1, 0, u0, 1, u1, 1) -- (upper left, lower left, upper right, lower right: the row runs downward)
        elseif i == 3 then
            t:SetPoint("TOPLEFT", 0, 0); t:SetSize(w + gap, thick)
            t:SetTexCoord(u1, u0, 0, 1)
        else
            t:SetPoint("TOPLEFT", 0, 0); t:SetSize(thick, h + gap)
            t:SetTexCoord(u1, 0, u0, 0, u1, 1, u0, 1)
        end
        s.move:SetOffset(STEP[i][1] * gap, STEP[i][2] * gap)
        s.move:SetDuration(1 / (spec.count * spec.perSecond))
        if moving then s.run:Play() end
    end
end

-- A plain line along the edge, for the styles whose light is not on it the whole time.
local function line(f, w, h, alpha)
    for _, s in ipairs(placeStrips(f, w, h, 1)) do
        s.run:Stop()
        s.tex:SetTexture(TEX.WHITE)
        s.tex:SetTexCoord(0, 1, 0, 1)
        s.tex:SetBlendMode("BLEND")
        s.tex:SetVertexColor(f.r, f.g, f.b, f.a * alpha)
        s.tex:ClearAllPoints()
        s.tex:SetAllPoints(s)
    end
end

local function sparks(f)
    if f.sparks then return f.sparks end
    f.sparks = {}
    for i = 1, SPARKS do
        local t = f:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(TEX.MASK_CIRCLE)
        t:SetBlendMode("ADD")
        t.run = t:CreateAnimationGroup()
        t.run:SetLooping("REPEAT")
        t.legs = {}
        for leg = 1, 5 do
            t.legs[leg] = t.run:CreateAnimation("Translation")
            t.legs[leg]:SetOrder(leg)
        end
        f.sparks[i] = t
    end
    return f.sparks
end

-- Sparks a quarter of the edge apart. Each runs its stretches one after the other and is back where it began when the game
-- starts it again.
local function circle(f, w, h, moving)
    local per = 2 * (w + h)
    for i, t in ipairs(sparks(f)) do
        local d = (i - 1) * per / SPARKS
        local x, y = G.Perimeter(d, w, h)
        local size = 6 + (i % 2) * 3
        t.run:Stop()
        t:ClearAllPoints()
        t:SetPoint("CENTER", f, "TOPLEFT", x, -y)
        t:SetSize(size, size)
        t:SetVertexColor(f.r, f.g, f.b, f.a)
        t:Show()
        local legs = G.Legs(d, w, h)
        for n, anim in ipairs(t.legs) do
            local leg = legs[n]
            local len = leg and leg.len or 0
            local step = STEP[leg and leg.side or 1]
            anim:SetOffset(step[1] * len, step[2] * len)
            anim:SetDuration(len / (per * SPARK_SPEED))
        end
        if moving then t.run:Play() end
    end
end

local function breathe(f, w, moving)
    if not f.breath then
        f.breath = f:CreateAnimationGroup()
        f.breath:SetLooping("BOUNCE")
        local a = f.breath:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.12); a:SetDuration(BREATH); a:SetSmoothing("IN_OUT")
    end
    Skin:Glow(f, math.max(6, w * 0.22), "Soft", f.r, f.g, f.b, f.a * (moving and 1 or 0.85))
    if moving then f.breath:Play() end
end

local function shimmer(f, w, h, moving)
    if not f.sweep then
        local clip = CreateFrame("Frame", nil, f)
        clip:SetAllPoints(f)
        clip:SetClipsChildren(true)
        local t = clip:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetTexture(TEX.FX_SWEEP)
        t:SetBlendMode("ADD")
        t.run = t:CreateAnimationGroup()
        t.run:SetLooping("REPEAT")
        t.move = t.run:CreateAnimation("Translation")
        t.move:SetSmoothing("IN_OUT")
        f.sweep, f.sweepClip = t, clip
    end
    local t = f.sweep
    local band = math.max(16, h)
    f.sweepClip:Show()
    t.run:Stop()
    t:SetSize(band, h)
    t:SetVertexColor(f.r, f.g, f.b, f.a)
    t:ClearAllPoints()
    if moving then
        t:SetPoint("RIGHT", f.sweepClip, "LEFT") -- waits left of the icon, crosses it, and rests on the far side
        t.move:SetOffset(w + band, 0)
        t.move:SetDuration(SWEEP)
        t.move:SetEndDelay(SWEEP_REST)
        t.run:Play()
    else
        t:SetPoint("CENTER")
    end
    line(f, w, h, 0.7)
end

local function pulse(f, w, h, moving)
    if not f.ring then
        local t = f:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetTexture(TEX.FX_RING)
        t:SetBlendMode("ADD")
        t:SetPoint("CENTER")
        t.run = t:CreateAnimationGroup()
        t.run:SetLooping("REPEAT")
        local grow = t.run:CreateAnimation("Scale")
        grow:SetScaleFrom(1, 1); grow:SetScaleTo(1.45, 1.45); grow:SetDuration(PULSE); grow:SetSmoothing("OUT")
        grow:SetEndDelay(PULSE_REST)
        local fade = t.run:CreateAnimation("Alpha")
        fade:SetFromAlpha(1); fade:SetToAlpha(0); fade:SetDuration(PULSE); fade:SetEndDelay(PULSE_REST)
        f.ring = t
    end
    local t = f.ring
    t.run:Stop()
    t:SetSize(w * RING_ROOM, h * RING_ROOM)
    t:SetVertexColor(f.r, f.g, f.b, f.a)
    t:Show()
    if moving then t.run:Play() end
    line(f, w, h, 0.7)
end

---------------------------------------------------------------- one glow
local function rest(f)
    for _, s in ipairs(f.strips or {}) do s.run:Stop(); s:Hide() end
    for _, t in ipairs(f.sparks or {}) do t.run:Stop(); t:Hide() end
    if f.breath then f.breath:Stop() end
    if f.sweep then f.sweep.run:Stop(); f.sweepClip:Hide() end
    if f.ring then f.ring.run:Stop(); f.ring:Hide() end
    Skin:HideGlow(f)
end

-- (as large as its owner, which knows its size before it has a place: a sample is dressed first and put down afterwards)
local function paint(f)
    local owner = f:GetParent()
    local w, h = owner:GetWidth() or 0, owner:GetHeight() or 0
    rest(f)
    if w <= 0 or h <= 0 then return end
    local moving = not ns.Effects.Still()
    local style = f.style
    if RUN[style] then runAlong(f, RUN[style], w, h, moving)
    elseif style == "autocast" then circle(f, w, h, moving)
    elseif style == "shimmer" then shimmer(f, w, h, moving)
    elseif style == "ring" then pulse(f, w, h, moving)
    else breathe(f, w, moving) end
end
G.Paint = paint

local function create(owner)
    local f = CreateFrame("Frame", nil, owner)
    f:SetAllPoints(owner)
    f:SetFrameLevel((owner:GetFrameLevel() or 1) + 6)
    -- the game stops what a hidden frame plays, and a row of dashes is as long as its side: both are put right when they change
    ns.Script(f, "OnShow", function(self) if not self.showing then paint(self) end end)
    ns.Script(f, "OnSizeChanged", function(self) if self:IsShown() then paint(self) end end)
    return f
end

-- style: one of G.STYLES; colour as r, g, b, a.
function G:Show(owner, style, r, g, b, a, slot)
    slot = slot or "glow"
    local set = glows[owner]
    if not set then set = {}; glows[owner] = set end
    local f = set[slot]
    if not f then f = create(owner); set[slot] = f end
    r, g, b, a = r or 1, g or 0.8, b or 0.3, a or 1
    -- asked for again as it stands (a button is refreshed many times in a fight): it runs on, and does not start over
    if f:IsShown() and f.style == style and f.r == r and f.g == g and f.b == b and f.a == a then return f end
    f.style, f.r, f.g, f.b, f.a = style, r, g, b, a
    f.showing = true -- (drawn once here, not a second time by its own OnShow)
    f:Show()
    f.showing = nil
    paint(f)
    return f
end

function G:Hide(owner, slot)
    local set = glows[owner]
    local f = set and set[slot or "glow"]
    if f then f:Hide() end
end

function G:IsShown(owner, slot)
    local set = glows[owner]
    local f = set and set[slot or "glow"]
    return f and f:IsShown() or false
end

-- Effects switched, or Reduce motion: what is lit starts or stops moving.
ns.Effects.OnChange(function()
    for _, set in pairs(glows) do
        for _, f in pairs(set) do if f:IsShown() then paint(f) end end
    end
end)
