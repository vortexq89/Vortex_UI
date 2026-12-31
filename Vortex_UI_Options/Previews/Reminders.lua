local _, ns = ...
local P, L = ns.Previews, ns.L

--[[ What the Cooldown Manager's page shows beside its viewers (tab Reminders): the reminders that are switched on, as if all of it
    were missing, and under them the movement alert and the aura bars. Drawn by the module at their real sizes; what is switched
    off is faint. ]]
local GAP, CAPTION = 40, 18

-- { draws it (and returns how far it reaches beyond its frame), whether it is on, the setting a click leads to, its name, the
--   rows of its quick edit }
local PARTS = {
    { function(m, f) return m:DrawReminderSample(f) end, "reminders", "reminders.size", "TRACKER_REMINDERS",
        { "reminders.style", "reminders.size", "reminders.glow", "reminders.labels" } },
    { function(m, f) m:DrawMobilitySample(f) end, "mobility", "mobility.size", "TRACKER_MOVE_ALERT",
        { "mobility.enabled", "mobility.size" } },
    { function(m, f) m:DrawAuraBarSample(f) end, "auraBars", "auraBars.width", "TRACKER_AURABARS",
        { "auraBars.enabled", "auraBars.width", "auraBars.height", "auraBars.grow" } },
}

-- tall: the height of what stands beside it, so that both names are on one line
local function put(f, stage, x, y, tall)
    f:ClearAllPoints()
    f:SetPoint("TOP", stage, "TOP", x, -y)
    f.caption:ClearAllPoints()
    f.caption:SetPoint("TOP", f, "TOP", 0, -(tall or f:GetHeight() + f.under) - CAPTION + 12)
end

-- -> draw(stage, shown)
function P.Reminders(stage, m)
    local parts
    return function(self, shown)
        if not (shown or parts) then return end
        if not parts then
            parts = {}
            for i, p in ipairs(PARTS) do
                local f = CreateFrame("Frame", nil, stage)
                f.caption = P.Caption(stage, L[p[4]])
                parts[i] = f
            end
            parts[1].vuiSpread = true -- (its plate is wider than the icons)
        end
        for i, f in ipairs(parts) do
            local on = shown and (i ~= 2 or ns:Supports("cdmReminders")) -- (that one is for Retail)
            f:SetShown(on); f.caption:SetShown(on)
            if on then
                local p = PARTS[i]
                local over, under = p[1](m, f)
                f.over, f.under = over or 0, under or 0
                f:SetAlpha(m.db[p[2]].enabled and 1 or P.OFF)
                P.Hot(self, f, p[3], L[p[4]], p[5])
            end
        end
        if not shown then return end
        local top, alert, bars = unpack(parts)
        local y = P.MARGIN + top.over
        put(top, stage, 0, y)
        y = y + top:GetHeight() + top.under + CAPTION + 22
        if not alert:IsShown() then return put(bars, stage, 0, y) end
        local aw, bw = math.max(alert:GetWidth(), alert.caption:GetStringWidth()), math.max(bars:GetWidth(), bars.caption:GetStringWidth())
        local x = -(aw + GAP + bw) / 2
        local tall = math.max(alert:GetHeight(), bars:GetHeight())
        put(alert, stage, x + aw / 2, y, tall)
        put(bars, stage, x + aw + GAP + bw / 2, y, tall)
    end
end
