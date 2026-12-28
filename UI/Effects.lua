local _, ns = ...

--[[ ns.Effects — how much moves on the game screen (General > Effects): "off", "subtle" or "full".
    Off, and Reduce motion, leave every glow standing still and light no flame. Subtle is the calm look: glows move, flames burn
    low and rest while you fight. Full burns higher and stays lit in a fight. Everything that moves is one of the game's own
    animations, started when something is shown: no script of Vortex runs while it plays.
      Effects.Level()            "off" | "subtle" | "full"
      Effects.Still()            nothing may move
      Effects.OnChange(fn)       fn() whenever the level may have changed ]]
local E = {}
ns.Effects = E
E.LEVELS = { "off", "subtle", "full" }

function E.Level()
    local s = ns.Theme.settings
    if s.reduceMotion or s.effects == "off" then return "off" end
    return s.effects == "full" and "full" or "subtle"
end
function E.Still() return E.Level() == "off" end
function E.Full() return E.Level() == "full" end

local listeners = {}
function E.OnChange(fn) listeners[#listeners + 1] = fn end

local last
local function changed()
    local now = E.Level()
    if now == last then return end
    last = now
    for _, fn in ipairs(listeners) do ns.SafeCall(fn) end
end
ns.Events:Listen("VUI_THEME_CHANGED", E, changed)
ns.Events:Listen("VUI_SETTING_CHANGED", E, function(_, _, key, path)
    if key == "General" and (path == "theme.effects" or path == "theme.reduceMotion") then changed() end
end)
