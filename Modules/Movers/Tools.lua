local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin
local M = ns:GetModule("Movers")

--[[ What helps in Layout mode besides dragging: which boxes stand there (All, Frames, Bars, Combat, Windows), the middle of the
    screen and its mirror image for the selected frame, lines that show what a dragged box has met, a darker game behind the
    boxes, and a frame that is not in the list, picked with a click. The bar's buttons call these (Toolbar.lua). ]]

---------------------------------------------------------------- groups
M.GROUPS = {
    { value = "all", label = "UF_FILTER_ALL" }, { value = "frames", label = "RAIL_FRAMES", icon = "unitframes" },
    { value = "bars", label = "RAIL_BARS", icon = "actionbars" }, { value = "combat", label = "RAIL_COMBAT", icon = "pvp" },
    { value = "windows", label = "RAIL_WINDOWS", icon = "interface" },
}
local ICON = {}
for _, g in ipairs(M.GROUPS) do ICON[g.value] = g.icon end
-- the group of a box by the page its settings are on (Toolbar.lua: SettingsPageOf)
local OF = { UnitFrames = "frames", GroupFrames = "frames", NamePlates = "frames", CastBars = "frames",
    ActionBars = "bars", Tracker = "bars", Auras = "bars", SpellHistory = "bars",
    Encounters = "combat", DamageMeter = "combat", CombatText = "combat", MythicPlus = "combat", PvP = "combat" }
function M.GroupOf(e) return OF[M.SettingsPageOf(e) or ""] or "windows" end
function M.GroupIcon(e) return ICON[M.GroupOf(e)] end

local shown = "all" -- for this session: next time Layout mode shows everything again
function M.ShownGroup() return shown end
function M.InGroup(e) return shown == "all" or M.GroupOf(e) == shown end
function M:ShowGroup(group)
    shown = group
    if self:IsUnlocked() then
        local e = self:GetSelected()
        self:SetUnlocked(true)
        if e and M.InGroup(e) then self:Select(e) end
    end
end

-- Every frame there is a box for, by its group, for the bar's list.
function M:Choices()
    local out, names = {}, {}
    for _, g in ipairs(M.GROUPS) do names[g.value] = L[g.label] end
    for _, g in ipairs(M.GROUPS) do
        local list = {}
        for _, e in ipairs(self:GetEntries()) do
            if M.Usable(e) and M.GroupOf(e) == g.value then
                list[#list + 1] = { value = e.key, label = tostring(M:LabelOf(e) or e.key), group = names[g.value], icon = g.icon }
            end
        end
        table.sort(list, function(a, b) return a.label < b.label end)
        for _, it in ipairs(list) do out[#out + 1] = it end
    end
    return out
end

---------------------------------------------------------------- the middle and the mirror
-- across: the centre of the selected frame goes to the middle of the screen's width; else of its height.
function M.ToMiddle(e, across)
    local f = e and M.Usable(e)
    if not f then return end
    local cx, cy = M.CenterOf(f)
    if not cx then return end
    local w, h = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    if across then M.Nudge(e, w - cx, 0) else M.Nudge(e, 0, h - cy) end
end

-- As far from the middle on the other side (the target's frame where the player's stands, seen in a mirror).
function M.Mirror(e)
    local f = e and M.Usable(e)
    local cx = f and M.CenterOf(f)
    if cx then M.Nudge(e, UIParent:GetWidth() - 2 * cx, 0) end
end

---------------------------------------------------------------- lines while dragging
local lines
local function line(vertical)
    local t = W.Texture(lines, "OVERLAY", 1)
    if vertical then t:SetWidth(2) else t:SetHeight(2) end
    return t
end
-- x, y: the lines a dragged box has met (from the left and the bottom of the screen); nil: none
function M.ShowGuides(x, y)
    if not lines then
        if not (x or y) then return end
        lines = CreateFrame("Frame", nil, UIParent)
        lines:SetAllPoints(UIParent)
        lines:SetFrameStrata("DIALOG")
        lines:SetFrameLevel(95)
        lines:EnableMouse(false)
        lines.v, lines.h = line(true), line(false)
        Skin:Register(lines, function(self) W.Color(self.v, "accent.primary", 0.95); W.Color(self.h, "accent.primary", 0.95) end)
    end
    lines.v:SetShown(x ~= nil)
    lines.h:SetShown(y ~= nil)
    if x then
        lines.v:ClearAllPoints()
        lines.v:SetPoint("TOP", UIParent, "TOPLEFT", x, 0); lines.v:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, 0)
    end
    if y then
        lines.h:ClearAllPoints()
        lines.h:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 0, y); lines.h:SetPoint("RIGHT", UIParent, "BOTTOMRIGHT", 0, y)
    end
end

---------------------------------------------------------------- a darker game
local veil
function M:ShowVeil(on)
    local a = on and self.db.veil or 0
    if a <= 0 then
        if veil then veil:Hide() end
        return
    end
    if not veil then
        veil = CreateFrame("Frame", nil, UIParent)
        veil:SetAllPoints(UIParent)
        veil:SetFrameStrata("DIALOG")
        veil:SetFrameLevel(0)
        veil:EnableMouse(false)
        veil.fill = veil:CreateTexture(nil, "BACKGROUND", nil, -8)
        veil.fill:SetAllPoints()
    end
    veil.fill:SetColorTexture(0, 0, 0, a)
    veil:Show()
end

---------------------------------------------------------------- a frame that is not in the list
-- The boxes step aside for the click, and come back with the new one selected.
function M:PickNew()
    self:SetUnlocked(false)
    local ok = self:PickFrame(function(name)
        local key
        if name then
            local clean, why = self:AddAnyFrame(name)
            if clean then key = M.AnyKey(clean) else ns:Print(L[why]) end
        else
            ns:Print(L.MOVERS_ANY_NONE)
        end
        if key then shown = "all" end
        self:SetUnlocked(true)
        if key and self:GetEntry(key) then self:Select(self:GetEntry(key)) end
    end)
    if not ok then self:SetUnlocked(true) end
end
