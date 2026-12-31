local _, ns = ...

--[[ ns.Moments — short answers of the game screen to something that has just happened: 0.2 to 0.4 seconds each, played once.
      cast     a cast of yours is done: light runs over its bar          stop    it was cut off: the bar shakes
      ready    a cooldown is back: a ring opens around its icon          point   a class point is gained: the same, small
      press    you use a spell: its icon in the cooldown rows lights up
      target   a new target: light runs over its frame                   fight   a fight begins: a line opens on your frame
    Only art laid over a frame moves, and only by the game's own animations: no script of ours runs while one plays, a secure
    frame is never touched, and party, raid and nameplates have none. Nothing plays with Effects off or Reduce motion.
      Moments:Play(kind, frame[, r, g, b])       (does nothing when that kind is switched off)
      Moments.Wants(kind) ]]
local Mo = {}
ns.Moments = Mo
local TEX, Theme = ns.Media.textures, ns.Theme
Mo.KINDS = { "cast", "stop", "ready", "point", "target", "fight", "press" }

function Mo.Wants(kind) return not ns.Effects.Still() and Theme.settings.moments[kind] ~= false end

local made = setmetatable({}, { __mode = "k" }) -- frame -> the parts it has needed so far

-- (a group that is asked for again while it plays starts over)
local function once(region, parts)
    local g = region:CreateAnimationGroup()
    for _, p in ipairs(parts) do
        local a = g:CreateAnimation(p[1])
        p[2](a)
    end
    ns.Script(g, "OnFinished", function() region:Hide() end)
    return g
end
local function start(region, group)
    group:Stop()
    region:Show()
    group:Play()
end

local function layer(frame)
    local set = made[frame]
    if not set then
        set = {}
        made[frame] = set
        local f = CreateFrame("Frame", nil, frame)
        f:SetAllPoints(frame)
        f:SetFrameLevel((frame:GetFrameLevel() or 1) + 7)
        set.over = f
    end
    return set
end

-- Light that crosses the frame once.
local function sweep(frame, r, g, b)
    local set, w, h = layer(frame), frame:GetWidth(), frame:GetHeight()
    local t = set.sweep
    if not t then
        set.over:SetClipsChildren(true)
        local holder = CreateFrame("Frame", nil, set.over)
        holder:SetAllPoints()
        t = holder:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(TEX.FX_SWEEP)
        t:SetBlendMode("ADD")
        t.run = once(t, { { "Translation", function(a) t.move = a; a:SetDuration(0.32); a:SetSmoothing("OUT") end },
            { "Alpha", function(a) a:SetFromAlpha(0.9); a:SetToAlpha(0); a:SetStartDelay(0.16); a:SetDuration(0.16) end } })
        set.sweep = t
    end
    local band = math.max(40, math.min(w * 0.5, h * 4))
    t:SetSize(band, h)
    t:ClearAllPoints()
    t:SetPoint("RIGHT", set.over, "LEFT")
    t:SetVertexColor(r, g, b, 0.9)
    t.move:SetOffset(w + band, 0)
    start(t, t.run)
end

-- A ring that opens around an icon and fades.
local RING_ROOM = 64 / 52 -- the outline stands 6 of its picture's 64 texels inside
local function ring(frame, r, g, b, small)
    local set, w, h = layer(frame), frame:GetWidth(), frame:GetHeight()
    local t = set.ring
    if not t then
        t = set.over:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(TEX.FX_RING)
        t:SetBlendMode("ADD")
        t:SetPoint("CENTER")
        t.run = once(t, { { "Scale", function(a) t.grow = a; a:SetScaleFrom(1, 1); a:SetDuration(0.34); a:SetSmoothing("OUT") end },
            { "Alpha", function(a) a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(0.34); a:SetSmoothing("IN") end } })
        set.ring = t
    end
    t:SetSize(w * RING_ROOM, h * RING_ROOM)
    t:SetVertexColor(r, g, b, 1)
    t.grow:SetScaleTo(small and 1.6 or 1.4, small and 1.6 or 1.4)
    start(t, t.run)
end

-- A line of light that opens from the middle of the upper edge.
local function open(frame, r, g, b)
    local set, w = layer(frame), frame:GetWidth()
    local t = set.line
    if not t then
        t = set.over:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(TEX.WHITE)
        t:SetBlendMode("ADD")
        t:SetPoint("TOP")
        t.run = once(t, {
            { "Scale", function(a) a:SetScaleFrom(0.05, 1); a:SetScaleTo(1, 1); a:SetDuration(0.22); a:SetSmoothing("OUT") end },
            { "Alpha", function(a) a:SetFromAlpha(1); a:SetToAlpha(0); a:SetStartDelay(0.2); a:SetDuration(0.22) end } })
        set.line = t
    end
    t:SetSize(w, 2)
    t:SetVertexColor(r, g, b, 1)
    start(t, t.run)
end

-- Left and right a few times. The frame itself is moved by the picture of the game only: its place stays what it was.
local SHAKE = { 3, -6, 5, -4, 2 }
local function shake(frame)
    if frame:IsProtected() then return end
    local set = made[frame] or {}
    made[frame] = set
    if not set.shake then
        local g = frame:CreateAnimationGroup()
        for i, dx in ipairs(SHAKE) do
            local a = g:CreateAnimation("Translation")
            a:SetOffset(dx, 0); a:SetDuration(0.045); a:SetOrder(i); a:SetSmoothing("IN_OUT")
        end
        set.shake = g
    end
    set.shake:Stop()
    set.shake:Play()
end

-- All of the icon lights up and fades.
local function flash(frame, r, g, b)
    local set = layer(frame)
    local t = set.flash
    if not t then
        t = set.over:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetAllPoints()
        t:SetTexture(TEX.WHITE)
        t:SetBlendMode("ADD")
        t.run = once(t, { { "Alpha", function(a) a:SetFromAlpha(0.55); a:SetToAlpha(0); a:SetDuration(0.24); a:SetSmoothing("OUT") end } })
        set.flash = t
    end
    t:SetVertexColor(r, g, b, 1)
    start(t, t.run)
end

local PLAY = {
    cast = sweep, target = sweep, ready = ring, fight = open, stop = shake, press = flash,
    point = function(frame, r, g, b) ring(frame, r, g, b, true) end,
}
local TOKEN = { cast = "text.primary", target = "accent.secondary", ready = "accent.primary", fight = "accent.primary",
    point = "text.primary", press = "accent.primary" }

function Mo:Play(kind, frame, r, g, b)
    if not (frame and Mo.Wants(kind) and frame:IsVisible()) then return false end
    local w, h = frame:GetWidth(), frame:GetHeight()
    if ns.Secret.IsSecret(w) or ns.Secret.IsSecret(h) or (w or 0) < 1 or (h or 0) < 1 then return false end
    if not r and TOKEN[kind] then r, g, b = Theme:Color(TOKEN[kind]) end
    PLAY[kind](frame, r, g, b)
    return true
end
