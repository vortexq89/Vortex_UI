local _, ns = ...
local M = ns.modules.Quests

--[[ The quest list. It stays the game's: Vortex gives it its look (TrackerLook.lua, in post-hooks, so the game's own code keeps
    its secure state) and changes width, height and folding only out of a fight. ]]
local MODULES = {
    "CampaignQuestObjectiveTracker", "QuestObjectiveTracker", "WorldQuestObjectiveTracker", "BonusObjectiveTracker",
    "AchievementObjectiveTracker", "ScenarioObjectiveTracker", "ProfessionsRecipeTracker",
    "MonthlyActivitiesObjectiveTracker", "AdventureObjectiveTracker", "InitiativeTasksObjectiveTracker",
}
local QUEST_MODULES = { CampaignQuestObjectiveTracker = true, QuestObjectiveTracker = true }
local nameOf = setmetatable({}, { __mode = "k" }) -- module frame -> its global name (never written onto Blizzard frames)

-- Quest tag letters after the level: [42+] elite, [42G] group, [42D] dungeon, [42R] raid, [42!] daily.
local TAG_LETTER = {}
do
    local T = Enum and Enum.QuestTag
    if type(T) == "table" then
        for name, letter in pairs({ Group = "G", Dungeon = "D", Raid = "R", Heroic = "H", PvP = "P", Scenario = "S",
            Delve = "V", Legendary = "L" }) do
            if type(T[name]) == "number" then TAG_LETTER[T[name]] = letter end
        end
    end
end

function M.LevelTag(questID)
    local level = C_QuestLog.GetQuestDifficultyLevel(questID)
    if type(level) ~= "number" or level <= 0 then return nil, nil end
    local tag = ""
    local info = C_QuestLog.GetQuestTagInfo(questID)
    if type(info) == "table" then
        if info.isElite then tag = "+" end
        tag = tag .. (TAG_LETTER[info.tagID] or "")
    end
    local index = C_QuestLog.GetLogIndexForQuestID(questID)
    local entry = index and C_QuestLog.GetInfo(index)
    if entry and Enum.QuestFrequency and entry.frequency == Enum.QuestFrequency.Daily then tag = tag .. "!" end
    return ("[%d%s] "):format(level, tag), level
end

local function dressModule(module) M.ModuleLook(module, QUEST_MODULES[nameOf[module]] == true) end
M.DressModule = dressModule
local function dressAll()
    for _, name in ipairs(MODULES) do
        local module = _G[name]
        if type(module) == "table" then dressModule(module) end
    end
end

-- Quest title click: Blizzard opens the quest; we also make it the super-tracked quest (arrow target).
local function onHeaderClick(_, block, button)
    if not (M:IsEnabled() and M.db.superTrack) or button == "RightButton" or IsModifierKeyDown() then return end
    if type(block.id) == "number" then C_SuperTrack.SetSuperTrackedQuestID(block.id) end
end

local blizzardWidth -- the tracker's own width, restored when the width option goes back to 0
local blizzardHeight -- likewise its height, restored when nothing caps it any more

-- Vortex's right-edge bars (bar4 / bar5, vertical, centred) sat on top of a long quest list. The room
-- from the tracker's top down to the highest shown Vortex bar it overlaps sideways, in tracker units, or nil.
-- Blizzard's tracker stops adding blocks when it runs out of height, so a shorter tracker just lists less.
function M.RoomAboveBars(f)
    local AB = ns:Loaded("ActionBars")
    if not (AB and AB.GetHeader and AB:IsEnabled() and AB:IsVortex()) then return end
    local fs, l, r, top = f:GetEffectiveScale(), f:GetLeft(), f:GetRight(), f:GetTop()
    if not (l and r and top) then return end
    l, r, top = l * fs, r * fs, top * fs
    local room
    for key in pairs(AB.db and AB.db.bars or {}) do
        local h = AB.GetHeader(key)
        if h and h:IsVisible() then
            local hs, hl, hr, ht = h:GetEffectiveScale(), h:GetLeft(), h:GetRight(), h:GetTop()
            if hl and hr and ht then
                hl, hr, ht = hl * hs, hr * hs, ht * hs
                if hl < r and hr > l and ht < top then
                    local gap = (top - ht) / fs - 8
                    if gap >= 120 and (not room or gap < room) then room = gap end
                end
            end
        end
    end
    return room
end

local function applySize()
    local f = ObjectiveTrackerFrame
    if not f or InCombatLockdown() then return end
    local db = M.db
    if db.restyle and db.width > 0 then
        blizzardWidth = blizzardWidth or f:GetWidth()
        f:SetWidth(db.width)
    elseif blizzardWidth then
        f:SetWidth(blizzardWidth)
        blizzardWidth = nil
    end
    local cap = db.restyle and db.maxHeight > 0 and db.maxHeight or nil
    local room = db.restyle and db.avoidBars ~= false and M.RoomAboveBars(f)
    if room and (not cap or room < cap) then cap = room end
    if cap and f:GetHeight() > cap then
        blizzardHeight = blizzardHeight or f:GetHeight()
        f:SetHeight(cap)
    elseif not cap and blizzardHeight then
        f:SetHeight(blizzardHeight)
        blizzardHeight = nil
    end
end
M.ApplySize = applySize

-- Collapse in instances (out of combat), fade in combat (alpha only, so nothing secure moves).
function M:ApplyCollapse()
    local f = ObjectiveTrackerFrame
    if not (f and self:IsEnabled()) then return end
    local mode = self.db.collapse
    ns.Combat:Run("quests.collapse", function()
        local inInstance, kind = IsInInstance()
        local want = (mode == "instance" or mode == "both") and inInstance and kind ~= "none"
        if want and not f:IsCollapsed() then
            f:SetCollapsed(true)
            self.collapsedByUs = true
        elseif not want and self.collapsedByUs then
            if f:IsCollapsed() then f:SetCollapsed(false) end
            self.collapsedByUs = nil
        end
    end)
end

local inEncounter = false
local function onCombat(_, event)
    local f = ObjectiveTrackerFrame
    if not f then return end
    local mode = M.db.collapse
    if event == "ENCOUNTER_START" then inEncounter = true elseif event == "ENCOUNTER_END" then inEncounter = false end
    local fight = event == "PLAYER_REGEN_DISABLED" or (event ~= "PLAYER_REGEN_ENABLED" and InCombatLockdown())
    local fade = (mode == "combat" or mode == "both") and fight
    -- "boss": the boss frames share the tracker's column at the right; it steps aside for a raid boss fight (alpha
    -- only). Not in dungeons: the Mythic+ timer and scenario steps live in the tracker there.
    local _, kind = IsInInstance()
    if mode == "boss" and inEncounter and kind == "raid" then f:SetAlpha(0) return end
    f:SetAlpha(fade and 0.15 or 1)
end
M.TrackerFade = onCombat

local trackerHooked
function M:EnableTracker()
    if not ObjectiveTrackerFrame then return end
    if not trackerHooked then
        trackerHooked = true
        self.HookList(ObjectiveTrackerFrame)
        if ObjectiveTrackerFrame.UpdateHeight then ns.Hook(ObjectiveTrackerFrame, "UpdateHeight", applySize) end
    end
    for _, name in ipairs(MODULES) do
        local module = _G[name]
        if type(module) == "table" and module.EndLayout and not nameOf[module] then
            nameOf[module] = name
            ns.Hook(module, "EndLayout", dressModule)
            self.HookSection(module, QUEST_MODULES[name] == true)
            if QUEST_MODULES[name] and module.OnBlockHeaderClick then ns.Hook(module, "OnBlockHeaderClick", onHeaderClick) end
        end
    end
    ns.Events:On("PLAYER_REGEN_DISABLED", self, onCombat)
    ns.Events:On("ENCOUNTER_START", self, onCombat)
    ns.Events:On("ENCOUNTER_END", self, onCombat)
    ns.Events:On("PLAYER_REGEN_ENABLED", self, function(...) onCombat(...); applySize() end)
    ns.Events:On("PLAYER_ENTERING_WORLD", self, function() self:ApplyCollapse() end)
    -- (under an owner of its own: the arrow listens to the same as the module)
    ns.Events:On("SUPER_TRACKING_CHANGED", nameOf, function() if self:IsEnabled() then dressAll() end end)
    ns.Events:ListenInTurn("VUI_THEME_CHANGED", self, function() self:RefreshTracker() end)
    self:RefreshTracker()
end

function M:RefreshTracker()
    if not (self:IsEnabled() and ObjectiveTrackerFrame) then return end
    self.ListLook()
    dressAll()
    ns.Combat:Run("quests.size", applySize)
    self:ApplyCollapse()
end
