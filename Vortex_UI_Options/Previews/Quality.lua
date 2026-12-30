local _, ns = ...
local L, P = ns.L, ns.Previews
local W = ns.Widgets

--[[ The helpers of Quality of Life as they stand on the screen, each tab its own, built and styled by the module itself. What
    is switched off is drawn faint, so the picture shows what there is to have. ]]
local ROW = 40
local OFF = 0.55 -- (stronger than elsewhere: at first everything here is off)

local function off(f, on) f:SetAlpha(on and 1 or OFF) end

P:Register("helpers", {
    module = "Quality",
    width = 560,
    height = 176,
    build = function(stage, m)
        local raid = ns:Supports("raidCooldowns") and m.BuildRaid(stage)
        local sky = ns:Supports("skyriding") and m.BuildSkyriding(stage)
        local cursor, cross = m.BuildCursor(stage), m.BuildCrosshair(stage)
        local stats, alerts, far = m.BuildStats(stage), m.BuildAlerts(stage), m.BuildDistance(stage)
        local arrow = W.Icon(stage, "cursor", 18, "text.primary", "OVERLAY")
        local VALUES = { crit = 24.8, haste = 18.3, mastery = 41.6, versatility = 9.2, leech = 3.1, avoidance = 2.4, speed = 100,
            dodge = 8.5, parry = 12.1, block = 22.7 }
        -- the cursor and the skyriding bar stand alone, in the middle, on the tabs that set them up
        local parts = { [stats] = "combat", [alerts] = "combat", [cross] = "combat", [far] = "combat",
            [cursor] = "cursor", [arrow] = "cursor" }
        if raid then parts[raid] = "combat" end
        if sky then parts[sky] = "travel" end
        return function(self)
            local db, tab = m.db, self.close or "combat"
            m:StyleStats(stats)
            m.FillStats(stats, VALUES)
            stats:ClearAllPoints()
            stats:SetPoint("TOPLEFT", 12, -P.MARGIN)
            off(stats, db.stats.enabled)
            P.Hot(self, stats, "stats.enabled", L.QUALITY_STATS, { "stats.enabled", "stats.labels", "stats.colors", "stats.text.size" })

            local list = m.AlertSamples()
            if #list == 0 then list = { { text = L.QUALITY_COMBAT_IN, token = "state.danger", icon = "cat-combat" } } end
            m:PaintAlerts(alerts, { list[1], list[2] })
            alerts:ClearAllPoints()
            alerts:SetPoint("TOP", 20, -P.MARGIN)
            off(alerts, #m.AlertSamples() > 0)

            m:StyleCrosshair(cross)
            cross:ClearAllPoints()
            cross:SetPoint("TOP", -30, -P.MARGIN - 2 * ROW)
            if not db.crosshair.enabled then cross:SetAlpha(OFF * db.crosshair.alpha) end
            P.Hot(self, cross, "crosshair.enabled", L.QUALITY_CROSSHAIR, { "crosshair.enabled", "crosshair.style", "crosshair.size" })

            m:PaintDistance(far, 8, 25)
            far:ClearAllPoints()
            far:SetPoint("TOP", 60, -P.MARGIN - 2 * ROW)
            off(far, db.distance.enabled)
            P.Hot(self, far, "distance.enabled", L.QUALITY_DISTANCE, { "distance.enabled", "distance.text.size" })

            m:StyleCursor(cursor)
            m.SampleCursor(cursor)
            cursor:ClearAllPoints()
            cursor:SetPoint("CENTER")
            off(cursor, db.cursorRing)
            arrow:ClearAllPoints()
            arrow:SetPoint("TOPLEFT", cursor, "CENTER", -2, 2)
            P.Hot(self, cursor, "cursorRing", L.QUALITY_RING, { "cursorRing", "ringSize", "ringWidth", "ringGcd", "ringCast" })

            if raid then
                m:StyleRaid(raid, true)
                m:SampleRaid(raid)
                raid:ClearAllPoints()
                raid:SetPoint("TOPRIGHT", -16, -P.MARGIN)
                for part, key in pairs({ [raid.res] = "battleRes", [raid.haste] = "lust" }) do off(part, db.raid[key]) end
                P.Hot(self, raid, "raid.battleRes", L.QUALITY_RAID, { "raid.battleRes", "raid.lust", "raid.size", "raid.spacing" })
            end
            if sky then
                m:StyleSkyriding(sky)
                m.SampleSkyriding(sky)
                sky:ClearAllPoints()
                sky:SetPoint("CENTER")
                off(sky, db.skyriding.enabled)
                P.Hot(self, sky, "skyriding.enabled", L.QUALITY_SKYRIDING, { "skyriding.enabled", "skyriding.width", "skyriding.height" })
            end
            for part, where in pairs(parts) do part:SetShown(where == tab) end
        end
    end,
})
