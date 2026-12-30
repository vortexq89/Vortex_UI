-- © 2026 VortexQ8. Vortex UI. All rights reserved.
local _, ns = ...

--[[ ns.Journal: the one place Vortex reads the game's Encounter Journal (expansions, instances, bosses, the
    ability tree). Used by the journal window (Skins) and the boss modules (Encounters). Secret or missing names
    are skipped; everything is guarded so builds without the journal get empty lists. ]]
local J = {}
ns.Journal = J

local function plain(v) return v ~= nil and not (ns.Secret and ns.Secret.IsSecret(v)) end
function J.Has() return EJ_GetInstanceByIndex ~= nil and EJ_GetEncounterInfoByIndex ~= nil end

-- { { tier = i, name = "…" }, … }
function J.Tiers()
    local out = {}
    if not (EJ_GetNumTiers and EJ_GetTierInfo) then return out end
    for i = 1, tonumber(EJ_GetNumTiers()) or 0 do
        local name = EJ_GetTierInfo(i)
        if plain(name) then out[#out + 1] = { tier = i, name = tostring(name) } end
    end
    return out
end

-- Instances of the selected tier (or the given one): { { id, name }, … }
function J.Instances(isRaid, tier)
    local out = {}
    if not J.Has() then return out end
    if tier and EJ_SelectTier then EJ_SelectTier(tier) end
    for i = 1, 200 do
        local id, name = EJ_GetInstanceByIndex(i, isRaid and true or false)
        if not id then break end
        if plain(name) then out[#out + 1] = { id = id, name = tostring(name) } end
    end
    return out
end

--[[ Bosses of the given instance (or the selected one): { { id, name }, … }.
    The game's journal answers for the instance it has selected, on a difficulty that instance has (seen live, 28 Dec: named
    alone, a raid of an old expansion had no bosses). So an instance that comes back empty is selected for the question, and
    what the journal had before is put back; the game's own journal window keeps its instance in EncounterJournal.instanceID. ]]
local DIFFICULTIES = { 16, 15, 14, 17, 23, 2, 1, 8, 24, 33, 9, 4, 3, 6, 5, 7, 250, 220, 233, 242, 243 }
local function bossList(instanceID)
    local out = {}
    for i = 1, 40 do
        local name, _, id = EJ_GetEncounterInfoByIndex(i, instanceID)
        if not name then break end
        if plain(name) then out[#out + 1] = { id = id, name = tostring(name) } end
    end
    return out
end
-- Runs ask() with the journal on an instance, on the difficulty named or one the instance has, and puts back what it had.
local function onInstance(instanceID, wanted, ask)
    local window = _G.EncounterJournal
    local was = type(window) == "table" and window.instanceID or nil
    local difficulty = EJ_GetDifficulty and EJ_GetDifficulty()
    EJ_SelectInstance(instanceID)
    local valid, set = EJ_IsValidInstanceDifficulty, EJ_SetDifficulty
    if valid and set then
        if wanted and valid(wanted) then set(wanted)
        elseif not (difficulty and valid(difficulty)) then
            for _, d in ipairs(DIFFICULTIES) do
                if valid(d) then set(d) break end
            end
        end
    end
    local out = ask()
    if type(was) == "number" and was ~= instanceID then EJ_SelectInstance(was) end
    if difficulty and set and EJ_GetDifficulty() ~= difficulty then set(difficulty) end
    return out
end
function J.Bosses(instanceID)
    if not J.Has() then return {} end
    local out = bossList(instanceID)
    if out[1] or not (instanceID and EJ_SelectInstance) then return out end
    return onInstance(instanceID, nil, function() return bossList(instanceID) end)
end

-- The difficulties an instance has, hardest first: { { id, name }, … }
function J.Difficulties(instanceID)
    if not (J.Has() and EJ_IsValidInstanceDifficulty and instanceID) then return {} end
    return onInstance(instanceID, nil, function()
        local out = {}
        for _, d in ipairs(DIFFICULTIES) do
            local name = EJ_IsValidInstanceDifficulty(d) and GetDifficultyInfo(d)
            if plain(name) and name then out[#out + 1] = { id = d, name = tostring(name) } end
        end
        return out
    end)
end

-- What drops in an instance for a class and spec: { link, … }, and whether the game still loads some of it (it says so with
-- EJ_LOOT_DATA_RECIEVED). Not asked while the game's journal is open: the player is reading it.
function J.Loot(instanceID, difficulty, classID, specID)
    if not (J.Has() and EJ_GetNumLoot and C_EncounterJournal and C_EncounterJournal.GetLootInfoByIndex) then return {}, false end
    local window = _G.EncounterJournal
    if type(window) == "table" and window.IsShown and window:IsShown() then return nil, true end
    local missing = false
    local out = onInstance(instanceID, difficulty, function()
        local wasClass, wasSpec = EJ_GetLootFilter()
        local slot = C_EncounterJournal.GetSlotFilter()
        EJ_SetLootFilter(classID, specID)
        C_EncounterJournal.ResetSlotFilter()
        local list, seen = {}, {}
        for i = 1, tonumber(EJ_GetNumLoot()) or 0 do
            local info = C_EncounterJournal.GetLootInfoByIndex(i)
            local link = type(info) == "table" and info.link
            if link and plain(link) then
                if not seen[link] then seen[link] = true; list[#list + 1] = link end
            else
                missing = true
            end
        end
        EJ_SetLootFilter(wasClass, wasSpec)
        C_EncounterJournal.SetSlotFilter(slot)
        return list
    end)
    return out, missing
end

--[[ Walks the ability tree from rootID. visit(info, id, depth) returns true to descend into the children.
    Sections filtered out by the current difficulty are skipped, unless all is set. ]]
function J.Walk(rootID, visit, all)
    if not (C_EncounterJournal and C_EncounterJournal.GetSectionInfo) then return end
    local guard = 0
    local function walk(id, depth)
        while id and id > 0 and guard < 400 do
            guard = guard + 1
            local info = C_EncounterJournal.GetSectionInfo(id)
            if type(info) ~= "table" then return end
            if (all or not info.filteredByDifficulty) and visit(info, id, depth) then
                walk(tonumber(info.firstChildSectionID), depth + 1)
            end
            id = tonumber(info.siblingSectionID)
        end
    end
    walk(tonumber(rootID), 0)
end

function J.RootSection(encounterID)
    if not (EJ_GetEncounterInfo and encounterID) then return nil end
    return select(4, EJ_GetEncounterInfo(encounterID))
end

-- A boss's abilities that carry a spell ID, whole tree: { { spellID, name }, … }
function J.Abilities(encounterID)
    local out, seen = {}, {}
    J.Walk(J.RootSection(encounterID), function(info)
        local spell = tonumber(info.spellID)
        if spell and spell > 0 and not seen[spell] and plain(info.title) then
            seen[spell] = true
            out[#out + 1] = { spellID = spell, name = tostring(info.title) }
        end
        return true
    end)
    return out
end

--[[ The marks the journal sets beside an ability (the small icons after its name): the roles it is for, and what
    kind of danger it is. The numbers are the game's own (Enum.JournalEncounterIconFlags, a bit each; the journal
    answers with the bit's place). ]]
local MARKS = { tank = 0, damage = 1, healer = 2, deadly = 4, important = 5, interruptible = 6, enrage = 11 }
do
    local bits = Enum and Enum.JournalEncounterIconFlags
    local function place(flag)
        local n = 0
        while flag > 1 do flag, n = flag / 2, n + 1 end
        return n
    end
    for name, key in pairs({ tank = "Tank", damage = "Dps", healer = "Healer", deadly = "Deadly", important = "Important",
        interruptible = "Interruptible", enrage = "Enrage" }) do
        if bits and type(bits[key]) == "number" and bits[key] > 0 then MARKS[name] = place(bits[key]) end
    end
end
local NAMED = {}
for name, at in pairs(MARKS) do NAMED[at] = name end

-- { tank = true, deadly = true, … } for a section, or nil when it has no mark; numbers: the game's, in its order.
function J.Marks(sectionID)
    if not (C_EncounterJournal and C_EncounterJournal.GetSectionIconFlags and sectionID) then return nil end
    local flags = C_EncounterJournal.GetSectionIconFlags(sectionID)
    if type(flags) ~= "table" then return nil end
    local out
    for _, at in ipairs(flags) do
        if plain(at) and NAMED[at] then
            out = out or { numbers = {} }
            out[NAMED[at]] = true
            out.numbers[#out.numbers + 1] = at
        end
    end
    return out
end

-- A boss's abilities with their marks, on every difficulty: { [spellID] = marks }. A spell in two places has both marks.
function J.SpellMarks(encounterID)
    local out = {}
    J.Walk(J.RootSection(encounterID), function(info, id)
        local spell, marks = tonumber(info.spellID), J.Marks(id)
        if spell and spell > 0 and marks then
            local have = out[spell]
            if have then
                for k, v in pairs(marks) do if k ~= "numbers" then have[k] = v end end
                for _, n in ipairs(marks.numbers) do have.numbers[#have.numbers + 1] = n end
            else
                out[spell] = marks
            end
        end
        return true
    end, true)
    return out
end

-- The journal's instance for the dungeon or raid the player stands in, or nil.
function J.InstanceHere()
    if not (J.Has() and IsInInstance and GetInstanceInfo and C_EncounterJournal and C_EncounterJournal.GetInstanceForGameMap) then
        return nil
    end
    local inside, kind = IsInInstance()
    if not inside or (kind ~= "party" and kind ~= "raid" and kind ~= "scenario") then return nil end
    local map = select(8, GetInstanceInfo())
    local id = type(map) == "number" and C_EncounterJournal.GetInstanceForGameMap(map)
    return type(id) == "number" and id > 0 and id or nil
end
