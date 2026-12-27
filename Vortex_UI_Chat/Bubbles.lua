local _, ns = ...
local Skin = ns.Skin
local M = ns:GetModule("Chat")

--[[ Chat bubbles in Vortex's look: the game's bubble keeps its text, its place and its size, only the balloon around it is ours.
    The game makes bubbles when somebody speaks and uses them again, so each is dressed once and touched up when it returns.
    In dungeons and raids the game keeps them to itself; there they stay its own. ]]
local OWNER = {}
local SPEECH = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_MONSTER_SAY",
    "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_PARTY" }
local PIECES = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge",
    "RightEdge", "Center", "Tail" }
local dressed = {}

function M.DressBubble(f)
    local d = M.db
    for _, name in ipairs(PIECES) do if f[name] then f[name]:SetAlpha(0) end end
    if not f.vui then
        f.vui = CreateFrame("Frame", nil, f)
        f.vui:SetPoint("TOPLEFT", 6, -6)
        f.vui:SetPoint("BOTTOMRIGHT", -6, 6)
        f.vui:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
    end
    f.vui:Show()
    Skin:Backdrop(f.vui, d.background, "bg.sunken")
    Skin:BorderSpec(f.vui, d.border, "border.strong")
    Skin:TextSpec(f.String, d.bubbleText, "body")
    dressed[f] = true
end

function M.UndressBubble(f)
    for _, name in ipairs(PIECES) do if f[name] then f[name]:SetAlpha(1) end end
    f.vui:Hide()
    Skin:Restore(f.String)
    dressed[f] = nil
end

local function look()
    for _, bubble in ipairs(C_ChatBubbles.GetAllChatBubbles()) do
        local f = bubble:GetChildren()
        if f and f.String and not f:IsForbidden() then M.DressBubble(f) end
    end
end

function M:ApplyBubbles()
    ns.Events:OffAll(OWNER)
    if not (self:IsEnabled() and self.db.bubbles) then
        for f in pairs(dressed) do M.UndressBubble(f) end
        return
    end
    for _, e in ipairs(SPEECH) do
        ns.Events:On(e, OWNER, function() C_Timer.After(0, function() ns.SafeCall(look) end) end) -- (made after the message)
    end
    look()
end
