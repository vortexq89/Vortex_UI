local _, ns = ...
local L, Skin, W = ns.L, ns.Skin, ns.Widgets
local M = ns.modules.Quality

--[[ Loot rolls in one tidy stack: icon, name and item level, the time left, and the game's own dice to click. They replace the
    game's four roll windows, which go on behind it unseen (as small and clear as a frame can be; nothing of theirs is written),
    so switching this off brings them back at once. Every roll is your own click, and what the game asks to confirm it still asks. ]]
local OWNER = {}
local ROWS, GAP, ICON = 8, 6, 34
local PASS, NEED, GREED, TRANSMOG = 0, 1, 2, 4
local ART = { [NEED] = "need", [GREED] = "greed", [TRANSMOG] = "transmog", [PASS] = "pass" }
local NAMES = { [NEED] = "NEED", [GREED] = "GREED", [TRANSMOG] = "TRANSMOGRIFICATION", [PASS] = "PASS" } -- (the game's own words)
local box, ticker
local rolls = {} -- in the order they came: { id, time, item = {...} }

---------------------------------------------------------------- the look
local function die(row, kind)
    local b = CreateFrame("Button", nil, row)
    b:SetSize(24, 24)
    b.kind = kind
    b:SetNormalAtlas("lootroll-toast-icon-" .. ART[kind] .. "-up")
    b:SetPushedAtlas("lootroll-toast-icon-" .. ART[kind] .. "-down")
    b:SetHighlightAtlas("lootroll-toast-icon-" .. ART[kind] .. "-highlight", "ADD")
    ns.Script(b, "OnClick", function(self)
        local id = self:GetParent().roll
        if id and self.can then RollOnLoot(id, self.kind) end
    end)
    ns.Script(b, "OnEnter", function(self) W.ShowTooltip(self, _G[NAMES[self.kind]] or "", self.why) end)
    ns.Script(b, "OnLeave", W.HideTooltip)
    b:SetMotionScriptsWhileDisabled(true)
    return b
end

local function rowOf(parent)
    local r = CreateFrame("Frame", nil, parent)
    r.time = CreateFrame("StatusBar", nil, r)
    r.time:SetPoint("BOTTOMLEFT", 1, 1); r.time:SetPoint("BOTTOMRIGHT", -1, 1)
    r.time:SetHeight(3)
    r.time:SetStatusBarTexture(ns.Media.textures.WHITE)
    r.icon = CreateFrame("Button", nil, r)
    r.icon:SetSize(ICON, ICON)
    r.icon:SetPoint("LEFT", 5, 1)
    r.icon.tex = r.icon:CreateTexture(nil, "ARTWORK")
    r.icon.tex:SetAllPoints()
    Skin:ClipIcon(r.icon, r.icon.tex)
    r.icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.count = r.icon:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.count:SetPoint("BOTTOMRIGHT", -2, 2)
    ns.Script(r.icon, "OnEnter", function(self)
        if not r.roll then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetLootRollItem(r.roll)
        GameTooltip:Show()
    end)
    ns.Script(r.icon, "OnLeave", function() GameTooltip:Hide() end)
    ns.Script(r.icon, "OnClick", function() -- (dressing room, chat link)
        local link = r.roll and GetLootRollItemLink(r.roll)
        if link then HandleModifiedItemClick(link) end
    end)
    r.dice = {}
    for i, kind in ipairs({ PASS, GREED, NEED }) do
        local b = die(r, kind)
        b:SetPoint("RIGHT", -8 - (i - 1) * 28, 1)
        r.dice[kind] = b
    end
    r.dice[TRANSMOG] = die(r, TRANSMOG)
    r.dice[TRANSMOG]:SetPoint("CENTER", r.dice[GREED])
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 9, -2)
    r.name:SetPoint("RIGHT", r.dice[NEED], "LEFT", -8, 0)
    r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
    r.info = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.info:SetPoint("RIGHT", r.dice[NEED], "LEFT", -8, 0)
    r.info:SetJustifyH("LEFT"); r.info:SetWordWrap(false)
    return r
end

function M.BuildRolls(parent, name)
    local f = CreateFrame("Frame", name, parent)
    f.rows = {}
    return f
end

local function setDie(b, can, why)
    b.can, b.why = can and true or false, not can and why or nil
    b:SetEnabled(b.can)
    b:SetAlpha(b.can and 1 or 0.35)
end

-- list: { { id, left (0 to 1), item = { icon, name, quality, count, bind, level, need, greed, transmog, whyNeed, whyGreed } } }
function M:PaintRolls(f, list)
    local d = self.db.rolls
    local h = ICON + 12
    f:SetSize(d.width, h)
    for i = 1, math.max(#list, #f.rows) do
        local e = list[i]
        local r = f.rows[i]
        if e and not r then r = rowOf(f); f.rows[i] = r end
        if r then r:SetShown(e ~= nil); r.roll = e and e.id end
        if e then
            local it = e.item
            r:SetSize(d.width, h)
            r:ClearAllPoints()
            local step = (i - 1) * (h + GAP)
            r:SetPoint(d.grow == "up" and "BOTTOM" or "TOP", 0, d.grow == "up" and step or -step)
            local c = ITEM_QUALITY_COLORS[it.quality or 1] or ITEM_QUALITY_COLORS[1]
            Skin:Panel(r, "raised", { border = "border.black", round = W.Metrics.radius.box })
            Skin:Border(r.icon, "border.black")
            Skin:SetBorderColor(r.icon, c.r, c.g, c.b, 1)
            Skin:Text(r.name, "heading", "text.primary")
            Skin:Text(r.info, "small", "text.secondary")
            Skin:Text(r.count, "number", "text.primary", 12, "OUTLINE")
            r.icon.tex:SetTexture(it.icon)
            r.name:SetText(it.name)
            r.name:SetTextColor(c.r, c.g, c.b)
            r.count:SetText((it.count or 1) > 1 and it.count or "")
            local bits = {}
            if (it.level or 0) > 1 then bits[1] = L.QUALITY_ROLLS_LEVEL:format(it.level) end
            if it.bind then bits[#bits + 1] = ITEM_BIND_ON_PICKUP end
            r.info:SetText(e.said or table.concat(bits, "  ·  "))
            r.time:SetMinMaxValues(0, 1)
            r.time:SetValue(e.left)
            r.time:SetStatusBarColor(c.r, c.g, c.b)
            setDie(r.dice[NEED], it.need, it.whyNeed)
            setDie(r.dice[GREED], it.greed, it.whyGreed)
            setDie(r.dice[TRANSMOG], it.transmog)
            setDie(r.dice[PASS], true)
            r.dice[TRANSMOG]:SetShown(it.transmog)
            r.dice[GREED]:SetShown(not it.transmog)
        end
    end
end

function M.RollSamples()
    local function item(icon, name, quality, level, more)
        local it = { icon = icon, name = name, quality = quality, level = level, need = true, greed = true }
        for k, v in pairs(more or {}) do it[k] = v end
        return it
    end
    return {
        { left = 0.8, item = item("Interface\\Icons\\INV_Shield_04", L.QUALITY_ROLLS_SAMPLE1, 4, 289, { bind = true }) },
        { left = 0.45, item = item("Interface\\Icons\\INV_Chest_Plate04", L.QUALITY_ROLLS_SAMPLE2, 3, 276,
            { need = false, transmog = true }) },
    }
end

---------------------------------------------------------------- the rolls
local function reason(code)
    local text = code and _G["LOOT_ROLL_INELIGIBLE_REASON" .. code]
    return type(text) == "string" and text or nil
end
local function read(id)
    local icon, name, count, quality, bind, need, greed, _, whyNeed, whyGreed, _, _, transmog = GetLootRollItemInfo(id)
    if not name then return nil end
    local link = GetLootRollItemLink(id)
    return { icon = icon, name = name, count = count, quality = quality, bind = bind, need = need, greed = greed, transmog = transmog,
        whyNeed = reason(whyNeed), whyGreed = reason(whyGreed), level = link and C_Item.GetDetailedItemLevelInfo(link) }
end

local function tick()
    for i = #rolls, 1, -1 do
        local e = rolls[i]
        local left = GetLootRollTimeLeft(e.id) or 0
        -- (a roll that is over and never taken back by the game, or one whose number is reused: the game answers with nonsense)
        if left <= 0 or left > e.time then table.remove(rolls, i); e.gone = true else e.left = left / e.time end
        if e.gone then M:ApplyRolls() end
    end
    if box then
        for i, e in ipairs(rolls) do
            local r = box.rows[i]
            if r and r.roll == e.id then r.time:SetValue(e.left) end
        end
    end
end

local function add(id, time)
    for _, e in ipairs(rolls) do if e.id == id then return end end
    local item = read(id)
    if not item or not rolls or #rolls >= ROWS then return end
    rolls[#rolls + 1] = { id = id, time = math.max(1, time or 1), left = 1, item = item }
    M:ApplyRolls()
end
local function drop(id)
    for i = #rolls, 1, -1 do
        if not id or rolls[i].id == id then
            if id then StaticPopup_Hide("CONFIRM_LOOT_ROLL", id) end
            table.remove(rolls, i)
        end
    end
    M:ApplyRolls()
end
M.AddRoll, M.DropRoll = add, drop

-- The game's own windows: out of sight and out of the mouse's way while Vortex's stand there.
local tucked = {}
local function tuck()
    local on = M:IsEnabled() and M.db.rolls.enabled
    for i = 1, 4 do
        local f = _G["GroupLootFrame" .. i]
        if f then
            if on and not tucked[f] then
                tucked[f] = { f:GetAlpha(), f:GetScale() }
                f:SetAlpha(0); f:SetScale(0.01)
            elseif not on and tucked[f] then
                f:SetAlpha(tucked[f][1]); f:SetScale(tucked[f][2])
                tucked[f] = nil
            end
        end
    end
end

function M:ApplyRolls()
    local d = self.db.rolls
    tuck()
    local on = self:IsEnabled() and d.enabled
    local list = on and (#rolls > 0 and rolls or self:ShowsSamples() and M.RollSamples()) or {}
    if #list == 0 then
        if box then
            for _, r in ipairs(box.rows) do r.roll = nil end
            box:Hide()
        end
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    if not box then
        box = M.BuildRolls(UIParent, "VortexUI_LootRolls")
        box:SetFrameStrata("HIGH")
        self:Movable("quality.rolls", box, L.QUALITY_ROLLS, "rolls", function() M:ApplyRolls() end)
    end
    self:PaintRolls(box, list)
    self.Put(box, d)
    box:Show()
    if list == rolls and not ticker then ticker = ns.Ticker(0.1, tick) end
end
function M.RollBox() return box end -- (for the tests)

function M:ListenRolls()
    ns.Events:OffAll(OWNER)
    if not (self:IsEnabled() and self.db.rolls.enabled) then wipe(rolls) return end
    ns.Events:On("START_LOOT_ROLL", OWNER, function(_, _, id, time) add(id, time) end)
    ns.Events:On("CANCEL_LOOT_ROLL", OWNER, function(_, _, id) drop(id) end)
    ns.Events:On("CANCEL_ALL_LOOT_ROLLS", OWNER, function() drop() end)
    ns.Events:On("MAIN_SPEC_NEED_ROLL", OWNER, function(_, _, id, number, winning)
        for _, e in ipairs(rolls) do
            if e.id == id then e.said = (winning and L.QUALITY_ROLLS_AHEAD or L.QUALITY_ROLLS_YOU):format(number) end
        end
        M:ApplyRolls()
    end)
    -- what is being rolled for already (after a reload)
    for _, id in ipairs(GetActiveLootRollIDs and GetActiveLootRollIDs() or {}) do add(id, GetLootRollTimeLeft(id)) end
end
