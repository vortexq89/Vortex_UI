local _, ns = ...

--[[ ns.Spread(fn, ...) — work that can wait a moment: windows dressed before anybody opened them, lists read ahead.
    Jobs run in the order they came, a few milliseconds of them per frame, so a hundred of them never add up to one long
    frame. Not in a fight and not before the world is there. A job must not mind that what it prepares was needed
    earlier and done by then. ns.Perf times each one under the file that handed it in, and with the name of the frame it
    is about. A long job says ns.Pause() where it can be left and taken up again: the rest follows in the next frames. ]]
local ENOUGH = 3 -- ms per frame
local TURNS = 8  -- ms per frame for what somebody is looking at (ns.InTurn)

local jobs, first, last = {}, 1, 0
local driver = CreateFrame("Frame")
driver:Hide()
ns.SpreadDriver = driver

local from, running, level = 0, nil, 0
local function late() return (GetTimePreciseSec() - from) * 1000 >= ENOUGH end

-- Inside a job, with nothing of ns.Perf.Call (a protected call cannot be left half way) around it: waits for the next frame
-- when this one had enough. gone(about): whether what the job is about was taken away meanwhile, then it does not come back.
function ns.Pause(gone, about)
    if not running or coroutine.running() ~= running or ns.Perf.Depth() ~= level or not late() then return end
    coroutine.yield()
    if gone and gone(about) then coroutine.yield("over") end
end

local function run(job)
    running, level = job.thread, ns.Perf.Depth()
    local ok, said = coroutine.resume(job.thread, unpack(job, 1, job.n))
    running = nil
    if not ok then job.over = true; error(said, 0) end
    job.over = said == "over" or coroutine.status(job.thread) == "dead"
end

local function work()
    from = GetTimePreciseSec()
    while first <= last and not late() do
        local job = jobs[first]
        job.thread = job.thread or coroutine.create(job.fn)
        ns.Perf.Call(job.where, job.name, run, job)
        if job.over then jobs[first] = nil; first = first + 1 end
    end
    if first > last then first, last = 1, 0; driver:Hide() end
end

--[[ ns.InTurn(what, fn, ...): fn(...) in one of the next frames, before anything of ns.Spread: a change that every module answers
    (another colour, font or corner) reaches them one after the other instead of all in one long frame. The same work asked for
    again while it waits is done once, with the newest arguments. what: its name in /vortex perf. At once in a fight, where
    protected work goes to the queue of ns.Combat anyway, and while the world loads. ]]
local turns = {}
function ns.InTurn(what, fn, ...)
    if InCombatLockdown() or not IsPlayerInWorld() then return ns.Perf.Call(nil, what, fn, ...) end
    local turn
    for _, t in ipairs(turns) do if t.fn == fn and t.what == what then turn = t break end end
    if not turn then
        turn = { what = what, fn = fn }
        turns[#turns + 1] = turn
    end
    turn.args = { n = select("#", ...), ... }
    driver:Show()
end
local function takeTurns(all)
    from = GetTimePreciseSec()
    repeat
        local turn = table.remove(turns, 1)
        ns.Perf.Call(nil, turn.what, turn.fn, unpack(turn.args, 1, turn.args.n))
    until not turns[1] or not all and (GetTimePreciseSec() - from) * 1000 >= TURNS
    if not turns[1] and first > last then driver:Hide() end
end
-- (the last moment before a fight in which a protected frame may still be laid out)
ns.Events:On("PLAYER_REGEN_DISABLED", driver, function() if turns[1] then takeTurns(true) end end)

ns.OnUpdate(driver, function()
    if InCombatLockdown() then return end
    if turns[1] then takeTurns() else work() end
end, "work in turns")

function ns.Spread(fn, ...)
    last = last + 1
    local about = ...
    local name = type(about) == "table" and about.GetName and about:GetName()
    jobs[last] = { where = ns.Perf.Site(), name = "spread" .. (name and " " .. name or ""), fn = fn, n = select("#", ...), ... }
    if IsPlayerInWorld() then driver:Show() end
end
ns.Events:On("PLAYER_ENTERING_WORLD", driver, function() if first <= last then driver:Show() end end)

-- Everything that waits, now (tests, and the settings window before it measures).
function ns.SpreadAll()
    while turns[1] or first <= last do
        if turns[1] then takeTurns(true) else work() end
    end
end

--[[ ns.SeenFirst(map, fn): fn(object, map[object]) for every widget in map after something changed the look of all of them. What
    is on the screen is done at once and the rest in the frames after: thousands of rows of closed windows and hidden frames made
    every step of a colour or corner slider wait half a second. A newer change takes the place of one that is still under way. In a
    fight everything is done at once, because a hidden frame may show at any moment and nothing is spread then. ]]
local newest = setmetatable({}, { __mode = "k" })
local function onScreen(object)
    if object.CanBeAccessedInContext and not object:CanBeAccessedInContext() then return true end -- (nothing may be asked of it)
    local seen = object.IsVisible == nil or object:IsVisible()
    return ns.Secret.IsSecret(seen) or seen
end
local function theRest(map, list, fn)
    for _, object in ipairs(list) do
        if newest[map] ~= list then return end
        if map[object] ~= nil then ns.SafeCall(fn, object, map[object]) end
        ns.Pause()
    end
    newest[map] = nil
end
function ns.SeenFirst(map, fn)
    local now, later, fight = {}, {}, InCombatLockdown()
    for object in pairs(map) do
        local list = (fight or onScreen(object)) and now or later
        list[#list + 1] = object
    end
    newest[map] = later
    for _, object in ipairs(now) do if map[object] ~= nil then ns.SafeCall(fn, object, map[object]) end end
    if later[1] then ns.Spread(theRest, map, later, fn) end
end

--[[ ns.Paced(fn): for what follows the hand (a slider, the colour picker). Returns set(...), which calls fn(...) at once when that
    is cheap and otherwise leaves the game three times as long as fn took before it calls it again with the newest values; and
    finish(), which hands over what still waits (the button was let go). ]]
function ns.Paced(fn)
    local free, waiting, asked = 0, nil, false
    local function apply(...)
        local start = GetTimePreciseSec()
        waiting = nil
        fn(...)
        local took = GetTimePreciseSec() - start
        free = took > 0.004 and GetTimePreciseSec() + 3 * took or 0
    end
    local function finish()
        if waiting then apply(unpack(waiting, 1, waiting.n)) end
    end
    local function look()
        asked = false
        if not waiting then return end
        local left = free - GetTimePreciseSec()
        if left <= 0 then finish() else asked = true; ns.After(left, look) end
    end
    return function(...)
        if GetTimePreciseSec() >= free then return apply(...) end
        waiting = { n = select("#", ...), ... }
        if not asked then asked = true; ns.After(free - GetTimePreciseSec(), look) end
    end, finish
end
