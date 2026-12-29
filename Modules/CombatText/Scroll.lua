local _, ns = ...
local Skin, Theme, Media = ns.Skin, ns.Theme, ns.Media
local Secret = ns.Secret
local M = ns:GetModule("CombatText")

--[[ Vortex scrolling combat text: our own scroll areas for what the 12.x game still tells addons.
    Sources:
    * COMBAT_TEXT_UPDATE (the event Blizzard's own combat text uses; values from C_CombatText.GetCurrentEventInfo,
      documented SecretReturns): damage, heals, avoidance, auras, reactive spells, honour and reputation;
    * UNIT_COMBAT "target": damage and heals your target takes. The game does not say from whom; which of them are yours is
      worked out from your casts and swings (Mine.lua), with the spell that made them.
    Every event type has its own switch, colour, size, area and sound; each area has its own animation
    (straight, parabola, angled, static), direction, width, alignment, duration and text size. Crits can grow,
    flash and go to their own area, with their own sound. Repeats within the merge window collapse to one line
    with a hit count; the throttle caps lines per second per area (the rest is dropped, never queued).
    Secret-safety: amounts only ever reach FontString:SetFormattedText (a sink); they are never compared, added
    or tested. The message type and UNIT_COMBAT's action/flag strings are checked with Secret.IsSecret first and
    a secret one is skipped. Merging counts hits instead of summing amounts, so it works on secret amounts too.
    Movement runs on each line's own AnimationGroup (translation, bend, pop, fade: C side, no OnUpdate);
    six styles after MSBT: straight, parabola, angled, horizontal, pow and static. ]]
local AREAS = { "incoming", "heals", "target", "outheal", "power", "notify", "crits" }
-- power types the game reports through ENERGIZE / PERIODIC_ENERGIZE (arg3 is the power token)
local POWERS = ns:PowerList({ "MANA", "RAGE", "FOCUS", "ENERGY", "RUNIC_POWER", "INSANITY", "FURY", "PAIN", "MAELSTROM",
    "LUNAR_POWER", "COMBO_POINTS", "HOLY_POWER", "SOUL_SHARDS", "CHI", "ARCANE_CHARGES", "ESSENCE" })

-- event key -> { message types }, a fixed word (avoidance) or which GetCurrentEventInfo value is the amount, prefix
local EVENTS = {
    { key = "damage", types = { "DAMAGE", "DAMAGE_CRIT" }, prefix = "-" },
    { key = "spell", types = { "SPELL_DAMAGE", "SPELL_DAMAGE_CRIT" }, prefix = "-" },
    { key = "shield", types = { "DAMAGE_SHIELD" }, prefix = "-" },
    { key = "heal", types = { "HEAL", "HEAL_CRIT" }, value = 2, prefix = "+" },
    { key = "hot", types = { "PERIODIC_HEAL", "PERIODIC_HEAL_CRIT" }, value = 2, prefix = "+" },
    { key = "avoid", words = true },
    { key = "buff", types = { "SPELL_AURA_START" }, prefix = "+" },
    { key = "debuff", types = { "SPELL_AURA_START_HARMFUL" }, prefix = "+" },
    { key = "fade", types = { "SPELL_AURA_END", "SPELL_AURA_END_HARMFUL" }, prefix = "-" },
    { key = "reactive", types = { "SPELL_ACTIVE" }, prefix = "" },
    { key = "honor", types = { "HONOR_GAINED" }, prefix = "+" },
    { key = "rep", types = { "FACTION" }, value = 2, prefix = "+" },
    { key = "money", prefix = "+" }, -- PLAYER_MONEY rise (onMoney); off by default, Quality > Loot feed shows money too
    { key = "xp", prefix = "+" },    -- PLAYER_XP_UPDATE rise (onXP)
    { key = "hit", unit = "WOUND", prefix = "", castIcon = true },
    { key = "swing", prefix = "" },   -- (these four: Mine.lua says which of a target's hits they are)
    { key = "tick", prefix = "" },
    { key = "pet", prefix = "" },
    { key = "missed", words = true },
    { key = "kick", prefix = "" },    -- a cast you or your pet interrupted
    { key = "theal", unit = "HEAL", prefix = "+", castIcon = true },
}
for _, token in ipairs(POWERS) do
    EVENTS[#EVENTS + 1] = { key = "p_" .. token:lower(), power = token, prefix = "+", castIcon = true }
end
local BY_POWER = {}
for _, e in ipairs(EVENTS) do if e.power then BY_POWER[e.power] = e end end
-- spell-name events whose name can give an icon
local NAME_ICON = { buff = true, debuff = true, fade = true, reactive = true, cast = true }
local WORDS = {
    MISS = "COMBAT_TEXT_MISS", SPELL_MISS = "COMBAT_TEXT_MISS", DODGE = "COMBAT_TEXT_DODGE", SPELL_DODGE = "COMBAT_TEXT_DODGE",
    PARRY = "COMBAT_TEXT_PARRY", SPELL_PARRY = "COMBAT_TEXT_PARRY", BLOCK = "COMBAT_TEXT_BLOCK",
    SPELL_BLOCK = "COMBAT_TEXT_BLOCK", ABSORB = "COMBAT_TEXT_ABSORB", SPELL_ABSORB = "COMBAT_TEXT_ABSORB",
    RESIST = "COMBAT_TEXT_RESIST", SPELL_RESIST = "COMBAT_TEXT_RESIST", IMMUNE = "COMBAT_TEXT_IMMUNE",
    SPELL_IMMUNE = "COMBAT_TEXT_IMMUNE", EVADE = "COMBAT_TEXT_EVADE", SPELL_EVADE = "COMBAT_TEXT_EVADE",
}
local BY_TYPE, BY_UNIT, CRIT_TYPES = {}, {}, {}
for _, e in ipairs(EVENTS) do
    for _, t in ipairs(e.types or {}) do BY_TYPE[t] = e; if t:find("_CRIT$") then CRIT_TYPES[t] = true end end
    if e.unit then BY_UNIT[e.unit] = e end
end
M.EVENTS, M.AREAS, M.WORDS, M.POWERS = EVENTS, AREAS, WORDS, POWERS

-- Every area key: the seven fixed ones, then the user's own (db.scroll.custom, in the order they were added).
function M.AreaKeys()
    local out = {}
    for i, k in ipairs(AREAS) do out[i] = k end
    local custom = M.db and M.db.scroll.custom
    if type(custom) == "table" then
        for _, k in ipairs(custom) do if M.db.scroll.areas[k] then out[#out + 1] = k end end
    end
    return out
end
function M.IsCustomArea(key) return type(key) == "string" and key:find("^custom%d+$") ~= nil end
function M.AreaName(key)
    if not M.IsCustomArea(key) then return ns.L["FCT_AREA_" .. key:upper()] end
    local name = M.db.scroll.areas[key].name
    return name ~= "" and name or key
end

local frames = {}
local function areaDB(key) return M.db.scroll.areas[key] end

---------------------------------------------------------------- animation paths
-- t runs 0..1 over the line's life; side is -1 or 1 (alternating lines); slot is the line's place for static.
-- Returns the offset from the area's anchor edge. Pure maths, shared with the options preview.
function M.Path(anim, t, height, width, side, slot, lineH)
    local span = math.max(20, height - (lineH or 20))
    if anim == "static" then
        return 0, math.min(span, (slot or 0) * (lineH or 20))
    elseif anim == "parabola" then
        -- rises at a steady pace and bends outward: x grows with the square of the climb
        return side * width * 0.35 * t * t, span * t
    elseif anim == "angled" then
        return side * width * 0.3 * t, span * t
    elseif anim == "horizontal" then
        -- MSBT "horizontal": slides sideways from its row
        return side * width * 0.8 * t, math.min(span, (slot or 0) * (lineH or 20))
    elseif anim == "pow" then
        -- MSBT "pow": pops in at its row and holds still
        return 0, math.min(span, (slot or 0) * (lineH or 20))
    end
    return side * 14, span * t
end

local function placeArea(key)
    local f, a = frames[key], areaDB(key)
    local pt = a.point or "CENTER"
    f:ClearAllPoints()
    f:SetPoint(pt, UIParent, pt, a.x, a.y)
    f:SetSize(a.width, a.height)
end

-- One pooled line: a holder frame carrying the text and icon, moved by its own AnimationGroup (translation, bend,
-- pop and fade run on the C side, so a flying line costs no Lua per frame).
local release
local function newLine(f)
    local h = CreateFrame("Frame", nil, f)
    h:SetSize(1, 1)
    local fs = h:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetWordWrap(false)
    fs.holder = h
    fs.icon = h:CreateTexture(nil, "OVERLAY")
    fs.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    fs.icon:Hide()
    local g = h:CreateAnimationGroup()
    h.anim = g
    h.move = g:CreateAnimation("Translation")
    h.bend = g:CreateAnimation("Translation")
    h.pop = g:CreateAnimation("Scale")
    h.fade = g:CreateAnimation("Alpha")
    h.fade:SetFromAlpha(1); h.fade:SetToAlpha(0)
    ns.Script(g, "OnFinished", function() release(f, fs) end)
    return fs
end

-- The icon beside a line: left or right of the text, sized by the area; hidden without a texture or when off.
-- A table tex is { glyph = name, color = {r,g,b} }: a Vortex glyph tinted like the line (step 3: every line has one).
local function placeIcon(fs, a, tex)
    local ic = fs.icon
    if not (tex and a.iconSide ~= "OFF") then ic:Hide(); return end
    local size = a.iconSize or 20
    if type(tex) == "table" and type(tex.glyph) == "string" then
        ic:SetSize(size, size)
        ns.Icons:Apply(ic, tex.glyph, size)
        local c = tex.color or {}
        ic:SetVertexColor(c.r or c[1] or 1, c.g or c[2] or 1, c.b or c[3] or 1, 1)
    else
        ns.Icons:Release(ic)
        ic:SetTexture(tex)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    ic:SetSize(size, size)
    ic:ClearAllPoints()
    if a.iconSide == "RIGHT" then ic:SetPoint("LEFT", fs, "RIGHT", 4, 0) else ic:SetPoint("RIGHT", fs, "LEFT", -4, 0) end
    ic:Show()
end
M.PlaceIcon = placeIcon

-- Whose face a line is set in: the event's own; else, for a crit, the crit face; else the area's own; else nil (the normal font).
local function own(v) return type(v) == "string" and v ~= "" and v or nil end
function M:FaceOf(crit, areaKey, face)
    local db = self.db.scroll
    local a = areaKey and db.areas[areaKey]
    return own(face) or (crit and own(db.critFont)) or (a and own(a.font)) or nil
end

-- How a number is written: as the game gives it, or by ns.Numbers (the game's own C code, which takes secret numbers). Anything
-- that is not a number (an aura's name, a sample's text) passes through.
function M.Amount(v)
    local db = M.db.scroll
    if db.numbers == "plain" or type(v) ~= "number" then return v end
    return ns.Numbers.Text(v, db.numbers, db.decimals, true) -- (a hit keeps its decimals at every size: 12.8K)
end

-- Paint one line: the normal font, or the face FaceOf names, with the crit outline on crits; scaled by the area, the event and
-- the crit style. The opacity is the text's own (the flight fades its holder), so a faint line still fades out evenly.
-- How an area shows its crits: its own way, or the one for all.
function M:CritStyle(areaKey)
    local a = areaKey and self.db.scroll.areas[areaKey]
    return own(a and a.crit) or self.db.scroll.crit
end
function M:StyleLine(fs, crit, areaKey, scale, face)
    local db = self.db.scroll
    local spec = db.font
    Skin:TextSpec(fs, spec, "combat")
    face = self:FaceOf(crit, areaKey, face)
    local outline = crit and Skin.OUTLINES[db.critOutline] or nil -- ("SAME" is no entry: the normal outline stays)
    fs:SetAlpha(crit and db.critAlpha or db.alpha or 1)
    local a = areaKey and db.areas[areaKey]
    local mult = (a and a.scale or 1) * (scale or 1)
    local style = crit and self:CritStyle(areaKey)
    if style == "grow" or style == "sticky" then mult = mult * (db.critScale or 1.5) end
    if face or outline or mult ~= 1 then
        -- (from what the spec asks for, not from what the text wears: a face the game is still reading is not on it yet)
        local path, size, flags = Skin.SpecFace(spec, "combat")
        if mult ~= 1 then size = math.max(6, math.floor(spec.size * mult + 0.5)) end
        Skin.SetFont(fs, face and Media:Font(face) or path, size, outline or flags)
    end
    if a then fs:SetJustifyH(a.align or "CENTER") end
end

-- Back to the pool: called when a line's animation ends or its area is cleared.
release = function(f, fs)
    for i = #f.active, 1, -1 do if f.active[i].fs == fs then table.remove(f.active, i) end end
    fs.holder.anim:Stop()
    fs.holder:Hide(); fs:Hide(); fs.icon:Hide()
    f.free[#f.free + 1] = fs
    if #f.active == 0 then f:Hide() end
end

local function setScale(anim, from, to)
    if anim.SetScaleFrom then anim:SetScaleFrom(from, from); anim:SetScaleTo(to, to)
    else anim:SetScale(to / from, to / from) end
end

-- Start point, travel and sideways bend for one style.
local function flight(a, line, style, sx, span)
    local row = math.min(span, line.slot * line.h)
    if style == "static" or style == "pow" then return 0, row, 0, 0, 0
    elseif style == "sticky" then return 0, a.height / 2 - line.h / 2 + (line.slot % 3) * line.h, 0, 0, 0
    elseif style == "parabola" then return 0, 0, 0, span, sx * a.width * 0.35
    elseif style == "angled" then return 0, 0, sx * a.width * 0.3, span, 0
    elseif style == "horizontal" then return 0, row, sx * a.width * 0.8, 0, 0 end
    return sx * 14, 0, 0, span, 0
end

-- A line starts at the area's edge. Every line that has not yet risen a line's height above the one below it is moved
-- on by what is missing, so no two lie on each other however fast they come (in the game, 29 Dec 2026: three notices
-- within a second stood in one heap). Only when a line starts: nothing runs while they fly.
local sweep = {}
local function byRise(x, y) return x.rise < y.rise end
local function makeRoom(f, new, now)
    local n = 0
    for _, l in ipairs(f.active) do
        if l ~= new and (l.travel or 0) > 0 then
            n = n + 1
            sweep[n] = l
            l.rise = l.push + l.travel * math.min(1, (now - l.t0) / l.dur)
        end
    end
    for i = #sweep, n + 1, -1 do sweep[i] = nil end
    table.sort(sweep, byRise)
    local need = new.h
    for i = 1, n do
        local l = sweep[i]
        if l.rise < need then
            l.push = l.push + need - l.rise
            l.rise = need
            l.fs.holder:SetPoint(l.edge, f, l.edge, l.ax, l.ay + (l.down and -l.push or l.push))
        end
        need = l.rise + l.h
    end
end

-- Which way the lines of an area bend: to a side of their own, in turn, or away from the edge the text stands at (the settings'
-- sample asks it too).
local TO = { LEFT = -1, RIGHT = 1 }
function M.BendsTo(a, turn)
    if a.side == "TURN" then return turn end
    return TO[a.side] or a.align == "LEFT" and 1 or a.align == "RIGHT" and -1 or turn
end

-- Start (or restart, for a merged line) the line's flight for its area's style.
local function fly(f, line)
    local a = areaDB(f.key)
    local fs, h = line.fs, line.fs.holder
    local dur = math.max(0.5, a.duration or 2.4)
    local span = math.max(20, a.height - line.h)
    local down = a.dir == "DOWN"
    local sx = M.BendsTo(a, line.side)
    local style = line.sticky and "sticky" or a.anim
    local x0, y0, dx, dy, bend = flight(a, line, style, sx, span)
    if down then y0, dy = -y0, -dy end
    local side = (a.align == "LEFT" and "LEFT") or (a.align == "RIGHT" and "RIGHT") or ""
    local inset = (side == "LEFT" and (a.iconSize or 20) + 6) or (side == "RIGHT" and -((a.iconSize or 20) + 6)) or 0
    local edge = (down and "TOP" or "BOTTOM") .. side
    h:ClearAllPoints(); h:SetPoint(edge, f, edge, x0 + inset, y0)
    fs:ClearAllPoints(); fs:SetPoint(edge, h, edge, 0, 0)
    line.edge, line.ax, line.ay, line.down = edge, x0 + inset, y0, down
    line.travel, line.dur, line.t0, line.push = math.abs(dy), dur, GetTime(), 0
    if line.travel > 0 then makeRoom(f, line, line.t0) end
    local g = h.anim
    g:Stop()
    h.move:SetOffset(dx, dy); h.move:SetDuration(dur); h.move:SetSmoothing("NONE")
    h.bend:SetOffset(bend, 0); h.bend:SetDuration(dur); h.bend:SetSmoothing("IN")
    local pops = style == "pow" or style == "sticky"
    setScale(h.pop, pops and 1.7 or 1, 1); h.pop:SetDuration(pops and 0.18 or 0.01)
    h.fade:SetStartDelay(dur * 0.66); h.fade:SetDuration(dur * 0.34)
    h:SetAlpha(1); h:Show(); fs:Show()
    g:Play()
end

local function area(key)
    local f = frames[key]
    if f then return f end
    f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("HIGH")
    f.key, f.active, f.free, f.stamps = key, {}, {}, {}
    frames[key] = f
    placeArea(key)
    return f
end

local function colorOf(c)
    if type(c) == "string" then return Theme:Color(c) end
    if c.r then return c.r, c.g, c.b end
    return c[1], c[2], c[3]
end

-- Throttle: at most n lines a second in one area. Returns false when this line should be dropped.
local function allow(f, n, now)
    if not n or n <= 0 then return true end
    local s, keep = f.stamps, 0
    for i = 1, #s do if now - s[i] < 1 then keep = keep + 1; s[keep] = s[i] end end
    for i = #s, keep + 1, -1 do s[i] = nil end
    if keep >= n then return false end
    s[keep + 1] = now
    return true
end

-- Where a line goes: crits may have their own area; nil when that area or scrolling is off.
local function route(db, key, crit)
    local ca = db.critArea
    if crit and ca and ca ~= "same" and db.areas[ca] and db.areas[ca].show then key = ca end
    local a = areaDB(key)
    if not (db.enabled and a and a.show) then return end
    if db.onlyCombat and not InCombatLockdown() and not M.testing then return end
    return key, a
end

-- Bump a line of the same kind inside the merge window; true when merged.
local function merge(db, f, mergeKey, now, prefix, amount)
    if not (db.merge and mergeKey) then return false end
    for _, line in ipairs(f.active) do
        if line.key == mergeKey and now - line.born < (db.mergeWindow or 0.35) then
            line.n, line.born = line.n + 1, now
            line.fs:SetFormattedText("%s%s%s ×%d", prefix, M.Amount(amount), line.suffix or "", line.n)
            fly(f, line)
            return true
        end
    end
    return false
end

local function freeSlot(f)
    local used, slot = {}, 0
    for _, l in ipairs(f.active) do used[l.slot] = true end
    while used[slot] do slot = slot + 1 end
    return slot
end

-- Add (or merge into) a line. amount may be secret: it only goes to SetFormattedText.
local function add(key, color, prefix, amount, crit, mergeKey, scale, sound, icon, suffix, alwaysSticky, face)
    local db = M.db.scroll
    local a
    key, a = route(db, key, crit)
    if not key then return end
    local f = area(key)
    local now = GetTime()
    if merge(db, f, mergeKey, now, prefix, amount) or not allow(f, db.throttle, now) then return end
    local fs = table.remove(f.free) or newLine(f)
    M:StyleLine(fs, crit, key, scale, face)
    local r, g, b = colorOf(a.useColor and a.color or color)
    local style = crit and M:CritStyle(key)
    if style == "flash" then r, g, b = Theme:Color("accent.primary") end
    fs:SetTextColor(r, g, b)
    if amount == nil then fs:SetText(prefix) else fs:SetFormattedText("%s%s%s", prefix, M.Amount(amount), suffix or "") end
    fs:Show()
    placeIcon(fs, a, icon)
    fs.icon:SetAlpha(fs:GetAlpha())
    local snd = crit and db.critSound ~= "" and db.critSound or sound
    if snd and snd ~= "" and not M.testing then Media:PlaySound(snd) end
    local sticky = alwaysSticky or style == "sticky"
    local slot = (a.anim == "static" or a.anim == "pow" or a.anim == "horizontal" or sticky) and freeSlot(f) or 0
    f.flip = not f.flip
    local _, h = fs:GetFont()
    local line = { fs = fs, side = f.flip and -1 or 1, slot = slot, h = (h or 18) + 4,
        key = mergeKey, n = 1, born = now, suffix = suffix, sticky = sticky }
    f.active[#f.active + 1] = line
    f:Show()
    fly(f, line)
end
M.AddLine = add
-- A word from another part of Vortex (a cooldown that is back, an alert) in the area for notices. false: scrolling text is off.
function M.Notice(text, color, icon)
    local a = M.db.scroll.areas.notify
    if not (M.db.scroll.enabled and a and a.show) then return false end
    add("notify", color, text, nil, false, nil, 1, nil, icon)
    return true
end

-- Your last cast's icon, for outgoing and power lines: UNIT_SPELLCAST_SUCCEEDED "player", only a spell ID that is not
-- secret, kept for CAST_WINDOW seconds. 12.x gives these lines no spell of their own, so it is labelled "your last
-- cast" on the page and can be switched off.
local CAST_WINDOW = 1.2
local lastIcon, lastAt, lastName = nil, 0, nil
local function onCast(_, _, unit, _, spellID)
    if unit ~= "player" or spellID == nil or Secret.IsSecret(spellID) then return end
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
    lastName = (type(name) == "string" and not Secret.IsSecret(name)) and name or nil
    if tex and not Secret.IsSecret(tex) then lastIcon = tex end
    lastAt = GetTime()
    if lastName and M.RunCastTriggers then M.RunCastTriggers(lastName) end
end
M.OnCast = onCast
-- " (Spell)" for outgoing lines when scroll.castNames is on and you cast within the window (MSBT's attribution,
-- worked out from your own casts as 12.x has no combat log)
function M.CastSuffix(e)
    if not (e.castIcon and M.db.scroll.castNames and lastName and GetTime() - lastAt < CAST_WINDOW) then return nil end
    return " (" .. lastName .. ")"
end

-- The glyph a line falls back to when the game gives it no spell icon.
local GLYPH = { damage = "warning", spell = "warning", shield = "lock", heal = "heart", hot = "heart", avoid = "check",
    buff = "auras", debuff = "auras", fade = "hide", reactive = "bell", honor = "pvp", rep = "guild", money = "gold", xp = "success",
    hit = "combattext", theal = "heart", swing = "pvp", tick = "clock", pet = "groupframes", missed = "close",
    kick = "interrupt" }
M.GLYPH = GLYPH

local function glyphFor(e, color)
    if not M.db.scroll.glyphIcons then return nil end
    return { glyph = GLYPH[e.key] or (e.power and "speed") or "combattext", color = color }
end

local function iconFor(e, name, color)
    local db = M.db.scroll
    if NAME_ICON[e.key] and type(name) == "string" and not Secret.IsSecret(name) and C_Spell and C_Spell.GetSpellTexture then
        local tex = C_Spell.GetSpellTexture(name)
        if tex and not Secret.IsSecret(tex) then return tex end
    end
    if e.castIcon and db.castIcons and lastIcon and GetTime() - lastAt < CAST_WINDOW then return lastIcon end
    return glyphFor(e, color)
end
M.IconFor = iconFor

-- Substitutions (MSBT style): "from = to; from2 = to2" renames spell and aura names and fixed words before they are
-- drawn. Only plain, non-secret strings are touched; amounts are never compared or changed.
local subsSrc, subs = nil, {}
local function parseSubs(src)
    local out = {}
    for pair in tostring(src or ""):gmatch("[^;\n]+") do
        local from, to = pair:match("^%s*(.-)%s*=%s*(.-)%s*$")
        if from and from ~= "" then out[from] = to end
    end
    return out
end
M.ParseSubs = parseSubs
local function substitute(text)
    if type(text) ~= "string" or Secret.IsSecret(text) then return text end
    local src = M.db.scroll.subs
    if src ~= subsSrc then subsSrc, subs = src, parseSubs(src) end
    local to = subs[text]
    if to == nil then return text end
    return to
end
M.Substitute = substitute

-- User triggers (step 4b, MSBT style, set up on the Triggers tab): when an aura you gain or lose, or a reactive
-- spell, matches a name, show your own message (%s = the name) in an area with a colour and sound. Only plain,
-- non-secret names are matched; nothing is read from the combat log.
local TRIGGER_WHEN = { buff = true, debuff = true, fade = true, reactive = true, cast = true }
M.TRIGGER_WHEN = TRIGGER_WHEN
function M.MatchTriggers(when, name)
    local out = {}
    if not TRIGGER_WHEN[when] or type(name) ~= "string" or Secret.IsSecret(name) then return out end
    local low = name:lower()
    for _, t in ipairs(M.db.scroll.triggers or {}) do
        if t.on and t.when == when and type(t.spell) == "string" and t.spell ~= "" and t.spell:lower() == low then
            out[#out + 1] = t
        end
    end
    return out
end
function M.TriggerText(t, name)
    local msg = (type(t.text) == "string" and t.text ~= "") and t.text or "%s"
    return (msg:gsub("%%s", function() return name end))
end
local function runTriggers(e, name)
    for _, t in ipairs(M.MatchTriggers(e.key, name)) do
        local c = t.color or M.TRIGGER_TEMPLATE.color
        add(t.area or "notify", c, "", M.TriggerText(t, name), false, nil, 1.2, t.sound, iconFor(e, name, c))
    end
end
-- "When: your casts" triggers (MSBT's spell cast condition): a spell you cast, by name (onCast)
local CAST_EVENT = { key = "cast" }
function M.RunCastTriggers(name) runTriggers(CAST_EVENT, name) end
function M.HasCastTrigger()
    for _, t in ipairs(M.db.scroll.triggers or {}) do if t.on and t.when == "cast" then return true end end
    return false
end

-- An event's own message (MSBT's per-event format): %a stands for the number (or the aura / spell name the event
-- carries), %s for the event's word on lines without one ("Dodge"). Only the plain template is split; the amount
-- itself still goes, untouched, to SetFormattedText. Returns prefix, suffix (nil suffix keeps the default).
function M.Template(msg, word, hasAmount)
    if type(msg) ~= "string" or msg == "" then return nil end
    if not hasAmount then return (msg:gsub("%%s", function() return word or "" end)), nil end
    local a, b = msg:find("%a", 1, true)
    if not a then return msg, nil end
    return msg:sub(1, a - 1), msg:sub(b + 1)
end

-- cast: the spell that made a hit (Mine.lua), or { icon }; tint: the colour of its school.
local function fire(e, amount, crit, mergeKey, word, name, suffix, cast, tint)
    if TRIGGER_WHEN[e.key] and name ~= nil then runTriggers(e, name) end
    local s = M.db.scroll.events[e.key]
    if not (s and s.show) then return end
    amount, word = substitute(amount), substitute(word)
    if amount == "" or word == "" then return end -- ("Name =" with nothing after it: that one is not shown)
    local prefix = word or e.prefix
    local tp, ts = M.Template(s.msg, prefix, amount ~= nil)
    if tp then
        prefix = tp
        if ts ~= nil then suffix = ts end
    end
    local icon = s.icon ~= false and (M.db.scroll.castIcons and cast and cast.icon or iconFor(e, name, s.color)) or nil
    local spell = amount ~= nil and (cast and cast.name and M.db.scroll.castNames and " (" .. substitute(cast.name) .. ")"
        or M.CastSuffix(e))
    if spell then suffix = (suffix or "") .. spell end
    add(s.area, tint or s.color, prefix, amount, crit, mergeKey, s.scale, s.sound, icon, suffix, s.sticky == true, s.font)
end
M.Fire = fire

local function onCombatText(_, _, messageType)
    if Secret.IsSecret(messageType) or type(messageType) ~= "string" then return end
    local word = WORDS[messageType]
    if word then return fire(EVENTS[6], nil, false, messageType, _G[word] or messageType) end
    if messageType == "ENERGIZE" or messageType == "PERIODIC_ENERGIZE" then
        local amount, token = C_CombatText.GetCurrentEventInfo()
        if amount == nil or Secret.IsSecret(token) or type(token) ~= "string" then return end
        local e = BY_POWER[token]
        if not e then return end
        local label = _G[token]
        return fire(e, amount, false, token, nil, nil, type(label) == "string" and (" " .. label) or nil)
    end
    local e = BY_TYPE[messageType]
    if not e then return end
    local data, arg3 = C_CombatText.GetCurrentEventInfo()
    local amount = e.value == 2 and arg3 or data
    if amount == nil then return end
    fire(e, amount, CRIT_TYPES[messageType] or false, messageType, nil, data)
end

-- The schools' colours, by the bit of the game's mask (Enum.Damageclass): holy, fire, nature, frost, shadow, arcane.
local SCHOOL = { [2] = { 1, 0.9, 0.5 }, [4] = { 1, 0.5, 0.16 }, [8] = { 0.4, 1, 0.35 }, [16] = { 0.5, 0.85, 1 }, [32] = { 0.72, 0.5, 1 },
    [64] = { 1, 0.55, 1 } }
M.SCHOOL = SCHOOL
-- What is said after a hit that was more or less than a plain one.
local PART = { CRUSHING = ns.L.FCT_PART_CRUSHING, GLANCING = ns.L.FCT_PART_GLANCING, BLOCK_REDUCED = ns.L.FCT_PART_BLOCKED,
    ABSORB = ns.L.FCT_PART_ABSORBED, RESIST = ns.L.FCT_PART_RESISTED }
local MISSED = { MISS = "COMBAT_TEXT_MISS", DODGE = "COMBAT_TEXT_DODGE", PARRY = "COMBAT_TEXT_PARRY", BLOCK = "COMBAT_TEXT_BLOCK",
    RESIST = "COMBAT_TEXT_RESIST", IMMUNE = "COMBAT_TEXT_IMMUNE", EVADE = "COMBAT_TEXT_EVADE", ABSORB = "COMBAT_TEXT_ABSORB",
    DEFLECT = "COMBAT_TEXT_DEFLECT", REFLECT = "COMBAT_TEXT_REFLECT" }
local OF_KIND = { swing = "swing", tick = "tick", spell = "hit" }

local BY_KEY = {}
for _, e in ipairs(EVENTS) do BY_KEY[e.key] = e end

local function onUnitCombat(_, _, unit, action, flags, amount, school)
    if unit ~= "target" or Secret.IsSecret(action) or type(action) ~= "string" then return end
    local db = M.db.scroll
    if Secret.IsSecret(flags) then flags = "" end
    if action == "HEAL" then
        if amount ~= nil then fire(BY_UNIT.HEAL, amount, flags == "CRITICAL", action) end
        return
    end
    if action ~= "WOUND" and not MISSED[action] then return end
    local kind, cast = M.Mine.Match(school, GetTime())
    if not kind and db.whose == "mine" then return end
    if action ~= "WOUND" then
        local word = _G[MISSED[action]]
        return fire(BY_KEY.missed, nil, false, "missed" .. action, type(word) == "string" and word or action, nil, nil, cast)
    end
    if amount == nil then return end
    local e = cast and cast.pet and BY_KEY.pet or BY_KEY[OF_KIND[kind] or "hit"]
    local color = db.schools and not Secret.IsSecret(school) and SCHOOL[school] or nil
    local part = db.partial and PART[flags]
    fire(e, amount, flags == "CRITICAL" or flags == "CRUSHING", e.key .. (cast and cast.id or ""), nil, nil,
        part and " (" .. part .. ")" or nil, cast, color)
end
M.OnUnitCombat = onUnitCombat

-- A cast of an enemy that you or your pet cut short (the game names who did it).
local function onKick(_, _, unit, _, spellID, by)
    if type(unit) ~= "string" or by == nil or Secret.IsSecret(by) or Secret.IsSecret(spellID) then return end
    if by ~= UnitGUID("player") and by ~= UnitGUID("pet") then return end
    if unit ~= "target" and unit ~= "focus" and not unit:find("^nameplate") and not unit:find("^boss") then return end
    local now = GetTime()
    if M.lastKick and now - M.lastKick < 0.2 then return end -- (once, however many units show that enemy)
    M.lastKick = now
    local name = C_Spell.GetSpellName(spellID)
    if type(name) ~= "string" or Secret.IsSecret(name) then return end
    fire(BY_KEY.kick, nil, false, nil, ns.L.FCT_KICKED:format(name), nil, nil, { icon = C_Spell.GetSpellTexture(spellID) })
end

-- Blizzard's own text over your character (Blizzard_CombatText, frame CombatText) shows the same events the scroll
-- does. Its events must keep firing (they are our source), so it is made invisible instead of switched off, and
-- shown again the moment the scroll or this switch is off (step 4: no double text).
function M:ApplyBlizzardText()
    local f = _G.CombatText
    if not (f and f.SetAlpha) then return end
    local db = self.db.scroll
    f:SetAlpha((db.enabled and db.hideBlizzard) and 0 or 1)
end

local owner, loadOwner = {}, {}

-- Notifications (step 4b): money and experience gained, as MSBT shows them. Both read plain, non-secret totals
-- out of the game's own events and show only a rise (spending money or levelling up is skipped).
local lastMoney, lastXP
local function onMoney()
    local now = GetMoney and GetMoney()
    if type(now) ~= "number" or Secret.IsSecret(now) then return end
    local gain = lastMoney and now - lastMoney or 0
    lastMoney = now
    if gain > 0 then
        local text = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString and C_CurrencyInfo.GetCoinTextureString(gain)
        fire(BY_KEY.money, text or tostring(gain), false, "money")
    end
end
local function onXP(_, _, unit)
    if unit and unit ~= "player" then return end
    local now = UnitXP and UnitXP("player")
    if type(now) ~= "number" or Secret.IsSecret(now) then return end
    local gain = lastXP and now - lastXP or 0
    lastXP = now
    if gain > 0 then fire(BY_KEY.xp, gain, false, "xp", nil, nil, " " .. (_G.XP or "XP")) end
end
M.OnMoney, M.OnXP = onMoney, onXP
ns.Events:On("ADDON_LOADED", loadOwner, function(_, _, name)
    if name == "Blizzard_CombatText" and M.db then M:ApplyBlizzardText() end
end)

function M:EnableScroll()
    local db = self.db.scroll
    self:RegisterAreaMovers() -- idempotent; picks up user areas after a profile change
    ns.Events:OffAll(owner)
    for _, key in ipairs(M.AreaKeys()) do
        if frames[key] then
            placeArea(key)
            local on = db.enabled and areaDB(key).show
            if not on then
                for i = #frames[key].active, 1, -1 do release(frames[key], frames[key].active[i].fs) end
                frames[key]:Hide()
            end
            for _, line in ipairs(frames[key].active) do self:StyleLine(line.fs, false, key) end
        end
    end
    self:ApplyBlizzardText()
    if not db.enabled then return M.Mine.Listen(false) end
    if C_CombatText and C_CombatText.GetCurrentEventInfo then ns.Events:On("COMBAT_TEXT_UPDATE", owner, onCombatText) end
    local ev = db.events
    local out = ev.hit.show or ev.swing.show or ev.tick.show or ev.pet.show or ev.missed.show
    if out or ev.theal.show then ns.Events:OnUnit("UNIT_COMBAT", owner, onUnitCombat, "target") end
    M.Mine.Listen(out)
    if ev.kick.show then ns.Events:On("UNIT_SPELLCAST_INTERRUPTED", owner, onKick) end
    if db.castIcons or db.castNames or M.HasCastTrigger() then
        ns.Events:OnUnit("UNIT_SPELLCAST_SUCCEEDED", owner, onCast, "player")
    end
    if ev.money and ev.money.show then
        lastMoney = nil; onMoney()
        ns.Events:On("PLAYER_MONEY", owner, onMoney)
    end
    if ev.xp and ev.xp.show then
        lastXP = nil; onXP()
        ns.Events:On("PLAYER_XP_UPDATE", owner, onXP)
    end
end

-- Sample values, as the game would hand them over: numbers where it sends numbers (so the test and the samples on the page show
-- the chosen way to write them), names where it sends a name.
local SAMPLE = { damage = 12846, spell = 9310, shield = 640, heal = 8230, hot = 1904, buff = "FCT_SAMPLE_AURA",
    debuff = "FCT_SAMPLE_AURA", fade = "FCT_SAMPLE_AURA", reactive = "FCT_SAMPLE_AURA", honor = 48, rep = 250,
    money = "12g 40s", xp = 1250, hit = 31044, theal = 4112, swing = 8120, tick = 5204, pet = 3310, kick = "FCT_SAMPLE_CAST" }
M.SAMPLE = SAMPLE

-- What one event's sample is made of: the value, the word (an avoided hit has no value) and what follows the value.
local function sampleOf(e)
    if e.words then
        local word = _G.COMBAT_TEXT_DODGE
        return nil, type(word) == "string" and word or "Dodge", nil
    end
    if e.power then
        local label = _G[e.power]
        return 240, nil, type(label) == "string" and (" " .. label) or nil
    end
    local v = SAMPLE[e.key]
    if v == "FCT_SAMPLE_AURA" then v = ns.L.FCT_SAMPLE_AURA end
    if v == "FCT_SAMPLE_CAST" then return nil, ns.L.FCT_KICKED:format("Frostbolt"), nil end
    return v, nil, e.key == "xp" and (" " .. (_G.XP or "XP")) or nil
end

-- Test lines through every event's real route (colour, size, area, face and number format).
local TEST_POWER = { MANA = true, RAGE = true, ENERGY = true, RUNIC_POWER = true } -- (a few stand for all)
-- One after the other: sent in the same instant, the lines of an area lie on each other (seen in the game). done(): when the
-- last one has left the screen.
local TEST_GAP = 0.3
function M:TestScroll(done)
    if not self.db.scroll.enabled then return false end
    local list, longest = {}, 0
    for i, e in ipairs(EVENTS) do
        if not e.power or TEST_POWER[e.power] then list[#list + 1] = { e, i == 1 or e.key == "hit" } end
    end
    for _, a in pairs(self.db.scroll.areas) do
        if a.show then longest = math.max(longest, a.duration or 2.4) end
    end
    local function send(n)
        local item = list[n]
        if not item or not M.db.scroll.enabled then
            if done then ns.After(longest, done) end
            return
        end
        local e = item[1]
        local v, word, suffix = sampleOf(e)
        M.testing = true
        fire(e, v, v ~= nil and item[2], nil, word, e.key == "reactive" and "Fireball" or nil, suffix)
        M.testing = false
        ns.After(TEST_GAP, function() send(n + 1) end)
    end
    send(1)
    return true
end

-- A sample's look without an event: the normal font (an area's own face if it has one), its outline, shadow and opacity.
local function sampleLook(areaKey, face)
    local db = M.db.scroll
    face = M:FaceOf(false, areaKey, face) or (db.font.font ~= "" and db.font.font) or nil
    return face and Media:Font(face) or (Theme:Font("combat", db.font.size)), Skin.OUTLINES[db.font.outline] or "",
        db.font.shadow and true or false
end

-- A trigger's line for its row: its message with the spell it waits for (or a sample name), in its colour.
function M.TriggerSample(t)
    local db = M.db.scroll
    local key = t.area or "notify"
    local font, flags, shadow = sampleLook(key)
    local name = type(t.spell) == "string" and t.spell ~= "" and t.spell or ns.L.FCT_SAMPLE_AURA
    local a = db.areas[key]
    return { text = M.TriggerText(t, name), color = t.color or M.TRIGGER_TEMPLATE.color, font = font, flags = flags,
        shadow = shadow, alpha = db.alpha or 1, off = not (db.enabled and t.on and a and a.show) }
end

-- One event's line for its row on the settings page: the words fire() would write for the sample, its colour, and the face,
-- outline and shadow StyleLine would give it. Not its size: a row is one line high. nil for a key that is no event.
function M.SampleOf(key)
    local db, e = M.db.scroll, BY_KEY[key]
    local s = e and db.events[key]
    if not s then return nil end
    local v, word, suffix = sampleOf(e)
    local prefix = word or e.prefix
    local tp, ts = M.Template(s.msg, prefix, v ~= nil)
    if tp then
        prefix = tp
        if ts ~= nil then suffix = ts end
    end
    local a = db.areas[s.area]
    local font, flags, shadow = sampleLook(s.area, s.font)
    return {
        text = v == nil and prefix or (prefix .. tostring(M.Amount(v)) .. (suffix or "")),
        color = a and a.useColor and a.color or s.color,
        font = font, flags = flags, shadow = shadow, alpha = db.alpha or 1,
        off = not (db.enabled and s.show and a and a.show),
    }
end

---------------------------------------------------------------- Vortex movers: every area is a mover
-- Each area joins Movers with its own store (point / x / y in the profile, so positions are per profile), the
-- same drag, grid and edge snap, arrow-key nudge and popup as action bars and frames. Its box draws the area's
-- scroll path (dots along CombatText.Path), so you see where lines will travel while placing it.
local function store(key)
    return {
        -- always in Layout mode while the module is on, even when the area or scrolling is switched off
        active = function() return M:IsEnabled() and areaDB(key) ~= nil end,
        get = function() local a = areaDB(key); return { point = a.point or "CENTER", x = a.x, y = a.y } end,
        set = function(v)
            local a = areaDB(key)
            a.point, a.x, a.y = v.point or a.point or "CENTER", v.x or a.x, v.y or a.y
        end,
        apply = function() placeArea(key) end,
        reset = function()
            local d, a = M.defaults.scroll.areas[key] or M.CUSTOM_TEMPLATE, areaDB(key)
            a.point, a.x, a.y = d.point or "CENTER", d.x, d.y
            placeArea(key)
        end,
        decorate = function(o, w, h)
            local a = areaDB(key)
            o.pathDots = o.pathDots or {}
            local n = 14
            for i = 1, n do
                local dot = o.pathDots[i]
                if not dot then
                    dot = o:CreateTexture(nil, "ARTWORK")
                    dot:SetColorTexture(1, 1, 1, 1)
                    o.pathDots[i] = dot
                end
                local t = (i - 1) / (n - 1)
                local x, y = M.Path(a.anim, t, h, w, i % 2 == 0 and 1 or -1, i - 1, 18)
                dot:SetSize(4, 4)
                dot:ClearAllPoints()
                if a.dir == "DOWN" then dot:SetPoint("TOP", o, "TOP", x, -y) else dot:SetPoint("BOTTOM", o, "BOTTOM", x, y) end
                dot:SetVertexColor(1, 0.55, 0.2, 0.35 + 0.6 * (1 - t))
                dot:Show()
            end
        end,
    }
end

function M:RegisterAreaMover(key)
    local movers = ns:GetModule("Movers")
    if not movers or not areaDB(key) then return end
    local f = area(key)
    movers:Register("fct." .. key, f, ns.L.COMBATTEXT .. " – " .. M.AreaName(key), store(key))
end

function M:RegisterAreaMovers()
    for _, key in ipairs(M.AreaKeys()) do self:RegisterAreaMover(key) end
end

-- User areas: a copy of the template, named, placed at the screen centre; events can be routed to it.
M.CUSTOM_TEMPLATE = { show = true, x = 0, y = 0, width = 260, height = 200, dir = "UP", anim = "straight", align = "CENTER",
    duration = 2.4, scale = 1, iconSide = "LEFT", iconSize = 22, useColor = false, color = { r = 1, g = 1, b = 1 }, name = "",
    font = "", crit = "", side = "" }
local function copy(t)
    local o = {}
    for k, v in pairs(t) do o[k] = type(v) == "table" and copy(v) or v end
    return o
end

function M:AddArea(name)
    local db = self.db.scroll
    db.custom = type(db.custom) == "table" and db.custom or {}
    local n = 1
    while db.areas["custom" .. n] do n = n + 1 end
    local key = "custom" .. n
    local a = copy(M.CUSTOM_TEMPLATE)
    a.name = type(name) == "string" and name or ""
    a.y = -40 * (#db.custom % 6)
    db.areas[key] = a
    db.custom[#db.custom + 1] = key
    self:RegisterAreaMover(key)
    self:EnableScroll()
    return key
end

M.TRIGGER_TEMPLATE = { on = true, when = "buff", spell = "", text = "", area = "notify", sound = "",
    color = { r = 1, g = 0.82, b = 0 } }
function M:AddTrigger()
    local db = self.db.scroll
    db.triggers = type(db.triggers) == "table" and db.triggers or {}
    db.triggers[#db.triggers + 1] = copy(M.TRIGGER_TEMPLATE)
    return #db.triggers
end
function M:RemoveTrigger(i)
    local list = self.db.scroll.triggers
    if not (list and list[i]) then return false end
    table.remove(list, i)
    return true
end

---------------------------------------------------------------- MikScrollingBattleText import (step 4b)
-- Reads MSBT's own saved settings (only there while MSBT is enabled) and copies what maps onto Vortex: area
-- style, direction, alignment, height, on/off; event on/off, colour, area, always sticky and message; ability substitutions. MSBT's data is
-- only read, never changed. Returns the number of settings written, or nil and a locale key for why not.
M.MSBT_AREAS = { Incoming = "incoming", Outgoing = "target", Notification = "notify" }
M.MSBT_ANIM = { Straight = "straight", Parabola = "parabola", Static = "static", Angled = "angled",
    Horizontal = "horizontal", Pow = "pow" }
M.MSBT_ALIGN = { "LEFT", "CENTER", "RIGHT" }
M.MSBT_EVENTS = { INCOMING_DAMAGE = "damage", INCOMING_SPELL_DAMAGE = "spell", INCOMING_HEAL = "heal", INCOMING_HOT = "hot",
    INCOMING_MISS = "avoid", OUTGOING_DAMAGE = "hit", OUTGOING_HEAL = "theal", NOTIFICATION_BUFF = "buff",
    NOTIFICATION_DEBUFF = "debuff", NOTIFICATION_BUFF_FADE = "fade", NOTIFICATION_REP_GAIN = "rep",
    NOTIFICATION_HONOR_GAIN = "honor", NOTIFICATION_MONEY = "money", NOTIFICATION_EXPERIENCE_GAIN = "xp" }

local function unit01(v) v = tonumber(v); return v and math.max(0, math.min(1, v)) or 1 end

local function importAreas(db, p)
    local n = 0
    for from, key in pairs(M.MSBT_AREAS) do
        local a, to = type(p.scrollAreas) == "table" and p.scrollAreas[from], db.areas[key]
        if type(a) == "table" and to then
            if M.MSBT_ANIM[a.animationStyle] then to.anim = M.MSBT_ANIM[a.animationStyle]; n = n + 1 end
            if a.direction == "Up" or a.direction == "Down" then to.dir = a.direction:upper(); n = n + 1 end
            local align = M.MSBT_ALIGN[tonumber(a.textAlignIndex) or 0]
            if align then to.align = align; n = n + 1 end
            if tonumber(a.scrollHeight) then to.height = math.max(60, math.min(600, tonumber(a.scrollHeight))); n = n + 1 end
            if a.isDisabled ~= nil then to.show = not a.isDisabled; n = n + 1 end
        end
    end
    return n
end

local function importEvents(db, p)
    local n = 0
    for from, key in pairs(M.MSBT_EVENTS) do
        local e, to = type(p.events) == "table" and p.events[from], db.events[key]
        if type(e) == "table" and to then
            if e.disabled ~= nil then to.show = not e.disabled; n = n + 1 end
            if M.MSBT_AREAS[e.scrollArea] then to.area = M.MSBT_AREAS[e.scrollArea]; n = n + 1 end
            if e.colorR or e.colorG or e.colorB then
                to.color = { r = unit01(e.colorR), g = unit01(e.colorG), b = unit01(e.colorB) }; n = n + 1
            end
            if e.alwaysSticky ~= nil then to.sticky = e.alwaysSticky == true; n = n + 1 end
            -- a message is taken only when %a (the amount) is its one code; MSBT's name / school codes have no source here
            if type(e.message) == "string" and not e.message:gsub("%%a", ""):find("%", 1, true) then to.msg = e.message; n = n + 1 end
        end
    end
    return n
end

function M:ImportMSBT(sv, charSv)
    sv = sv or rawget(_G, "MSBTProfiles_SavedVars")
    charSv = charSv or rawget(_G, "MSBTProfiles_SavedVarsPerChar")
    if type(sv) ~= "table" or type(sv.profiles) ~= "table" then return nil, "FCT_MSBT_NONE" end
    local name = type(charSv) == "table" and charSv.currentProfileName or "Default"
    local p = sv.profiles[name]
    if type(p) ~= "table" then return nil, "FCT_MSBT_NONE" end
    local db = self.db.scroll
    local n = importAreas(db, p) + importEvents(db, p)
    if type(p.abilitySubstitutions) == "table" then
        local list = {}
        for from, to in pairs(p.abilitySubstitutions) do
            if type(from) == "string" and type(to) == "string" then list[#list + 1] = from .. " = " .. to end
        end
        table.sort(list)
        if #list > 0 then db.subs = table.concat(list, "; "); n = n + 1 end
    end
    self:EnableScroll()
    return n
end

function M:RemoveArea(key)
    local db = self.db.scroll
    if not (M.IsCustomArea(key) and db.areas[key]) then return false end
    for i = #(db.custom or {}), 1, -1 do if db.custom[i] == key then table.remove(db.custom, i) end end
    for _, e in pairs(db.events) do if e.area == key then e.area = "notify" end end
    for _, t in ipairs(db.triggers or {}) do if t.area == key then t.area = "notify" end end
    if db.critArea == key then db.critArea = "same" end
    db.areas[key] = nil
    local f = frames[key]
    if f then for i = #f.active, 1, -1 do release(f, f.active[i].fs) end; f:Hide() end
    self:EnableScroll()
    return true
end
