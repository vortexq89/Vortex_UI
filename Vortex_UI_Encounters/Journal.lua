-- © 2026 VortexQ8. Vortex UI. All rights reserved.
local _, ns = ...
local M = ns:GetModule("Encounters")

--[[ Boss modules: every raid and dungeon of every expansion, read from the
    game's Encounter Journal through the shared core reader ns.Journal (Core/Journal.lua), and per-ability
    choices for each boss: hide, emphasise, sound or count-in on the timeline bars (Bars.lua). Choices are
    stored per spell ID in timeline.abilities. What an ability is by itself (whose it is, how dangerous) is what
    the journal marks it with; nothing about a boss is shipped with Vortex. ]]

local J = ns.Journal

-- Option lists ({ value, label }) over the core reader.
function M.JournalTiers()
    local out = {}
    for _, t in ipairs(J.Tiers()) do out[#out + 1] = { value = t.tier, label = t.name } end
    return out
end
function M.JournalInstances(tier, raid)
    local out = {}
    if not tier then return out end
    for _, i in ipairs(J.Instances(raid, tier)) do out[#out + 1] = { value = i.id, label = i.name } end
    return out
end
function M.JournalBosses(instanceID)
    local out = {}
    if not instanceID then return out end
    for _, b in ipairs(J.Bosses(instanceID)) do out[#out + 1] = { value = b.id, label = b.name } end
    return out
end
-- The journal's own words for an ability's marks ("Tank Alert, Deadly"), for the list of a boss's abilities.
local function markWords(marks)
    local words = {}
    for _, n in ipairs(marks and marks.numbers or {}) do
        local word = _G["ENCOUNTER_JOURNAL_SECTION_FLAG" .. n]
        if type(word) == "string" and word ~= "" then words[#words + 1] = word end
    end
    return words[1] and table.concat(words, ", ") or nil
end
function M.BossAbilities(encounterID)
    local out = {}
    if not encounterID then return out end
    local marks = J.SpellMarks(encounterID)
    for _, a in ipairs(J.Abilities(encounterID)) do
        local words = markWords(marks[a.spellID])
        out[#out + 1] = { value = a.spellID, label = words and ("%s (%s)"):format(a.name, words) or a.name }
    end
    return out
end

--[[ What the journal says about a spell of the dungeon or raid you are in: { roles = { TANK = true, … } or nil for
    everyone, default = "emph" for what it calls deadly }. Read boss by boss ahead of time after you walk in
    (ns.Spread), and at once when a bar asks before that is done. ]]
local ROLE = { tank = "TANK", healer = "HEALER", damage = "DAMAGER" }
local known, knownFor, bossesRead = {}, nil, {}
local function entry(marks)
    local roles, n = {}, 0
    for mark, role in pairs(ROLE) do if marks[mark] then roles[role] = true; n = n + 1 end end
    return { roles = n > 0 and n < 3 and roles or nil, default = marks.deadly and "emph" or nil }
end
local function readJournal(ahead)
    local here = J.InstanceHere()
    if here ~= knownFor then known, knownFor, bossesRead = {}, here, {} end
    if not here then return end
    for _, boss in ipairs(J.Bosses(here)) do
        if not bossesRead[boss.id] then
            bossesRead[boss.id] = true
            for spell, marks in pairs(J.SpellMarks(boss.id)) do known[spell] = entry(marks) end
            if ahead then
                ns.Pause()
                if knownFor ~= here then return end -- (walked out meanwhile)
            end
        end
    end
end
M.ReadJournal = readJournal
-- (ahead of the first pull, where bars will ask: a game with the timeline, inside a dungeon or raid)
local ahead = {}
ns.Events:On("PLAYER_ENTERING_WORLD", ahead, function()
    if M.active and ns:Supports("encounterTimeline") and J.InstanceHere() then ns.Spread(readJournal, true) end
end)
local function dataFor(spellID)
    readJournal()
    return known[spellID]
end
function M.DataDefault(spellID)
    local a = dataFor(spellID)
    return a and a.default
end
-- "tank", "healer", "damage", two of them joined ("tank_healer"), or "all"
function M.DataRole(spellID)
    local a = dataFor(spellID)
    if not (a and a.roles) then return a and "all" or nil end
    local out = {}
    for _, mark in ipairs({ "tank", "healer", "damage" }) do if a.roles[ROLE[mark]] then out[#out + 1] = mark end end
    return table.concat(out, "_")
end

-- Your current role ("TANK" / "HEALER" / "DAMAGER"), from your spec, else the group role; nil when unknown.
local function myRole()
    local r = ns.Util.PlayerRole() or UnitGroupRolesAssigned("player")
    if r == "NONE" then return nil end
    return r
end
M.MyRole = myRole

-- True when the journal marks the ability for roles and yours is not among them.
function M.ForOtherRole(spellID)
    local a, r = dataFor(spellID), myRole()
    return a ~= nil and a.roles ~= nil and r ~= nil and not a.roles[r]
end

M.CHOICES = { default = true, hide = true, emph = true, sound = true, count = true }
function M:SetAbilityChoice(spellID, what)
    if type(spellID) ~= "number" or not M.CHOICES[what] then return false end
    local t = self.db.timeline
    t.abilities = type(t.abilities) == "table" and t.abilities or {}
    t.abilities[spellID] = what ~= "default" and what or nil
    return true
end
function M:SetAbilityName(spellID, name)
    name = tostring(name or ""):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 40)
    self.db.timeline.names[spellID] = name ~= "" and name or nil
end
-- One boss's abilities for the browser: the journal's own, and what your pulls have shown (Learn.lua) with its times.
-- { { spell, name, words (the journal's marks), first, gap, often } }
function M.BossSheet(encounterID)
    local out, at = {}, {}
    local marks = J.SpellMarks(encounterID)
    for _, a in ipairs(J.Abilities(encounterID)) do
        out[#out + 1] = { spell = a.spellID, name = a.name, words = markWords(marks[a.spellID]) }
        at[a.spellID] = out[#out]
    end
    local fight = select(7, EJ_GetEncounterInfo(encounterID))
    local book = type(fight) == "number" and M.Learn.Store()[fight]
    if book then
        for _, l in ipairs(M.Learn.Abilities(fight)) do
            local row = at[l.spell]
            if not row then row = { spell = l.spell, name = M.Learn.NameOf(l.spell) }; out[#out + 1] = row end
            row.first, row.gap, row.often, row.seen = l.first, l.gap, l.often, true
        end
    end
    return out, book and fight or nil, book and book.pulls or 0
end
function M:AbilityChoice(spellID)
    local t = self.db.timeline.abilities
    return type(t) == "table" and t[spellID] or "default"
end
