local _, ns = ...
local L, Skin, W, Theme = ns.L, ns.Skin, ns.Widgets, ns.Theme
local M = ns:GetModule("Market")

--[[ Under the profession window: what the recipe costs to make and what it sells for.
      Materials   the cheapest of each kind (a merchant's price where one sells it)
      Best ones   the same with the best quality of every material
      To buy      only what you do not have yet: bags, bank and warband bank count
      Sells for   the lowest offer for what comes out, after the auction house's cut in "Profit"
    The same strip serves crafting orders: for the crafter with the pay in place of the sale and without what the customer sent,
    for the customer with what the finished thing costs at auction. A tracked recipe says it all on its tooltip.
    Read from the recipe itself (C_TradeSkillUI.GetRecipeSchematic), so the game's window is only looked at, never written to. ]]
local CUT = 0.05 -- what the auction house keeps of a sale

-- The pure part. slots: { { need, { { id }, … worst to best } } }; cost(id) -> copper; have(id) -> count.
function M.RecipeCost(slots, cost, have)
    local out = { cheap = 0, best = 0, buy = 0, unknown = 0, missing = {} }
    for _, slot in ipairs(slots) do
        local need, low, lowID, top, owned = slot[1], nil, nil, nil, 0
        for _, id in ipairs(slot[2]) do
            local price = cost(id)
            owned = owned + (have(id) or 0)
            if price then
                top = price
                if not low or price < low then low, lowID = price, id end
            end
        end
        local short = math.max(0, need - owned)
        if low then
            out.cheap, out.best = out.cheap + low * need, out.best + (top or low) * need
            out.buy = out.buy + low * short
        else
            out.unknown = out.unknown + 1
        end
        if short > 0 then out.missing[#out.missing + 1] = { id = lowID or slot[2][1], count = short, price = low } end
    end
    return out
end

local BASIC = Enum.CraftingReagentType.Basic
-- given: { [slotIndex] = how many the customer sent }
local function slotsOf(schematic, given)
    local slots = {}
    for i, s in ipairs(schematic.reagentSlotSchematics or {}) do
        local need = (s.quantityRequired or 1) - (given[s.slotIndex or i] or 0)
        if s.reagentType == BASIC and s.required ~= false and need > 0 then
            local ids = {}
            for _, r in ipairs(s.reagents or {}) do if r.itemID then ids[#ids + 1] = r.itemID end end
            if #ids > 0 then slots[#slots + 1] = { need, ids } end
        end
    end
    return slots
end
local function owned(id) return C_Item.GetItemCount(id, true, false, true, true) end

local CUSTOMER = Enum.CraftingOrderReagentSource and Enum.CraftingOrderReagentSource.Customer
function M.Given(order)
    local given = {}
    for _, r in ipairs(order and order.reagents or {}) do
        if r.slotIndex and r.reagentInfo and r.source == CUSTOMER then
            given[r.slotIndex] = (given[r.slotIndex] or 0) + (r.reagentInfo.quantity or 0)
        end
    end
    return given
end

-- how: nil, or { recraft = bool, order = the order being worked on, buying = the customer looks at it }
function M.Recipe(recipeID, how)
    how = how or {}
    local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, how.recraft or false)
    if not (ok and schematic) then return end
    local slots = slotsOf(schematic, M.Given(how.order))
    if #slots == 0 and not how.order then return end
    local out = M.RecipeCost(slots, M.CostOf, owned)
    out.name, out.buying = schematic.name, how.buying
    if how.order then
        out.pay = (how.order.tipAmount or 0) - (how.order.consortiumCut or 0)
        if out.unknown == 0 then out.profit = out.pay - out.cheap end
        return out
    end
    if how.recraft then return out end -- (it is somebody's own already)
    local done, item = pcall(C_TradeSkillUI.GetRecipeOutputItemData, recipeID)
    local what = done and item and (item.hyperlink or item.itemID)
    local e = what and M.Price(what)
    if e then
        local n = ((schematic.quantityMin or 1) + (schematic.quantityMax or schematic.quantityMin or 1)) / 2
        out.sells = e.price * math.max(1, n)
        out.days = e.days
        if out.unknown == 0 then out.profit = out.sells * (how.buying and 1 or 1 - CUT) - out.cheap end
    end
    return out
end

---------------------------------------------------------------- the line
local card, wish -- under the profession window, under the window where orders are placed
local CELLS = { "cheap", "best", "buy", "sells", "profit" }
local NAME = { cheap = L.MARKET_CRAFT_CHEAP, best = L.MARKET_CRAFT_BEST, buy = L.MARKET_CRAFT_BUY, sells = L.MARKET_CRAFT_SELLS,
    profit = L.MARKET_CRAFT_PROFIT }

-- What the last two numbers are called: for a sale, for an order somebody pays for, for one you place
local function names(r)
    if r.pay then return L.MARKET_CRAFT_PAY, NAME.profit end
    if r.buying then return L.MARKET_CRAFT_AUCTION, L.MARKET_CRAFT_SAVE end
    return NAME.sells, NAME.profit
end
local function signed(v)
    return v >= 0 and Theme:Wrap("+", "state.success") .. M.Money(v) or Theme:Wrap("−", "state.danger") .. M.Money(-v)
end

-- all: with the numbers the strip shows (a tracked recipe has no strip)
function M.CraftTip(owner, r, all)
    GameTooltip:SetOwner(owner, all and "ANCHOR_LEFT" or "ANCHOR_TOP")
    GameTooltip:AddLine(all and r.name or L.MARKET)
    if all then
        local income, gain = names(r)
        if r.cheap > 0 then GameTooltip:AddDoubleLine(NAME.cheap, M.Money(r.cheap), nil, nil, nil, 1, 1, 1) end
        if r.sells then GameTooltip:AddDoubleLine(income, M.Money(r.sells), nil, nil, nil, 1, 1, 1) end
        if r.profit then GameTooltip:AddDoubleLine(gain, signed(r.profit), nil, nil, nil, 1, 1, 1) end
    end
    if #r.missing == 0 then GameTooltip:AddLine(L.MARKET_CRAFT_HAVE, 1, 1, 1)
    else
        GameTooltip:AddLine(L.MARKET_CRAFT_MISSING, 1, 1, 1)
        for _, m in ipairs(r.missing) do
            local name = C_Item.GetItemNameByID(m.id) or ("#" .. m.id)
            local price = m.price and M.Money(m.price * m.count) or L.MARKET_UNKNOWN
            GameTooltip:AddDoubleLine(m.count .. " × " .. name, price, 1, 1, 1, 1, 1, 1)
        end
    end
    if r.unknown > 0 then GameTooltip:AddLine(L.MARKET_CRAFT_UNKNOWN:format(r.unknown), Theme:Color("state.warning")) end
    if r.buying and r.profit then GameTooltip:AddLine(L.MARKET_CRAFT_SAVE_NOTE, 1, 1, 1, true) end
    GameTooltip:Show()
end

-- The strip with its five numbers (the one under the window, and the sample in the settings).
function M.CraftCard(parent, name)
    local strip = CreateFrame("Frame", name, parent)
    strip:SetSize(656, 50)
    Skin:Register(strip, function(self) Skin:Panel(self, "raised", { border = "border.strong" }) end)
    strip.icon = W.Icon(strip, "gold", 20, "accent.primary")
    strip.icon:SetPoint("LEFT", 10, 0)
    strip.cells = {}
    local w = (620 - 44) / #CELLS
    for i, key in ipairs(CELLS) do
        local c = { name = W.Text(strip, "small", "text.secondary"), value = W.Text(strip, "number", "text.primary") }
        c.name:SetPoint("TOPLEFT", 40 + (i - 1) * w, -8)
        c.name:SetWidth(w - 6); c.name:SetWordWrap(false)
        c.name:SetText(NAME[key])
        c.value:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -4)
        c.value:SetWidth(w - 6); c.value:SetWordWrap(false)
        strip.cells[key] = c
    end
    strip.add = W:IconButton(strip, "add", 28, L.MARKET_CRAFT_ADD, L.MARKET_CRAFT_ADD_DESC)
    strip.add:SetPoint("RIGHT", -10, 0)
    return strip
end

-- r: what M.RecipeCost works out, with sells and profit where they are known
function M.FillCraft(strip, r)
    W.SetEnabledState(strip.add, #r.missing > 0)
    local none = Theme:Wrap("–", "text.muted")
    local function money(v) return v and M.Money(v) or none end
    local known = r.cheap > 0
    strip.cells.cheap.value:SetText(known and money(r.cheap) .. (r.unknown > 0 and " +" or "") or none)
    strip.cells.best.value:SetText(known and money(r.best) .. (r.unknown > 0 and " +" or "") or none)
    strip.cells.buy.value:SetText(#r.missing == 0 and Theme:Wrap(L.MARKET_CRAFT_NOTHING, "state.success")
        or r.buy > 0 and money(r.buy) or none)
    local income, gain = names(r)
    strip.cells.sells.name:SetText(income); strip.cells.profit.name:SetText(gain)
    strip.cells.sells.value:SetText(money(r.pay or r.sells))
    strip.cells.profit.value:SetText(r.profit and signed(r.profit) or none)
end

-- under: how far below the window (the tabs of the customer's window hang where the strip would)
local function build(frame, name, under)
    local strip = M.CraftCard(frame, name)
    strip:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", -6, -under)
    strip:SetClampedToScreen(true)
    strip:EnableMouse(true)
    strip.add.onClick = function() if strip.recipe then M.AddRecipe(strip.recipe.missing) end end
    ns.Script(strip, "OnEnter", function(self) if self.recipe then M.CraftTip(self, self.recipe) end end)
    ns.Script(strip, "OnLeave", function() GameTooltip:Hide() end)
    strip:Hide()
    return strip
end

local function paint()
    for _, strip in ipairs({ card or false, wish or false }) do
        if strip then
            local r = M:IsEnabled() and M.db.crafting and strip.current and M.Recipe(strip.current, strip.how)
            strip.recipe = r or nil
            strip:SetShown(r and true or false)
            if r then M.FillCraft(strip, r) end
        end
    end
end
M.PaintRecipe = paint

local function busy(strip) return strip and (strip.current or strip:IsVisible()) end
local soon
local function later()
    if soon or not (busy(card) or busy(wish)) then return end
    soon = true
    ns.After(0.1, function() soon = nil; paint() end)
end

-- One of the game's forms: whatever recipe it shows is the strip's. read(form) -> recipe, how
local function follow(strip, form, read)
    local function look()
        strip.current, strip.how = read(form)
        strip.form = form
        later()
    end
    ns.Hook(form, "Init", look)
    ns.HookScript(form, "OnShow", look)
    ns.HookScript(form, "OnHide", function() if strip.form == form then strip.current = nil; strip:Hide() end end)
    if form:IsVisible() then look() end
end

local function hook()
    local frame = _G.ProfessionsFrame
    local page = frame and frame.CraftingPage and frame.CraftingPage.SchematicForm
    if card or not page then return end
    card = build(frame, "VortexUI_MarketCraft", 4)
    local function recipe(form)
        local info = form.GetRecipeInfo and form:GetRecipeInfo()
        return info and info.recipeID, form.transaction and form.transaction:IsRecraft() and { recraft = true } or nil
    end
    follow(card, page, recipe)
    local view = frame.OrdersPage and frame.OrdersPage.OrderView
    local form = view and view.OrderDetails and view.OrderDetails.SchematicForm
    if form then
        follow(card, form, function()
            local order = view.order
            return order and order.spellID, order and { order = order, recraft = order.isRecraft }
        end)
    end
end

local function hookOrders()
    local frame = _G.ProfessionsCustomerOrdersFrame
    if wish or not (frame and frame.Form) then return end
    wish = build(frame, "VortexUI_MarketOrder", 34)
    follow(wish, frame.Form, function(form)
        local order = form.order
        if not order or form.committed then return end -- (one that is placed has its materials)
        return order.spellID, { buying = true, recraft = order.isRecraft }
    end)
end

-- A recipe in the quest list: its tooltip says what it costs and what is missing
local tracked
local function hookTracker()
    local list = _G.ProfessionsRecipeTracker
    if tracked or not (list and list.OnBlockHeaderEnter) then return end
    tracked = true
    ns.Hook(list, "OnBlockHeaderEnter", function(_, block)
        if not (M:IsEnabled() and M.db.crafting and type(block.id) == "number") then return end
        local r = M.Recipe(math.abs(block.id), { recraft = block.id < 0 }) -- (the game counts a recraft below zero)
        if r then M.CraftTip(block, r, true) end
    end)
    ns.Hook(list, "OnBlockHeaderLeave", function(_, block) if GameTooltip:GetOwner() == block then GameTooltip:Hide() end end)
end

function M.HookProfessions() hook(); hookOrders(); hookTracker(); return card, wish end
function M.ShowRecipe(recipeID) card.current, card.how = recipeID, nil; paint() end

local HOOKS = { Blizzard_Professions = hook, Blizzard_ProfessionsCustomerOrders = hookOrders, Blizzard_ObjectiveTracker = hookTracker }
function M.StartProfessions()
    ns.Events:On("ADDON_LOADED", M, function(_, _, name) if HOOKS[name] then HOOKS[name]() end end)
    ns.Events:On("BAG_UPDATE_DELAYED", M, later)
    for name, fn in pairs(HOOKS) do if C_AddOns.IsAddOnLoaded(name) then fn() end end
end
function M.RefreshProfessions() paint() end
M.OnPrices = later
