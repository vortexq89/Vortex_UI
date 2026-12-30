local _, ns = ...

--[[ ns.Flame — the theme's edge around the parts of the screen (General > Effects): a line and a soft light in the theme's
    colour, and on it what the theme is made of (F.LOOKS): Vortex burns, Phoenix throws sparks, Clean grows ice, Vivid crackles,
    Grove sways, Crimson has thorns, Moonlight drifts. In the theme's colour or one of its own (F.COLORS).
    What moves is thirty-two pictures the game plays in a row (a flip book), set side by side along an edge and cut to its length.
    No script of Vortex runs meanwhile. Effects "subtle" stays low and rests while you fight, when only the line and its light
    stand; "full" rises higher and goes on. With Effects off, or Reduce motion, nothing moves.
      Flame:Attach(frame, part [, opts])   part = one of F.PARTS: the switch it obeys, how high and with which line (F.STYLE)
                                           opts.neighbours() = frames that may stand against an edge; that edge stays empty
                                           opts.preset, colors, size = another theme's edge (a theme card)
                                           opts.always = true: goes on in a fight at "subtle" too (something only seen while it works)
      Flame:Around(frame, part, on)        the same for a frame of the game's own
      Flame:Detach(frame)
      Flame:Refresh([part])                after a frame was moved, or a neighbour came or went ]]
local F = {}
ns.Flame = F
local Skin, Theme = ns.Skin, ns.Theme
F.PARTS = { "bars", "minimap", "cast", "units", "group", "chat", "meter", "menu", "window" }
-- size: how high its flames are beside those of the bars. line: "sides" a straight one along every open edge, "round" one that
-- follows the corners of the theme, none where the part has such a border already.
F.STYLE = {
    bars = { size = 1, line = "sides" }, minimap = { size = 1 }, cast = { size = 1, line = "round" },
    units = { size = 0.65, line = "round" }, group = { size = 0.55, line = "sides" }, chat = { size = 0.7, line = "round" },
    meter = { size = 0.6, line = "round" }, menu = { size = 0.8, line = "round" }, window = { size = 1, line = "round" },
}
local Media = ns.Media
F.LOOKS = {
    flame = Media.textures.FX_FLAME, embers = Media.textures.FX_EMBERS, frost = Media.textures.FX_FROST, arcs = Media.textures.FX_ARCS,
    wisps = Media.textures.FX_WISPS, thorns = Media.textures.FX_THORNS, mist = Media.textures.FX_MIST,
}
F.PACE = { frost = 2.6, wisps = 2.2, thorns = 1.7, mist = 4, embers = 1.5 } -- how much slower than fire each goes by
local CELL_W, CELL_H, COLS, ROWS, FRAMES = 256, 32, 2, 16, 32 -- the sheet (tools/media/gen_effects.py)
local LOOK = {
    subtle = { height = 20, alpha = 0.78, light = 0.20, time = 1.9 },
    full   = { height = 32, alpha = 0.95, light = 0.36, time = 1.6 },
}
F.LOOK = LOOK
local TURN = { 0, -math.pi / 2, math.pi, math.pi / 2 }  -- top, right, bottom, left: every flame points away from the frame
local SHARE = { 1, 0.8, 0.55, 0.8 }                      -- fire climbs: highest on top, lowest underneath
local PACE = { 1, 1.13, 1.27, 1.07 }                     -- each side at its own pace, so no two show the same picture
local NEAR = 4

local attached = setmetatable({}, { __mode = "k" }) -- frame -> { part, opts }
local holders = setmetatable({}, { __mode = "k" })  -- frame -> what burns around it, kept when it is detached and lit again
local fighting = false

-- The colours a flame can burn in, apart from the theme's: { the flame, the light behind it }.
F.COLORS = {
    vortex  = { { .22, .74, 1 }, { .20, .45, 1 } },
    phoenix = { { 1, .30, .08 }, { 1, .42, .08 } },
    fel     = { { .46, .95, .18 }, { .30, .80, .10 } },
    arcane  = { { .76, .40, 1 }, { .55, .25, 1 } },
    holy    = { { 1, .82, .32 }, { 1, .68, .20 } },
}
local function color(part, rec)
    local lent = rec.opts.colors
    if lent then return unpack(lent[part]) end
    local key = Theme.settings.flame.color
    local own = F.COLORS[key]
    if own then return unpack(own[part]) end
    if key == "class" then return Skin:SpecColor({ token = "class" }) end
    return Theme:Color(part == 1 and "accent.primary" or "accent.glow")
end

-- What stands on the edges: the player's pick for this part, else the one for all, else the theme's own. "line": only the line and
-- its light; "none": nothing. preset: a theme card, which shows what its theme has.
function F.Look(part, preset)
    local set = Theme.settings.flame
    local own = set.own and set.own[part]
    local look = own and own ~= "" and own or set.look
    if not preset and (F.LOOKS[look] or look == "line" or look == "none") then return look end
    local edge = Theme:EdgeOf(preset or F.lent or Theme.settings.preset) -- (lent: the theme being looked at, Config/Fade.lua)
    return F.LOOKS[edge] and edge or "flame"
end

-- nil: switched off; false: the line and its light; true: with what moves
local function wanted(rec)
    local level, on = ns.Effects.Level(), Theme.settings.flame
    local look = F.Look(rec.part, rec.opts.preset)
    if look == "none" or not (rec.opts.preset or on[rec.part]) then return nil end
    return look ~= "line" and level ~= "off" and (level == "full" or rec.opts.always or not fighting)
end

local function tile(side)
    local t = side:CreateTexture(nil, "ARTWORK")
    t:SetTexCoord(0, 1 / COLS, 0, 1 / ROWS) -- the first picture, for the moment before the game turns the pages
    t:SetBlendMode("BLEND") -- (light added to a bright ground turns grey; laid over it, the flame keeps the theme's colour)
    t.book = side.run:CreateAnimation("FlipBook")
    t.book:SetTarget(t)
    t.book:SetFlipBookRows(ROWS); t.book:SetFlipBookColumns(COLS); t.book:SetFlipBookFrames(FRAMES)
    t.book:SetFlipBookFrameWidth(0); t.book:SetFlipBookFrameHeight(0)
    side.tiles[#side.tiles + 1] = t
    return t
end

-- Which edges of `frame` another frame stands against, within `reach`: [1] top, [2] right, [3] bottom, [4] left.
function F.Against(frame, others, reach)
    local out = {}
    local l, b, w, h = frame:GetRect()
    if not l or ns.Secret.IsSecret(l) then return out end
    local s = frame:GetEffectiveScale()
    l, b, w, h, reach = l * s, b * s, w * s, h * s, (reach + NEAR) * s
    local r, t = l + w, b + h
    for _, o in ipairs(others) do
        local ol, ob, ow, oh = o:GetRect()
        if o ~= frame and o:IsShown() and ol and not ns.Secret.IsSecret(ol) then
            local os = o:GetEffectiveScale()
            ol, ob, ow, oh = ol * os, ob * os, ow * os, oh * os
            local orr, ot = ol + ow, ob + oh
            local beside, above = ob < t and ot > b, ol < r and orr > l -- they share a stretch of height, of width
            if above and ob > t - 1 and ob < t + reach then out[1] = true end
            if above and ot < b + 1 and ot > b - reach then out[3] = true end
            if beside and ol > r - 1 and ol < r + reach then out[2] = true end
            if beside and orr < l + 1 and orr > l - reach then out[4] = true end
        end
    end
    return out
end

local OUTSIDE = { -- how a line lies along the outside of an edge: top, right, bottom, left
    { "BOTTOMLEFT", "TOPLEFT", "BOTTOMRIGHT", "TOPRIGHT" }, { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" },
    { "TOPLEFT", "BOTTOMLEFT", "TOPRIGHT", "BOTTOMRIGHT" }, { "TOPRIGHT", "TOPLEFT", "BOTTOMRIGHT", "BOTTOMLEFT" },
}
local ROUND = { style = "solid", size = 1, shadow = "none", round = -1 }
local function drawLine(h, style, closed, r, g, b)
    if style.line == "round" then
        ROUND.color = { r = r, g = g, b = b, a = 0.9 }
        Skin:BorderSpec(h.line, ROUND)
    end
    for i, side in ipairs(h.sides) do
        local show = style.line == "sides" and not closed[i]
        if show and not side.line then
            local t = h.line:CreateTexture(nil, "ARTWORK")
            t:SetTexture(ns.Media.textures.WHITE)
            local a = OUTSIDE[i]
            t:SetPoint(a[1], h, a[2]); t:SetPoint(a[3], h, a[4])
            if i % 2 == 1 then PixelUtil.SetHeight(t, 1, 1) else PixelUtil.SetWidth(t, 1, 1) end
            side.line = t
        end
        if side.line then
            side.line:SetShown(show)
            side.line:SetVertexColor(r, g, b, 0.8)
        end
    end
end

-- The place of picture k of a side: turned round its middle, so it is placed by its middle.
local function place(t, side, i, along, high)
    t:ClearAllPoints()
    if i == 1 then t:SetPoint("CENTER", side, "BOTTOMLEFT", along, high / 2)
    elseif i == 2 then t:SetPoint("CENTER", side, "TOPLEFT", high / 2, -along)
    elseif i == 3 then t:SetPoint("CENTER", side, "TOPRIGHT", -along, -high / 2)
    else t:SetPoint("CENTER", side, "BOTTOMRIGHT", -high / 2, along) end
end

-- nil for what is no larger than a point (a group with nobody in it) or keeps its size a secret.
local function room(frame)
    local w, tall = frame:GetWidth(), frame:GetHeight()
    if w and not ns.Secret.IsSecret(w) and not ns.Secret.IsSecret(tall) and w >= 8 and tall >= 4 then return w, tall end
end

local function layout(frame)
    local h, rec = holders[frame], attached[frame]
    if not (h and rec) then return end
    local look, style = LOOK[ns.Effects.Level()] or LOOK.subtle, F.STYLE[rec.part]
    local w, tall = room(frame)
    if not w then
        h.body:Hide()
        h.as = nil
        return
    end
    h.body:Show()
    local r, g, b = color(1, rec)
    local lr, lg, lb = color(2, rec)
    local full = look.height * (rec.opts.size or style.size)
    Skin:Glow(h.body, full * 0.9, "Soft", lr, lg, lb, look.light)
    local closed = rec.opts.neighbours and F.Against(frame, rec.opts.neighbours(), full) or {}
    h.closed = closed
    drawLine(h, style, closed, r, g, b)
    local kind = F.Look(rec.part, rec.opts.preset)
    -- only its colour has changed (a theme that fades in, a roster that stays as large): what moves goes on as it is
    local as = ("%s %.1f %.1f %.1f %s %s%s%s%s"):format(kind, w, tall, full, tostring(h.moving), tostring(closed[1]), tostring(closed[2]),
        tostring(closed[3]), tostring(closed[4]))
    if h.as == as and not h.woken then
        for _, side in ipairs(h.sides) do
            for _, t in ipairs(side.tiles) do t:SetVertexColor(r, g, b, look.alpha) end
        end
        return
    end
    h.as, h.woken = as, nil
    local picture, slow = F.LOOKS[kind], F.PACE[kind] or 1
    for i, side in ipairs(h.sides) do
        side.run:Stop()
        local high = math.floor(full * SHARE[i] + 0.5)
        local long = (i % 2 == 1) and w or tall
        local each = CELL_W * high / CELL_H
        local n = (closed[i] or not h.moving) and 0 or math.ceil(long / each)
        side:ClearAllPoints()
        local a = OUTSIDE[i]
        side:SetPoint(a[1], h, a[2]); side:SetPoint(a[3], h, a[4])
        side:SetSize(i % 2 == 1 and w or high, i % 2 == 1 and high or tall)
        side:SetShown(n > 0)
        for k = 1, math.max(n, #side.tiles) do
            local t = side.tiles[k] or tile(side)
            t:SetShown(k <= n)
            if k <= n then
                if t.file ~= picture then t.file = picture; t:SetTexture(picture) end
                t:SetSize(each, high)
                t:SetRotation(TURN[i])
                place(t, side, i, (k - 0.5) * each, high)
                t:SetVertexColor(r, g, b, look.alpha)
            end
            t.book:SetDuration(look.time * PACE[i] * slow)
        end
        if n > 0 then side.run:Play() end
    end
end

local function holderOf(frame)
    if holders[frame] then return holders[frame] end
    local h = CreateFrame("Frame", nil, frame)
    h:SetAllPoints(frame)
    h:SetFrameLevel(math.max(0, (frame:GetFrameLevel() or 1) - 1)) -- behind what it surrounds
    h:Hide()
    h.body = CreateFrame("Frame", nil, h) -- (all of it, so an empty group can go without a script of its own going too)
    h.body:SetAllPoints(h)
    h.line = CreateFrame("Frame", nil, h.body)
    h.line:SetPoint("TOPLEFT", -1, 1); h.line:SetPoint("BOTTOMRIGHT", 1, -1)
    h.fire = CreateFrame("Frame", nil, h.body)
    h.fire:SetAllPoints(h)
    h.sides = {}
    for i = 1, 4 do
        local side = CreateFrame("Frame", nil, h.fire)
        side:SetClipsChildren(true) -- the last picture of a row is cut where the edge ends
        side.tiles = {}
        side.run = side:CreateAnimationGroup()
        side.run:SetLooping("REPEAT")
        h.sides[i] = side
    end
    h.rise = h.fire:CreateAnimationGroup()
    local a = h.rise:CreateAnimation("Alpha")
    a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.45); a:SetSmoothing("OUT")
    -- the game stops what a hidden frame plays, and a row is as long as its edge: both are put right when they change
    ns.Script(h, "OnShow", function(self) self.woken = true; if not self.showing then layout(frame) end end)
    ns.Script(h, "OnSizeChanged", function(self) if self:IsShown() then layout(frame) end end)
    holders[frame] = h
    return h
end

local function apply(frame, rec)
    local want = wanted(rec)
    if want == nil then
        if holders[frame] then holders[frame].moving = false; holders[frame]:Hide() end
        return
    end
    local h = holderOf(frame)
    local was = h.moving
    h.moving = want
    h.fire:SetShown(want)
    h.showing = true -- (laid out once here, not a second time by its own OnShow)
    h:Show()
    h.showing = nil
    layout(frame)
    if want and not was then h.rise:Play() end
end

function F:Attach(frame, part, opts)
    local rec = attached[frame]
    if not rec then rec = {}; attached[frame] = rec end
    rec.part, rec.opts = part, opts or {}
    apply(frame, rec)
end

-- Around a window or a row of the game's own: on a frame of Vortex beside it, since the game arranges the children of some of
-- them and must not find ours there. Goes and comes with it.
local beside = setmetatable({}, { __mode = "k" }) -- the game's frame -> ours
function F:Around(frame, part, on)
    local b = beside[frame]
    if not on then
        if b then b.on = false; b:Hide(); F:Detach(b) end
        return
    end
    if not b then
        b = CreateFrame("Frame", nil, UIParent)
        b:SetAllPoints(frame)
        beside[frame] = b
        ns.HookScript(frame, "OnShow", function() b:SetShown(b.on) end)
        ns.HookScript(frame, "OnHide", function() b:Hide() end)
    end
    b.on = true
    b:SetFrameStrata(frame:GetFrameStrata())
    b:SetFrameLevel(math.max(1, frame:GetFrameLevel()))
    b:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
    b:SetShown(frame:IsVisible())
    F:Attach(b, part)
    return b
end

function F:Detach(frame)
    if holders[frame] then holders[frame].moving = false; holders[frame]:Hide() end
    attached[frame] = nil
end

function F:Refresh(part)
    for frame, rec in pairs(attached) do
        if not part or rec.part == part then apply(frame, rec) end
    end
end

function F:IsLit(frame) return holders[frame] ~= nil and holders[frame]:IsShown() and holders[frame].moving == true end
function F.HolderOf(frame) return holders[frame] end -- (for the tests)

-- A fight begins or ends: what rests in a fight goes out or comes back. What burns on is left alone, so it does not start over.
local function fight(now)
    fighting = now
    for frame, rec in pairs(attached) do
        local lit = F:IsLit(frame)
        if (wanted(rec) or false) ~= lit then apply(frame, rec) end
    end
end

ns.Effects.OnChange(function() F:Refresh() end)
ns.Events:Listen("VUI_THEME_CHANGED", F, function() F:Refresh() end)
ns.Events:On("PLAYER_REGEN_DISABLED", F, function() fight(true) end)
ns.Events:On("PLAYER_REGEN_ENABLED", F, function() fight(false) end)
