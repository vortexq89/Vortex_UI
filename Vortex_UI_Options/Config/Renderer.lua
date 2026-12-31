local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin
local Config = ns.Config
local Page = Config.Page
local text = Page.Text

--[[ Builds a page of the settings window from a schema, ns.options[moduleKey]: a list of items, in the order they stand.

    header (starts a section), tab (starts a sub-page; preview = false: no preview there), scope (the element chips),
    preview (the live sample, Previews/), description (a line of words), and the rows: toggle, range (slider and number box),
    select, font, texture, sound, style (border / shadow / backdrop samples), color (classToken adds the Class and Theme
    chips), colors (a group of swatches), input, key, button, custom.
    Any row may carry cog = { items }: sub-options in a popover behind a cog button, or on the page itself under their row
    (inline = true, and every text row). Keys may contain "@": it stands for the element picked in the chips.

    A page is a header that stays put, the element chips and the live preview under it, and one column of sections that
    scrolls. The pieces: PageHeader, Elements, PreviewCard, Sections, Rows; what a row reads and
    writes: Values.

    The rows of a tab are made when it is first opened (page:BuildTab): most of what a page costs is on tabs nobody looks at.
    What has to know every setting of the page, open or not, goes through page.items, in the order of the schema:
    { item =, m = its module, tab =, note = true (words, not a setting) }, and page:RowOf(entry) makes the row if need be.
    page.rows and page.cards hold what is there already. ]]
local PAD, CARD_GAP, TAB_BAR_H = Page.PAD, 12, 40
Config.CARD_GAP_MAX = CARD_GAP + 8 -- the page-spacing test: more than this between two sections is an empty band
Config.TAB_BAR_H = TAB_BAR_H

function Config.BuildModulePage(parent, key)
    local m = ns.modules[key]
    if m and m.placeholder then return Config.BuildSchemaPage(parent, m, Config.placeholderSchema) end
    return Config.BuildSchemaPage(parent, m, ns.options[key])
end

---------------------------------------------------------------- tabs
function Page.TabBar(page, items)
    local h = page.header
    h.tabBar = W:Tabs(h, items)
    h.tabBar:SetPoint("BOTTOMLEFT", PAD - 12, 1); h.tabBar:SetPoint("BOTTOMRIGHT", -PAD, 1)
    page.headerH = Page.HeaderHeight() + TAB_BAR_H
    h:SetHeight(page.headerH)
    return h.tabBar
end

-- Pages that belong together (Config.FAMILIES): the tab strip leads from one to the next. Each stays a page of its own,
-- built when it is first opened, so six pages of rows cost nothing until they are looked at.
local function makeFamily(page, key)
    local family = Config:FamilyOf(key)
    if not family then return end
    local items = {}
    for i, k in ipairs(family.pages) do items[i] = { value = k, label = (Config:EntryInfo(k)) } end
    local bar = Page.TabBar(page, items)
    bar:SetValue(key)
    bar.onChange = function(_, v)
        bar:SetValue(key) -- this page keeps its own tab lit: the other page shows its own strip
        W.HidePopover()
        Config:Show(v)
    end
    page.header.title:SetText(L[family.label])
end

-- The sub-pages. page.tabs is what search, links and the tests use: SetValue / GetValue / onChange.
local function makeTabs(page, key)
    local items = {}
    for i, t in ipairs(page.tabList) do items[i] = { value = i, label = t.label } end
    local bar, tabs = Page.TabBar(page, items), { value = 1 }
    page.tabs = tabs
    bar.onChange = function(_, v) tabs.onChange(tabs, v) end
    function tabs:SetValue(v) self.value = v; page.tab = v; bar:SetValue(v) end
    function tabs:GetValue() return self.value end
    tabs.onChange = function(_, v)
        local ui = ns.DB.sv.global.ui
        if type(ui.lastTab) ~= "table" then ui.lastTab = {} end
        ui.lastTab[key] = v
        tabs:SetValue(v)
        if page.preview then page.preview.touched = nil end
        W.HidePopover()
        page:Layout()
        page.scroll:SetVerticalScroll(0)
        page.scroll:UpdateBar()
        if Config.LayoutSidebar and Config.current == key then Config:LayoutSidebar() end
    end
    -- the sub-page last open on this module opens again
    local last = type(ns.DB.sv.global.ui.lastTab) == "table" and ns.DB.sv.global.ui.lastTab[key]
    if type(last) == "number" and page.tabList[last] then tabs:SetValue(last) end
end

---------------------------------------------------------------- rows from the schema
local function addRow(card, row, entry)
    row.section, row.card = card.title, card
    card.rows[#card.rows + 1] = row
    if entry then entry.row = row end
end

--[[ A small heading inside a section, over the rows of one thing: an item of the type "group" in the schema, or by itself
    over each text where a section holds several. Under it no row says the name again: a font is "Font" there, a switch "Show". ]]
local SHORT = { font = "FONT", toggle = "SHOW", select = "UF_SHOWS" }
local function addSubhead(page, m, card, item)
    local head = Page.Note(card, page, m, item.textRow and { label = item.label, hidden = item.hidden } or item)
    head.isSubhead = true
    card.group, card.groupText = item.label, item.textRow and item or nil -- (whose heading it is: a text's own, or one to come)
    Skin:Register(head, function(self) Skin:Text(self.text, "heading", "accent.primary", 13) end)
    addRow(card, head)
end

-- What a row is called: the short word where the heading over it, or a section that is about this one text, names the thing already.
local function nameRow(card, row, entry, texts)
    local item = entry.item
    local own = item.textRow and texts == 1 and not entry.lone
    local headed = card.group and (card.groupText == item or text(item.label) == text(card.group))
    local short = (own or headed) and SHORT[item.type]
    if short then row.label:SetText(L[short]) end
    if item.type == "colors" and card.header:GetText() == text(item.label) then row:Untitled() end
end

local function addItem(page, m, card, entry, texts)
    local item = entry.item
    if item.type == "group" then return addSubhead(page, m, card, item) end
    local inline = Page.IsInline(item)
    if inline and item.textRow then
        if card.group and not card.groupText then card.groupText = item
        elseif texts > 1 or entry.lone then addSubhead(page, m, card, item) end
    end
    local subs = entry.subs or {}
    local row = item.type == "description" and Page.Note(card, page, m, item) or Page.Row(card, page, m, item)
    nameRow(card, row, entry, texts)
    if item.gate and item.type == "toggle" and #card.rows == 0 and card.hasHeader then card.gateRow = row end
    -- (whether a text shows comes before what it looks like)
    local shown = item.textRow and subs[1] and subs[1].item.label == "SHOW" and 1 or 0
    if shown == 1 then addRow(card, Page.Row(card, page, m, subs[1].item), subs[1]) end
    addRow(card, row, entry)
    for i = shown + 1, #subs do addRow(card, Page.Row(card, page, m, subs[i].item), subs[i]) end
end

-- A single text among other settings goes to the end of its section under a heading of its own, so nothing after it reads as
-- its part. A section that is all about one text (it starts with it, or with what it shows) needs neither.
local function loneText(section)
    local list = section.entries
    if section.texts ~= 1 then return nil end
    for i, entry in ipairs(list) do
        if entry.item.type == "group" then return nil end
        if entry.item.textRow then
            for k = 1, i - 1 do
                if list[k].item.type ~= "select" or not (list[k].item.keywords or ""):find("tags text", 1, true) then return i end
            end
            return nil
        end
    end
end

-- What the schema says about an item, before any row of it is there. An inline cog's rows follow its row on the page; they
-- take its disabled and hidden rules.
local function describe(page, m, section, item)
    local function entryOf(it)
        local e = { item = it, m = Config.RowOwner(m, it), tab = section.tab,
            note = it.type == "description" or it.type == "group" or nil }
        page.items[#page.items + 1] = e
        return e
    end
    local entry = entryOf(item)
    section.entries[#section.entries + 1] = entry
    if not Page.IsInline(item) then return end
    if item.textRow then section.texts = section.texts + 1 end
    entry.subs = {}
    for i, sub in ipairs(item.cog) do
        entry.subs[i] = entryOf(setmetatable({ disabled = ns.Opt.Either(item.disabled, sub.disabled),
            hidden = ns.Opt.Either(item.hidden, sub.hidden) }, { __index = sub }))
    end
end

-- Whether a row, or one behind its cog, edits the element picked in the chips.
local function scoped(item)
    for _, key in ipairs(item.keys or { item.key }) do
        if type(key) == "string" and key:find("@", 1, true) then return true end
    end
    for _, sub in ipairs(item.cog or {}) do if scoped(sub) then return true end end
    return false
end

local function addTab(page, tab)
    page.tabList[#page.tabList + 1] = { label = text(tab.label), noPreview = tab.preview == false, close = tab.close,
        alone = tab.alone }
end

local function addScope(page, m, item)
    if page.plain then return Page.Scope(page, m, item) end
    page.tops[#page.tops + 1] = Page.Elements(page, m, item)
end

-- page.few: the fine-tuning rows of the tabs that have no more than two of them
local FEW = 2
local function findFew(page)
    local of = {}
    for _, entry in ipairs(page.items) do
        if Config.IsAdvanced(entry.item) then
            of[entry.tab] = of[entry.tab] or {}
            table.insert(of[entry.tab], entry.item)
        end
    end
    page.few = {}
    for _, list in pairs(of) do
        if #list <= FEW then for _, item in ipairs(list) do page.few[item] = true end end
    end
end

local function addItems(page, m, schema)
    local section
    for _, item in ipairs(schema) do
        local t = item.type
        if t == "header" or t == "tab" then section = nil end
        if t == "tab" then
            addTab(page, item)
        elseif t == "scope" then
            addScope(page, m, item)
        elseif t == "preview" then
            Page.Preview(page, m, item)
        else
            if not section then
                section = { head = item, tab = math.max(1, #page.tabList), entries = {}, texts = 0 }
                page.sections[#page.sections + 1] = section
            end
            if t ~= "header" then describe(page, m, section, item) end
            local tab = page.tabList[#page.tabList]
            if tab then tab.scoped = tab.scoped or scoped(item) end
        end
    end
    for _, s in ipairs(page.sections) do
        local i = loneText(s)
        if i then
            s.entries[i].lone = true
            table.insert(s.entries, table.remove(s.entries, i))
        end
    end
    findFew(page)
    if #page.sections == 0 and #page.tops == 0 and not page.pinned then -- a module without settings says so
        local card = W:Card(page.scroll.child, nil)
        card.rows, card.tab = { Page.Note(card, page, m, { text = "NO_OPTIONS" }) }, 1
        page.cards[1] = card
    end
end

---------------------------------------------------------------- the fixed area
-- A module that is off says so once, with its switch, instead of a page of settings that seem to do nothing. The
-- settings stay editable and apply when it is turned on.
local function buildOffBanner(page, m)
    local b = CreateFrame("Frame", nil, page)
    b:SetHeight(44)
    b:SetFrameLevel(page.scroll:GetFrameLevel() + 12)
    b.icon = W.Icon(b, "warning", 16, "state.warning")
    b.icon:SetPoint("LEFT", 16, 0)
    b.on = W:Button(b, L.MODULE_OFF_TURN_ON, "primary", "check")
    b.on:SetHeight(28)
    b.on:SetPoint("RIGHT", -12, 0)
    b.on.onClick = function() ns:SetModuleEnabled(m.key, true) end
    b.text = W.Text(b, "body", "text.primary", "LEFT")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 10, 0); b.text:SetPoint("RIGHT", b.on, "LEFT", -12, 0)
    b.text:SetWordWrap(false)
    b.text:SetText(L.MODULE_OFF_BANNER:format(text(m.label)))
    b.fill = W.Texture(b, "BACKGROUND", 0)
    Skin:RoundFill(b, b.fill, W.Metrics.radius.card)
    Skin:SetRound(b, W.Metrics.radius.card)
    Skin:Border(b)
    Skin:Register(b, function(f)
        local r, g, bl = ns.Theme:Color("state.warning")
        f.fill:SetVertexColor(r, g, bl, 0.10)
        Skin:SetBorderColor(f, r, g, bl, 0.45)
        W.Color(f.icon, "state.warning")
        Skin:Text(f.text, "body", "text.primary")
    end)
    return b
end

-- Both return where the area ends now.
local function placeOffBanner(page, top, width)
    local m, b = page.m, page.offBanner
    if m.locked or m.placeholder or not m.IsEnabled or m:IsEnabled() then
        if b then b:Hide() end
        return top
    end
    b = b or buildOffBanner(page, m)
    page.offBanner = b
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -(top + 10))
    b:SetWidth(width)
    b:Show()
    return top + 10 + b:GetHeight() + 4
end

local function placePreview(page, top, width)
    local card = page.pinned
    if not card then return top end
    -- a tab that styles nothing on the sample (zones, sounds, behaviour) shows no preview
    local tab = page.tabList[page.tab]
    if tab and tab.noPreview then card:Hide(); return top end
    -- a tab about details (auras, texts) asks the sample to come closer
    card.pane.alone = tab and tab.alone
    if card.pane.close ~= (tab and tab.close) then
        card.pane.close = tab and tab.close
        card.pane:Redraw()
    end
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -(top + 4))
    card:SetWidth(width)
    card:Apply()
    card:Show()
    return top + 4 + card:GetHeight() + 8
end

-- The simple view says how much it leaves out on this tab, and one click shows it. -> where the page ends now
local function placeMore(page, y, width)
    local n = 0
    for _, entry in ipairs(page.items) do
        if (entry.tab == page.tab or not page.tabs) and Page.SimpleHides(page, entry.item)
            and not (entry.item.hidden and entry.item.hidden(entry.m, page.scope and page.scope.unit)) then n = n + 1 end
    end
    local b = page.more
    if n == 0 then
        if b then b:Hide() end
        return y
    end
    if not b then
        b = W:Button(page.scroll.child, "", "secondary", "chevron-down")
        b:SetHeight(32)
        b.onClick = function() Config:SetSimple(false) end
        page.more = b
    end
    b:SetText(L.MORE_SETTINGS:format(n))
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", page.scroll.child, "TOPLEFT", PAD, -y)
    b:SetWidth(width)
    b:Show()
    return y + 32 + CARD_GAP
end

---------------------------------------------------------------- the page
local Methods = {}

-- The rows of one section, on from where it was left. till: when to leave it again. -> whether it is finished
local function buildSection(page, section, made, till)
    if not section.card then
        section.card = Page.Section(page, page.m, page.scroll.child, section.head, section.tab)
        section.card:Hide() -- (until the layout puts it somewhere: its tab may not be the open one)
        section.next = 1
    end
    local rows = section.card.rows
    local from = section.next == 1 and 0 or #rows
    while section.entries[section.next] and not (till and GetTimePreciseSec() > till) do
        addItem(page, page.m, section.card, section.entries[section.next], section.texts)
        section.next = section.next + 1
    end
    for i = from + 1, #rows do made[#made + 1] = rows[i] end
    return section.entries[section.next] == nil
end

-- Makes the sections of a tab (nil: the open one) with their rows. -> the new rows, or nil when they were there.
-- part: no longer than SLICE; the rest comes with the next layouts, so opening a long page never holds the game up.
local SLICE = 0.012 -- s
function Methods:BuildTab(tab, part)
    tab = tab or self.tab
    if self.built[tab] or part and self.sliced[tab] == GetTime() then return nil end -- (one slice a frame, however often it is laid out)
    if part then self.sliced[tab] = GetTime() end
    local made, done, till = {}, true, part and GetTimePreciseSec() + SLICE or nil
    for _, section in ipairs(self.sections) do
        if done and section.tab == tab then done = buildSection(self, section, made, till) end
    end
    self.built[tab] = done or nil
    if #made == 0 then return nil end
    wipe(self.cards); wipe(self.rows) -- (in the order of the schema, whichever tab was opened first)
    for _, section in ipairs(self.sections) do
        if section.card then
            self.cards[#self.cards + 1] = section.card
            for _, row in ipairs(section.card.rows) do self.rows[#self.rows + 1] = row end
        end
    end
    return made
end

local function openTab(page, tab, part)
    ns.Widgets.HideTooltip() -- (the row it spoke about goes without the pointer leaving it)
    for _, row in ipairs(page:BuildTab(tab, part) or {}) do row:Refresh() end
    if page.built[tab or page.tab] or page.waiting then return end
    page.waiting = true
    ns.After(0, function()
        page.waiting = nil
        if page:IsVisible() then page:Layout() end
    end)
end

function Methods:RowOf(entry)
    openTab(self, entry.tab)
    return entry.row
end

-- Whether nothing on the open tab goes by the picked element (then its chips only choose what the sample shows).
function Methods:TabIsShared()
    local tab = self.tabList[self.tab]
    return tab ~= nil and not tab.scoped, tab
end

function Methods:SetTab(v)
    if self.tabs then self.tabs.onChange(self.tabs, v) end
end

-- a section shows on the open tab unless its header hides it for the element
function Methods:OnTab(card)
    if card.hideIf and card.hideIf(self.m, self.scope and self.scope.unit) then return false end
    return not self.tabs or card.tab == self.tab
end

function Methods:Layout()
    openTab(self, self.tab, true)
    local child, scroll = self.scroll.child, self.scroll
    local width = math.max(320, child:GetWidth() - 2 * PAD)
    -- header, element chips, preview, "this module is off"; the scroll starts under them
    local top = self.headerH
    local shared, tab = self:TabIsShared()
    -- (nothing left to choose: no sample here, or a tab about something else than the elements)
    local chips = not (shared and (tab.noPreview or tab.alone or not self.pinned))
    for _, t in ipairs(self.tops) do
        t:SetShown(chips)
        if chips then
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", self, "TOPLEFT", PAD, -(top + 10))
            t:Arrange(width)
            top = top + 10 + t:GetHeight()
        end
    end
    if chips and #self.tops > 0 then top = top + 6 end
    top = placeOffBanner(self, placePreview(self, top, width), width)
    if self.fixedTop ~= top then
        self.fixedTop = top
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", 0, -top)
        scroll:SetPoint("BOTTOMRIGHT", -10, 0)
    end
    local y = 14 -- a little air above the first section
    for _, card in ipairs(self.cards) do
        local on = self:OnTab(card) and Page.LayoutSection(self, self.m, card, width) and true or false
        card:SetShown(on)
        if on then
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", child, "TOPLEFT", PAD, -y)
            y = y + card:GetHeight() + CARD_GAP
        end
    end
    if self.built[self.tab] then y = placeMore(self, y, width) end
    child:SetHeight(y + PAD) -- the last row clears the footer's edge at full scroll
    scroll:UpdateBar()
    if self.header then self.header:Changed() end
end

-- every row reads its value again and decides anew whether it shows
function Methods:RefreshRows()
    self.simpleGen = Config.simpleGen
    for _, row in ipairs(self.rows) do row:Refresh() end
    for _, row in ipairs(self.cogRows or {}) do row:Refresh() end
    self:Layout()
end

function Methods:Refresh()
    if self.header then self.header:Refresh() end
    self:RefreshRows()
end

function Methods:FocusKey(k)
    for _, entry in ipairs(self.items) do
        if entry.item.key == k then self:Focus(entry.item); return true end
    end
    local item = Config.ItemFor(self, self.m, k) -- (in a cog: its row)
    if item then self:Focus(item) end
    return item ~= nil
end

local function owns(entry, item)
    return entry.item == item or entry.item.cog ~= nil and tContains(entry.item.cog, item)
end

-- brings the row to the screen, whatever hides it (another tab, the simple view, a folded section), and lets it flash
local function focusRow(page, row)
    local card, scroll = row.card, page.scroll
    if row.hiddenState and Config.IsAdvanced(row.item) then
        page.reveal = page.reveal or {}
        page.reveal[row.item] = true
        row:Refresh()
    end
    if page.tabs and card.tab ~= page.tab then
        page.tabs:SetValue(card.tab)
        if Config.current == page.m.key then Config:LayoutSidebar() end
    end
    if card.collapsed then Page.Fold(card, false) end
    page:Layout()
    -- (a row that does not apply now has no place to scroll to)
    local from, to = scroll.child:GetTop(), row:GetTop()
    if from and to then
        -- (the game knows how far a tab scrolls one frame after it was laid out: a tab just opened stood at its top)
        scroll:UpdateScrollChildRect()
        local range = math.max(scroll:GetVerticalScrollRange(), scroll.child:GetHeight() - scroll:GetHeight())
        scroll:SetVerticalScroll(math.max(0, math.min(range, from - to - 40)))
        scroll:UpdateBar()
    end
    row:Flash()
    page:MarkEditing(card)
end

function Methods:Focus(item)
    for _, entry in ipairs(self.items) do
        local row = owns(entry, item) and self:RowOf(entry)
        if row then focusRow(self, row) end
    end
end

Methods.MarkEditing = Page.MarkEditing

-- a setting of this module changed, here or anywhere else
local function changed(page, moduleKey)
    if not page:IsShown() or moduleKey ~= page.m.key then return end
    for _, row in ipairs(page.rows) do
        if row.item.disabled or row.item.hidden or row.card.gateRow then row:Refresh()
        elseif row.reset then row.reset:SetShown(row:IsModified()) end
    end
    for _, row in ipairs(page.cogRows or {}) do
        if row.item.disabled or row.item.hidden then row:Refresh() end
    end
    Page.ArrangeCogs(page)
    page:Layout()
end

-- m: a module, or a table like one: { key, label, desc, icon, locked = true (no switch), db = {} }.
-- plain: nothing but the rows, for a page inside another one (the Studio, which says whose they are: page.scope.unit).
function Config.BuildSchemaPage(parent, m, schema, plain)
    local page = CreateFrame("Frame", nil, parent)
    page.m, page.schema = m, schema or {}
    page.cards, page.rows, page.tops, page.tabList, page.tab = {}, {}, {}, {}, 1
    page.sections, page.items, page.built, page.sliced = {}, {}, {}, {}
    page.plain, page.headerH = plain, plain and 0 or Page.HeaderHeight()
    page.scroll = W:Scroll(page)
    page.scroll:SetPoint("TOPLEFT", 0, -page.headerH)
    page.scroll:SetPoint("BOTTOMRIGHT", -10, 0)
    if not plain then
        page.header = Page.Header(page, m)
        page.header:SetPoint("TOPLEFT"); page.header:SetPoint("TOPRIGHT")
    end
    addItems(page, m, page.schema)
    if #page.tabList > 1 then makeTabs(page, m.key) end
    makeFamily(page, m.key)
    for name, method in pairs(Methods) do page[name] = method end
    page:BuildTab(nil, true)

    ns.HookScript(page, "OnHide", function()
        W.HidePopover()
        Config.EndHoverPreview()
    end)
    -- the simple view was switched in the footer while this page was closed
    ns.HookScript(page, "OnShow", function(self) if self.simpleGen ~= Config.simpleGen then self:RefreshRows() end end)
    -- the first layout can run before the scroll frame has a size
    ns.HookScript(page.scroll, "OnSizeChanged", function() page:Layout() end)
    ns.Events:Listen("VUI_SETTING_CHANGED", page, function(_, _, moduleKey) changed(page, moduleKey) end)
    return page
end
