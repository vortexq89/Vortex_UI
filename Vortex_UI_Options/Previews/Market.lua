local _, ns = ...
local L, P, Theme = ns.L, ns.Previews, ns.Theme

--[[ What Victonator adds to the game: the price on an item's tooltip (with Shift the whole stack too) and the strip under a recipe.
    Lines, strip and money are the module's own, with made-up numbers. ]]
local COUNT = 20
local PRICE = { price = 21450, average = 32000, days = 0 }
local RECIPE = { cheap = 1284000, best = 1890000, buy = 412500, sells = 2650000, profit = 1233500, unknown = 0, missing = { {} } }

P:Register("market", {
    module = "Market",
    width = 656,
    height = 170,
    build = function(stage, m)
        local tip, craft = P.NewTip(stage), nil
        return function()
            local db, on = m.db, ns:Loaded("Market")
            if not on then return end -- (its part is not loaded while Victonator is off: the page says so)
            craft = craft or m.CraftCard(stage)
            local white, item = Theme:HexOf("text.primary"), ns:Loaded("Tooltip")
            local function right(text) return "|cff" .. white .. text .. "|r" end
            local stack = db.tooltip and db.stack
            P.DrawTip(tip, item and item:IsEnabled() and item or nil, L.PREVIEW_MARKET_ITEM, { Theme:Color("text.primary") }, nil, {
                { L.PREVIEW_MARKET_KIND, "text.secondary" },
                db.tooltip and { L.MARKET_TIP, "accent.secondary", right(m.PriceLine(PRICE)) } or false,
                stack and { L.MARKET_TIP_STACK:format(COUNT), "accent.secondary", right(m.Money(PRICE.price * COUNT)) } or false,
            })
            tip:ClearAllPoints()
            tip:SetPoint("TOP", stage, "TOP", 0, -P.MARGIN)
            craft:ClearAllPoints()
            craft:SetPoint("TOP", tip, "BOTTOM", 0, -10)
            craft:SetShown(db.crafting)
            m.FillCraft(craft, RECIPE)
            P.Hot(stage, tip, "tooltip", L.MARKET_TIPS, { "tooltip", "stack", "age", "trend" })
            P.Hot(stage, craft, "crafting", L.MARKET_CRAFT, { "crafting" })
        end
    end,
})
