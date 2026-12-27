local _, ns = ...
local M = ns:GetModule("Automation")

--[[ VUI Hearth: a macro that takes you home with one of your hearthstone toys, another one each time you change zones. With Shift
    held it uses the Dalaran Hearthstone, with Ctrl the Garrison one. The list is every toy of 12.1.7 that casts the
    hearthstone's own effect (Toy, ItemEffect and SpellEffect tables); those you do not own or cannot use are passed over. ]]
local OWNER = {}
local STONE, DALARAN, GARRISON = 6948, 140192, 110560
local TOYS = { 54452, 64488, 93672, 142542, 162973, 163045, 165669, 165670, 165802, 166746, 166747, 168907, 172179, 180290,
    182773, 183716, 184353, 188952, 190196, 190237, 193588, 200630, 206195, 208704, 209035, 210455, 212337, 228940, 235016, 236687,
    245970, 246565, 257736, 263489, 263933, 265100, 281136, 281615, 288912 }

function M.HearthToys()
    local out = {}
    for _, id in ipairs(TOYS) do
        if PlayerHasToy(id) and C_ToyBox.IsToyUsable(id) then out[#out + 1] = id end
    end
    return out
end

function M.HearthMacro(home, dalaran, garrison)
    local use = {}
    if dalaran then use[#use + 1] = "[mod:shift] item:" .. DALARAN end
    if garrison then use[#use + 1] = "[mod:ctrl] item:" .. GARRISON end
    use[#use + 1] = "item:" .. home
    return "#showtooltip item:" .. home .. "\n/use " .. table.concat(use, "; ")
end

function M.HearthBody()
    local toys = M.HearthToys()
    return M.HearthMacro(toys[1] and toys[math.random(#toys)] or STONE, PlayerHasToy(DALARAN), PlayerHasToy(GARRISON))
end

-- Another toy for the macro, once you have it.
local function another()
    local index = GetMacroIndexByName("VUI Hearth")
    if index and index ~= 0 then EditMacro(index, nil, nil, M.HearthBody()) end
end

function M:SetupHearth()
    ns.Events:On("PLAYER_ENTERING_WORLD", OWNER, function()
        C_Timer.After(5, function() ns.Combat:Run("auto.hearth", another) end)
    end)
end
