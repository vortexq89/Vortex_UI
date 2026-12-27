local _, ns = ...

--[[ ns.Teleports: the dungeon teleports you have learned. No list is shipped: they are the known spells in your spellbook's
    flyouts, and one belongs to a dungeon when its description names the dungeon, so it works in every language. ]]
local T = {}
ns.Teleports = T

-- Every known flyout spell: { id, name, desc } (descriptions are plain spell text).
function T.Known()
    local out = {}
    if type(GetNumFlyouts) ~= "function" then return out end
    for i = 1, GetNumFlyouts() or 0 do
        local flyoutID = GetFlyoutID(i)
        local _, _, numSlots, known = GetFlyoutInfo(flyoutID)
        if known and type(numSlots) == "number" then
            for slot = 1, numSlots do
                local spellID, _, slotKnown, name = GetFlyoutSlotInfo(flyoutID, slot)
                if slotKnown and type(spellID) == "number" then
                    local desc = C_Spell.GetSpellDescription(spellID)
                    out[#out + 1] = { id = spellID, name = name, desc = type(desc) == "string" and desc or "" }
                end
            end
        end
    end
    return out
end

-- The teleport whose description names `place` (plain find, case-insensitive), or nil.
function T.For(place, spells)
    if type(place) ~= "string" or #place < 3 then return nil end
    local want = place:lower()
    for _, s in ipairs(spells) do
        if s.desc:lower():find(want, 1, true) then return s end
    end
    return nil
end
