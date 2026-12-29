local _, ns = ...
local L, W = ns.L, ns.Widgets
local M = ns:GetModule("Market")

--[[ Shopping lists. A list holds items by their number (they open straight on their own offers, with the number you still need
    already filled in) or words to search for. How many you want counts what you have: bags, bank and warband bank. The profession
    line puts what a recipe still needs on the list "Professions" with one click.
    VortexUIPricesDB.lists = { { name = "…", items = { { id, want } | { text, want } } } }, .list = the one on show. ]]
local function lists()
    local db = M.DB()
    if type(db.lists) ~= "table" or #db.lists == 0 then db.lists = { { name = L.MARKET_LIST_FIRST, items = {} } }; db.list = 1 end
    db.list = math.max(1, math.min(db.list or 1, #db.lists))
    return db.lists, db
end
M.Lists = lists
local function current() local all, db = lists(); return all[db.list] end

function M.Have(id) return id and C_Item.GetItemCount(id, true, false, true, true) or 0 end
function M.Lacking(e) return math.max(0, (e.want or 1) - M.Have(e.id)) end

-- An item link, an item number, or words. The same thing twice is one entry with more of it wanted.
function M.AddToList(list, what, want)
    want = math.max(1, math.floor(want or 1))
    local id = type(what) == "number" and what or tonumber((tostring(what):match("item:(%d+)") or tostring(what):match("^%s*(%d+)%s*$")))
    if not id then
        local words = tostring(what):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if words == "" then return end
        id = C_Item.GetItemInfoInstant(words) -- (a name the game knows already)
        what = words
    end
    for _, e in ipairs(list.items) do
        if id and e.id == id or not id and e.text == what then e.want = math.min(9999, (e.want or 1) + want); return e end
    end
    local e = id and { id = id, want = want } or { text = what, want = want }
    list.items[#list.items + 1] = e
    return e
end

-- What a recipe still needs, on a list of its own.
function M.AddRecipe(missing)
    local all, db = lists()
    local at
    for i, l in ipairs(all) do if l.name == L.MARKET_LIST_CRAFT then at = i end end
    if not at then all[#all + 1] = { name = L.MARKET_LIST_CRAFT, items = {} }; at = #all end
    for _, m in ipairs(missing) do M.AddToList(all[at], m.id, m.count + M.Have(m.id)) end
    db.list = at
    ns:Print(L.MARKET_LIST_ADDED:format(#missing, L.MARKET_LIST_CRAFT))
    M.RefreshPanel()
end

-- As text and back: "Name; 2589 x20; Healing Potion x5". Reads the lists Auctionator exports too: "Name^item^item", where an
-- item may be in quotes and carry its filters after a semicolon (they are left out, the quantity at the end is kept).
function M.ListText(list)
    local out = { (list.name:gsub(";", ",")) }
    for _, e in ipairs(list.items) do out[#out + 1] = ("%s x%d"):format(e.id or e.text:gsub(";", ","), e.want or 1) end
    return table.concat(out, "; ")
end
local function readCarets(text)
    local parts = {}
    for part in (text:match("[^\r\n]+") or ""):gmatch("[^%^]+") do parts[#parts + 1] = part end
    local list = { name = (parts[1] or ""):gsub("|", ""):sub(1, 40), items = {} }
    for i = 2, #parts do
        local words, rest = parts[i]:match("^([^;]*)(.*)$")
        words = words:gsub('^%s*"', ""):gsub('"%s*$', "")
        M.AddToList(list, words, tonumber(rest:match(";(%d+)%s*$")) or 1)
    end
    return list.name ~= "" and #list.items > 0 and list or nil
end
function M.ReadList(text)
    if tostring(text):find("^", 1, true) then return readCarets(tostring(text)) end
    local list
    for part in tostring(text):gmatch("[^;\n]+") do
        part = part:gsub("^%s+", ""):gsub("%s+$", "")
        if part ~= "" then
            if not list then list = { name = part:gsub("|", ""):sub(1, 40), items = {} }
            else
                local what, n = part:match("^(.-)%s+x(%d+)$")
                M.AddToList(list, what or part, tonumber(n) or 1)
            end
        end
    end
    return list and #list.items > 0 and list or nil
end

---------------------------------------------------------------- opening an item in the game's own page
local wanted -- { id, count }: the quantity to fill in when its page has opened
function M.Search(e)
    local ah = _G.AuctionHouseFrame
    if not ah then return end
    if e.id then
        local key = C_AuctionHouse.MakeItemKey(e.id)
        local info = C_AuctionHouse.GetItemKeyInfo(key)
        if info and info.isCommodity then
            local known = M.Price(e.id)
            wanted = { id = e.id, count = math.max(1, M.Lacking(e)) }
            ah:SelectBrowseResult({ itemKey = key, minPrice = known and known.price or 0 })
            return "item"
        end
    end
    local words = e.text or C_Item.GetItemNameByID(e.id)
    if not words then return end
    ah.SearchBar.SearchBox:SetText(words)
    ah.SearchBar:StartSearch()
    return "words"
end
local function fillCount(_, _, itemID)
    if not (wanted and wanted.id == itemID) then return end
    local display = AuctionHouseFrame.CommoditiesBuyFrame.BuyDisplay
    display:SetQuantitySelected(math.min(wanted.count, C_AuctionHouse.GetCommoditySearchResultsQuantity(itemID) or 0))
    wanted = nil
end

-- The next entry something is lacking of, after the one opened last.
local last = 0
function M.NextEntry(list)
    local n = #list.items
    for i = 1, n do
        local at = (last + i - 1) % n + 1
        local e = list.items[at]
        if M.Lacking(e) > 0 then last = at; return e end
    end
end

---------------------------------------------------------------- the page
local function choices()
    local all = lists()
    local out = {}
    for i, l in ipairs(all) do out[i] = { value = i, label = l.name } end
    return out
end
local function again() M.RefreshPanel() end

local MORE = {
    { value = "new", label = "MARKET_LIST_NEW" }, { value = "rename", label = "MARKET_LIST_RENAME" },
    { value = "copy", label = "MARKET_LIST_COPY" }, { value = "read", label = "MARKET_LIST_READ" },
    { value = "clear", label = "MARKET_LIST_CLEAR" }, { value = "delete", label = "MARKET_LIST_DELETE" },
}
function M.ListAction(what)
    local all, db = lists()
    local list = all[db.list]
    if what == "new" or what == "rename" then
        W.Ask({ title = what == "new" and L.MARKET_LIST_NEW or L.MARKET_LIST_RENAME, text = L.MARKET_LIST_NAME, ok = ACCEPT,
            icon = "gold", input = what == "rename" and list.name or "", onOk = function(name)
                name = (name or ""):gsub("|", ""):sub(1, 40)
                if name == "" then return end
                if what == "new" then all[#all + 1] = { name = name, items = {} }; db.list = #all else list.name = name end
                again()
            end })
    elseif what == "copy" then
        W.Ask({ title = L.MARKET_LIST_COPY, text = L.MARKET_LIST_COPY_TEXT, ok = CLOSE, icon = "gold",
            input = M.ListText(list), onOk = again })
    elseif what == "read" then
        W.Ask({ title = L.MARKET_LIST_READ, text = L.MARKET_LIST_READ_TEXT, ok = ACCEPT, icon = "gold", input = "", onOk = function(text)
            local new = M.ReadList(text)
            if new then all[#all + 1] = new; db.list = #all else ns:Print(L.MARKET_LIST_BAD) end
            again()
        end })
    elseif what == "clear" then
        W.Ask({ title = L.MARKET_LIST_CLEAR, text = L.MARKET_LIST_CLEAR_ASK:format(list.name), ok = L.MARKET_LIST_CLEAR, icon = "gold",
            onOk = function() wipe(list.items); again() end })
    elseif what == "delete" then
        W.Ask({ title = L.MARKET_LIST_DELETE, text = L.MARKET_LIST_DELETE_ASK:format(list.name), ok = L.MARKET_LIST_DELETE, icon = "gold",
            onOk = function() table.remove(all, db.list); lists(); again() end })
    end
    again()
end

M.PAGES.shop = { title = L.MARKET_SHOP, empty = L.MARKET_SHOP_EMPTY, head = function(h)
    h.lists = W:Dropdown(h, choices, nil, 176)
    h.lists:SetPoint("TOPLEFT")
    h.lists.onChange = function(_, i) local _, db = lists(); db.list = i; last = 0; again() end
    h.more = W:Dropdown(h, function()
        local out = {}
        for i, o in ipairs(MORE) do out[i] = { value = o.value, label = L[o.label] } end
        return out
    end, nil, 92)
    h.more.placeholder = L.MARKET_LIST_MORE
    h.more:SetPoint("TOPRIGHT")
    h.more.onChange = function(self, what) self:SetValue(nil); M.ListAction(what) end
    h.add = W:Input(h, 276, L.MARKET_SHOP_ADD)
    h.add:SetPoint("TOPLEFT", 0, -34)
    h.add.onChange = function(self)
        local words = self:GetValue()
        if words and words ~= "" then M.AddToList(current(), words) end
        self:SetValue("")
        again()
    end
    M.addBox = h.add
    return 62
end, paintHead = function(h)
    local _, db = lists()
    h.lists:SetValue(db.list)
    h.more:SetValue(nil)
end, fill = function(rows)
    for i, e in ipairs(current().items) do
        local lack, price = M.Lacking(e), e.id and M.Price(e.id)
        rows[#rows + 1] = { id = e.id, name = e.text, entry = e, at = i, right = price and M.Money(price.price * math.max(1, lack)) or "",
            below = lack == 0 and L.MARKET_SHOP_DONE:format(e.want or 1)
                or e.id and L.MARKET_SHOP_LACK:format(lack, e.want or 1) or L.MARKET_SHOP_WORDS,
            token = lack == 0 and "state.success" or "text.secondary" }
    end
end, pick = function(row, button)
    if button == "RightButton" then table.remove(current().items, row.at); again() else last = row.at; M.Search(row.entry) end
end, wheel = function(row, delta)
    row.entry.want = math.max(1, math.min(9999, (row.entry.want or 1) + delta * (IsControlKeyDown() and 10 or 1)))
    again()
end, tip = function(tt, row)
    if row.id and not IsShiftKeyDown() then M.HistoryLine(tt, row.id) end -- (with Shift the item's own lines say it)
    tt:AddLine(L.MARKET_SHOP_TIP, ns.Theme:Color("accent.primary"))
end,
foot = function()
    local left = 0
    for _, e in ipairs(current().items) do if M.Lacking(e) > 0 then left = left + 1 end end
    return left > 0 and L.MARKET_SHOP_NEXT:format(left) or L.MARKET_SHOP_ALL, left > 0
end, click = function()
    local e = M.NextEntry(current())
    if e then M.Search(e) end
end, footTip = L.MARKET_SHOP_NEXT_TIP }

local hooked
function M.StartShopping()
    ns.Events:On("COMMODITY_SEARCH_RESULTS_UPDATED", M.PAGES.shop, fillCount)
    if hooked then return end
    hooked = true
    -- an item clicked with Shift goes into the box while you are typing there
    ns.Hook("HandleModifiedItemClick", function(link)
        if M.addBox and M.addBox:IsVisible() and M.addBox:HasFocus() and type(link) == "string" and link:find("item:") then
            M.AddToList(current(), link)
            again()
        end
    end)
end
function M.StopShopping() ns.Events:OffAll(M.PAGES.shop) end
