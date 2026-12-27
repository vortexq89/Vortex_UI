local _, ns = ...
local L, Skin = ns.L, ns.Skin
local M = ns.modules.Quality

--[[ Raid cooldowns (retail): the group's battle resurrections and Bloodlust, two icons side by side.
    Battle res     the charges a boss fight or a key gives the whole group. Rebirth answers with them for every class while they
                   exist; the number goes straight into the text and the recharge into the sweep, so both work while the game
                   keeps cooldowns to itself.
    Bloodlust      full colour: ready. While one runs, its time; afterwards grey with the time until the next is allowed. The
                   game's aura container finds both (UI/Auras/Set.lua), so it goes on in fights. ]]
local OWNER = {}
local REBIRTH = 20484 -- spellIDs: Rebirth
local HASTE = { 2825, 32182, 80353, 390386, -- spellIDs(retail): Bloodlust, Heroism, Time Warp, Fury of the Aspects
    264667, 466904, -- spellIDs(retail): Primal Rage, Harrier's Cry
    178207, 230935, 256740, -- spellIDs(retail): Drums of Fury, Drums of the Mountain, Drums of the Maelstrom
    309658, 381301, 444257 } -- spellIDs(retail): Drums of Deathly Ferocity, Feral Hide Drums, Thunderous Drums
local SATED = { 57723, 57724, 80354, 95809, -- spellIDs(retail): Exhaustion, Sated, Temporal Displacement, Insanity
    160455, 264689, 390435 } -- spellIDs(retail): Fatigued, Fatigued, Exhaustion
local box, set, ticker

local function idSet(list)
    local out = {}
    for _, id in ipairs(list) do out[id] = true end
    return out
end
local HASTE_IDS, SATED_IDS = idSet(HASTE), idSet(SATED)

---------------------------------------------------------------- how it looks
local function icon(parent, spell)
    local f = CreateFrame("Frame", nil, parent)
    f.Icon = f:CreateTexture(nil, "ARTWORK")
    f.Icon:SetAllPoints()
    f.Icon:SetTexture(C_Spell.GetSpellTexture(spell))
    f.Cooldown = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.Cooldown:SetAllPoints()
    f.Cooldown:SetDrawEdge(false)
    f.Cooldown:SetHideCountdownNumbers(true)
    f.over = CreateFrame("Frame", nil, f)
    f.over:SetAllPoints()
    f.over:SetFrameLevel(f.Cooldown:GetFrameLevel() + 1)
    f.text = f.over:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    return f
end

local function styleIcon(f, d)
    f:SetSize(d.size, d.size)
    Skin:IconFrame(f, f.Icon, d.border, 0.08)
    Skin:TextSpec(f.text, d.text, "number", "text.primary")
    f.text:ClearAllPoints()
    f.text:SetPoint("BOTTOM", 0, 2)
end

local function build(parent, name)
    local f = CreateFrame("Frame", name, parent)
    f.res, f.haste = icon(f, REBIRTH), icon(f, HASTE[1])
    return f
end

-- all: the sample on the page shows both, whichever is on
function M:StyleRaid(f, all)
    local d, x = self.db.raid, 0
    for _, part in ipairs({ { f.res, d.battleRes }, { f.haste, d.lust } }) do
        styleIcon(part[1], d)
        part[1]:ClearAllPoints()
        part[1]:SetPoint("LEFT", x, 0)
        local on = all or part[2]
        part[1]:SetShown(on)
        if on then x = x + d.size + d.spacing end
    end
    f:SetSize(math.max(d.size, x - d.spacing), d.size)
end

-- A button of the aura container over the Bloodlust icon.
local Look = {}
function Look.Paint(owner, b, s)
    if not b.Cooldown or not b.time then
        b.Icon = b.bare or b:CreateTexture(nil, "ARTWORK")
        b.Icon:ClearAllPoints(); b.Icon:SetAllPoints()
        b.Cooldown = b.Cooldown or CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        b.Cooldown:SetAllPoints()
        b.Cooldown:SetHideCountdownNumbers(true)
        b.Cooldown:SetDrawEdge(false)
        b.lid = CreateFrame("Frame", nil, b)
        b.lid:SetAllPoints()
        b.time = b.lid:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    end
    local d = M.db.raid
    b:SetFrameLevel(owner.owner:GetFrameLevel() + 4 + 4 * s.over)
    b.lid:SetFrameLevel(b:GetFrameLevel() + 2)
    b:ClearAllPoints()
    b:SetAllPoints(owner.health)
    b.Icon:SetDesaturated(s.over == 0)
    Skin:IconFrame(b, b.Icon, d.border, 0.08)
    Skin:TextSpec(b.time, d.text, "number", s.over == 0 and "state.danger" or "state.success")
    b.time:ClearAllPoints()
    b.time:SetPoint("BOTTOM", 0, 2)
end
function Look.Hook(b)
    b:SetIcon(b.Icon)
    b:SetDurationCooldown(b.Cooldown)
    ns.AuraTime.Hook(b, b.time)
    b:EnableMouse(false)
end
function Look.Fill() end

local SPOTS = { { ids = SATED_IDS, filter = "HARMFUL", over = 0, style = "icon", look = Look },
    { ids = HASTE_IDS, filter = "HELPFUL", over = 1, style = "icon", look = Look } }

---------------------------------------------------------------- what it says
-- { count, active, duration } of the group's battle resurrections, or nil where the game keeps no count.
local function charges()
    local info = C_Spell.GetSpellCharges(REBIRTH)
    if not info then return nil end
    return info.currentCharges, info.isActive and C_Spell.GetSpellChargeDuration(REBIRTH) or nil
end

local function paintRes()
    local f = box.res
    local count, recharge = charges()
    local known = not ns.Secret.IsSecret(count)
    f.text:SetText((known and count == nil) and "–" or count)
    f.Icon:SetDesaturated(known and (count or 0) == 0)
    if recharge then f.Cooldown:SetCooldownFromDurationObject(recharge) else f.Cooldown:Clear() end
end

-- The sample on the page, in Layout mode and in "Show on screen": two resurrections left, Bloodlust not ready yet.
function M:SampleRaid(f)
    f.res.text:SetText(2)
    f.res.Icon:SetDesaturated(false)
    f.res.Cooldown:SetCooldown(GetTime() - 40, 90)
    f.haste.text:SetText("6m")
    f.haste.Icon:SetDesaturated(true)
    f.haste.Cooldown:SetCooldown(GetTime() - 260, 600)
end
function M.BuildRaid(parent) return build(parent) end

local PLACES = { always = function() return true end, instances = function() return (IsInInstance()) end,
    combat = function() return InCombatLockdown() end }

function M:ApplyRaid()
    local d = self.db.raid
    local sample = self:ShowsSamples()
    local want = self:IsEnabled() and ns:Supports("raidCooldowns") and (d.battleRes or d.lust)
        and (sample or PLACES[d.where]())
    if not want then
        if box then box:Hide(); set:SetUnit(nil) end
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    if not box then
        box = build(UIParent, "VortexUI_RaidCooldowns")
        set = ns.AuraSet.New(box, box.haste)
        self:Movable("quality.raid", box, L.QUALITY_RAID, "raid", function() M:ApplyRaid() end)
    end
    self:StyleRaid(box)
    self.Put(box, d)
    box:Show()
    box.haste.text:SetText("")
    box.haste.Cooldown:Clear()
    box.haste.Icon:SetDesaturated(false)
    if sample then
        set:SetUnit(nil)
        self:SampleRaid(box)
        return
    end
    if d.lust then
        if box.styled ~= d.size then box.styled = d.size; box.spots = { SPOTS[1], SPOTS[2] } end -- (a new size: painted anew)
        set:Layout(box.spots, nil, nil)
        set:SetUnit("player", "player")
    else set:SetUnit(nil) end
    if d.battleRes then
        paintRes()
        ticker = ticker or C_Timer.NewTicker(1, function() ns.SafeCall(paintRes) end)
    elseif ticker then ticker:Cancel(); ticker = nil end
end

function M:SetupRaid()
    if not ns:Supports("raidCooldowns") then return end
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "CHALLENGE_MODE_START",
        "ENCOUNTER_START", "ENCOUNTER_END" }) do
        ns.Events:On(e, OWNER, function() M:ApplyRaid() end)
    end
end
