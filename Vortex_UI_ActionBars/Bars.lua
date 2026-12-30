local _, ns = ...
local scaleHooked = setmetatable({}, { __mode = "k" }) -- Blizzard buttons with our SetScale hook (rule 2)
local L, Skin, Theme = ns.L, ns.Skin, ns.Theme
local M = ns:GetModule("ActionBars")

--[[ Bars (vortex mode): every bar is a SecureHandlerStateTemplate header Vortex owns. Blizzard's buttons are
    handed to the headers, Blizzard's bar frames are parked in a hidden frame.

    Taint rule. A Blizzard action button re-reads its action whenever one of its attributes changes
    (OnAttributeChanged -> UpdateAction writes self.action). If addon code changed the attribute, that write is
    tainted and later secure updates in combat that read self.action are blocked. So Vortex never calls
    SetAttribute, SetParent, SetPoint, Show or Hide on a Blizzard button from addon code: it stores the wanted
    layout as plain attributes on its own header and runs one restricted snippet (SecureHandlerExecute), which
    applies them through frame handles. The secure environment executes the snippet, so every button change and
    every OnAttributeChanged it triggers stays secure. Bar 1 pages the same way, in the header's _onstate-page
    snippet driven by a state driver. Layout itself only runs out of combat (ns.Combat:Run). ]]
local B = {}
M.BarsEngine = B

-- A part of the layout with a name of its own in /vortex perf: all bars together are the longest step of the login.
local function timed(what, fn, ...) return ns.Perf.Call("ActionBars/Bars.lua", what, fn, ...) end

-- Show empty slots: the snippet sets bit 1024 of the button's showgrid mask (Blizzard uses 1, 2 and 4).
local headers, parking = {}, nil
function M.GetHeader(key) return headers[key] end

-- Pass 1 sets attributes on every button (each one makes Blizzard re-run its bar's UpdateShownButtons), pass 2
-- places and shows them, so the visibility we set last is the one that stays. Every attribute written makes the game look at
-- the button again (Show() without "true" writes one as well), so only what differs is.
local LAYOUT = [[
    local total = self:GetAttribute("pb-total") or 0
    local shown = self:GetAttribute("pb-shown") or 0
    local w = self:GetAttribute("pb-w") or 36
    local h = self:GetAttribute("pb-h") or 36
    local pad = self:GetAttribute("pb-pad") or 0
    local page = self:GetAttribute("pb-page")
    local flyout = self:GetAttribute("pb-flyout")
    local grid = self:GetAttribute("pb-grid")
    local empty = (self:GetAttribute("pb-empty") or grid) and true or false
    local mouse = not self:GetAttribute("pb-through")
    local kind = self:GetAttribute("pb-kind")
    if empty and not grid and kind == "action" then -- a bar with nothing on it shows no slots
        empty = false
        for n = 1, shown do
            local b = self:GetFrameRef("b" .. n)
            local p = b and (page or b:GetAttribute("actionpage") or self:GetAttribute("actionpage") or GetActionBarPage())
            if b and HasAction(b:GetID() + (p - 1) * 12) then empty = true end
        end
    end
    local layout = self:GetAttribute("pb-layout") or ""
    for i = 1, total do
        local b = self:GetFrameRef("b" .. i)
        if b then
            b:SetParent(self)
            if page and b:GetAttribute("actionpage") ~= page then b:SetAttribute("actionpage", page) end
            if flyout and b:GetAttribute("flyoutDirection") ~= flyout then b:SetAttribute("flyoutDirection", flyout) end
            local g = b:GetAttribute("showgrid") or 0
            local has = floor(g / 1024) % 2 == 1
            if empty and not has then b:SetAttribute("showgrid", g + 1024)
            elseif has and not empty then b:SetAttribute("showgrid", g - 1024) end
            b:EnableMouse(mouse)
        end
    end
    local i = 0
    for x, y in gmatch(layout, "([%-%d%.]+),([%-%d%.]+);") do
        i = i + 1
        local b = self:GetFrameRef("b" .. i)
        if b then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", self, "TOPLEFT", pad + tonumber(x), -(pad + tonumber(y)))
            b:SetScale(1) -- Blizzard's Edit Mode "icon size" scales its buttons; Vortex sizes them itself
            b:SetWidth(w)
            b:SetHeight(h)
        end
    end
    for n = 1, total do
        local b = self:GetFrameRef("b" .. n)
        if b then
            if n > shown then
                b:Hide()
            elseif kind == "action" then
                local p = b:GetAttribute("actionpage") or self:GetAttribute("actionpage") or GetActionBarPage()
                local action = b:GetID() + (p - 1) * 12
                if empty or HasAction(action) then
                    b:Show(true)
                    if b:GetAttribute("statehidden") then b:SetAttribute("statehidden", nil) end
                else
                    b:SetAttribute("statehidden", nil)
                    b:Hide(true)
                end
            else
                b:Show(true)
                if b:GetAttribute("statehidden") then b:SetAttribute("statehidden", nil) end
            end
        end
    end
]]
B.LAYOUT = LAYOUT

-- Bar 1's page, in Blizzard's own order (ActionBarController_UpdateAll). Bonus bars only apply on page 1,
-- which the driver guarantees: manual [bar:N] states come first.
local PAGE = [[
    local page
    if newstate == "vehicle" then
        if HasVehicleActionBar() then page = GetVehicleBarIndex() end
    elseif newstate == "override" then
        if HasOverrideActionBar() then page = GetOverrideBarIndex() end
    elseif newstate == "temp" then
        if HasTempShapeshiftActionBar() then page = GetTempShapeshiftBarIndex() end
    elseif newstate == "possess" then
        if HasOverrideActionBar() then page = GetOverrideBarIndex()
        elseif HasBonusActionBar() then page = GetBonusBarIndex() end
    elseif strsub(newstate, 1, 1) == "b" then
        if HasBonusActionBar() and GetActionBarPage() == 1 then page = GetBonusBarIndex() end
    elseif strsub(newstate, 1, 1) ~= "p" then
        page = tonumber(newstate)
    end
    if not page or page < 1 then page = GetActionBarPage() end
    self:SetAttribute("actionpage", page)
    local total = self:GetAttribute("pb-total") or 0
    for i = 1, total do
        local b = self:GetFrameRef("b" .. i)
        if b then b:SetAttribute("actionpage", page) end
    end
]]
B.PAGE = PAGE

---------------------------------------------------------------- helpers
local function blizzardButton(def, i)
    local b = def.prefix and _G[def.prefix .. i]
    if type(b) == "table" and b.GetObjectType and not b:IsForbidden() then return b end
end

-- How many buttons a bar shows right now (stance: the forms the character has).
function B.Shown(def, b)
    local n = math.min(b.buttons, def.count)
    if def.kind == "stance" then n = math.min(n, tonumber(GetNumShapeshiftForms and GetNumShapeshiftForms()) or 0) end
    if def.kind == "items" then n = math.min(n, #M.itemIDs) end
    return n
end

-- Flyouts open away from the nearest screen edge, along the bar's cross axis.
function B.Flyout(b, cx, cy, sw, sh)
    local horizontal = b.grow == "RIGHT" or b.grow == "LEFT"
    if horizontal then return (cy or 0) < (sh or 768) / 2 and "UP" or "DOWN" end
    return (cx or 0) > (sw or 1024) / 2 and "LEFT" or "RIGHT"
end

-- "x,y;x,y;" for the restricted snippet (it has no table access to ours).
function B.Encode(points)
    local out = {}
    for i, p in ipairs(points) do out[i] = ("%.2f,%.2f;"):format(p[1], p[2]) end
    return table.concat(out)
end

---------------------------------------------------------------- header
local function header(def)
    local h = headers[def.key]
    if h then return h end
    h = CreateFrame("Frame", "VortexUI_ActionBar_" .. def.key, UIParent, "SecureHandlerStateTemplate")
    h.def = def
    h:SetSize(1, 1)
    h:SetClampedToScreen(true)
    if def.kind ~= "items" then
        for i = 1, def.count do
            local b = blizzardButton(def, i)
            if b then
                SecureHandlerSetFrameRef(h, "b" .. i, b)
                -- Edit Mode re-applies its icon size by scaling the button: that shrank Vortex bars (24 px
                -- buttons, bars bunched together). Undo it whenever it happens out of combat; the layout
                -- snippet also resets it in combat.
                if b.SetScale and not scaleHooked[b] then
                    scaleHooked[b] = true
                    ns.Hook(b, "SetScale", function(self, s)
                        if s ~= 1 and h.def and M:IsVortex() and not InCombatLockdown() then self:SetScale(1) end
                    end)
                end
                if not InCombatLockdown() and b.SetScale then b:SetScale(1) end
            end
        end
    end
    h:SetAttribute("pb-total", def.count)
    h:SetAttribute("pb-kind", (def.kind == nil) and "action" or def.kind)
    if def.page then h:SetAttribute("actionpage", def.page) end
    if def.key == "bar1" then h:SetAttribute("_onstate-page", PAGE) end
    headers[def.key] = h
    return h
end
function B.Header(key) return headers[key] end
function B.Headers() return headers end

-- Whether a rectangle (screen pixels: left, bottom, right, top) lies over one of the bars.
function M:BarAt(l, b, r, t)
    if not (self:IsEnabled() and self:IsVortex()) then return false end
    for _, h in pairs(headers) do
        local x, y, w, hh = h:GetRect()
        if h:IsShown() and x and not ns.Secret.IsSecret(x) then
            local s = h:GetEffectiveScale()
            if l < (x + w) * s and r > x * s and b < (y + hh) * s and t > y * s then return true end
        end
    end
    return false
end

-- Bars 6-8 the player uses in the game's own settings are switched on in Vortex once, so no bar is lost and none
-- is left behind as Blizzard's row of empty boxes in the middle of the screen (in-game screenshot, 8 Dec).
local GAME_TOGGLE = { bar6 = 5, bar7 = 6, bar8 = 7 } -- place in GetActionBarToggles()
function B.FollowGame()
    local on = { GetActionBarToggles() }
    if not (on[1] or on[2] or on[3] or on[4] or on[5] or on[6] or on[7]) then return end -- all off, or not known yet
    for key, i in pairs(GAME_TOGGLE) do
        local b = M.db.bars[key]
        if b.follow then
            b.follow = false
            if on[i] then b.enabled = true end
        end
    end
end

local function park()
    if parking then return end
    parking = CreateFrame("Frame", "VortexUI_ActionBarParking", UIParent)
    parking:Hide()
    for _, def in ipairs(M.BARS) do
        -- off in Vortex is off: the Blizzard bar does not appear in its place
        local bar = def.blizzard and _G[def.blizzard]
        if type(bar) == "table" and bar.SetParent and not bar:IsForbidden() then
            bar:SetParent(parking)
        end
    end
end

---------------------------------------------------------------- layout (out of combat)
-- Flames around a bar (General > Effects): none on a side another bar stands against. Bars are laid out one after the
-- other, so who stands against whom is looked at once, when the last of them has its place.
local FLAME = { neighbours = function()
    local out = {}
    for _, h in pairs(headers) do out[#out + 1] = h end
    return out
end }
local flameAsked
local function flameSoon()
    if flameAsked then return end
    flameAsked = true
    ns.After(0, function() flameAsked = nil; ns.Flame:Refresh("bars") end)
end

-- A bar with a page of its own and nothing on it shows no buttons: its background, border and flames would stand on the
-- screen as an empty box (seen in Forever, 29 Dec). They come with the first spell, and while something is dragged.
local dragging = false
function B.Bare(def, b, n)
    if n == 0 then return true end
    if def.kind or not def.page or b.showEmpty or dragging then return false end
    for i = 1, n do
        if C_ActionBar.HasAction((def.page - 1) * 12 + i) then return false end
    end
    return true
end

-- backdrop, border and flames are Vortex textures on Vortex's header
local function dress(h, def, b, changedOnly)
    local bare = B.Bare(def, b, B.Shown(def, b))
    if changedOnly and h.bare == bare then return end
    h.bare = bare
    local bd = b.backdrop
    Skin:Backdrop(h, { alpha = (bd.show and not bare) and bd.alpha or 0, color = bd.color, style = bd.style }, "bg.sunken")
    Skin:BorderSpec(h, bare and { style = "none", shadow = "none" } or b.border, "border.black")
    if bare then ns.Flame:Detach(h) else ns.Flame:Attach(h, "bars", FLAME) end
    flameSoon()
end

local function layoutNow(key)
    local def, b = M.BAR_BY_KEY[key], M.db.bars[key]
    if not def or not b then return end
    local h = header(def)
    if not b.enabled then
        UnregisterStateDriver(h, "visibility")
        h:Hide()
        flameSoon()
        return
    end
    local n = B.Shown(def, b)
    local points, W, H, w, hh = M.Layout(b, n)
    local pad = b.backdrop.show and b.backdrop.padding or 0
    local scale = b.scale > 0 and b.scale or 1
    -- The first time the bar is hidden until its buttons stand: the game updates a button it can see at every step of the
    -- way, a hidden one once, when the bar shows (60 of the 230 ms of a login, 30 Dec). The driver below shows it.
    local first = not h.stands
    if first then h.stands = true; h:Hide() end
    h:SetScale(scale)
    h:SetFrameStrata(b.strata)
    h:SetSize(math.max(1, W + pad * 2), math.max(1, H + pad * 2))
    h:ClearAllPoints()
    h:SetPoint(b.point, UIParent, b.point, b.x / scale, b.y / scale)
    local cx, cy = h:GetCenter()
    cx, cy = tonumber(cx), tonumber(cy)
    if not cy then -- not resolved yet: judge by the anchor
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        cx = b.point:find("LEFT") and 0 or b.point:find("RIGHT") and sw or sw / 2
        cy = b.point:find("BOTTOM") and 0 or b.point:find("TOP") and sh or sh / 2
    end
    if def.kind == "items" then
        M:LayoutItems(h, points, w, hh, pad, n) -- Extras.lua: Vortex's own buttons, plain frame calls
    else
        h:SetAttribute("pb-shown", n)
        h:SetAttribute("pb-w", w)
        h:SetAttribute("pb-h", hh)
        h:SetAttribute("pb-pad", pad)
        h:SetAttribute("pb-layout", B.Encode(points))
        h:SetAttribute("pb-empty", b.showEmpty or nil)
        h:SetAttribute("pb-through", b.clickThrough or nil)
        h:SetAttribute("pb-flyout", B.Flyout(b, cx, cy, UIParent:GetWidth(), UIParent:GetHeight()))
        if def.page then h:SetAttribute("pb-page", def.page) end
        timed("bar slots", SecureHandlerExecute, h, LAYOUT)
    end
    timed("bar look", dress, h, def, b)
    if key == "bar1" then timed("bar pages", B.Paging) end
    local when = M.VisibilityDriver(b, def.kind)
    timed("bar shows", RegisterStateDriver, h, "visibility", when)
    if first then
        local said = SecureCmdOptionParse(when)
        if said ~= "show" and said ~= "hide" then h:Show() end -- (a condition of the player's own that says neither)
    end
    B.Fade(h, true)
end

function M:RefreshBar(key)
    if not self:IsEnabled() or not self:IsVortex() or not headers[key] then return end
    ns.Combat:Run("ab.layout." .. key, layoutNow, key)
end

-- While an action is dragged, every bar shows its empty slots so it can be dropped anywhere; only the
-- secure layout snippet runs (a repaint only for a bar that was empty), once at the start and once at the end.
function B.Grid(on)
    dragging = on and true or false
    for _, def in ipairs(M.BARS) do
        local h = headers[def.key]
        if h and def.kind == nil then
            h:SetAttribute("pb-grid", dragging)
            SecureHandlerExecute(h, LAYOUT)
            if M.db.bars[def.key].enabled then dress(h, def, M.db.bars[def.key], true) end
        end
    end
end

-- A slot was filled or emptied: the bars look again which of their slots show. Nothing else of a bar changes.
function B.Fill()
    for _, def in ipairs(M.BARS) do
        local h, b = headers[def.key], M.db.bars[def.key]
        if h and def.kind == nil and b.enabled then
            SecureHandlerExecute(h, LAYOUT)
            dress(h, def, b, true)
        end
    end
end

-- Bar 1 paging: state driver plus the optional page arrows.
function B.Paging()
    local h = headers.bar1
    if not h then return end
    local sky = ns:Supports("skyriding")
    RegisterStateDriver(h, "page", M.PageDriver(M.db.paging, sky))
    M:UpdateArrows()
end

function M:RefreshPaging()
    if not self:IsEnabled() or not self:IsVortex() then return end
    ns.Combat:Run("ab.paging", B.Paging)
end

---------------------------------------------------------------- page arrows (bar 1)
-- /changeactionbar is a secure slash command, so the arrows are secure macro buttons that work in combat.
local function pageMacro(step)
    local parts = {}
    for page = 1, 6 do
        local to = (page - 1 + step) % 6 + 1
        parts[#parts + 1] = page == 6 and tostring(to) or ("[bar:%d] %d"):format(page, to)
    end
    -- the last clause has no condition: bar 6
    return "/changeactionbar " .. table.concat(parts, "; ")
end
B.PageMacro = pageMacro

local arrows
local function arrow(parent, step, label)
    local a = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    a:SetSize(16, 16)
    a:RegisterForClicks("AnyUp", "AnyDown")
    a:SetAttribute("type", "macro")
    a:SetAttribute("macrotext", pageMacro(step))
    a.text = a:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    a.text:SetPoint("CENTER")
    a.text:SetText(label)
    ns.Script(a, "OnEnter", function(self) self.text:SetTextColor(Theme:Color("accent.primary")) end)
    ns.Script(a, "OnLeave", function(self) self.text:SetTextColor(Theme:Color("text.secondary")) end)
    return a
end

function M:UpdateArrows()
    local h = headers.bar1
    if not h then return end
    if not arrows then
        arrows = CreateFrame("Frame", nil, h)
        arrows:SetSize(18, 44)
        arrows.up = arrow(arrows, 1, "+")
        arrows.down = arrow(arrows, -1, "-")
        arrows.up:SetPoint("TOP")
        arrows.down:SetPoint("BOTTOM")
        arrows.page = arrows:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        arrows.page:SetPoint("CENTER")
        ns.Events:On("ACTIONBAR_PAGE_CHANGED", arrows, function() M:UpdateArrows() end)
    end
    for _, fs in ipairs({ arrows.up.text, arrows.down.text, arrows.page }) do Skin:Text(fs, "number", "text.secondary", 12, "OUTLINE") end
    arrows.page:SetText(tostring(C_ActionBar.GetActionBarPage() or 1))
    if not InCombatLockdown() then
        arrows:ClearAllPoints()
        arrows:SetPoint("LEFT", h, "RIGHT", 4, 0)
        arrows:SetShown(M.db.paging.arrows and M.db.bars.bar1.enabled)
    end
end

---------------------------------------------------------------- fading
-- One 0.1 s ticker for every bar: hover (with linked bars), reveal (dragging something, spellbook open), combat.
local fading, ticker = {}, nil
local STEP = 0.2

local function cursorReveals()
    local kind = GetCursorInfo and GetCursorInfo()
    return kind == "spell" or kind == "item" or kind == "macro" or kind == "petaction" or kind == "mount"
        or kind == "flyout" or kind == "companion" or kind == "battlepet"
end

local function hovered(h)
    if h:IsMouseOver() then return true end
    local fly = SpellFlyout
    return fly and fly:IsShown() and fly:IsMouseOver() and fly:GetParent() and fly:GetParent():GetParent() == h or false
end

function B.State(h, linkedHover)
    local b = M.db.bars[h.def.key]
    local spellbook = PlayerSpellsFrame and PlayerSpellsFrame:IsShown()
    return {
        combat = InCombatLockdown() or UnitAffectingCombat("player"),
        hover = linkedHover or hovered(h),
        reveal = (b.vis.drag and cursorReveals()) or (b.vis.spellbook and spellbook) or M.keybindMode or false,
        -- out of combat but busy: a target, or a cast or channel of your own
        active = UnitExists("target") or UnitCastingInfo("player") ~= nil or UnitChannelInfo("player") ~= nil,
    }
end

local function tick()
    local db = M.db
    local anyLinked = false
    for key, h in pairs(headers) do
        if db.bars[key].vis.linked and h:IsVisible() and hovered(h) then anyLinked = true end
    end
    local reduce = ns.Anim and ns.Anim.ReduceMotion and ns.Anim:ReduceMotion()
    for h in pairs(fading) do
        local b = db.bars[h.def.key]
        local target = M.TargetAlpha(b.vis, B.State(h, b.vis.linked and anyLinked))
        local a = h:GetAlpha()
        if reduce or math.abs(a - target) <= STEP then a = target elseif a < target then a = a + STEP else a = a - STEP end
        h:SetAlpha(a)
    end
    M:TickPetRange() -- Buttons.lua: the parked pet bar no longer runs its own range timer
end

-- Bars that never fade leave the ticker; their alpha is set once.
function B.Fade(h, reset)
    local b = M.db.bars[h.def.key]
    local v = b.vis
    if v.fade or v.mouseover or v.linked then
        fading[h] = true
        if reset then h:SetAlpha(M.TargetAlpha(v, B.State(h))) end
    else
        fading[h] = nil
        h:SetAlpha(v.alpha)
    end
    if not ticker then ticker = ns.Ticker(0.1, function() ns.SafeCall(tick) end) end
end

---------------------------------------------------------------- Layout mode (Movers)
-- The bars being edited together in the settings (multi-select / Edit all), or nil.
function M.EditTargets()
    local C = ns.Config
    local page = C and C.pages and C.pages[M.key]
    if not (page and page.Targets) then return nil end
    local t = page:Targets()
    return type(t) == "table" and #t > 1 and t or nil
end

-- Layout mode drag of one bar of a multi-selection: the other selected bars move by the same offset, so the
-- group keeps its shape. Only plain offsets are shifted (each bar keeps its own anchor).
function M.MoveWithSelection(key, dx, dy)
    if (dx == 0 and dy == 0) or not (tonumber(dx) and tonumber(dy)) then return end
    local targets = M.EditTargets()
    if not targets then return end
    local inGroup = false
    for _, k in ipairs(targets) do if k == key then inGroup = true end end
    if not inGroup then return end
    local movers = ns:GetModule("Movers")
    if movers and movers.IsFollowing() then return end -- it moves because the frame it is attached to moved
    for _, k in ipairs(targets) do
        local b = k ~= key and M.db.bars[k]
        if b then
            b.x, b.y = b.x + dx, b.y + dy
            M:RefreshBar(k)
            if movers and movers.SyncOverlay then movers:SyncOverlay("ab." .. k) end
        end
    end
end

local function store(def)
    local key = def.key
    return {
        active = function() return M:IsEnabled() and M:IsVortex() and M.db.bars[key].enabled end,
        get = function()
            local b = M.db.bars[key]
            return { point = b.point, x = b.x, y = b.y, scale = b.scale, alpha = b.vis.alpha }
        end,
        set = function(s)
            local b = M.db.bars[key]
            local ox, oy, opoint, oscale = b.x, b.y, b.point, b.scale
            b.point, b.x, b.y = s.point or b.point, s.x or b.x, s.y or b.y
            if s.scale then b.scale = s.scale end
            -- a move (not a rescale, which re-derives the offsets) carries the rest of the selection along
            if b.point == opoint and b.scale == oscale then M.MoveWithSelection(key, b.x - ox, b.y - oy) end
            if s.alpha then b.vis.alpha = s.alpha end
        end,
        apply = function() M:RefreshBar(key) end,
        reset = function()
            local d, b = M.DEFAULTS.bars[key], M.db.bars[key]
            b.point, b.x, b.y, b.scale, b.vis.alpha = d.point, d.x, d.y, d.scale, d.vis.alpha
            M:RefreshBar(key)
        end,
    }
end

---------------------------------------------------------------- lifecycle
local function adopt()
    B.FollowGame()
    timed("game bars away", park)
    for _, def in ipairs(M.BARS) do
        timed("bar frame", header, def)
        local h = headers[def.key]
        local movers = ns:GetModule("Movers")
        if movers then movers:Register("ab." .. def.key, h, L[def.label], store(def)) end
        layoutNow(def.key)
    end
end

function M:EnableBars()
    ns.Combat:Run("ab.adopt", adopt)
    -- forms appear and disappear (talents, level ups): the stance bar follows, out of combat
    ns.Events:On("UPDATE_SHAPESHIFT_FORMS", self, function() self:RefreshBar("stance") end)
    -- an action placed on an empty slot must appear when empty slots are hidden
    -- (debounced: logging in or swapping specs changes every slot at once)
    ns.Events:On("ACTIONBAR_SHOWGRID", self, function() ns.Combat:Run("ab.grid", B.Grid, true) end)
    ns.Events:On("ACTIONBAR_HIDEGRID", self, function() ns.Combat:Run("ab.grid", B.Grid, false) end)
    -- (the event also comes for every icon a macro or a proc changes: only a slot that was filled or emptied matters)
    local pending
    local filled = {} -- [slot] = whether it held something when the bars were laid out last
    ns.Events:On("ACTIONBAR_SLOT_CHANGED", self, function(_, _, slot)
        if slot and slot > 0 then
            local has = C_ActionBar.HasAction(slot) and true or false
            if filled[slot] == has then return end
            filled[slot] = has
        end
        -- picking an action up empties its slot: no relayout while it is on the cursor (it flickered and hid
        -- the slot under the cursor); the drop ends the drag and HIDEGRID lays the bars out once
        if pending or (GetCursorInfo and GetCursorInfo()) then return end
        pending = true
        ns.After(0.2, function()
            pending = nil
            if self:IsEnabled() and self:IsVortex() then ns.Combat:Run("ab.fill", B.Fill) end
        end)
    end)
    ns.Events:On("PLAYER_SPECIALIZATION_CHANGED", self, function() self:Refresh() end)
end
