local _, ns = ...
local Skin = ns.Skin
local M = ns.modules.Quality

--[[ The cursor: a ring that follows the mouse and can tell you more: the global cooldown running round it, your cast on a second
    ring outside, a point in the middle and a trail of light. The sweeps take the game's own duration objects, so they go on
    where the times themselves are secret. ]]
local OWNER = {}
local GCD = 61304 -- spellIDs(retail): Global Cooldown
local TRAIL, STEP = 14, 0.012  -- lights in the trail, seconds between two of them
local ART = { 64, 128, 256 }   -- the rings are drawn at these sizes (tools/media/gen_shapes.py): the game does not mipmap them
local ring, trail

function M.RingArt(size, width, frame)
    local px = size / Skin.Pixels(frame)
    for _, s in ipairs(ART) do if px <= s * 1.15 then return ns.Media.textures.CURSOR .. width .. "_" .. s end end
    return ns.Media.textures.CURSOR .. width .. "_256"
end

local function sweep(parent)
    local cd = CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
    cd:SetPoint("CENTER")
    cd:SetHideCountdownNumbers(true)
    cd:SetDrawEdge(false)
    cd:SetDrawBling(false)
    cd:SetReverse(true)
    return cd
end

function M.BuildCursor(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:EnableMouse(false)
    f.tex = f:CreateTexture(nil, "OVERLAY")
    f.tex:SetAllPoints()
    f.dot = f:CreateTexture(nil, "OVERLAY", nil, 2)
    f.dot:SetPoint("CENTER")
    f.gcd, f.cast = sweep(f), sweep(f)
    return f
end

function M:StyleCursor(f)
    local db = self.db
    local size, width = db.ringSize, db.ringWidth
    f:SetSize(size, size)
    f.tex:SetTexture(M.RingArt(size, width, f))
    local r, g, b = Skin:SpecColor(db.ringColor, "accent.primary")
    f.tex:SetVertexColor(r, g, b, db.ringAlpha * (db.ringGcd and 0.45 or 1)) -- (the sweep needs something darker to run on)
    Skin:Disc(f.dot, 5)
    f.dot:SetVertexColor(r, g, b, db.ringAlpha)
    f.dot:SetShown(db.ringDot)
    f.gcd:SetSize(size, size)
    f.gcd:SetSwipeTexture(M.RingArt(size, width, f))
    f.gcd:SetSwipeColor(r, g, b, 1)
    f.gcd:SetShown(db.ringGcd)
    local outer = size * 1.28
    f.cast:SetSize(outer, outer)
    f.cast:SetSwipeTexture(M.RingArt(outer, width, f))
    local cr, cg, cb = Skin:SpecColor(db.ringCastColor, "accent.secondary")
    f.cast:SetSwipeColor(cr, cg, cb, 1)
    f.cast:SetShown(db.ringCast)
end

---------------------------------------------------------------- the trail
local function lights(parent)
    local t = { at = 0, next = 1 }
    for i = 1, TRAIL do
        t[i] = parent:CreateTexture(nil, "BACKGROUND")
        t[i]:SetTexture(ns.Media.textures.SOFT_GLOW)
        t[i]:SetBlendMode("ADD")
        t[i]:SetAlpha(0)
    end
    return t
end

local function follow(t, x, y, elapsed)
    t.at = t.at + elapsed
    if t.at >= STEP and (x ~= t.x or y ~= t.y) then
        local tex = t[t.next]
        tex:ClearAllPoints()
        tex:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
        tex:SetAlpha(0.8)
        t.next, t.at, t.x, t.y = t.next % TRAIL + 1, 0, x, y
    end
    for i = 1, TRAIL do
        local a = t[i]:GetAlpha()
        if a > 0 then t[i]:SetAlpha(math.max(0, a - elapsed * 3)) end
    end
end

---------------------------------------------------------------- following the mouse
local function onUpdate(self, elapsed)
    local quiet = M.db.ringCombatOnly and not InCombatLockdown()
    self.body:SetShown(not quiet)
    trail.frame:SetShown(not quiet and M.db.ringTrail)
    if quiet then return end
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    x, y = x / s, y / s
    if x ~= self.x or y ~= self.y then
        self.x, self.y = x, y
        self.body:ClearAllPoints()
        self.body:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    end
    if M.db.ringTrail then follow(trail, x, y, elapsed) end
end

local function gcd()
    if not (ring and ring:IsShown() and M.db.ringGcd) then return end
    local d = C_Spell.GetSpellCooldownDuration(GCD)
    if d then ring.body.gcd:SetCooldownFromDurationObject(d) end
end

local function cast(kind)
    if not (ring and ring:IsShown() and M.db.ringCast) then return end
    local d
    if kind == "cast" then d = UnitCastingDuration("player")
    elseif kind == "channel" then d = UnitChannelDuration("player") end
    local cd = ring.body.cast
    if d then cd:SetCooldownFromDurationObject(d) else cd:Clear() end
end

local CASTS = { UNIT_SPELLCAST_START = "cast", UNIT_SPELLCAST_DELAYED = "cast", UNIT_SPELLCAST_CHANNEL_START = "channel",
    UNIT_SPELLCAST_CHANNEL_UPDATE = "channel", UNIT_SPELLCAST_EMPOWER_START = "channel", UNIT_SPELLCAST_STOP = "none",
    UNIT_SPELLCAST_FAILED = "failed", UNIT_SPELLCAST_INTERRUPTED = "none", UNIT_SPELLCAST_CHANNEL_STOP = "none",
    UNIT_SPELLCAST_EMPOWER_STOP = "none" }

local function listen(on)
    ns.Events:OffAll(OWNER)
    if not on then return end
    if M.db.ringGcd and ns:Supports("gcdBar") then ns.Events:On("SPELL_UPDATE_COOLDOWN", OWNER, gcd) end
    if not M.db.ringCast then return end
    for event, kind in pairs(CASTS) do
        ns.Events:On(event, OWNER, function(_, _, unit)
            if unit ~= "player" then return end
            -- a key pressed during a cast fails, and the cast goes on
            if kind == "failed" and (UnitCastingDuration("player") or UnitChannelDuration("player")) then return end
            cast(kind)
        end)
    end
end

function M:ApplyRing()
    local db = self.db
    local want = self:IsEnabled() and db.cursorRing
    listen(want)
    if not want then
        if ring then ring:Hide(); trail.frame:Hide() end
        return
    end
    if not ring then
        ring = CreateFrame("Frame", nil, UIParent)
        ring:SetFrameStrata("TOOLTIP")
        ring.body = M.BuildCursor(ring)
        ring:SetScript("OnUpdate", onUpdate)
        local holder = CreateFrame("Frame", nil, UIParent)
        holder:SetFrameStrata("TOOLTIP")
        trail = lights(holder)
        trail.frame = holder
    end
    self:StyleCursor(ring.body)
    local r, g, b = Skin:SpecColor(db.ringColor, "accent.primary")
    for i = 1, TRAIL do
        trail[i]:SetVertexColor(r, g, b)
        trail[i]:SetSize(db.ringSize * 0.6, db.ringSize * 0.6)
    end
    ring:Show()
end
function M.CursorRing() return ring end -- (for the tests)

-- The sample: the cooldown two thirds round, a cast half done.
function M.SampleCursor(f)
    f.gcd:SetCooldown(GetTime() - 66, 100)
    f.cast:SetCooldown(GetTime() - 50, 100)
    f.gcd:Pause(); f.cast:Pause()
end
