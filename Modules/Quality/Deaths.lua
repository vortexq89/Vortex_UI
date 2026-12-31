local _, ns = ...
local L, Skin, W, Secret = ns.L, ns.Skin, ns.Widgets, ns.Secret
local M = ns.modules.Quality

--[[ Death journal: what the game's own recap knows about each of your deaths, kept when the game forgets it. Every hit with who
    did it, how much of your health it took, how long before the end, and whether it could have been avoided; and, over all of
    them, what kills you most. For every character, on both clients (C_DeathRecap). A field the game keeps to itself is left out.

        M.ReadDeath()          the last death out of the game's recap -> { hits, health } or nil
        M.Deaths()             the journal, the newest first (global.deaths)
        M.WorstKillers(list)   { { name, count }, … }, the most frequent first
        M:ShowDeaths(sample)   the window (/vortex deaths; /vortex deaths test shows made-up ones) ]]
local OWNER = {}
local SWING = Constants.DeathRecapConsts.SWING_DAMAGE_SPELL_ID
local WORLD = { DROWNING = "spell_shadow_demonbreath", FALLING = "ability_rogue_quickrecovery", FIRE = "spell_fire_fire",
    LAVA = "spell_fire_fire", SLIME = "inv_misc_slime_01" } -- (the game's own pictures for them)
local MOST = 12 -- hits kept of a death

local function plain(v) if Secret.IsSecret(v) then return nil end return v end
local function amount(v)
    v = plain(v)
    return type(v) == "number" and v > 0 and v or nil
end

---------------------------------------------------------------- reading
local function hitOf(e, died, health)
    local kind, hit = plain(e.event) or "", { spell = plain(e.spellId), name = plain(e.spellName) }
    if kind == "SWING_DAMAGE" then
        hit.spell, hit.name = SWING, ACTION_SWING
    elseif kind == "ENVIRONMENTAL_DAMAGE" then
        local what = tostring(plain(e.environmentalType) or ""):upper()
        hit.name, hit.world = _G["ACTION_ENVIRONMENTAL_DAMAGE_" .. what], WORLD[what] or "ability_creature_cursed_05"
    end
    if not plain(e.hideCaster) then hit.by = plain(e.sourceName) end
    hit.amount, hit.over, hit.absorbed = amount(e.amount), amount(e.overkill), amount(e.absorbed)
    hit.avoid, hit.deadly = plain(e.avoidable) and true or nil, plain(e.deadly) and true or nil
    local at, left = plain(e.timestamp), plain(e.currentHP)
    if at and died then hit.before = math.floor((died - at) * 10 + 0.5) / 10 end
    if left and health then hit.left = math.floor(left / health * 100 + 0.5) end
    return hit
end

function M.ReadDeath()
    if not C_DeathRecap.HasRecapEvents() then return nil end
    local events, health = C_DeathRecap.GetRecapEvents(), amount(C_DeathRecap.GetRecapMaxHealth())
    local first = events and events[1] -- (the one that killed you; the others go back in time)
    if not first then return nil end
    local out, died = { health = health, hits = {} }, plain(first.timestamp)
    for i = 1, math.min(#events, MOST) do out.hits[i] = hitOf(events[i], died, health) end
    return out
end

function M.Deaths()
    local g = M.global
    g.deaths = type(g.deaths) == "table" and g.deaths or {}
    return g.deaths
end

local function killer(d)
    local h = d.hits[1]
    return h and (h.by or h.name) or L.DEATHS_UNKNOWN
end

function M.WorstKillers(list)
    local count, out = {}, {}
    for _, d in ipairs(list) do
        local who = killer(d)
        if who ~= L.DEATHS_UNKNOWN then
            if not count[who] then count[who] = { name = who, count = 0 }; out[#out + 1] = count[who] end
            count[who].count = count[who].count + 1
        end
    end
    table.sort(out, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.name < b.name end)
    return out
end

-- Damage of a death, how many did it, and over how many seconds.
function M.DeathSums(d)
    local total, by, seen, long = 0, 0, {}, 0
    for _, h in ipairs(d.hits) do
        total, long = total + (h.amount or 0), math.max(long, h.before or 0)
        local who = h.by or h.name or "?"
        if not seen[who] then seen[who] = true; by = by + 1 end
    end
    return total, by, long
end

---------------------------------------------------------------- the window
local WIDTH, HEIGHT, LIST, PAD, ROW, HIT = 760, 500, 250, 16, 42, 40
local win, picked, sample

local function listRow(i)
    local r = CreateFrame("Button", nil, win.list.child)
    r:SetHeight(ROW)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
    r:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW)
    r.bg = W.Texture(r, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bar = W.Texture(r, "ARTWORK")
    r.bar:SetWidth(2)
    r.bar:SetPoint("TOPLEFT", 0, -4); r.bar:SetPoint("BOTTOMLEFT", 0, 4)
    r.name = W.Text(r, "body", "text.primary")
    r.name:SetPoint("TOPLEFT", 12, -5); r.name:SetPoint("RIGHT", -6, 0)
    r.name:SetWordWrap(false)
    r.where = W.Text(r, "small", "text.muted")
    r.where:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.where:SetPoint("RIGHT", -6, 0)
    r.where:SetWordWrap(false)
    ns.Script(r, "OnEnter", function(self) self.hover = true; self:Paint() end)
    ns.Script(r, "OnLeave", function(self) self.hover = nil; self:Paint() end)
    ns.Script(r, "OnClick", function(self) picked = self.death; M.PaintDeaths() end)
    function r:Paint()
        local on = self.death == picked
        self.bg:SetColorTexture(1, 1, 1, on and 0.07 or self.hover and 0.04 or 0)
        self.bar:SetShown(on)
        W.Color(self.bar, "accent.primary", 1)
    end
    return r
end

local function hitRow(i)
    local r = CreateFrame("Frame", nil, win.hits.child)
    r:SetHeight(HIT)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * HIT)
    r:SetPoint("TOPRIGHT", 0, -(i - 1) * HIT)
    r.fill = W.Texture(r, "BACKGROUND")
    r.fill:SetPoint("TOPLEFT", 0, -2); r.fill:SetPoint("BOTTOMLEFT", 0, 2)
    r.pic = CreateFrame("Frame", nil, r)
    r.pic:SetSize(28, 28)
    r.pic:SetPoint("LEFT", 4, 0)
    r.pic.Icon = r.pic:CreateTexture(nil, "ARTWORK")
    r.pic.Icon:SetAllPoints()
    r.time = W.Text(r, "number", "text.muted", "RIGHT")
    r.time:SetPoint("RIGHT", -6, 0)
    r.left = W.Text(r, "number", "text.secondary", "RIGHT")
    r.left:SetPoint("RIGHT", -62, 0)
    r.amount = W.Text(r, "number", "text.primary", "RIGHT")
    r.amount:SetPoint("RIGHT", -112, 0)
    r.name = W.Text(r, "body", "text.primary")
    r.name:SetPoint("TOPLEFT", 42, -5); r.name:SetPoint("RIGHT", -170, 0)
    r.name:SetWordWrap(false)
    r.by = W.Text(r, "small", "text.secondary")
    r.by:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1)
    r.avoid = W.Text(r, "small", "state.warning")
    r.avoid:SetPoint("LEFT", r.by, "RIGHT", 6, 0)
    r:EnableMouse(true)
    ns.Script(r, "OnEnter", function(self)
        local h = self.hit
        if not h.spell or h.spell == SWING then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(h.spell)
        GameTooltip:Show()
    end)
    ns.Script(r, "OnLeave", function() GameTooltip:Hide() end)
    return r
end

local function build()
    local f = W:Popup(L.DEATHS, WIDTH, HEIGHT, "deaths")
    f.list = W:Scroll(f)
    f.list:SetPoint("TOPLEFT", PAD, -48)
    f.list:SetPoint("BOTTOMLEFT", PAD, 52)
    f.list:SetWidth(LIST)
    f.rule = W.Texture(f, "BORDER")
    Skin:Hairline(f.rule, true)
    f.rule:SetPoint("TOPLEFT", PAD + LIST + 16, -48); f.rule:SetPoint("BOTTOMLEFT", PAD + LIST + 16, 52)
    f.who = W.Text(f, "title", "text.primary")
    f.who:SetPoint("TOPLEFT", PAD + LIST + 32, -48); f.who:SetPoint("RIGHT", -PAD, 0)
    f.who:SetWordWrap(false)
    f.sums = W.Text(f, "desc", "text.secondary")
    f.sums:SetPoint("TOPLEFT", f.who, "BOTTOMLEFT", 0, -6); f.sums:SetPoint("RIGHT", -170, 0)
    f.sums:SetWordWrap(false)
    f.left = W.Text(f, "small", "text.muted", "RIGHT") -- (over the column with your health before each hit)
    f.left:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -PAD - 8 - 62, -99)
    f.left:SetText(L.DEATHS_HEALTH)
    f.hits = W:Scroll(f)
    f.hits:SetPoint("TOPLEFT", PAD + LIST + 32, -102)
    f.hits:SetPoint("BOTTOMRIGHT", -PAD - 8, 52)
    f.empty = W.Text(f, "body", "text.muted", "CENTER")
    f.empty:SetPoint("CENTER", 0, 10)
    f.empty:SetWidth(420)
    f.empty:SetWordWrap(true)
    f.empty:SetText(L.DEATHS_EMPTY)
    f.worst = W.Text(f, "desc", "text.secondary")
    f.worst:SetPoint("BOTTOMLEFT", PAD, 20); f.worst:SetPoint("RIGHT", -190, 0)
    f.worst:SetWordWrap(false)
    f.forget = W:Button(f, L.DEATHS_FORGET, "ghost", "delete", 150)
    f.forget:SetPoint("BOTTOMRIGHT", -PAD, 12)
    f.forget.onClick = function()
        W.Ask({ title = L.DEATHS_FORGET, text = L.DEATHS_FORGET_ASK, ok = L.DEATHS_FORGET, icon = "delete", onOk = function()
            wipe(M.Deaths())
            M.PaintDeaths()
        end })
    end
    f.listRows, f.hitRows = {}, {}
    Skin:Register(f.rule, function(t) W.Color(t, "border.subtle") end)
    Skin:Register(f, function() if f:IsShown() then M.PaintDeaths() end end)
    return f
end

local function paintHit(r, h, health)
    r.hit = h
    r.pic.Icon:SetTexture(h.world and "Interface\\Icons\\" .. h.world or h.spell and C_Spell.GetSpellTexture(h.spell) or 134400)
    Skin:IconFrame(r.pic, r.pic.Icon, ns.Style.Border(), 0.08)
    r.name:SetText(h.name or L.DEATHS_UNKNOWN)
    r.by:SetText(h.by or "")
    r.avoid:SetText(h.avoid and L.DEATHS_AVOIDABLE or "")
    r.amount:SetText(h.amount and AbbreviateNumbers(h.amount) or "–")
    r.left:SetText(h.left and h.left .. "%" or "")
    r.time:SetText(h.before and h.before > 0 and ("−%.1f s"):format(h.before) or "")
    local wide = win.hits:GetWidth() or 0
    r.fill:SetWidth(math.max(1, wide * math.min(1, health and (h.amount or 0) / health or 0)))
    W.Color(r.fill, "state.danger", 0.28)
end

function M.PaintDeaths()
    local list = sample or M.Deaths()
    local any = #list > 0
    if not (picked and tContains(list, picked)) then picked = list[1] end
    for _, part in ipairs({ win.list, win.hits, win.rule, win.who, win.sums, win.left, win.worst }) do part:SetShown(any) end
    win.empty:SetShown(not any)
    win.forget:SetShown(any and not sample)
    for i = 1, math.max(#list, #win.listRows) do
        local r, d = win.listRows[i], list[i]
        if d and not r then r = listRow(i); win.listRows[i] = r end
        if r then r:SetShown(d ~= nil) end
        if d then
            r.death = d
            r.name:SetText(killer(d))
            r.where:SetText((d.zone and d.zone .. "  ·  " or "") .. date("%d.%m. %H:%M", d.at))
            r:Paint()
        end
    end
    win.list.child:SetHeight(math.max(1, #list * ROW))
    win.list:UpdateBar()
    if not any then return end
    local total, by, long = M.DeathSums(picked)
    win.who:SetText(killer(picked))
    local sums = L.DEATHS_SUMS:format(AbbreviateNumbers(total), ("%.1f"):format(long), by)
    win.sums:SetText((picked.boss and picked.boss .. "  ·  " or "") .. (picked.who and picked.who .. "  ·  " or "") .. sums)
    for i = 1, math.max(#picked.hits, #win.hitRows) do
        local r, h = win.hitRows[i], picked.hits[i]
        if h and not r then r = hitRow(i); win.hitRows[i] = r end
        if r then r:SetShown(h ~= nil) end
        if h then paintHit(r, h, picked.health) end
    end
    win.hits.child:SetHeight(math.max(1, #picked.hits * HIT))
    win.hits:UpdateBar()
    local worst = M.WorstKillers(list)[1]
    win.worst:SetText(worst and worst.count > 1 and L.DEATHS_WORST:format(worst.name, worst.count) or "")
end

function M.SampleDeaths()
    local function hit(name, by, much, left, before, spell, avoid)
        return { name = L[name], by = L[by], amount = much, left = left, before = before, spell = spell, avoid = avoid }
    end
    local a, b = "PREVIEW_MOB_HOSTILE", "PREVIEW_MOB_NEUTRAL"
    return { { at = time(), zone = L.PREVIEW_KEYS_DUNGEON1, health = 520000, hits = {
            hit("PREVIEW_SPELL_CAST", a, 310000, 38, 0, 11366, true), hit("PREVIEW_SPELL_CHANNEL", a, 122000, 61, 1.4, 5143),
            hit("PREVIEW_SPELL_CAST", b, 81000, 77, 3.1, 11366) } },
        { at = time() - 86400, zone = L.PREVIEW_KEYS_DUNGEON1, health = 520000, hits = {
            hit("PREVIEW_SPELL_CHANNEL", a, 240000, 44, 0, 5143) } } }
end

function M:ShowDeaths(examples)
    if InCombatLockdown() then ns:Print(L.DEATHS_LATER) return end
    win = win or build()
    sample = examples or nil
    win:Show(); win:Raise()
    M.PaintDeaths()
    return win
end
function M.DeathWindow() return win end -- (for the tests)

---------------------------------------------------------------- a death
local boss
function M.KeepDeath()
    local d = M.ReadDeath()
    if not d then return end
    local name, zone = plain(UnitName("player")), plain(GetRealZoneText())
    d.at, d.who, d.zone, d.boss = time(), name, zone, boss
    local list = M.Deaths()
    table.insert(list, 1, d)
    for i = #list, M.db.deaths.count + 1, -1 do list[i] = nil end
    if win and win:IsShown() and not sample then picked = d; M.PaintDeaths() end
    return d
end

-- You die in a fight that goes on: the window waits for its end.
local waiting
local function open()
    if not waiting or InCombatLockdown() then return end
    waiting = nil
    if M:IsEnabled() and M.db.deaths.open then M:ShowDeaths() end
end

function M:ListenDeaths()
    ns.Events:OffAll(OWNER)
    waiting = nil
    if not (self:IsEnabled() and self.db.deaths.keep) then return end
    ns.Events:On("PLAYER_DEAD", OWNER, function()
        ns.After(0.5, function() -- (the recap is written a moment later)
            local ok, kept = ns.SafeCall(M.KeepDeath)
            if not (ok and kept and M.db.deaths.open) then return end
            waiting = true
            open()
        end)
    end)
    ns.Events:On("PLAYER_REGEN_ENABLED", OWNER, open)
    ns.Events:On("ENCOUNTER_START", OWNER, function(_, _, _, name) boss = plain(name) end)
    ns.Events:On("ENCOUNTER_END", OWNER, function() ns.After(2, function() boss = nil end) end)
end
