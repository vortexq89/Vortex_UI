local _, ns = ...
local Skin = ns.Skin
local M = ns.modules.Skins

--[[ The game's help bubbles ("You can now choose a new specialization"): yellow boxes with a glow around them. Here a dark panel with
    the accent's line and an arrow of the same colour. The game makes, places and sizes them; only colours change, after it has
    shown one, so its own measuring stays as it is. ]]
local GLOW = { "GlowTopLeft", "GlowTopRight", "GlowBottomLeft", "GlowBottomRight", "GlowTop", "GlowBottom", "GlowLeft", "GlowRight" }
local dressed = setmetatable({}, { __mode = "k" })

function M.HelpTipLook(tip, on)
    if type(tip) ~= "table" or not tip.BG then return end
    if not on and not dressed[tip] then return end
    dressed[tip] = on or nil
    for _, key in ipairs(GLOW) do M.KeepHidden(tip[key], on) end
    if on then
        Skin:Gradient(tip.BG, "VERTICAL", "bg.base", "bg.raised", 0.97, 0.97)
        Skin:Border(tip, "accent.primary", 1)
    else
        tip.BG:SetGradient("VERTICAL", CreateColor(0.23, 0.19, 0, 1), CreateColor(0, 0, 0, 1)) -- (the template's own)
        Skin:Restore(tip)
    end
    local arrow = tip.Arrow
    if arrow and arrow.Arrow then
        arrow.Arrow:SetDesaturated(on)
        if on then Skin:TintRegion(arrow.Arrow, ns.Theme:Color("accent.primary")) else Skin:Restore(arrow.Arrow) end
        M.KeepHidden(arrow.Glow, on)
    end
    local close = tip.CloseButton
    if close then
        M.KeepHidden(close.Texture, on)
        M.CloseButton(close, on)
    end
    if tip.OkayButton then M.SkinPopupButton(tip.OkayButton, "primary", on) end
end

function M:SkinHelpTips()
    local pool = HelpTip and HelpTip.framePool
    if not (pool and pool.EnumerateActive) then return end
    local on = self:IsEnabled() and self.db.helpTips and true or false
    for tip in pool:EnumerateActive() do M.HelpTipLook(tip, on) end
end

function M:SetupHelpTips()
    if self.helpTipsHooked or not (HelpTip and HelpTip.Show) then return end
    self.helpTipsHooked = true
    ns.Hook(HelpTip, "Show", function() M:SkinHelpTips() end)
    self:SkinHelpTips()
end

M.SETUPS[#M.SETUPS + 1] = "SetupHelpTips"
M.RESKINS[#M.RESKINS + 1] = "SkinHelpTips"
