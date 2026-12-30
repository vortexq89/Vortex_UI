local _, ns = ...
local L = ns.L
local M = ns:GetModule("Automation")

--[[ Restock at a merchant: items you always want to have with you, each with how many ("3371=20, 17031=40"). A merchant who sells
    one fills your bags up to that number, and nothing more. What it costs is said in the chat; money you do not have, and items
    sold for a currency, are left alone. The list is filled at a merchant too: Alt+click an item, give a number, "Always have it". ]]

function M.RestockRead(text)
    local out = {}
    for id, n in tostring(text or ""):gmatch("(%d+)%s*=%s*(%d+)") do out[#out + 1] = { id = tonumber(id), want = tonumber(n) } end
    return out
end
function M.RestockWrite(list)
    local parts = {}
    for i, e in ipairs(list) do parts[i] = ("%d=%d"):format(e.id, e.want) end
    return table.concat(parts, ", ")
end

-- want 0 takes the item off the list.
function M:RestockSet(id, want)
    local list = M.RestockRead(self.db.restock)
    for i = #list, 1, -1 do if list[i].id == id then table.remove(list, i) end end
    if want > 0 then list[#list + 1] = { id = id, want = want } end
    ns.DB:Set(self, "restock", M.RestockWrite(list))
end
function M:RestockWants(id)
    for _, e in ipairs(M.RestockRead(self.db.restock)) do if e.id == id then return e.want end end
end

-- What this merchant sells of the list: { { index, id, need, price (of one) }, … }
function M:RestockPlan()
    local wants, out = {}, {}
    for _, e in ipairs(M.RestockRead(self.db.restock)) do wants[e.id] = e.want end
    if next(wants) == nil then return out end
    for index = 1, GetMerchantNumItems() do
        local id = GetMerchantItemID(index)
        local want = id and wants[id]
        local info = want and C_MerchantFrame.GetItemInfo(index)
        if info and info.isPurchasable ~= false and not info.hasExtendedCost then
            local need = want - C_Item.GetItemCount(id)
            if need > 0 then
                if (info.numAvailable or -1) >= 0 then need = math.min(need, info.numAvailable) end
                out[#out + 1] = { index = index, id = id, need = need, price = (info.price or 0) / math.max(1, info.stackCount or 1) }
                wants[id] = nil
            end
        end
    end
    return out
end

function M:Restock()
    if not (self:IsEnabled() and self.db.restockOn) or IsShiftKeyDown() then return 0 end
    local money, names, spent = GetMoney(), {}, 0
    for _, e in ipairs(self:RestockPlan()) do
        local n = M.BulkAffordable(e.need, e.price, 1, money)
        if n > 0 then
            for _, chunk in ipairs(M.BulkChunks(n, GetMerchantItemMaxStack(e.index))) do BuyMerchantItem(e.index, chunk) end
            local cost = math.ceil(n * e.price)
            money, spent = money - cost, spent + cost
            names[#names + 1] = ("%dx %s"):format(n, C_Item.GetItemNameByID(e.id) or ("#" .. e.id))
        end
    end
    if #names > 0 then ns:Print(L.AUTO_RESTOCK_DONE:format(table.concat(names, ", "), C_CurrencyInfo.GetCoinTextureString(spent))) end
    return #names
end

function M:SetupRestock()
    ns.Events:On("MERCHANT_SHOW", self.RestockOwner, function() ns.After(0.2, function()
        if MerchantFrame:IsShown() then M:Restock() end
    end, "restock") end)
end
M.RestockOwner = {}
