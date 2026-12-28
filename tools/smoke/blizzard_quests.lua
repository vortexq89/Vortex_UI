-- The quest list at the side of the screen, laid out by the game's own code (Blizzard_ObjectiveTracker) over the pieces
-- tools/smoke/blizzard.lua builds from its XML: whatever Vortex changes too late to be measured shows up here as text on text.
-- python3 tools/windows.py retail|forever --out DIR --windows quests,quests_folded [--plain]
return function(B, ctx, U)
    local env, ns, Geo = ctx.env, ctx.ns, ctx.Geo
    local g = U.g
    local plain = os.getenv("VUI_BLIZZARD_PLAIN")
    local DIR = "Blizzard_ObjectiveTracker/Blizzard_"
    local MIXINS = { ObjectiveTrackerBlockTemplate = "ObjectiveTrackerBlockMixin", ObjectiveTrackerAnimBlockTemplate =
        "ObjectiveTrackerAnimBlockMixin",
        ObjectiveTrackerLineTemplate = "ObjectiveTrackerLineMixin", ObjectiveTrackerAnimLineTemplate = "ObjectiveTrackerAnimLineMixin" }
    local KINDS = { QuestObjectiveItemButtonTemplate = "Button", POIButtonTemplate = "Button" }
    local list, module, campaign

    local function mix(f, name) for k, v in pairs(name and env[name] or {}) do rawset(f, k, v) end end

    local function build()
        table.wipe = table.wipe or env.wipe
        if list then return end
        rawset(env, "tInvert", function(t) local out = {} for k, v in pairs(t) do out[v] = k end return out end)
        rawset(env, "CreateFromMixins", function(...)
            local out = {}
            for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do out[k] = v end end
            return out
        end)
        B.Run("Blizzard_SharedXMLBase/EnumUtil.lua")
        for _, name in ipairs({ "Shared", "Block", "AnimTemplates", "Module", "Container", "Manager" }) do
            local file = name == "AnimTemplates" and "ObjectiveTrackerAnimTemplates" or "ObjectiveTracker" .. name
            B.Run(DIR .. file .. ".lua")
        end
        -- the game knows a text's height the moment it is written
        local write = env.ObjectiveTrackerBlockMixin.SetStringText
        local function measured(self, fs, ...)
            write(self, fs, ...)
            local dash = Geo.parent[fs] and rawget(Geo.parent[fs], "Dash")
            for _ = 1, 2 do
                rawset(fs, "__h", nil); rawset(fs, "__autoh", nil)
                Geo.Touch(); ctx.measure({ [fs] = true, [dash or fs] = true })
            end
            local _, _, w = Geo.Rect(fs)
            rawset(fs, "__w", w and w / Geo.EffectiveScale(fs)); rawset(fs, "__autow", nil); rawset(fs, "__wrap", true)
            local height = fs:GetStringHeight()
            rawset(fs, "__w", nil)
            return height
        end
        env.ObjectiveTrackerBlockMixin.SetStringText, env.ObjectiveTrackerAnimBlockMixin.SetStringText = measured, measured
        local M = env.ObjectiveTrackerManager
        function M:AcquireFrame(parent, template)
            local f = B.Create(KINDS[template] or "Frame", nil, parent, template)
            mix(f, MIXINS[template]); f.template = template
            return f, true
        end
        function M:ReleaseFrame(f) f:Hide() end
        list = g("ObjectiveTrackerFrame")
        mix(list, "ObjectiveTrackerContainerMixin")
        mix(list.Header, "ObjectiveTrackerContainerHeaderMixin")
        list.IsInDefaultPosition = function() return false end
        list.Header.Text:SetText("All Objectives")
        list.modules, list.topPaddingProviders, list.isCollapsed = {}, {}, false
        list:SetSize(260, 560)
        list:ClearAllPoints(); list:SetPoint("CENTER", ctx.UI, "CENTER", 0, 20) -- (a width to break the lines at)
        list.topModulePadding = 38
        local function section(name, title)
            local f = B.Create("Frame", name, list, "ObjectiveTrackerModuleTemplate")
            rawset(env, name, f)
            mix(f, "ObjectiveTrackerModuleMixin"); mix(f.Header, "ObjectiveTrackerModuleHeaderMixin")
            f.AcquireFrame = function(_, template) return M:AcquireFrame(f.ContentsFrame, template) end
            f.Header.PlayAddAnimation = function() end
            f.usedBlocks, f.parentContainer = {}, list
            f.blockTemplate, f.lineTemplate = "ObjectiveTrackerAnimBlockTemplate", "ObjectiveTrackerAnimLineTemplate"
            f:SetHeader(title)
            f.Header:SetCollapsed(false)
            list.modules[#list.modules + 1] = f
            f.uiOrder = #list.modules
            return f
        end
        campaign, module = section("CampaignQuestObjectiveTracker", "Campaign"), section("QuestObjectiveTracker", "Quests")
    end

    -- { quest, title, lines { text, finished }, style of its round button, percent, item }
    local QUESTS = {
        [1] = { { 41, "The Light Beneath Quel'Danas", { { "Speak with Lady Liadrin at the Sunwell" } }, "progress" } },
        [2] = {
            { 42, "Prey: A Ghostly Nightmare", { { "1/1 Accept the Curse of the Isle while not on an active Prey Hunt", true },
                { "0/1 Haunted Brazier investigated while Cursed" }, { "64/100 Ossified Relics collected in Coiled Isle" } }, "tracked" },
            { 43, "Houses of the Holy", { { "Stratholme Holy Water: 2/5" } }, "progress" },
            { 44, "Purging the Vaults", { { "Complete activities in the Vaults of Atal'Utek" } }, "progress", 37, true },
            { 45, "Field of Honor: Week 2", { { "Ready for turn-in", nil, true } }, "complete" },
            { 46, "A Very Long Name for a Quest That Needs a Second Line", { { "0/3 Curse Surge defeated" } }, "progress", nil, true } },
    }
    local ATLAS = { progress = "UI-QuestPoi-QuestNumber", tracked = "UI-QuestPoi-QuestNumber-SuperTracked", complete = "UI-QuestPoi-QuestNumber" }

    local INSIDE = { progress = "Quest-In-Progress-Icon-yellow", tracked = "Quest-In-Progress-Icon-Brown", complete = "UI-QuestIcon-TurnIn-Normal" }

    local function contents(quests)
        return function(self)
            for _, q in ipairs(quests) do
                local block = self:GetBlock(q[1])
                block.poiQuestID = q[1]
                if q[6] and not block.item then
                    block.item = B.Create("Button", nil, block, "QuestObjectiveItemButtonTemplate")
                    block.item.icon:SetTexture(U.icon(60 + q[1])); block.item.icon:SetAllPoints()
                    block.item.HotKey:Hide()
                    block.item:SetPoint("TOPRIGHT", block, "TOPRIGHT", 0, 0)
                    self.usedRightEdgeFrames = self.usedRightEdgeFrames or {}
                    self.usedRightEdgeFrames[q[1]] = block.item
                    block.item.used = true
                end
                if q[6] then block.item.used = true; block:AdjustRightEdgeOffset(-28) end
                block:SetHeader(q[2])
                for i, l in ipairs(q[3]) do
                    local colour = env.OBJECTIVE_TRACKER_COLOR[(l[2] or l[3]) and "Complete" or "Normal"]
                    local dash = env[(l[2] or l[3]) and "OBJECTIVE_DASH_STYLE_HIDE" or "OBJECTIVE_DASH_STYLE_SHOW"]
                    local line = block:AddObjective(i, l[1], nil, true, dash, colour)
                    line.Icon:SetShown(l[2] and true or false)
                end
                if q[5] then
                    local bar = self:GetProgressBar(q[1])
                    bar:SetParent(block); bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", block.lastRegion, "BOTTOMLEFT", 0, -4)
                    bar.Bar:SetMinMaxValues(0, 100); bar.Bar:SetValue(q[5]); bar.Bar.Label:SetText(q[5] .. "%"); bar:Show()
                    block.lastRegion = bar; block.height = block.height + bar.height + 4
                end
                local poi = block.poiButton
                if not poi then
                    poi = B.Create("Button", nil, block, "POIButtonTemplate")
                    poi:SetPoint("TOPRIGHT", block.HeaderText, "TOPLEFT", -7, 5); poi:Show()
                    block.poiButton = poi
                end
                local look = q[4]
                poi.NormalTexture:SetTexCoord(0, 1, 0, 1); poi.NormalTexture:SetAtlas(ATLAS[look], true)
                poi.PushedTexture:Hide()
                poi.Display.Icon:SetAtlas(INSIDE[look], true)
                if not self:LayoutBlock(block) then return end
            end
        end
    end

    B.own = B.own or {}
    local function scene(folded)
        build()
        rawset(env, "C_SuperTrack", setmetatable({ GetSuperTrackedQuestID = function() return 42 end }, { __index = env.C_SuperTrack }))
        local log = env.C_QuestLog
        rawset(env, "C_QuestLog", setmetatable({ IsComplete = function(id) return id == 45 end, GetQuestDifficultyLevel = function(id) return id == 43 and 55 or 90 end,
            GetQuestTagInfo = function() end, GetLogIndexForQuestID = function() end }, { __index = log }))
        rawset(env, "GetQuestDifficultyColor", function(level) if level == 55 then return { r = 0.25, g = 0.75, b = 0.25 } end return { r = 1, g = 0.82, b = 0 } end)
        campaign.LayoutContents, module.LayoutContents = contents(QUESTS[1]), contents(QUESTS[2])
        list:Show()
        local Q = ns.modules.Quests
        if not plain then Q:EnableTracker() end
        env.ObjectiveTrackerManager.containers = { [list] = true }
        env.ObjectiveTrackerManager:SetTextSize(12)
        module.isCollapsed = folded
        module.ContentsFrame:SetShown(not folded)
        module.Header:SetCollapsed(folded)
        list:Update()
        list:Update()
        return list, function() module.isCollapsed = false end
    end
    function B.own.quests() return scene(false) end
    function B.own.quests_folded() return scene(true) end
end
