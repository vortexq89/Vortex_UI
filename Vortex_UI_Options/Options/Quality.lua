local _, ns = ...
local Opt = ns.Opt

local cvar = ns.Combat.CVarAccessors
local function noFlight(m) return not m.db.flight.enabled end
local function noRolls(m) return not m.db.rolls.enabled end
local function noFeed(m) return not m.db.feed.enabled end
local function noRaid(m) return not (m.db.raid.battleRes or m.db.raid.lust) end
local function noDeaths(m) return not m.db.deaths.keep end
local function noStats(m) return not m.db.stats.enabled end
local function noCross(m) return not m.db.crosshair.enabled end
local function noAlerts(m)
    local d = m.db.alerts
    return not (m.db.combatAlert or d.deaths or d.whisper or d.durability or d.potion)
end
local function raid(row) return Opt.With(row, { feature = "raidCooldowns" }) end
local function cross(row) return Opt.With(row, { disabled = noCross }) end
local function ringRow(row) return Opt.With(row, { disabled = function(m) return not m.db.cursorRing end }) end
local function sky(row)
    local off = row.disabled
    if off == nil then off = function(m) return not m.db.skyriding.enabled end end
    return Opt.With(row, { feature = "skyriding", disabled = off or nil })
end
-- one of the stats (Modules/Quality/Stats.lua), under the game's own word for it
local function stat(key)
    for _, s in ipairs(ns.modules.Quality.STATS) do
        if s[1] == key then return { type = "toggle", key = "stats." .. key, label = _G[s[2]], feature = s[5], disabled = noStats } end
    end
end
local FEED_QUALITY = {
    { value = 0, label = "QUALITY_FEED_Q0" }, { value = 1, label = "QUALITY_FEED_Q1" }, { value = 2, label = "QUALITY_FEED_Q2" },
    { value = 3, label = "QUALITY_FEED_Q3" }, { value = 4, label = "QUALITY_FEED_Q4" },
}

-- Curated account CVars that exist on both clients and are safe to flip at any time out of combat.
-- item = { label, desc, keywords, min/max/step for ranges }
local function cvarRow(name, kind, item)
    item.get, item.set = cvar(name, kind)
    item.type, item.combat = kind == "number" and "range" or "toggle", true
    item.keywords = (item.keywords or "") .. " cvar " .. name
    return item
end

-- Quiet scope instance list (BigWigs BossBlock idea): pick one listed instance to remove it.
local quietPick
local function notListed(m) return m.db.hideWhere ~= "listed" end
local function QUIET_VALUES(m)
    local out = {}
    for _, e in ipairs(m.QuietListEntries()) do out[#out + 1] = { value = e.id, label = e.name } end
    return out
end

ns:RegisterOptions("Quality", {
    { type = "preview", kind = "helpers" },
    { type = "tab", label = "QUALITY_TAB_COMBAT" },
    { type = "header", label = "QUALITY_RAID", icon = "battleres", feature = "raidCooldowns" },
    raid({ type = "toggle", key = "raid.battleRes", label = "QUALITY_RAID_RES", desc = "QUALITY_RAID_RES_DESC",
      keywords = "battle res rebirth combat resurrection brez charges mythic raid" }),
    raid({ type = "toggle", key = "raid.lust", label = "QUALITY_RAID_LUST", desc = "QUALITY_RAID_LUST_DESC",
      keywords = "bloodlust heroism time warp drums sated exhaustion lust" }),
    raid({ type = "select", key = "raid.where", label = "MPLUS_KICKS_WHERE", disabled = noRaid, values = {
        { value = "instances", label = "QUALITY_RAID_WHERE_IN" }, { value = "combat", label = "QUALITY_RING_COMBAT" },
        { value = "always", label = "MPLUS_KICKS_ALWAYS" } } }),
    raid({ type = "range", key = "raid.size", label = "ICON_SIZE", min = 20, max = 72, step = 1, disabled = noRaid }),
    raid({ type = "range", key = "raid.spacing", label = "ICON_SPACING", min = 0, max = 24, step = 1,
      disabled = function(m) return not (m.db.raid.battleRes and m.db.raid.lust) end }),
    raid(Opt.With(Opt.Text("raid.text", "QUALITY_RAID_TEXT", { min = 8, max = 28, colorless = true }), { disabled = noRaid })),
    raid(Opt.With(Opt.Border("raid.border", "UF_BORDER"), { disabled = noRaid })),

    { type = "header", label = "QUALITY_ALERTS", icon = "announce" },
    { type = "toggle", key = "combatAlert", label = "QUALITY_COMBAT_ALERT", desc = "QUALITY_COMBAT_ALERT_DESC",
      keywords = "enter leave combat banner alert",
      cog = { { type = "sound", key = "combatSound", label = "QUALITY_ALERTS_SOUND" } } },
    { type = "toggle", key = "alerts.deaths", label = "QUALITY_ALERTS_DEATH", desc = "QUALITY_ALERTS_DEATH_DESC",
      keywords = "death died group party raid announce",
      cog = { { type = "sound", key = "alerts.deathSound", label = "QUALITY_ALERTS_SOUND" } } },
    { type = "toggle", key = "alerts.whisper", label = "QUALITY_ALERTS_WHISPER", desc = "QUALITY_ALERTS_WHISPER_DESC",
      keywords = "whisper message tell battle.net",
      cog = { { type = "sound", key = "alerts.whisperSound", label = "QUALITY_ALERTS_SOUND" } } },
    { type = "toggle", key = "alerts.potion", label = "QUALITY_ALERTS_POTION", desc = "QUALITY_ALERTS_POTION_DESC",
      keywords = "potion ready cooldown drink healing mana combat",
      cog = { { type = "sound", key = "alerts.potionSound", label = "QUALITY_ALERTS_SOUND" } } },
    { type = "toggle", key = "alerts.durability", label = "QUALITY_ALERTS_REPAIR", desc = "QUALITY_ALERTS_REPAIR_DESC",
      keywords = "durability repair broken armor",
      cog = { { type = "range", key = "alerts.durabilityAt", label = "QUALITY_ALERTS_REPAIR_AT",
        unit = "%", min = 5, max = 60, step = 5 } } },
    { type = "toggle", key = "alerts.scroll", label = "QUALITY_ALERTS_SCROLL", desc = "QUALITY_ALERTS_SCROLL_DESC", disabled = noAlerts,
      keywords = "scrolling combat text notices" },
    { type = "range", key = "alerts.duration", label = "FCT_DURATION", unit = "s", min = 1, max = 8, step = 0.5, disabled = noAlerts },
    Opt.With(Opt.Text("alerts.text", "QUALITY_STATS_TEXT", { min = 12, max = 40, colorless = true }), { disabled = noAlerts }),

    { type = "header", label = "DEATHS", icon = "deaths" },
    { type = "toggle", key = "deaths.keep", label = "DEATHS_KEEP", desc = "DEATHS_KEEP_DESC", gate = true,
      keywords = "death recap journal history killed what killed me" },
    { type = "toggle", key = "deaths.open", label = "DEATHS_OPEN", desc = "DEATHS_OPEN_DESC", disabled = noDeaths },
    { type = "range", key = "deaths.count", label = "DEATHS_COUNT", min = 10, max = 200, step = 10, disabled = noDeaths },
    { type = "button", label = "DEATHS_SHOW", desc = "DEATHS_SHOW_DESC", button = "DEATHS_SHOW_BUTTON", icon = "deaths",
      func = function(m) m:ShowDeaths() end },

    { type = "header", label = "QUALITY_STATS", icon = "stats" },
    { type = "toggle", key = "stats.enabled", label = "QUALITY_STATS", desc = "QUALITY_STATS_DESC", gate = true,
      keywords = "stats crit haste mastery versatility leech speed avoidance character" },
    { type = "group", label = "QUALITY_STATS_WHICH" },
    stat("crit"), stat("haste"), stat("mastery"), stat("versatility"), stat("leech"), stat("avoidance"), stat("speed"),
    stat("dodge"), stat("parry"), stat("block"),
    { type = "group", label = "APPEARANCE" },
    { type = "toggle", key = "stats.labels", label = "QUALITY_STATS_LABELS", disabled = noStats },
    { type = "toggle", key = "stats.colors", label = "QUALITY_STATS_COLORS", disabled = noStats },
    { type = "select", key = "stats.side", label = "QUALITY_STATS_SIDE", values = {
        { value = "LEFT", label = "MPLUS_ALIGN_LEFT" }, { value = "RIGHT", label = "DIR_RIGHT" } },
      disabled = function(m) return noStats(m) or not m.db.stats.labels end },
    { type = "range", key = "stats.spacing", label = "SH_SPACING", min = 0, max = 16, step = 1, disabled = noStats },
    Opt.With(Opt.Text("stats.text", "QUALITY_STATS_TEXT", { min = 8, max = 28 }), { disabled = noStats }),

    { type = "header", label = "QUALITY_CROSSHAIR", icon = "crosshair" },
    { type = "toggle", key = "crosshair.enabled", label = "QUALITY_CROSSHAIR", desc = "QUALITY_CROSSHAIR_DESC", gate = true,
      keywords = "crosshair center reticle middle dot melee" },
    cross({ type = "select", key = "crosshair.style", label = "QUALITY_CROSS_STYLE", values = {
        { value = "cross", label = "QUALITY_CROSS_CROSS" }, { value = "crossdot", label = "QUALITY_CROSS_CROSSDOT" },
        { value = "dot", label = "QUALITY_CROSS_DOT" }, { value = "ring", label = "QUALITY_CROSS_RING" } } }),
    cross({ type = "range", key = "crosshair.size", label = "QUALITY_CROSS_SIZE", min = 6, max = 80, step = 2 }),
    { type = "range", key = "crosshair.width", label = "QUALITY_CROSS_WIDTH", min = 1, max = 8, step = 1,
      disabled = function(m) return noCross(m) or m.db.crosshair.style == "dot" end },
    { type = "range", key = "crosshair.gap", label = "QUALITY_CROSS_GAP", min = 0, max = 24, step = 1,
      disabled = function(m) return noCross(m) or not m.db.crosshair.style:find("^cross") end },
    cross({ type = "color", key = "crosshair.color", label = "QUALITY_HELPER_COLOR", token = "accent.primary", reset = true }),
    cross({ type = "range", key = "crosshair.alpha", label = "MOVERS_OPACITY", min = 0.1, max = 1, step = 0.05, percent = true }),
    { type = "toggle", key = "crosshair.outline", label = "QUALITY_CROSS_OUTLINE",
      disabled = function(m) return noCross(m) or m.db.crosshair.style == "ring" end },
    cross({ type = "toggle", key = "crosshair.combatOnly", label = "QUALITY_RING_COMBAT" }),

    { type = "header", label = "QUALITY_DISTANCE", icon = "size" },
    { type = "toggle", key = "distance.enabled", label = "QUALITY_DISTANCE", desc = "QUALITY_DISTANCE_DESC", gate = true,
      keywords = "range distance target yards meters far reach" },
    Opt.With(Opt.Text("distance.text", "QUALITY_STATS_TEXT", { min = 8, max = 40, colorless = true }),
        { disabled = function(m) return not m.db.distance.enabled end }),

    { type = "tab", label = "QUALITY_TAB_CURSOR", close = "cursor" },
    { type = "header", label = "QUALITY_CURSOR", icon = "cursor" },
    { type = "toggle", key = "cursorRing", label = "QUALITY_RING", desc = "QUALITY_RING_DESC", gate = true,
      keywords = "cursor mouse ring circle highlight" },
    ringRow({ type = "range", key = "ringSize", label = "QUALITY_RING_SIZE", min = 24, max = 128, step = 2 }),
    ringRow({ type = "select", key = "ringWidth", label = "QUALITY_RING_WIDTH", values = { { value = "Thin", label = "QUALITY_RING_THIN" },
        { value = "Normal", label = "QUALITY_RING_NORMAL" }, { value = "Bold", label = "QUALITY_RING_BOLD" } } }),
    ringRow({ type = "color", key = "ringColor", label = "QUALITY_HELPER_COLOR", token = "accent.primary", reset = true }),
    ringRow({ type = "range", key = "ringAlpha", label = "MOVERS_OPACITY", min = 0.1, max = 1, step = 0.05, percent = true }),
    ringRow({ type = "toggle", key = "ringGcd", label = "QUALITY_RING_GCD", feature = "gcdBar",
      keywords = "gcd global cooldown swipe" }),
    ringRow({ type = "toggle", key = "ringCast", label = "QUALITY_RING_CAST", keywords = "cast channel swipe progress",
      cog = { { type = "color", key = "ringCastColor", label = "QUALITY_RING_CAST_COLOR", token = "accent.secondary", reset = true } } }),
    ringRow({ type = "toggle", key = "ringDot", label = "QUALITY_RING_DOT" }),
    ringRow({ type = "toggle", key = "ringTrail", label = "QUALITY_RING_TRAIL", desc = "QUALITY_RING_TRAIL_DESC",
      keywords = "cursor trail sparkle" }),
    ringRow({ type = "toggle", key = "ringCombatOnly", label = "QUALITY_RING_COMBAT", desc = "QUALITY_RING_COMBAT_DESC" }),

    { type = "tab", label = "QUALITY_TAB_TRAVEL", close = "travel" },
    { type = "header", label = "QUALITY_SKYRIDING", icon = "skyriding", feature = "skyriding" },
    sky({ type = "toggle", key = "skyriding.enabled", label = "QUALITY_SKYRIDING", desc = "QUALITY_SKYRIDING_DESC", gate = true,
      disabled = false, keywords = "dragonriding vigor glide speed second wind whirling surge mount" }),
    sky({ type = "toggle", key = "skyriding.speed", label = "QUALITY_SKY_SPEED" }),
    sky({ type = "toggle", key = "skyriding.secondWind", label = "QUALITY_SKY_WIND" }),
    sky({ type = "toggle", key = "skyriding.surge", label = "QUALITY_SKY_SURGE" }),
    sky({ type = "toggle", key = "skyriding.hideGround", label = "QUALITY_SKY_GROUND", desc = "QUALITY_SKY_GROUND_DESC" }),
    sky({ type = "range", key = "skyriding.width", label = "UF_WIDTH", min = 120, max = 480, step = 2 }),
    sky({ type = "range", key = "skyriding.height", label = "UF_HEIGHT", min = 6, max = 30, step = 1 }),
    sky({ type = "color", key = "skyriding.color", label = "QUALITY_HELPER_COLOR", token = "accent.primary", reset = true }),
    sky(Opt.With(Opt.Text("skyriding.text", "QUALITY_SKY_SPEED", { min = 8, max = 28 }),
        { disabled = function(m) return not (m.db.skyriding.enabled and m.db.skyriding.speed) end })),
    { type = "header", label = "QUALITY_FLIGHT", icon = "maps" },
    { type = "toggle", key = "flight.enabled", label = "QUALITY_FLIGHT_SHOW", desc = "QUALITY_FLIGHT_DESC", gate = true,
      keywords = "flight path taxi timer gryphon wyvern travel eta" },
    { type = "toggle", key = "flight.mapTimes", label = "QUALITY_FLIGHT_MAP", desc = "QUALITY_FLIGHT_MAP_DESC", disabled = noFlight,
      keywords = "flight map tooltip time" },
    { type = "toggle", key = "flight.land", label = "QUALITY_FLIGHT_LAND_SHOW", desc = "QUALITY_FLIGHT_LAND_DESC", disabled = noFlight,
      keywords = "land early dismount taxi" },
    { type = "range", key = "flight.width", label = "UF_WIDTH", min = 160, max = 480, step = 2, disabled = noFlight },
    { type = "description", text = function()
        local m = ns.modules.Quality
        return m and m.FlightCount and ns.L.QUALITY_FLIGHT_LEARNED:format(m:FlightCount()) or ""
    end },
    { type = "button", label = "QUALITY_FLIGHT_FORGET", desc = "QUALITY_FLIGHT_FORGET_DESC", button = "QUALITY_FLIGHT_FORGET_BUTTON",
      icon = "delete", func = function(m) m:ForgetFlights() end },

    { type = "tab", label = "QUALITY_TAB_FEED", preview = false },
    { type = "header", label = "QUALITY_ROLLS", icon = "dice" },
    { type = "toggle", key = "rolls.enabled", label = "QUALITY_ROLLS", desc = "QUALITY_ROLLS_DESC", gate = true,
      keywords = "loot roll need greed pass transmog dice group window" },
    { type = "range", key = "rolls.width", label = "UF_WIDTH", min = 260, max = 560, step = 2, disabled = noRolls },
    { type = "select", key = "rolls.grow", label = "QUALITY_FEED_GROW", values = { { value = "up", label = "DIR_UP" },
        { value = "down", label = "DIR_DOWN" } }, disabled = noRolls },
    { type = "button", label = "QUALITY_ROLLS_TEST", button = "QUALITY_ROLLS_TEST_BUTTON", icon = "preview", disabled = noRolls,
      func = function(m) m:ShowTest(not m.testShown) end },
    { type = "header", label = "QUALITY_FEED", icon = "loot" },
    { type = "toggle", key = "feed.enabled", label = "QUALITY_FEED_SHOW", desc = "QUALITY_FEED_DESC", gate = true,
      keywords = "loot feed received items gold money currency toast list" },
    { type = "toggle", key = "feed.items", label = "QUALITY_FEED_ITEMS", disabled = noFeed },
    { type = "select", key = "feed.minQuality", label = "QUALITY_FEED_MIN", desc = "QUALITY_FEED_MIN_DESC", values = FEED_QUALITY,
      disabled = function(m) return noFeed(m) or not m.db.feed.items end },
    { type = "toggle", key = "feed.money", label = "QUALITY_FEED_MONEY", desc = "QUALITY_FEED_MONEY_DESC", disabled = noFeed },
    { type = "toggle", key = "feed.currency", label = "QUALITY_FEED_CURRENCY", disabled = noFeed },
    { type = "group", label = "QUALITY_FEED_LAYOUT" },
    { type = "range", key = "feed.duration", label = "FCT_DURATION", unit = "s", min = 2, max = 20, step = 1, disabled = noFeed },
    { type = "range", key = "feed.rows", label = "QUALITY_FEED_ROWS", min = 1, max = 10, step = 1, disabled = noFeed },
    { type = "range", key = "feed.width", label = "UF_WIDTH", min = 180, max = 400, step = 2, disabled = noFeed },
    { type = "select", key = "feed.grow", label = "QUALITY_FEED_GROW", values = {
        { value = "up", label = "GROW_UP" }, { value = "down", label = "GROW_DOWN" } }, disabled = noFeed },

    { type = "tab", label = "QUALITY_TAB_INTERFACE", preview = false },
    { type = "header", label = "QUALITY_INTERFACE", icon = "quality" },
    { type = "toggle", key = "hideTalkingHead", label = "HIDE_TALKING_HEAD", desc = "HIDE_TALKING_HEAD_DESC" },
    { type = "toggle", key = "hideZoneText", label = "QUALITY_ZONE_TEXT", desc = "QUALITY_ZONE_TEXT_DESC",
      keywords = "zone name subzone banner" },
    { type = "toggle", key = "hideBossBanner", label = "QUALITY_BOSS_BANNER", desc = "QUALITY_BOSS_BANNER_DESC",
      keywords = "boss kill banner loot" },
    { type = "toggle", key = "hideBossEmotes", label = "QUALITY_BOSS_EMOTES", desc = "QUALITY_BOSS_EMOTES_DESC",
      keywords = "boss emote whisper bossblock quiet raid warning" },
    { type = "toggle", key = "muteMusic", label = "QUALITY_MUTE_MUSIC", desc = "QUALITY_MUTE_DESC",
      keywords = "bossblock boss fight encounter mute music sound quiet" },
    { type = "toggle", key = "muteAmbience", label = "QUALITY_MUTE_AMBIENCE", desc = "QUALITY_MUTE_DESC",
      keywords = "bossblock boss fight encounter mute ambience sound quiet" },
    { type = "toggle", key = "muteSfx", label = "QUALITY_MUTE_SFX", desc = "QUALITY_MUTE_DESC",
      keywords = "bossblock boss fight encounter mute effects sfx sound quiet" },
    { type = "toggle", key = "muteErrorSpeech", label = "QUALITY_MUTE_ERRORS", desc = "QUALITY_MUTE_DESC",
      keywords = "bossblock boss fight encounter mute error speech voice not ready sound quiet" },
    { type = "select", key = "hideWhere", label = "QUALITY_HIDE_WHERE", desc = "QUALITY_HIDE_WHERE_DESC",
      keywords = "bossblock quiet instance dungeon raid only where", values = {
        { value = "always", label = "QUALITY_HIDE_ALWAYS" }, { value = "instances", label = "QUALITY_HIDE_INSTANCES" },
        { value = "raids", label = "QUALITY_HIDE_RAIDS" }, { value = "listed", label = "QUALITY_HIDE_LISTED" } } },
    { type = "button", label = "QUALITY_QUIET_ADD", desc = "QUALITY_QUIET_ADD_DESC", button = "QUALITY_QUIET_ADD_BUTTON", icon = "add",
      keywords = "bossblock quiet instance list add this dungeon raid", hidden = notListed,
      disabled = function(m) return m.CurrentInstance() == nil end,
      func = function(m)
          if m:QuietListAdd() and ns.Config.RebuildPage then ns.Config:RebuildPage("Quality") end
      end },
    { type = "select", label = "QUALITY_QUIET_PICK", desc = "QUALITY_QUIET_PICK_DESC", values = QUIET_VALUES,
      keywords = "bossblock quiet instance list", hidden = function(m) return notListed(m) or #m.QuietListEntries() == 0 end,
      get = function(m) return quietPick or (m.QuietListEntries()[1] or {}).id end, set = function(_, v) quietPick = v end },
    { type = "button", label = "QUALITY_QUIET_REMOVE", desc = "QUALITY_QUIET_REMOVE_DESC", button = "DELETE", icon = "delete",
      hidden = function(m) return notListed(m) or #m.QuietListEntries() == 0 end,
      func = function(m)
          if m:QuietListRemove(quietPick or (m.QuietListEntries()[1] or {}).id) then
              quietPick = nil
              if ns.Config.RebuildPage then ns.Config:RebuildPage("Quality") end
          end
      end },
    { type = "toggle", key = "filterErrors", label = "FILTER_ERRORS", desc = "FILTER_ERRORS_DESC", keywords = "red text spam" },
    { type = "toggle", key = "achievementScreenshot", label = "ACHIEVEMENT_SCREENSHOT", desc = "ACHIEVEMENT_SCREENSHOT_DESC" },

    { type = "tab", label = "QUALITY_TAB_GAME", preview = false },
    { type = "header", label = "QUALITY_CAMERA", icon = "camera" },
    cvarRow("cameraDistanceMaxZoomFactor", "number", { label = "QUALITY_CAMERA_MAX", desc = "QUALITY_CAMERA_MAX_DESC",
      min = 1, max = 2.6, step = 0.1,
      keywords = "camera zoom distance" }),
    cvarRow("cameraYawMoveSpeed", "number", { label = "QUALITY_CAMERA_YAW", desc = "QUALITY_CAMERA_YAW_DESC",
      min = 60, max = 360, step = 10,
      keywords = "camera turn speed" }),
    { type = "header", label = "QUALITY_CVARS", icon = "sliders" },
    cvarRow("SpellQueueWindow", "number", { label = "QUALITY_SPELL_QUEUE", desc = "QUALITY_SPELL_QUEUE_DESC", min = 0, max = 400, step = 10,
      keywords = "spell queue latency" }),
    cvarRow("autoDismountFlying", nil, { label = "QUALITY_DISMOUNT", desc = "QUALITY_DISMOUNT_DESC", keywords = "dismount flying cast" }),
    cvarRow("alwaysCompareItems", nil, { label = "QUALITY_COMPARE", desc = "QUALITY_COMPARE_DESC", keywords = "compare tooltip" }),
    cvarRow("autoClearAFK", nil, { label = "QUALITY_CLEAR_AFK", desc = "QUALITY_CLEAR_AFK_DESC", keywords = "afk away" }),
    cvarRow("Sound_EnableErrorSpeech", nil, { label = "QUALITY_ERROR_SPEECH", desc = "QUALITY_ERROR_SPEECH_DESC",
      keywords = "voice error speech" }),
    cvarRow("ffxGlow", nil, { label = "QUALITY_FFX_GLOW", desc = "QUALITY_FFX_GLOW_DESC", keywords = "glow bloom" }),
    cvarRow("ffxDeath", nil, { label = "QUALITY_FFX_DEATH", desc = "QUALITY_FFX_DEATH_DESC", keywords = "death grey" }),
    cvarRow("screenshotQuality", "number", { label = "QUALITY_SCREENSHOT", desc = "QUALITY_SCREENSHOT_DESC", min = 1, max = 10, step = 1,
      keywords = "screenshot quality" }),
    { type = "header", label = "BLIZZARD_FEATURES", icon = "cog" },
    { type = "button", label = "COOLDOWN_MANAGER", desc = "QUALITY_CDM_LINK_DESC", button = "AUTO_OPEN_PAGE", icon = "link",
      keywords = "cooldown viewer tracker", func = function() ns.Config:Show("Tracker") end },
})
