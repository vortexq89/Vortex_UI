local _, ns = ...

--[[ Public plugin API (docs/PLUGIN_API.md). The ONE global Vortex exposes for other addons: `VortexUI`.
    Stable contract, versioned by API_MAJOR (breaking change) and API_MINOR (additions). Everything a plugin needs
    goes through these functions; the internal namespace is not part of the contract.
    Plugins are ordinary Vortex modules: they get saved settings in the active profile, live on/off from the
    module list, a settings page in the v4 Flow layout, Layout-mode movers and the theme. ]]

-- 1.1: art kit theme API; 1.2: v8.1 slots (DressArt, ArtEnabled), GetState, On returns ok; 1.3: controls, SkinWindow, RegisterBlock,
-- RegisterTheme, GetPrice, Notice
local API_MAJOR, API_MINOR = 1, 3
local api = {}

api.API_MAJOR, api.API_MINOR = API_MAJOR, API_MINOR

function api:GetVersion() return ns.version, API_MAJOR, API_MINOR end

-- True when this Vortex provides at least major.minor of the API (same major only).
function api:Supports(major, minor)
    return major == API_MAJOR and (minor or 0) <= API_MINOR
end

-- keys Vortex keeps for its own plugins (current and planned)
local RESERVED = { Raid = true, Cooldowns = true, Reminders = true, Toast = true, Quickdraw = true, Macros = true,
    MythicPlus = true, Movers = true, General = true, Profiles = true }

local function check(cond, msg) if not cond then error("VortexUI: " .. msg, 3) end end

-- Register a plugin. key: unique "Vendor_Name" string. def: { label, desc, category ("system" | "interface" |
-- "combat" | "social" | "utility"), order, icon, defaults, OnInitialize, OnEnable, OnDisable, Refresh,
-- apiMajor }. Labels may be plain text (missing locale keys show as written). Returns the module object:
-- module.db is the plugin's saved table once the profile is loaded (module:IsEnabled(), module:Refresh()).
function api:RegisterPlugin(key, def)
    check(type(key) == "string" and key:match("^[%w_]+$"), "plugin key must be letters, digits and _")
    check(type(def) == "table", "plugin definition must be a table")
    check(def.apiMajor == nil or def.apiMajor == API_MAJOR, ("plugin %s needs API %s, this Vortex has %d"):format(key,
        tostring(def.apiMajor), API_MAJOR))
    check(not ns.modules[key], "plugin key already used: " .. key)
    -- third-party keys are namespaced ("Vendor_Name"), so a later Vortex plugin key can never be taken over
    check(key:find("_", 2, true) and not key:find("^Vortex") and not (ns.Plugins and ns.Plugins.byKey[key])
        and not RESERVED[key], "plugin key must be Vendor_Name and not a Vortex key: " .. key)
    local copy = {} -- the module is a copy: one def table registered twice must not share state
    for k, v in pairs(def) do copy[k] = v end
    def = copy
    def.thirdParty = true
    def.label, def.desc = def.label or key, def.desc or ""
    def.icon = def.icon or "general"
    local m = ns:NewModule(key, def)
    -- Registered after Vortex loaded its profile: bind, initialize and (after login) enable now.
    if ns.DB.profile then -- NewModule already bound it
        if m.OnInitialize and not ns.SafeCall(m.OnInitialize, m) then m.state = "errored" end
        if IsLoggedIn() and m.state ~= "errored" and m:ShouldEnable() then m:Enable() end
    end
    return m
end

function api:GetPlugin(key)
    local m = ns.modules[key]
    return m and m.thirdParty and m or nil
end

-- A plugin's lifecycle state ("disabled" | "enabled" | "errored" ...) and, for a built-in plugin, why it did not load.
-- Watch VUI_MODULE_STATE (Listen) to see it change.
function api:GetState(key)
    local m = ns.modules[key]
    if not m then return nil end
    local p = ns.Plugins and ns.Plugins.byKey[key]
    return m.state, p and p.reason or m.lastError
end

-- Settings page rows (same schema as Vortex's own pages: header, toggle, range, select, color, texture, input,
-- button, description; `key` is a dotted path into module.db). Every change calls module:Refresh() live.
function api:RegisterSettings(key, rows)
    check(ns.modules[key], "register the plugin before its settings: " .. tostring(key))
    check(type(rows) == "table", "settings rows must be a table")
    ns:RegisterOptions(key, rows)
end

-- Layout-mode mover. store = { get = fn -> { point, x, y }, set = fn(v), apply = fn(), reset = fn() } (all optional;
-- without a store Vortex saves the position itself).
-- Movers off or not loaded yet: the registration is queued and replayed when it loads (returns false meanwhile).
local pendingMovers = {}
local function liveMovers()
    local m = ns:GetModule("Movers")
    return m and not m.placeholder and m.Register and m or nil
end
function api:RegisterMover(key, frame, label, store)
    check(frame and frame.GetObjectType, "mover needs a frame")
    local movers = liveMovers()
    if movers then movers:Register(key, frame, label, store) return true end
    pendingMovers[key] = { frame, label, store }
    return false
end
ns.Events:Listen("VUI_MODULE_STATE", pendingMovers, function()
    local movers = next(pendingMovers) and liveMovers()
    if not movers then return end
    for key, v in pairs(pendingMovers) do movers:Register(key, v[1], v[2], v[3]); pendingMovers[key] = nil end
end)

---------------------------------------------------------------- theme and fonts
-- Colour of a theme token ("accent.primary", "text.primary", "text.secondary", "bg.base", "bg.raised",
-- "bg.sunken", "border.subtle", "state.success", "state.danger"): r, g, b, a.
function api:Color(token) return ns.Theme:Color(token) end
-- Font file, size, flags of a role ("title", "heading", "body", "desc", "number", "small", "unit", "combat").
function api:Font(role)
    local r = ns.Theme.fontRoles[role] or ns.Theme.fontRoles.body
    return ns.Media:Font(r.font), r.size, r.flags
end
function api:BarTexture() return ns.Theme:Bar() end
-- Themed font string / panel; both re-theme themselves on theme changes.
function api:CreateText(parent, role, token, justify) return ns.Widgets.Text(parent, role, token, justify) end
function api:StylePanel(frame, style) -- style: "base" | "raised" | "sunken"
    ns.Skin:Register(frame, function(f) ns.Skin:Panel(f, style or "base", { border = "border.subtle" }) end)
end
-- Run fn(frame) now and on every theme or font change.
function api:OnTheme(frame, fn) ns.Skin:Register(frame, fn) end

---------------------------------------------------------------- controls (1.3)
-- Vortex's own controls. Each has :SetValue(v), .value and calls onChange(value) when the player changes it. variant of a button:
-- "primary" | "secondary" | "danger".
local function wire(w, value, onChange)
    if value ~= nil then w:SetValue(value) end
    if onChange then w.onChange = function(_, v) ns.SafeCall(onChange, v) end end
    return w
end
function api:CreateButton(parent, text, onClick, variant, width)
    local b = ns.Widgets:Button(parent, text, variant or "secondary", nil, width)
    b.onClick = function() if onClick then ns.SafeCall(onClick) end end
    return b
end
function api:CreateToggle(parent, value, onChange) return wire(ns.Widgets:Toggle(parent), value and true or false, onChange) end
function api:CreateSlider(parent, min, max, step, value, onChange)
    return wire(ns.Widgets:Slider(parent, min, max, step or 1), value or min, onChange)
end
-- items = { { value = …, label = "…" }, … }
function api:CreateDropdown(parent, items, value, onChange, width)
    check(type(items) == "table", "dropdown items must be a table")
    return wire(ns.Widgets:Dropdown(parent, items, nil, width), value, onChange)
end
function api:CreateInput(parent, width, placeholder, value, onChange)
    return wire(ns.Widgets:Input(parent, width or 160, placeholder), value or "", onChange)
end

---------------------------------------------------------------- windows of other addons (1.3)
-- An addon's own window in the look Vortex gives the game's windows: its frame, title, tabs, buttons, boxes and lists. dialog: a
-- small panel without a title strip. Needs the Skins plugin on; asked earlier, it happens when that comes on.
local waiting = {}
local function dress()
    local skins = ns:Loaded("Skins")
    if not (skins and skins:IsEnabled() and skins.SkinWindow) then return false end
    for frame, dialog in pairs(waiting) do
        waiting[frame] = nil
        ns.SafeCall(skins.SkinWindow, frame, dialog)
    end
    return true
end
function api:SkinWindow(frame, dialog)
    check(type(frame) == "table" and frame.GetObjectType, "SkinWindow needs a frame")
    waiting[frame] = dialog and true or false
    return dress()
end
ns.Events:Listen("VUI_MODULE_STATE", waiting, function(_, _, key) if key == "Skins" and next(waiting) then dress() end end)

---------------------------------------------------------------- the info bar (1.3)
-- A text for the info bar, beside Vortex's own; players pick it under Info bar > Shows. def = { name, icon = texture, get = function()
-- return text, unit end, click = function(frame, button), enter = function(frame), leave = function(frame) }.
-- Returns a function that asks for a redraw. (An addon with a LibDataBroker object shows up there by itself.)
local blocks = {}
local function placeBlocks()
    local bar = ns:Loaded("DataTexts")
    if not (bar and bar.AddBlock) then return end
    for name, def in pairs(blocks) do blocks[name] = nil; bar.AddBlock(name, def) end
end
function api:RegisterBlock(name, def)
    check(type(name) == "string" and name ~= "", "block needs a name")
    check(type(def) == "table" and type(def.get) == "function", "block needs a get function")
    local copy = {}
    for k, v in pairs(def) do copy[k] = v end
    blocks[name] = copy
    placeBlocks()
    return function()
        local bar = ns:Loaded("DataTexts")
        if bar and bar:IsEnabled() and bar.RedrawSoon then bar.RedrawSoon() end
    end
end
ns.Events:Listen("VUI_MODULE_STATE", blocks, function(_, _, key) if key == "DataTexts" then placeBlocks() end end)

---------------------------------------------------------------- themes (1.3)
-- A theme of its own beside Vortex's nine. key: "Vendor_Name"; def = { name, desc, primary, secondary, glow = "RRGGBB", corners = 0-11,
-- shape = "ROUND" | "CUT" | "SCOOP" | "BLADE", texture = a Vortex bar texture, border = a border style }. Register while your addon loads.
local HEX = "^%x%x%x%x%x%x$"
function api:RegisterTheme(key, def)
    check(type(key) == "string" and key:match("^[%w]+_[%w_]+$"), "theme key must be Vendor_Name")
    check(type(def) == "table" and type(def.name) == "string", "theme needs a name")
    for _, c in ipairs({ "primary", "secondary", "glow" }) do
        check(type(def[c]) == "string" and def[c]:match(HEX), "theme colour " .. c .. " must be RRGGBB")
    end
    check(def.shape == nil or def.shape == "ROUND" or def.shape == "CUT" or def.shape == "SCOOP" or def.shape == "BLADE", "theme shape")
    local presets = ns.Theme.presets
    for _, p in ipairs(presets) do check(p.key ~= key, "theme key already used: " .. key) end
    table.insert(presets, #presets - 1, { key = key, label = def.name, desc = def.desc or "", plugin = true, primary = def.primary,
        secondary = def.secondary, glow = def.glow, shape = def.shape,
        look = { preset = key, barTexture = def.texture or "Light", uiFont = "", unitFont = "", borderStyle = def.border or "vortex",
            corners = math.max(0, math.min(11, tonumber(def.corners) or 4)) } })
    if ns.Theme.settings.preset == key then ns.Theme:Apply() end -- (it was the one in use when the game closed)
end

---------------------------------------------------------------- prices and notices (1.3)
-- What one of an item costs in the auction house: copper, how many days old, what it usually costs; nil when Victonator is off or
-- never saw it. item: a link or an item number. Listen("VUI_PRICES") says when new ones came in.
function api:GetPrice(item)
    local m = ns:Loaded("Market")
    local e = m and m:IsEnabled() and m.Price(item)
    if e then return e.price, e.days, e.average end
end
-- A line in Vortex Scrolling Text, among the notices; false when that is off. icon: a texture.
function api:Notice(text, token, icon)
    check(type(text) == "string" and text ~= "", "Notice needs a text")
    local m = ns:Loaded("CombatText")
    return m and m:IsEnabled() and m.Notice(text, token or "text.primary", icon) or false
end

---------------------------------------------------------------- picture art (retired)
-- Vortex draws its look with Core/Skin.lua now, so there is no picture kit left to swap or paint. The 1.1 calls stay,
-- and do nothing, so a plugin written for them keeps loading; ArtEnabled() tells it to draw its own look.
local HANDLE = { Set = function() end, Clear = function() end, Remove = function() end }
function api:OverrideArt(owner, tokens)
    check(type(owner) == "string" and type(tokens) == "table", "OverrideArt(owner, tokens [, priority])")
    return HANDLE
end
function api:ArtToken() return nil end
function api:RegisterIcon() return false end
function api:SetModuleIcon() end
function api:PaintArt() return false end
function api:PaintIcon() return false end
function api:DressArt() return nil end
function api:ArtEnabled() return false end

---------------------------------------------------------------- events
-- Game events and Vortex messages ("VUI_THEME_CHANGED", "VUI_PROFILE_CHANGED", "VUI_MODULE_STATE",
-- "VUI_SETTING_CHANGED", "VUI_COMBAT_END"). owner: any table, used to unregister.
function api:On(event, owner, fn) return ns.Events:On(event, owner, fn) end
function api:Off(event, owner) ns.Events:Off(event, owner) end
function api:Listen(message, owner, fn) ns.Events:Listen(message, owner, fn) end
-- Run fn now, or as soon as combat ends (protected changes).
function api:AfterCombat(key, fn, ...) ns.Combat:Run(key, fn, ...) end
-- Secret values (12.x): true when v must only be passed to display widgets.
function api:IsSecret(v) return ns.Secret.IsSecret ~= nil and ns.Secret.IsSecret(v) or false end

function api:OpenSettings(key) if ns.Config and ns.Config.Show then ns.Config:Show(key) end end

-- Read-only from the outside: plugins cannot replace the API's functions.
VortexUI = setmetatable({}, {
    __index = api,
    __newindex = function() error("VortexUI is read-only", 2) end,
    __metatable = false,
})
ns.API = api
