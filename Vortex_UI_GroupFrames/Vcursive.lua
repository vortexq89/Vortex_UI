local _, ns = ...
local L, Skin, Secret = ns.L, ns.Skin, ns.Secret
local M = ns.modules.GroupFrames

--[[ Vcursive: a small square for everybody in your group. It lights up in the colour of a magic, curse, poison or disease you can
    take off that player, and one click takes it off, in a fight too. Works beside any raid frames, Vortex's or not.

    Who has what is asked and drawn by the game's own aura container (ns.AuraSet), so nothing here reads an aura. The squares are
    buttons of a secure group header: who stands where follows the roster by itself, in a fight as well, sorted by role if you
    like and only for the roles you look after. What a click casts is written on them out of a fight.

    By role: three keys cast the removal on your tank, your healer or yourself without a click, one more on whoever the mouse is
    on. The game lets no addon choose a player in a fight by what they carry, so a key always means the same player: the first
    tank, or the first other healer, of the group as it was when the fight began. ]]
local C = {}
M.Vcursive = C

---------------------------------------------------------------- what you can take off
-- every spell that takes something harmful off a friend, by class, the stronger first
local SPELLS = ns.flavor == "forever" and {
    PRIEST = { 527, 552, 528 }, -- spellIDs(forever): Dispel Magic, Abolish Disease, Cure Disease
    PALADIN = { 4987, 1152 }, -- spellIDs(forever): Cleanse, Purify
    DRUID = { 2782, 2893, 8946 }, -- spellIDs(forever): Remove Curse, Abolish Poison, Cure Poison
    SHAMAN = { 526, 2870 }, -- spellIDs(forever): Cure Poison, Cure Disease
    MAGE = { 475 }, -- spellIDs(forever): Remove Lesser Curse
} or {
    PRIEST = { 527, 213634 }, -- spellIDs(retail): Purify, Purify Disease
    PALADIN = { 4987, 213644 }, -- spellIDs(retail): Cleanse, Cleanse Toxins
    DRUID = { 88423, 2782 }, -- spellIDs(retail): Nature's Cure, Remove Corruption
    SHAMAN = { 77130, 51886 }, -- spellIDs(retail): Purify Spirit, Cleanse Spirit
    MONK = { 115450, 218164 }, -- spellIDs(retail): Detox, Detox
    EVOKER = { 360823, 365585, 374251 }, -- spellIDs(retail): Naturalize, Expunge, Cauterizing Flame
    MAGE = { 475 }, -- spellIDs(retail): Remove Curse
}
C.SPELLS = SPELLS

-- The names of those you know now, the stronger first. A cast by its name takes the highest rank.
function C.Known()
    local _, class = UnitClass("player")
    local out = {}
    for _, id in ipairs(SPELLS[class] or {}) do
        local ok, yes = pcall(C_SpellBook.IsSpellKnown, id)
        local name = ok and yes and C_Spell.GetSpellName(id)
        if name and not Secret.IsSecret(name) then out[#out + 1] = name end
    end
    return out
end

-- What a mouse button does: "auto" takes the first (left) or the next (right, middle) of your spells, and targets without one.
function C.Click(what, text, known, place)
    if what == "auto" then
        if known[place] then return "spell", known[place] end
        return "target"
    end
    if what == "spell" then
        text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
        if text ~= "" then return "spell", text end
        return "target"
    end
    return what
end

---------------------------------------------------------------- the header
local ROLES = { { "tank", "TANK" }, { "healer", "HEALER" }, { "damage", "DAMAGER" } }
-- The attributes of the header for settings v. Pure, for the tests.
function C.Attributes(v)
    local on = {}
    for _, r in ipairs(ROLES) do if v[r[1]] then on[#on + 1] = r[2] end end
    local across = math.max(1, v.perRow)
    return {
        point = "LEFT", xOffset = v.spacing, yOffset = 0, unitsPerColumn = across, maxColumns = math.ceil(40 / across),
        columnSpacing = v.spacing, columnAnchorPoint = "TOP", sortMethod = "INDEX",
        groupBy = v.sort == "role" and "ASSIGNEDROLE" or v.sort == "group" and "GROUP" or nil,
        groupingOrder = v.sort == "role" and "TANK,HEALER,DAMAGER,NONE" or v.sort == "group" and "1,2,3,4,5,6,7,8" or nil,
        -- (somebody without a role is there as long as no role is left out)
        roleFilter = #on < #ROLES and table.concat(on, ",") or nil,
        showParty = true, showRaid = true, showPlayer = true, showSolo = v.solo and true or false,
    }, #on > 0
end
local NAMES = { "point", "xOffset", "yOffset", "unitsPerColumn", "maxColumns", "columnSpacing", "columnAnchorPoint", "sortMethod",
    "groupBy", "groupingOrder", "roleFilter", "showParty", "showRaid", "showPlayer", "showSolo" }

local INIT = [[
    local header = self:GetParent()
    self:SetWidth(header:GetAttribute("vortex-size") or 24)
    self:SetHeight(header:GetAttribute("vortex-size") or 24)
    self:SetAttribute("toggleForVehicle", true)
    header:CallMethod("VortexInit", self:GetName())
]]
local MAX = 40
local holder, header
local squares = {}
C.squares = squares

local function spots(v)
    return { { filter = M.DispelFilter(true), style = v.look == "icon" and "icon" or "square", types = true, point = "CENTER",
        x = 0, y = 0, size = v.size, sort = "unit" } }
end

local look -- the spots of the settings in use: the same table again tells the set that nothing changed
local function dress(b, own)
    local v = M.db.vcursive
    b:SetSize(v.size, v.size)
    Skin:Backdrop(b, { alpha = v.idle, color = false, style = "solid" }, "bg.sunken")
    Skin:BorderSpec(b, { style = "solid", size = 1, color = false, shadow = "none", round = 2 }, "border.black")
    if not own then
        look = look or spots(v)
        own = look
    end
    b.Set:Layout(own, M:Profile("raid").auras)
end

local function setUnit(b, unit)
    b.unit = unit
    b.Set:SetUnit(unit, unit and UnitGUID(unit))
end

local function init(_, name)
    local b = _G[name]
    if type(b) ~= "table" or b.IsVcursive == true then return end
    b.IsVcursive = true
    b.Set = ns.AuraSet.New(b, b)
    ns.HookScript(b, "OnAttributeChanged", function(self, attribute, value)
        if attribute == "unit" then setUnit(self, type(value) == "string" and value ~= "" and value or nil) end
    end)
    ns.HookScript(b, "OnEnter", function(self)
        if self.unit and not InCombatLockdown() then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetUnit(self.unit)
            GameTooltip:Show()
        end
    end)
    ns.HookScript(b, "OnLeave", function() GameTooltip:Hide() end)
    squares[#squares + 1] = b
    dress(b)
end

local BUTTONS = { { "left", 1 }, { "right", 2 }, { "middle", 3 } }
local function writeClicks(b, v, known)
    b:RegisterForClicks("AnyUp")
    for place, e in ipairs(BUTTONS) do
        local kind, spell = C.Click(v[e[1]], v[e[1] .. "Text"], known, place)
        b:SetAttribute("type" .. e[2], kind)
        b:SetAttribute("spell" .. e[2], spell)
    end
end

---------------------------------------------------------------- keys by role
local KEYS = { "tank", "healer", "self", "mouse" }
local FIXED = { self = "player", mouse = "mouseover" }
local owner, keyButtons = nil, {}
-- The first player of the group with that role (the first other one, for healers).
function C.UnitOfRole(role)
    for i = 1, IsInRaid() and GetNumGroupMembers() or GetNumSubgroupMembers() do
        local unit = (IsInRaid() and "raid" or "party") .. i
        local has = UnitGroupRolesAssigned(unit)
        if not Secret.IsSecret(has) and has == role and not UnitIsUnit(unit, "player") then return unit end
    end
end

local function applyKeys(v, spell, off)
    if not owner then
        if off then return end
        owner = CreateFrame("Frame")
        for _, key in ipairs(KEYS) do
            local b = CreateFrame("Button", "VortexUI_Vcursive_" .. key, UIParent, "SecureActionButtonTemplate")
            b:Hide()
            b:RegisterForClicks("AnyUp", "AnyDown")
            keyButtons[key] = b
        end
    end
    ClearOverrideBindings(owner)
    if off or not spell then return end
    for _, key in ipairs(KEYS) do
        local b, text = keyButtons[key], tostring(v.keys[key] or ""):upper()
        local unit = FIXED[key] or C.UnitOfRole(key == "tank" and "TANK" or "HEALER")
        b:SetAttribute("type", unit and "spell" or nil) -- (nobody has that role: the key does nothing)
        b:SetAttribute("spell", spell)
        b:SetAttribute("unit", unit)
        if text ~= "" and not text:find("[^%w%-]") then SetOverrideBindingClick(owner, true, text, b:GetName(), "LeftButton") end
    end
end

---------------------------------------------------------------- all of it (out of a fight)
local function make()
    holder = CreateFrame("Frame", "VortexUI_VcursiveHolder", UIParent)
    holder:SetSize(1, 1)
    header = CreateFrame("Frame", "VortexUI_Vcursive", holder, "SecureGroupHeaderTemplate")
    header.VortexInit = init
    header:SetAttribute("template", "SecureUnitButtonTemplate")
    header:SetAttribute("templateType", "Button")
    header:SetAttribute("initialConfigFunction", INIT)
    header:SetPoint("TOPLEFT", holder)
    local movers = ns:GetModule("Movers")
    if movers then movers:Register("gf.vcursive", holder, L.VCURSIVE, C.store) end
end

-- What Layout mode shows a box around: as many squares as a raid of twenty has.
local function boxSize(v)
    local n = 20
    local rows = math.ceil(n / v.perRow)
    local across = math.min(n, v.perRow)
    return across * v.size + (across - 1) * v.spacing, rows * v.size + (rows - 1) * v.spacing
end

local function applyNow()
    local v = M.db.vcursive
    local on = M:IsEnabled() and v.enabled
    if not on then
        if header then header:Hide() end
        applyKeys(v, nil, true)
        return
    end
    if not holder then make() end
    look = nil
    local attributes, anyone = C.Attributes(v)
    local known = C.Known()
    local scale = v.scale > 0 and v.scale or 1
    holder:SetScale(scale)
    holder:SetSize(boxSize(v))
    holder:ClearAllPoints()
    holder:SetPoint(v.point, UIParent, v.point, v.x / scale, v.y / scale)
    header:Hide()
    header:SetAttribute("vortex-size", v.size)
    for _, name in ipairs(NAMES) do header:SetAttribute(name, attributes[name]) end
    if anyone then
        header:Show()
        if #squares < MAX then -- made ahead of time: none can be made in a fight
            header:SetAttribute("startingIndex", 1 - MAX)
            header:SetAttribute("startingIndex", 1)
        end
    end
    for _, b in ipairs(squares) do dress(b); writeClicks(b, v, known) end
    applyKeys(v, known[1])
end
function C:Apply() ns.Combat:Run("gf.vcursive", applyNow) end

-- Who is too far away is faint. The game may keep that to itself: the answer goes straight to the square.
local function range()
    for _, b in ipairs(squares) do
        local unit = b.unit
        if unit and b:IsVisible() then
            if UnitIsUnit(unit, "player") then b:SetAlpha(1) else b:SetAlphaFromBoolean(UnitInRange(unit), 1, 0.35) end
        end
    end
end

local watching
function C:Watch()
    if watching then return end
    watching = true
    local E = ns.Events
    local function again() if M.db.vcursive.enabled then C:Apply() end end
    for _, ev in ipairs({ "SPELLS_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_ROLES_ASSIGNED" }) do
        ns.Events:On(ev, C, function() ns.InTurn("gf.vcursive", again) end)
    end
    E:On("GROUP_ROSTER_UPDATE", C, function()
        if not M.db.vcursive.enabled then return end
        for _, b in ipairs(squares) do if b.unit then setUnit(b, b.unit) end end
        ns.InTurn("gf.vcursive", again)
    end)
    ns.Ticker(0.4, function() if header and header:IsVisible() and IsInGroup() then ns.SafeCall(range) end end)
end

function C:Refresh()
    if M.db.vcursive.enabled then self:Watch() end
    self:Apply()
    if M.testShown then self.store.preview(M.db.vcursive.enabled) end
end

---------------------------------------------------------------- a sample raid, for the settings and for Layout mode
local CREW, RANK, ICON = {}, { TANK = 1, HEALER = 2, DAMAGER = 3 }, "Interface\\Icons\\"
local CARRIES = { [1] = { icon = ICON .. "Spell_Shadow_ShadowWordPain", dispel = "Magic" },
    [8] = { icon = ICON .. "Spell_Shadow_CurseOfTounges", dispel = "Curse" },
    [14] = { icon = ICON .. "Ability_Rogue_DualWeild", dispel = "Poison" },
    [19] = { icon = ICON .. "Spell_Holy_HarmUndeadAura", dispel = "Disease" } }
for i = 1, 20 do
    CREW[i] = { i = i, role = i % 10 == 1 and "TANK" or i % 5 == 3 and "HEALER" or "DAMAGER", group = (i - 1) % 4 + 1 }
end

-- Draws them on a frame of its own, sorted and picked as the header does it. Returns the room they take.
function C.DrawSample(parent)
    local v, list = M.db.vcursive, {}
    local on = { TANK = v.tank, HEALER = v.healer, DAMAGER = v.damage }
    for _, p in ipairs(CREW) do if on[p.role] then list[#list + 1] = p end end
    local function by(p) return v.sort == "role" and RANK[p.role] or v.sort == "group" and p.group or 0 end
    table.sort(list, function(a, b) if by(a) ~= by(b) then return by(a) < by(b) end return a.i < b.i end)
    parent.pool = parent.pool or {}
    local own, step = spots(v), v.size + v.spacing
    for i, p in ipairs(list) do
        local b = parent.pool[i]
        if not b then
            b = CreateFrame("Frame", nil, parent)
            b.sample, b.Set = true, ns.AuraSet.New(b, b)
            parent.pool[i] = b
        end
        dress(b, own)
        b.Set:Samples({ CARRIES[p.i] })
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", ((i - 1) % v.perRow) * step, -math.floor((i - 1) / v.perRow) * step)
        b:Show()
    end
    for i = #list + 1, #parent.pool do parent.pool[i]:Hide() end
    local across = math.min(#list, v.perRow)
    return math.max(1, across * step - v.spacing), math.max(1, math.ceil(#list / v.perRow) * step - v.spacing)
end

---------------------------------------------------------------- its box in Layout mode
local sample
local function preview(on)
    if not (holder and on) then
        if sample then sample:Hide() end
        return
    end
    if not sample then
        sample = CreateFrame("Frame", nil, holder)
        sample:SetAllPoints()
    end
    C.DrawSample(sample)
    sample:Show()
end

C.store = {
    active = function() return M:IsEnabled() and M.db.vcursive.enabled end,
    get = function() local v = M.db.vcursive; return { point = v.point, x = v.x, y = v.y, scale = v.scale } end,
    set = function(s)
        local v = M.db.vcursive
        v.point, v.x, v.y, v.scale = s.point or v.point, s.x or v.x, s.y or v.y, s.scale or v.scale
    end,
    apply = function() C:Apply() end,
    reset = function()
        local v, d = M.db.vcursive, M.DEFAULTS.vcursive
        v.point, v.x, v.y, v.scale = d.point, d.x, d.y, d.scale
        C:Apply()
    end,
    preview = preview,
}
