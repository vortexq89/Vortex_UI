local _, ns = ...

--[[ ns.Lazy — code that is read as text and compiled when it is first needed.

    Opening the settings compiled every page of settings, and a visit looks at two or three of them: the thirty pages were
    nearly half of what loading the window cost (60 to 80 ms in one frame; the performance log, 2.12 to 2.17). Reading the
    same code as one long string is several times cheaper than compiling it.

    The files between "# lazy" and "# lazy end" of a TOC are such units. In the packages (tools/package.py) a unit's file holds
    its code as text and hands it to Lazy:Text, and Lazy:Need compiles and runs it once, with the arguments the file itself was
    given. In a checkout from git the same files run like any other, nothing is handed over and Need finds nothing to do.

    A unit is named by its path from the AddOns folder ("Vortex_UI_Options/Options/Tooltip.lua"). Errors and timings show
    that name, with the line numbers of the file in the repository.

    ns.options[key] asks for "Vortex_UI_Options/Options/<key>.lua" by itself, so nobody who reads a page's settings has to
    know of this; the search reads the pages one by one after the window opened (Config/Search.lua), which compiles the rest
    a few milliseconds at a time. loadstring is called here and nowhere else (tools/check_api.py), and only on text that
    came with the addon's own files.

    The setup, the window of a shared code and the boss list are units too (Vortex_UI_Options/Config/OnDemand.lua): Together,
    Behind and Method below are what lets several files be one unit, and what lets others reach a unit by what it defines. ]]
local Lazy = { text = {}, args = {}, sets = {}, doors = {} }
ns.Lazy = Lazy

function Lazy:Text(unit, text, ...)
    self.text[unit], self.args[unit] = text, { n = select("#", ...), ... }
end

local function run(unit, text, args)
    local chunk, problem = loadstring(text, "@Interface/AddOns/" .. unit)
    if not chunk then error(problem, 0) end
    chunk(unpack(args, 1, args.n))
end

local function need(unit)
    local text, args = Lazy.text[unit], Lazy.args[unit]
    if not text then return false end
    Lazy.text[unit], Lazy.args[unit] = nil, nil
    return (ns.Perf.Call(nil, "compile " .. unit:gsub("^[^/]+/", ""), run, unit, text, args))
end

-- Runs a unit that is still waiting, and with it the units it belongs to (Lazy:Together), in their order; an error in one
-- goes to the error handler, once. -> whether something ran now
function Lazy:Need(unit)
    local set = self.sets[unit]
    local doors = self.doors[set or unit]
    local was = {}
    for i, door in ipairs(doors or was) do -- (a unit is about to define these methods: see Lazy:Method)
        was[i] = rawget(door.owner, door.name)
        door.owner[door.name] = nil
    end
    local ran = false
    for _, one in ipairs(set or { unit }) do ran = need(one) or ran end
    for i, door in ipairs(doors or was) do
        local made = rawget(door.owner, door.name)
        if made == nil then -- nothing to run (from git the file ran long ago): what stood there is the method
            door.owner[door.name] = was[i]
            if was[i] ~= door.first then door.real = was[i] end
        else
            door.real = made
            if was[i] ~= door.first then door.owner[door.name] = was[i] end
        end
    end
    self.doors[set or unit] = nil
    return ran
end

--[[ Units that are one piece of work in several files (the setup: four of them, each building on the one before).
    Asking for any of them runs them all, in the order given here, which is their order in the TOC. ]]
function Lazy:Together(units)
    for _, unit in ipairs(units) do self.sets[unit] = units end
    return units
end

--[[ What lazy units leave on a table others read (Config.Setup, Opt.BossBrowser): the first time one of these keys is
    asked of the owner and is not there, the unit is run. rawget(owner, key) asks without running anything. ]]
local behind = setmetatable({}, { __mode = "k" })
function Lazy:Behind(owner, unit, ...)
    local keys = behind[owner]
    if not keys then
        keys = {}
        behind[owner] = keys
        setmetatable(owner, { __index = function(t, key)
            local from = keys[key]
            if from and Lazy:Need(from) then return rawget(t, key) end
        end })
    end
    for i = 1, select("#", ...) do keys[(select(i, ...))] = unit end
end

--[[ A method that lazy units define (Config:ShowSetup): until then owner[name] is a stand-in that runs the unit at the
    first call and hands over. Whoever put a method of their own in its place meanwhile keeps it there, and the stand-in
    goes on working for whoever kept it (the front door of UI/Launcher.lua does). Call this after Lazy:Together. ]]
function Lazy:Method(owner, name, unit)
    local door = { owner = owner, name = name }
    function door.first(...)
        Lazy:Need(unit)
        if door.real then return door.real(...) end
    end
    local key = self.sets[unit] or unit
    self.doors[key] = self.doors[key] or {}
    table.insert(self.doors[key], door)
    owner[name] = door.first
end

-- How many units are still waiting.
function Lazy:Waiting()
    local n = 0
    for _ in pairs(self.text) do n = n + 1 end
    return n
end

local OPTIONS = "Vortex_UI_Options/Options/%s.lua"
setmetatable(ns.options, { __index = function(options, key)
    if type(key) == "string" and Lazy:Need(OPTIONS:format(key)) then return rawget(options, key) end
end })
