local _, ns = ...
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
local function gamePieces(out, uw, uh, raid)
    add(out, uw, uh, "icons", { point = "BOTTOM", y = 310 }, 518, 50, { n = 10, key = "cdm.essential" })
    add(out, uw, uh, "icons", { point = "BOTTOM", y = 240 }, 222, 30, { n = 7, key = "cdm.utility", from = 11 })
    add(out, uw, uh, "map", { point = "TOPRIGHT", x = -28, y = -28 }, 200, 200)
    if not raid then
        add(out, uw, uh, "quests", { point = "TOPRIGHT", x = -110, y = -275 }, 220, math.max(60, math.min(240, uh - 275 - 110)))
    end
    add(out, uw, uh, "chat", { point = "BOTTOMLEFT", x = 35, y = 50 }, 430, 170)
    add(out, uw, uh, "menu", { point = "BOTTOMRIGHT", x = -6, y = 4 }, 232, 32)
end

local function on(key)
    local m = ns.modules[key]
    return m and m.db and m.db.enabled ~= false and m.defaults and m or nil
end

-- Reads a module's defaults with a layout set (and on a short screen the compact fit) over them:
-- r:Of(module, path) -> its defaults there (nil: the module is off), then r:V(key) and r:At().
local function reader(set, uw, uh)
    local G = ns.modules.General
    local r, over, spread = {}, {}, G.WideSpread(uw)
    for _, list in ipairs({ G.LAYOUT_SETS[set] or {}, uh < G.SHORT and G.COMPACT or {} }) do
        for _, e in ipairs(list) do
            if e.module then over[e.module .. "." .. e.path] = type(e.value) == "function" and e.value(spread, uw) or e.value end
        end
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

-- Vortex's layout: set "classic" | "wide" | "healer" | "low"; o = { meters = 1..3, raid = in a raid: its frames and the bosses, no party
-- and no quests (the game folds them away in a boss fight) }.
function S.Plan(set, uw, uh, o)
    local out, r = {}, reader(set, uw, uh)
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
    if of("GroupFrames", "profiles." .. (o.raid and "raid" or "party")) then
        local groups, each = o.raid and 4 or 1, 5
        add(out, uw, uh, "group", at(), groups * v("width") + (groups - 1) * v("groupSpacing"),
            each * v("height") + (each - 1) * v("spacing"), { cols = groups, rows = each, key = o.raid and "gf.raid" or "gf.party" })
    end
    for _, key in ipairs({ "buffs", "debuffs" }) do
        if of("Auras", "headers." .. key) then
            local size, gap, line = v("size"), v("hSpacing"), v("vSpacing")
            add(out, uw, uh, "auras", at(), v("perRow") * (size + gap) - gap, v("rows") * (size + line) - line,
                { size = size, step = size + gap, n = key == "buffs" and 7 or 3, key = "auras." .. key })
        end
    end
    for i = 1, o.meters or 1 do
        if of("DamageMeter", "meter") then
            local w, h = v("width"), v("headerHeight") + 4 + v("rows") * (v("rowHeight") + v("spacing")) - v("spacing")
            of("DamageMeter", "meter.win" .. i)
            add(out, uw, uh, "meter", at(), w, h, { key = "dm.meter" .. i })
        end
    end
    gamePieces(out, uw, uh, o.raid)
    return out
end

-- The game's standard layout (Edit Mode's "Modern"), for frames the game keeps.
function S.Game(uw, uh)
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
    gamePieces(out, uw, uh)
    return out
end

local KIND = { ab = "icons", uf = "unit", gf = "group", cb = "cast", auras = "auras", dm = "meter" }
local OWNER = { ab = "ActionBars", uf = "UnitFrames", gf = "GroupFrames", cb = "CastBars", auras = "Auras" }
-- not part of a picture: what only shows for a moment, or in a raid
local SKIP = { ["gf.raid"] = true, ["gf.tanks"] = true, ["ab.vehicle"] = true, ["ab.stance"] = true, ["cb.pet"] = true,
    ["auras.private"] = true, ["uf.boss"] = true, ["uf.arena"] = true, ["uf.arenapet"] = true, ["cb.boss"] = true, ["cb.arena"] = true }

--[[ The layout as it stands: Vortex's frames where they are now, and the game's standard places for what the player
    leaves to the game. ]]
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
                it.size, it.step = 30, 35 -- (auras)
                out[#out + 1] = it
                if OWNER[family] then mine[OWNER[family]] = true end
            end
        end
    end
    for _, it in ipairs(S.Game(uw, uh)) do
        if not (it.module and mine[it.module]) then out[#out + 1] = it end
    end
    return out, uw, uh
end

---------------------------------------------------------------- drawing
local CLASSES = { "WARRIOR", "PRIEST", "MAGE", "DRUID", "HUNTER", "PALADIN", "ROGUE", "SHAMAN", "WARLOCK", "MONK" }
local LINES = { 0.86, 0.62, 0.94, 0.48, 0.74, 0.9, 0.56 }

local draw = {}
function draw.icons(p, it)
    local rows = math.max(1, it.rows or 1)
    local cols = math.max(1, math.ceil((it.n or 12) / rows))
    local cw, ch = it.w / cols, it.h / rows
    for i = 0, (it.n or 12) - 1 do
        local x, y = it.x + (i % cols) * cw, it.y + it.h - (math.floor(i / cols) + 1) * ch
        p:Icon((it.from or 0) + i + 1, x, y, cw * 0.95, ch * 0.95, it.faint and 0.25 or 1)
    end
end
function draw.auras(p, it)
    for i = 0, it.n - 1 do p:Icon(40 + i * 3, it.x + it.w - it.size - i * it.step, it.y + it.h - it.size, it.size, it.size, 1) end
end
function draw.unit(p, it, y, h)
    y, h = y or it.y, h or it.h
    local r, g, b
    if it.who == "player" then r, g, b = U.ClassColor(select(2, UnitClass("player"))) end
    p:Fill(it.x, y, it.w, h, "bg.sunken", 0.95, 0)
    local foot = h > 40 and h * 0.24 or 0
    local foe = it.who == "target" or it.who == "boss"
    p:Fill(it.x, y + foot, it.w * 0.82, h - foot, r and { r, g, b } or foe and "state.danger" or "state.success", 0.9)
    if foot > 0 then p:Fill(it.x, y, it.w * 0.64, foot, "state.info", 0.9) end
end
function draw.bosses(p, it)
    local gap = (it.h - it.n * it.each) / (it.n - 1)
    it.who = "boss"
    for i = 0, it.n - 1 do draw.unit(p, it, it.y + i * (it.each + gap), it.each) end
end
function draw.group(p, it)
    local cw, ch = it.w / it.cols, it.h / it.rows
    for c = 0, it.cols - 1 do
        for r = 0, it.rows - 1 do
            local cr, cg, cb = U.ClassColor(CLASSES[(c * 3 + r) % #CLASSES + 1])
            p:Fill(it.x + c * cw, it.y + it.h - (r + 1) * ch, cw * 0.95, ch * 0.92, { cr, cg, cb }, 0.85)
        end
    end
end
function draw.cast(p, it)
    p:Fill(it.x, it.y, it.w, it.h, "bg.sunken", 0.95, 0)
    p:Fill(it.x, it.y, it.w * 0.6, it.h, "accent.primary", 1)
end
function draw.meter(p, it)
    p:Fill(it.x, it.y, it.w, it.h, "bg.base", 0.9, 0)
    p:Fill(it.x, it.y + it.h * 0.86, it.w, it.h * 0.14, "bg.control", 1)
    for i = 1, 5 do
        local r, g, b = U.ClassColor(CLASSES[i * 2])
        p:Fill(it.x + it.w * 0.02, it.y + it.h * (0.86 - i * 0.165), it.w * (1 - i * 0.15), it.h * 0.12, { r, g, b }, 0.85)
    end
end
function draw.chat(p, it)
    p:Fill(it.x, it.y, it.w, it.h, "bg.sunken", 0.55, 0)
    for i = 1, 6 do p:Fill(it.x + it.w * 0.03, it.y + it.h * (i - 0.7) / 6, it.w * 0.9 * LINES[i], it.h * 0.05, "text.primary", 0.32) end
end
function draw.quests(p, it)
    for i = 1, 6 do
        local head = i % 3 == 1
        p:Fill(it.x + (head and 0 or it.w * 0.06), it.y + it.h * (1 - i / 6), it.w * (head and 0.55 or LINES[i] * 0.85), it.h * 0.035,
            head and "accent.primary" or "text.primary", head and 0.9 or 0.32)
    end
end
function draw.menu(p, it)
    for i = 0, 9 do p:Fill(it.x + i * it.w / 10, it.y, it.w / 10 * 0.8, it.h, "text.primary", 0.22) end
end
function draw.map(p, it) p:Round(it.x, it.y, it.w, it.h) end

-- parent, and the room for it: the picture keeps the shape of the screen inside.
function S:New(parent, width, height)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(width, height)
    p.glass = CreateFrame("Frame", nil, p)
    p.glass:SetPoint("CENTER")
    p.back = W.Texture(p.glass, "BACKGROUND", 1)
    p.back:SetAllPoints()
    p.fills, p.icons = {}, {}
    p.map = CreateFrame("Frame", nil, p.glass)
    p.map.rim = W.Texture(p.map, "ARTWORK", 1); p.map.rim:SetAllPoints()
    p.map.land = W.Texture(p.map, "ARTWORK", 2); p.map.land:SetPoint("TOPLEFT", 2, -2); p.map.land:SetPoint("BOTTOMRIGHT", -2, 2)
    Skin:ClipCircle(p.map, p.map.rim); Skin:ClipCircle(p.map, p.map.land)

    local function lay(t, x, y, w, h)
        local k = p.k
        t:ClearAllPoints()
        t:SetPoint("BOTTOMLEFT", p.glass, "BOTTOMLEFT", x * k, y * k)
        t:SetSize(math.max(1, w * k), math.max(1, h * k))
        t:Show()
    end
    function p:Fill(x, y, w, h, color, alpha, layer) -- layer 0: what lies under the rest of a piece
        self.nf = self.nf + 1
        local t = self.fills[self.nf]
        if not t then
            t = W.Texture(self.glass, "ARTWORK", 0, Media.textures.WHITE)
            self.fills[self.nf] = t
        end
        t:SetDrawLayer("ARTWORK", layer or 1)
        if type(color) == "table" then t:SetVertexColor(color[1], color[2], color[3], alpha) else W.Color(t, color, alpha) end
        lay(t, x, y, w, h)
    end
    function p:Icon(i, x, y, w, h, alpha)
        self.ni = self.ni + 1
        local t = self.icons[self.ni]
        if not t then
            t = self.glass:CreateTexture(nil, "ARTWORK", nil, 1)
            t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            self.icons[self.ni] = t
        end
        local list = ns.Previews.SAMPLE.icons
        t:SetTexture(list[(i - 1) % #list + 1])
        t:SetAlpha(alpha)
        lay(t, x, y, w, h)
    end
    function p:Round(x, y, w, h) lay(self.map, x, y, w, h) end

    function p:Paint()
        Skin:Panel(self.glass, "sunken", { border = "border.strong" })
        Skin:Gradient(self.back, "VERTICAL", "bg.raised", "bg.control")
        if not self.items then return end
        W.Color(self.map.rim, "accent.primary", 1); self.map.land:SetVertexColor(0.17, 0.33, 0.27, 1)
        self.nf, self.ni = 0, 0
        self.map:Hide()
        for _, it in ipairs(self.items) do draw[it.kind](self, it) end
        for i = self.nf + 1, #self.fills do self.fills[i]:Hide() end
        for i = self.ni + 1, #self.icons do self.icons[i]:Hide() end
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
