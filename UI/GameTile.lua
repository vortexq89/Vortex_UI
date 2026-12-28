local _, ns = ...
local Skin, W, Style = ns.Skin, ns.Widgets, ns.Style

--[[ A small button of the game's as a flat tile: its own pictures go out of sight, a ground and a line of ours come behind it, and one
    glyph stands in the middle. The accent comes with the pointer. Click, tooltip, flash and count stay the game's, and nothing of the
    button is moved or sized.
    ns.GameTile(button, on, {
        glyph = "mail", size = 14, y = 0,     the picture, or none
        art = { region, … },                 the game's pictures that make way (the four of a Button are found by themselves)
        kept = region,                        one of the game's that stays, in grey: a picture that changes with what it says
        inset = 3, }) ]]
local STATES = { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }
local tiles = setmetatable({}, { __mode = "k" })
local EDGE = Style.Border()

local function look(b)
    local t = tiles[b]
    if not (t and t:IsShown()) then return end
    W.Color(t.bg, "bg.raised", t.hover and 1 or 0.85)
    Skin:SetBorderColor(t, t.hover and "accent.primary" or "border.black")
    if t.glyph then ns.Icons:Tint(t.glyph, t.hover and "accent.primary" or "text.secondary") end
    if t.kept and t.kept.SetDesaturated then
        t.kept:SetDesaturated(true)
        t.kept:SetVertexColor(ns.Theme:Color(t.hover and "accent.primary" or "text.primary"))
    end
end

local function build(b, o)
    local t, inset = CreateFrame("Frame", nil, b), o.inset or 3
    t.isVortex = true
    t:SetPoint("TOPLEFT", inset, -inset); t:SetPoint("BOTTOMRIGHT", -inset, inset)
    t:SetFrameLevel(math.max(0, b:GetFrameLevel() - 1))
    t.bg = W.Texture(t, "BACKGROUND", 0)
    t.bg:SetAllPoints()
    Skin:Clip(t, t.bg, true)
    Skin:BorderSpec(t, EDGE)
    if o.glyph then
        t.glyph = W.Icon(t, o.glyph, o.size or 14, "text.secondary", "ARTWORK")
        t.glyph:SetPoint("CENTER", 0, o.y or 0)
    end
    if b.HookScript then
        ns.HookScript(b, "OnEnter", function() t.hover = true; look(b) end)
        ns.HookScript(b, "OnLeave", function() t.hover = false; look(b) end)
    end
    tiles[b] = t
    Skin:Register(b, look)
    return t
end

function ns.GameTile(b, on, o)
    if not (b and b.CreateTexture) then return nil end
    local t = tiles[b]
    if not on and not t then return nil end
    o = o or {}
    t = t or build(b, o)
    t.kept = o.kept or t.kept
    t:SetShown(on)
    for _, get in ipairs(STATES) do
        local tex = b[get] and b[get](b)
        if tex then if on then Skin:KeepHidden(tex) else Skin:Restore(tex) end end
    end
    for _, r in ipairs(o.art or {}) do if on then Skin:KeepHidden(r) else Skin:Restore(r) end end
    if on then look(b)
    elseif t.kept and t.kept.SetDesaturated then t.kept:SetDesaturated(false); t.kept:SetVertexColor(1, 1, 1) end
    return t
end
