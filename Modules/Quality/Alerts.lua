local _, ns = ...
local L, Skin, W = ns.L, ns.Skin, ns.Widgets
local M = ns.modules.Quality

--[[ Alerts: short lines in one place of the screen, for what is easy to miss: a fight begins or ends, somebody of the group died,
    armor that is about to break, a potion that can be drunk again, a whisper. Several at once stand under one another,
    the newest on top; each goes on its own. ]]
local OWNER = {}
local LINES, GAP = 4, 4
local box
local lines = {} -- what stands there, newest first: { text, token | color, icon, ends }

local function line(parent)
    local r = CreateFrame("Frame", nil, parent)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.text:SetPoint("CENTER")
    r.icon = W.Icon(r, "bell", 20, "text.primary", "OVERLAY")
    r.icon:SetPoint("RIGHT", r.text, "LEFT", -8, 0)
    return r
end

function M.BuildAlerts(parent, name)
    local f = CreateFrame("Frame", name, parent)
    f.rows = {}
    for i = 1, LINES do f.rows[i] = line(f) end
    return f
end

function M:PaintAlerts(f, list)
    local d = self.db.alerts
    local h = d.text.size + 8
    f:SetSize(420, h)
    for i, r in ipairs(f.rows) do
        local e = list[i]
        r:SetShown(e ~= nil)
        if e then
            r:SetSize(420, h)
            r:ClearAllPoints()
            r:SetPoint("TOP", 0, -(i - 1) * (h + GAP))
            Skin:TextSpec(r.text, d.text, "title", e.token)
            r.text:SetText(e.text)
            ns.Icons:Apply(r.icon, e.icon, math.min(28, d.text.size))
            ns.Icons:Tint(r.icon, e.token)
        end
    end
end

local function sweepOld()
    local now = GetTime()
    for i = #lines, 1, -1 do if lines[i].ends <= now then table.remove(lines, i) end end
    M:ApplyAlerts()
end

-- text may hold a colour of its own (a name in its class colour)
function M:Say(text, token, icon)
    local d = self.db.alerts
    -- (among the scrolling text instead of a place of their own, while that is on)
    if d.scroll and ns.modules.CombatText.Notice(text, token, { glyph = icon, color = { ns.Theme:Color(token) } }) then return end
    table.insert(lines, 1, { text = text, token = token, icon = icon, ends = GetTime() + d.duration - 0.05 })
    lines[LINES + 1] = nil
    self:ApplyAlerts()
    if box then ns.Anim:FadeIn(box.rows[1], 0.15) end
    ns.After(d.duration, function() ns.SafeCall(sweepOld) end)
end

function M.AlertSamples()
    local d, out = M.db.alerts, {}
    local function add(on, text, token, icon) if on then out[#out + 1] = { text = text, token = token, icon = icon } end end
    add(M.db.combatAlert, L.QUALITY_COMBAT_IN, "state.danger", "cat-combat")
    add(d.deaths, L.QUALITY_ALERT_DIED:format(L.PREVIEW_PARTY_HEALER), "text.primary", "deaths")
    add(d.durability, L.QUALITY_ALERT_REPAIR:format(d.durabilityAt), "state.warning", "durability")
    add(d.potion, L.QUALITY_ALERT_POTION, "state.success", "test")
    add(d.whisper, L.QUALITY_ALERT_WHISPER:format(L.PREVIEW_PARTY_DPS1), "accent.primary", "chat")
    return out
end

function M:ApplyAlerts()
    local d = self.db.alerts
    local sample = self:ShowsSamples()
    local list = sample and M.AlertSamples() or lines
    if not self:IsEnabled() or #list == 0 then if box then box:Hide() end return end
    if not box then
        box = M.BuildAlerts(UIParent, "VortexUI_Alerts")
        box:SetFrameStrata("HIGH")
        self:Movable("quality.alerts", box, L.QUALITY_ALERTS, "alerts", function() M:ApplyAlerts() end)
    end
    self:PaintAlerts(box, list)
    self.Put(box, d)
    box:Show()
end
function M.AlertBox() return box end -- (for the tests)

---------------------------------------------------------------- what sets them off
function M.ShowCombatBanner(entering)
    if not (M:IsEnabled() and M.db.combatAlert) then return end
    M:Say(entering and L.QUALITY_COMBAT_IN or L.QUALITY_COMBAT_OUT, entering and "state.danger" or "state.success", "cat-combat")
    if M.db.combatSound ~= "" then ns.Media:PlaySound(M.db.combatSound) end
end

local group, dead = { player = true }, {}
for i = 1, 4 do group["party" .. i] = true end
for i = 1, 40 do group["raid" .. i] = true end

function M.WatchDeath(unit)
    if not group[unit] or (unit:find("^party") and IsInRaid()) or UnitIsUnit(unit, "player") then return end
    local is = UnitIsDeadOrGhost(unit)
    if ns.Secret.IsSecret(is) then return end
    if not is then dead[unit] = nil return end
    if dead[unit] or UnitIsFeignDeath(unit) then return end
    dead[unit] = true
    local name, _, class = UnitName(unit), nil, select(2, UnitClass(unit))
    if ns.Secret.IsSecret(name) or ns.Secret.IsSecret(class) or not name then return end
    M:Say(L.QUALITY_ALERT_DIED:format(ns.Util.WrapClass(class, name)), "text.primary", "deaths")
    if M.db.alerts.deathSound ~= "" then ns.Media:PlaySound(M.db.alerts.deathSound) end
end

-- The most worn piece in percent, or nil when nothing you wear can wear out.
function M.LowestDurability()
    local low
    for slot = 1, 19 do
        local now, max = GetInventoryItemDurability(slot)
        if now and max and max > 0 then low = math.min(low or 100, now / max * 100) end
    end
    return low and math.floor(low + 0.5)
end

local told
local function durability()
    local low = M.LowestDurability()
    if not low or low > M.db.alerts.durabilityAt then told = nil return end
    if told or InCombatLockdown() then return end -- (after the fight; once, until it is repaired)
    told = true
    M:Say(L.QUALITY_ALERT_REPAIR:format(low), "state.warning", "durability")
end

local function whisper(_, event, _, sender)
    if ns.Secret.IsSecret(sender) or type(sender) ~= "string" then return end
    if event == "CHAT_MSG_WHISPER" then sender = Ambiguate(sender, "short") end
    M:Say(L.QUALITY_ALERT_WHISPER:format(sender), "accent.primary", "chat")
    if M.db.alerts.whisperSound ~= "" then ns.Media:PlaySound(M.db.alerts.whisperSound) end
end

-- All potions share one cooldown. The one you drank says when it ends; with none left in the bags the last one seen still does.
local potions, potionEnds
local CONSUMABLE, POTION = 0, 1
local function potionsInBags()
    local seen = potions or {}
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id and not seen[id] then
                local _, _, _, _, _, class, kind = C_Item.GetItemInfoInstant(id)
                if class == CONSUMABLE and kind == POTION then seen[id] = true end
            end
        end
    end
    return seen
end
function M.WatchPotion()
    for id in pairs(potions or potionsInBags()) do
        local start, length, running = C_Item.GetItemCooldown(id)
        if ns.Secret.IsSecret(start) or ns.Secret.IsSecret(length) then return end
        if running and start and start > 0 and (length or 0) >= 30 then -- (shorter ones are the global cooldown)
            local ends = start + length
            if not potionEnds or math.abs(ends - potionEnds) > 0.5 then
                potionEnds = ends
                ns.After(math.max(0, ends - GetTime()), function()
                    if potionEnds ~= ends then return end -- (drunk again, or set back)
                    potionEnds = nil
                    if not (M:IsEnabled() and M.db.alerts.potion) then return end
                    M:Say(L.QUALITY_ALERT_POTION, "state.success", "test")
                    if M.db.alerts.potionSound ~= "" then ns.Media:PlaySound(M.db.alerts.potionSound) end
                end)
            end
            return
        end
    end
end

function M:ListenAlerts()
    ns.Events:OffAll(OWNER)
    local d = self.db.alerts
    if not self:IsEnabled() then return end
    if d.deaths then ns.Events:On("UNIT_HEALTH", OWNER, function(_, _, unit) M.WatchDeath(unit) end) end
    if d.durability then
        for _, e in ipairs({ "UPDATE_INVENTORY_DURABILITY", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do
            ns.Events:On(e, OWNER, durability)
        end
    end
    if d.potion then
        potions = potionsInBags()
        ns.Events:On("BAG_UPDATE_DELAYED", OWNER, function() if not InCombatLockdown() then potions = potionsInBags() end end)
        ns.Events:On("BAG_UPDATE_COOLDOWN", OWNER, M.WatchPotion)
    end
    if d.whisper then
        ns.Events:On("CHAT_MSG_WHISPER", OWNER, whisper)
        ns.Events:On("CHAT_MSG_BN_WHISPER", OWNER, whisper)
    end
end
