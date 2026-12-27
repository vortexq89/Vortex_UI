local _, ns = ...
local L, Skin = ns.L, ns.Skin
local M = ns.modules.Quality

--[[ Your stats on the screen, a line each. The values are the game's own and go straight into the text: in fights it keeps them
    to itself, so nothing is computed with them then (versatility is a sum of two; there only the one from gear is shown). ]]
local OWNER = {}
local VERSATILITY = 29 -- CR_VERSATILITY_DAMAGE_DONE
local BASE_SPEED = 7   -- yards per second on foot: 100 %
local box

local function versatility()
    local gear = GetCombatRatingBonus(VERSATILITY)
    if ns.Secret.IsSecret(gear) then return gear end
    return gear + GetVersatilityBonus(VERSATILITY)
end
local function speed()
    local now = GetUnitSpeed("player")
    if ns.Secret.IsSecret(now) then return GetSpeed() end
    return now / BASE_SPEED * 100
end

-- key, the game's word (a global string), value, colour (the secondary stats in the colours the damage reports use), feature
local STATS = {
    { "crit", "STAT_CRITICAL_STRIKE", function() return GetCritChance() end, { 1, 0.42, 0.38 } },
    { "haste", "STAT_HASTE", function() return GetHaste() end, { 1, 0.82, 0.32 } },
    { "mastery", "STAT_MASTERY", function() return (GetMasteryEffect()) end, { 0.72, 0.52, 1 }, "secondaryStats" },
    { "versatility", "STAT_VERSATILITY", versatility, { 0.42, 0.80, 1 }, "secondaryStats" },
    { "leech", "STAT_LIFESTEAL", function() return GetLifesteal() end, { 0.45, 0.90, 0.60 }, "secondaryStats" },
    { "avoidance", "STAT_AVOIDANCE", function() return GetAvoidance() end, { 0.60, 0.75, 0.90 }, "secondaryStats" },
    { "speed", "STAT_SPEED", speed, { 0.55, 0.95, 0.90 } },
    { "dodge", "STAT_DODGE", function() return GetDodgeChance() end, { 0.85, 0.85, 0.60 } },
    { "parry", "STAT_PARRY", function() return GetParryChance() end, { 0.95, 0.70, 0.45 } },
    { "block", "STAT_BLOCK", function() return GetBlockChance() end, { 0.75, 0.75, 0.82 } },
}
M.STATS = STATS

function M.BuildStats(parent, name)
    local f = CreateFrame("Frame", name, parent)
    f.rows = {}
    for i in ipairs(STATS) do
        local r = CreateFrame("Frame", nil, f)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.value = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.rows[i] = r
    end
    return f
end

-- values: { [key] = number } for a sample, nil for your own
function M:StyleStats(f)
    local d = self.db.stats
    local h, w, y = d.text.size + d.spacing, 0, 0
    local right = d.side == "RIGHT"
    f.shown = {}
    for i, s in ipairs(STATS) do
        local r = f.rows[i]
        local on = d[s[1]] and ns:Supports(s[5])
        r:SetShown(on)
        if on then
            f.shown[#f.shown + 1] = i
            Skin:TextSpec(r.name, d.text, "body", "text.secondary")
            Skin:TextSpec(r.value, d.text, "number", "text.primary")
            if d.colors then r.value:SetTextColor(unpack(s[4])) end
            r.name:SetText(d.labels and _G[s[2]] or "")
            w = math.max(w, d.labels and r.name:GetStringWidth() or 0)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r:SetPoint("TOPRIGHT", 0, -y)
            r:SetHeight(h)
            y = y + h
        end
    end
    local value = d.text.size * 3.6 -- (room for "100.0%")
    f:SetSize(math.max(20, w + (d.labels and 10 or 0) + value), math.max(h, y))
    for _, i in ipairs(f.shown) do
        local r = f.rows[i]
        r.name:ClearAllPoints(); r.value:ClearAllPoints()
        r.name:SetPoint(right and "RIGHT" or "LEFT")
        r.value:SetPoint(right and "LEFT" or "RIGHT")
    end
end

function M.FillStats(f, values)
    for _, i in ipairs(f.shown) do
        local s = STATS[i]
        f.rows[i].value:SetFormattedText("%.1f%%", values and values[s[1]] or s[3]())
    end
end

local wait
local function soon()
    if wait or not (box and box:IsShown()) then return end
    wait = true
    C_Timer.After(0.2, function()
        wait = nil
        if box:IsShown() then ns.SafeCall(M.FillStats, box) end
    end)
end

local ticker
function M:ApplyStats()
    local d = self.db.stats
    if ticker then ticker:Cancel(); ticker = nil end
    if not (self:IsEnabled() and d.enabled) then if box then box:Hide() end return end
    if not box then
        box = M.BuildStats(UIParent, "VortexUI_Stats")
        self:Movable("quality.stats", box, L.QUALITY_STATS, "stats", function() M:ApplyStats() end)
    end
    self:StyleStats(box)
    self.Put(box, d)
    box:Show()
    M.FillStats(box)
    if d.speed then ticker = C_Timer.NewTicker(0.25, function() ns.SafeCall(M.FillStats, box) end) end -- (no event for it)
end

function M:SetupStats()
    for _, e in ipairs({ "UNIT_STATS", "COMBAT_RATING_UPDATE", "MASTERY_UPDATE", "SPEED_UPDATE", "LIFESTEAL_UPDATE", "AVOIDANCE_UPDATE",
        "PLAYER_REGEN_ENABLED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        ns.Events:On(e, OWNER, soon)
    end
    ns.Events:OnUnit("UNIT_AURA", OWNER, soon, "player")
end
