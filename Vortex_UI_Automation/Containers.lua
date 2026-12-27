local _, ns = ...
local M = ns:GetModule("Automation")

--[[ Containers that open by themselves: caches, bags and clams you loot are opened one after another, outside fights, while no
    window is open that would take the item (merchant, bank, mail, trade, auction house) and while there is room. The game says
    itself what holds loot; what is locked waits for its key. ]]
local OWNER = {}
local ROOM, PAUSE = 4, 0.6 -- free slots to keep, seconds between two
local busy, asked = {}, nil -- asked: when the next look into the bags was asked for

local function free()
    local n = 0
    for bag = BACKPACK_CONTAINER, NUM_BAG_SLOTS do
        local slots, family = C_Container.GetContainerNumFreeSlots(bag)
        if family == 0 then n = n + slots end
    end
    return n
end

function M.NextContainer()
    for bag = BACKPACK_CONTAINER, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.hasLoot and not info.isLocked then
                local tip = C_TooltipInfo.GetBagItem(bag, slot)
                local locked = false
                for _, line in ipairs(tip and tip.lines or {}) do locked = locked or line.leftText == LOCKED end
                if not locked then return bag, slot end
            end
        end
    end
end

local function mayOpen()
    return M:IsEnabled() and M.db.openContainers and not InCombatLockdown() and next(busy) == nil and not CursorHasItem()
        and not UnitIsDeadOrGhost("player") and not (LootFrame and LootFrame:IsShown()) and free() >= ROOM
end

local function step()
    asked = nil
    if not mayOpen() then return end
    local bag, slot = M.NextContainer()
    if bag then C_Container.UseContainerItem(bag, slot) end -- (the loot changes the bags, which asks for the next one)
end
local function soon()
    local now = GetTime()
    if asked and now - asked < 2 * PAUSE then return end
    asked = now
    C_Timer.After(PAUSE, function() ns.SafeCall(step) end)
end

function M:SetupContainers()
    ns.Events:On("BAG_UPDATE_DELAYED", OWNER, soon)
    ns.Events:On("LOOT_CLOSED", OWNER, soon)
    ns.Events:On("PLAYER_REGEN_ENABLED", OWNER, soon)
    ns.Events:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", OWNER, function(_, _, kind) busy[kind] = true end)
    ns.Events:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", OWNER, function(_, _, kind) busy[kind] = nil; soon() end)
end
