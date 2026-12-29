local _, ns = ...
local L, Skin, W = ns.L, ns.Skin, ns.Widgets
local M = ns:GetModule("Market")

--[[ Where the prices come from.
    A full scan asks the game once for everything in the auction house (C_AuctionHouse.ReplicateItems, which it answers once in
    15 minutes for an account) and reads the answer a few milliseconds a frame, so nothing stutters. And every list you look at,
    a search, one item's offers, teaches the prices in it without asking for anything. Nothing here buys, posts or cancels. ]]
local WAIT = 15 * 60
local PATIENCE = 45 -- seconds until a scan the game did not answer is given up

local bar, state, asked
state = "idle" -- idle | waiting | reading

local function remaining()
    local last = M.DB().scanned or 0
    return math.max(0, WAIT - (GetServerTime() - last))
end
M.ScanWait = remaining

---------------------------------------------------------------- the line above the auction house
-- "12 minutes ago", for a moment in the past.
function M.Ago(at)
    local minutes = math.floor((GetServerTime() - at) / 60)
    if minutes < 60 then return L.MARKET_MINUTES:format(minutes) end
    if minutes < 1440 then return L.MARKET_HOURS:format(math.floor(minutes / 60)) end
    return L.MARKET_DAYS:format(math.floor(minutes / 1440))
end
local function text()
    local book = M.Book()
    if state == "waiting" then return L.MARKET_SCAN_WAITING end
    if state == "reading" then return L.MARKET_SCAN_READING:format(math.floor((M.progress or 0) * 100)) end
    if not (book and book.n > 0) then return L.MARKET_SCAN_NEVER end
    if not book.at then return L.MARKET_SCAN_SOME:format(BreakUpLargeNumbers(book.n)) end
    return L.MARKET_SCAN_STATE:format(BreakUpLargeNumbers(book.n), M.Ago(book.at))
end

local function paint()
    if not bar then return end
    bar:SetShown(M:IsEnabled())
    bar.text:SetText(text())
    local left = remaining()
    bar.scan.label:SetText(left > 0 and state == "idle" and L.MARKET_SCAN_READY_IN:format(math.ceil(left / 60)) or L.MARKET_SCAN)
    bar.scan:SetEnabledState(state == "idle" and left == 0)
end
M.PaintScan = paint

local function build()
    local ah = _G.AuctionHouseFrame
    if bar or not ah then return end
    bar = CreateFrame("Frame", "VortexUI_MarketBar", ah)
    bar:SetSize(500, 34)
    bar:SetPoint("BOTTOMLEFT", ah, "TOPLEFT", 0, 4)
    Skin:Register(bar, function(self) Skin:Panel(self, "raised", { border = "border.strong" }) end)
    bar.icon = W.Icon(bar, "gold", 18, "accent.primary")
    bar.icon:SetPoint("LEFT", 9, 0)
    bar.name = W.Text(bar, "heading", "text.primary")
    bar.name:SetPoint("LEFT", bar.icon, "RIGHT", 7, 0)
    bar.name:SetText(L.MARKET)
    bar.scan = W:Button(bar, L.MARKET_SCAN, "primary", "search", 150)
    bar.scan:SetPoint("RIGHT", -4, 0)
    bar.scan.onClick = function() M.Scan() end
    bar.text = W.Text(bar, "desc", "text.secondary")
    bar.text:SetPoint("LEFT", bar.name, "RIGHT", 10, 0)
    bar.text:SetPoint("RIGHT", bar.scan, "LEFT", -8, 0)
    bar.text:SetWordWrap(false)
end

function M.BuildBar() build(); return bar end

---------------------------------------------------------------- the full scan
local function finish(said)
    state, asked, M.progress = "idle", nil, nil
    if said then ns:Print(said) end
    paint()
end

-- One offer: the lowest price for one of it, by its own key and by its item number.
local function offer(low, i)
    local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = C_AuctionHouse.GetReplicateItemInfo(i)
    if not (id and id > 0 and buyout and buyout > 0 and count and count > 0) then return end
    local each = math.ceil(buyout / count)
    local key, plain = tostring(id), nil
    if M.IsGear(id) then
        local link = C_AuctionHouse.GetReplicateItemLink(i)
        if link then key, plain = M.KeysOf(link) end
    end
    if not key then return end
    if not low[key] or each < low[key] then low[key] = each end
    if plain and (not low[plain] or each < low[plain]) then low[plain] = each end
end

local function readAll()
    local n = C_AuctionHouse.GetNumReplicateItems()
    local low = {}
    for i = 0, n - 1 do
        offer(low, i)
        if i % 40 == 0 then
            if i % 4000 == 0 then M.progress = i / n; paint() end
            ns.Pause()
            -- closed meanwhile: the rest is gone, and half a scan would call the wrong price the lowest
            if C_AuctionHouse.GetNumReplicateItems() < n then return finish(L.MARKET_SCAN_CUT) end
        end
    end
    M.Learn(low)
    local book = M.Book()
    if book then book.at = GetServerTime() end
    finish(L.MARKET_SCAN_DONE:format(BreakUpLargeNumbers(n)))
end

function M.Scan(quiet)
    if state ~= "idle" or not M:IsEnabled() then return end
    local left = remaining()
    if left > 0 then
        if not quiet then ns:Print(L.MARKET_SCAN_READY_IN:format(math.ceil(left / 60))) end
        return
    end
    state = "waiting"
    M.DB().scanned = GetServerTime()
    C_AuctionHouse.ReplicateItems()
    local mine = {}
    asked = mine
    ns.After(PATIENCE, function() if state == "waiting" and asked == mine then finish(L.MARKET_SCAN_NOTHING) end end)
    paint()
    return true
end

---------------------------------------------------------------- what you look at
local function teach(low) if next(low) then ns.Spread(M.Learn, low) end end
local function put(low, itemKey, price)
    if not itemKey or M.Count(price) <= 0 then return end
    local key, plain = M.KeysOfItemKey(itemKey)
    if not low[key] or price < low[key] then low[key] = price end
    if plain and (not low[plain] or price < low[plain]) then low[plain] = price end
end
local function browsed(list)
    local low = {}
    for _, r in ipairs(type(list) == "table" and list or {}) do put(low, r.itemKey, r.minPrice) end
    teach(low)
end
local function offers(kind, what)
    local low = {}
    if kind == "item" then
        local info = M.Count(C_AuctionHouse.GetNumItemSearchResults(what)) > 0 and C_AuctionHouse.GetItemSearchResultInfo(what, 1)
        if info then put(low, what, info.buyoutAmount) end
    else
        local info = M.Count(C_AuctionHouse.GetNumCommoditySearchResults(what)) > 0 and C_AuctionHouse.GetCommoditySearchResultInfo(what, 1)
        if info and M.Count(info.unitPrice) > 0 then low[tostring(what)] = info.unitPrice end
    end
    teach(low)
end

local clock
function M.StartScan()
    local E = ns.Events
    E:On("AUCTION_HOUSE_SHOW", M, function()
        build()
        paint()
        clock = clock or ns.Ticker(20, paint)
        if M.db.auto then M.Scan(true) end
    end)
    E:On("AUCTION_HOUSE_CLOSED", M, function()
        if clock then clock:Cancel(); clock = nil end
        if state == "waiting" then finish() end
    end)
    E:On("REPLICATE_ITEM_LIST_UPDATE", M, function()
        if state ~= "waiting" then return end -- (it comes again whenever the game has read more item names)
        state, M.progress = "reading", 0
        paint()
        ns.Spread(readAll)
    end)
    E:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", M, function() browsed(C_AuctionHouse.GetBrowseResults()) end)
    E:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", M, function(_, _, added) browsed(added) end)
    E:On("ITEM_SEARCH_RESULTS_UPDATED", M, function(_, _, itemKey) offers("item", itemKey) end)
    E:On("COMMODITY_SEARCH_RESULTS_UPDATED", M, function(_, _, itemID) offers("commodity", itemID) end)
end
function M.RefreshScan() paint() end
M.ScanState = function() return state end
