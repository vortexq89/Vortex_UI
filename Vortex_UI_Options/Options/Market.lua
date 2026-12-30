local _, ns = ...
local L = ns.L

local function off(key) return function(m) return not m.db[key] end end
local function state()
    local m = ns:Loaded("Market")
    local book = m and m.Book()
    if not (book and book.n > 0) then return L.MARKET_SCAN_NEVER end
    if not book.at then return L.MARKET_SCAN_SOME:format(BreakUpLargeNumbers(book.n)) end
    return L.MARKET_SCAN_STATE:format(BreakUpLargeNumbers(book.n), m.Ago(book.at))
end

local function readout(row)
    local f = CreateFrame("Frame", nil, row)
    f:SetSize(300, 20)
    f.text = ns.Widgets.Text(f, "small", "text.secondary", "RIGHT")
    f.text:SetPoint("RIGHT")
    f.text:SetWidth(300)
    function f:SetValue(v) self.text:SetText(v) end
    return f
end

ns:RegisterOptions("Market", {
    { type = "preview", kind = "market" },
    { type = "header", label = "MARKET_PRICES", icon = "gold" },
    { type = "description", text = "MARKET_TEXT" },
    { type = "custom", label = "MARKET_BOOK", height = 30, get = state, build = readout,
      keywords = "auction price database scan realm" },
    { type = "toggle", key = "auto", label = "MARKET_AUTO", desc = "MARKET_AUTO_DESC", keywords = "auction house full scan open" },
    { type = "header", label = "MARKET_WINDOW", icon = "window" },
    { type = "toggle", key = "panel", label = "MARKET_PANEL", desc = "MARKET_PANEL_DESC",
      keywords = "auction house shopping list selling cancel buy bags worth auctionator" },
    { type = "toggle", key = "undercut", label = "AUTO_UNDERCUT", desc = "AUTO_UNDERCUT_DESC",
      keywords = "auction house sell price undercut post" },
    { type = "header", label = "MARKET_TIPS", icon = "tooltip" },
    { type = "toggle", key = "tooltip", label = "MARKET_TIP_SHOW", desc = "MARKET_TIP_SHOW_DESC",
      keywords = "auction price tooltip item value auctionator" },
    { type = "toggle", key = "stack", label = "MARKET_TIP_STACKS", desc = "MARKET_TIP_STACKS_DESC", disabled = off("tooltip") },
    { type = "toggle", key = "age", label = "MARKET_TIP_AGE", desc = "MARKET_TIP_AGE_DESC", disabled = off("tooltip") },
    { type = "toggle", key = "trend", label = "MARKET_TIP_TREND", desc = "MARKET_TIP_TREND_DESC", disabled = off("tooltip") },
    { type = "header", label = "MARKET_CRAFT", icon = "items" },
    { type = "toggle", key = "crafting", label = "MARKET_CRAFT_SHOW", desc = "MARKET_CRAFT_SHOW_DESC",
      keywords = "profession recipe crafting cost profit reagents materials" },
})
