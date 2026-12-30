local _, ns = ...
local L, Secret, Theme = ns.L, ns.Secret, ns.Theme
local M = ns:GetModule("Market")

--[[ Prices on item tooltips: what one costs in the auction house, how old that price is (green: today or yesterday, amber: this
    week, grey: older), an arrow when it is well above or below what the item usually costs, and with Shift the whole stack. ]]
local FAR = 0.15 -- so much over or under the usual price is worth an arrow

local function plain(v) return v ~= nil and not Secret.IsSecret(v) end

-- How many lie in the slot the tooltip is about.
local function stackOf(tt)
    local owner = tt:GetOwner()
    if not owner or owner:IsForbidden() then return 1 end
    if owner.GetBagID and owner.GetID then
        local bag, slot = owner:GetBagID(), owner:GetID()
        local info = plain(bag) and bag and C_Container.GetContainerItemInfo(bag, slot)
        if info and plain(info.stackCount) then return info.stackCount or 1 end
    end
    local n = owner.count
    return plain(n) and type(n) == "number" and n or 1
end
M.StackOf = stackOf

function M.PriceLine(e, count)
    local db = M.db
    local out = M.Money(e.price * (count or 1))
    if db.trend and e.average > 0 and not e.rough then
        local off = e.price / e.average - 1
        if off >= FAR then out = ns.Icons:Markup("arrow-up", 12, "state.danger") .. " " .. out
        elseif off <= -FAR then out = ns.Icons:Markup("arrow-down", 12, "state.success") .. " " .. out end
    end
    if e.rough then out = L.MARKET_FROM:format(out) end
    if db.age then out = out .. "  " .. Theme:Wrap(M.Age(e.days), M.AgeToken(e.days)) end
    return out
end

local function onItem(tt, data)
    if not (M:IsEnabled() and M.db.tooltip) or tt:IsForbidden() or not tt.AddDoubleLine then return end
    if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end
    local link = data and data.hyperlink
    if not plain(link) or not link then link = data and data.id end
    if not plain(link) or not link then return end
    local e = M.Price(link)
    if not e then return end
    local r, g, b = Theme:Color("text.primary")
    tt:AddDoubleLine(L.MARKET_TIP, M.PriceLine(e), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, r, g, b)
    if M.db.stack and IsShiftKeyDown() then
        local count = stackOf(tt)
        if count > 1 then
            tt:AddDoubleLine(L.MARKET_TIP_STACK:format(count), M.Money(e.price * count), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g,
                NORMAL_FONT_COLOR.b, r, g, b)
        end
    end
    if IsShiftKeyDown() then M.HistoryLine(tt, (M.KeysOf(link))) end
end
M.OnItemTooltip = onItem

local hooked
function M.StartTooltips()
    if hooked then return end
    hooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data) ns.SafeCall(onItem, tt, data) end)
end
