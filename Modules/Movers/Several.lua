local _, ns = ...
local M = ns:GetModule("Movers")

--[[ Several frames at once in Layout mode. Shift+click adds a box to the chosen one: the first stays the one the others are lined
    up with, and all of them move together by dragging, by the arrow keys and by the bar. Everything done to them is one step of
    Undo. A list lasts until another box is clicked, or Layout mode is closed. ]]
local marks = {} -- the boxes chosen with the selected one, in the order they were clicked

local function indexOf(e)
    for i, other in ipairs(marks) do if other == e then return i end end
end
function M.Marks() return marks end
function M.HasMarks() return marks[1] ~= nil end
function M.IsMarked(e) return indexOf(e) ~= nil end

-- Another box becomes the selected one (Movers.lua): the list stays only when that box is on it and is asked to keep it.
function M.KeepMarks(old, new, keep)
    if new == old and (keep or new == nil) then return end
    local at = keep and indexOf(new)
    if at then marks[at] = old
    else wipe(marks) end
end

function M:Mark(e)
    local main = self:GetSelected()
    if not main then return self:Select(e) end
    if e == main then
        local nextOne = table.remove(marks, 1)
        if not nextOne then return end
        local rest = { unpack(marks) }
        self:Select(nextOne)
        for i, other in ipairs(rest) do marks[i] = other end
    else
        local at = indexOf(e)
        if at then table.remove(marks, at) else marks[#marks + 1] = e end
    end
    self:PaintBoxes()
end

-- The chosen frames that stand on the screen, the selected one first: { entry, centre x, centre y, width, height }.
function M.Chosen()
    local out = {}
    local function add(e)
        local f = e and M.Usable(e)
        if not f then return end
        local x, y, w, h = M.CenterOf(f)
        if x then out[#out + 1] = { e, x, y, w, h } end
    end
    add(M:GetSelected())
    for _, e in ipairs(marks) do add(e) end
    return out
end

function M.MoveChosen(dx, dy)
    local list = M.Chosen()
    for _, t in ipairs(list) do t[2], t[3] = t[2] + dx, t[3] + dy end
    return M.PlaceSeveral(list)
end

-- side: "left", "right", "top", "bottom" (edges) or "x", "y" (centres on one line), measured from the selected frame.
function M.AlignChosen(side)
    local list = M.Chosen()
    local to = list[1]
    if not to or not list[2] then return false end
    local x, y, w, h = to[2], to[3], to[4], to[5]
    for i = 2, #list do
        local t = list[i]
        if side == "left" then t[2] = x - w / 2 + t[4] / 2
        elseif side == "right" then t[2] = x + w / 2 - t[4] / 2
        elseif side == "x" then t[2] = x
        elseif side == "top" then t[3] = y + h / 2 - t[5] / 2
        elseif side == "bottom" then t[3] = y - h / 2 + t[5] / 2
        else t[3] = y end
    end
    table.remove(list, 1) -- (it stands where it is)
    return M.PlaceSeveral(list)
end

-- The outer two stay, the ones between them get the same gap on both sides.
function M.SpaceChosen(across)
    local list = M.Chosen()
    local n = #list
    if n < 3 then return false end
    local at, size = across and 2 or 3, across and 4 or 5
    table.sort(list, function(a, b) return a[at] < b[at] end)
    local first, last = list[1], list[n]
    local room = (last[at] + last[size] / 2) - (first[at] - first[size] / 2)
    for _, t in ipairs(list) do room = room - t[size] end
    local gap = room / (n - 1)
    local edge = first[at] + first[size] / 2
    for i = 2, n - 1 do
        local t = list[i]
        t[at] = edge + gap + t[size] / 2
        edge = t[at] + t[size] / 2
    end
    return M.PlaceSeveral({ unpack(list, 2, n - 1) })
end
