local _, ns = ...
local Skin = ns.Skin
local M = ns:GetModule("Chat")

--[[ The game's buttons beside the chat (friends, channels, voice, the menu): the same flat tile as the menu row, with a glyph of
    ours where the game's yellow picture was. Their clicks, flashes, counts and tooltips stay the game's. ]]
local GLYPH = { ChatFrameMenuButton = "talk", QuickJoinToastButton = "friends" }
M.SIDE = { "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton", "ChatFrameToggleVoiceDeafenButton",
    "ChatFrameToggleVoiceMuteButton" }

function M.DressSide(b, glyph, on)
    if not (b and b.CreateTexture) then return end
    -- (the count stands under the picture; the voice buttons change theirs, so it stays, grey)
    local t = ns.GameTile(b, on, { glyph = glyph, y = b.FriendCount and 4 or 0, kept = b.Icon, art = { b.FriendsButton } })
    if t and b.FriendCount then
        if on then Skin:Text(b.FriendCount, "small", "text.primary", 12) else Skin:Restore(b.FriendCount) end
    end
end

function M:DressSideButtons(on)
    for _, name in ipairs(self.SIDE) do M.DressSide(_G[name], GLYPH[name], on and self.db.skinWindows and true or false) end
end
