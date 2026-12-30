local _, ns = ...
local L, U = ns.L, ns.Util
local W, Skin = ns.Widgets, ns.Skin
local M = ns:GetModule("Movers")

--[[ Settings popup on a mover box (the cog on each box in Layout mode): the selected frame's most-used size and
    layout settings, edited live through ns.DB:Set (the same path the options window takes), plus "All settings"
    to open the full options page. Frames without a known set get their place, what they move with and the full-page button.
    A frame whose width or height is a setting can take another frame's: "Same width as" writes that setting once, so the
    two line up (nothing ties them together afterwards). ]]
-- rows: { setting, label, lowest, highest, step, unit }. size: the names of the settings that are the frame's own width and height
-- on the screen (those can be matched to another frame's; a button's width or a row's height cannot).
local WH = { width = "width", height = "height" }
local SETS = {
    ab = { module = "ActionBars", root = "bars", rows = {
        { "buttons", "AB_BUTTONS", 1, 12, 1 }, { "rows", "AB_ROWS", 1, 12, 1 }, { "width", "AB_WIDTH", 16, 120, 1 },
        { "spacingX", "AB_SPACING_X", 0, 20, 1 }, { "spacingY", "AB_SPACING_Y", 0, 20, 1 } } },
    uf = { module = "UnitFrames", root = "units", size = WH, rows = {
        { "width", "UF_WIDTH", 60, 400, 1 }, { "height", "UF_HEIGHT", 10, 120, 1 } } },
    cb = { module = "CastBars", root = "bars", size = WH, rows = {
        { "width", "UF_WIDTH", 60, 600, 1 }, { "height", "UF_HEIGHT", 6, 60, 1 } } },
    fct = { module = "CombatText", root = "scroll.areas", size = WH, rows = {
        { "width", "FCT_AREA_WIDTH", 100, 600, 10 }, { "height", "FCT_AREA_HEIGHT", 60, 500, 10 },
        { "scale", "FCT_AREA_SCALE", 0.5, 2, 0.05 }, { "duration", "FCT_DURATION", 0.6, 6, 0.1, "s" } } },
    -- the party and the raid draw a profile (the raid the one in use); the other groups have no size of their own
    gf = { module = "GroupFrames", path = function(m, element)
            if element == "party" then return "profiles.party" end
            if element == "raid" then return "profiles." .. m.raidProfile end
        end, rows = { { "width", "UF_WIDTH", 40, 300, 1 }, { "height", "UF_HEIGHT", 16, 150, 1 } } },
    -- every meter window is drawn from the same settings
    dm = { module = "DamageMeter", path = function(_, element) return element:find("^meter%d+$") and "meter" or nil end,
        size = { width = "width" }, rows = {
        { "width", "UF_WIDTH", 160, 520, 1 }, { "rows", "DM_ROWS", 3, 25, 1 }, { "rowHeight", "DM_ROW_HEIGHT", 12, 32, 1 } } },
}
-- boxes whose settings are not filed under their own name (the same ranges as on the Encounters page)
local BARS = { { "width", "ENC_WIDTH", 120, 500, 2 }, { "height", "ENC_HEIGHT", 12, 40, 1 }, { "max", "ENC_MAX_BARS", 3, 15, 1 } }
local STACK = { { "width", "ENC_WIDTH", 120, 600, 2 }, { "height", "ENC_HEIGHT", 12, 60, 1 }, { "max", "ENC_MAX_BARS", 1, 10, 1 } }
local KEYS = {
    ["em.EncounterBars"] = { module = "Encounters", path = "timeline", size = { width = "width" }, rows = BARS },
    ["em.EncounterBarsBig"] = { module = "Encounters", path = "timeline.big", size = { width = "width" }, rows = STACK },
    ["em.EncounterTimerBars"] = { module = "Encounters", path = "timeline.timerBars", size = { width = "width" }, rows = STACK },
}

-- For a mover key ("ab.bar2"): module, db path ("bars.bar2"), the rows that exist in the saved data, and which of them are
-- the frame's own width and height.
function M.PopupSpec(e)
    local key = e and e.key or ""
    local prefix, element = key:match("^(%a+)%.(.+)$")
    local set = KEYS[key] or (prefix and SETS[prefix])
    local m = set and ns.modules[set.module]
    if not (m and m.db) then return nil end
    local path = set.path
    if type(path) == "function" then path = path(m, element) elseif not path then path = set.root .. "." .. element end
    local data = path and U.GetPath(m.db, path)
    if type(data) ~= "table" then return nil end
    local rows = {}
    for _, r in ipairs(set.rows) do if type(data[r[1]]) == "number" then rows[#rows + 1] = r end end
    return { module = m, path = path, rows = rows, data = data, size = set.size }
end

-- The frames another one can take its width or height from: every box on the screen but its own, by name.
function M.MatchChoices(e)
    local out = { { value = "", label = L.MOVERS_MATCH_NONE } }
    for _, other in ipairs(M:GetEntries()) do
        if other ~= e and M.Usable(other) then out[#out + 1] = { value = other.key, label = M:LabelOf(other) or other.key } end
    end
    table.sort(out, function(a, b) return a.value ~= "" and b.value ~= "" and a.label < b.label or (a.value == "" and b.value ~= "") end)
    return out
end

-- Gives frame e the width or the height ("width" | "height") of the frame with key `to`, as it stands on the screen: the
-- setting is scaled by how much wider the other one is, so a frame drawn at another scale comes out right too. Returns the
-- new value of the setting, or nil when one of the two has no such size.
function M:MatchSize(e, to, side)
    local spec, other = M.PopupSpec(e), self:GetEntry(to)
    local key = spec and spec.size and spec.size[side]
    local mine, theirs = M.Usable(e), other and M.Usable(other)
    if not (key and mine and theirs) or InCombatLockdown() then return nil end
    local function span(f)
        local v = side == "width" and f:GetWidth() or f:GetHeight()
        return v * f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    end
    local now, want = span(mine), span(theirs)
    local row
    for _, r in ipairs(spec.rows) do if r[1] == key then row = r end end
    if not row or now <= 0 or want <= 0 then return nil end
    local step = row[5]
    local v = math.floor(spec.data[key] * want / now / step + 0.5) * step
    v = math.max(row[3], math.min(row[4], v))
    ns.DB:Set(spec.module, spec.path .. "." .. key, v)
    self:SyncOverlay(e.key)
    return v
end

local POINTS = {}
for _, pt in ipairs({ "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }) do
    POINTS[#POINTS + 1] = { value = pt, label = L["ANCHOR_" .. pt] }
end

local popup, row
local function build()
    local p = CreateFrame("Frame", "VortexUI_MoverPopup", UIParent)
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    p:SetClampedToScreen(true)
    p:EnableMouse(true)
    p:SetWidth(280)
    p.title = W.Text(p, "heading", "text.primary")
    p.title:SetPoint("TOPLEFT", 12, -10)
    p.close = W:IconButton(p, "close", 18, L.CLOSE)
    p.close:SetPoint("TOPRIGHT", -6, -6)
    p.close.onClick = function() p:Hide() end
    p.rows = {}
    -- exact position: anchor point and X / Y offsets (UIParent units), applied live
    p.anchor = W:Dropdown(p, POINTS, nil, 256)
    p.anchorLabel = W.Text(p, "body", "text.secondary")
    p.anchorLabel:SetText(L.AB_ANCHOR)
    p.x, p.y = row(p, "x"), row(p, "y")
    p.x.label:SetText(L.OFFSET_X); p.y.label:SetText(L.OFFSET_Y)
    -- the same width or height as another frame, written once
    p.matchW, p.matchH = W:Dropdown(p, {}, nil, 256), W:Dropdown(p, {}, nil, 256)
    p.matchWLabel, p.matchHLabel = W.Text(p, "body", "text.secondary"), W.Text(p, "body", "text.secondary")
    p.matchWLabel:SetText(L.MOVERS_MATCH_WIDTH); p.matchHLabel:SetText(L.MOVERS_MATCH_HEIGHT)
    -- the frame this one moves with (Links.lua)
    p.linkLabel = W.Text(p, "body", "text.secondary")
    p.linkLabel:SetText(L.MOVERS_LINK)
    p.link = W:Dropdown(p, {}, nil, 256)
    -- hide, for the frames whose opacity Movers owns
    p.hideLabel = W.Text(p, "body", "text.secondary")
    p.hideLabel:SetText(L.MOVERS_HIDE)
    p.hide = W:Toggle(p)
    p.all = W:Button(p, L.MOVERS_SETTINGS, "secondary", "cog", 256)
    Skin:Register(p, function(self)
        Skin:Panel(self, "raised", { border = "border.strong", round = W.Metrics.radius.card, shadow = 16 })
    end)
    p:Hide()
    return p
end

function row(p, i)
    local r = p.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, p)
    r:SetSize(256, 40)
    r.label = W.Text(r, "body", "text.secondary")
    r.label:SetPoint("TOPLEFT", 0, 0)
    r.slider = W:Slider(r, 0, 1, 1)
    r.slider:SetWidth(256)
    r.slider:SetPoint("TOPLEFT", 0, -16)
    p.rows[i] = r
    return r
end

function M:OpenPopup(e, anchor)
    popup = popup or build()
    local spec = M.PopupSpec(e)
    popup.title:SetText(M:LabelOf(e) or e.key)
    local y = -34
    for _, r in ipairs(popup.rows) do r:Hide() end
    for i, def in ipairs(spec and spec.rows or {}) do
        local r = row(popup, i)
        local key, label, lo, hi, step = def[1], def[2], def[3], def[4], def[5]
        r.label:SetText(L[label])
        r.slider.min, r.slider.max, r.slider.step, r.slider.unit = lo, hi, step, def[6]
        r.slider:SetValue(spec.data[key])
        r.slider.onChange = function(_, v)
            if InCombatLockdown() then return end
            ns.DB:Set(spec.module, spec.path .. "." .. key, v)
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 12, y)
        r:Show()
        y = y - 44
    end
    y = M.PlaceMatchRows(popup, e, spec, y)
    y = M.PlacePositionRows(popup, e, y)
    y = M.PlaceLinkRow(popup, e, y)
    y = M.PlaceHideRow(popup, e, y)
    popup.all:ClearAllPoints()
    popup.all:SetPoint("TOPLEFT", 12, y - 4)
    popup.all.onClick = function()
        popup:Hide()
        M.OpenSettings(e)
    end
    popup:SetHeight(-y + 44)
    popup:ClearAllPoints()
    if anchor then popup:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0) else popup:SetPoint("CENTER") end
    popup.entry, popup.spec = e, spec
    popup:Show()
    return popup
end

-- "Same width as" and "Same height as" under the size rows, for the frames that have such a setting; returns the next y. A
-- pick is carried out at once and the list goes back to "pick a frame": it is a deed, not a state.
function M.PlaceMatchRows(p, e, spec, y)
    for _, it in ipairs({ { p.matchW, p.matchWLabel, "width" }, { p.matchH, p.matchHLabel, "height" } }) do
        local drop, label, side = it[1], it[2], it[3]
        local can = spec ~= nil and spec.size ~= nil and spec.size[side] ~= nil
        drop:SetShown(can); label:SetShown(can)
        if can then
            label:ClearAllPoints(); label:SetPoint("TOPLEFT", 12, y)
            drop:ClearAllPoints(); drop:SetPoint("TOPLEFT", 12, y - 16)
            drop.items = M.MatchChoices(e)
            drop:SetValue("")
            drop.onChange = function(d, v)
                if v == "" then return end
                local now = M:MatchSize(e, v, side)
                d:SetValue("")
                -- the slider of that setting shows what it has become
                for i, def in ipairs(spec.rows) do
                    if now and def[1] == spec.size[side] and p.rows[i] then p.rows[i].slider:SetValue(now) end
                end
            end
            y = y - 50
        end
    end
    return y
end

-- Anchor + X / Y rows under the size rows; returns the next y. Hidden for frames that cannot be placed (combat).
function M.PlacePositionRows(p, e, y)
    local pos = M.PositionOf(e)
    p.anchor:SetShown(pos ~= nil); p.anchorLabel:SetShown(pos ~= nil); p.x:SetShown(pos ~= nil); p.y:SetShown(pos ~= nil)
    if not pos then return y end
    local sw, sh = math.floor(UIParent:GetWidth()), math.floor(UIParent:GetHeight())
    p.anchorLabel:ClearAllPoints(); p.anchorLabel:SetPoint("TOPLEFT", 12, y)
    p.anchor:ClearAllPoints(); p.anchor:SetPoint("TOPLEFT", 12, y - 16)
    p.anchor:SetValue(pos.point)
    p.anchor.onChange = function(_, v)
        if InCombatLockdown() then return end
        -- the frame stays where it is; only the corner its offsets count from changes (it jumped to the edge)
        local ox, oy = M.SetAnchorKeepingPlace(e, v)
        if ox then p.x.slider:SetValue(ox); p.y.slider:SetValue(oy) end
    end
    y = y - 50
    for _, it in ipairs({ { p.x, "x", sw }, { p.y, "y", sh } }) do
        local r, key, span = it[1], it[2], it[3]
        r.slider.min, r.slider.max, r.slider.step = -span, span, 1
        r.slider:SetValue(pos[key])
        r.slider.onChange = function(_, v)
            if InCombatLockdown() then return end
            if key == "x" then M.SetPosition(e, nil, v, nil) else M.SetPosition(e, nil, nil, v) end
        end
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 12, y); r:Show()
        y = y - 44
    end
    return y
end

-- The "Moves with" picker under the position rows; returns the next y.
function M.PlaceLinkRow(p, e, y)
    local can = M.PositionOf(e) ~= nil
    p.link:SetShown(can); p.linkLabel:SetShown(can)
    if not can then return y end
    p.linkLabel:ClearAllPoints(); p.linkLabel:SetPoint("TOPLEFT", 12, y)
    p.link:ClearAllPoints(); p.link:SetPoint("TOPLEFT", 12, y - 16)
    p.link.items = M.LinkChoices(e)
    local function current() local to = M.LinkTarget(e.key); return to and to.key or "" end
    p.link:SetValue(current())
    p.link.onChange = function(d, v)
        if InCombatLockdown() or not M:SetLink(e.key, v ~= "" and v or nil) then d:SetValue(current()) end
    end
    return y - 50
end

-- The Hide switch under the position rows; returns the next y.
function M.PlaceHideRow(p, e, y)
    local can = M.CanHide(e)
    p.hide:SetShown(can); p.hideLabel:SetShown(can)
    if not can then return y end
    p.hideLabel:ClearAllPoints(); p.hideLabel:SetPoint("TOPLEFT", 12, y - 2)
    p.hide:ClearAllPoints(); p.hide:SetPoint("TOPRIGHT", -12, y)
    p.hide:SetValue(M.IsHidden(e))
    p.hide.onChange = function(t, v)
        if InCombatLockdown() or not M:SetHidden(e.key, v) then t:SetValue(M.IsHidden(e)) end
    end
    return y - 28
end

function M:ClosePopup() if popup then popup:Hide() end end
