local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin
local M = ns:GetModule("Movers")

--[[ The parts of the screen the game's own Edit Mode places: the minimap, the chat, the quest list, the menu and bag bar and
    the rest. Vortex never moves them (the header of Movers.lua says why), so Layout mode showed nothing where they stand and a
    player looked for them here in vain. Now each one that is on the screen has a dimmed box at its place while Layout mode is
    open. The box is drawn from what the game says about its own frames, and everything about them is only read: its list of
    Edit Mode frames, each one's name, and where it stands. A box cannot be dragged; a click on it offers the way to the
    game's Edit Mode, which is where such a part is moved and sized. ]]
local boxes, panel = {}, nil

-- The game's name for one of its Edit Mode frames ("Minimap", "Action Bar 2").
local function nameOf(f)
    local name = f.systemNameString
    if type(name) ~= "string" or name == "" then return nil end
    local index = f.addSystemIndexToName and f.systemIndex
    if type(index) == "number" then
        local ok, text = pcall(string.format, name, index)
        if ok then return text end
    end
    return name
end

-- A frame's rectangle in UIParent's units, or nil for one that has none to tell (hidden, without a size, or one the game
-- keeps to itself just now).
local function rectOf(f)
    if f:IsForbidden() or not f:IsVisible() or f:GetEffectiveAlpha() < 0.05 then return nil end
    local left, bottom, width, height = f:GetRect()
    if not left or ns.Secret.IsSecret(left) or ns.Secret.IsSecret(width) then return nil end
    if width < 8 or height < 8 then return nil end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return left * k, bottom * k, width * k, height * k
end

-- What stands on the screen by the game's Edit Mode right now: { { frame, name, x, y, w, h } }, x and y from the bottom left.
function M.GameParts()
    local em = _G.EditModeManagerFrame
    local list = em and em.registeredSystemFrames
    local out = {}
    for _, f in ipairs(type(list) == "table" and list or {}) do
        if type(f) == "table" and f.GetRect then
            local name = nameOf(f)
            local x, y, w, h = rectOf(f)
            if name and x then out[#out + 1] = { frame = f, name = name, x = x, y = y, w = w, h = h } end
        end
    end
    return out
end

-- Layout mode closes and the game's Edit Mode opens: one of the two at a time (they would lie on top of each other).
function M:OpenGameEditMode()
    if InCombatLockdown() then ns:Print(L.MOVERS_COMBAT) return false end
    self:SetUnlocked(false)
    ns.EditMode:Open()
    return true
end

local function buildPanel()
    local p = CreateFrame("Frame", nil, UIParent)
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    p:SetClampedToScreen(true)
    p:EnableMouse(true)
    p:SetSize(300, 150)
    p.icon = W.Icon(p, "lock", 14, "text.secondary")
    p.icon:SetPoint("TOPLEFT", 12, -13)
    p.title = W.Text(p, "heading", "text.primary")
    p.title:SetPoint("LEFT", p.icon, "RIGHT", 8, 0)
    p.close = W:IconButton(p, "close", 18, L.CLOSE)
    p.close:SetPoint("TOPRIGHT", -6, -6)
    p.close.onClick = function() p:Hide() end
    p.text = W.Text(p, "body", "text.secondary")
    p.text:SetPoint("TOPLEFT", 12, -38)
    p.text:SetWidth(276)
    p.text:SetWordWrap(true)
    p.text:SetJustifyH("LEFT")
    p.text:SetText(L.MOVERS_GAME_PART_TEXT)
    p.open = W:Button(p, L.MOVERS_GAME_EDIT, "primary", "editmode", 276)
    p.open.onClick = function() p:Hide(); M:OpenGameEditMode() end
    Skin:Register(p, function(self)
        Skin:Panel(self, "raised", { border = "border.strong", round = W.Metrics.radius.card, shadow = 16 })
    end)
    p:Hide()
    return p
end

local function openPanel(box)
    panel = panel or buildPanel()
    if M.ClosePopup then M:ClosePopup() end
    panel.title:SetText(box.part.name)
    local h = 38 + math.ceil(panel.text:GetStringHeight()) + 12
    panel.open:ClearAllPoints()
    panel.open:SetPoint("TOPLEFT", 12, -h)
    panel:SetHeight(h + 28 + 12)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", box, "TOPRIGHT", 8, 0)
    panel:Show()
    return panel
end
M.OpenGamePartPanel = openPanel

local function paintBox(o)
    -- plainly not one of Vortex's boxes: no accent, a thin line and a faint ground, so nobody tries to drag it
    Skin:Panel(o, "base", { border = o.hover and "border.strong" or "border.subtle", round = W.Metrics.radius.box, fillA = 0.3 })
    W.Color(o.fill, "text.muted", o.hover and 0.1 or 0.04)
    Skin:Text(o.label, o.small and "small" or "body", o.hover and "text.secondary" or "text.muted")
    ns.Icons:Tint(o.lock, o.hover and "text.secondary" or "text.muted")
end

local function boxFor(i)
    local o = boxes[i]
    if o then return o end
    o = CreateFrame("Button", nil, UIParent)
    o:SetFrameStrata("DIALOG")
    o:SetFrameLevel(40) -- under Vortex's own boxes (60 and up): where the two overlap, the one that can be moved is on top
    o.fill = W.Texture(o, "BACKGROUND", 1)
    Skin:RoundFill(o, o.fill, W.Metrics.radius.box)
    o.lock = W.Icon(o, "lock", 12, "text.muted")
    o.label = W.Text(o, "body", "text.muted", "CENTER")
    o.label:SetWordWrap(false)
    o:RegisterForClicks("LeftButtonUp")
    ns.Script(o, "OnEnter", function(self)
        self.hover = true
        paintBox(self)
        W.ShowTooltip(self, self.part.name, L.MOVERS_GAME_PART_TIP)
    end)
    ns.Script(o, "OnLeave", function(self) self.hover = false; paintBox(self); W.HideTooltip() end)
    ns.Script(o, "OnClick", function(self) openPanel(self) end)
    Skin:Register(o, paintBox)
    boxes[i] = o
    return o
end

-- The dimmed boxes, one for each part the game places that is on the screen (Layout mode open, and the page's switch on).
function M:ShowGameParts()
    self:HideGameParts()
    if not (self.db.gameParts and self:IsUnlocked()) then return 0 end
    local parts = M.GameParts()
    for i, part in ipairs(parts) do
        local o = boxFor(i)
        o.part = part
        o:ClearAllPoints()
        o:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", part.x, part.y)
        o:SetSize(part.w, part.h)
        o.small = part.w < 120 or part.h < 26
        o.label:SetText(part.name)
        o.label:SetWidth(math.max(8, part.w - 26))
        o.label:ClearAllPoints()
        o.lock:ClearAllPoints()
        if part.h > 160 or part.w > 360 then -- (a large one names itself in its top edge, as Vortex's large boxes do)
            o.label:SetPoint("TOP", 8, -8)
        else
            o.label:SetPoint("CENTER", 8, 0)
        end
        local textW = math.min(tonumber(o.label:GetUnboundedStringWidth()) or 0, part.w - 26)
        o.lock:SetPoint("RIGHT", o.label, "CENTER", -textW / 2 - 4, 0)
        paintBox(o)
        o:Show()
    end
    return #parts
end

function M:HideGameParts()
    for _, o in ipairs(boxes) do o:Hide() end
    if panel then panel:Hide() end
end

function M.GamePartBoxes() return boxes end
