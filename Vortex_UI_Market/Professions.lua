local _, ns = ...
local L, Skin, W, Theme = ns.L, ns.Skin, ns.Widgets, ns.Theme
local M = ns:GetModule("Market")

--[[ Under the profession window: what the recipe costs to make and what it sells for.
      Materials   the cheapest of each kind (a merchant's price where one sells it)
      Best ones   the same with the best quality of every material
      To buy      only what you do not have yet: bags, bank and warband bank count
      Sells for   the lowest offer for what comes out, after the auction house's cut in "Profit"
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
local function slotsOf(schematic)
    local slots = {}
    for _, s in ipairs(schematic.reagentSlotSchematics or {}) do
        if s.reagentType == BASIC and s.required ~= false then
            local ids = {}
            for _, r in ipairs(s.reagents or {}) do if r.itemID then ids[#ids + 1] = r.itemID end end
            if #ids > 0 then slots[#slots + 1] = { s.quantityRequired or 1, ids } end
        end
    end
    return slots
end
local function owned(id) return C_Item.GetItemCount(id, true, false, true, true) end

function M.Recipe(recipeID)
    local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
    if not (ok and schematic) then return end
    local slots = slotsOf(schematic)
    if #slots == 0 then return end
    local out = M.RecipeCost(slots, M.CostOf, owned)
    local done, item = pcall(C_TradeSkillUI.GetRecipeOutputItemData, recipeID)
    local what = done and item and (item.hyperlink or item.itemID)
    local e = what and M.Price(what)
    if e then
        local n = ((schematic.quantityMin or 1) + (schematic.quantityMax or schematic.quantityMin or 1)) / 2
        out.sells = e.price * math.max(1, n)
        out.days = e.days
        if out.unknown == 0 then out.profit = out.sells * (1 - CUT) - out.cheap end
    end
    return out
end

---------------------------------------------------------------- the line
local card, current
local CELLS = { "cheap", "best", "buy", "sells", "profit" }
local NAME = { cheap = L.MARKET_CRAFT_CHEAP, best = L.MARKET_CRAFT_BEST, buy = L.MARKET_CRAFT_BUY, sells = L.MARKET_CRAFT_SELLS,
    profit = L.MARKET_CRAFT_PROFIT }

local function tip(self)
    local r = card.recipe
    if not r then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L.MARKET)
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
    strip.cells.sells.value:SetText(money(r.sells))
    strip.cells.profit.value:SetText(not r.profit and none
        or r.profit >= 0 and Theme:Wrap("+", "state.success") .. money(r.profit)
        or Theme:Wrap("−", "state.danger") .. money(-r.profit))
end

local function build(frame)
    card = M.CraftCard(frame, "VortexUI_MarketCraft")
    card:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", -6, -4)
    card:SetClampedToScreen(true)
    card:EnableMouse(true)
    card.add.onClick = function() if card.recipe then M.AddRecipe(card.recipe.missing) end end
    ns.Script(card, "OnEnter", tip)
    ns.Script(card, "OnLeave", function() GameTooltip:Hide() end)
end

local function paint()
    if not card then return end
    local r = M:IsEnabled() and M.db.crafting and current and M.Recipe(current)
    card.recipe = r or nil
    card:SetShown(r and true or false)
    if r then M.FillCraft(card, r) end
end
M.PaintRecipe = paint

local soon
local function later()
    if soon or not (card and card:IsVisible() or current) then return end
    soon = true
    ns.After(0.1, function() soon = nil; paint() end)
end

local hooked
local function hook()
    local frame = _G.ProfessionsFrame
    local form = frame and frame.CraftingPage and frame.CraftingPage.SchematicForm
    if hooked or not form then return end
    hooked = true
    build(frame)
    ns.Hook(form, "Init", function(_, info)
        current = info and info.recipeID
        later()
    end)
    ns.HookScript(form, "OnHide", function() current = nil; card:Hide() end)
    ns.HookScript(form, "OnShow", function(self)
        local info = self.GetRecipeInfo and self:GetRecipeInfo()
        current = info and info.recipeID
        later()
    end)
    later()
end

function M.HookProfessions() hook(); return card end
function M.ShowRecipe(recipeID) current = recipeID; paint() end

function M.StartProfessions()
    ns.Events:On("ADDON_LOADED", M, function(_, _, name) if name == "Blizzard_Professions" then hook() end end)
    ns.Events:On("BAG_UPDATE_DELAYED", M, function() if card and card:IsVisible() then later() end end)
    if C_AddOns.IsAddOnLoaded("Blizzard_Professions") then hook() end
end
function M.RefreshProfessions() paint() end
M.OnPrices = function() if card and card:IsVisible() then later() end end
