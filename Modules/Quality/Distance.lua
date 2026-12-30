local _, ns = ...
local L, Skin, Secret = ns.L, ns.Skin, ns.Secret
local M = ns.modules.Quality

--[[ How far away your target is, as the span between two of your spells: "8 - 25". The game tells no distance, only whether a
    spell of yours would reach, so the answer is as fine as the ranges of the spells you know. Asked five times a second, and
    only while you have a target. ]]
local OWNER = {}
local box, ticker
local reach = {} -- { harm = { { range, spell }, … }, help = { … } }, the shortest range first; nil: read again

local function add(list, range, spell)
    for _, e in ipairs(list) do if e[1] == range then return end end
    list[#list + 1] = { range, spell }
end

function M.ReadRanges()
    local out = { harm = {}, help = {} }
    local bank = Enum.SpellBookSpellBank.Player
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        for slot = info and info.itemIndexOffset + 1 or 1, info and info.itemIndexOffset + info.numSpellBookItems or 0 do
            local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
            local id = item and not item.isPassive and not item.isOffSpec and item.spellID
            local spell = id and C_Spell.GetSpellInfo(id)
            if spell and (spell.maxRange or 0) > 0 and (spell.minRange or 0) == 0 then
                if C_Spell.IsSpellHarmful(id) then add(out.harm, spell.maxRange, id) end
                if C_Spell.IsSpellHelpful(id) then add(out.help, spell.maxRange, id) end
            end
        end
    end
    for _, list in pairs(out) do table.sort(list, function(a, b) return a[1] < b[1] end) end
    return out
end

-- low, high: farther than low, at most high (nil: nothing you know reaches that far); nil when the game does not say.
function M.DistanceOf(unit, ranges)
    local foe = UnitCanAttack("player", unit)
    if Secret.IsSecret(foe) then return nil end
    local low, said = 0, false
    for _, e in ipairs(foe and ranges.harm or ranges.help) do
        local near = C_Spell.IsSpellInRange(e[2], unit)
        if not Secret.IsSecret(near) and near ~= nil then
            said = true
            if near then return low, e[1] end
            low = e[1]
        end
    end
    if said then return low, nil end
end

function M.BuildDistance(parent, name)
    local f = CreateFrame("Frame", name, parent)
    f:SetSize(90, 24)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("CENTER")
    return f
end
function M:PaintDistance(f, low, high)
    local d = self.db.distance
    Skin:TextSpec(f.text, d.text, "title", high and "text.primary" or "state.danger")
    f.text:SetText(high and L.QUALITY_DISTANCE_SPAN:format(low, high) or L.QUALITY_DISTANCE_OVER:format(low))
    f:SetSize(90, d.text.size + 8)
end

local last
local function look()
    if not reach then reach = M.ReadRanges() end
    local low, high = M.DistanceOf("target", reach)
    local key = low and (low .. ":" .. tostring(high)) or ""
    if key == last then return end
    last = key
    if low then M:PaintDistance(box, low, high); box:Show() else box:Hide() end
end

function M:ApplyDistance()
    local d = self.db.distance
    local on = self:IsEnabled() and d.enabled
    local sample = on and self:ShowsSamples()
    if on and not box then
        box = M.BuildDistance(UIParent, "VortexUI_Distance")
        self:Movable("quality.distance", box, L.QUALITY_DISTANCE, "distance", function() M:ApplyDistance() end)
    end
    if ticker then ticker:Cancel(); ticker = nil end
    last = nil
    if not on then if box then box:Hide() end return end
    self.Put(box, d)
    if sample then
        self:PaintDistance(box, 8, 25)
        box:Show()
    elseif UnitExists("target") and not UnitIsUnit("target", "player") then
        look()
        ticker = ns.Ticker(0.2, look)
    else
        box:Hide()
    end
end

function M:ListenDistance()
    ns.Events:OffAll(OWNER)
    if not (self:IsEnabled() and self.db.distance.enabled) then return end
    ns.Events:On("PLAYER_TARGET_CHANGED", OWNER, function() M:ApplyDistance() end)
    ns.Events:On("SPELLS_CHANGED", OWNER, function() reach = nil end)
end
