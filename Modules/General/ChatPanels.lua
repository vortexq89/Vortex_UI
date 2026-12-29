-- © 2026 VortexQ8. Vortex UI. All rights reserved.
local _, ns = ...
local M = ns.modules.General

--[[ The second chat panel: a window of its own in the bottom right corner, as large as the chat at the left, for loot, money,
    experience, reputation and the trade channel. The left one keeps the talk.
    Everything is written into the game's own saved chat windows (one set for each character) and nothing is called on a chat
    frame: the game builds its windows from them at the next reload, so no code of ours ever ran inside one. (A chat frame an
    addon wrote to stops reading the messages the game keeps secret in a fight.)
    global.chatPanels[character] = { id, groups = { … }, channels = { … } }: the window, and what came over from the first one. ]]
local CP = {}
M.ChatPanels = CP

-- where the game's "Modern" layout has its chat; the second panel mirrors it
CP.X, CP.Y, CP.WIDTH, CP.HEIGHT, CP.TABS = 35, 50, 430, 170, 28

local GROUPS = { "LOOT", "CURRENCY", "MONEY", "COMBAT_XP_GAIN", "COMBAT_GUILD_XP_GAIN", "COMBAT_HONOR_GAIN", "COMBAT_FACTION_CHANGE",
    "SKILL", "TRADESKILLS", "OPENING", "PET_INFO" }
local TRADE = { [2] = true, [42] = true } -- (the game's numbers for Trade and Services)

local function saved()
    local g = ns.DB.sv.global
    g.chatPanels = g.chatPanels or {}
    return g.chatPanels
end

-- Whether this character has the second panel: its window is open and stands alone.
function CP.Has()
    local s = saved()[ns.DB.charKey]
    if not s then return false end
    local _, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(s.id)
    return shown and not docked and true or false
end

-- The window itself (nil: there is none).
function CP.Window() return CP.Has() and _G["ChatFrame" .. saved()[ns.DB.charKey].id] or nil end

local function freeWindow()
    for id = 4, 10 do -- (1: general, 2: combat log, 3: voice; the game has ten)
        local _, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(id)
        if not shown and not docked then return id end
    end
end

local function clear(id)
    for _, group in ipairs({ GetChatWindowMessages(id) }) do RemoveChatWindowMessages(id, group) end
    local list = { GetChatWindowChannels(id) } -- (name, number, name, number …)
    for i = 1, #list, 2 do RemoveChatWindowChannel(id, list[i]) end
end

-- Opens it; true when there is something new to see after a reload.
function CP.Open()
    if CP.Has() then return false end
    local id = freeWindow()
    if not id then return false end
    local s = { id = id, groups = {}, channels = {} }
    local has = {}
    for _, group in ipairs({ GetChatWindowMessages(1) }) do has[group] = true end
    clear(id)
    for _, group in ipairs(GROUPS) do
        AddChatWindowMessages(id, group)
        if has[group] then
            RemoveChatWindowMessages(1, group)
            s.groups[#s.groups + 1] = group
        end
    end
    local list = { GetChatWindowChannels(1) }
    for i = 1, #list, 2 do
        if TRADE[list[i + 1]] then
            AddChatWindowChannel(id, list[i])
            RemoveChatWindowChannel(1, list[i])
            s.channels[#s.channels + 1] = list[i]
        end
    end
    local _, size, r, g, b, a = GetChatWindowInfo(1)
    SetChatWindowName(id, ns.L.CHAT_PANEL_NAME)
    if (size or 0) > 0 then SetChatWindowSize(id, size) end
    if r then SetChatWindowColor(id, r, g, b); SetChatWindowAlpha(id, a) end
    local w, h = UIParent:GetSize()
    SetChatWindowSavedPosition(id, "BOTTOMRIGHT", -CP.X / w, CP.Y / h) -- (the game keeps shares of the screen)
    SetChatWindowSavedDimensions(id, CP.WIDTH, CP.HEIGHT)
    SetChatWindowDocked(id, nil)
    SetChatWindowUninteractable(id, false)
    SetChatWindowLocked(id, true)
    SetChatWindowShown(id, true)
    saved()[ns.DB.charKey] = s
    return true
end

-- Closes it and gives the first window back what came from it.
function CP.Close()
    local s = saved()[ns.DB.charKey]
    if not s then return false end
    saved()[ns.DB.charKey] = nil
    clear(s.id)
    SetChatWindowShown(s.id, false)
    for _, group in ipairs(s.groups or {}) do AddChatWindowMessages(1, group) end
    for _, name in ipairs(s.channels or {}) do AddChatWindowChannel(1, name) end
    return true
end

-- Whether the layout in use wants the panel on this screen, and whether a reload is due for it.
function CP.Wanted()
    local _, _, uw, uh = M.ScreenInfo()
    return M.db.chatRight == true and M.HasChatRoom(uw, uh)
end
function CP.Off() return CP.Wanted() ~= CP.Has() and (CP.Wanted() or saved()[ns.DB.charKey] ~= nil) end
function CP.Apply()
    if CP.Wanted() then return CP.Open() end
    return CP.Close()
end
