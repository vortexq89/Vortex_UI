local _, ns = ...
local L, W, Skin, Theme, Opt = ns.L, ns.Widgets, ns.Skin, ns.Theme, ns.Opt

--[[ The boss browser on the Encounters page. VigWigs are the raids, LittleVigs the dungeons: every one of every expansion, from
    the game's own journal. At the left the bosses, at the right what the picked one does, with a choice for each ability (and a
    name of your own), and on WoW Forever the times Vortex has learned from your pulls. It opens at the place you stand in. ]]
local HEIGHT, LEFT, ROW = 470, 216, 48
local pick = { raid = true } -- (this session only)
Opt.BossPick = pick
local CHOICES = { "default", "emph", "sound", "count", "hide" }
local CHOICE = { default = L.ENC_CHOICE_DEFAULT, emph = L.ENC_CHOICE_EMPH, sound = L.ENC_CHOICE_SOUND, count = L.ENC_CHOICE_COUNT,
    hide = L.ENC_CHOICE_HIDE }

local function has(list, value) for _, v in ipairs(list) do if v.value == value then return true end end end

-- Fills in what is not picked yet: the place you are in, else the newest expansion and the first of everything.
function pick.Complete(m)
    local tiers = m.JournalTiers()
    if not pick.inst and not pick.asked then
        pick.asked = true
        local here = ns.Journal.InstanceHere()
        for i = #tiers, 1, -1 do
            for _, raid in ipairs({ true, false }) do
                if here and has(m.JournalInstances(tiers[i].value, raid), here) then
                    pick.tier, pick.raid, pick.inst = tiers[i].value, raid, here
                    return pick.Complete(m)
                end
            end
        end
    end
    if not has(tiers, pick.tier) then pick.tier = tiers[#tiers] and tiers[#tiers].value end
    local places = m.JournalInstances(pick.tier, pick.raid)
    if not has(places, pick.inst) then pick.inst = places[1] and places[1].value; pick.boss = nil end
    local bosses = m.JournalBosses(pick.inst)
    if not has(bosses, pick.boss) then pick.boss = bosses[1] and bosses[1].value end
    return tiers, places, bosses
end

-- "first after 0:32, then every 0:45"
function Opt.LearnedTimes(row, m)
    if not row.seen then return end
    if row.often then return L.ENC_LEARN_OFTEN end
    local function words(s) return s and (s < 60 and SECONDS_ABBR:format(math.floor(s + 0.5)) or m.FormatTime(s)) end
    local first, gap = words(row.first), words(row.gap)
    if first and gap then return L.ENC_LEARN_BOTH:format(first, gap) end
    if first then return L.ENC_LEARN_FIRST:format(first) end
    return gap and L.ENC_LEARN_EVERY:format(gap) or L.ENC_LEARN_VARIES
end

local function bossButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(28)
    b.fill = W.Texture(b, "BACKGROUND", 1)
    Skin:SetRound(b, W.Metrics.radius.control)
    Skin:RoundFill(b, b.fill)
    Skin:Border(b)
    b.label = W.Text(b, "body", "text.primary")
    b.label:SetPoint("LEFT", 10, 0); b.label:SetPoint("RIGHT", -8, 0); b.label:SetWordWrap(false)
    function b:Paint()
        W.PaintPick(self, self.fill, self.on and "on" or nil, self.hover, true)
        self.label:SetTextColor(1, 1, 1, (self.on or self.hover) and 1 or 0.7)
    end
    ns.Script(b, "OnEnter", function(self) self.hover = true; self:Paint() end)
    ns.Script(b, "OnLeave", function(self) self.hover = nil; self:Paint() end)
    return b
end

local function abilityRow(parent, m, again)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ROW - 4)
    r:EnableMouse(true)
    Skin:Register(r, function(self) Skin:Panel(self, "sunken", { border = "border.subtle", round = W.Metrics.radius.control }) end)
    r.iconBox = CreateFrame("Frame", nil, r)
    r.iconBox:SetSize(32, 32); r.iconBox:SetPoint("LEFT", 6, 0)
    r.icon = r.iconBox:CreateTexture(nil, "ARTWORK"); r.icon:SetAllPoints()
    Skin:IconZoom(r.icon, 0.08); Skin:ClipIcon(r.iconBox, r.icon)
    local list = {}
    for i, c in ipairs(CHOICES) do list[i] = { value = c, label = CHOICE[c] } end
    r.choice = W:Dropdown(r, list, nil, 172)
    r.choice:SetPoint("RIGHT", -8, 0)
    r.choice.onChange = function(_, v) m:SetAbilityChoice(r.data.spell, v); r.choice:SetValue(m:AbilityChoice(r.data.spell)) end
    r.rename = W:IconButton(r, "rename", 24, L.ENC_NAME_OWN, L.ENC_NAME_OWN_DESC)
    r.rename:SetPoint("RIGHT", r.choice, "LEFT", -6, 0)
    r.rename.onClick = function()
        W.Ask({ title = L.ENC_NAME_OWN, text = L.ENC_NAME_OWN_TEXT:format(r.data.name), ok = ACCEPT, icon = "rename",
            input = m.db.timeline.names[r.data.spell] or r.data.name, onOk = function(name)
                m:SetAbilityName(r.data.spell, name ~= r.data.name and name or nil)
                again()
            end })
    end
    r.name = W.Text(r, "body", "text.primary")
    r.name:SetPoint("TOPLEFT", r.iconBox, "TOPRIGHT", 9, 0); r.name:SetPoint("RIGHT", r.rename, "LEFT", -8, 0); r.name:SetWordWrap(false)
    r.below = W.Text(r, "small", "text.muted")
    r.below:SetPoint("BOTTOMLEFT", r.iconBox, "BOTTOMRIGHT", 9, 0); r.below:SetPoint("RIGHT", r.rename, "LEFT", -8, 0)
    r.below:SetWordWrap(false)
    ns.Script(r, "OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetSpellByID(self.data.spell)
        GameTooltip:Show()
    end)
    ns.Script(r, "OnLeave", function() GameTooltip:Hide() end)
    function r:Fill(d)
        self.data = d
        local own = m.db.timeline.names[d.spell]
        self.icon:SetTexture(C_Spell.GetSpellTexture(d.spell) or 134400) -- (the question mark)
        self.name:SetText(own and own ~= d.name and ("%s  %s"):format(own, Theme:Wrap(d.name, "text.muted")) or d.name)
        local times = Opt.LearnedTimes(d, m)
        self.below:SetText(times and Theme:Wrap(times, "accent.text") .. (d.words and "   " .. d.words or "") or d.words or L.ENC_NO_MARKS)
        self.choice:SetValue(m:AbilityChoice(d.spell))
    end
    return r
end

function Opt.BossBrowser(row, m)
    local f = CreateFrame("Frame", nil, row)
    f:SetSize(860, HEIGHT)
    f.kind = W:Segmented(f, { { value = true, label = L.ENC_VIGWIGS }, { value = false, label = L.ENC_LITTLEVIGS } }, false, 176)
    f.kind:SetPoint("TOPLEFT", 0, 0)
    f.tier = W:Dropdown(f, function() return f.tiers or {} end, nil, 190)
    f.tier:SetPoint("LEFT", f.kind, "RIGHT", 12, 0)
    f.place = W:Dropdown(f, function() return f.places or {} end, nil, 250)
    f.place:SetPoint("LEFT", f.tier, "RIGHT", 8, 0)
    f.bosses, f.rows = {}, {}
    f.left = W:Scroll(f)
    f.left:SetPoint("TOPLEFT", 0, -42); f.left:SetSize(LEFT, HEIGHT - 42)
    f.right = W:Scroll(f)
    f.right:SetPoint("TOPLEFT", LEFT + 24, -72); f.right:SetPoint("BOTTOMRIGHT", -12, 0)
    f.title = W.Text(f, "heading", "text.primary")
    f.title:SetPoint("TOPLEFT", LEFT + 24, -48)
    f.note = W.Text(f, "small", "text.muted", "RIGHT")
    f.note:SetPoint("TOPRIGHT", -44, -50)
    f.forget = W:IconButton(f, "delete", 24, L.ENC_LEARN_FORGET, L.ENC_LEARN_FORGET_DESC)
    f.forget:SetPoint("TOPRIGHT", -12, -44)
    f.none = W.Text(f.right, "desc", "text.muted")
    f.none:SetPoint("TOPLEFT", 4, -8)

    -- (the row gets its width only when the page is laid out)
    function f.fit() f.right.child:SetWidth(math.max(200, (f.right:GetWidth() or 0) - 4)) end
    ns.Script(f.right, "OnSizeChanged", f.fit)
    local function fill() f:SetValue() end
    f.kind.onChange = function(_, v) pick.raid, pick.inst, pick.boss = v and true or false, nil, nil; fill() end
    f.tier.onChange = function(_, v) pick.tier, pick.inst, pick.boss = v, nil, nil; fill() end
    f.place.onChange = function(_, v) pick.inst, pick.boss = v, nil; fill() end
    f.forget.onClick = function() if f.fight then m.Learn.Forget(f.fight); fill() end end

    local function drawBosses(bosses)
        for i, b in ipairs(bosses) do
            local w = f.bosses[i] or bossButton(f.left.child)
            f.bosses[i] = w
            w:ClearAllPoints()
            w:SetPoint("TOPLEFT", 0, -(i - 1) * 32); w:SetWidth(LEFT - 12)
            w.label:SetText(b.label)
            w.on = b.value == pick.boss
            w:Paint(); w:Show()
            ns.Script(w, "OnClick", function() pick.boss = b.value; f.right:SetVerticalScroll(0); fill() end)
        end
        for i = #bosses + 1, #f.bosses do f.bosses[i]:Hide() end
        f.left.child:SetSize(LEFT - 12, math.max(1, #bosses * 32))
        f.left:UpdateBar()
    end
    local function drawSheet(bosses)
        local name = ""
        for _, b in ipairs(bosses) do if b.value == pick.boss then name = b.label end end
        f.title:SetText(name)
        local sheet, fight, pulls = {}, nil, 0
        if pick.boss then sheet, fight, pulls = m.BossSheet(pick.boss) end
        f.fight = fight
        f.forget:SetShown(fight ~= nil)
        local learns = not m:HasFeature("timeline")
        f.note:SetText(learns and pick.boss and (pulls > 0 and L.ENC_LEARN_PULLS:format(pulls) or L.ENC_LEARN_NONE) or "")
        for i, d in ipairs(sheet) do
            local r = f.rows[i] or abilityRow(f.right.child, m, fill)
            f.rows[i] = r
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW); r:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW)
            r:Fill(d); r:Show()
        end
        for i = #sheet + 1, #f.rows do f.rows[i]:Hide() end
        f.right.child:SetHeight(math.max(1, #sheet * ROW))
        f.fit()
        f.right:UpdateBar()
        f.none:SetShown(#sheet == 0)
        f.none:SetText(pick.boss and L.ENC_NO_ABILITIES or L.ENC_NO_JOURNAL)
    end
    function f:SetValue()
        self:SetWidth(math.max(600, (row:GetWidth() or 0) - 32))
        local tiers, places, bosses = pick.Complete(m)
        self.kind:SetValue(pick.raid)
        self.tiers, self.places = tiers, places
        self.tier:SetValue(pick.tier); self.place:SetValue(pick.inst)
        drawBosses(bosses)
        drawSheet(bosses)
    end
    f:SetValue()
    return f
end
