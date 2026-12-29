-- © 2026 VortexQ8. Vortex UI. All rights reserved.
local _, ns = ...
local L, Skin, W = ns.L, ns.Skin, ns.Widgets
local M = ns:GetModule("Market")

--[[ The lowest price of each of the last thirty days a thing was seen, for what you follow: everything on a shopping list, and
    what you look up yourself in the auction house. (Of all forty thousand items it would be a book nobody reads.) ]]
local DAYS, LOOKED, KEEP = 30, 60, 60
local function followed()
    local out = {}
    for _, list in ipairs(M.Lists and M.Lists() or {}) do
        for _, e in ipairs(list.items) do if e.id then out[tostring(e.id)] = true end end
    end
    return out
end
function M.History(key)
    local book, out = M.Book(), {}
    for day, price in ((book and book.h and book.h[tostring(key)]) or ""):gmatch("(%d+):(%d+)") do
        if M.Today() - tonumber(day) <= KEEP then out[#out + 1] = { day = tonumber(day), price = tonumber(price) } end
    end
    return out
end
local function note(book, key, price)
    local list, today = M.History(key), M.Today()
    local last = list[#list]
    if last and last.day == today then last.price = math.min(last.price, price) else list[#list + 1] = { day = today, price = price } end
    local out = {}
    for i = math.max(1, #list - DAYS + 1), #list do out[#out + 1] = list[i].day .. ":" .. list[i].price end
    book.h[key] = table.concat(out, ";")
end
function M.NoteHistory(low)
    local book = M.Book()
    if not book then return end
    book.h = book.h or {}
    local n = 0
    for _ in pairs(low) do n = n + 1 end
    if n <= LOOKED then for key, price in pairs(low) do note(book, key, price) end return end
    local mine = followed()
    for key in pairs(book.h) do if #M.History(key) == 0 then book.h[key] = nil else mine[key] = true end end
    for key in pairs(mine) do if low[key] then note(book, key, low[key]) end end
end
-- Lowest and highest of the days known, and how many there are.
function M.Range(key)
    local list = M.History(key)
    local lo, hi
    for _, e in ipairs(list) do lo, hi = math.min(lo or e.price, e.price), math.max(hi or e.price, e.price) end
    return lo, hi, #list
end

---------------------------------------------------------------- on the screen
-- One line under an item: the cheapest and the dearest day.
function M.HistoryLine(tt, key)
    local lo, hi, days = M.Range(key)
    if days < 2 then return end
    local r, g, b = ns.Theme:Color("text.primary")
    local n = NORMAL_FONT_COLOR
    tt:AddDoubleLine(L.MARKET_TIP_RANGE:format(days), M.Money(lo) .. " – " .. M.Money(hi), n.r, n.g, n.b, r, g, b)
end

-- The days as bars under a tooltip, the newest at the right; the lowest day is green, the highest red.
local HIGH, GAP = 40, 2
local chart
local function build()
    chart = CreateFrame("Frame", nil, UIParent)
    chart:SetFrameStrata("TOOLTIP")
    chart.bars = {}
    Skin:Register(chart, function(self) Skin:Panel(self, "raised", { border = "border.strong", round = W.Metrics.radius.control }) end)
end
function M.ShowChart(tt, key)
    local list = M.History(key)
    if #list < 2 then return M.HideChart() end
    if not chart then build() end
    local lo, hi = M.Range(key)
    local width = math.max(180, tt:GetWidth() or 0)
    chart:SetSize(width, HIGH + 20)
    chart:ClearAllPoints()
    chart:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", 0, -4)
    local step = math.min(18, (width - 20) / #list)
    for i = 1, math.max(#list, #chart.bars) do
        local e, b = list[i], chart.bars[i]
        if e and not b then b = W.Texture(chart, "ARTWORK", 0); chart.bars[i] = b end
        if e then
            local part = hi > lo and (e.price - lo) / (hi - lo) or 0.5
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * step, 10)
            b:SetSize(math.max(1, step - GAP), 6 + part * (HIGH - 6))
            W.Color(b, hi > lo and (e.price == lo and "state.success" or e.price == hi and "state.danger") or "accent.primary", 0.9)
        end
        if b then b:SetShown(e ~= nil) end
    end
    chart:Show()
end
function M.HideChart() if chart then chart:Hide() end end
function M.Chart() return chart end
