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
    came with the addon's own files. ]]
local Lazy = { text = {}, args = {} }
ns.Lazy = Lazy

function Lazy:Text(unit, text, ...)
    self.text[unit], self.args[unit] = text, { n = select("#", ...), ... }
end

local function run(unit, text, args)
    local chunk, problem = loadstring(text, "@Interface/AddOns/" .. unit)
    if not chunk then error(problem, 0) end
    chunk(unpack(args, 1, args.n))
end

-- Runs a unit that is still waiting; an error in it goes to the error handler, once. -> whether it ran now
function Lazy:Need(unit)
    local text, args = self.text[unit], self.args[unit]
    if not text then return false end
    self.text[unit], self.args[unit] = nil, nil
    return (ns.Perf.Call(nil, "compile " .. unit:gsub("^[^/]+/", ""), run, unit, text, args))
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
