local _, ns = ...
local M = ns.modules.Quests
local Skin, Media, Theme, W, Style = ns.Skin, ns.Media, ns.Theme, ns.Widgets, ns.Style

--[[ How the quest list looks. The game builds, measures and orders it; what could change a height is set before it measures
    (its two font objects, and the title of a block when the block is handed out), and everything else is colour, or a picture of
    ours beside one of the game's that is out of sight. So no text ever lies on another, and nothing the game wrote is replaced.

    One heading with the accent's line, sections with a quiet one, a title in white, and colour only where it says something: the
    quest your arrow follows, what is ready to hand in, a count that moves, a level that is not yours. ]]
local WHITE = Media.textures.WHITE
local LINE_SIZE, HEADER_SIZE = 12, 14 -- the game's own sizes at the text size 12 of its Edit Mode

local function on() return M:IsEnabled() and M.db.restyle and true or false end
M.LookOn = on

---------------------------------------------------------------- fonts
local fontWas = {} -- [font object] = { path, size, flags, shadow x, shadow y } before Vortex set it
local bigger = 0   -- how much larger than 12 the text size of Edit Mode is
local titleFont

local function setFont(font, spec, role)
    if not (font and font.SetFont) then return end
    if not fontWas[font] and font.GetFont then
        local p, s, f = font:GetFont()
        local sx, sy = 0, 0
        if font.GetShadowOffset then sx, sy = font:GetShadowOffset() end
        fontWas[font] = { p, s, f, sx, sy }
    end
    local path, size = Theme:Font(role, spec.size + bigger)
    if spec.font and spec.font ~= "" then path = Media:Font(spec.font) end
    Skin.SetFont(font, path, size, Skin.OUTLINES[spec.outline] or "")
    if spec.shadow then font:SetShadowOffset(1, -1) else font:SetShadowOffset(0, 0) end
end

local function setFonts()
    local db = M.db
    setFont(ObjectiveTrackerHeaderFont, db.header, "heading")
    setFont(ObjectiveTrackerLineFont, db.objective, "body")
    if not titleFont then
        titleFont = CreateFont("VortexUIQuestTitle")
        titleFont:SetJustifyH("LEFT"); titleFont:SetJustifyV("TOP")
        titleFont:SetShadowColor(0, 0, 0, 0.9)
    end
    setFont(titleFont, db.objective, "heading")
end

local function restoreFonts()
    for font, was in pairs(fontWas) do
        if font ~= titleFont and was[1] then
            font:SetFont(was[1], was[2], was[3] or "")
            if font.SetShadowOffset then font:SetShadowOffset(was[4] or 0, was[5] or 0) end
        end
    end
    fontWas = {}
end

-- "ObjectiveTrackerFont14": the text size of Edit Mode is one of the game's fonts; ours grows with it.
function M.FontStep(font, given)
    local name = type(given) == "table" and given.GetName and given:GetName() or given
    local size = type(name) == "string" and tonumber(name:match("^ObjectiveTrackerFont(%d+)$"))
    if not size then return nil end
    return math.max(0, size - (font == ObjectiveTrackerHeaderFont and HEADER_SIZE or LINE_SIZE))
end

-- The game hands its font objects a new font and measures right after: ours goes on in between.
local function onTextSize(font, given)
    if not on() then return end
    bigger = M.FontStep(font, given) or bigger
    setFonts()
end

---------------------------------------------------------------- headings
local rules = setmetatable({}, { __mode = "k" }) -- [heading] = the line under it
local folds = setmetatable({}, { __mode = "k" }) -- [button of the game] = our picture on it

local FOLD = 18
local function foldLook(button)
    local g = folds[button]
    if g then ns.Icons:Tint(g, g.hover and "accent.primary" or "text.primary") end
end

-- The game's red and gold buttons keep their place and their click; their pictures give way to one of ours.
local function dressButton(button, icon, show, x)
    if not (button and button.GetNormalTexture) then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
        local tex = button[get] and button[get](button)
        if tex then if show then Skin:HideRegion(tex) else Skin:Restore(tex) end end
    end
    local g = folds[button]
    if not show then if g then g:Hide(); g.shade:Hide() end return end
    if not g then
        g = W.Icon(button, icon, FOLD, "text.primary", "ARTWORK")
        g:SetPoint("CENTER", x or 0, 0)
        g.shade = W.Icon(button, icon, FOLD, "bg.overlay", "BORDER") -- (dark under light shows on any ground)
        g.shade:SetPoint("CENTER", g, 1, -1)
        folds[button] = g
        ns.HookScript(button, "OnEnter", function() g.hover = true; foldLook(button) end)
        ns.HookScript(button, "OnLeave", function() g.hover = false; foldLook(button) end)
    end
    if g.icon ~= icon then g.icon = icon; ns.Icons:Apply(g, icon, FOLD); ns.Icons:Apply(g.shade, icon, FOLD) end
    g:Show(); g.shade:Show()
    foldLook(button)
end

-- owner: what folds under the heading; main: the one over the whole list. The light that runs over a new heading is the
-- game's gold bar once more: it brings the bar's own alpha back, so both are taken away, not made clear.
function M.HeaderLook(h, owner, main, show)
    if not (h and h.CreateTexture) then return end
    for _, key in ipairs({ "Background", "Glow", "Shine" }) do
        if h[key] then h[key]:SetShown(not show) end
    end
    local folded = owner and owner.IsCollapsed and owner:IsCollapsed()
    dressButton(h.MinimizeButton, folded and "chevron-right" or "chevron-down", show, main and 3) -- (all in one column)
    dressButton(h.FilterButton, "filter", show, 3)
    local t = rules[h]
    if not show then
        if t then t:Hide() end
        if h.Text then Skin:Restore(h.Text) end
        return
    end
    if h.Text then
        Skin.RecordFont(h.Text)
        if type(M.db.header.color) == "table" then h.Text:SetTextColor(Skin:SpecColor(M.db.header.color))
        else h.Text:SetTextColor(1, 1, 1, main and 1 or 0.78) end
    end
    if not t then
        t = h:CreateTexture(nil, "ARTWORK", nil, 1)
        t:SetTexture(WHITE)
        t:SetPoint("BOTTOMLEFT", 6, 2)
        t:SetPoint("BOTTOMRIGHT", 0, 2)
        rules[h] = t
    end
    t:SetHeight(Skin.Pixels(t, main and 2 or 1))
    if main then Skin:Gradient(t, "HORIZONTAL", "accent.primary", "accent.primary", 0.95, 0)
    else Skin:Gradient(t, "HORIZONTAL", "text.primary", "text.primary", 0.22, 0) end
    t:Show()
end

---------------------------------------------------------------- titles and lines
local titled = setmetatable({}, { __mode = "k" }) -- [title] = true while it wears our font object
local dots = setmetatable({}, { __mode = "k" })   -- [line] = the dot in place of the game's dash

-- Before the game writes and measures a title (a hook on the module's GetBlock).
local function onBlock(module, id, template)
    if not (on() and titleFont and type(module.usedBlocks) == "table") then return end
    local blocks = module.usedBlocks[template or module.blockTemplate]
    local title = blocks and blocks[id] and blocks[id].HeaderText
    if title and not titled[title] then
        titled[title] = true
        Skin.WearFont(title, titleFont)
    end
end

local function trackedQuest() return C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID() end

local written = {} -- [questID] = { r, g, b } the game wrote into its title (WoW Forever): how hard it is for you

-- r, g, b of a title. questID: nil for what is not a quest of your log.
function M.TitleColor(questID)
    local db = M.db
    if questID and questID == trackedQuest() then return Theme:Color("accent.text") end
    if questID and db.difficulty and GetQuestDifficultyColor then
        local _, level = M.LevelTag(questID)
        local c = written[questID] or level and GetQuestDifficultyColor(level)
        local own = c and c.r > 0.9 and c.g > 0.75 and c.b < 0.3 -- (yellow, or gold: your own level, nothing to tell)
        if c and not own then return c.r, c.g, c.b end
    end
    return Theme:Color("text.primary")
end

-- "3/10 Holy Water", "Holy Water: 3/10" with the count in the accent colour; nil: no count, or marked already.
function M.MarkCount(text)
    if ns.Secret.IsSecret(text) or type(text) ~= "string" or text:find("|c", 1, true) then return nil end
    local a, b = text:find("^%d[%d.,]*/%d[%d.,]*")
    if not a then a, b = text:find("%d[%d.,]*/%d[%d.,]*$") end
    if not a then return nil end
    local r, g, bl = Theme:Color("accent.text")
    return ("%s|cff%02x%02x%02x%s|r%s"):format(text:sub(1, a - 1), r * 255, g * 255, bl * 255, text:sub(a, b), text:sub(b + 1))
end

local function dressDash(line, show)
    local dash, dot = line.Dash, dots[line]
    if not (dash and dash.GetText) then return end
    if not show then
        if dot then dot:Hide() end
        Skin:Restore(dash)
        return
    end
    if not dot then
        dot = line:CreateTexture(nil, "ARTWORK")
        dot:SetTexture(Media.textures.MASK_CIRCLE)
        dot:SetSize(4, 4)
        dot:SetPoint("LEFT", dash, "LEFT", 1, 0)
        dots[line] = dot
    end
    Skin:HideRegion(dash)
    W.Color(dot, "text.muted")
    dot:SetShown(dash:IsShown() and (dash:GetText() or "") ~= "")
end

local function dressLine(line, show, finished)
    dressDash(line, show)
    local text = line.Text
    if not (show and text and text.GetText) then return end
    if finished then text:SetTextColor(Theme:Color("state.success")) return end
    local spent = text.colorStyle and OBJECTIVE_TRACKER_COLOR and text.colorStyle == OBJECTIVE_TRACKER_COLOR.Complete
    if type(M.db.objective.color) == "table" and not spent then text:SetTextColor(Skin:SpecColor(M.db.objective.color)) end
    local marked = not spent and M.MarkCount(text:GetText())
    if marked then text:SetText(marked) end
end

-- The level in front of a title makes it longer: where that would start a line the game has not made room for, it stays out.
local function levelTag(title, questID)
    local text, prefix = title:GetText(), M.LevelTag(questID)
    if not prefix or type(text) ~= "string" or text:find("^|?c?%x*%[") then return end
    local height = title:GetStringHeight()
    title:SetText(prefix .. text)
    if (title:GetStringHeight() or 0) > (height or 0) + 1 then title:SetText(text) end
end

-- The round button of a quest: its gold and brown go, a kind with a colour of its own (campaign, weekly, important) keeps it.
local POI = "^ui%-questpoi%-questnumber"
local function dressPoint(b, tracked, show)
    local tex = b and b.NormalTexture
    if not (tex and tex.GetAtlas) then return end
    for _, t in ipairs({ tex, b.PushedTexture }) do
        local ours = show and (t:GetAtlas() or ""):lower():find(POI) ~= nil
        t:SetDesaturated(ours)
        if not ours then t:SetVertexColor(1, 1, 1)
        elseif tracked then t:SetVertexColor(Theme:Color("accent.primary"))
        else t:SetVertexColor(0.62, 0.65, 0.74) end
    end
end

-- WoW Forever writes the colour of a quest's level into the title itself, and the level in front of it. The words stay as they
-- are, so they take the room they were given: the colour becomes ours, and the level steps back.
function M.PlainTitle(text, questID)
    if ns.Secret.IsSecret(text) or type(text) ~= "string" then return nil end
    local red, green, blue = text:match("^|c%x%x(%x%x)(%x%x)(%x%x)%[")
    if red and questID and text:find("|r$") then
        written[questID] = { r = tonumber(red, 16) / 255, g = tonumber(green, 16) / 255, b = tonumber(blue, 16) / 255 }
    end
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", "")
    local tag = plain:match("^%[%d+[^%]]*%]")
    if tag then plain = "|cff9a9da8" .. tag .. "|r" .. plain:sub(#tag + 1) end
    return plain ~= text and plain or nil
end

function M.BlockLook(block, isQuest, show)
    local title = block.HeaderText
    local questID = isQuest and type(block.id) == "number" and block.id or nil
    if title and title.GetText then
        if not show then
            if titled[title] then titled[title] = nil; Skin.WearFont(title, ObjectiveTrackerLineFont) end
        elseif not block.isHighlighted then
            if questID and M.db.level then levelTag(title, questID) end
            local plain = questID and M.PlainTitle(title:GetText(), questID)
            if plain then title:SetText(plain) end
            title:SetTextColor(M.TitleColor(questID))
        end
    end
    dressPoint(block.poiButton, questID and questID == trackedQuest(), show)
    local finished = questID and C_QuestLog.IsComplete(questID)
    if block.ForEachUsedLine then block:ForEachUsedLine(function(line) dressLine(line, show, finished) end) end
end

---------------------------------------------------------------- bars and buttons
local BAR_ART = { "BorderLeft", "BorderRight", "BorderMid", "BarFrame", "BarFrame2", "BarFrame3", "BarGlow", "Sheen",
    "Starburst", "IconBG" }
local barDone = setmetatable({}, { __mode = "k" })
local EDGE = Style.Border()

local function dressBar(holder)
    local bar = holder.Bar
    if not (bar and bar.SetStatusBarTexture) then return end
    if not barDone[bar] then
        barDone[bar] = true
        for _, key in ipairs(BAR_ART) do if bar[key] then Skin:KeepHidden(bar[key]) end end
        local fill = bar:GetStatusBarTexture()
        for _, r in ipairs({ bar:GetRegions() }) do -- (the blue behind the bar has no name)
            if r ~= fill and r ~= bar.Icon and r.GetDrawLayer and r:GetDrawLayer() == "BACKGROUND" then Skin:HideRegion(r) end
        end
        if bar.Label then bar.Label:SetDrawLayer("OVERLAY") end
    end
    local db = M.db
    Skin:StatusBar(bar, { texture = db.bar ~= "" and Media:Bar(db.bar) or Theme:Bar() })
    bar:SetStatusBarColor(ns.Util.BarColor(Theme:Color("accent.primary")))
    Skin:LiveEdge(bar, nil, 0.45)
    Skin:Clip(bar, bar:GetStatusBarTexture(), true); Skin:Clip(bar, bar.vuiTail, true)
    Skin:BorderSpec(bar, EDGE)
    local label = bar.Label or holder.Label
    if label then Skin:TextSpec(label, db.objective, "number", "text.primary") end
end

-- The item of a quest and the button that finds a group for it.
local function dressEdgeButton(b)
    local icon = b.icon
    if icon and b.Count then
        Skin:KeepHidden(b.NormalTexture)
        if b.GetPushedTexture then Skin:HideRegion(b:GetPushedTexture()) end
        Skin:IconFrame(b, icon, EDGE)
        Skin:TextSpec(b.Count, M.db.objective, "number")
    elseif b.Icon and b.GetNormalTexture then
        for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
            local tex = b[get](b)
            if tex then Skin:HideRegion(tex) end
        end
        Skin:Backdrop(b, { alpha = 0.7 }, "bg.raised")
        Skin:BorderSpec(b, EDGE)
    end
end

---------------------------------------------------------------- the ground behind the list
-- A soft pool of shade without an edge: white words stay readable over snow and sand.
local shade
local function dressShade(f, show)
    local alpha = show and M.db.shade or 0
    if not shade then
        if alpha == 0 or not f.NineSlice then return end
        shade = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        shade:SetTexture(Media.textures.SOFT_GLOW)
        shade:SetPoint("TOPLEFT", f.NineSlice, "TOPLEFT", -50, 46)
        shade:SetPoint("BOTTOMRIGHT", f.NineSlice, "BOTTOMRIGHT", 60, -50)
    end
    shade:SetVertexColor(0, 0, 0, alpha)
    shade:SetShown(alpha > 0 and not (f.IsCollapsed and f:IsCollapsed()))
end

---------------------------------------------------------------- a section, after the game has laid it out
function M.ModuleLook(module, isQuest)
    local show, list = on(), ObjectiveTrackerFrame
    M.HeaderLook(module.Header, module, false, show)
    if module.EnumerateActiveBlocks then
        module:EnumerateActiveBlocks(function(block) M.BlockLook(block, isQuest, show) end)
    end
    if show then
        for _, key in ipairs({ "usedProgressBars", "usedTimerBars" }) do
            for _, holder in pairs(module[key] or {}) do dressBar(holder) end
        end
        for _, b in pairs(module.usedRightEdgeFrames or {}) do dressEdgeButton(b) end
    end
    if list then dressShade(list, show) end
end

function M.ListLook()
    local list = ObjectiveTrackerFrame
    if not list then return end
    if on() then setFonts() else restoreFonts() end
    M.HeaderLook(list.Header, list, true, on())
    dressShade(list, on())
end

---------------------------------------------------------------- what the game does by itself, and we follow
function M.HookSection(module, isQuest)
    if module.GetBlock then ns.Hook(module, "GetBlock", onBlock) end
    -- under the pointer the game lights a title up, and gives it its gold back when the pointer goes
    if module.OnBlockHeaderLeave then
        ns.Hook(module, "OnBlockHeaderLeave", function(_, block) if on() then M.BlockLook(block, isQuest, true) end end)
    end
    if module.Header and module.Header.SetCollapsed then
        ns.Hook(module.Header, "SetCollapsed", function(h) M.HeaderLook(h, module, false, on()) end)
    end
end

function M.HookList(list)
    for _, font in ipairs({ ObjectiveTrackerLineFont, ObjectiveTrackerHeaderFont }) do
        local given = font.GetFontObject and font:GetFontObject()
        bigger = given and M.FontStep(font, given) or bigger
        ns.Hook(font, "SetFontObject", onTextSize)
    end
    if list.Header and list.Header.SetCollapsed then ns.Hook(list.Header, "SetCollapsed", function() M.ListLook() end) end
end
