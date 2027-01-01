local ADDON, ns = ...

--[[ ns.Perf — what costs time, where and why (/vortex perf, and part of every /vortex report).

    Two halves, always on, together well under a hundredth of a millisecond per frame:

    * Steps. Everything Vortex runs by itself goes through one of these and is timed: ns.SafeCall, game events and
      VUI_ messages (Core/Events.lua), the combat queue, ns.After, ns.Ticker, ns.Hook, ns.HookScript, ns.Script and ns.OnUpdate. A step
      of SLOW ms or more is written down with its module, what set it off, the file and line, the slowest step inside
      it, how many steps ran inside, how much memory it made, and whether it was in a fight. Quick ones cost two
      clock reads and leave nothing behind.
    * Frames. A frame that took STUTTER ms and far longer than usual is a stutter. The game's own profiler
      (C_AddOnProfiler, on for every player) then says how much of that frame each addon took, so the entry names
      who it was: Vortex UI (with the step above), another addon, a loading screen, or the game itself.

    The clock is GetTimePreciseSec: debugprofilestop jumps whenever any addon calls debugprofilestart.
    Output is fixed English on purpose, like Core/Diag.lua: it is made to be sent to the author. ]]
local P = {}
ns.Perf = P

local SLOW = 2           -- ms: a step this long is written down
local INNER = 1          -- ms: a step inside another is named from here on, at most MAX_PARTS of them
local STUTTER = 50       -- ms: a frame this long (20 per second) may be a stutter …
local UNUSUAL = 2.5      -- … when it is this many times the usual frame
local WORTH = 0.25       -- the part of a long frame that makes its owner the culprit
local SETTLE = 6         -- s after a loading screen that still belong to it
local MAX_STEPS, MAX_STUTTERS, MAX_PARTS, KEEP_SESSIONS = 80, 60, 6, 3
local OVER = { 33, 50, 100, 250 }

local clock, now = GetTimePreciseSec, GetTime
local memory = collectgarbage

local depth = 0
local began, parts, innerCount = {}, {}, {} -- (parts: what ran inside, { text, ms, parts } the slowest first)
local memoryBefore = 0
local frame, last = { t = 0, ms = 0 }, { t = 0, ms = 0 } -- Vortex's steps in this frame and the one before

local steps, stepCount = {}, 0
local stutters = {}
local frames = { n = 0, ms = 0, worst = 0, over = { 0, 0, 0, 0 } }
local usual, loadedAt = nil, 0

---------------------------------------------------------------- names, only looked up for slow steps
-- "Skins/Dress.lua:246" of the code that called in, past the helpers every step goes through.
local HELPERS = { ["Core/Perf.lua"] = true, ["Core/Namespace.lua"] = true, ["Core/Events.lua"] = true, ["Core/Combat.lua"] = true,
    ["Core/Spread.lua"] = true, ["Core/Lazy.lua"] = true }
local function site()
    local stack = debugstack(3, 8, 0)
    if type(stack) ~= "string" then return nil end
    for file, line in stack:gmatch("AddOns[/\\]" .. ADDON .. "([^%]:\n]-%.lua)\"?%]?:(%d+)") do
        file = file:gsub("\\", "/"):gsub("^[/_]", "")
        if not HELPERS[file] then return file .. ":" .. line end
    end
end

P.Site = site

local registered = setmetatable({}, { __mode = "k" }) -- event handler -> where it was registered
function P.Remember(fn)
    if type(fn) == "function" and not registered[fn] then registered[fn] = site() end
end

-- "Skins" for the Skins module. Anything else a step is given (frames of the game, units, names, secret values) is
-- never looked into: comparing a secret value is an error, and a player's name has no place in a log.
local function moduleName(who)
    if ns.Secret.IsSecret(who) or type(who) ~= "table" then return nil end
    for key, m in pairs(ns.modules) do if m == who then return key end end
end

-- The name a function has in its module ("Refresh"); local functions have none, their file and line say it.
local function functionName(module, fn)
    for k, v in pairs(module) do
        if v == fn and type(k) == "string" then return k end
    end
end

local function describe(where, what, fn, who)
    local out = moduleName(who) or ""
    local name = out ~= "" and functionName(who, fn)
    if name then out = out .. "." .. name end
    if what then out = (out ~= "" and out .. " " or "") .. "[" .. tostring(what) .. "]" end
    if type(where) == "table" then -- (a frame)
        local ok, path = pcall(where.GetDebugName, where)
        where = ok and type(path) == "string" and not ns.Secret.IsSecret(path) and path or "a frame"
    end
    if where then out = (out ~= "" and out .. " " or "") .. where end
    return out ~= "" and out or "unnamed step"
end

---------------------------------------------------------------- steps
local function forgetCheapest()
    local cheapest, least
    for key, s in pairs(steps) do
        if not least or s.ms < least then cheapest, least = key, s.ms end
    end
    if cheapest then steps[cheapest] = nil; stepCount = stepCount - 1 end
end

local function note(text, ms)
    local s = steps[text]
    if not s then
        if stepCount >= MAX_STEPS then forgetCheapest() end
        s = { n = 0, ms = 0, worst = 0, fights = 0 }
        steps[text] = s
        stepCount = stepCount + 1
    end
    s.n, s.ms = s.n + 1, s.ms + ms
    if InCombatLockdown() then s.fights = s.fights + 1 end
    if ms > s.worst then
        s.worst, s.at = ms, time()
        s.parts, s.count = parts[1], innerCount[1]
        s.kb = memory("count") - memoryBefore
        s.loading = now() - loadedAt < SETTLE or nil
    end
end

-- A finished step belongs to the one around it. The same step again (a refresh of each frame) counts together.
local function addPart(p, text, ms, inside)
    local list = parts[p]
    if not list then list = {}; parts[p] = list end
    local at
    for i, x in ipairs(list) do if x.text == text then at = i break end end
    if at then
        local x = list[at]
        x.ms, x.n = x.ms + ms, x.n + 1
        if not x.parts then x.parts = inside end
    else
        at = #list + 1
        if at > MAX_PARTS then
            if list[MAX_PARTS].ms >= ms then return end
            at = MAX_PARTS
        end
        list[at] = { text = text, ms = ms, n = 1, parts = inside }
    end
    while at > 1 and list[at - 1].ms < list[at].ms do
        list[at], list[at - 1] = list[at - 1], list[at]
        at = at - 1
    end
end

-- Adds a finished outermost step to the frame it ran in.
local function tally(ms, text)
    local t = now()
    if frame.t ~= t then
        frame, last = last, frame
        frame.t, frame.ms, frame.worst, frame.text = t, 0, 0, nil
    end
    frame.ms = frame.ms + ms
    if text and ms > frame.worst then frame.worst, frame.text = ms, text end
end

local function finish(where, what, fn, who, ...)
    local d = depth
    if d == 0 then return ... end -- (the counter was reset under a step the game cut off)
    local ms = (clock() - began[d]) * 1000
    depth = d - 1
    if d > 1 then
        local p = d - 1
        innerCount[p] = innerCount[p] + innerCount[d] + 1
        if ms >= INNER then addPart(p, describe(where or registered[fn] or site(), what, fn, who), ms, parts[d]) end
    else
        local text
        if ms >= SLOW then
            text = describe(where or registered[fn] or site(), what, fn, who)
            note(text, ms)
        end
        tally(ms, text)
    end
    return ...
end

local function begin()
    local d = depth + 1
    depth = d
    if d == 1 then memoryBefore = memory("count") end
    parts[d], innerCount[d] = nil, 0
    began[d] = clock()
end

-- Runs fn(...) as a step, errors to the error handler; returns what xpcall returns. where: "File.lua:12" or nil,
-- what: the event or message that set it off, or nil. The first argument names the module when it is one.
function P.Call(where, what, fn, ...)
    begin()
    return finish(where, what, fn, (...), xpcall(fn, ns.ErrorHandler, ...))
end
local call = P.Call
function P.Depth() return depth end

function ns.SafeCall(fn, ...) return call(nil, nil, fn, ...) end

-- frame:SetScript("OnUpdate", fn) and frame:HookScript(script, fn), as steps. fn nil: no OnUpdate any more. name: for the helpers,
-- whose own file and line are never named.
local perFrame = setmetatable({}, { __mode = "kv" })
function ns.OnUpdate(target, fn, name)
    if fn and not perFrame[fn] then
        local where = site() or name
        perFrame[fn] = function(...) call(where, "every frame", fn, ...) end
    end
    target:SetScript("OnUpdate", fn and perFrame[fn] or nil)
end

-- target:SetScript(script, fn) for what the player does with a frame of ours. There are thousands of them and nearly none is
-- ever slow, so where it was set is not looked up: a slow one is named by the frame.
function ns.Script(target, script, fn)
    target:SetScript(script, fn and function(self, ...) call(self, script, fn, self, ...) end or nil)
end

function ns.HookScript(target, script, fn)
    local where = site()
    target:HookScript(script, function(...) call(where, script, fn, ...) end)
end

function ns.After(delay, fn)
    local where = site()
    C_Timer.After(delay, function() call(where, "timer", fn) end)
end

function ns.Ticker(interval, fn, times)
    local where = site()
    return C_Timer.NewTicker(interval, function(ticker) call(where, "ticker", fn, ticker) end, times)
end

-- hooksecurefunc(target, name, fn) or hooksecurefunc(name, fn), as a step.
function ns.Hook(target, name, fn)
    local where = site()
    if fn == nil then
        hooksecurefunc(target, function(...) call(where, target, name, ...) end)
    else
        hooksecurefunc(target, name, function(...) call(where, name, fn, ...) end)
    end
end

---------------------------------------------------------------- frames
local function metric(name)
    local e = Enum and Enum.AddOnProfilerMetric
    return e and e[name]
end

local function ask(fn, ...)
    local api = C_AddOnProfiler and C_AddOnProfiler[fn]
    if not api then return nil end
    local ok, v = pcall(api, ...)
    return ok and v or nil
end

local function ours(name) return type(name) == "string" and name:find("^" .. ADDON) ~= nil end

-- Every Vortex addon's value for one metric: the sum and a list, most first.
local function own(which)
    local sum, list = 0, {}
    for i = 1, C_AddOns.GetNumAddOns() do
        local name = C_AddOns.GetAddOnInfo(i)
        if ours(name) and C_AddOns.IsAddOnLoaded(name) then
            local v = tonumber(ask("GetAddOnMetric", name, which)) or 0
            sum = sum + v
            if v > 0 then list[#list + 1] = { name = name, v = v } end
        end
    end
    table.sort(list, function(a, b) return a.v > b.v end)
    return sum, list
end

local function others(which, k)
    local out = {}
    for _, r in ipairs(ask("GetTopKAddOnsForMetric", which, 40) or {}) do
        if #out < k and not ours(r.addOnName) and (r.metricValue or 0) > 0 then
            out[#out + 1] = { name = r.addOnName, v = r.metricValue }
        end
    end
    return out
end

local function keepStutter(s)
    if #stutters >= MAX_STUTTERS then
        local least = 1
        for i, x in ipairs(stutters) do if x.ms < stutters[least].ms then least = i end end
        if stutters[least].ms >= s.ms then return end
        table.remove(stutters, least)
    end
    stutters[#stutters + 1] = s
end

-- Who a long frame belongs to: whoever took the largest part of it, when that part is worth naming.
local function culprit(s)
    if s.loading then return "loading" end
    local top = s.other and s.other.v or 0
    if math.max(top, s.vortex) < s.ms * WORTH then return "game" end
    return top > s.vortex and "addon" or "vortex"
end

-- What the profiler says of the frame that just ended. It counts what runs for a frame of an addon's own: what an addon does in a
-- hook or a timer that a window or command of the game set off is billed to the game (Vortex's own steps are known better).
local function measure()
    local which = metric("LastTime")
    if not which then return 0, {}, {} end
    local sum, list = own(which)
    return sum, list, others(which, 1)
end

local function stutter(ms, record)
    local ok, zone = pcall(GetRealZoneText)
    local sum, list, other = measure()
    local s = { at = time(), ms = ms, vortex = math.max(sum, record and record.ms or 0), part = list[1], other = other[1],
        loading = now() - loadedAt < SETTLE, step = record and record.text, usual = usual,
        combat = InCombatLockdown() and true or nil, group = GetNumGroupMembers(),
        zone = ok and type(zone) == "string" and not ns.Secret.IsSecret(zone) and zone or nil }
    s.who = culprit(s)
    keepStutter(s)
end

local before = 0
function P.Watch(_, elapsed)
    local t, ms = now(), elapsed * 1000
    depth = 0 -- (nothing of Vortex is running when a frame begins)
    -- events of this frame ran before this script: the frame that just ended may be the one before
    local record = frame.t ~= t and frame or last
    if record.t ~= before then record = nil end
    before = t
    frames.n, frames.ms = frames.n + 1, frames.ms + ms
    if ms > frames.worst and t - loadedAt >= SETTLE then frames.worst = ms end
    for i = 1, #OVER do if ms > OVER[i] then frames.over[i] = frames.over[i] + 1 end end
    usual = usual or ms
    if ms > STUTTER and ms > usual * UNUSUAL then stutter(ms, record) end
    usual = usual + (math.min(ms, math.max(usual * 3, 20)) - usual) * 0.02
end

---------------------------------------------------------------- report
local WHO = { vortex = "Vortex UI", addon = "another addon", loading = "a loading screen",
    game = "the game itself (or an addon at work in one of its windows)" }

local function sorted(list, key)
    table.sort(list, function(a, b) return a[key] > b[key] end)
    return list
end

local function partLines(out, list, indent, depthLeft)
    for _, x in ipairs(list or {}) do
        out[#out + 1] = ("%s%6.1f ms%s  %s"):format(indent, x.ms, x.n > 1 and (" in %d times"):format(x.n) or "", x.text)
        if depthLeft > 1 then partLines(out, x.parts, indent .. "    ", depthLeft - 1) end
    end
end

local function stepLines(out, max, brief)
    local list = {}
    for text, s in pairs(steps) do list[#list + 1] = { text = text, s = s, worst = s.worst } end
    sorted(list, "worst")
    for i = 1, math.min(max, #list) do
        local s = list[i].s
        out[#out + 1] = ("  %6.1f ms at worst, %d times, %.1f ms in all  %s"):format(s.worst, s.n, s.ms, list[i].text)
        out[#out + 1] = ("            %s%s%s, %d steps inside, %d KB made"):format(date("%H:%M:%S", s.at),
            s.loading and ", while loading" or "", s.fights > 0 and (", %d times in a fight"):format(s.fights) or "", s.count or 0,
            math.max(0, s.kb or 0))
        partLines(out, s.parts, "            ", brief and 1 or 4)
    end
    if #list == 0 then out[#out + 1] = "  none: no step took " .. SLOW .. " ms" end
end

local function stutterLines(out, max)
    local list = {}
    for i, s in ipairs(stutters) do list[i] = s end
    sorted(list, "ms")
    for i = 1, math.min(max, #list) do
        local s = list[i]
        local who = s.who == "addon" and s.other and s.other.name or WHO[s.who]
        out[#out + 1] = ("  %s  %4d ms (usual %d)  %s%s%s"):format(date("%H:%M:%S", s.at), s.ms, s.usual or 0, who,
            s.combat and ", in a fight" or "", s.zone and (", %s, group of %d"):format(s.zone, s.group or 0) or "")
        out[#out + 1] = ("            Vortex UI %.1f ms%s%s%s"):format(s.vortex,
            s.part and (" (%s %.1f)"):format(s.part.name, s.part.v) or "",
            s.other and (", %s %.1f ms"):format(s.other.name, s.other.v) or "", s.step and ", step: " .. s.step or "")
    end
    if #list == 0 then out[#out + 1] = "  none" end
end

-- Average time per frame since the game started, and how often an addon's part of a frame was long.
local function addonLines(out)
    local average = metric("SessionAverageTime")
    if not average or not C_AddOnProfiler then return end
    local sum, list = own(average)
    out[#out + 1] = ("Addons, average per frame since the game started (all addons %.3f ms):")
        :format(tonumber(ask("GetOverallMetric", average)) or 0)
    out[#out + 1] = ("  Vortex UI in all %.3f ms"):format(sum)
    if not InCombatLockdown() then UpdateAddOnMemoryUsage() end -- (it looks through everything: tens of milliseconds)
    for _, r in ipairs(others(average, 5)) do list[#list + 1] = r end
    for _, r in ipairs(list) do
        local long = {}
        for _, n in ipairs({ 5, 10, 50, 100 }) do
            long[#long + 1] = ("%d"):format(tonumber(ask("GetAddOnMetric", r.name, metric("CountTimeOver" .. n .. "Ms"))) or 0)
        end
        out[#out + 1] = ("  %-28s %.3f ms, longest %.1f ms, frames over 5/10/50/100 ms: %s, %.1f MB"):format(r.name, r.v,
            tonumber(ask("GetAddOnMetric", r.name, metric("PeakTime"))) or 0, table.concat(long, "/"),
            (tonumber(GetAddOnMemoryUsage(r.name)) or 0) / 1024)
    end
end

function P:Counts()
    local by = { vortex = 0, addon = 0, loading = 0, game = 0 }
    for _, s in ipairs(stutters) do by[s.who] = by[s.who] + 1 end
    return by, #stutters
end

function P:Steps() return steps end
function P:Stutters() return stutters end

-- "Performance: …" as lines; brief: the five worst of each list.
function P:Lines(brief)
    local by, n = self:Counts()
    local average = frames.n > 0 and frames.ms / frames.n or 0
    local out = { ("Performance, Vortex UI %s (%s), %s"):format(ns.version, ns.flavor or "?", date("%Y-%m-%d %H:%M:%S")),
        ("  %d minutes, %.0f frames per second on average, longest frame %d ms after loading"):format(frames.ms / 60000,
            average > 0 and 1000 / average or 0, frames.worst),
        ("  frames over 33/50/100/250 ms: %s"):format(table.concat(frames.over, "/")),
        ("Stutters: %d. Vortex UI %d, other addons %d, loading %d, the game itself %d")
            :format(n, by.vortex, by.addon, by.loading, by.game) }
    stutterLines(out, brief and 5 or 25)
    out[#out + 1] = "Slowest steps of Vortex UI:"
    stepLines(out, brief and 3 or 40, brief)
    if not brief then addonLines(out) end
    return out
end

-- The slowest things inside a step as one line, deepest first when one of them is nearly all of it.
local function inside(list, most)
    local out = {}
    for i = 1, math.min(most, list and #list or 0) do
        local x = list[i]
        while x.parts and x.parts[1] and x.parts[1].ms > x.ms * 0.8 do x = x.parts[1] end
        out[i] = ("%.1f ms %s"):format(x.ms, x.text:sub(1, 100))
    end
    return out[1] and table.concat(out, "; ") or nil
end

-- The same as numbers, for the session record (Core/Health.lua): the worst steps and stutters, whatever else runs, no text to read.
function P:Numbers(maxSteps, maxStutters)
    local function round(v) return math.floor((v or 0) * 100 + 0.5) / 100 end
    local by = self:Counts()
    local out = { frames = frames.n, ms = math.floor(frames.ms), worst = round(frames.worst), over = CopyTable(frames.over), stutters = by,
        steps = {}, long = {}, cpu = {}, others = {} }
    local list = {}
    for text, s in pairs(steps) do list[#list + 1] = { text = text, s = s, worst = s.worst } end
    sorted(list, "worst")
    for i = 1, math.min(maxSteps, #list) do
        local s = list[i].s
        out.steps[i] = { text = list[i].text:sub(1, 160), n = s.n, ms = round(s.ms), worst = round(s.worst), fights = s.fights,
            loading = s.loading, inside = inside(s.parts, s.ms > 60 and MAX_PARTS or 3) }
    end
    list = {}
    for i, s in ipairs(stutters) do list[i] = s end
    sorted(list, "ms")
    for i = 1, math.min(maxStutters, #list) do
        local s = list[i]
        out.long[i] = { ms = math.floor(s.ms), usual = math.floor(s.usual or 0), who = s.who, vortex = round(s.vortex),
            other = s.other and s.other.name, otherMs = s.other and round(s.other.v), step = s.step and s.step:sub(1, 160),
            zone = s.zone, group = s.group, combat = s.combat }
    end
    local average = metric("SessionAverageTime")
    if average and C_AddOnProfiler then
        local _, mine = own(average)
        for _, x in ipairs(mine) do out.cpu[x.name] = math.floor(x.v * 10000 + 0.5) / 10000 end
        for i, x in ipairs(others(average, 5)) do out.others[i] = { name = x.name, ms = math.floor(x.v * 10000 + 0.5) / 10000 } end
    end
    return out
end

function P:Reset()
    wipe(steps); wipe(stutters)
    stepCount = 0
    frames = { n = 0, ms = 0, worst = 0, over = { 0, 0, 0, 0 } }
end

-- Kept beside the bug reports, so /vortex report (a reload) writes it to disk with them.
function P:Save()
    local sv = type(VortexUIBugsDB) == "table" and VortexUIBugsDB
    if not sv or frames.n == 0 then return end
    sv.perf = type(sv.perf) == "table" and sv.perf or {}
    table.insert(sv.perf, 1, { time = time(), version = ns.version, flavor = ns.flavor, text = table.concat(self:Lines(), "\n") })
    for i = #sv.perf, KEEP_SESSIONS + 1, -1 do sv.perf[i] = nil end
end

-- After every core file: the events and the frame watch.
function P:Start()
    local function loaded() loadedAt = now() end
    ns.Events:On("PLAYER_ENTERING_WORLD", P, loaded)
    ns.Events:On("LOADING_SCREEN_DISABLED", P, loaded)
    ns.Events:On("PLAYER_LOGOUT", P, function() P:Save() end)
    loadedAt = now()
    CreateFrame("Frame"):SetScript("OnUpdate", P.Watch)
end
