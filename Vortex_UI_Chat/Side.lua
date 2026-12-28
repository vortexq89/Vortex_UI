local _, ns = ...
local Skin, W, Style = ns.Skin, ns.Widgets, ns.Style
local M = ns:GetModule("Chat")

--[[ The game's buttons beside the chat (friends, channels, voice, the menu): the same flat tile as the menu row, with a glyph of
    ours where the game's yellow picture was. Their clicks, flashes, counts and tooltips stay the game's. ]]
local GLYPH = { ChatFrameMenuButton = "talk", QuickJoinToastButton = "friends" } -- (the voice buttons change their picture: it stays, grey)
M.SIDE = { "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton", "ChatFrameToggleVoiceDeafenButton",
    "ChatFrameToggleVoiceMuteButton" }
local ART = { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }
local tiles = setmetatable({}, { __mode = "k" })
local EDGE = Style.Border()

local function look(b)
    local t = tiles[b]
    if not (t and t:IsShown()) then return end
    local token = t.hover and "accent.primary" or "text.secondary"
    W.Color(t.bg, "bg.raised", t.hover and 1 or 0.85)
    Skin:SetBorderColor(t, t.hover and "accent.primary" or "border.black")
    if t.glyph then ns.Icons:Tint(t.glyph, token) end
    if b.Icon and b.Icon.SetDesaturated then
        b.Icon:SetDesaturated(true)
        b.Icon:SetVertexColor(ns.Theme:Color(t.hover and "accent.primary" or "text.primary"))
    end
end

local function tileOf(b, glyph)
    local t = CreateFrame("Frame", nil, b)
    t:SetPoint("TOPLEFT", 3, -3); t:SetPoint("BOTTOMRIGHT", -3, 3)
    t:SetFrameLevel(math.max(0, b:GetFrameLevel() - 1))
    t.bg = W.Texture(t, "BACKGROUND", 0)
    t.bg:SetAllPoints()
    Skin:Clip(t, t.bg, true)
    Skin:BorderSpec(t, EDGE)
    if glyph then
        t.glyph = W.Icon(t, glyph, 14, "text.secondary", "ARTWORK")
        t.glyph:SetPoint("CENTER", 0, b.FriendCount and 4 or 0) -- (the count stands under it)
    end
    ns.HookScript(b, "OnEnter", function() t.hover = true; look(b) end)
    ns.HookScript(b, "OnLeave", function() t.hover = false; look(b) end)
    tiles[b] = t
    Skin:Register(b, look)
    return t
end

function M.DressSide(b, glyph, on)
    if not (b and b.CreateTexture) then return end
    if not on and not tiles[b] then return end
    local t = tiles[b] or tileOf(b, glyph)
    t:SetShown(on)
    for _, get in ipairs(ART) do
        local tex = b[get] and b[get](b)
        if tex then if on then Skin:KeepHidden(tex) else Skin:Restore(tex) end end
    end
    if b.FriendsButton then if on then Skin:KeepHidden(b.FriendsButton) else Skin:Restore(b.FriendsButton) end end
    if b.FriendCount then
        if on then Skin:Text(b.FriendCount, "small", "text.primary", 12) else Skin:Restore(b.FriendCount) end
    end
    if on then look(b)
    elseif b.Icon and b.Icon.SetDesaturated then b.Icon:SetDesaturated(false); b.Icon:SetVertexColor(1, 1, 1) end
end

function M:DressSideButtons(on)
    for _, name in ipairs(self.SIDE) do M.DressSide(_G[name], GLYPH[name], on and self.db.skinWindows and true or false) end
end
