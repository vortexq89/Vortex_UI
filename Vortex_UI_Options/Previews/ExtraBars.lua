local _, ns = ...
local P, L, Skin, Media, W = ns.Previews, ns.L, ns.Skin, ns.Media, ns.Widgets

--[[ What stands beside the action bars (Action Bars > Extra bars): the extra button, the vehicle exit, the item bar and the
    quick ring, side by side at their real sizes, dressed by the module's own functions. What is switched off is drawn faint. ]]
local GAP, CAPTION = 28, 18
local EXTRA, ART_W, ART_H = 52, 256, 128 -- (the game's own: ExtraActionBar.xml)
local ITEMS, RING = 4, 12
-- stand-ins for an empty item list: a quest item, then potions and a hearthstone
local QUEST = "Interface\\Icons\\INV_Misc_Note_01"
local STOCK = { "Interface\\Icons\\INV_Potion_54", "Interface\\Icons\\INV_Potion_76", "Interface\\Icons\\INV_Misc_Rune_01" }

local function strength(f, on) f:SetAlpha(on and 1 or P.OFF) end

local function part(stage, caption)
    local f = CreateFrame("Frame", nil, stage)
    f.caption = P.Caption(stage, caption)
    return f
end

local function buildExtra(stage)
    local f = part(stage, L.AB_EXTRA)
    f.button = P.Icon(f, EXTRA, 7)
    f.button:SetPoint("CENTER")
    f.art = f.button:CreateTexture(nil, "OVERLAY", nil, 1)
    f.art:SetTexture("Interface\\ExtraButton\\Default")
    f.art:SetSize(ART_W, ART_H)
    f.art:SetPoint("CENTER", -2, 0)
    f.key = P.Text(f.button)
    f.key:SetText("F")
    return f
end

local function drawExtra(f, m)
    local db, scale = m.db, P.ClampScale(ns.Util.SafeScale(m.db.extra.scale))
    f.button:SetScale(scale)
    if db.extra.skin and db.style then
        m:Dress(f.button, f.button.tex, nil)
    else
        f.button.tex:SetTexCoord(0, 1, 0, 1)
        Skin:BorderSpec(f.button, { style = "none", shadow = "none" })
    end
    f.art:SetShown(not db.extra.hideArt)
    Skin:TextSpec(f.key, db.hotkey, "number")
    Skin:Place(f.key, f.button, db.hotkey)
    local wide, tall = EXTRA, EXTRA
    if not db.extra.hideArt then wide, tall = ART_W * 0.72, ART_H * 0.8 end -- (the picture's empty rim left out)
    f:SetSize(wide * scale, tall * scale)
end

local function buildExit(stage)
    local f = part(stage, L.AB_VEHICLE_EXIT)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    f.tex:SetTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up")
    return f
end

local function drawExit(f, m)
    f:SetSize(m.db.vehicle.size, m.db.vehicle.size)
    Skin:BorderSpec(f, m.db.border, "border.black")
    strength(f, m:IsVortex() and m.db.vehicle.enabled)
end

local function buildItems(stage)
    local f = part(stage, L.AB_ITEMS)
    f.buttons = {}
    for i = 1, ITEMS do
        local b = P.Icon(f, 36, i)
        b.count = P.Text(b)
        f.buttons[i] = b
    end
    return f
end

-- the icons the bar would show: the quest item first, then the player's list, or stand-ins while that is empty
local function itemIcons(m)
    local out = {}
    if m.db.items.quest then out[1] = QUEST end
    local mine = m.ParseItems(m.db.items.list)
    for _, id in ipairs(mine) do out[#out + 1] = C_Item.GetItemIconByID(id) or STOCK[1] end
    if #mine == 0 then for _, icon in ipairs(STOCK) do out[#out + 1] = icon end end
    return out
end

local function drawItems(f, m)
    local bar, icons = m.db.bars.items, itemIcons(m)
    local n = math.min(#icons, ITEMS)
    local points, wide, tall, w, h = m.Layout(bar, n)
    f:SetSize(math.max(wide, 1), math.max(tall, 1))
    f:SetScale(P.ClampScale(bar.scale))
    for i, b in ipairs(f.buttons) do
        b:SetShown(i <= n)
        if i <= n then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", points[i][1], -points[i][2])
            b:SetSize(w, h)
            m:Dress(b, b.tex, nil)
            b.tex:SetTexture(icons[i])
            Skin:TextSpec(b.count, m.db.count, "number")
            Skin:Place(b.count, b, m.db.count)
            b.count:SetText((icons[i] == STOCK[1] or icons[i] == STOCK[2]) and "5" or "")
        end
    end
    strength(f, m:IsVortex() and bar.enabled)
end

local function buildRing(stage)
    local f = part(stage, L.AB_RING)
    f.disc = f:CreateTexture(nil, "BACKGROUND")
    f.disc:SetTexture(Media.textures.MASK_CIRCLE)
    f.disc:SetAllPoints()
    f.name = W.Text(f, "body", "text.primary", "CENTER")
    f.name:SetPoint("CENTER")
    f.buttons = {}
    for i = 1, RING do f.buttons[i] = P.Icon(f, 40, i) end
    return f
end

local function drawRing(f, m)
    local db = m.db.ring
    local mine = m.ParseRing(db.list)
    local n = #mine > 0 and #mine or 8
    local points = m.RingPoints(n, db.radius)
    local across = 2 * db.radius + db.size * 1.5
    f:SetSize(across, across)
    W.Color(f.disc, "bg.sunken", 0.55)
    Skin:Text(f.name, "body", "text.primary")
    f.name:SetWidth(math.max(60, 2 * db.radius - db.size - 12))
    f.name:SetText("")
    for i, b in ipairs(f.buttons) do
        b:SetShown(i <= n)
        if i <= n then
            local icon, name
            if mine[i] then icon, name = m.RingLook(mine[i]) end
            if i == 1 then f.name:SetText(name or "") end
            b:SetSize(db.size, db.size)
            b:ClearAllPoints()
            b:SetPoint("CENTER", points[i][1], points[i][2])
            m:Dress(b, b.tex, nil)
            b.tex:SetTexture(mine[i] and (icon or 134400) or P.SAMPLE.icons[(i - 1) % #P.SAMPLE.icons + 1])
        end
    end
    strength(f, db.enabled)
end

-- { build, draw, the setting a click leads to, its name, the rows of the quick edit }
local PARTS = {
    { buildExtra, drawExtra, "extra.scale", "AB_EXTRA", { "extra.skin", "extra.scale", "extra.hideArt" } },
    { buildExit, drawExit, "vehicle.enabled", "AB_VEHICLE_EXIT", { "vehicle.enabled", "vehicle.size" } },
    { buildItems, drawItems, "items.quest", "AB_ITEMS", { "items.quest" } },
    { buildRing, drawRing, "ring.enabled", "AB_RING", { "ring.enabled", "ring.size", "ring.radius" } },
}

-- -> draw(stage, shown): the four of them in a row, each with its name under it, or none
function P.ExtraBars(stage, m)
    local parts
    return function(self, shown)
        if not (shown or parts) then return end
        if not parts then
            parts = {}
            for i, p in ipairs(PARTS) do parts[i] = p[1](stage) end
        end
        for _, f in ipairs(parts) do f:SetShown(shown); f.caption:SetShown(shown) end
        if not shown then return end
        local tall, wide = 0, -GAP
        for i, p in ipairs(PARTS) do
            local f = parts[i]
            p[2](f, m)
            f.wide = math.max(f:GetWidth() * f:GetScale(), f.caption:GetStringWidth())
            wide = wide + f.wide + GAP
            tall = math.max(tall, f:GetHeight() * f:GetScale())
        end
        local x = -wide / 2
        for i, p in ipairs(PARTS) do
            local f = parts[i]
            local s, mid = f:GetScale(), x + f.wide / 2
            f:ClearAllPoints()
            f:SetPoint("CENTER", stage, "TOP", mid / s, -(P.MARGIN + tall / 2) / s)
            f.caption:ClearAllPoints()
            f.caption:SetPoint("TOP", stage, "TOP", mid, -(P.MARGIN + tall + CAPTION - 12))
            P.Hot(self, f, p[3], L[p[4]], p[5])
            x = x + f.wide + GAP
        end
    end
end
