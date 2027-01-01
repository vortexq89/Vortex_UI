local _, ns = ...
local Config, Lazy = ns.Config, ns.Lazy

--[[ The parts of the settings that most visits never open, as lazy units (Core/Lazy.lua): the setup (four files, a fifth
    of the window's code), the window that shows a shared code, and the boss list of the Boss Mods page. Their files stand
    between "# lazy" and "# lazy end" in the TOC, right after this one, and are compiled when somebody asks for what they
    define: the method that opens them, or the table they leave on Config or ns.Opt. From git the files run like any other
    and replace what is set up here. ]]
local HERE = "Vortex_UI_Options/Config/"
local setup = Lazy:Together({ HERE .. "SetupScreen.lua", HERE .. "SetupChoices.lua", HERE .. "SetupParts.lua", HERE .. "Setup.lua" })

Lazy:Method(Config, "ShowSetup", setup[1])
Lazy:Behind(Config, setup[1], "Setup", "SetupScreen", "SETUP_PARTS", "SETUP_NEW", "SETUP_FEATURES", "PartRows")
Lazy:Method(Config, "ShowShare", HERE .. "ShareWindow.lua")
Lazy:Behind(ns.Opt, HERE .. "BossBrowser.lua", "BossBrowser", "BossPick", "LearnedTimes")
