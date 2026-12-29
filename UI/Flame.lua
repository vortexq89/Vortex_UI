local _, ns = ...

--[[ ns.Flame — flames along the outer edge of a frame (General > Effects > Flame edge): on the action bars, the minimap and
    the player's cast bar, in the theme's colour or one of its own (F.COLORS).
    Thirty-two pictures the game plays in a row (a flip book), set side by side along an edge and cut to its length, over a
    soft light. No script of Vortex runs while they burn. Effects "subtle" burns low and rests while you fight; "full" burns
    higher and stays lit. With Effects off, or Reduce motion, there is none.
      Flame:Attach(frame, part [, opts])   part = "bars" | "minimap" | "cast": the switch it obeys
                                           opts.neighbours() = frames that may stand against an edge; no flame burns into one
                                           opts.always = true: lit in a fight at "subtle" too (something only seen while it works)
      Flame:Detach(frame)
      Flame:Refresh([part])                after a frame was moved, or a neighbour came or went ]]
local F = {}
ns.Flame = F
local Skin, Theme = ns.Skin, ns.Theme
F.PARTS = { "bars", "minimap", "cast" }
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
local function color(part)
    local key = Theme.settings.flame.color
    local own = F.COLORS[key]
    if own then return unpack(own[part]) end
    if key == "class" then return Skin:SpecColor({ token = "class" }) end
    return Theme:Color(part == 1 and "accent.primary" or "accent.glow")
end

local function wanted(rec)
    local level = ns.Effects.Level()
    local on = Theme.settings.flame
    if level == "off" or not (on and on[rec.part]) then return false end
    return level == "full" or rec.opts.always or not fighting
end

local function tile(side)
    local t = side:CreateTexture(nil, "ARTWORK")
    t:SetTexture(ns.Media.textures.FX_FLAME)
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

local function layout(frame)
    local h, rec = holders[frame], attached[frame]
    if not (h and rec) then return end
    local look = LOOK[ns.Effects.Level()] or LOOK.subtle
    local w, tall = frame:GetWidth() or 0, frame:GetHeight() or 0
    if w <= 0 or tall <= 0 then return end
    local r, g, b = color(1)
    local lr, lg, lb = color(2)
    Skin:Glow(h, look.height * 0.9, "Soft", lr, lg, lb, look.light)
    local closed = rec.opts.neighbours and F.Against(frame, rec.opts.neighbours(), look.height) or {}
    h.closed = closed
    for i, side in ipairs(h.sides) do
        side.run:Stop()
        local high = math.floor(look.height * SHARE[i] + 0.5)
        local long = (i % 2 == 1) and w or tall
        local each = CELL_W * high / CELL_H
        local n = closed[i] and 0 or math.ceil(long / each)
        side:ClearAllPoints()
        if i == 1 then side:SetPoint("BOTTOMLEFT", h, "TOPLEFT"); side:SetSize(w, high)
        elseif i == 2 then side:SetPoint("TOPLEFT", h, "TOPRIGHT"); side:SetSize(high, tall)
        elseif i == 3 then side:SetPoint("TOPLEFT", h, "BOTTOMLEFT"); side:SetSize(w, high)
        else side:SetPoint("TOPRIGHT", h, "TOPLEFT"); side:SetSize(high, tall) end
        side:SetShown(n > 0)
        for k = 1, math.max(n, #side.tiles) do
            local t = side.tiles[k] or tile(side)
            t:SetShown(k <= n)
            if k <= n then
                local along = (k - 0.5) * each -- the picture is turned round its middle, so it is placed by its middle
                t:SetSize(each, high)
                t:SetRotation(TURN[i])
                t:ClearAllPoints()
                if i == 1 then t:SetPoint("CENTER", side, "BOTTOMLEFT", along, high / 2)
                elseif i == 2 then t:SetPoint("CENTER", side, "TOPLEFT", high / 2, -along)
                elseif i == 3 then t:SetPoint("CENTER", side, "TOPRIGHT", -along, -high / 2)
                else t:SetPoint("CENTER", side, "BOTTOMRIGHT", -high / 2, along) end
                t:SetVertexColor(r, g, b, look.alpha)
            end
            t.book:SetDuration(look.time * PACE[i])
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
    h.sides = {}
    for i = 1, 4 do
        local side = CreateFrame("Frame", nil, h)
        side:SetClipsChildren(true) -- the last picture of a row is cut where the edge ends
        side.tiles = {}
        side.run = side:CreateAnimationGroup()
        side.run:SetLooping("REPEAT")
        h.sides[i] = side
    end
    h.rise = h:CreateAnimationGroup()
    local a = h.rise:CreateAnimation("Alpha")
    a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.45); a:SetSmoothing("OUT")
    -- the game stops what a hidden frame plays, and a row is as long as its edge: both are put right when they change
    ns.Script(h, "OnShow", function(self) if not self.showing then layout(frame) end end)
    ns.Script(h, "OnSizeChanged", function(self) if self:IsShown() then layout(frame) end end)
    holders[frame] = h
    return h
end

local function apply(frame, rec)
    if not wanted(rec) then
        if holders[frame] then holders[frame]:Hide() end
        return
    end
    local h = holderOf(frame)
    local was = h:IsShown()
    h.showing = true -- (laid out once here, not a second time by its own OnShow)
    h:Show()
    h.showing = nil
    layout(frame)
    if not was then h.rise:Play() end
end

function F:Attach(frame, part, opts)
    local rec = attached[frame]
    if not rec then rec = {}; attached[frame] = rec end
    rec.part, rec.opts = part, opts or {}
    apply(frame, rec)
end

function F:Detach(frame)
    if holders[frame] then holders[frame]:Hide() end
    attached[frame] = nil
end

function F:Refresh(part)
    for frame, rec in pairs(attached) do
        if not part or rec.part == part then apply(frame, rec) end
    end
end

function F:IsLit(frame) return holders[frame] ~= nil and holders[frame]:IsShown() end
function F.HolderOf(frame) return holders[frame] end -- (for the tests)

-- A fight begins or ends: what rests in a fight goes out or comes back. What burns on is left alone, so it does not start over.
local function fight(now)
    fighting = now
    for frame, rec in pairs(attached) do
        local lit = F:IsLit(frame)
        if wanted(rec) ~= lit then apply(frame, rec) end
    end
end

ns.Effects.OnChange(function() F:Refresh() end)
ns.Events:Listen("VUI_THEME_CHANGED", F, function() F:Refresh() end)
ns.Events:On("PLAYER_REGEN_DISABLED", F, function() fight(true) end)
ns.Events:On("PLAYER_REGEN_ENABLED", F, function() fight(false) end)
