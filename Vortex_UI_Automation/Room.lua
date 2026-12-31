local _, ns = ...
local L, W = ns.L, ns.Widgets
local M = ns.modules.Automation

--[[ Room in full bags: something did not fit (the game says "Inventory is full"), and there are grey items. A small window names
    the grey stack that is worth least, and your click destroys it. Only grey items, never what you marked "keep", and never one
    whose price the game has not told yet. "Not now" is quiet until there was room again. ]]
local GUARD = 0.5 -- seconds the button waits, so that a click meant for the game does not land on it
local win, quiet

local function free()
    local n = 0
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        local slots, family = C_Container.GetContainerNumFreeSlots(bag)
        if (family or 0) == 0 then n = n + (slots or 0) end -- (a quiver takes nothing else)
    end
    return n
end

-- The grey stack that is worth least: { bag, slot, itemID, link, icon, count, value }, or nil.
function M.RoomItem()
    local best
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.hyperlink and info.quality == Enum.ItemQuality.Poor and not info.isLocked and ns.Marks:IsJunk(info) then
                local price, count = select(11, C_Item.GetItemInfo(info.hyperlink)), info.stackCount or 1
                if price and (not best or price * count < best.value) then
                    best = { bag = bag, slot = slot, itemID = info.itemID, link = info.hyperlink, icon = info.iconFileID, count = count,
                        value = price * count }
                end
            end
        end
    end
    return best
end

-- Destroys that very stack, if it still lies where it lay. From a click only (the game asks for one).
function M.RoomDestroy(e)
    local info = e and not InCombatLockdown() and C_Container.GetContainerItemInfo(e.bag, e.slot)
    if not info or info.itemID ~= e.itemID or info.stackCount ~= e.count or info.isLocked or not ns.Marks:IsJunk(info) then return false end
    ClearCursor()
    C_Container.PickupContainerItem(e.bag, e.slot)
    local kind, id = GetCursorInfo()
    if kind ~= "item" or id ~= e.itemID then ClearCursor(); return false end
    DeleteCursorItem()
    ns:Print(L.ROOM_DONE:format(e.link))
    return true
end

local function build()
    win = W:Popup(L.ROOM, 340, 136, "items")
    win:ClearAllPoints()
    win:SetPoint("TOP", UIParent, "TOP", 0, -180)
    win.item = CreateFrame("Frame", nil, win)
    win.item:SetPoint("TOPLEFT", 16, -44); win.item:SetPoint("TOPRIGHT", -16, -44)
    win.item:SetHeight(32)
    win.picture = win.item:CreateTexture(nil, "ARTWORK")
    win.picture:SetSize(32, 32)
    win.picture:SetPoint("LEFT")
    win.name = W.Text(win.item, "body", "text.primary", "LEFT")
    win.name:SetPoint("TOPLEFT", win.picture, "TOPRIGHT", 8, -1); win.name:SetPoint("RIGHT")
    win.value = W.Text(win.item, "small", "text.secondary", "LEFT")
    win.value:SetPoint("BOTTOMLEFT", win.picture, "BOTTOMRIGHT", 8, 1)
    win.item:EnableMouse(true)
    ns.Script(win.item, "OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetBagItem(win.entry.bag, win.entry.slot)
        GameTooltip:Show()
    end)
    ns.Script(win.item, "OnLeave", function() GameTooltip:Hide() end)
    win.ok = W:Button(win, L.ROOM_DESTROY, "danger", "delete", 130)
    win.ok:SetPoint("BOTTOMRIGHT", -16, 14)
    win.ok.onClick = function()
        if GetTime() - win.at < GUARD then return end
        M.RoomDestroy(win.entry)
        win:Hide()
    end
    win.no = W:Button(win, L.ROOM_LATER, "secondary", nil, 110)
    win.no:SetPoint("RIGHT", win.ok, "LEFT", -8, 0)
    local function later() quiet = true; win:Hide() end
    win.no.onClick, win.close.onClick = later, later
end

-- Shows the window for the cheapest grey stack. false: there is none.
function M:ShowRoom()
    local e = M.RoomItem()
    if not e or InCombatLockdown() then return false end
    if not win then build() end
    win.entry, win.at = e, GetTime()
    win.title:SetText(free() == 0 and L.ROOM or L.JUNK)
    win.picture:SetTexture(e.icon)
    win.name:SetText(e.count > 1 and (e.link .. " x" .. e.count) or e.link)
    win.value:SetText(L.ROOM_VALUE:format(tostring(C_CurrencyInfo.GetCoinTextureString(e.value) or "")))
    win:Show()
    return true
end
function M:RoomWindow() return win end

local function offer()
    if quiet or not (M:IsEnabled() and M.db.makeRoom) or MerchantFrame and MerchantFrame:IsShown() then return end
    if win and win:IsShown() or free() > 0 then return end
    M:ShowRoom()
end

function M:SetupRoom()
    if self.roomHooked then return end
    self.roomHooked = true
    local owner, waiting = {}, false
    ns.Events:On("UI_ERROR_MESSAGE", owner, function(_, _, _, text)
        if ns.Secret.IsSecret(text) or text ~= ERR_INV_FULL then return end
        if InCombatLockdown() then waiting = true else offer() end
    end)
    ns.Events:On("PLAYER_REGEN_ENABLED", owner, function()
        if waiting then waiting = false; offer() end
    end)
    ns.Events:On("PLAYER_REGEN_DISABLED", owner, function() if win then win:Hide() end end)
    ns.Events:On("BAG_UPDATE_DELAYED", owner, function()
        local e = win and win:IsShown() and win.entry
        local info = e and C_Container.GetContainerItemInfo(e.bag, e.slot)
        if e and not (info and info.itemID == e.itemID and info.stackCount == e.count) then win:Hide() end -- (it moved)
        if quiet and free() > 0 then quiet = nil end
    end)
end
