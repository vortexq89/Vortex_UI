local _, ns = ...
local L, Skin, W, Secret = ns.L, ns.Skin, ns.Widgets, ns.Secret
local M = ns:GetModule("MythicPlus")

--[[ Run summary: the window after a key. How it went (time against the limit, chests, rating won), and what everybody did:
    damage, healing, interrupts and deaths out of the game's own meter, and the item each one got. The numbers are read once,
    a moment after the end, when the game gives them out; one it still keeps to itself stays a dash. ]]
local OWNER = {}
local PAD, HEAD, ROW, LOOT_TIME = 16, 104, 34, 120
local COLS = { { "damage", 250, L.MPLUS_SUM_DAMAGE }, { "dps", 330, L.MPLUS_SUM_DPS }, { "healing", 410, L.MPLUS_SUM_HEALING },
    { "kicks", 470, L.MPLUS_SUM_KICKS }, { "deaths", 526, L.MPLUS_SUM_DEATHS } } -- (field, its right edge, its word)
local WIDTH = 620
local win, data

---------------------------------------------------------------- the numbers
local TYPES = Enum.DamageMeterType
local READ = { { TYPES.DamageDone, "damage", "dps" }, { TYPES.HealingDone, "healing" }, { TYPES.Interrupts, "kicks" },
    { TYPES.Deaths, "deaths" } }
local UNITS = { "player", "party1", "party2", "party3", "party4" }

local function plain(v) if Secret.IsSecret(v) then return nil end return v end

function M.ReadParty()
    local rows, byGUID = {}, {}
    for _, unit in ipairs(UNITS) do
        local name, guid = plain(UnitName(unit)), plain(UnitGUID(unit))
        if name and guid then
            local row = { name = name, class = plain(select(2, UnitClass(unit))), role = plain(UnitGroupRolesAssigned(unit)) }
            rows[#rows + 1], byGUID[guid] = row, row
        end
    end
    for _, r in ipairs(READ) do
        local s = C_DamageMeter.GetCombatSessionFromType(Enum.DamageMeterSessionType.Overall, r[1])
        for _, src in ipairs(s and s.combatSources or {}) do
            local row = byGUID[plain(src.sourceGUID) or ""]
            if row then
                row[r[2]] = plain(src.totalAmount)
                if r[3] then row[r[3]] = plain(src.amountPerSecond) end
            end
        end
    end
    table.sort(rows, function(a, b) return (a.damage or 0) > (b.damage or 0) end)
    return rows
end

---------------------------------------------------------------- the window
local function short(v) return v and AbbreviateNumbers(v) or "–" end
local SHOW = { damage = short, dps = short, healing = short, kicks = function(v) return v or 0 end, deaths = function(v) return v or 0 end }

local function row(parent, i)
    local r = CreateFrame("Frame", nil, parent)
    r:SetSize(WIDTH - 2 * PAD, ROW)
    r:SetPoint("TOPLEFT", PAD, -HEAD - 20 - (i - 1) * ROW)
    r.fill = W.Texture(r, "BACKGROUND")
    r.fill:SetPoint("TOPLEFT", 0, -2); r.fill:SetPoint("BOTTOMLEFT", 0, 2)
    r.name = W.Text(r, "body", "text.primary")
    r.name:SetPoint("LEFT", 10, 0)
    r.name:SetWidth(160)
    r.name:SetWordWrap(false)
    for _, c in ipairs(COLS) do
        r[c[1]] = W.Text(r, "number", "text.primary", "RIGHT")
        r[c[1]]:SetPoint("RIGHT", r, "LEFT", c[2], 0)
    end
    r.item = CreateFrame("Button", nil, r)
    r.item:SetSize(26, 26)
    r.item:SetPoint("RIGHT", -8, 0)
    r.item.Icon = r.item:CreateTexture(nil, "ARTWORK")
    r.item.Icon:SetAllPoints()
    r.item:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
    end)
    r.item:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.item:SetScript("OnClick", function(self) HandleModifiedItemClick(self.link) end)
    return r
end

local function build()
    local f = W:Popup(L.MPLUS_SUM, WIDTH, HEAD + 20 + 5 * ROW + 48, "trophy")
    f.dungeon = W.Text(f, "title", "text.primary")
    f.dungeon:SetPoint("TOPLEFT", PAD, -44)
    f.result = W.Text(f, "heading", "state.success", "RIGHT")
    f.result:SetPoint("TOPRIGHT", -PAD, -46)
    f.time = W.Text(f, "desc", "text.secondary")
    f.time:SetPoint("TOPLEFT", f.dungeon, "BOTTOMLEFT", 0, -6)
    f.rating = W.Text(f, "desc", "accent.primary", "RIGHT")
    f.rating:SetPoint("TOPRIGHT", f.result, "BOTTOMRIGHT", 0, -8)
    f.heads, f.rows = {}, {}
    for _, c in ipairs(COLS) do
        local h = W.Text(f, "small", "text.muted", "RIGHT")
        h:SetPoint("TOPRIGHT", f, "TOPLEFT", PAD + c[2], -HEAD)
        h:SetText(c[3])
        f.heads[c[1]] = h
    end
    for i = 1, 5 do f.rows[i] = row(f, i) end
    f.share = W:Button(f, L.MPLUS_SUM_SHARE, "secondary", "chat", 150)
    f.share:SetPoint("BOTTOMRIGHT", -PAD, 12)
    f.share.onClick = function() M:ShareSummary() end
    f.note = W.Text(f, "small", "text.muted")
    f.note:SetPoint("BOTTOMLEFT", PAD, 20)
    Skin:Register(f, function() if data then M.PaintSummary() end end)
    return f
end

function M.PaintSummary()
    local d, f = data, win
    f.dungeon:SetText(("%s  +%d"):format(d.name, d.level))
    f.result:SetText(d.onTime and L.MPLUS_SUM_IN_TIME:format(d.upgrades) or L.MPLUS_SUM_OVER)
    f.result:SetTextColor(ns.Theme:Color(d.onTime and "state.success" or "state.danger"))
    f.time:SetText(L.MPLUS_SUM_TIME:format(ns.Util.FormatClock(d.time), ns.Util.FormatClock(d.limit),
        (d.onTime and "−" or "+") .. ns.Util.FormatClock(math.abs(d.limit - d.time))))
    f.rating:SetText(d.after and L.MPLUS_SUM_RATING:format(d.after, d.after - (d.before or d.after)) or "")
    f.note:SetText(d.sample and L.MPLUS_SUM_SAMPLE or "")
    local top = d.party[1] and d.party[1].damage or 0
    for i, r in ipairs(f.rows) do
        local p = d.party[i]
        r:SetShown(p ~= nil)
        if p then
            r.name:SetText(ns.Util.WrapClass(p.class, p.name))
            local cr, cg, cb = ns.Util.ClassColor(p.class)
            r.fill:SetVertexColor(cr, cg, cb, 0.16)
            r.fill:SetWidth(math.max(2, (WIDTH - 2 * PAD) * (top > 0 and (p.damage or 0) / top or 0)))
            for _, c in ipairs(COLS) do r[c[1]]:SetText(SHOW[c[1]](p[c[1]])) end
            r.deaths:SetTextColor(ns.Theme:Color((p.deaths or 0) > 0 and "state.danger" or "text.secondary"))
            r.item:SetShown(p.item ~= nil)
            if p.item then
                r.item.link = p.item
                r.item.Icon:SetTexture(C_Item.GetItemIconByID(p.item))
                Skin:IconFrame(r.item, r.item.Icon, ns.Style.Border(), 0.08)
            end
        end
    end
    f.share:SetEnabledState(not d.sample and IsInGroup())
end

local function show(d)
    win = win or build()
    data = d
    M.PaintSummary()
    win:Show()
    return win
end

-- run: what the timer knew about the key (Timer.lua); info: the game's completion info
function M:ShowSummary(run, info)
    return show({ name = run.name, level = run.level, limit = run.limit, time = info.time / 1000, onTime = info.onTime,
        upgrades = info.keystoneUpgradeLevels, before = info.oldOverallDungeonScore, after = info.newOverallDungeonScore,
        party = M.ReadParty() })
end

-- One line for the group's chat, from your click.
function M:ShareSummary()
    if not data or data.sample then return end
    local best = data.party[1]
    local text = L.MPLUS_SUM_CHAT:format(data.name, data.level, ns.Util.FormatClock(data.time), ns.Util.FormatClock(data.limit))
    if best and best.damage then text = text .. " " .. L.MPLUS_SUM_CHAT_TOP:format(best.name, short(best.damage)) end
    C_ChatInfo.SendChatMessage(text, IsInGroup(Enum.PartyCategory and Enum.PartyCategory.Instance or 2) and "INSTANCE_CHAT" or "PARTY")
end

function M:SampleSummary()
    local function p(key, class, damage, healing, kicks, deaths)
        return { name = L[key], class = class, damage = damage, dps = damage / 1712, healing = healing, kicks = kicks, deaths = deaths }
    end
    return show({ sample = true, name = L.PREVIEW_KEYS_DUNGEON1, level = 14, limit = 1980, time = 1712, onTime = true, upgrades = 1,
        before = 2875, after = 2901, party = {
            p("PREVIEW_UNIT_PLAYER", "MAGE", 2.41e9, 9.1e7, 14, 0), p("PREVIEW_PARTY_DPS1", "HUNTER", 2.18e9, 6.2e7, 11, 1),
            p("PREVIEW_PARTY_DPS2", "ROGUE", 2.02e9, 7.7e7, 17, 0), p("PREVIEW_PARTY_TANK", "WARRIOR", 1.21e9, 8.4e8, 9, 0),
            p("PREVIEW_PARTY_HEALER", "PRIEST", 3.1e8, 2.96e9, 3, 1) } })
end

---------------------------------------------------------------- after the key
-- An item of the chest, as the game announces it to everybody.
local function loot(_, _, _, _, link, _, player)
    if not (win and data) or data.sample or Secret.IsSecret(player) or type(player) ~= "string" then return end
    for _, p in ipairs(data.party) do
        if p.name == Ambiguate(player, "short") then p.item = link; M.PaintSummary(); return end
    end
end

function M:KeyFinished(run, info)
    if not self.db.summary or not run then return end
    C_Timer.After(2, function()
        ns.SafeCall(M.ShowSummary, M, run, info)
        ns.Events:On("ENCOUNTER_LOOT_RECEIVED", OWNER, loot)
        C_Timer.After(LOOT_TIME, function() ns.Events:Off("ENCOUNTER_LOOT_RECEIVED", OWNER) end)
    end)
end
