local _, ns = ...
local Secret = ns.Secret
local M = ns:GetModule("CombatText")

--[[ Whose hit was that? The game tells what a unit takes, not from whom. What it does tell is everything you and your pet cast,
    and on WoW Forever each swing of your weapons. So a hit on your target is matched to those by time and by its school:
      a swing a moment ago and a physical hit         a white hit of yours
      a cast a moment ago whose spell hits like that  that spell
      the school of a spell you put on it before      that spell going on (damage over time)
    Which school a spell hits with is learned while nobody else is there to be mistaken for you, and kept only after several hits
    that agree. In a group a hit that fits nothing is somebody else's; alone all of it is yours. Nothing of the combat log is
    read and no amount is looked at (they may be secret). It is worked out, not known, and the page says so. ]]
local Mine = {}
M.Mine = Mine

local FLIGHT = 2.2    -- seconds a spell may take to arrive
local SWING = 0.35    -- a swing and its hit
local TICKS = 30      -- so long a spell you put on something may go on
local SURE = 3        -- hits that have to agree before a school counts as known
local PHYSICAL = 1
local GONE = 20       -- casts remembered

local casts, swings, ticking = {}, 0, {} -- { { id, icon, name, at, pet, hits } }, time of the last swing, [school] = cast
local schools = {}                       -- [spellID] = { [school] = hits seen alone }

function Mine.Reset() casts, swings, ticking, schools = {}, 0, {}, {} end

-- The school a spell hits with, when several hits agreed on it.
function Mine.SchoolOf(id)
    local seen, best, most, all = schools[id], nil, 0, 0
    for school, n in pairs(seen or {}) do
        all = all + n
        if n > most then best, most = school, n end
    end
    if most >= SURE and most >= all * 0.7 then return best end
end

function Mine.Cast(id, name, icon, pet, now)
    table.insert(casts, 1, { id = id, name = name, icon = icon, at = now, pet = pet, hits = 0 })
    casts[GONE + 1] = nil
end
function Mine.Swing(now) swings = now end

local function alone() return not IsInGroup() end

-- How well a cast explains a hit of this school now: higher is better, nil not at all.
local function fits(c, school, now)
    local age = now - c.at
    if age < 0 or age > FLIGHT then return end
    local known = Mine.SchoolOf(c.id)
    if known and known ~= school then return end
    return (known and 2 or 0) + (1 - age / FLIGHT) - c.hits * 0.1
end

--[[ A hit on your target. Returns kind, cast: "swing", "spell" or "tick" with the cast that made it (nil for a swing), or nil
    when it is not yours. ]]
function Mine.Match(school, now)
    if Secret.IsSecret(school) or type(school) ~= "number" then school = 0 end
    local best, score, near = nil, 0, 0
    for _, c in ipairs(casts) do
        if now - c.at <= FLIGHT then near = near + 1 end
        local s = fits(c, school, now)
        if s and s > score then best, score = c, s end
    end
    if school == PHYSICAL and now - swings <= SWING and (not best or Mine.SchoolOf(best.id) ~= PHYSICAL) then return "swing" end
    if best then
        best.hits = best.hits + 1
        if school > 0 then
            if alone() and near == 1 and best.hits <= 2 then -- (one cast, nobody else: this is what it does)
                local s = schools[best.id] or {}
                schools[best.id] = s
                s[school] = (s[school] or 0) + 1
            end
            ticking[school] = best
        end
        -- in a group a guess has to rest on something: the school is known, or it came at once
        if alone() or Mine.SchoolOf(best.id) or now - best.at < 0.6 then return "spell", best end
        return
    end
    local on = ticking[school]
    if on and now - on.at <= TICKS and school ~= PHYSICAL then return "tick", on end
    if alone() then return school == PHYSICAL and "swing" or "tick", on end
end

---------------------------------------------------------------- what you and your pet do
local ears = {}
function Mine.Listen(on)
    ns.Events:OffAll(ears)
    if not on then return end
    local function cast(_, _, unit, _, id)
        if id == nil or Secret.IsSecret(id) or type(id) ~= "number" then return end
        local name, icon = C_Spell.GetSpellName(id), C_Spell.GetSpellTexture(id)
        if Secret.IsSecret(name) or Secret.IsSecret(icon) then return end
        Mine.Cast(id, name, icon, unit == "pet", GetTime())
    end
    ns.Events:OnUnit("UNIT_SPELLCAST_SUCCEEDED", ears, cast, "player", "pet")
    ns.Events:On("PLAYER_TARGET_CHANGED", ears, function() wipe(ticking) end)
    if ns.flavor == "forever" then ns.Events:On("PLAYER_SWING", ears, function() Mine.Swing(GetTime()) end) end
end
