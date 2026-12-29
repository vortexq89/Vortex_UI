local _, ns = ...
local Secret = ns.Secret

--[[ Victonator: what things cost in the auction house, wherever you look at them.
    This file is the price book. Prices come from a full scan (Scan.lua) and from every list you look at in the auction house
    anyway; they show on item tooltips (Tooltip.lua) and beside the recipes of your professions (Professions.lua).

    VortexUIPricesDB = { v = 1, scanned = when the last full scan was asked for (the game allows one in 15 minutes),
                         realms = { [realm] = { at = last full scan, n = kinds of items, b = { [shelf] = text } } },
                         (each realm also: h = { [key] = "day:price;…" }, M.History)
                         vendor = { [itemID] = what a merchant sells one for } }
    A shelf is one text with the prices of 256 neighbouring item numbers, "key:price:day:average;…": forty thousand prices are
    a thousand short texts this way, not forty thousand tables, and only the shelf somebody asks about is ever opened.
    key: "2589", with the item level of weapons and armour "19019.80", with a random suffix "15210s843", a battle pet "p1155". ]]
local M = ns:NewModule("Market", {
    label = "MARKET", desc = "MARKET_DESC", category = "utility", order = 27, icon = "gold",
    defaults = {
        tooltip = true, age = true, trend = true, stack = true, -- what an item's tooltip says
        crafting = true,                                        -- the line under the profession window
        auto = false,                                           -- a full scan when the auction house opens
        panel = true, undercut = true,                          -- beside the auction house; the price just under the lowest offer
    },
})

-- What the auction house counts: a number, or 0 for anything else (nothing there yet, a value the game keeps to itself).
function M.Count(v) return not Secret.IsSecret(v) and type(v) == "number" and v or 0 end

local KEEP = 60 -- days a price is worth anything
local SHELF = 256
function M.Today() return math.floor(GetServerTime() / 86400) end

---------------------------------------------------------------- the book of this realm
local realm
-- Connected realms share one auction house and one book; on WoW Forever each side has its own.
function M.RealmKey()
    if realm then return realm end
    local names = C_AutoComplete.GetAutoCompleteRealms() or {}
    local list = {}
    for _, name in ipairs(names) do list[#list + 1] = name end
    table.sort(list)
    local key = list[1] or GetNormalizedRealmName()
    if not key then return end -- (asked before the world is there)
    if ns.flavor == "forever" then key = key .. "-" .. (UnitFactionGroup("player") or "") end
    realm = (GetCurrentRegion() or 0) .. "-" .. key
    return realm
end

local function db()
    if type(VortexUIPricesDB) ~= "table" or VortexUIPricesDB.v ~= 1 then VortexUIPricesDB = { v = 1, realms = {}, vendor = {} } end
    return VortexUIPricesDB
end
M.DB = db

function M.Book()
    local key = M.RealmKey()
    if not key then return end
    local realms = db().realms
    realms[key] = realms[key] or { n = 0, b = {} }
    return realms[key]
end

local function shelfOf(key)
    local pet = key:match("^p(%d+)")
    if pet then return "p" .. math.floor(tonumber(pet) / SHELF) end
    return tostring(math.floor((tonumber(key:match("^%d+")) or 0) / SHELF))
end

local function read(text)
    local out = {}
    for key, price, day, average in (text or ""):gmatch("([^:;]+):(%d+):(%d+):(%d+)") do
        out[key] = { tonumber(price), tonumber(day), tonumber(average) }
    end
    return out
end
local function write(shelf, today)
    local out, n = {}, 0
    for key, e in pairs(shelf) do
        if today - e[2] <= KEEP then
            n = n + 1
            out[n] = ("%s:%d:%d:%d"):format(key, e[1], e[2], e[3])
        end
    end
    return n > 0 and table.concat(out, ";") or nil, n
end

-- The last few shelves that were asked about stay open.
local open, order = {}, {}
local OPEN = 24
local function look(name)
    local shelf = open[name]
    if shelf then return shelf end
    local book = M.Book()
    if not book then return {} end
    shelf = read(book.b[name])
    open[name] = shelf
    order[#order + 1] = name
    if #order > OPEN then open[table.remove(order, 1)] = nil end
    return shelf
end

--[[ The lowest prices of now into the book: low = { [key] = copper }. Shelf by shelf, a few milliseconds a frame when it runs as
    a job (ns.Pause). The average moves a seventh of the way on every new day, so it says what a thing usually costs. ]]
function M.Learn(low)
    local book, today = M.Book(), M.Today()
    if not book then return end
    local byShelf = {}
    for key, price in pairs(low) do
        local name = shelfOf(key)
        byShelf[name] = byShelf[name] or {}
        byShelf[name][key] = price
    end
    for name, prices in pairs(byShelf) do
        local shelf = open[name] or read(book.b[name])
        for key, price in pairs(prices) do
            local e = shelf[key]
            if e then
                if e[2] ~= today then e[3] = math.floor((e[3] * 6 + e[1]) / 7 + 0.5) end
                e[1], e[2] = price, today
            else
                shelf[key] = { price, today, price }
                if not key:find("%d[.s]") then book.n = book.n + 1 end -- (kinds of items, not every level of them)
            end
        end
        book.b[name] = write(shelf, today)
        ns.Pause()
    end
    M.NoteHistory(low)
    if M.OnPrices then M.OnPrices() end
    ns.Events:Fire("VUI_PRICES")
end

---------------------------------------------------------------- asking
local GEAR = { [2] = true, [4] = true } -- (Enum.ItemClass Weapon, Armor)
local class = {} -- itemID -> is it a weapon or armour
function M.IsGear(id)
    if class[id] == nil then class[id] = GEAR[select(6, C_Item.GetItemInfoInstant(id))] or false end
    return class[id]
end

-- An item link's own key and the plain one of its item number.
function M.KeysOf(link)
    if type(link) == "number" then return tostring(link) end
    local pet = link:match("battlepet:(%d+)")
    if pet then return "p" .. pet end
    local id = tonumber(link:match("item:(%d+)"))
    if not id then return end
    if not M.IsGear(id) then return tostring(id) end
    local suffix = link:match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d+)")
    if suffix and suffix ~= "0" then return id .. "s" .. suffix, tostring(id) end
    local level = C_Item.GetDetailedItemLevelInfo(link)
    if type(level) == "number" and level > 0 then return id .. "." .. level, tostring(id) end
    return tostring(id)
end
-- The same for the keys the auction house itself uses.
function M.KeysOfItemKey(k)
    if (k.battlePetSpeciesID or 0) > 0 then return "p" .. k.battlePetSpeciesID end
    if (k.itemSuffix or 0) > 0 then return k.itemID .. "s" .. k.itemSuffix, tostring(k.itemID) end
    if (k.itemLevel or 0) > 0 and M.IsGear(k.itemID) then return k.itemID .. "." .. k.itemLevel, tostring(k.itemID) end
    return tostring(k.itemID)
end

--[[ What one costs: { price, days old, average, rough }, or nil. rough: this very item level or suffix was never seen, the price
    is the lowest of any. what: an item link or an item number. ]]
function M.Price(what)
    if Secret.IsSecret(what) or what == nil then return end
    local key, plain = M.KeysOf(what)
    if not key then return end
    local shelf = look(shelfOf(key))
    local e, rough = shelf[key], false
    if not e and plain then e, rough = shelf[plain], true end
    if not e or M.Today() - e[2] > KEEP then return end
    return { price = e[1], days = M.Today() - e[2], average = e[3], rough = rough }
end

-- What one costs from whoever sells it cheapest: a merchant you have met, or the auction house. second: true for a merchant.
function M.CostOf(id)
    local shop, e = db().vendor[id], M.Price(id)
    if shop and (not e or shop <= e.price) then return shop, true end
    return e and e.price
end

-- Money without the coins that do not matter: gold alone from a hundred gold, no copper from one gold.
function M.Money(copper)
    copper = math.floor(copper + 0.5)
    if copper >= 1000000 then copper = math.floor(copper / 10000) * 10000
    elseif copper >= 10000 then copper = math.floor(copper / 100) * 100 end
    return tostring(C_CurrencyInfo.GetCoinTextureString(copper))
end

-- "today", "3 days"
function M.Age(days)
    if days <= 0 then return ns.L.MARKET_TODAY end
    return days == 1 and ns.L.MARKET_YESTERDAY or ns.L.MARKET_DAYS:format(days)
end
function M.AgeToken(days) return days <= 1 and "state.success" or days <= 7 and "state.warning" or "text.muted" end

---------------------------------------------------------------- merchants
-- What a merchant sells without end and for money alone; the same item can lie in the auction house for ten times as much.
local function meet()
    local shop = db().vendor
    for i = 1, GetMerchantNumItems() do
        local info = C_MerchantFrame.GetItemInfo(i)
        local id = GetMerchantItemID(i)
        if info and id and info.numAvailable == -1 and not info.hasExtendedCost and (info.price or 0) > 0 then
            shop[id] = math.floor(info.price / math.max(1, info.stackCount or 1) + 0.5)
        end
    end
end

function M:OnEnable()
    ns.Events:On("MERCHANT_SHOW", self, meet)
    self.StartScan()
    self.StartTooltips()
    self.StartProfessions()
    self.StartPanel(); self.StartShopping(); self.StartSelling(); self.StartUndercut()
end
function M:Refresh()
    self.RefreshScan()
    self.RefreshProfessions()
    self.RefreshPanel()
end
M.OnSettingChanged = M.Refresh
function M:OnDisable()
    self.RefreshScan()
    self.RefreshProfessions()
    self.StopPanel(); self.StopShopping(); self.StopUndercut()
end
