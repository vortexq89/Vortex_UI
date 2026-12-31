local _, ns = ...
local L, Style = ns.L, ns.Style

--[[ Quality of life: small, independent tweaks of Blizzard behaviour.
    * hide zone text and the boss kill banner: their own events are unregistered (as UIErrorsFrame's error
      event already is in combat) and registered back when the option goes off; nothing else is touched;
    * helpers on the screen, a file each: cursor ring, alerts, raid cooldowns, stats, crosshair, target distance, skyriding bar,
      flight timer, loot feed, loot rolls and the death journal;
    * an "already known" tint on merchant items (tooltip data line ITEM_SPELL_KNOWN), icon vertex colour only.
    Camera distance and the safe CVars live on the page as CVar rows (account settings). ]]
local M = ns:NewModule("Quality", {
    label = "QUALITY", desc = "QUALITY_DESC", category = "utility", order = 10,
    defaults = {
        hideTalkingHead = false, filterErrors = false, achievementScreenshot = false,
        hideZoneText = false, hideBossBanner = false, hideBossEmotes = false, hideWhere = "always",
        quietList = {}, -- instanceID -> instance name, for hideWhere = "listed"
        -- boss fights: mute these sound channels from pull to kill or wipe (inside the quiet scope)
        muteMusic = false, muteAmbience = false, muteSfx = false, muteErrorSpeech = false,
        -- cursor ring (Cursor.lua); width: Thin | Normal | Bold
        cursorRing = false, ringSize = 48, ringCombatOnly = false, ringWidth = "Normal", ringAlpha = 0.9, ringColor = false,
        ringDot = false, ringTrail = false, ringGcd = true, ringCast = true, ringCastColor = false,
        -- one place for the short lines (Alerts.lua); entering and leaving combat keeps its own two settings
        combatAlert = false, combatSound = "",
        alerts = { scroll = false,
            deaths = false, deathSound = "", durability = false, durabilityAt = 25, whisper = false, whisperSound = "",
            potion = false, potionSound = "",
            duration = 2.5, text = Style.Text(22, { outline = "OUTLINE" }), point = "TOP", x = 0, y = -312 },
        deaths = { keep = true, open = false, count = 50 }, -- the death journal (Deaths.lua)
        -- the group's battle resurrections and Bloodlust (RaidCooldowns.lua)
        raid = { battleRes = false, lust = false, where = "instances", size = 38, spacing = 6,
            text = Style.Text(15, { outline = "OUTLINE" }), border = Style.Border(), point = "TOP", x = -230, y = -40 },
        -- your stats (Stats.lua)
        stats = { enabled = false, crit = true, haste = true, mastery = true, versatility = true, leech = false, avoidance = false,
            speed = false, dodge = false, parry = false, block = false, labels = true, colors = true, side = "LEFT",
            text = Style.Text(13), spacing = 3, point = "BOTTOMLEFT", x = 24, y = 252 }, -- (over the chat's tabs, under the party)
        -- how far away the target is (Distance.lua)
        distance = { enabled = false, text = Style.Text(18, { outline = "OUTLINE" }), point = "CENTER", x = 110, y = -14 },
        -- loot rolls in one stack instead of the game's windows (LootRolls.lua)
        rolls = { enabled = false, width = 340, grow = "down", point = "TOP", x = 330, y = -255 },
        crosshair = { enabled = false, style = "cross", size = 22, width = 2, gap = 5, color = false, alpha = 0.9, outline = true,
            combatOnly = false, point = "CENTER", x = 0, y = 0 },
        -- vigor, speed, Second Wind and Whirling Surge (Skyriding.lua)
        skyriding = { enabled = false, speed = true, secondWind = true, surge = true, hideGround = false, width = 240, height = 12,
            color = false, text = Style.Text(13), point = "BOTTOM", x = 0, y = 490 },
        -- flight timer (Flight.lua)
        flight = { enabled = true, mapTimes = true, land = true, width = 260, point = "TOP", x = 0, y = -170 },
        -- loot feed (LootFeed.lua)
        feed = { enabled = false, items = true, money = true, currency = true, minQuality = 0, duration = 6, rows = 6,
            width = 240, grow = "up", point = "RIGHT", x = -320, y = 0 },
    },
    -- learned flight times per route and the learned flight speed (Flight.lua), shared by every character
    -- soundLedger: the sound CVars a boss fight turned off (restored at the end, or at the next login after a
    -- disconnect or crash mid-fight)
    -- deaths: the death journal, the newest first (Deaths.lua)
    globalDefaults = { flight = { times = {} }, soundLedger = {}, deaths = {} },
})

-- Quiet scope (BigWigs BossBlock idea): the hide switches below (talking heads, zone text, boss banner, boss emotes)
-- apply everywhere, only in dungeons and raids, only in raids, or only in the instances you listed.
local function currentInstance()
    local inside = IsInInstance()
    if not inside then return nil end
    local name, _, _, _, _, _, _, id = GetInstanceInfo()
    if type(id) ~= "number" or id <= 0 then return nil end
    return id, name
end
M.CurrentInstance = currentInstance

function M.QuietHere(where)
    where = where or M.db.hideWhere
    if where == "listed" then
        local id = currentInstance()
        return id ~= nil and M.db.quietList[id] ~= nil
    end
    if where ~= "instances" and where ~= "raids" then return true end
    local inside, kind = IsInInstance()
    if not inside then return false end
    if where == "raids" then return kind == "raid" end
    return kind == "party" or kind == "raid" or kind == "scenario"
end

-- The instance list (Quality > Where to hide > Only listed instances): add the one you are in, remove any.
function M:QuietListAdd()
    local id, name = currentInstance()
    if not id then return nil end
    self.db.quietList[id] = (type(name) == "string" and name ~= "") and name or ("#" .. id)
    self:ApplyBanners()
    return self.db.quietList[id]
end

function M:QuietListRemove(id)
    if self.db.quietList[id] == nil then return false end
    self.db.quietList[id] = nil
    self:ApplyBanners()
    return true
end

function M.QuietListEntries()
    local out = {}
    for id, name in pairs(M.db.quietList) do out[#out + 1] = { id = id, name = name } end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local function talkingHeadHook()
    if M:IsEnabled() and M.db.hideTalkingHead and M.QuietHere() then TalkingHeadFrame:CloseImmediately() end
end

---------------------------------------------------------------- banners
local ZONE_EVENTS = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }
local BOSS_EVENTS = { "BOSS_KILL", "ENCOUNTER_LOOT_RECEIVED" }
-- boss emotes and whispers in the middle of the screen (Blizzard_RaidWarning, RaidWarningUtil.MessageTypeEvents);
-- raid warnings from players and boss mods stay. The text still reaches chat.
local EMOTE_EVENTS = { "RAID_BOSS_EMOTE", "RAID_BOSS_WHISPER" }
local muted = {} -- frame -> the events we unregistered (only those are registered back)

local function setEvents(frame, events, off)
    if type(frame) ~= "table" or not frame.RegisterEvent or (muted[frame] ~= nil) == off then return end
    if off then
        local list = {}
        for _, e in ipairs(events) do
            if not frame.IsEventRegistered or frame:IsEventRegistered(e) then frame:UnregisterEvent(e); list[#list + 1] = e end
        end
        muted[frame] = list
    else
        for _, e in ipairs(muted[frame]) do frame:RegisterEvent(e) end
        muted[frame] = nil
    end
end

function M:ApplyBanners()
    local on = self:IsEnabled() and M.QuietHere()
    setEvents(ZoneTextFrame, ZONE_EVENTS, on and self.db.hideZoneText or false)
    setEvents(BossBanner, BOSS_EVENTS, on and self.db.hideBossBanner or false)
    setEvents(rawget(_G, "RaidWarningFrame"), EMOTE_EVENTS, on and self.db.hideBossEmotes or false)
end

---------------------------------------------------------------- boss fight sound (BigWigs BossBlock idea)
-- Sound CVars are not combat-protected (Blizzard's own music toggle key binding flips them any time), so they are
-- set straight away at the pull. Only channels that were on are turned off, and each one is written to the ledger
-- first, so the end of the fight (or the next login, if the game closed mid-fight) puts back exactly those.
local MUTE_CVARS = { muteMusic = "Sound_EnableMusic", muteAmbience = "Sound_EnableAmbience",
    muteSfx = "Sound_EnableSFX", muteErrorSpeech = "Sound_EnableErrorSpeech" }
M.MUTE_CVARS = MUTE_CVARS

local function soundLedger()
    local g = M.global
    if type(g.soundLedger) ~= "table" then g.soundLedger = {} end
    return g.soundLedger
end

function M:MuteBossSound()
    if not M.QuietHere() then return 0 end
    local ledger, n = soundLedger(), 0
    for key, cvar in pairs(MUTE_CVARS) do
        if self.db[key] and not ledger[cvar] and C_CVar.GetCVar(cvar) == "1" then
            ledger[cvar] = true
            C_CVar.SetCVar(cvar, "0")
            n = n + 1
        end
    end
    return n
end

function M:RestoreBossSound()
    local ledger, n = soundLedger(), 0
    for cvar in pairs(ledger) do
        C_CVar.SetCVar(cvar, "1")
        ledger[cvar] = nil
        n = n + 1
    end
    return n
end

---------------------------------------------------------------- helpers on the screen
-- What the helpers in the other files of this folder share. Each keeps its place in db[name] (point, x, y) and is placed in
-- Layout mode; there, and while "Show on screen" is on, those you use stand on the screen with sample content.
function M:ShowsSamples()
    local movers = ns:GetModule("Movers")
    return self.testShown or (movers and movers:IsUnlocked()) or false
end

function M.Put(frame, d)
    frame:ClearAllPoints()
    frame:SetPoint(d.point, UIParent, d.point, d.x, d.y)
end

function M:Movable(key, frame, label, name, apply)
    local movers = ns:GetModule("Movers")
    if not movers then return end
    movers:Register(key, frame, label, {
        active = function() return M:IsEnabled() and frame:IsShown() end,
        get = function() local d = M.db[name]; return { point = d.point, x = d.x, y = d.y } end,
        set = function(v) local d = M.db[name]; d.point, d.x, d.y = v.point or d.point, v.x or d.x, v.y or d.y end,
        apply = apply, preview = apply,
        reset = function()
            local d, own = M.defaults[name], M.db[name]
            own.point, own.x, own.y = d.point, d.x, d.y
            apply()
        end,
    })
end

-- Known to Layout mode before they are made: its first look at them (preview) makes those you use, which then take their place.
function M:SetupMovers()
    local none = CreateFrame("Frame", nil, UIParent)
    none:Hide()
    for _, h in ipairs({ { "alerts", L.QUALITY_ALERTS, "ApplyAlerts" }, { "raid", L.QUALITY_RAID, "ApplyRaid", "raidCooldowns" },
        { "stats", L.QUALITY_STATS, "ApplyStats" }, { "crosshair", L.QUALITY_CROSSHAIR, "ApplyCrosshair" },
        { "skyriding", L.QUALITY_SKYRIDING, "ApplySkyriding", "skyriding" }, { "distance", L.QUALITY_DISTANCE, "ApplyDistance" },
        { "rolls", L.QUALITY_ROLLS, "ApplyRolls" } }) do
        if ns:Supports(h[4]) then self:Movable("quality." .. h[1], none, h[2], h[1], function() M[h[3]](M) end) end
    end
end

function M:ApplyHelpers()
    self:ApplyRing()       -- Cursor.lua
    self:ApplyAlerts()     -- Alerts.lua
    self:ListenAlerts()
    self:ListenDeaths()    -- Deaths.lua
    self:ApplyRaid()       -- RaidCooldowns.lua
    self:ApplyStats()      -- Stats.lua
    self:ApplyCrosshair()  -- Crosshair.lua
    self:ApplySkyriding()  -- Skyriding.lua
    self:ListenDistance()  -- Distance.lua
    self:ApplyDistance()
    self:ListenRolls()     -- LootRolls.lua
    self:ApplyRolls()
end

function M:ShowTest(show)
    self.testShown = show and self:IsEnabled() or nil
    self:ApplyHelpers()
    return true
end

---------------------------------------------------------------- lifecycle
local hooked
function M:OnEnable()
    if not hooked then
        ns.Hook(TalkingHeadFrame, "PlayCurrent", talkingHeadHook)
        hooked = true
    end
    -- Error spam (not ready / out of range ...) is muted only while in combat.
    -- (only what Vortex removed is registered back: a frame another addon muted stays muted, 6 Dec audit)
    ns.Events:On("PLAYER_REGEN_DISABLED", self, function()
        if self.db.filterErrors and UIErrorsFrame:IsEventRegistered("UI_ERROR_MESSAGE") then
            UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
            self.mutedErrors = true
        end
        M.ShowCombatBanner(true)
    end)
    ns.Events:On("PLAYER_REGEN_ENABLED", self, function()
        if self.mutedErrors then UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE"); self.mutedErrors = nil end
        M.ShowCombatBanner(false)
    end)
    ns.Events:On("ACHIEVEMENT_EARNED", self, function()
        if self.db.achievementScreenshot then ns.After(1, Screenshot) end
    end)
    -- boss fight sound: the ledger first puts back anything a fight left off (disconnect, crash, reload mid-pull)
    if not C_InstanceEncounter.IsEncounterInProgress() then self:RestoreBossSound() end
    ns.Events:On("ENCOUNTER_START", self, function() self:MuteBossSound() end)
    ns.Events:On("ENCOUNTER_END", self, function() self:RestoreBossSound() end)
    -- the quiet scope follows you in and out of instances
    ns.Events:On("PLAYER_ENTERING_WORLD", self, function() self:ApplyBanners() end)
    ns.Events:On("ZONE_CHANGED_NEW_AREA", self, function() self:ApplyBanners() end)
    self:SetupFlight() -- Flight.lua
    self:SetupLootFeed() -- LootFeed.lua
    self:SetupMovers()
    self:SetupRaid()
    self:SetupStats()
    self:SetupSkyriding()
    ns.Events:Listen("VUI_MOVERS", self, function() self:ApplyHelpers() end)
    self:Refresh()
end

function M:Refresh()
    self:ApplyBanners()
    self:ApplyHelpers()
    if self.ApplyFlight then self:ApplyFlight() end
    if self.ApplyLootFeed then self:ApplyLootFeed() end
end

function M:OnDisable()
    if self.mutedErrors then UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE"); self.mutedErrors = nil end
    self:RestoreBossSound()
    ns.Events:OffAll(self)
    self.testShown = nil
    self:Refresh()
end
