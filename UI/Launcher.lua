local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin

--[[ The settings window lives in a separate load-on-demand addon, Vortex_UI_Options, so its pages, previews
    and option schemas cost nothing until you open it. This file stays in Vortex_UI: it owns ns.Config's
    front door (Toggle / Show / ResetPosition load the window first, then the real methods take over the same
    table), the landing page in Options → AddOns, the Addon Compartment entry and the first-install picker.
    Vortex_UI_Options reaches this addon's namespace through a global that exists only while it loads. ]]
local OPTIONS = "Vortex_UI_Options"
local Config = ns.Config or {}
ns.Config = Config
local Launcher = {}
ns.Launcher = Launcher

-- Version strings of Vortex_UI and Vortex_UI_Options (nil when the options folder is missing).
function Launcher:Versions()
    return C_AddOns.GetAddOnMetadata("Vortex_UI", "Version"), C_AddOns.GetAddOnMetadata(OPTIONS, "Version")
end

-- Loads the settings addon once; true when the real window code is in place.
function Launcher:Load()
    if Config.loaded then return true end
    if self.failed then return false end
    local reason
    VortexUI_Bridge = ns
    local ok, loaded, why = ns.Perf.Call(nil, "load the settings", C_AddOns.LoadAddOn, OPTIONS)
    VortexUI_Bridge = nil
    if ok and loaded and Config.loaded then
        -- Updating only one of the two folders leaves the window out of step with the addon: say so once.
        local mine, theirs = Launcher:Versions()
        if theirs and mine ~= theirs then ns:Print(L.OPTIONS_VERSION_MISMATCH, theirs, mine) end
        return true
    end
    reason = (ok and (why and _G["ADDON_" .. why] or why)) or loaded
    self.failed = true
    ns:Print(L.OPTIONS_MISSING, tostring(reason or OPTIONS))
    return false
end

--[[ Front-door methods; Vortex_UI_Options' Window.lua replaces them on the same table.

    The first opening takes three frames, so that none of them is long (one frame of 100 ms before; the performance log, 2.17.3):
    the code is loaded in the frame of the click, the window is built in the next, and what was asked for (a page, the setup)
    is done in the third. For those two frames the door stays in front of the real methods and keeps what is asked in its order.
    Find (of a setting, not of a page) and ResetPosition answer at once, and so does everything after Launcher:Now(),
    for a caller that needs what Show returns. ]]
local DOOR = { "Toggle", "Show", "ShowSetup", "ShowShare", "ShowImport", "Find", "ResetPosition" }
local WAITS = { Toggle = true, Show = true, ShowSetup = true, ShowShare = true, ShowImport = true }
local fronts = {}
local held, asked -- the real methods while the door is in front of them, and the calls that wait
Launcher.staged = true -- (false: everything in the frame of the click, as the tests of the window ask for it)

local function open()
    local calls = asked
    for name, real in pairs(held) do Config[name] = real end
    held, asked = nil, nil
    for _, c in ipairs(calls) do ns.SafeCall(Config[c.name], Config, unpack(c, 1, c.n)) end
end
local function build()
    if not asked then return end
    ns.SafeCall(Config.Build, Config)
    ns.After(0, function() if asked then open() end end)
end

-- Loads the settings and finishes an opening that is under way. -> whether the real methods are in place
function Launcher:Now()
    if not self:Load() then return false end
    if asked then open() end
    return true
end

for _, name in ipairs(DOOR) do
    local function front(self, ...)
        if asked then
            if WAITS[name] then
                asked[#asked + 1] = { name = name, n = select("#", ...), ... }
                return
            end
            open()
            return Config[name](self, ...)
        end
        if not Launcher:Load() or Config[name] == front then return end
        local call = { name = name, n = select("#", ...), ... }
        local page = name == "Find" and Config:PageNamed((...)) -- ("/vortex plugins": there is such a page, and it may wait)
        if page then call = { name = "Show", n = 1, page } end
        if not (Launcher.staged and WAITS[call.name]) then return Config[name](self, ...) end
        held = {}
        for _, other in ipairs(DOOR) do held[other], Config[other] = Config[other], fronts[other] end
        asked = { call }
        ns.After(0, build)
        if page then return true end
    end
    fronts[name] = front
    Config[name] = front
end

---------------------------------------------------------------- Blizzard integration
local function openFromSettings()
    if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    Config:Show()
end

local function buildLanding()
    local f = CreateFrame("Frame")
    f.bg = W.Texture(f, "BACKGROUND")
    f.bg:SetPoint("TOPLEFT", 0, -4); f.bg:SetPoint("BOTTOMRIGHT", -4, 4)
    f.emblem = W.Texture(f, "BORDER", 0)
    f.emblem:SetSize(300, 300)
    ns.Icons:Brand(f.emblem, "emblem", 300)
    ns.EmblemFX:Attach(f.emblem, 300)
    f.emblem:SetPoint("BOTTOMRIGHT", 40, -40)
    f.logo = W.Texture(f, "ARTWORK", 0)
    f.logo:SetSize(384, 96)
    ns.Icons:Brand(f.logo, "logo", 384)
    f.logo:SetPoint("TOPLEFT", 16, -24)
    f.text = W.Text(f, "body", "text.secondary")
    f.text:SetWordWrap(true)
    f.text:SetPoint("TOPLEFT", 36, -130)
    f.text:SetWidth(420)
    f.text:SetText(L.SETTINGS_LANDING)
    f.open = W:Button(f, L.OPEN_CONFIG, "primary", "cat-vortex", 200)
    f.open:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -20)
    f.open.onClick = openFromSettings
    f.hint = W.Text(f, "small", "text.muted")
    f.hint:SetPoint("TOPLEFT", f.open, "BOTTOMLEFT", 0, -12)
    f.hint:SetText(L.SETTINGS_LANDING_HINT)
    Skin:Register(f, function(self)
        W.Color(self.bg, "bg.base")
        W.Color(self.emblem, "accent.primary", 0.08)
        Skin:Text(self.text, "body", "text.secondary", 13)
        Skin:Text(self.hint, "small", "text.muted")
    end)
    return f
end

function Config:RegisterBlizzard()
    local category = Settings.RegisterCanvasLayoutCategory(buildLanding(), ns.title)
    Settings.RegisterAddOnCategory(category)
    self.settingsCategory = category

    if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
        -- Our own table: the compartment reads .text each time it builds its menu (SetCompartmentBadge).
        self.compartment = {
            text = ns.title,
            icon = ns.Icons.EMBLEM_SMALL,
            notCheckable = true,
            func = function(_, input)
                local bugs = ns:GetModule("Bugs")
                if input and input.buttonName == "RightButton" and bugs and bugs:IsEnabled() then
                    bugs:OpenViewer()
                else
                    Config:Toggle()
                end
            end,
            funcOnEnter = function(button)
                W.ShowTooltip(button, ns.Icons:Markup("cat-vortex", 14, "accent.primary") .. " " .. ns.title, L.COMPARTMENT_TIP)
            end,
            funcOnLeave = function() W.HideTooltip() end,
        }
        AddonCompartmentFrame:RegisterAddon(self.compartment)
        self:SetCompartmentBadge(self.compartmentBadge)
    end
end

-- Extra text after the title in the compartment menu (the Bugs module's error count); nil clears it.
function Config:SetCompartmentBadge(text)
    self.compartmentBadge = text
    if self.compartment then self.compartment.text = text and (ns.title .. "  " .. text) or ns.title end
end

function Config:OpenBlizzardSettings()
    if self.settingsCategory then Settings.OpenToCategory(self.settingsCategory:GetID()) end
end

---------------------------------------------------------------- the setup: on a first install, and where a reload or a crash cut it off
ns.Events:On("PLAYER_LOGIN", Launcher, function()
    local ui = ns.DB.sv.global.ui
    if not ui.setup and (not ns.DB.fresh or ui.setupDone) then return end
    ns.After(4, function() ns.Combat:Run("setup", function() ns.SafeCall(Config.ShowSetup, Config) end) end)
end)
