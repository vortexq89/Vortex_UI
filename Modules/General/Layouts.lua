local _, ns = ...
local U = ns.Util

--[[ Layouts: the whole screen in one choice, for the role and for the screen it is on.

    A layout is a list of entries over the modules' defaults, worked out from the room there is (UI units):
      { module, path, value }   a setting of a module
      { place, pos }            a frame ns.EditMode places
    "dps", "tank" and "heal" are the ones the setup offers. They share one build: the action bars are a solid block at the
    bottom centre, a block of the two side bars left and right of it, and over it the column a player looks at in a fight:
    cooldowns, cast bar, and the player and target frames on both sides on one line. What nobody reads in a fight goes to
    the corners. They differ in where the group, the bosses and the threat stand.
    "classic" is the defaults; "wide", "healer" and "low" came before the roles and stay for whoever uses them. ]]
local M = ns.modules.General

---------------------------------------------------------------- the room
-- What the screen gives Vortex: physical pixels, UI units and the scale in use. 1080p at the game's own scale is
-- 1366x768 UI units, too short to hold every boss-fight overlay beside the raid frames, debuffs and boss frames
-- (smoke test "default layout"). The player picks the answer: a smaller scale (pixel perfect or any custom value)
-- for more room, or the compact fit, which keeps the size and makes room in the top right instead.
M.SHORT = 1080
local BROAD = 1720 -- from here up the side bars fit between the chat and the bars

function M.ScreenInfo()
    local pw, ph = GetPhysicalScreenSize()
    local uw, uh = UIParent:GetWidth(), UIParent:GetHeight()
    return tonumber(pw) or 0, tonumber(ph) or 0, math.floor((uw or 0) + 0.5), math.floor((uh or 0) + 0.5),
        UIParent:GetScale() or 1
end
function M.IsShort() local _, _, _, uh = M.ScreenInfo(); return uh > 0 and uh < M.SHORT end

---------------------------------------------------------------- building a layout
local function builder(list)
    local b = { list = list, at = {} }
    -- an entry for the same setting takes the earlier one's place
    local function put(id, e)
        if b.at[id] then list[b.at[id]] = e else list[#list + 1] = e; b.at[id] = #list end
    end
    function b:Set(module, path, value) put(module .. "." .. path, { module = module, path = path, value = value }) end
    function b:Spot(module, path, point, x, y)
        self:Set(module, path .. ".point", point); self:Set(module, path .. ".x", x); self:Set(module, path .. ".y", y)
    end
    function b:Place(key, point, x, y) put("@" .. key, { place = key, pos = { point = point, x = x, y = y } }) end
    return b
end

-- The numbers of the block at the bottom: buttons of one size, `GAP` apart, from `FLOOR` up (over the data texts).
local GAP, FLOOR, SEAM = 2, 34, 8
local function side(n, size) return n * (size + GAP) - GAP end

local function bars(b, size, broad)
    local full, block, tall = side(12, size), side(4, size), side(3, size)
    for i = 1, 3 do
        local path = "bars.bar" .. i
        b:Set("ActionBars", path .. ".y", FLOOR + (i - 1) * (size + GAP))
        b:Set("ActionBars", path .. ".width", size); b:Set("ActionBars", path .. ".height", size)
        b:Set("ActionBars", path .. ".showEmpty", true)
    end
    if broad then -- bars 4 and 5: a block of three rows on each side
        for i, dir in ipairs({ -1, 1 }) do
            local path = "bars.bar" .. (i + 3)
            b:Spot("ActionBars", path, "BOTTOM", dir * (full / 2 + SEAM + block / 2), FLOOR)
            b:Set("ActionBars", path .. ".width", size); b:Set("ActionBars", path .. ".height", size)
            b:Set("ActionBars", path .. ".rows", 3)
            b:Set("ActionBars", path .. ".grow", "RIGHT"); b:Set("ActionBars", path .. ".wrap", "DOWN")
            b:Set("ActionBars", path .. ".showEmpty", true)
        end
    end
    return full / 2, FLOOR + tall
end

local function cooldowns(b, key, y, size, perRow)
    local path = "viewers." .. key
    b:Set("Tracker", path .. ".position.mode", "mover")
    b:Spot("Tracker", path .. ".position", "BOTTOM", 0, y)
    b:Set("Tracker", path .. ".layout.size", size)
    if perRow then b:Set("Tracker", path .. ".layout.perRow", perRow) end
end

-- Player left and target right of the centre, each `inner` away from it, top edges on one line; what belongs to each of
-- them stands under and over its own frame.
local function frames(b, inner, top, height)
    local W = 236
    local x, y = inner + W / 2, top - height
    for who, dir in pairs({ player = -1, target = 1 }) do
        b:Spot("UnitFrames", "units." .. who, "BOTTOM", dir * x, y)
        b:Set("UnitFrames", "units." .. who .. ".height", height)
    end
    b:Spot("CastBars", "bars.target", "BOTTOM", x, y - 22)
    local low = inner + W - 60 -- the small frames end where the big ones do
    b:Spot("UnitFrames", "units.targettarget", "BOTTOM", low, y - 52)
    b:Spot("UnitFrames", "units.pet", "BOTTOM", -low, y - 52)
    b:Spot("CastBars", "bars.pet", "BOTTOM", -low, y - 66)
    local far = inner + W - 90
    b:Spot("CastBars", "bars.focus", "BOTTOM", -far, top + 24)
    b:Spot("UnitFrames", "units.focus", "BOTTOM", -far, top + 44)
    b:Spot("UnitFrames", "units.focustarget", "BOTTOM", -(inner + W + 8 + 52), top + 50)
    b:Place("SpellHistory", "BOTTOM", x, top + 58)
    b:Spot("DamageMeter", "threat", "BOTTOM", x, top + 100)
    return x
end

-- Two chat panels, one in each bottom corner: where the bars leave room between them and the screen is tall enough.
function M.HasChatRoom(uw, uh) return uw >= BROAD and uh >= M.SHORT end
-- The meter windows over the right chat panel: two side by side, together as wide as it is. Returns width, rows, bottom, step.
function M.MetersOverChat(uh)
    local CP = M.ChatPanels
    local rows = uh < 1160 and 6 or 7
    return CP.WIDTH / 2 + 2, rows, CP.Y + CP.HEIGHT + CP.TABS + 6, 24 + 18 * rows - 1 + 13
end
-- How many of them stand clear of everything else there. (A tank has the bosses over the second row.)
function M.MeterRoomOverChat(name, uh) return uh >= 1200 and name ~= "tank" and 4 or 2 end
-- The top of what stands under the quests in the right corner. windows: how many meter windows are open.
function M.CornerTop(uw, uh, windows, chat)
    if not (chat and M.HasChatRoom(uw, uh)) then return end
    local _, _, from, step = M.MetersOverChat(uh)
    return from + step * math.ceil(windows / 2) - (windows > 0 and 9 or 0)
end

-- The meter windows fill the corner over the micro menu; the boss frames start above them.
local function corner(b, uw, uh, broad, chat)
    local short = uh < M.SHORT
    local each, gap = 32, 27
    if short then -- five of them between the target and the minimap
        each, gap = 26, 22
        b:Set("UnitFrames", "units.boss.height", each); b:Set("UnitFrames", "units.boss.spacing", gap)
    end
    local tall = 5 * each + 4 * gap
    if not broad then
        b:Set("UnitFrames", "units.boss.x", -76)
        b:Set("UnitFrames", "units.boss.y", math.floor(292 + tall / 2 - uh / 2))
        return
    end
    if chat and not short then
        local w, rows, from, step = M.MetersOverChat(uh)
        local right = M.ChatPanels.X - 4
        b:Set("DamageMeter", "meter.width", w); b:Set("DamageMeter", "meter.rows", rows)
        for i = 1, 5 do -- (the first at the left, the second beside it, then the next row)
            local x, row = i % 2 == 1 and w + 4 or 0, math.floor((i - 1) / 2)
            b:Spot("DamageMeter", "meter.win" .. i, "BOTTOMRIGHT", -right - x, from + step * row)
        end
        local top = from + step
        b:Set("Tooltip", "anchor", "MOVER"); b:Spot("Tooltip", "mover", "BOTTOMRIGHT", -right, top)
        b:Set("UnitFrames", "units.boss.x", -30)
        b:Set("UnitFrames", "units.boss.y", math.floor(top + 28 + (uh >= 1200 and step or 0) + tall / 2 - uh / 2))
        return
    end
    local stack = 98 + 162
    b:Spot("DamageMeter", "meter.win1", "BOTTOMRIGHT", -6, 98)
    b:Set("Tooltip", "anchor", "MOVER"); b:Spot("Tooltip", "mover", "BOTTOMRIGHT", -6, stack) -- (over it, not on it)
    if not short then
        b:Spot("DamageMeter", "meter.win2", "BOTTOMRIGHT", -6, stack); stack = stack + 162
        if uw >= 1960 then
            b:Spot("DamageMeter", "meter.win3", "BOTTOMRIGHT", -294, 98)
        else
            b:Spot("DamageMeter", "meter.win3", "BOTTOMRIGHT", -6, stack)
            if uh >= 1200 then stack = stack + 162 end
        end
        b:Spot("DamageMeter", "meter.win4", "BOTTOMRIGHT", -294, 260)
        b:Spot("DamageMeter", "meter.win5", "BOTTOMRIGHT", -294, 422)
    end
    b:Set("UnitFrames", "units.boss.x", -30)
    b:Set("UnitFrames", "units.boss.y", math.floor(stack + 6 + tall / 2 - uh / 2))
end

---------------------------------------------------------------- the roles
-- The group under the cooldowns, right over the bars: forty players 508 wide, twenty 386, a party in one row. Returns
-- where the cooldowns start and half the width between the frames.
-- narrow: between two chat panels on a screen 1920 wide everything stands a little closer.
local function groupBelow(b, top, narrow)
    local G, base = "GroupFrames", top + 4
    b:Spot(G, "profiles.raid", "BOTTOM", 0, base); b:Set(G, "profiles.raid.height", 36)
    b:Spot(G, "profiles.large", "BOTTOM", 0, base); b:Set(G, "profiles.large.width", narrow and 58 or 60)
    local y, half = base + 212, narrow and 246 or 254
    b:Spot(G, "profiles.party", "BOTTOM", 0, y - 60)
    b:Set(G, "profiles.party.growth", "RIGHT")
    b:Set(G, "profiles.party.width", 98); b:Set(G, "profiles.party.height", 56)
    b:Spot("ActionBars", "bars.stance", "BOTTOM", -(half + 95), base)
    b:Spot("ActionBars", "bars.pet", "BOTTOM", half + 125, base)
    b:Set("ActionBars", "bars.pet.width", 22); b:Set("ActionBars", "bars.pet.height", 22)
    return y, half
end

-- The group on the left, level with the character: a tank's as near to the frames as there is room, the others' at the
-- edge. reach: how far left of the centre the frames go; line: their top edge.
local GROUP = { party = { 120, 266 }, raid = { 386, 242 }, large = { 572, 188 } } -- how much room each takes
local function groupBeside(b, uw, uh, reach, line)
    local short = uh < M.SHORT
    local floor = short and line + 92 or 300
    if short then -- the main tanks beside the raid, not over it, and forty players end before the cooldowns
        b:Spot("GroupFrames", "tanks", "TOPLEFT", 418, -40)
        b:Set("GroupFrames", "profiles.large.width", 64)
    end
    for key, size in pairs(GROUP) do
        local w, h = size[1], size[2]
        local left, from = 24, floor
        if reach then
            left = math.max(24, math.floor(uw / 2 - reach - w))
            from = key == "party" and floor or math.max(floor, line + 106)
        elseif not short then
            from = math.max(floor, math.floor(uh / 2 - h / 2))
        end
        b:Spot("GroupFrames", "profiles." .. key, "BOTTOMLEFT", left, from)
    end
end

-- One column from y up: cooldowns, cast bar, cooldowns, what is up on you, each at most as wide as the bars.
local function column(b, y, centre)
    cooldowns(b, "utility", y, 30, 12)
    b:Set("CastBars", "bars.player.y", y + 36); b:Set("CastBars", "bars.player.width", 300)
    cooldowns(b, "essential", y + 64, centre and 34 or 36, centre and 14 or 12)
    local up = y + 64 + (centre and 40 or 78)
    cooldowns(b, "buffs", up, 34)
    b:Set("Auras", "private.y", up + 40)
    for i = 1, 3 do b:Set("Tracker", "viewers.custom" .. i .. ".position.y", up + 42 + i * 44) end
    -- (the bars of the tracked buffs beside the character)
    b:Set("Tracker", "viewers.bars.position.mode", "mover")
    b:Spot("Tracker", "viewers.bars.position", "BOTTOM", 310, up + 120)
    b:Spot("Tracker", "auraBars", "BOTTOM", -310, up + 160)
end

local function role(b, who, uw, uh, chat)
    local broad, short = uw >= BROAD, uh < M.SHORT
    local centre = who == "heal" and uw >= 1910 and not short -- (room under the character for the group)
    chat = chat and M.HasChatRoom(uw, uh)
    local narrow = chat and uw / 2 - 469 < 254 + SEAM + 236
    local half, top = bars(b, centre and 32 or 36, broad)
    for _, bar in ipairs({ "pet", "stance" }) do
        b:Set("ActionBars", "bars." .. bar .. ".width", 28); b:Set("ActionBars", "bars." .. bar .. ".height", 28)
    end
    local y
    if centre then
        y, half = groupBelow(b, top, narrow)
    else
        b:Set("ActionBars", "bars.pet.y", top + 4); b:Set("ActionBars", "bars.stance.y", top + 36)
        y = top + 74
    end
    b:Set("UnitFrames", "totems.y", y - 34)
    if broad and not short then b:Set("Quality", "feed.x", -385) end -- (clear of the quests)
    column(b, y, centre)
    local line = centre and y - 8 or y + 58
    local x = frames(b, half + (centre and narrow and 5 or SEAM), line, who == "tank" and 56 or 48)
    corner(b, uw, uh, broad, chat)
    if short then -- (the bosses stand right beside the target here)
        b:Place("SpellHistory", "BOTTOM", 299, line + 130)
        b:Spot("DamageMeter", "threat", "BOTTOM", 290, line + 166)
        b:Set("Quality", "raid.x", -100); b:Set("Quality", "raid.y", -92)
        b:Set("Quality", "feed.y", 122)
    end

    if who == "heal" then
        if centre then return end
        -- no room under the character: the groups in the middle of the screen, over the column
        for _, e in ipairs(M.LAYOUTS.healer(uw)) do
            if e.module then b:Set(e.module, e.path, e.value) else b:Place(e.place, e.pos.point, e.pos.x, e.pos.y) end
        end
        return
    end
    local near = who == "tank" and broad and not short
    groupBeside(b, uw, uh, near and half + SEAM + 236 + 8 + 104 + 8, line)
    if near then -- the bosses beside the target, not at the edge of the screen
        local low = line + 106
        if chat then local _, _, from, step = M.MetersOverChat(uh); low = math.max(low, from + step + 26) end
        local boss = math.min(x + 270, math.floor(uw / 2) - 6 - 280 - 8 - 100)
        b:Spot("UnitFrames", "units.boss", "BOTTOM", boss, low)
        local clear = boss - 100 - 58 -- (left of the bosses and their debuffs)
        b:Place("EncounterBars", "CENTER", math.min(320, clear - 130), 80)
        b:Set("Tracker", "viewers.bars.position.x", math.min(310, clear - 110))
        b:Set("Quality", "feed.y", math.floor(low + 290 - uh / 2)) -- (the loot over them)
    end
end

---------------------------------------------------------------- the layouts from before the roles
-- Wide spreads the unit frames and their cast bars further from the centre, by as much as the screen allows (none on a
-- 1366-wide screen, 130 units from about 1630 up). Low profile shows bars 2 and 3 on mouse-over and makes player and target
-- slimmer.
local WIDE_MAX = 130
function M.WideSpread(uw) return math.max(0, math.min(WIDE_MAX, math.floor(((uw or 0) - 1366) / 2))) end
-- left of the centre by as much as a 40-player raid (frames 60 wide in this set) needs to clear the buffs under the
-- minimap (690 units from the right edge) while staying right of the main tank frames: -280 at 1366 wide, none
-- from about 1930 up
function M.HealerShift(uw) return math.min(0, math.floor((uw or 0) / 2 - 963)) end

M.LAYOUTS = {
    dps = function(uw, uh, chat) local b = builder({}); role(b, "dps", uw, uh, chat); return b.list end,
    tank = function(uw, uh, chat) local b = builder({}); role(b, "tank", uw, uh, chat); return b.list end,
    heal = function(uw, uh, chat) local b = builder({}); role(b, "heal", uw, uh, chat); return b.list end,
    classic = function() return {} end,
    wide = function(uw)
        local b, d = builder({}), M.WideSpread(uw)
        b:Set("UnitFrames", "units.player.x", -290 - d)
        b:Set("UnitFrames", "units.target.x", 290 + d)
        b:Set("UnitFrames", "units.targettarget.x", 474 + d)
        b:Set("UnitFrames", "units.focus.x", -338 - d)
        b:Set("UnitFrames", "units.focustarget.x", -188 - d)
        b:Set("UnitFrames", "units.pet.x", -350 - d)
        b:Set("CastBars", "bars.target.x", 290 + d)
        b:Set("CastBars", "bars.focus.x", -338 - d)
        b:Set("CastBars", "bars.pet.x", -350 - d)
        if d > 0 then b:Place("SpellHistory", "BOTTOM", 276 + d, 266) end
        return b.list
    end,
    -- party and raid frames in the middle of the screen, just above the cooldown rows and private auras (where a healer
    -- looks); on a narrow screen left of the centre, clear of the buffs and debuffs under the minimap
    healer = function(uw)
        local b, x, G = builder({}), M.HealerShift(uw), "GroupFrames"
        for _, key in ipairs({ "party", "raid", "large" }) do b:Spot(G, "profiles." .. key, "BOTTOM", x, 470) end
        b:Set(G, "profiles.large.width", 60)
        -- what shared that space moves aside: the boss timeline bars to the right of the group frames, the Mythic+
        -- timer to the left edge (it sat where a dungeon party now is)
        b:Place("EncounterBars", "BOTTOM", x + 400, 500)
        b:Place("MythicPlusTimer", "TOPLEFT", 24, -230)
        -- the raid cooldowns to the left of them (never over the main tanks at the edge), the skyriding bar to the right
        b:Set("Quality", "raid.x", math.max(x - 236, 178 - math.floor(uw / 2)))
        b:Set("Quality", "raid.y", -12)
        b:Set("Quality", "skyriding.x", x + 190)
        return b.list
    end,
    low = function()
        local b = builder({})
        for i = 2, 3 do b:Set("ActionBars", "bars.bar" .. i .. ".vis.mouseover", true) end
        for _, who in ipairs({ "player", "target" }) do
            b:Set("UnitFrames", "units." .. who .. ".width", 200); b:Set("UnitFrames", "units." .. who .. ".height", 40)
        end
        return b.list
    end,
}
M.LAYOUT_ORDER = { "dps", "tank", "heal", "classic", "wide", "healer", "low" }
M.ROLE_LAYOUT = { TANK = "tank", HEALER = "heal", DAMAGER = "dps" }

-- The compact fit for a short screen: what a layout leaves alone gets narrower or moves.
local function compact(b)
    local function free(module, path, value) if not b.at[module .. "." .. path] then b:Set(module, path, value) end end
    free("Auras", "headers.buffs.perRow", 7) -- buffs and debuffs narrower in the top right
    free("Auras", "headers.debuffs.perRow", 6)
    free("Encounters", "warnings.width", 340) -- the warnings banner at the top centre
    free("Encounters", "timeline.max", 5)     -- timeline bars above the cooldown rows
    free("Encounters", "timeline.width", 236)
    if not b.at["@EncounterWarnings"] then b:Place("EncounterWarnings", "TOP", 0, -12) end
    if not b.at["@EncounterBars"] then b:Place("EncounterBars", "BOTTOM", 34, 500) end
    if not b.at["DamageMeter.meter.win1.x"] then -- the meter fits between the bars and the micro menu
        b:Set("DamageMeter", "meter.width", 186)
        b:Set("DamageMeter", "meter.win1.x", 348)
    end
    free("Quality", "stats.point", "TOPLEFT") -- the party frames reach down to the chat
    free("Quality", "stats.x", 262)
    free("Quality", "stats.y", -12)
    free("Quality", "feed.y", 120)            -- between the debuffs and the threat meter
    free("Quality", "feed.grow", "down")
end

-- Every entry of a layout on a screen uw x uh. chat: with a second chat panel in the right corner.
function M.LayoutEntries(name, uw, uh, fit, chat)
    local list = (M.LAYOUTS[name] or M.LAYOUTS.classic)(uw, uh, chat)
    if fit == "compact" then
        local b = builder(list)
        for i, e in ipairs(list) do b.at[e.place and "@" .. e.place or e.module .. "." .. e.path] = i end
        compact(b)
    end
    return list
end

---------------------------------------------------------------- putting it on and off
-- The entries on (each to its value) or off (back to the module's default). Only a value still at the other end moves:
-- anything the player set by hand stays. changes: { [module] = { [path] = value } }, what is about to be set.
local function apply(entries, on, changes)
    for _, e in ipairs(entries) do
        local mod = e.module and ns.modules[e.module]
        if mod and mod.db and mod.defaults then
            local mine = changes[mod] or {}
            local std, now = U.GetPath(mod.defaults, e.path), mine[e.path]
            if now == nil then now = U.GetPath(mod.db, e.path) end
            if std ~= nil and e.value ~= std and now == (on and std or not on and e.value) then
                if on then mine[e.path] = e.value else mine[e.path] = std end
                changes[mod] = mine
            end
        elseif e.place then
            local now = ns.EditMode:GetPlace(e.place)
            if on and now == nil then ns.EditMode:SetPlace(e.place, e.pos)
            elseif not on and now and now.point == e.pos.point and now.x == e.pos.x and now.y == e.pos.y then
                ns.EditMode:SetPlace(e.place, nil)
            end
        end
    end
end
local function save(changes)
    for mod, values in pairs(changes) do
        for path, value in pairs(values) do if U.GetPath(mod.db, path) == value then values[path] = nil end end
        if next(values) then ns.DB:SetMany(mod, values) end
    end
end

-- From the layout that stands to another one, or to the same on another screen or with the other fit.
local function standing(self)
    local db = self.db
    return M.LayoutEntries(db.layoutSet, tonumber(db.layoutWidth) or 0, tonumber(db.layoutHeight) or 0, db.fit, db.layoutChat)
end
local function lay(self, name, fit)
    local _, _, uw, uh = M.ScreenInfo()
    local changes, db = {}, self.db
    ns.Theme:Hold() -- (one repaint for all of it)
    apply(standing(self), false, changes)
    apply(M.LayoutEntries(name, uw, uh, fit, db.chatRight), true, changes)
    save(changes)
    db.layoutSet, db.layoutWidth, db.layoutHeight, db.fit, db.layoutChat = name, uw, uh, fit, db.chatRight
    ns.Events:Fire("VUI_SETTING_CHANGED", self.key, "layoutSet", name)
    ns.Theme:Release()
end

function M:ApplyLayoutSet(name)
    if not M.LAYOUTS[name] then return false end
    lay(self, name, self.db.fit)
    return true
end
function M:ApplyFit(fit) lay(self, self.db.layoutSet, fit) end
-- One chat panel or two: the corner is laid out for it at once, the panel itself comes with the next reload.
function M:SetChatRight(on)
    self.db.chatRight = on and true or false
    lay(self, self.db.layoutSet, self.db.fit)
end

-- A profile nobody has set up yet starts with the layout of the role, fitted to the screen.
function M:StartLayout()
    ns.Combat:Run("general.start", function()
        self.db.fitAuto = true
        lay(self, M.ROLE_LAYOUT[U.PlayerRole() or "DAMAGER"], M.IsShort() and "compact" or "standard")
    end)
end

-- What is back at its default takes its place in the layout again: one module that was switched on, or (nil) everything,
-- after a frame was reset in Layout mode.
function M:HoldLayout(module)
    if self.db.layoutSet == "classic" and self.db.fit ~= "compact" then return end
    local list, changes = {}, {}
    for _, e in ipairs(standing(self)) do if not module or e.module == module then list[#list + 1] = e end end
    apply(list, true, changes)
    save(changes)
end

-- With fitAuto: the fit this screen needs at this scale, and the layout worked out for its size.
function M:FitToScreen()
    if not self.db.fitAuto then return end
    local fit, _, _, uw, uh = M.IsShort() and "compact" or "standard", M.ScreenInfo()
    if self.db.fit ~= fit or self.db.layoutWidth ~= uw or self.db.layoutHeight ~= uh then lay(self, self.db.layoutSet, fit) end
end
