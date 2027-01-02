local _, ns = ...
local Config, Lazy = ns.Config, ns.Lazy

--[[ The parts of the settings that most visits never open, as lazy units (Core/Lazy.lua): the setup (four files, a fifth
    of the window's code), the window that shows a shared code, the boss list of the Boss Mods page, and the built-in pages
    a visit seldom reaches (Vortex Studio, profiles, the six pages of looks, diagnostics, about, plugins, social). Their files stand
    between "# lazy" and "# lazy end" in the TOC, after this one, and are compiled when somebody asks for what they
    define: the method that opens them, the table they leave on Config or ns.Opt, or the page itself (Config:LaterPage:
    the name and icon of a page are written here a second time, and "pages that wait" in the tests holds the two
    together). From git the files run like any other and replace what is set up here. ]]
local HERE = "Vortex_UI_Options/Config/"
local setup = Lazy:Together({ HERE .. "SetupScreen.lua", HERE .. "SetupChoices.lua", HERE .. "SetupParts.lua", HERE .. "Setup.lua" })

Lazy:Method(Config, "ShowSetup", setup[1])
Lazy:Behind(Config, setup[1], "Setup", "SetupScreen", "SETUP_PARTS", "SETUP_NEW", "SETUP_FEATURES", "PartRows")
Lazy:Method(Config, "ShowShare", HERE .. "ShareWindow.lua")
Lazy:Behind(ns.Opt, HERE .. "BossBrowser.lua", "BossBrowser", "BossPick", "LearnedTimes")

-- { unit, { page key, label, icon }, ... }
for _, unit in ipairs({
    { "Studio.lua", { "studio", "STUDIO", "editmode" } },
    { "Profiles.lua", { "profiles", "PROFILES", "profiles" } },
    { "Appearance.lua", { "appearance", "APPEARANCE_THEMES", "theme" }, { "colors", "APPEARANCE_COLORS", "palette" },
        { "glows", "APPEARANCE_GLOWS", "theme" }, { "sounds", "APPEARANCE_SOUNDS", "sound" },
        { "fonts", "APPEARANCE_FONTS", "fonts" }, { "textures", "APPEARANCE_TEXTURES", "textures" } },
    { "Social.lua", { "social", "SOCIAL", "user" } },
    { "Diagnostics.lua", { "diagnostics", "DIAGNOSTICS", "diagnostics" } },
    { "About.lua", { "about", "ABOUT", "about" } },
    { "Plugins.lua", { "plugins", "PLUGINS", "addon" } },
}) do
    for i = 2, #unit do Config:LaterPage(unit[i][1], HERE .. unit[1], unit[i][2], unit[i][3]) end
end
Lazy:Method(Config, "ShowImport", HERE .. "Profiles.lua")
Lazy:Behind(Config, HERE .. "Profiles.lua", "Import")
Lazy:Behind(Config, HERE .. "Appearance.lua", "GlowRows", "MirrorCollect", "MirrorApplyAll", "IsGlow")
Lazy:Behind(Config, HERE .. "Diagnostics.lua", "DiagReport")
Lazy:Behind(Config, HERE .. "About.lua", "TurnOffVortex")
Lazy:Behind(Config, HERE .. "Plugins.lua", "placeholderSchema")
Lazy:Behind(Config, HERE .. "Studio.lua", "Studio")

-- The pages that get a Vortex Studio button in their header. Studio.Has says the same once the Studio is compiled; asking it
-- for every page that opens would compile the Studio with the first of them.
local STUDIO = { UnitFrames = true, NamePlates = true, GroupFrames = true, CastBars = true, ActionBars = true }
function Config.HasStudio(module)
    local m = STUDIO[module] and ns.modules[module]
    return (m and not m.placeholder) == true
end
