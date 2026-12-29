local _, ns = ...
local L = ns.L
local W, Skin, Media = ns.Widgets, ns.Skin, ns.Media
local Config = ns.Config
local U = ns.Util

--[[ The small picture of a whole screen in the setup: every bar, frame and window at its place, to scale.
    What it shows is worked out from the modules' own defaults and the layout set (S.Plan), so it cannot differ from what
    the game will show (smoke test "setup picture"); a layout that stands is read from the frames themselves (S.Now), and
    the game's standard layout comes from its Edit Mode preset (S.Game).
    An item: { kind, x, y, w, h, ... } in UI units from the bottom left of a screen uw x uh. ]]
local S = {}
Config.SetupScreen = S

local function add(out, uw, uh, kind, p, w, h, more)
    local it = more or {}
    local point = p.point
    it.kind, it.w, it.h = kind, w, h
    it.x = (point:find("LEFT") and 0 or point:find("RIGHT") and uw - w or (uw - w) / 2) + (p.x or 0)
    it.y = (point:find("BOTTOM") and 0 or point:find("TOP") and uh - h or (uh - h) / 2) + (p.y or 0)
    out[#out + 1] = it
    return it
end

-- What the game itself places, in both of its layouts: the cooldown rows, minimap, quests, chat, menu and bags.
local function cooldownRow(out, uw, uh, key, y, size, n, from)
    add(out, uw, uh, "icons", { point = "BOTTOM", y = y }, n * (size + 2) - 2, size, { n = n, key = "cdm." .. key, from = from })
end
local function gamePieces(out, uw, uh, raid, floor, chats)
    add(out, uw, uh, "map", { point = "TOPRIGHT", x = -28, y = -28 }, 200, 200)
    if not raid then
        add(out, uw, uh, "quests", { point = "TOPRIGHT", x = -110, y = -275 }, 220, math.max(60, math.min(240, uh - 275 - (floor or 110))))
    end
    add(out, uw, uh, "chat", { point = "BOTTOMLEFT", x = 35, y = 50 }, 430, 170)
    if chats then add(out, uw, uh, "chat", { point = "BOTTOMRIGHT", x = -35, y = 50 }, 430, 170, { loot = true }) end
    add(out, uw, uh, "menu", { point = "BOTTOMRIGHT", x = -6, y = 4 }, 232, 32)
end

local function on(key)
    local m = ns.modules[key]
    return m and m.db and m.db.enabled ~= false and m.defaults and m or nil
end

-- Reads a module's defaults with a layout set (and on a short screen the compact fit) over them:
-- r:Of(module, path) -> its defaults there (nil: the module is off), then r:V(key) and r:At().
local function reader(set, uw, uh, chat)
    local G = ns.modules.General
    local r, over = {}, {}
    for _, e in ipairs(G.LayoutEntries(set, uw, uh, uh < G.SHORT and "compact" or "standard", chat)) do
        if e.module then over[e.module .. "." .. e.path] = e.value end
    end
    function r:Of(module, path)
        self.m, self.path = on(module), path
        return self.m and U.GetPath(self.m.defaults, path)
    end
    function r:V(key)
        local x = over[self.m.key .. "." .. self.path .. "." .. key]
        if x == nil then return U.GetPath(self.m.defaults, self.path .. "." .. key) end
        return x
    end
    function r:At() return { point = self:V("point"), x = self:V("x"), y = self:V("y") } end
    return r
end

local function groupFrames(out, uw, uh, r, raid)
    if not r:Of("GroupFrames", "profiles." .. (raid and "raid" or "party")) then return end
    local groups, each, across, down = raid and 4 or 1, 5, r:V("groupSpacing"), r:V("spacing")
    if r:V("growth") == "RIGHT" then groups, each, across, down = each, groups, down, across end -- (a group is a row)
    add(out, uw, uh, "group", r:At(), groups * r:V("width") + (groups - 1) * across, each * r:V("height") + (each - 1) * down,
        { cols = groups, rows = each, key = raid and "gf.raid" or "gf.party" })
end

-- The cooldown rows: where the layout puts them, or where the game does.
local function cooldownRows(out, uw, uh, r)
    local own = r:Of("Tracker", "viewers.essential") and r:V("position.mode") == "mover"
    for i, key in ipairs({ "essential", "utility" }) do
        if own then
            r:Of("Tracker", "viewers." .. key)
            cooldownRow(out, uw, uh, key, r:V("position.y"), r:V("layout.size"), i == 1 and 9 or 6, (i - 1) * 12)
        else
            cooldownRow(out, uw, uh, key, i == 1 and 310 or 240, i == 1 and 50 or 30, i == 1 and 10 or 7, (i - 1) * 11)
        end
    end
end

-- Vortex's layout: set = a key of General's LAYOUTS; o = { meters = 1..3, raid = in a raid: its frames and the bosses, no party
-- and no quests (the game folds them away in a boss fight), keys = the Mythic+ timer, chat = a chat panel in both corners }.
function S.Plan(set, uw, uh, o)
    local chat = o.chat and ns.modules.General.HasChatRoom(uw, uh)
    local out, r = {}, reader(set, uw, uh, chat)
    local function of(module, path) return r:Of(module, path) end
    local function v(key) return r:V(key) end
    local function at() return r:At() end
    for i = 1, 5 do
        if of("ActionBars", "bars.bar" .. i) and U.GetPath(r.m.db, r.path .. ".enabled") then
            local rows, down = v("rows"), v("grow") == "DOWN" or v("grow") == "UP"
            local cols = math.ceil(v("buttons") / rows)
            if down then rows, cols = cols, rows end
            add(out, uw, uh, "icons", at(), cols * (v("width") + v("spacingX")) - v("spacingX"),
                rows * (v("height") + v("spacingY")) - v("spacingY"),
                { n = v("buttons"), rows = rows, from = i * 12, faint = v("vis.mouseover"), key = "ab.bar" .. i })
        end
    end
    for _, u in ipairs({ "player", "target", "targettarget", "focus", "pet" }) do
        if of("UnitFrames", "units." .. u) then
            add(out, uw, uh, "unit", at(), v("width"), v("height"), { who = u, key = "uf." .. u })
        end
    end
    if o.raid and of("UnitFrames", "units.boss") then
        local h, gap = v("height"), v("spacing")
        add(out, uw, uh, "bosses", at(), v("width"), 5 * h + 4 * gap, { n = 5, each = h, key = "uf.boss" })
    end
    if of("CastBars", "bars.player") then add(out, uw, uh, "cast", at(), v("width"), v("height"), { key = "cb.player" }) end
    groupFrames(out, uw, uh, r, o.raid)
    for _, key in ipairs({ "buffs", "debuffs" }) do
        if of("Auras", "headers." .. key) then
            local size, gap, line = v("size"), v("hSpacing"), v("vSpacing")
            add(out, uw, uh, "auras", at(), v("perRow") * (size + gap) - gap, v("rows") * (size + line) - line,
                { size = size, step = size + gap, n = key == "buffs" and 7 or 3, key = "auras." .. key })
        end
    end
    cooldownRows(out, uw, uh, r)
    local floor
    for i = 1, o.meters or 1 do
        if of("DamageMeter", "meter") then
            local w, h = v("width"), v("headerHeight") + 4 + v("rows") * (v("rowHeight") + v("spacing")) - v("spacing")
            of("DamageMeter", "meter.win" .. i)
            local it = add(out, uw, uh, "meter", at(), w, h, { key = "dm.meter" .. i, heal = (i % 2 == 0) ~= (set == "heal") })
            if it.x + w > uw - 330 then floor = math.max(floor or 0, it.y + h + 12) end -- (the quests end over it)
        end
    end
    if o.keys and on("MythicPlus") and ns:Supports("mythicplus") then
        local place = { point = "TOPLEFT", x = 146, y = -230 }
        local G = ns.modules.General
        for _, e in ipairs(G.LayoutEntries(set, uw, uh, uh < G.SHORT and "compact" or "standard", chat)) do
            if e.place == "MythicPlusTimer" then place = e.pos end
        end
        add(out, uw, uh, "timer", place, on("MythicPlus").defaults.width or 256, 244)
    end
    if on("DataTexts") then add(out, uw, uh, "info", { point = "BOTTOM", y = 4 }, 330, 26) end
    gamePieces(out, uw, uh, o.raid, floor, chat)
    return out
end

-- The game's standard layout (Edit Mode's "Modern"), for frames the game keeps.
function S.Game(uw, uh, chats)
    local out = {}
    for i = 1, 3 do
        add(out, uw, uh, "icons", { point = "BOTTOM", y = 45 + (i - 1) * 49 }, 562, 45, { n = 12, from = i * 12, module = "ActionBars" })
    end
    for i = 1, 2 do
        add(out, uw, uh, "icons", { point = "RIGHT", x = -5 - (i - 1) * 49, y = -77 }, 45, math.min(562, uh - 270),
            { n = 12, rows = 12, from = 24 + i * 12, module = "ActionBars" })
    end
    for _, u in ipairs({ { "player", -416 }, { "target", 416 } }) do
        add(out, uw, uh, "unit", { point = "BOTTOM", x = u[2], y = 250 }, 232, 64, { who = u[1], module = "UnitFrames" })
    end
    add(out, uw, uh, "group", { point = "TOPLEFT", x = 22, y = -156 }, 120, 260, { cols = 1, rows = 5, module = "GroupFrames" })
    add(out, uw, uh, "cast", { point = "BOTTOM", y = 210 }, 208, 11, { module = "CastBars" })
    add(out, uw, uh, "auras", { point = "TOPRIGHT", x = -255, y = -10 }, 400, 30, { size = 30, step = 35, n = 7, module = "Auras" })
    cooldownRow(out, uw, uh, "essential", 310, 50, 10, 0)
    cooldownRow(out, uw, uh, "utility", 240, 30, 7, 11)
    gamePieces(out, uw, uh, false, nil, chats)
    return out
end

local KIND = { ab = "icons", uf = "unit", gf = "group", cb = "cast", auras = "auras", dm = "meter" }
local OWNER = { ab = "ActionBars", uf = "UnitFrames", gf = "GroupFrames", cb = "CastBars", auras = "Auras" }
-- not part of a picture: what only shows for a moment, or in a raid
local SKIP = { ["gf.raid"] = true, ["gf.tanks"] = true, ["ab.vehicle"] = true, ["ab.stance"] = true, ["cb.pet"] = true,
    ["auras.private"] = true, ["uf.boss"] = true, ["uf.arena"] = true, ["uf.arenapet"] = true, ["cb.boss"] = true, ["cb.arena"] = true }

-- Where a frame of the game stands, over the item of its standard place.
local function standsAt(it, f, k)
    if not (it and f and f:IsShown()) then return end
    local x, y, w, h = f:GetRect()
    if not x or ns.Secret.IsSecret(x) or w <= 2 or h <= 2 then return end
    local s = f:GetEffectiveScale() / k
    it.x, it.y, it.w, it.h = x * s, y * s, w * s, h * s
end

local function gameNow(out, uw, uh, mine, k)
    local second = ns.modules.General.ChatPanels.Window()
    for _, it in ipairs(S.Game(uw, uh, second ~= nil)) do
        if it.kind == "map" then standsAt(it, Minimap, k)
        elseif it.kind == "chat" then standsAt(it, it.loot and second or ChatFrame1, k) end
        if not (it.module and mine[it.module]) then out[#out + 1] = it end
    end
end

--[[ The layout as it stands: Vortex's frames where they are now, the map and the chat windows too, and the game's standard
    places for what else the player leaves to the game. ]]
function S.Now()
    local uw, uh = UIParent:GetSize()
    local out, mine = {}, {}
    local k = UIParent:GetEffectiveScale()
    local Mv = ns.modules.Movers
    for _, e in ipairs(Mv and Mv:GetEntries() or {}) do
        local family = e.key:match("^(%a+)%.")
        if e.owned and KIND[family] and not SKIP[e.key] and Mv.CanPlace(e) and type(e.target) == "table" then
            local f = e.target
            local l, b, w, h = f:GetRect()
            if l and not ns.Secret.IsSecret(l) and w > 2 and h > 2 then
                local s = f:GetEffectiveScale() / k
                local cfg = family == "ab" and U.GetPath(ns.modules.ActionBars.db, "bars." .. e.key:sub(4)) or {}
                local it = { kind = KIND[family], x = l * s, y = b * s, w = w * s, h = h * s, key = e.key, who = e.key:sub(4) }
                it.n = family == "auras" and 5 or cfg.buttons
                it.rows, it.cols = family == "gf" and 5 or cfg.rows, 1
                if family == "ab" and h > w then it.rows = math.ceil((cfg.buttons or 12) / (cfg.rows or 1)) end -- (a bar down the side)
                it.size, it.step = 30, 35 -- (auras)
                out[#out + 1] = it
                if OWNER[family] then mine[OWNER[family]] = true end
            end
        end
    end
    gameNow(out, uw, uh, mine, k)
    return out, uw, uh
end

---------------------------------------------------------------- drawing
-- Everything wears what the real frames wear: the theme's bar texture and fonts, class colours, the player's own spells.
local GROUP = { { "WARRIOR", "PREVIEW_PARTY_TANK", 0.92 }, { "PRIEST", "PREVIEW_PARTY_HEALER", 1 }, { "MAGE", "PREVIEW_UNIT_PLAYER",
    0.74 },
    { "DRUID", "PREVIEW_PARTY_DPS1", 0.86 }, { "HUNTER", "PREVIEW_PARTY_DPS2", 0.55 } }
local METER = { { 3, "2.4M", 1 }, { 5, "2.1M", 0.87 }, { 4, "1.8M", 0.75 }, { 1, "1.1M", 0.46 }, { 2, "420K", 0.18 } }
local WHO = { player = { nil, 0.79, "412K  79%" }, target = { "PREVIEW_MOB_HOSTILE", 0.57, "1.8M  57%", true },
    focus = { "PREVIEW_PARTY_DPS2", 0.9, "90%" },
    targettarget = { "PREVIEW_PARTY_TANK", 0.92 }, pet = { "PREVIEW_UNIT_PET", 1 } }

local draw = {}
function draw.icons(p, it)
    local rows = math.max(1, it.rows or 1)
    local cols = math.max(1, math.ceil((it.n or 12) / rows))
    local cw, ch = it.w / cols, it.h / rows
    local gap = math.min(cw, ch) * 0.05
    for i = 0, (it.n or 12) - 1 do
        local x, y = it.x + (i % cols) * cw, it.y + it.h - (math.floor(i / cols) + 1) * ch
        p:Icon((it.from or 0) + i + 1, x + gap / 2, y + gap / 2, cw - gap, ch - gap, it.faint and 0.25 or 1)
    end
end
function draw.auras(p, it)
    for i = 0, it.n - 1 do p:Icon(40 + i * 3, it.x + it.w - it.size - i * it.step, it.y + it.h - it.size, it.size, it.size, 1) end
end

-- One frame: portrait, health with name and value, power.
local function frame(p, x, y, w, h, class, name, value, share, foe, portrait)
    p:Edge(x, y, w, h)
    local left = 0
    if portrait then left = h; p:Face(portrait, x, y, h, h) end
    local foot = h > 40 and h * 0.26 or 0
    local color = foe and "state.danger" or "state.success"
    if class then local r, g, b = U.ClassColor(class); color = { r, g, b } end
    p:Bar(x + left, y + foot, w - left, h - foot, share, color)
    if foot > 0 then p:Bar(x + left, y, w - left, foot, 0.8, "state.info") end
    local size = math.min(15, (h - foot) * 0.46)
    p:Write(name, x + left + 5, y + foot + (h - foot) / 2, size, "LEFT", w - left - (value and size * 6.8 or 8))
    if value then p:Write(value, x + w - 5, y + foot + (h - foot) / 2, size, "RIGHT") end
end
function draw.unit(p, it)
    local u = WHO[it.who] or WHO.pet
    local mine = it.who == "player"
    frame(p, it.x, it.y, it.w, it.h, mine and select(2, UnitClass("player")) or nil, mine and UnitName("player") or L[u[1]],
        it.w > 170 and u[3] or nil, u[2],
        u[4], it.h > 40 and (mine and "player" or "target") or nil)
end
function draw.bosses(p, it)
    local gap = (it.h - it.n * it.each) / (it.n - 1)
    for i = 0, it.n - 1 do
        frame(p, it.x, it.y + i * (it.each + gap), it.w, it.each, nil, L.PREVIEW_MOB_HOSTILE, ("%d%%"):format(100 - i * 11),
            1 - i * 0.11, true)
    end
end
function draw.group(p, it)
    local cw, ch = it.w / it.cols, it.h / it.rows
    for c = 0, it.cols - 1 do
        for r = 0, it.rows - 1 do
            local g = GROUP[(c * 2 + r) % #GROUP + 1]
            local x, y, w, h = it.x + c * cw, it.y + it.h - (r + 1) * ch, cw - 4, ch - 3
            p:Edge(x, y, w, h)
            local cr, cg, cb = U.ClassColor(g[1])
            p:Bar(x, y, w, h, g[3], { cr, cg, cb })
            p:Write(L[g[2]], x + w / 2, y + h / 2, math.min(13, h * 0.32), "CENTER", w - 4)
        end
    end
end
function draw.cast(p, it)
    p:Edge(it.x, it.y, it.w, it.h)
    p:Icon(1, it.x, it.y, it.h, it.h, 1)
    p:Bar(it.x + it.h, it.y, it.w - it.h, it.h, 0.62, "accent.primary")
    if it.h > 14 then p:Write("1.3", it.x + it.w - 5, it.y + it.h / 2, 12, "RIGHT") end
end
function draw.meter(p, it)
    p:Edge(it.x, it.y, it.w, it.h)
    p:Fill(it.x, it.y, it.w, it.h, "bg.base", 0.95, 1)
    local head = it.h * 0.145
    p:Fill(it.x, it.y + it.h - head, it.w, head, "bg.control", 1, 2)
    p:Write(it.heal and L.DM_MODE_HEALING or L.DM_MODE_DAMAGE, it.x + 6, it.y + it.h - head / 2, 13, "LEFT", it.w - 12, "accent.text")
    local row = (it.h - head) / 7
    for i, m in ipairs(METER) do
        local g = GROUP[m[1]]
        local r, gr, b = U.ClassColor(g[1])
        local y = it.y + it.h - head - i * row
        p:Bar(it.x + 2, y + 1, it.w - 4, row - 2, m[3], { r, gr, b }, true)
        p:Write(i .. ". " .. L[g[2]], it.x + 8, y + row / 2, 12, "LEFT", it.w - 70)
        p:Write(m[2], it.x + it.w - 8, y + row / 2, 12, "RIGHT")
    end
end
function draw.chat(p, it)
    p:Edge(it.x, it.y, it.w, it.h)
    p:Fill(it.x, it.y, it.w, it.h, "bg.base", 0.92, 1)
    local tab = it.loot and 130 or 90
    p:Fill(it.x + 6, it.y + it.h, tab, 20, "bg.raised", 1, 1) -- (the tab in front)
    p:Fill(it.x + 6, it.y + it.h, tab, 2, "accent.primary", 1, 2)
    p:Write(it.loot and L.CHAT_PANEL_NAME or GENERAL or "", it.x + 6 + tab / 2, it.y + it.h + 11, 12, "CENTER", tab - 6)
    if it.loot then -- (what the second panel is for)
        local list = { "|cffffff00+1,204 XP|r", "|cff1eff00" .. L.PREVIEW_ITEM .. "|r x3", "|cffffd100+12 g 40 s|r",
            "|cff8080ff+75|r Argent Dawn",
            "|cffffc0c0[2]|r WTS " .. L.PREVIEW_ITEM, "|cffa335ee" .. L.PREVIEW_ITEM .. "|r" }
        for i, s in ipairs(list) do p:Write(s, it.x + 10, it.y + it.h * (i - 0.4) / #list, 14, "LEFT", it.w - 20) end
        return
    end
    local lines = { { 1, "15?" }, { 3, L.PREVIEW_ITEM }, { 2, "1, 2, 3!" }, { 4, "gg" }, { 2, "+15" }, { 5, "vq8s.com" } }
    for i, l in ipairs(lines) do
        local g = GROUP[l[1]]
        p:Write("|cff40ff40[G]|r " .. U.WrapClass(g[1], L[g[2]]) .. ": " .. l[2], it.x + 10, it.y + it.h * (i - 0.4) / #lines, 14,
            "LEFT", it.w - 20)
    end
end
function draw.quests(p, it)
    p:Write(QUESTS_LABEL or "Quests", it.x, it.y + it.h - 8, 16, "LEFT", it.w, "accent.text")
    p:Fill(it.x, it.y + it.h - 22, it.w, 2, "accent.primary", 0.9, 1)
    for i = 1, 2 do
        local y = it.y + it.h - 40 - (i - 1) * 62
        if y > it.y + 20 then
            p:Write(L["SETUP_QUEST_" .. i], it.x + 8, y, 15, "LEFT", it.w - 8, "state.warning")
            p:Write(L["SETUP_GOAL_" .. i], it.x + 8, y - 18, 13, "LEFT", it.w - 8, "text.secondary")
            p:Bar(it.x + 8, y - 36, it.w * 0.8, 6, i == 1 and 0.7 or 0.35, "accent.primary", true)
        end
    end
end
function draw.timer(p, it)
    p:Edge(it.x, it.y, it.w, it.h)
    p:Fill(it.x, it.y, it.w, it.h, "bg.base", 0.95, 1)
    p:Write("+12", it.x + 12, it.y + it.h - 20, 17, "LEFT", 60, "accent.text")
    p:Write("18:24", it.x + 12, it.y + it.h - 56, 30, "LEFT", 140)
    p:Write("/ 33:00", it.x + it.w - 12, it.y + it.h - 60, 14, "RIGHT", nil, "text.secondary")
    p:Bar(it.x + 12, it.y + it.h - 90, it.w - 24, 7, 0.56, "accent.primary")
    p:Bar(it.x + 12, it.y + it.h - 124, it.w - 24, 7, 0.72, "state.success")
    for i = 1, 3 do
        local y = it.y + it.h - 134 - i * 28
        p:Fill(it.x + 12, y - 5, 10, 10, i < 3 and "state.success" or "text.muted", 1, 2)
        p:Fill(it.x + 30, y - 3, it.w * 0.42, 6, "text.muted", 0.6, 2)
        p:Fill(it.x + it.w - 58, y - 3, 46, 6, "text.muted", 0.6, 2)
    end
end
function draw.info(p, it)
    p:Fill(it.x, it.y, it.w, it.h, "bg.base", 0.9, 1)
    for i, s in ipairs({ "60 fps", "30 ms", "100%", "20:33" }) do
        p:Write(s, it.x + it.w * (i - 0.5) / 4, it.y + it.h / 2, 14, "CENTER", it.w / 4, i == 1 and "state.success" or "text.primary")
    end
end
function draw.menu(p, it)
    for i = 0, 9 do p:Fill(it.x + i * it.w / 10, it.y, it.w / 10 * 0.8, it.h, "bg.control", 1, 1) end
end
function draw.map(p, it)
    local m = on("Minimap")
    local shape = m and m:Shape() or "ROUND"
    p:Map(it.x, it.y, it.w, it.h, shape == "ROUND", m and m.BandInset(shape, m.db.rectHeight, it.h) or 0)
end

-- parent, and the room for it: the picture keeps the shape of the screen inside.
function S:New(parent, width, height)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(width, height)
    p.glass = CreateFrame("Frame", nil, p)
    p.glass:SetPoint("TOP")
    p.glass:SetClipsChildren(true)
    -- the world: an evening sky over dark ground, and the vortex far away in it
    p.sky = W.Texture(p.glass, "BACKGROUND", 1); p.sky:SetPoint("TOPLEFT", 1, -1); p.sky:SetPoint("BOTTOMRIGHT", p.glass, "RIGHT", -1,
        -20)
    p.ground = W.Texture(p.glass, "BACKGROUND", 1); p.ground:SetPoint("TOPLEFT", p.sky,
        "BOTTOMLEFT"); p.ground:SetPoint("BOTTOMRIGHT", -1, 1)
    p.star = p.glass:CreateTexture(nil, "BACKGROUND", nil, 2)
    p.star:SetTexture("Interface\\AddOns\\Vortex_UI\\Media\\Window\\SetupDust.png"); p.star:SetBlendMode("ADD")
    p.star:SetPoint("CENTER", 0, height * 0.12); p.star:SetSize(width, width)
    p.fills, p.icons, p.texts = {}, {}, {}
    p.over = CreateFrame("Frame", nil, p.glass); p.over:SetAllPoints() -- (the words, over everything)
    p.map = CreateFrame("Frame", nil, p.glass)
    p.map.rim = W.Texture(p.map, "ARTWORK", 1); p.map.rim:SetAllPoints()
    p.map.land = W.Texture(p.map, "ARTWORK", 2); p.map.land:SetPoint("TOPLEFT", 2, -2); p.map.land:SetPoint("BOTTOMRIGHT", -2, 2)
    p.map.me = W.Icon(p.map, "waypoint", 12, "text.primary", "OVERLAY"); p.map.me:SetPoint("CENTER")
    Skin:ClipCircle(p.map, p.map.rim); Skin:ClipCircle(p.map, p.map.land)
    p.faces = {}

    local function lay(t, x, y, w, h)
        local k = p.k
        t:ClearAllPoints()
        t:SetPoint("BOTTOMLEFT", p.glass, "BOTTOMLEFT", x * k, y * k)
        t:SetSize(math.max(1, w * k), math.max(1, h * k))
        t:Show()
    end
    function p:Fill(x, y, w, h, color, alpha, layer, texture) -- layer 0: what lies under the rest of a piece
        self.nf = self.nf + 1
        local t = self.fills[self.nf]
        if not t then
            t = W.Texture(self.glass, "ARTWORK", 0, Media.textures.WHITE)
            self.fills[self.nf] = t
        end
        t:SetTexture(texture or Media.textures.WHITE)
        t:SetDrawLayer("ARTWORK", layer or 1)
        if type(color) == "table" then t:SetVertexColor(color[1], color[2], color[3], alpha) else W.Color(t, color, alpha) end
        lay(t, x, y, w, h)
    end
    -- the black line and the dark ground around a frame
    function p:Edge(x, y, w, h)
        local one = 1 / self.k
        self:Fill(x - one, y - one, w + 2 * one, h + 2 * one, "border.black", 1, 0)
    end
    function p:Bar(x, y, w, h, share, color, bare)
        if not bare then self:Fill(x, y, w, h, "bg.sunken", 1, 1) end
        self:Fill(x, y, w * share, h, color, 1, 2, ns.Theme:Bar())
    end
    function p:Icon(i, x, y, w, h, alpha)
        self.ni = self.ni + 1
        local t = self.icons[self.ni]
        if not t then
            t = self.glass:CreateTexture(nil, "ARTWORK", nil, 3)
            t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            self.icons[self.ni] = t
        end
        if alpha == 1 then self:Edge(x, y, w, h) end
        local list = ns.Previews.SAMPLE.icons
        t:SetTexture(list[(i - 1) % #list + 1])
        t:SetAlpha(alpha)
        lay(t, x, y, w, h)
    end
    -- the player's portrait; another's place is dark with a sign
    function p:Face(who, x, y, w, h)
        local t = self.faces[who]
        if not t then
            t = self.glass:CreateTexture(nil, "ARTWORK", nil, 3)
            t:SetTexCoord(0.12, 0.88, 0.12, 0.88)
            self.faces[who] = t
        end
        SetPortraitTexture(t, "player")
        lay(t, x, y, w, h)
    end
    function p:Write(str, x, y, size, justify, most, token)
        size = size * self.k
        if size < 3 then return end
        self.nt = self.nt + 1
        local fs = self.texts[self.nt]
        if not fs then
            fs = self.over:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            fs:SetWordWrap(false)
            self.texts[self.nt] = fs
        end
        ns.Skin.SetFont(fs, (ns.Theme:Font("unit")), size, "")
        fs:SetShadowOffset(0.6, -0.6); fs:SetShadowColor(0, 0, 0, 1)
        fs:SetTextColor(ns.Theme:Color(token or "text.primary"))
        fs:SetJustifyH(justify)
        fs:ClearAllPoints()
        fs:SetPoint(justify, self.glass, "BOTTOMLEFT", x * self.k, y * self.k)
        fs:SetWidth(most and math.max(4, most * self.k) or 0)
        fs:SetText(str)
        fs:Show()
    end
    function p:Map(x, y, w, h, round, cut) -- (cut: what a flat map lacks at the top and the bottom)
        lay(self.map, x, y, w, h)
        self.map.rim:SetShown(round); self.map.land:SetShown(round)
        if round then return end
        y, h = y + cut, h - 2 * cut
        self:Edge(x, y, w, h)
        self:Fill(x, y, w, h, "accent.primary", 1, 1)
        self:Fill(x + 4, y + 4, w - 8, h - 8, { 0.12, 0.25, 0.22 }, 1, 2)
    end

    function p:Paint()
        Skin:Panel(self.glass, "sunken", { border = "border.strong", shadow = 14 })
        Skin:Gradient(self.sky, "VERTICAL", "bg.hover", "bg.sunken")
        Skin:Gradient(self.ground, "VERTICAL", "bg.sunken", "bg.raised")
        W.Color(self.star, "accent.primary", 0.35)
        if not self.items then return end
        W.Color(self.map.rim, "accent.primary", 1); self.map.land:SetVertexColor(0.12, 0.25, 0.22, 1)
        self.nf, self.ni, self.nt = 0, 0, 0
        self.map:Hide()
        for _, t in pairs(self.faces) do t:Hide() end
        for _, it in ipairs(self.items) do draw[it.kind](self, it) end
        for i = self.nf + 1, #self.fills do self.fills[i]:Hide() end
        for i = self.ni + 1, #self.icons do self.icons[i]:Hide() end
        for i = self.nt + 1, #self.texts do self.texts[i]:Hide() end
    end
    function p:Draw(items, uw, uh)
        self.items = items
        self.k = math.min(self:GetWidth() / uw, self:GetHeight() / uh)
        self.glass:SetSize(uw * self.k, uh * self.k)
        self:Paint()
    end
    Skin:Register(p, p.Paint)
    return p
end
