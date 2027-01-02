local _, ns = ...
local L = ns.L
local W = ns.Widgets
local Config = ns.Config
local U = ns.Util

--[[ The setup's choices, without its window (Config/Setup.lua): the layout, the size, what the player plays, the theme.
    Every choice is live the moment it is made. What was there before is kept (I:Begin) until Finish, so Cancel, a crash or
    a reload in the middle loses nothing; the choices are kept beside it (ui.setup), so the setup goes on where it was.

    Vortex's layout   every place and size of Vortex's frames at its default, the layout set for the role and the screen,
                      the fit and the size worked out for the screen, the game's own pieces clear of it.
    Your own style    nothing moves. On a first install the game keeps its frames and Vortex dresses them. ]]
local I = {}
Config.Setup = I

-- The modules that draw what the game draws too, and the setting that says who does it.
local DRAWN = { ActionBars = "mode", UnitFrames = "mode", CastBars = "mode", Auras = "mode", GroupFrames = "mode",
    NamePlates = "mode", DamageMeter = "engine" }
-- What decides where a frame stands and how much room it takes.
local PLACE = { "point", "x", "y", "width", "height", "size", "scale", "rows", "buttons", "perRow", "perColumn", "spacing",
    "spacingX", "spacingY", "hSpacing", "vSpacing", "groupSpacing", "growth", "grow", "wrap", "groupGrowth", "attach", "own" }

local function general() return ns.modules.General end
local draw -- who draws a part (below)
local function ui() return ns.DB.sv.global.ui end
function I:State() return ui().setup end

-- Moving secure frames and swapping modules is not for a fight.
local function busy()
    if InCombatLockdown() then ns:Print(L.INST_COMBAT) return true end
end

---------------------------------------------------------------- what is new
local function line(version) return tostring(version):match("^(%d+%.%d+)") or tostring(version) end
-- Whether a page or a feature came or grew since the player last finished the setup. Nothing is new on a first install.
function I:IsNew(key)
    local st = self:State()
    if not st or st.first or ui().setupLine == line(ns.version) then return false end
    for _, k in ipairs(Config.SETUP_NEW[line(ns.version)] or {}) do if k == key then return true end end
    return false
end
function I:AnyNew() return self:IsNew((Config.SETUP_NEW[line(ns.version)] or {})[1]) end

---------------------------------------------------------------- what was there before
function I:Begin()
    if type(ui().setup) == "table" then return end
    ui().setup = {
        first = ns.DB.fresh and not ui().setupDone or false,
        profile = ns.DB:GetProfileName(), modules = ns.DB:SnapshotProfile().modules or {},
        layouts = CopyTable(ns.DB.sv.global.layouts or {}),
        useUiScale = C_CVar.GetCVar("useUiScale"), uiScale = C_CVar.GetCVar("uiScale"),
        play = {}, helpers = {}, parts = {},
    }
end

-- The settings, places and scale from before, live. Only what is different now: reloading every module for a look around
-- that changed nothing took 0.2 s.
local function restore(st)
    if st.profile ~= ns.DB:GetProfileName() then return end
    local now, map = ns.DB:SnapshotProfile().modules or {}, {}
    for key, v in pairs(now) do if not U.Equal(v, st.modules[key] or {}) then map[key] = st.modules[key] or {} end end
    for key, v in pairs(st.modules) do if now[key] == nil and next(v) ~= nil then map[key] = v end end
    if next(map) then ns.DB:ReplaceModules(map) end
    if not U.Equal(ns.DB.sv.global.layouts or {}, st.layouts or {}) then
        ns.DB.sv.global.layouts = CopyTable(st.layouts or {})
        ns.EditMode:ApplyPlaces()
    end
    for _, name in ipairs({ "useUiScale", "uiScale" }) do
        if st[name] and C_CVar.GetCVar(name) ~= st[name] then C_CVar.SetCVar(name, st[name]) end
    end
end

---------------------------------------------------------------- the layout
local function clear(t, d)
    for k, v in pairs(d) do
        if type(v) == "table" and type(t[k]) == "table" then
            if v.point ~= nil then for _, p in ipairs(PLACE) do if v[p] ~= nil then t[k][p] = nil end end end
            clear(t[k], v)
        end
    end
end

-- Every place and size of Vortex's frames back to the plan, in one step; how they look stays.
local function plan()
    local G, now, map = general(), ns.DB:SnapshotProfile().modules or {}, {}
    for key, how in pairs(DRAWN) do
        local m = ns.modules[key]
        if m and m.defaults then
            local t = now[key] or {}
            clear(t, m.defaults)
            t[how] = nil
            map[key] = t
        end
    end
    -- (what a layout moves besides places: bars on mouse-over, narrower buff rows)
    local _, _, uw, uh = G.ScreenInfo()
    for name in pairs(G.LAYOUTS) do
        for _, chat in ipairs({ false, true }) do
            for _, e in ipairs(G.LayoutEntries(name, uw, uh, "compact", chat)) do
                local t = e.module and (map[e.module] or now[e.module])
                if t and U.GetPath(t, e.path) ~= nil then U.SetPath(t, e.path, nil); map[e.module] = t end
            end
        end
    end
    local g = now.General or {}
    g.layoutSet, g.layoutWidth, g.layoutHeight, g.fit, g.fitAuto, g.layoutChat = nil, nil, nil, nil, true, nil
    g.chatRight = I:State().chat ~= false
    map.General = g
    ns.DB:ReplaceModules(map)
    ns.modules.Movers:ResetAll(true)
end

-- The layout made for the role.
function I:SuggestedSet() return general().ROLE_LAYOUT[self:Role()] or "dps" end
function I:Set() return self:State().set or self:SuggestedSet() end

function I:UseLayout(kind)
    local st = self:State()
    if busy() or st.layout == kind then return false end
    -- (your own style on a later run has changed nothing: nothing to put back)
    local changed = st.layout == "vortex" or st.layout == "own" and st.first
    st.layout = kind
    ns.Theme:Hold() -- everything repaints once, at the end
    if changed then restore(st) end
    if kind == "vortex" then
        plan()
    elseif st.first then
        for key, how in pairs(DRAWN) do
            local m = ns.modules[key]
            if m and m.db and U.GetPath(m.defaults, how) ~= nil then ns.DB:Set(m, how, "blizzard") end
        end
    end
    -- the later steps' choices go over the new start
    if kind == "vortex" or st.size then self:UseSize(st.size or "auto", st.value, not st.size) end
    if kind == "vortex" then self:UseSet(self:Set(), true) end
    if st.played then self:Suggest()
    elseif kind == "vortex" and st.helpers.meters == nil then -- (part of the layout, whoever plays it)
        for _, h in ipairs(self.HELPERS) do if h.key == "meters" and self:Offers(h) then h.set(true) end end
    end
    for key, who in pairs(st.parts) do draw(key, who) end
    if st.theme then Config:ApplyPreset(st.theme) end
    ns.Theme:Release()
    return true
end

-- suggested: worked out, not picked; the next role may change it again.
function I:UseSet(name, suggested)
    local st = self:State()
    if busy() then return false end
    if not suggested then st.set = name end
    return general():ApplyLayoutSet(name)
end

-- One chat panel or two (Modules/General/ChatPanels.lua). Whether this screen has room for two at the chosen size:
function I:ChatRoom()
    local uw, uh = self:Room(self:ScaleOf(self:Size()))
    return general().HasChatRoom(uw, uh)
end
function I:TwoChats() return general().db.chatRight == true end
function I:UseTwoChats(on)
    if busy() then return false end
    self:State().chat = on and true or false
    general():SetChatRight(on)
    self:FitMeters()
    return true
end

---------------------------------------------------------------- the parts: who draws what
-- "vortex", "game" (the game's own frame in Vortex's look) or "off" (Vortex leaves it alone); nil: not in this game.
function I:Part(key)
    local m = ns.modules[key]
    if not (m and m.db) or not ns:Supports(m.feature) then return nil end
    if m.switch then return U.GetPath(m.db, m.switch) and "vortex" or "off" end -- (a feature with a switch of its own)
    if m.db.enabled == false then return "off" end
    return DRAWN[key] and m.db[DRAWN[key]] == "blizzard" and "game" or "vortex"
end
-- Whether a part belongs to this game at all (its settings may still be loading).
function I:Exists(key)
    local m = ns.modules[key]
    return m ~= nil and ns:Supports(m.feature)
end
-- Whether the game's own frame can wear Vortex's look for this part.
function I:CanDress(key) return DRAWN[key] ~= nil end
function draw(key, who)
    local m, how = ns.modules[key], DRAWN[key]
    local mode = who == "game" and "blizzard" or "vortex"
    if how and who ~= "off" and U.GetPath(m.db, how) ~= mode then ns.DB:Set(m, how, mode) end
    if m.switch then
        if (U.GetPath(m.db, m.switch) and true or false) ~= (who ~= "off") then ns.DB:Set(m, m.switch, who ~= "off") end
    elseif not m.locked and (m.db.enabled ~= false) ~= (who ~= "off") then
        ns:SetModuleEnabled(key, who ~= "off")
    end
end
function I:UsePart(key, who)
    local st = self:State()
    if busy() or not self:Part(key) then return false end
    st.parts[key] = who
    draw(key, who)
    return true
end
-- Everything from Vortex, at its planned place, with the helpers for the role.
function I:UseEverything()
    local st = self:State()
    if busy() then return false end
    wipe(st.parts)
    st.way = "all"
    if st.layout ~= "vortex" then self:UseLayout("vortex") end
    for _, part in ipairs(Config.SETUP_PARTS) do if self:Part(part.module) then draw(part.module, "vortex") end end
    if not next(st.play) then st.play = { dungeons = true, quests = true } end
    return self:Suggest()
end

---------------------------------------------------------------- the size
-- "auto" | "small" | "game" | "custom" (value): General's scale setting. suggested: it came with the layout, nobody picked it.
function I:UseSize(mode, value, suggested)
    local G, st = general(), self:State()
    if busy() then return false end
    if mode == "custom" then
        st.value = value or st.value or G:WantedScale() or UIParent:GetScale()
        ns.DB:Set(G, "scale.value", st.value)
    end
    if not suggested then st.size = mode end
    G:SetScaleMode(mode)
    if st.layout == "vortex" then G:FitToScreen(); self:FitMeters() end
    return true
end
-- What the setup shows as chosen: its own choice, or what stands (pixel perfect as the choice that comes to the same).
function I:Size()
    local G = general()
    local now = self:State().size or G:ScaleMode()
    if now ~= "pixel" or not G.ScaleFor("pixel") then return now end
    for _, mode in ipairs({ "auto", "small" }) do
        if math.abs(G.ScaleFor(mode) - G.ScaleFor("pixel")) < 0.005 then return mode end
    end
    return now
end

-- The scale a size comes to, and the room in UI units it leaves.
function I:ScaleOf(mode)
    local G = general()
    if mode == "custom" then return self:State().value or G.db.scale.value end
    local cvar = mode == "game" and C_CVar.GetCVarBool("useUiScale") and tonumber(C_CVar.GetCVar("uiScale"))
    return cvar or mode ~= "game" and G.ScaleFor(mode) or G.GameScale()
end
function I:Room(scale)
    local pw, ph = general().ScreenInfo()
    if not (scale and scale > 0 and ph > 0) then return UIParent:GetSize() end
    return pw / ph * 768 / scale, 768 / scale
end
-- "fits", "compact" (fits, with the compact arrangement) or "tight", and the largest scale without overlaps.
function I:FitOf(scale)
    local G = general()
    local largest = G.LargestScale() or 1
    if scale > largest + 0.005 then return "tight", largest end
    return 768 / scale < G.SHORT and "compact" or "fits", largest
end

---------------------------------------------------------------- what the player plays
function I:Role() local st = self:State(); return st and st.role or U.PlayerRole() or "DAMAGER" end
I.ROLES = { "TANK", "HEALER", "DAMAGER" }
I.PLAY = { "dungeons", "raids", "pvp", "quests" }

local function meters()
    local D = ns:GetModule("DamageMeter")
    return D and D.db.enabled and D.db.engine == "vortex" and D.SetupMeter and D or nil
end
local METERS = { TANK = "pair", HEALER = "pairHeal", DAMAGER = "pair" } -- (damage and healing, the player's own first)
-- How many meter windows stand clear of everything else (smoke test "default layout").
local function meterRoom()
    local _, _, uw, uh = general().ScreenInfo()
    local G = general()
    if G.db.chatRight and G.HasChatRoom(uw, uh) then return G.MeterRoomOverChat(G.db.layoutSet, uh) end
    return uh >= 1200 and 3 or uh >= general().SHORT and 2 or 1
end

--[[ The helpers the setup offers: a setting of a module, and who gets it switched on without asking (role, play). A new
    helper that belongs to a role or to what somebody plays gets its line here. ]]
I.HELPERS = {
    { key = "res", icon = "battleres", module = "Quality", path = "raid.battleRes", label = "QUALITY_RAID_RES",
      desc = "QUALITY_RAID_RES_DESC", feature = "raidCooldowns", want = function(_, p) return p.dungeons or p.raids end },
    { key = "lust", icon = "bolt", module = "Quality", path = "raid.lust", label = "QUALITY_RAID_LUST",
      desc = "QUALITY_RAID_LUST_DESC", feature = "raidCooldowns", want = function(_, p) return p.dungeons or p.raids end },
    { key = "deaths", icon = "deaths", module = "Quality", path = "alerts.deaths", label = "QUALITY_ALERTS_DEATH",
      desc = "QUALITY_ALERTS_DEATH_DESC", want = function(r, p) return r ~= "DAMAGER" and (p.dungeons or p.raids) end },
    { key = "journal", icon = "deaths", module = "Quality", path = "deaths.open", label = "DEATHS_OPEN",
      desc = "DEATHS_KEEP_DESC", want = function() return false end },
    { key = "ring", icon = "cursor", module = "Quality", path = "cursorRing", label = "QUALITY_RING",
      desc = "QUALITY_RING_DESC", want = function(r, p) return r == "HEALER" or p.pvp end },
    { key = "stats", icon = "stats", module = "Quality", path = "stats.enabled", label = "QUALITY_STATS",
      desc = "QUALITY_STATS_DESC", want = function() return false end },
    { key = "meters", icon = "damagemeter", module = "DamageMeter", label = "INST_METERS", desc = "INST_METERS_DESC",
      has = function() return meters() ~= nil and meterRoom() > 1 end,
      get = function() return meters().db.meter.windows > 1 end,
      set = function(on)
          local D = meters()
          I:State().meterRole = on and I:Role() or nil
          D:ApplyPreset(on and METERS[I:Role()] or "solo")
          I:FitMeters()
      end,
      stale = function() local r = I:State().meterRole; return r ~= nil and r ~= I:Role() end, -- set for another role before
      want = function() return true end },
    { key = "durability", icon = "durability", module = "Quality", path = "alerts.durability", label = "QUALITY_ALERTS_REPAIR",
      desc = "QUALITY_ALERTS_REPAIR_DESC", want = function() return true end },
    { key = "keys", icon = "keyboard", module = "Skins", path = "dialogKeys", label = "DIALOG_KEYS",
      desc = "DIALOG_KEYS_DESC", want = function(_, p) return p.quests end },
    { key = "potion", icon = "test", module = "Quality", path = "alerts.potion", label = "QUALITY_ALERTS_POTION",
      desc = "QUALITY_ALERTS_POTION_DESC", want = function(_, p) return p.raids or p.dungeons end },
    { key = "distance", icon = "size", module = "Quality", path = "distance.enabled", label = "QUALITY_DISTANCE",
      desc = "QUALITY_DISTANCE_DESC", want = function(_, p) return p.pvp end },
    { key = "rolls", icon = "dice", module = "Quality", path = "rolls.enabled", label = "QUALITY_ROLLS",
      desc = "QUALITY_ROLLS_DESC", want = function() return false end },
    { key = "feed", icon = "loot", module = "Quality", path = "feed.enabled", label = "QUALITY_FEED_SHOW",
      desc = "QUALITY_FEED_DESC", want = function(_, p) return p.quests end },
    { key = "sky", icon = "skyriding", module = "Quality", path = "skyriding.enabled", label = "QUALITY_SKYRIDING",
      desc = "QUALITY_SKYRIDING_DESC", feature = "skyriding", want = function(_, p) return p.quests end },
    -- what is sent to the author: only the player's own click changes it, never a suggestion
    { key = "reports", icon = "upload", module = "Bugs", label = "BUGS_SHARE", desc = "BUGS_SHARE_DESC", personal = true,
      has = function() return true end,
      get = function() return ns.Errors:GetShare() end, set = function(on) ns.modules.Bugs:SetShare(on) end },
    { key = "perflog", icon = "fps", module = "Bugs", label = "BUGS_PERF", desc = "BUGS_PERF_DESC", personal = true,
      has = function() return ns.Errors:GetShare() end,
      get = function() return ns.Errors:GetSharePerf() end, set = function(on) ns.modules.Bugs:SetSharePerf(on) end },
    { key = "asksend", icon = "question", module = "Bugs", path = "askSend", label = "BUGS_ASK", desc = "BUGS_ASK_DESC", personal = true,
      has = function() return ns.Errors:GetShare() end },
}

-- The windows beyond what the screen has room for stay closed.
function I:FitMeters()
    local D = meters()
    if D and D.db.meter.windows > meterRoom() then
        D.db.meter.windows = meterRoom()
        D:SetupMeter()
    end
end

-- Whether a helper is in this game, with its module on.
function I:Offers(h)
    local m = ns:GetModule(h.module)
    if not (m and m.db and m.db.enabled ~= false and ns:Supports(h.feature)) then return false end
    if h.has then return h.has() end
    return U.GetPath(m.defaults, h.path) ~= nil
end
function I:HelperOn(h)
    if h.get then return h.get() end
    return U.GetPath(ns.modules[h.module].db, h.path) and true or false
end
local function put(h, on)
    if I:HelperOn(h) == on and not (on and h.stale and h.stale()) then return end
    if h.set then h.set(on) else ns.DB:Set(ns.modules[h.module], h.path, on) end
end
function I:UseHelper(h, on)
    if busy() or not self:Offers(h) then return false end
    self:State().helpers[h.key] = on
    put(h, on)
    return true
end

-- Helpers and layout set for the role and what is played; what the player switched by hand stays as it is.
function I:Suggest()
    local st = self:State()
    if busy() then return false end
    st.played = true
    for _, h in ipairs(self.HELPERS) do
        if not h.personal and self:Offers(h) then
            local own = st.helpers[h.key]
            if own == nil then own = h.want(self:Role(), st.play) and true or false end
            put(h, own)
        end
    end
    if st.layout == "vortex" then self:UseSet(self:Set(), true) end
    return true
end
function I:UseRole(role)
    if busy() then return false end
    self:State().role = role
    return self:Suggest()
end
function I:UsePlay(play)
    if busy() then return false end
    self:State().play = CopyTable(play)
    return self:Suggest()
end

function I:UseTheme(key)
    if busy() then return false end
    self:State().theme = key
    Config:ApplyPreset(key)
    return true
end

---------------------------------------------------------------- the end
local loaded -- who drew what when the interface loaded
local function modes() -- (off is off, whoever would draw it)
    local out = {}
    for _, m in ipairs(ns.moduleList) do
        if m.db and (m.reloadOnToggle or DRAWN[m.key]) then
            out[m.key] = m.db.enabled == false and "off" or DRAWN[m.key] and m.db[DRAWN[m.key]] or "on"
        end
    end
    return out
end
function I:NoteLoaded() loaded = loaded or modes() end
function I:NeedsReload()
    for key, v in pairs(modes()) do if loaded[key] ~= v then return true end end
    return self:GameLayout() or #self:LooseChats() > 0 or self:State().layout == "vortex" and general().ChatPanels.Off()
end

-- Second chat windows a meter window of Vortex's layout stands on: they become tabs of the chat with Finish.
local function covers(a, b)
    local al, ab, aw, ah = a:GetRect()
    local bl, bb, bw, bh = b:GetRect()
    if not (al and bl) or ns.Secret.IsSecret(al) or ns.Secret.IsSecret(bl) then return false end
    local ka, kb = a:GetEffectiveScale(), b:GetEffectiveScale()
    return al * ka < (bl + bw) * kb and bl * kb < (al + aw) * ka and ab * ka < (bb + bh) * kb and bb * kb < (ab + ah) * ka
end
function I:LooseChats()
    local out, D = {}, meters()
    if not D or self:State().layout ~= "vortex" then return out end
    for _, name in ipairs(CHAT_FRAMES or {}) do
        local chat = _G[name]
        if chat and chat ~= DEFAULT_CHAT_FRAME and not chat.isDocked and chat:IsShown() then
            for _, e in ipairs(ns.modules.Movers:GetEntries()) do
                if e.key:find("^dm%.meter") and type(e.target) == "table" and e.target:IsVisible() and covers(chat, e.target) then
                    out[#out + 1] = chat
                    break
                end
            end
        end
    end
    return out
end
local function dockChats()
    for _, chat in ipairs(I:LooseChats()) do
        FCF_DockFrame(chat, #FCFDock_GetChatFrames(GENERAL_CHAT_DOCK) + 1)
        ns:Print(L.INST_CHAT_TAB:format(chat.name or chat:GetName()))
    end
end

-- Whether Finish switches to the game layout made for Vortex: with Vortex's layout, unless the player says no.
function I:OffersGameLayout()
    return self:State().layout == "vortex" and (not ns.EditMode:VortexLayoutActive() or ns.EditMode:TrackerOff())
end
function I:GameLayout() return self:OffersGameLayout() and self:State().game ~= false end

local function done()
    local u = ui()
    u.setup, u.setupDone, u.setupLine = nil, true, line(ns.version)
    u.setupSnapshot, u.setupStep, u.setupStarted, u.stylePicked, u.modulesPicked = nil, nil, nil, nil, nil -- (the setup before 2.2)
    if I.window then I.window:Hide() end
end

-- Everything back as it was when the setup opened; on a first install that is the role's layout, without the rest.
function I:Cancel()
    if busy() then return false end
    local st = self:State()
    if not st then return true end
    restore(st)
    if st.first then general():StartLayout() end
    local reload = false
    for key, v in pairs(modes()) do if loaded[key] ~= v then reload = true end end
    done()
    if reload then W:AskReload() end
    return true
end

--[[ arrange: Layout mode opens then. The game takes a reload only straight from a click, and writing the settings has used
    this one up: the reload is asked for, and Layout mode opens after it (Movers.lua). ]]
function I:Finish(arrange)
    if busy() then return false end
    local reload = self:NeedsReload()
    dockChats()
    if self:State().layout == "vortex" then general().ChatPanels.Apply() end
    if self:GameLayout() then
        local ok, why = ns.EditMode:UseVortexLayout()
        if not ok then
            ns:Print(why)
            self:State().game = false
            reload = self:NeedsReload()
        end
    end
    done()
    if reload then
        if arrange then ui().arrangeOnLoad = true end
        W:AskReload()
    elseif arrange then
        Config:OpenLayout()
    end
    return true
end

-- The close button: what was chosen stays; the game's layout changes only from the last step.
function I:Close()
    if self:State() then self:State().game = false end
    return self:Finish(false)
end
