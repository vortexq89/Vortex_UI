local _, ns = ...

--[[ ns.Spread(fn, ...) — work that can wait a moment: windows dressed before anybody opened them, lists read ahead.
    Jobs run in the order they came, a few milliseconds of them per frame, so a hundred of them never add up to one long
    frame. Not in a fight and not before the world is there. A job must not mind that what it prepares was needed
    earlier and done by then. ns.Perf times each one under the file that handed it in. ]]
local ENOUGH = 3 -- ms per frame

local jobs, first, last = {}, 1, 0
local driver = CreateFrame("Frame")
driver:Hide()

local function work()
    local from = GetTimePreciseSec()
    while first <= last and (GetTimePreciseSec() - from) * 1000 < ENOUGH do
        local job = jobs[first]
        jobs[first] = nil
        first = first + 1
        ns.Perf.Call(job.where, "spread", job.fn, unpack(job, 1, job.n))
    end
    if first > last then first, last = 1, 0; driver:Hide() end
end

ns.OnUpdate(driver, function() if not InCombatLockdown() then work() end end)

function ns.Spread(fn, ...)
    last = last + 1
    jobs[last] = { where = ns.Perf.Site(), fn = fn, n = select("#", ...), ... }
    if IsPlayerInWorld() then driver:Show() end
end
ns.Events:On("PLAYER_ENTERING_WORLD", driver, function() if first <= last then driver:Show() end end)

-- Everything that waits, now (tests, and the settings window before it measures).
function ns.SpreadAll()
    while first <= last do work() end
end
