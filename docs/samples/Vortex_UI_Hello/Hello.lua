-- Sample Vortex UI plugin: a themed panel with a button and a slider, movable in Layout mode, a text for the info bar,
-- a theme of its own, and a settings page. Copy the folder, rename it and the keys, and change what you like.
local P = VortexUI
if not (P and P:Supports(1, 3)) then return end

P:RegisterTheme("Hello_Lagoon", { name = "Lagoon", desc = "The sample plugin's theme.", primary = "2ED9C3", secondary = "A8F5EA",
    glow = "0E8F9F", corners = 7, shape = "SCOOP" })

local waves = 0
local panel, text, redraw
local plugin = P:RegisterPlugin("Hello_Sample", {
    label = "Hello", desc = "Sample plugin: a themed greeting panel.", category = "utility", apiMajor = 1,
    defaults = { enabled = true, message = "Hello", width = 260 },
    OnEnable = function(self)
        if not panel then
            panel = CreateFrame("Frame", "VortexUIHelloPanel", UIParent)
            panel:SetPoint("CENTER", 0, 200)
            P:StylePanel(panel, "raised")
            text = P:CreateText(panel, "body", "text.primary", "CENTER")
            text:SetPoint("TOP", 0, -12)
            local wave = P:CreateButton(panel, "Wave", function()
                waves = waves + 1
                P:Notice("Hello!", "accent.primary")
                redraw()
            end, "primary", 100)
            wave:SetPoint("BOTTOM", 0, 12)
            P:RegisterMover("Hello_Sample", panel, "Hello")
        end
        panel:Show(); self:Refresh()
    end,
    OnDisable = function() if panel then panel:Hide() end end,
    Refresh = function(self)
        if not panel then return end
        panel:SetSize(self.db.width, 80)
        text:SetText(self.db.message .. ", " .. UnitName("player"))
    end,
})

redraw = P:RegisterBlock("Hello waves", {
    icon = "Interface\\Icons\\INV_Misc_Bell_01",
    get = function() return waves, "waves" end,
    click = function() P:OpenSettings("Hello_Sample") end,
})

P:RegisterSettings("Hello_Sample", {
    { type = "header", label = "Hello" },
    { type = "input", label = "Message", key = "message" },
    { type = "range", label = "Width", key = "width", min = 160, max = 400, step = 10 },
})
P:Listen("VUI_THEME_CHANGED", plugin, function() plugin:Refresh() end)
