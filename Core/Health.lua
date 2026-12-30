local ADDON, ns = ...

--[[ ns.Health — how a session went, beside the errors (docs/BUG_REPORTS.md).

    * The trail: the last things that happened (a setting, a module, a window, a fight, a new zone), as short lines.
      An error report carries the trail of the moment it was caught, so what led to it is known.
    * The session: one record per login or /reload with its length, how many errors, which modules run, which addons are
      loaded and, when the player allows it, what cost time (Core/Perf.lua). Sessions without an error are written too:
      only they say how rare an error is.
    * The check of the files: an update that was copied only in part mixes versions, and its errors look like bugs.
    * The answer: what the Vortex app wrote into Sim/Delivery.lua (sent, waiting, which errors are fixed by now).

    Nothing here names a player: no names, no chat, a value of a setting only when it is a switch or a number.
    Everything is written at logout or /reload. Output is fixed English, it is made to be sent to the author. ]]
local H = {}
ns.Health = H

local Errors, Secret = ns.Errors, ns.Secret
local TRAIL, SESSIONS, STEPS, STUTTERS, ADDONS = 15, 30, 15, 10, 150
local SHORT = 60        -- s: a session this short without an error says nothing
local CHECK_AFTER = 5   -- s after login

local trail, started = {}, GetTime()
local final -- the encounter that runs now

local function plain(v) if Secret.IsSecret(v) or not canaccessvalue(v) then return nil end return v end
local function ask(fn, ...)
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return plain(a), plain(b), plain(c), plain(d) end
end

---------------------------------------------------------------- the trail
function H.Note(text)
    if #trail >= TRAIL then table.remove(trail, 1) end
    trail[#trail + 1] = ("%d s: %s"):format(GetTime() - started, text)
end
local note = H.Note

local function onSetting(_, _, module, path, value)
    local v = plain(value)
    if type(v) == "number" then v = tostring(v) elseif type(v) == "boolean" then v = v and "on" or "off" else v = "changed" end
    note(("setting %s.%s %s"):format(tostring(module), tostring(path), v))
end
local function onZone() note("zone " .. (Errors.Zone() or "?")) end
local function onModule(_, _, key, state) note(("module %s %s"):format(tostring(key), tostring(state))) end
local function onFight(_, event) note(event == "PLAYER_REGEN_DISABLED" and "fight begins" or "fight ends") end
local function onBoss(_, event, id)
    final = event == "ENCOUNTER_START" and tonumber(plain(id)) or nil
    note(final and "boss " .. final .. " begins" or "boss ends")
end

---------------------------------------------------------------- who and where, without a name
local spec -- the game no longer says it at logout
local function where()
    spec = ask(ns.DB.CurrentSpec, ns.DB) or spec
    local class = select(2, ask(UnitClass, "player"))
    local _, kind, difficulty = ask(GetInstanceInfo)
    return {
        class = class, spec = spec, level = ask(UnitLevel, "player"), group = ask(GetNumGroupMembers),
        instance = kind, difficulty = difficulty, encounter = final,
        scale = math.floor((ask(UIParent.GetEffectiveScale, UIParent) or 0) * 1000 + 0.5) / 1000,
    }
end

-- For one error report: where the player was and what happened before.
function H:Context()
    local c = where()
    c.uptime = math.floor(GetTime() - started)
    c.trail = CopyTable(trail)
    return c
end

---------------------------------------------------------------- the session
local function modulesOn()
    local out = {}
    for key, m in pairs(ns.modules) do if m.IsEnabled and m:IsEnabled() then out[#out + 1] = key end end
    table.sort(out)
    return out
end

-- The other addons that run, with their versions; Vortex's own folders only when their version is another one.
local function addons()
    local out = {}
    for i = 1, C_AddOns.GetNumAddOns() do
        local name = C_AddOns.GetAddOnInfo(i)
        if C_AddOns.IsAddOnLoaded(i) and #out < ADDONS and name:sub(1, #ADDON) ~= ADDON then
            local version = plain(C_AddOns.GetAddOnMetadata(name, "Version"))
            out[#out + 1] = { name = name, version = version and version:sub(1, 32) or "", loaded = true }
        end
    end
    return out
end

local function countErrors(session)
    local own, others = 0, 0
    for _, r in ipairs(Errors:GetReports()) do
        if r.session == session then
            if r.source == ADDON then own = own + 1 else others = others + 1 end
        end
    end
    return own, others
end

-- Written at logout and /reload: the game saves it a moment later.
function H:Save()
    local sv = Errors:Store()
    if not sv then return end
    local length = math.floor(GetTime() - started)
    local own, others = countErrors(sv.session)
    if length < SHORT and own + others == 0 then return end
    if not Errors.client then Errors.Client() end
    local s = where()
    s.id = ("%s-%d-0"):format(sv.installId, sv.session)
    s.session, s.time, s.length = sv.session, time(), length
    s.addonVersion, s.flavor = ns.version, ns.flavor
    s.interface, s.build, s.locale = Errors.client.interface, Errors.client.build, Errors.client.locale
    s.errors, s.others, s.dropped = own, others, Errors.dropped
    s.catcher = Errors:GetMode() == "buggrabber" and "buggrabber" or Errors:OwnsHandler() and "own" or "lost"
    s.theme = ns.Theme.settings and ns.Theme.settings.preset
    s.modules, s.addons = modulesOn(), addons()
    if Errors:GetSharePerf() then s.perf = ns.Perf:Numbers(STEPS, STUTTERS) end
    sv.sessions = type(sv.sessions) == "table" and sv.sessions or {}
    table.insert(sv.sessions, 1, s)
    for i = #sv.sessions, SESSIONS + 1, -1 do sv.sessions[i] = nil end
end

---------------------------------------------------------------- the files
-- Vortex's folders all carry one version. Another one beside it means an update that was copied only in part.
function H:CheckFiles()
    local wrong = {}
    for i = 1, C_AddOns.GetNumAddOns() do
        local name = C_AddOns.GetAddOnInfo(i)
        if name:sub(1, #ADDON + 1) == ADDON .. "_" then
            local version = plain(C_AddOns.GetAddOnMetadata(name, "Version"))
            if version and version ~= ns.version then wrong[#wrong + 1] = name .. " " .. version end
        end
    end
    if #wrong == 0 then return true end
    table.sort(wrong)
    Errors:Record("warning", ("Vortex UI is only updated in part: %s beside %s. Close the game and install it again.")
        :format(table.concat(wrong, ", "), tostring(ns.version)), "", "", ADDON)
    return false
end

---------------------------------------------------------------- what the app answered
local answer
local function readAnswer()
    local file = VortexUIDelivery
    VortexUIDelivery = nil
    local mine = type(file) == "table" and type(file.installs) == "table" and file.installs[Errors:GetInstallId()]
    if type(mine) ~= "table" then return end
    answer = { app = tostring(file.app or "?"), at = tonumber(mine.at), sent = tonumber(mine.sent) or 0,
        waiting = tonumber(mine.waiting) or 0, fixed = type(mine.fixed) == "table" and mine.fixed or {} }
end
-- { app, at, sent, waiting, fixed = { [hash] = version } }, nil while the app has not run since the last update of the addon.
function H:Delivery() return answer end
-- The version that fixed this report's error, when it is newer than the one the report comes from.
function H:FixedIn(r)
    local v = answer and answer.fixed[r.hash]
    return type(v) == "string" and v:match("^[%w%.%-]+$") and v ~= r.addonVersion and v or nil
end
H.ReadAnswer = readAnswer -- smoke tests

---------------------------------------------------------------- start
function H:Start()
    local Events = ns.Events
    note("login or reload")
    readAnswer()
    Events:Listen("VUI_SETTING_CHANGED", H, onSetting)
    Events:Listen("VUI_PROFILE_CHANGED", H, function() note("another profile") end)
    Events:Listen("VUI_THEME_CHANGED", H, function() note("theme changed") end)
    Events:On("PLAYER_REGEN_DISABLED", H, onFight)
    Events:On("PLAYER_REGEN_ENABLED", H, onFight)
    Events:On("ZONE_CHANGED_NEW_AREA", H, onZone)
    Events:On("ENCOUNTER_START", H, onBoss)
    Events:On("ENCOUNTER_END", H, onBoss)
    Events:On("PLAYER_LOGOUT", H, function() H:Save() end)
    ns.After(CHECK_AFTER, function()
        where()
        Events:Listen("VUI_MODULE_STATE", H, onModule) -- (at login every module says that it is on)
        H:CheckFiles()
    end)
end
