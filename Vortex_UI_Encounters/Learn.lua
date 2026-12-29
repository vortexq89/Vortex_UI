-- © 2026 VortexQ8. Vortex UI. All rights reserved.
local _, ns = ...
local L, Secret = ns.L, ns.Secret
local M = ns:GetModule("Encounters")

--[[ Boss timers that Vortex learns by itself, for a game without a boss timeline (WoW Forever).
    Every pull is watched: what the bosses cast and when. From the second pull on the bars say what comes next: an ability's first
    cast after the pull, and the next one after each cast. Nothing is shipped and nothing is taken from another boss mod; what
    stands on a bar is what happened in your own pulls, and it gets better with each of them.
    Only casts of enemies the game lets an addon read are used (a secret spell is skipped), nothing of the combat log, and an
    ability that comes at no regular time gets no bar rather than a wrong one.

    global.learned = { [encounterID] = { name, pulls, spells = { [spellID] = { first = { s, … }, gaps = { s, … } } } } }:
    the last times each, whole tenths of a second. ]]
local Learn = {}
M.Learn = Learn

local KEEP = 9        -- the last times kept of each kind
local SHORTEST = 20   -- a pull shorter than this says nothing
local OFTEN = 8       -- what a boss casts more often than this is no event
local LONGEST = 240   -- and a gap longer than this is another phase

function Learn:Active()
    return M.active and not M:HasFeature("timeline") and M.db.learn.enabled and not M:BossMod()
end
local function store()
    local g = M.global
    if type(g.learned) ~= "table" then g.learned = {} end
    return g.learned
end
Learn.Store = store

-- The middle of what was seen, and how far the seen ones lie apart (without the strangest one when there are enough).
function Learn.Middle(list)
    local n = #list
    if n == 0 then return end
    local t = {}
    for i = 1, n do t[i] = list[i] end
    table.sort(t)
    local from, to = 1, n
    if n >= 5 then
        if t[n] - t[math.ceil(n / 2)] > t[math.ceil(n / 2)] - t[1] then to = n - 1 else from = 2 end
    end
    return t[from + math.floor((to - from) / 2)], t[to] - t[from]
end
-- Close enough together to be worth a bar: within a quarter of the time, six seconds at most, two at least.
function Learn.Steady(middle, spread) return spread <= math.max(2, math.min(6, middle * 0.25)) end

local function keep(list, seconds)
    list[#list + 1] = math.floor(seconds * 10 + 0.5) / 10
    if #list > KEEP then table.remove(list, 1) end
end

---------------------------------------------------------------- one pull
local pull -- { id, name, at, known, last = { [spell] = time }, first = …, gaps = …, count = …, seen = { [castGUID] = true } }

local function barKey(spell) return "learn" .. spell end
local function nameOf(spell)
    local own = M.db.timeline.names[spell]
    if own and own ~= "" then return own end
    local name = C_Spell.GetSpellName(spell)
    return type(name) == "string" and not Secret.IsSecret(name) and name or ("#" .. spell)
end
Learn.NameOf = nameOf

-- A bar for the next cast of a spell, seconds from now.
local function expect(spell, seconds, count)
    local choice = M:AbilityChoice(spell)
    if choice == "hide" or seconds < 1 then return end
    local label = nameOf(spell)
    if count > 1 then label = L.ENC_LEARN_COUNT:format(label, count) end
    M.Bars:StartTimer(barKey(spell), label, seconds, seconds, C_Spell.GetSpellTexture(spell),
        { spell = spell, emph = choice == "emph" or choice == "count", count = choice == "count" })
end

local listen -- (below: casts are only heard while a pull runs)
function Learn:Begin(id, name)
    listen(true)
    pull = { id = id, name = name, at = GetTime(), last = {}, first = {}, gaps = {}, count = {}, seen = {} }
    pull.known = store()[id]
    for spell, e in pairs(pull.known and pull.known.spells or {}) do
        local middle, spread = Learn.Middle(e.first)
        if middle and middle > 3 and Learn.Steady(middle, spread) then expect(spell, middle, 1) end
    end
end

-- A cast of a boss: remember when, say when the next one is due.
function Learn:Cast(spell)
    if not pull then return end
    local now = GetTime()
    local last = pull.last[spell]
    if last and now - last < 1.5 then return end -- (the start and the end of one cast, or two of them casting together)
    if last then
        pull.gaps[spell] = pull.gaps[spell] or {}
        if now - last <= LONGEST then keep(pull.gaps[spell], now - last) end
    else
        pull.first[spell] = now - pull.at
    end
    pull.last[spell] = now
    pull.count[spell] = (pull.count[spell] or 0) + 1
    M.Bars:StopTimer(barKey(spell))
    if M:AbilityChoice(spell) == "sound" then PlaySound(SOUNDKIT.RAID_WARNING, "Master") end
    -- what earlier pulls say, and what this one has shown already
    local all, e = {}, pull.known and pull.known.spells[spell]
    for _, s in ipairs(e and e.gaps or {}) do all[#all + 1] = s end
    for _, s in ipairs(pull.gaps[spell] or {}) do all[#all + 1] = s end
    local middle, spread = Learn.Middle(all)
    if middle and middle >= OFTEN and Learn.Steady(middle, spread) then expect(spell, middle, pull.count[spell] + 1) end
end

function Learn:End()
    local p = pull
    pull = nil
    listen(false)
    if not p then return end
    for spell in pairs(p.last) do M.Bars:StopTimer(barKey(spell)) end
    for spell in pairs(p.known and p.known.spells or {}) do M.Bars:StopTimer(barKey(spell)) end
    if GetTime() - p.at < SHORTEST or not next(p.first) then return end
    local all = store()
    local boss = all[p.id] or { spells = {}, pulls = 0 }
    all[p.id] = boss
    boss.name, boss.pulls = p.name, boss.pulls + 1
    for spell, first in pairs(p.first) do
        local e = boss.spells[spell] or { first = {}, gaps = {} }
        boss.spells[spell] = e
        keep(e.first, first)
        for _, s in ipairs(p.gaps[spell] or {}) do keep(e.gaps, s) end
    end
end

---------------------------------------------------------------- what a list shows
-- { { spell, first, gap } }: what is known about a boss, by the time it first comes. first, gap: nil when it varies.
function Learn.Abilities(id)
    local out = {}
    for spell, e in pairs(store()[id] and store()[id].spells or {}) do
        local first, wide = Learn.Middle(e.first)
        local gap, apart = Learn.Middle(e.gaps)
        out[#out + 1] = { spell = spell, at = first or 999, first = first and Learn.Steady(first, wide) and first or nil,
            gap = gap and Learn.Steady(gap, apart) and gap or nil, often = gap ~= nil and gap < OFTEN }
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.spell < b.spell end)
    return out
end
function Learn.Forget(id) store()[id] = nil end

---------------------------------------------------------------- events
local function isBoss(unit)
    if unit:find("^boss%d") then return true end
    -- (a boss without a frame of its own: the strong enemy you target or see a nameplate of)
    if unit ~= "target" and not unit:find("^nameplate%d") then return false end
    local class = UnitClassification(unit)
    return UnitCanAttack("player", unit) and not Secret.IsSecret(class) and (class == "worldboss" or class == "rareelite"
        or class == "elite" and (UnitLevel(unit) or 0) < 0)
end
local function onCast(_, _, unit, cast, spell)
    if not pull or type(unit) ~= "string" or Secret.IsSecret(spell) or type(spell) ~= "number" or not isBoss(unit) then return end
    if cast and not Secret.IsSecret(cast) then
        if pull.seen[cast] then return end -- (the same cast through another unit, or its end)
        pull.seen[cast] = true
    end
    Learn:Cast(spell)
end

local CASTS, ears = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED" }, {}
function listen(on)
    for _, event in ipairs(CASTS) do
        if on then ns.Events:On(event, ears, onCast) else ns.Events:Off(event, ears) end
    end
end

function Learn:Enable()
    ns.Events:OffAll(Learn)
    if not self:Active() then return end
    local E = ns.Events
    E:On("ENCOUNTER_START", Learn, function(_, _, id, name) Learn:Begin(id, name) end)
    E:On("ENCOUNTER_END", Learn, function() Learn:End() end)
    E:On("PLAYER_ENTERING_WORLD", Learn, function() if pull then pull = nil; listen(false) end end)
end
function Learn:Disable()
    ns.Events:OffAll(Learn)
    self:End()
end
