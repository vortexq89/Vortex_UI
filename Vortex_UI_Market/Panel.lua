local _, ns = ...
local L, Skin, W = ns.L, ns.Skin, ns.Widgets
local M = ns:GetModule("Market")

--[[ The panel at the right of the auction house. It follows the window's own tabs: your shopping lists beside Buy (Shopping.lua),
    what your bags are worth beside Sell (Selling.lua), your auctions beside Auctions (Undercut.lua). Buying, posting and
    cancelling stay in the game's own pages and on your own click.
    M.PAGES[key] = { title, empty, fill(rows), head(panel) (what stands above the list; returns its height),
                     foot() -> text, enabled, click(), footTip, pick(row, button), wheel(row, delta), tip(tooltip, row) }
    row = { id, link, icon, name, count, right, below, token, … } ]]
M.PAGES = {}
local ROW, WIDTH = 46, 300
local PAGE_OF = { "shop", "sell", "mine" } -- by the number of the window's tab

local panel, page

local function drawRow(b)
    local r = b.row
    local hot = b.hover
    Skin:Panel(b, hot and "hover" or "sunken", { border = hot and "border.strong" or "border.subtle", round = W.Metrics.radius.control })
    b.icon:SetTexture(r.icon or r.id and C_Item.GetItemIconByID(r.id) or 134400) -- (the question mark: only a name to search for)
    Skin:IconZoom(b.icon, 0.08)
    b.name:SetText(r.name or r.link and r.link:gsub("[%[%]]", "") or r.id and C_Item.GetItemNameByID(r.id) or "…")
    b.count:SetText(r.count and r.count ~= 1 and tostring(r.count) or "")
    b.right:SetText(r.right or "")
    Skin:Text(b.below, "small", r.token or "text.muted")
    b.below:SetText(r.below or "")
end

local function makeRow(i)
    local b = CreateFrame("Button", nil, panel.list)
    b:SetHeight(ROW - 4)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(32, 32); b.icon:SetPoint("LEFT", 5, 0)
    b.count = W.Text(b, "number", "text.primary", "RIGHT")
    b.count:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 2, -2)
    b.right = W.Text(b, "desc", "text.primary", "RIGHT")
    b.right:SetPoint("TOPRIGHT", -8, -6)
    b.name = W.Text(b, "desc", "text.primary")
    b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, -1)
    b.name:SetPoint("RIGHT", b.right, "LEFT", -6, 0)
    b.name:SetWordWrap(false)
    b.below = W.Text(b, "small", "text.muted")
    b.below:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 8, 0)
    b.below:SetPoint("RIGHT", -8, 0)
    b.below:SetWordWrap(false)
    ns.Script(b, "OnClick", function(self, button) if page.pick then page.pick(self.row, button) end end)
    ns.Script(b, "OnEnter", function(self)
        self.hover = true; drawRow(self)
        local r = self.row
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if r.link and r.link:find("|H") then GameTooltip:SetHyperlink(r.link)
        elseif r.id then GameTooltip:SetHyperlink("item:" .. r.id)
        else GameTooltip:AddLine(r.name) end
        if page.tip then page.tip(GameTooltip, r) end
        GameTooltip:Show()
        if r.id then M.ShowChart(GameTooltip, r.id) end
    end)
    ns.Script(b, "OnLeave", function(self) self.hover = nil; drawRow(self); GameTooltip:Hide(); M.HideChart() end)
    panel.rows[i] = b
    return b
end

local function render()
    local fit = math.max(1, math.floor(panel.list:GetHeight() / ROW))
    panel.offset = math.max(0, math.min(panel.offset, #panel.data - fit))
    for i = 1, math.max(fit, #panel.rows) do
        local r = i <= fit and panel.data[panel.offset + i]
        local b = panel.rows[i]
        if r then
            b = b or makeRow(i)
            b.row = r
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW); b:SetPoint("RIGHT")
            drawRow(b)
            b:Show()
        elseif b then b:Hide() end
    end
    panel.none:SetShown(#panel.data == 0)
    local more = #panel.data - fit - panel.offset
    panel.more:SetText(more > 0 and L.MARKET_MORE:format(more) or "")
end

local function build(ah)
    panel = CreateFrame("Frame", "VortexUI_MarketPanel", ah)
    panel:SetWidth(WIDTH)
    panel:SetPoint("TOPLEFT", ah, "TOPRIGHT", 6, 0); panel:SetPoint("BOTTOMLEFT", ah, "BOTTOMRIGHT", 6, 0)
    panel:EnableMouse(true)
    panel.rows, panel.data, panel.offset, panel.heads = {}, {}, 0, {}
    Skin:Register(panel, function(self) Skin:Panel(self, "raised", { border = "border.strong", shadow = 16 }) end)
    panel.icon = W.Icon(panel, "gold", 20, "accent.primary"); panel.icon:SetPoint("TOPLEFT", 12, -12)
    panel.title = W.Text(panel, "heading", "text.primary"); panel.title:SetPoint("LEFT", panel.icon, "RIGHT", 8, 0)
    panel.list = CreateFrame("Frame", nil, panel)
    panel.list:SetPoint("BOTTOMRIGHT", -12, 64)
    panel.list:EnableMouseWheel(true)
    ns.Script(panel.list, "OnMouseWheel", function(_, delta)
        for _, b in ipairs(panel.rows) do
            if b:IsShown() and b:IsMouseOver() and IsShiftKeyDown() and page.wheel then page.wheel(b.row, delta); return end
        end
        panel.offset = panel.offset - delta
        render()
    end)
    ns.Script(panel.list, "OnSizeChanged", function() if page then render() end end)
    panel.none = W.Text(panel.list, "desc", "text.muted", "CENTER")
    panel.none:SetPoint("TOPLEFT", 10, -30); panel.none:SetPoint("RIGHT", -10, 0); panel.none:SetWordWrap(true)
    panel.more = W.Text(panel, "small", "text.muted", "CENTER"); panel.more:SetPoint("BOTTOM", 0, 48)
    panel.foot = W:Button(panel, "", "primary", nil, WIDTH - 24)
    panel.foot:SetPoint("BOTTOM", 0, 12)
    panel.foot.onClick = function() page.click(); M.RefreshPanel() end
    ns.HookScript(panel.foot, "OnEnter", function(self)
        if page.footTip then W.ShowTooltip(self, self.label:GetText(), page.footTip) end
    end)
    ns.HookScript(panel.foot, "OnLeave", function() W.HideTooltip() end)
end

local function draw()
    local ah = _G.AuctionHouseFrame
    if not ah or not ah:IsShown() and not M.drawing then return end
    local on = M:IsEnabled() and M.db.panel
    if not on then if panel then panel:Hide() end return end
    if not panel then build(ah) end
    local key = PAGE_OF[PanelTemplates_GetSelectedTab(ah) or 1] or "shop"
    if page ~= M.PAGES[key] then panel.offset = 0 end
    page = M.PAGES[key]
    panel.title:SetText(page.title)
    for k, h in pairs(panel.heads) do h:SetShown(k == key) end
    local top = 42
    if page.head then
        if not panel.heads[key] then
            local h = CreateFrame("Frame", nil, panel)
            h:SetPoint("TOPLEFT", 12, -top); h:SetPoint("RIGHT", -12, 0)
            panel.heads[key] = h
            h.tall = page.head(h)
            h:SetHeight(h.tall)
        end
        if page.paintHead then page.paintHead(panel.heads[key]) end
        top = top + panel.heads[key].tall + 8
    end
    panel.list:SetPoint("TOPLEFT", 12, -top)
    panel.data = {}
    page.fill(panel.data)
    panel.none:SetText(page.empty)
    render()
    local text, enabled = page.foot()
    panel.foot:SetText(text)
    panel.foot:SetEnabledState(enabled)
    panel:Show()
end

local soon
function M.RefreshPanel()
    if soon then return end
    soon = true
    ns.After(0.05, function() soon = nil; draw() end)
end
function M.DrawPanel() draw(); return panel end

local hooked
function M.StartPanel()
    local E = ns.Events
    E:On("AUCTION_HOUSE_SHOW", M.PAGES, function()
        if not hooked then
            hooked = true
            ns.Hook(AuctionHouseFrame, "SetDisplayMode", M.RefreshPanel)
        end
        M.RefreshPanel()
    end)
    E:On("BAG_UPDATE_DELAYED", M.PAGES, function() if panel and panel:IsVisible() then M.RefreshPanel() end end)
    E:On("GET_ITEM_INFO_RECEIVED", M.PAGES, function() if panel and panel:IsVisible() then M.RefreshPanel() end end)
end
function M.StopPanel()
    ns.Events:OffAll(M.PAGES)
    if panel then panel:Hide() end
end
