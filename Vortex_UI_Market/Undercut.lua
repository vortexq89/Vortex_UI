local _, ns = ...
local L = ns.L
local M = ns:GetModule("Market")

--[[ Undercut: when you put an item in the auction house's sell page and the game's own search comes back, the price is set just
    under the lowest offer that is not yours (commodities by 1 copper, items by 1 silver, the smallest step each allows). You
    still press Post yourself.
    And the page "My auctions" of Victonator's panel: every auction of yours, which ones somebody undercut, and one button. Each
    click of YOURS does one step: it asks the auction house for the price of the next auction not looked at yet, or cancels the
    next undercut one (C_AuctionHouse.CancelAuction, which the game only allows from a click). Nothing runs on its own; the
    deposit is lost as with a normal cancel. ]]

-- Price under `lowest` for a kind ("commodity" | "item"); nil when there is nothing to undercut.
function M.UndercutPrice(lowest, kind)
    lowest = tonumber(lowest)
    if not lowest or lowest <= 0 then return nil end
    if kind == "item" then
        local p = math.floor((lowest - 100) / 100) * 100
        return p >= 100 and p or nil
    end
    return lowest > 1 and lowest - 1 or nil
end

local function setPrice(frame, copper)
    local input = frame and frame.PriceInput
    if copper and input and input.SetAmount then input:SetAmount(copper) end
end

local function sellFrame(name)
    local ah = _G.AuctionHouseFrame
    local f = ah and ah[name]
    return f and f:IsShown() and f or nil
end

M.lowestForeign = {} -- [itemID] = lowest price for one from someone else (this visit), false when there is none

-- Lowest price among results that are not yours; `get(i)` returns the i-th result info.
function M.LowestForeign(get, n, field)
    for i = 1, math.min(M.Count(n), 50) do
        local ok, info = pcall(get, i)
        if not (ok and info) then break end
        if not info.containsOwnerItem and not info.containsAccountItem then return info[field] end
    end
end

local function onCommodity(_, _, itemID)
    if not itemID then return end
    local function get(i) return C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i) end
    M.lowestForeign[itemID] = M.LowestForeign(get, C_AuctionHouse.GetNumCommoditySearchResults(itemID), "unitPrice") or false
    M.RefreshPanel()
    local f = M.db.undercut and sellFrame("CommoditiesSellFrame")
    local info = f and get(1)
    if info and not info.containsOwnerItem then setPrice(f, M.UndercutPrice(info.unitPrice, "commodity")) end
end

local function onItem(_, _, itemKey)
    if not (itemKey and itemKey.itemID) then return end
    local function get(i) return C_AuctionHouse.GetItemSearchResultInfo(itemKey, i) end
    M.lowestForeign[itemKey.itemID] = M.LowestForeign(get, C_AuctionHouse.GetNumItemSearchResults(itemKey), "buyoutAmount") or false
    M.RefreshPanel()
    local f = M.db.undercut and sellFrame("ItemSellFrame")
    local info = f and get(1)
    if info and not info.containsOwnerItem then setPrice(f, M.UndercutPrice(info.buyoutAmount, "item")) end
end

---------------------------------------------------------------- your auctions
-- owned: { { auctionID, itemID, price, active } }; lowest: [itemID] = price | false (checked, none).
-- Returns the undercut auction IDs and the owned rows still to check.
function M.CancelPlan(owned, lowest)
    local cancel, check, seen = {}, {}, {}
    for _, a in ipairs(owned or {}) do
        if a.active and a.itemID and a.price then
            local low = lowest[a.itemID]
            if low == nil then
                if not seen[a.itemID] then seen[a.itemID] = true; check[#check + 1] = a end
            elseif low and low < a.price then
                cancel[#cancel + 1] = a.auctionID
            end
        end
    end
    return cancel, check
end

function M:OwnedRows()
    local rows = {}
    for i = 1, C_AuctionHouse.GetNumOwnedAuctions() or 0 do
        local info = C_AuctionHouse.GetOwnedAuctionInfo(i)
        if info and info.itemKey then
            rows[#rows + 1] = { auctionID = info.auctionID, itemID = info.itemKey.itemID, itemKey = info.itemKey, link = info.itemLink,
                count = info.quantity or 1, price = info.buyoutAmount or info.bidAmount, active = info.status == 0 }
        end
    end
    return rows
end

local plan
-- One step per click of the player.
function M.CancelStep()
    if not plan then return end
    local id = plan.cancel[1]
    if id then
        C_AuctionHouse.CancelAuction(id)
        table.remove(plan.cancel, 1)
        return "cancel", id
    end
    local row = plan.check[1]
    if row then
        C_AuctionHouse.SendSearchQuery(row.itemKey, {}, true)
        return "check", row.itemID
    end
end
function M.SetPlan(owned)
    local cancel, check = M.CancelPlan(owned, M.lowestForeign)
    plan = { cancel = cancel, check = check }
    return plan
end

M.PAGES.mine = { title = L.MARKET_MINE, empty = L.MARKET_MINE_EMPTY, fill = function(rows)
    local owned = M:OwnedRows()
    M.SetPlan(owned)
    for _, a in ipairs(owned) do
        if a.active then
            local low = M.lowestForeign[a.itemID]
            local state, token = L.MARKET_MINE_LOWEST, "state.success"
            if low == nil then state, token = L.MARKET_MINE_UNSEEN, "text.muted"
            elseif low and a.price and low < a.price then state, token = L.MARKET_MINE_UNDER:format(M.Money(low)), "state.danger" end
            rows[#rows + 1] = { id = a.itemID, link = a.link, count = a.count, right = a.price and M.Money(a.price) or "",
                below = state, token = token }
        end
    end
end, foot = function()
    if #plan.cancel > 0 then return L.AUTO_UNDERCUT_CANCEL:format(#plan.cancel), true end
    if #plan.check > 0 then return L.AUTO_UNDERCUT_CHECK:format(#plan.check), true end
    return L.AUTO_UNDERCUT_NONE, false
end, click = function() M.CancelStep() end, footTip = L.AUTO_UNDERCUT_CANCEL_TIP }

function M.StartUndercut()
    local E = ns.Events
    E:On("AUCTION_HOUSE_SHOW", M.PAGES.mine, function()
        wipe(M.lowestForeign)
        C_AuctionHouse.QueryOwnedAuctions({})
    end)
    E:On("OWNED_AUCTIONS_UPDATED", M.PAGES.mine, function() M.RefreshPanel() end)
    E:On("AUCTION_CANCELED", M.PAGES.mine, function() M.RefreshPanel() end)
    E:On("COMMODITY_SEARCH_RESULTS_UPDATED", M.PAGES.mine, onCommodity)
    E:On("ITEM_SEARCH_RESULTS_UPDATED", M.PAGES.mine, onItem)
end
function M.StopUndercut() ns.Events:OffAll(M.PAGES.mine) end
