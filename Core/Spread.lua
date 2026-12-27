local _, ns = ...

--[[ ns.Spread(fn, ...) — work that can wait a moment: windows dressed before anybody opened them, lists read ahead.
    Jobs run in the order they came, a few milliseconds of them per frame, so a hundred of them never add up to one long
    frame. Not in a fight and not before the world is there. A job must not mind that what it prepares was needed
    earlier and done by then. ns.Perf times each one under the file that handed it in, and with the name of the frame it
    is about. A long job says ns.Pause() where it can be left and taken up again: the rest follows in the next frames. ]]
local ENOUGH = 3 -- ms per frame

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

ns.OnUpdate(driver, function() if not InCombatLockdown() then work() end end)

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
    while first <= last do work() end
end
