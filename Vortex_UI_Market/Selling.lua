local _, ns = ...
local L = ns.L
local M = ns:GetModule("Market")

--[[ What your bags are worth: everything in them the auction house takes, the most valuable first. A click puts it into the
    game's own sell page; you set nothing you do not want and press Post yourself. A merchant paying more than the auction house
    after its cut, and a price far away from what the item usually costs, are said in the row and under the list. ]]
local CUT = 0.95
local FAR_LOW, FAR_HIGH = 0.5, 2 -- a price under half or over twice the usual one

-- { id, link, count, each (or nil), total, merchant, loc }: one entry for each kind, sorted by what it brings.
function M.BagWorth()
    local by, out = {}, {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and not info.isBound and not info.isLocked then
                local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
                if C_AuctionHouse.IsSellItemValid(loc, false) then
                    local key = M.KeysOf(info.hyperlink) or info.hyperlink
                    local e = by[key]
                    if not e then
                        local price = M.Price(info.hyperlink)
                        e = { id = info.itemID, link = info.hyperlink, icon = info.iconFileID, count = 0, loc = loc,
                            each = price and price.price,
                            merchant = select(11, C_Item.GetItemInfo(info.hyperlink)) or 0 }
                        by[key] = e
                        out[#out + 1] = e
                    end
                    e.count = e.count + (info.stackCount or 1)
                end
            end
        end
    end
    for _, e in ipairs(out) do
        e.total = (e.each or 0) * e.count
        e.better = e.merchant > 0 and e.each and e.merchant >= e.each * CUT or false
    end
    table.sort(out, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.id < b.id
    end)
    return out
end

-- What is odd about a price: "merchant" | "low" | "high" | nil.
-- What the bags would bring at the auction house, by the prices known now, and how many kinds of things have one.
function M.BagsTotal()
    local sum, kinds, seen = 0, 0, {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local price = info and not info.isBound and info.hyperlink and M.Price(info.hyperlink)
            if price then
                sum = sum + price.price * (info.stackCount or 1)
                if not seen[info.itemID] then seen[info.itemID], kinds = true, kinds + 1 end
            end
        end
    end
    return math.floor(sum * CUT), kinds
end

function M.PriceWarning(price, merchant, usual)
    if not price or price <= 0 then return end
    if (merchant or 0) > 0 and price * CUT <= merchant then return "merchant" end
    if (usual or 0) > 0 then
        if price < usual * FAR_LOW then return "low" end
        if price > usual * FAR_HIGH then return "high" end
    end
end

-- The item in the game's sell page and the price that stands there.
local function posting()
    local ah = _G.AuctionHouseFrame
    for _, name in ipairs({ "CommoditiesSellFrame", "ItemSellFrame" }) do
        local f = ah and ah[name]
        local loc = f and f:IsShown() and f:GetItem()
        if loc and loc:IsValid() then return C_Item.GetItemLink(loc), f.PriceInput and f.PriceInput:GetAmount() end
    end
end
local SAID = { merchant = L.MARKET_WARN_MERCHANT, low = L.MARKET_WARN_LOW, high = L.MARKET_WARN_HIGH }

M.PAGES.sell = { title = L.MARKET_SELL, empty = L.MARKET_SELL_EMPTY, fill = function(rows)
    local sum = 0
    for _, e in ipairs(M.BagWorth()) do
        sum = sum + e.total
        rows[#rows + 1] = { id = e.id, link = e.link, icon = e.icon, count = e.count, loc = e.loc,
            right = e.each and M.Money(e.total) or "",
            below = e.better and L.MARKET_SELL_MERCHANT:format(M.Money(e.merchant))
                or e.each and (e.count > 1 and L.MARKET_SELL_EACH:format(M.Money(e.each)) or L.MARKET_SELL_ONE) or L.MARKET_UNKNOWN,
            token = e.better and "state.warning" or "text.muted" }
    end
    M.bagSum = sum
end, pick = function(row)
    if row.loc:IsValid() then AuctionHouseFrame:SetPostItem(row.loc) end
end, foot = function()
    local link, price = posting()
    if link then
        local e = M.Price(link)
        local odd = M.PriceWarning(price, select(11, C_Item.GetItemInfo(link)), e and e.average)
        if odd then return SAID[odd], false end
        if e then return L.MARKET_SELL_USUAL:format(M.Money(e.average)), false end
    end
    return L.MARKET_SELL_SUM:format(M.Money(M.bagSum or 0)), false
end, click = function() end }

local hooked
function M.StartSelling()
    if hooked then return end
    ns.Events:On("AUCTION_HOUSE_SHOW", M.PAGES.sell, function()
        if hooked then return end
        hooked = true
        -- the line under the list follows the price you type
        for _, name in ipairs({ "CommoditiesSellFrame", "ItemSellFrame" }) do
            ns.Hook(AuctionHouseFrame[name], "UpdatePostState", M.RefreshPanel)
        end
    end)
end
