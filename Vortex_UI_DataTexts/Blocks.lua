-- © 2026 VortexQ8. Vortex UI. All rights reserved.
local _, ns = ...
local Secret, W = ns.Secret, ns.Widgets
local M = ns:GetModule("DataTexts")

--[[ Texts of other addons on the info bar: whatever an addon offers through LibDataBroker (the library most of them share; Vortex
    only listens when one of them brought it), and blocks a plugin registers (VortexUI:RegisterBlock). They stand among
    Vortex's own segments, in the same look and order, and are off until you pick them on the settings page (db.blocks).

    M.Blocks[key] = { name, icon, get = fn -> text, unit, token, click = fn(frame, button), enter = fn(frame), leave = fn(frame) }
    key: "x_" and the name without the letters a saved order cannot hold. ]]
M.Blocks = {}
local LDB = "LibDataBroker-1.1"

function M.BlockKey(name) return "x_" .. tostring(name):gsub("[^%w_%-]", "_") end

function M.AddBlock(name, def)
    local key = M.BlockKey(name)
    if M.Blocks[key] then return key end
    def.name = def.name or name
    M.Blocks[key] = def
    M.KnowSegment(key)
    return key
end

-- What stands on the bar: one line of plain length, or the name when there is nothing to say.
function M.BlockValue(key)
    local b = M.Blocks[key]
    if not b then return end
    local ok, text, unit, token = pcall(b.get)
    if not ok or Secret.IsSecret(text) then text = nil end
    if Secret.IsSecret(unit) then unit = nil end
    text = text ~= nil and tostring(text):gsub("[\r\n]+", " ") or ""
    return text ~= "" and text or b.name, unit, token
end

-- The tooltip an addon draws itself, over our segment.
local function ldbEnter(frame, obj)
    if obj.OnEnter then return obj.OnEnter(frame) end
    if not (obj.OnTooltipShow or obj.tooltiptext) then return W.ShowTooltip(frame, obj.label or frame.blockName) end
    GameTooltip:SetOwner(frame, "ANCHOR_TOP")
    if obj.OnTooltipShow then obj.OnTooltipShow(GameTooltip) else GameTooltip:SetText(obj.tooltiptext) end
    GameTooltip:Show()
end
local function ldbLeave(frame, obj)
    if obj.OnLeave then obj.OnLeave(frame) end
    GameTooltip:Hide()
    W.HideTooltip()
end

local function fromBroker(name, obj)
    if type(obj) ~= "table" or not (obj.type == "data source" or obj.type == "launcher") then return end
    M.AddBlock(name, { name = tostring(obj.label or name), icon = function() return obj.icon, obj.iconCoords end,
        get = function()
            if obj.text ~= nil and obj.text ~= "" then return obj.text end
            return obj.value, obj.suffix
        end,
        click = function(frame, button) if obj.OnClick then obj.OnClick(frame, button) end end,
        enter = function(frame) ldbEnter(frame, obj) end, leave = function(frame) ldbLeave(frame, obj) end })
end

local listening
function M.StartBlocks()
    local lib = LibStub and LibStub(LDB, true)
    if not lib then return end
    for name, obj in lib:DataObjectIterator() do fromBroker(name, obj) end
    if listening then return end
    listening = true
    lib.RegisterCallback(M.Blocks, "LibDataBroker_DataObjectCreated", function(_, name, obj)
        fromBroker(name, obj)
        M.RedrawSoon()
    end)
    lib.RegisterCallback(M.Blocks, "LibDataBroker_AttributeChanged", function(_, name)
        if M:IsEnabled() and M.db.blocks[M.BlockKey(name)] then M.RedrawSoon() end
    end)
end

-- key, name of every block there is, sorted by name.
function M.BlockList()
    local out = {}
    for key, b in pairs(M.Blocks) do out[#out + 1] = { value = key, label = b.name } end
    table.sort(out, function(a, b) return a.label:lower() < b.label:lower() end)
    return out
end

function M.PaintBlockIcon(tex, key)
    local file, c = M.Blocks[key].icon, nil
    if type(file) == "function" then file, c = file() end
    tex:SetTexture(file or ns.Media.textures.WHITE)
    tex:SetShown(file ~= nil and M.db.icons)
    if type(c) == "table" and c[4] then tex:SetTexCoord(c[1], c[2], c[3], c[4]) else tex:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
end

function M.WireBlock(seg, key)
    local b = M.Blocks[key]
    seg.blockName = b.name
    seg:EnableMouse(true)
    ns.Script(seg, "OnEnter", function(self)
        if M.db.combatTips and InCombatLockdown() then return end
        if b.enter then b.enter(self) else W.ShowTooltip(self, b.name) end
    end)
    ns.Script(seg, "OnLeave", function(self) if b.leave then b.leave(self) else W.HideTooltip() end end)
    if b.click then ns.Script(seg, "OnMouseUp", function(self, button) b.click(self, button) end) end
end
