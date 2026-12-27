local _, ns = ...
local L, Skin, W = ns.L, ns.Skin, ns.Widgets
local M = ns:GetModule("MythicPlus")

--[[ Dungeon teleports: a window with this season's dungeons, each a button that takes you there when you have learned its
    teleport (Core/Teleports.lua), with your best key and the cooldown. The buttons are secure, so the window is set up, opened
    and closed outside combat only; it closes by itself when a fight begins. ]]
local OWNER = {}
local CARD_W, CARD_H, GAP, PAD, TOP = 236, 48, 8, 16, 46
local win

---------------------------------------------------------------- what there is
-- { { name, texture, spell = { id } | nil, best = level | nil }, … } in the order of the names
function M.TeleportList()
    local known, out = ns.Teleports.Known(), {}
    for _, id in ipairs(C_ChallengeMode.GetMapTable() or {}) do
        local name, _, _, texture, background, mapID = C_ChallengeMode.GetMapUIInfo(id)
        if name then
            local inTime, over = C_MythicPlus.GetSeasonBestForMap(id)
            local best = math.max(inTime and inTime.level or 0, over and over.level or 0)
            out[#out + 1] = { name = name, texture = texture or background, best = best > 0 and best or nil,
                spell = ns.Teleports.For(mapID and GetRealZoneText(mapID), known) or ns.Teleports.For(name, known) }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

---------------------------------------------------------------- a dungeon
local function build(parent)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    b:SetSize(CARD_W, CARD_H)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "spell")
    b.pic = CreateFrame("Frame", nil, b)
    b.pic:SetSize(CARD_H - 12, CARD_H - 12)
    b.pic:SetPoint("LEFT", 6, 0)
    b.Icon = b.pic:CreateTexture(nil, "ARTWORK")
    b.Icon:SetAllPoints()
    b.Cooldown = CreateFrame("Cooldown", nil, b.pic, "CooldownFrameTemplate")
    b.Cooldown:SetAllPoints()
    b.name = W.Text(b, "body", "text.primary")
    b.name:SetPoint("TOPLEFT", b.pic, "TOPRIGHT", 10, -2); b.name:SetPoint("RIGHT", -8, 0)
    b.name:SetWordWrap(false)
    b.sub = W.Text(b, "small", "text.secondary")
    b.sub:SetPoint("BOTTOMLEFT", b.pic, "BOTTOMRIGHT", 10, 2)
    ns.HookScript(b, "OnEnter", function(self)
        self.over = true
        M.PaintTeleport(self)
        if not self.spellID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.spellID)
        GameTooltip:Show()
    end)
    ns.HookScript(b, "OnLeave", function(self) self.over = nil; M.PaintTeleport(self); GameTooltip:Hide() end)
    Skin:Register(b, M.PaintTeleport)
    return b
end

function M.PaintTeleport(b)
    Skin:Panel(b, b.over and b.spellID and "hover" or "sunken",
        { border = b.over and b.spellID and "accent.primary" or "border.subtle", round = W.Metrics.radius.control })
    Skin:IconFrame(b.pic, b.Icon, ns.Style.Border(), 0.08)
end

local function fill(b, d)
    b.spellID = d.spell and d.spell.id
    b:SetAttribute("spell", b.spellID)
    b.Icon:SetTexture(d.texture)
    b.Icon:SetDesaturated(not b.spellID)
    b.name:SetText(d.name)
    Skin:Text(b.name, "body", b.spellID and "text.primary" or "text.muted")
    b.sub:SetText(not b.spellID and L.MPLUS_TP_LOCKED or d.best and L.MPLUS_TP_BEST:format(d.best) or L.MPLUS_TP_READY)
    local cd = b.spellID and C_Spell.GetSpellCooldownDuration(b.spellID, true)
    if cd then b.Cooldown:SetCooldownFromDurationObject(cd) else b.Cooldown:Clear() end
    M.PaintTeleport(b)
end

---------------------------------------------------------------- the window
local function layout()
    local list = M.TeleportList()
    for i, d in ipairs(list) do
        local b = win.cards[i] or build(win)
        win.cards[i] = b
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", PAD + (i - 1) % 2 * (CARD_W + GAP), -TOP - math.floor((i - 1) / 2) * (CARD_H + GAP))
        fill(b, d)
        b:Show()
    end
    for i = #list + 1, #win.cards do win.cards[i]:Hide() end
    win.none:SetShown(#list == 0)
    win:SetHeight(TOP + math.max(1, math.ceil(#list / 2)) * (CARD_H + GAP) - GAP + PAD)
end

function M:ShowTeleports()
    if InCombatLockdown() then ns:Print(L.MPLUS_TP_COMBAT); return false end
    if not win then
        win = W:Popup(L.MPLUS_TP, 2 * CARD_W + GAP + 2 * PAD, 200, "portal")
        win.cards = {}
        win.none = W.Text(win, "desc", "text.secondary")
        win.none:SetPoint("TOPLEFT", PAD, -TOP); win.none:SetPoint("RIGHT", -PAD, 0)
        win.none:SetText(L.MPLUS_TP_NONE)
        win.close.onClick = function() ns.Combat:Run("mplus.teleports", function() win:Hide() end) end
        ns.Events:On("PLAYER_REGEN_DISABLED", OWNER, function() if not InCombatLockdown() then win:Hide() end end)
        ns.Events:On("CHALLENGE_MODE_MAPS_UPDATE", OWNER, function()
            ns.Combat:Run("mplus.teleports.list", function() if win:IsShown() then layout() end end)
        end)
        ns.Events:On("PLAYER_ENTERING_WORLD", OWNER, function() ns.Combat:Run("mplus.teleports", function() win:Hide() end) end)
    end
    C_MythicPlus.RequestMapInfo() -- (the best keys come a moment later, with the event above)
    layout()
    win:Show()
    return win
end

function M:ToggleTeleports()
    if win and win:IsShown() then win.close.onClick() else self:ShowTeleports() end
end
