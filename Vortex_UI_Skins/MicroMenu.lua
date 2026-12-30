local _, ns = ...
local Skin, W, Style = ns.Skin, ns.Widgets, ns.Style
local M = ns:GetModule("Skins")

--[[ Micro menu, skins plan window 2: each micro button becomes a flat 1 px-bordered tile with a Vortex glyph
    (Vortex's own menu chrome; no game content icon is involved). Blizzard's button art is faded with alpha
    and our tile sits on a child frame below the button's own alert pieces, so the flash border, notification
    badge and the guild / talent / mail alerts still show on top. Hover and the open window's tile use the
    accent; colours repaint live on theme change. Buttons, scripts and positions are never touched (Edit Mode
    and the Vortex action-bar fade keep working). ]]

-- global button name -> Vortex glyph
M.MICRO = {
    -- { button, glyph }
    { "CharacterMicroButton", "user" }, { "ProfessionMicroButton", "recipe" },
    { "PlayerSpellsMicroButton", "spec" }, { "SpellbookMicroButton", "journal" },
    { "TalentMicroButton", "spec" }, { "AchievementMicroButton", "trophy" }, { "LegacyMicroButton", "defensive" },
    { "QuestLogMicroButton", "log" }, { "HousingMicroButton", "home" },
    { "GuildMicroButton", "guild" }, { "LFDMicroButton", "eye" },
    { "CollectionsMicroButton", "mount" }, { "EJMicroButton", "boss" },
    { "StoreMicroButton", "vendor" }, { "MainMenuMicroButton", "cog" },
    { "HelpMicroButton", "question" },
}
local ART = { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }
local REGIONS = { "Background", "PushedBackground", "Portrait", "PortraitMask", "Shadow", "PushedShadow", "Emblem", "HighlightEmblem" }

local tiles = setmetatable({}, { __mode = "k" }) -- [micro button] = our tile

-- Tile colours for a state: "hover" | "active" | "idle" | "disabled".
function M.MicroState(button, hover)
    if button.IsEnabled and not button:IsEnabled() then return "disabled" end
    if hover then return "hover" end
    if button.GetButtonState and button:GetButtonState() == "PUSHED" then return "active" end
    return "idle"
end

local function paintTile(button)
    local t = tiles[button]
    if not t then return end
    local s = M.MicroState(button, t.hover)
    local lit = s == "hover" or s == "active"
    local fill = M.db.microFill
    W.Color(t.bg, s == "active" and "accent.primary" or "bg.raised", s == "active" and math.max(0.22, fill * 0.25)
        or (s == "hover" and math.max(fill, 0.5) or fill))
    -- the game repaints its buttons often: the edge is drawn again only when what it shows has changed
    if t.lit ~= lit then
        t.lit = lit
        if lit then Skin:SetBorderColor(t, "accent.primary") else Skin:BorderSpec(t, M.db.microBorder, "border.subtle") end
    end
    ns.Icons:Tint(t.glyph, lit and "accent.primary" or "text.secondary", s == "disabled" and 0.4 or 1)
end
M.PaintMicro = paintTile

-- The icons the player picked for the row: a look of Core/Icons.lua, or a metal or an element they are cast in.
local function dressTile(button)
    local t, set = tiles[button], M.db.microIcons
    if not t then return end
    if set == "class" then
        local r, g, b = Skin:SpecColor({ token = "class" })
        ns.Icons:Look(t.glyph, "relief", { r, g, b })
    elseif ns.Icons.CAST[set] then ns.Icons:Look(t.glyph, "relief", ns.Icons.CAST[set])
    else ns.Icons:Look(t.glyph, set ~= "" and set or nil) end
    t.lit = nil
    paintTile(button)
end

-- Blizzard puts its art back on its own: OnLeave sets the normal texture to alpha 1, SetPushed / SetNormal
-- reset the highlight alpha and SetHighlightAtlas / SetNormalAtlas swap the atlas. A one-time fade lasted until
-- the first hover or window toggle, so the art is faded again after each of those while the skin is on.
local live = setmetatable({}, { __mode = "k" }) -- [micro button] = true while skinned
local function artOf(button)
    local out = {}
    for _, g in ipairs(ART) do
        local tex = button[g] and button[g](button)
        if tex then out[#out + 1] = tex end
    end
    for _, k in ipairs(REGIONS) do
        local r = button[k]
        if type(r) == "table" and r.SetAlpha then out[#out + 1] = r end
    end
    return out
end
local function fade(button)
    if not live[button] then return end
    for _, r in ipairs(artOf(button)) do Skin:HideRegion(r) end
end
local REFADE = { "SetPushed", "SetNormal", "SetHighlightAtlas", "SetNormalAtlas", "SetPushedAtlas", "SetButtonState" }

function M.SkinMicroButton(button, glyph)
    if not button or tiles[button] then
        if button then live[button] = true; fade(button) end
        return button and tiles[button]
    end
    live[button] = true
    fade(button)
    local t = CreateFrame("Frame", nil, button)
    t:SetPoint("TOPLEFT", 1, -1); t:SetPoint("BOTTOMRIGHT", -1, 1)
    t:SetFrameLevel(math.max(0, button:GetFrameLevel() - 1))
    t.bg = W.Texture(t, "BACKGROUND", 0)
    t.bg:SetAllPoints()
    t.glyph = W.Icon(t, glyph, 18, "text.secondary", "ARTWORK")
    t.glyph:SetPoint("CENTER")
    tiles[button] = t
    ns.HookScript(button, "OnEnter", function(self) tiles[self].hover = true; fade(self); paintTile(self) end)
    ns.HookScript(button, "OnLeave", function(self) tiles[self].hover = false; fade(self); paintTile(self) end)
    for _, fn in ipairs(REFADE) do
        if type(button[fn]) == "function" then ns.Hook(button, fn, function(self) fade(self); paintTile(self) end) end
    end
    Skin:Register(button, dressTile)
    return t
end

-- the bag bar beside the micro menu kept Blizzard's gold rings and round-masked icons. Skinned with the
-- micro menu: each bag becomes a square, flat-bordered tile like the Vortex bag window's slots. Art is faded
-- by alpha and the circle mask taken off the icon; both come back with the switch off. Clicks, drags and the
-- bag tooltips stay Blizzard's.
local BAG_BUTTONS = { "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot",
    "CharacterBag3Slot", "CharacterReagentBag0Slot", "KeyRingButton" }
local bagSkinned = setmetatable({}, { __mode = "k" }) -- [bag button] = our frame round its icon
local EDGE = Style.Border()

local function bagArt(b, how)
    for _, g in ipairs(ART) do
        local tex = b[g] and b[g](b)
        if tex then how(Skin, tex) end
    end
end

function M.SkinBagButton(b, on)
    local icon = b and (b.icon or b.Icon)
    if not icon then return end
    if on then
        bagArt(b, Skin.HideRegion)
        Skin:KeepHidden(b.IconBorder)
        Skin:KeepHidden(b.SlotHighlightTexture)
        if not bagSkinned[b] then
            for _, key in ipairs({ "CircleMask", "SquareMask" }) do if b[key] then icon:RemoveMaskTexture(b[key]) end end
        end
        local first = bagSkinned[b] == nil
        bagSkinned[b] = Skin:IconFrame(b, icon, EDGE, 0.08)
        if first and b.HookScript then
            local function edge(token) if bagSkinned[b] then Skin:SetBorderColor(bagSkinned[b], token) end end
            ns.HookScript(b, "OnEnter", function() edge("accent.primary") end)
            ns.HookScript(b, "OnLeave", function() edge("border.black") end)
            -- a bag put in or taken out draws the game's frame again
            if b.UpdateTextures then ns.Hook(b, "UpdateTextures", function() if bagSkinned[b] then bagArt(b, Skin.HideRegion) end end) end
        end
    elseif bagSkinned[b] then
        bagSkinned[b] = false
        bagArt(b, Skin.Restore)
        for _, key in ipairs({ "IconBorder", "SlotHighlightTexture" }) do if b[key] then Skin:Restore(b[key]) end end
        for _, key in ipairs({ "CircleMask", "SquareMask" }) do if b[key] then icon:AddMaskTexture(b[key]) end end
        Skin:HideIconFrame(icon)
    end
end
M.BAG_BUTTONS = BAG_BUTTONS

-- On Retail the backpack is no icon but a picture of its frame, and the little arrow that folds the row is gold.
local pack
local function backpack(on)
    local b, arrow = _G.MainMenuBarBackpackButton, _G.BagBarExpandToggle
    if b and not b.bagIcon and b.CreateTexture then
        if on and not pack then
            pack = CreateFrame("Frame", nil, b)
            pack:SetAllPoints()
            pack.bg = W.Texture(pack, "BACKGROUND", 0)
            pack.bg:SetAllPoints()
            Skin:Clip(pack, pack.bg, true)
            pack.glyph = W.Icon(pack, "items", 20, "text.primary", "ARTWORK")
            pack.glyph:SetPoint("CENTER")
            pack:SetFrameLevel(b:GetFrameLevel())
        end
        if pack then
            W.Color(pack.bg, "bg.raised", 0.92)
            pack:SetShown(on)
        end
    end
    if type(arrow) == "table" and arrow.GetNormalTexture then
        for _, get in ipairs(ART) do
            local tex = arrow[get] and arrow[get](arrow)
            if tex and tex.SetDesaturated then tex:SetDesaturated(on) end
        end
    end
end

-- WoW Forever lays a gold frame round each of the two rows, and gold posts between the bags.
local function rowFrames(on)
    for _, row in ipairs({ _G.MicroMenu or false, _G.BagsBar or false }) do
        if type(row) == "table" then
            for _, key in ipairs({ "BorderArt", "BackgroundArt" }) do
                if row[key] then if on then Skin:KeepHidden(row[key]) else Skin:Restore(row[key]) end end
            end
            for _, key in ipairs({ "HorizontalDividersPool", "VerticalDividersPool" }) do
                local pool = row[key]
                if type(pool) == "table" and pool.EnumerateActive then
                    for post in pool:EnumerateActive() do post:SetAlpha(on and 0 or 1) end
                end
            end
        end
    end
end

function M:SkinMicroMenu()
    local on = self:IsEnabled() and self.db.microMenu and true or false
    for _, name in ipairs(BAG_BUTTONS) do M.SkinBagButton(_G[name], on) end
    rowFrames(on)
    if _G.MicroMenu then ns.Flame:Around(_G.MicroMenu, "menu", on) end
    backpack(on)
    for _, entry in ipairs(self.MICRO) do
        local b = _G[entry[1]]
        if b then
            if on then
                local had = tiles[b]
                M.SkinMicroButton(b, entry[2])
                if had then dressTile(b) end -- (a new one is dressed by now)
            elseif live[b] then
                live[b] = nil -- switched off: Blizzard's art back, not blank buttons until a reload
                for _, r in ipairs(artOf(b)) do Skin:Restore(r) end
            end
            if tiles[b] then tiles[b]:SetShown(on) end
        end
    end
    -- buttons Blizzard builds later in the login (housing, store) are picked up once the world is in
    if not self._microPEW then
        self._microPEW = true
        -- after a /reload Blizzard lays the micro menu and bag bar out again (Edit Mode layout, then its own
        -- Layout calls) after Vortex skinned them, and the game art came back: skin again after each
        local function again() if M:IsEnabled() and M.db.microMenu then M:SkinMicroMenu() end end
        local queued
        local function soon()
            if queued then return end
            queued = true
            ns.After(0, function() queued = nil; again() end)
        end
        ns.Events:On("PLAYER_ENTERING_WORLD", self, function() again(); ns.After(1, again) end)
        ns.Events:On("EDIT_MODE_LAYOUTS_UPDATED", self, soon)
        for _, bar in ipairs({ _G.MicroMenu, _G.MicroMenuContainer, _G.BagsBar }) do
            if type(bar) == "table" and type(bar.Layout) == "function" then ns.Hook(bar, "Layout", soon) end
        end
        if type(_G.UpdateMicroButtons) == "function" then ns.Hook("UpdateMicroButtons", soon) end
    end
end
