local _, ns = ...
local L = ns.L
local W, Skin, Media, Theme = ns.Widgets, ns.Skin, ns.Media, ns.Theme
local Config = ns.Config
local P, U = ns.Previews, ns.Util

--[[ The parts of the interface the setup goes through, one page each: who draws it, the real thing as a sample, and the
    settings that decide most of how it looks (rows of the module's own page, so nothing here has a life of its own).
    A part: module, samples = { kind, unit }, ... and the keys of its rows; "@" is the unit of the scope, units what a row
    of the page writes to. scale: how large the sample stands. A new module that draws something gets its line here. ]]
local function oneBar(n) return { type = "toggle", key = "bars.bar" .. n .. ".enabled", label = "AB_BAR" .. n } end
Config.SETUP_PARTS = {
    { module = "ActionBars", units = { "bar1", "bar2", "bar3" }, scale = 1.6, samples = { { "actionbar", "bar1" } },
      keys = { "shape", "feedback.pushed", "feedback.proc", oneBar(2), oneBar(3), oneBar(4), oneBar(5), oneBar(6), "border.style" } },
    { module = "UnitFrames", units = { "player", "target" }, scale = 1.6, samples = { { "unitframe", "player" }, { "unitframe",
        "target" } },
      keys = { "units.@.portrait", "units.@.bar.color", "units.@.width", "units.@.height", "units.@.texture", "units.@.border.style" } },
    { module = "CastBars", units = { "player", "target", "focus" }, scale = 1.6, samples = { { "castbar", "player" } },
      keys = { "bars.@.icon", "bars.@.classColor", "latency", "ticks", "bars.@.spark", "bars.@.flash", "bars.@.texture",
          "bars.@.border.style" } },
    { module = "GroupFrames", units = { "party", "raid", "large" }, scale = 1.15, samples = { { "groupframe", "party" } },
      keys = { "profiles.@.bar.color", "profiles.@.texture", "tanks.enabled", "pets.enabled", "profiles.@.highlight",
          "profiles.@.targetBorder",
          "profiles.@.showPlayer", "profiles.@.showSolo", "vcursive.enabled" } },
    { module = "NamePlates", units = { "enemy" }, scale = 1.9, samples = { { "nameplate", "enemy" } },
      keys = { "styles.@.color", "target.effect", "styles.@.width", "styles.@.height", "threat.enabled", "execute.enabled",
          "quest.icon" } },
    { module = "Auras", units = { "buffs", "debuffs" }, scale = 1.5, samples = { { "auras", "buffs" } },
      keys = { "shape", "durationFormat", "typeBorder", "colorByTime", "swipe", "desaturate", "private.enabled", "cancel",
          "border.style" } },
    { module = "Tracker", units = { "essential", "utility" }, scale = 1.6, samples = { { "tracker", "essential" } },
      keys = { "viewers.@.square", "viewers.@.layout.enabled", "viewers.@.keybinds", "viewers.@.rangeTint", "viewers.@.hideGCD",
          "viewers.@.readyGlow", "reminders.enabled", "viewers.@.border.style" } },
    { module = "DamageMeter", scale = 1.45, samples = { { "damagemeter" } },
      keys = { "meter.windows", "meter.barColor", "meter.rows", "meter.rowHeight", "bar.texture", "meter.iconStyle", "meter.valueFormat",
          "meter.bigTimer.enabled" } },
    { module = "Minimap", scale = 1.2, samples = { { "setup-minimap" } },
      keys = { "shape", "header", "zoneText", "clock", "coords", "bin", "binMode", "calendar", "mail", "fadeCombat", "border.style" } },
    { module = "Chat", scale = 1.35, samples = { { "setup-chat" } },
      keys = { {
          type = "toggle", label = "INST_TWO_CHATS", desc = "INST_TWO_CHATS_DESC", get = function() return Config.Setup:TwoChats() end,
          set = function(_, v) Config.Setup:UseTwoChats(v); Config.Setup:Refresh() end,
          hidden = function()
              local st = Config.Setup:State() -- (nil once the setup is done: its pages still hear of changes)
              return not st or st.layout ~= "vortex" or not Config.Setup:ChatRoom()
          end,
      }, "skinWindows", "pillTabs", "urls", "copyButton", "shortChannels", "roleIcons", "fade", "chatBar" } },
    { module = "Bags", scale = 1.1, samples = { { "setup-bags" } },
      keys = { "view", "newGlow", "quality", "upgrade", "junkDim", "bankWindow", "sortButton", "slotBorder.style" } },
    { module = "Quests", scale = 1.35, samples = { { "setup-quests" } },
      keys = { "arrow", "arrowStyle", "restyle", "difficulty", "minimap", "autoAccept", "autoTurnIn", "collapse" } },
    { module = "Tooltip", scale = 1.1, samples = { { "tooltip" } },
      keys = { "classBorder", "qualityBorder", "healthBar", "inspect", "itemCount", "vendorPrice", "anchor", "border.style" } },
    { module = "Skins", scale = 1.1, samples = { { "setup-windows" } },
      keys = { "titleStyle", "ownCharacter", "ownVault", "ownMerchant", "ownMail", "ownLoot", "ownGossip", "ownQuest", "worldMap",
          "microMenu", "microIcons", "microBorder.style" } },
    { module = "DataTexts", scale = 1.5, samples = { { "datatexts" } },
      keys = { "clock", "gold", "fps", "durability", "spec", "keystone", "bags", "supplies", "volume", "blocks" } },
}
--[[ What a version line brought, by page (its key: "theme", a part's module, "features", "places") and by feature. The setup marks it
    "New" for whoever finished the setup of an earlier version, until the page has been opened. Every release
    fills this in; lines older than the last few can go. ]]
Config.SETUP_NEW = {
    ["2.18"] = { "play" },
    ["2.17"] = {}, -- (room in full bags asks by itself, once they are full: nothing to choose here)
    ["2.16"] = { "DataTexts" },
    ["2.15"] = { "play" },
    ["2.14"] = {}, -- (the Studio has two pages more: nothing to choose here)
    ["2.13"] = {}, -- (icons are placed by dragging them in their samples: nothing to choose here)
    ["2.12"] = { "play" },
    ["2.11"] = { "play", "theme", "features" },
    ["2.10"] = { "theme", "Market" },
    ["2.9"] = { "theme", "GroupFrames", "DamageMeter", "Minimap", "Chat", "DataTexts", "features", "places", "Market", "CombatText",
        "Encounters" },
}
-- Whole features without a picture of their own, each with its switch.
Config.SETUP_FEATURES = { "MythicPlus", "Encounters", "CombatText", "GroupFinder", "PvP", "ItemLevel", "CooldownText", "SpellHistory",
    "Market", "Automation", "Sim", "AFK" }

-- The rows of a part as a schema for Config.BuildSchemaPage: the scope the "@" rows need, a heading, the rows.
function Config.PartRows(part)
    local all, out = {}, {}
    for _, item in ipairs(ns.options[part.module] or {}) do
        if item.type == "scope" and part.units then out[1] = item end
        for _, key in ipairs(item.keys or { item.key }) do if type(key) == "string" and not all[key] then all[key] = item end end
    end
    out[#out + 1] = { type = "header", label = "INST_STYLE", icon = "theme" }
    for _, key in ipairs(part.keys) do
        local item = type(key) == "table" and key or all[key]
        if item then out[#out + 1] = item end
    end
    return out
end

---------------------------------------------------------------- samples of the parts that have none on their page
local ITEMS = "Interface\\Icons\\"
local LOOT = { { "INV_Sword_39", 4 }, { "INV_Helmet_25", 3 }, { "INV_Chest_Plate06", 4 }, { "INV_Jewelry_Ring_36", 3 },
    { "INV_Boots_Plate_01", 2 },
    { "INV_Potion_51", 1 }, { "INV_Potion_54", 1 }, { "INV_Misc_Food_64", 1 }, { "INV_Scroll_03", 2 }, { "INV_Misc_Rune_01", 1 },
    { "INV_Fabric_Silk_01", 1 }, { "INV_Ingot_07", 2 }, { "INV_Misc_Herb_07", 1 }, { "INV_Enchant_ShardBrilliantLarge", 3 },
        { "INV_Misc_Bag_10", 2 } }
local ICE = { "WARRIOR", "PRIEST", "MAGE", "DRUID" }

local function icon(parent, size, file)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.tex:SetTexture(ITEMS .. file)
    return f
end
local function text(parent, role, token, x, y, str, justify)
    local fs = W.Text(parent, role, token, justify or "LEFT")
    fs:SetPoint(justify == "RIGHT" and "TOPRIGHT" or "TOPLEFT", x, y)
    fs:SetText(str)
    return fs
end
local function window(stage, w, h, title)
    local f = CreateFrame("Frame", nil, stage)
    f:SetSize(w, h)
    f:SetPoint("CENTER")
    f.accent = W.Texture(f, "ARTWORK", 2)
    f.accent:SetPoint("TOPLEFT", 12, 0); f.accent:SetPoint("TOPRIGHT", -12, 0); f.accent:SetHeight(2)
    if title then
        f.title = text(f, "heading", "text.primary", 14, -12, title)
        f.x = W.Icon(f, "close", 12, "text.muted"); f.x:SetPoint("TOPRIGHT", -12, -13)
    end
    function f:Dress()
        Skin:Panel(self, "raised", { border = "border.strong", round = W.Metrics.radius.card, shadow = 14 })
        Skin:Gradient(self.accent, "HORIZONTAL", "accent.primary", "accent.secondary")
    end
    return f
end

P:Register("setup-minimap", { module = "Minimap", width = 420, height = 210, build = function(stage, m)
    local f = CreateFrame("Frame", nil, stage)
    f:SetSize(176, 176)
    f:SetPoint("CENTER", 0, -4)
    f.land = f:CreateTexture(nil, "BACKGROUND", nil, 1); f.land:SetAllPoints()
    f.land:SetColorTexture(0.10, 0.19, 0.19, 1)
    f.hills = f:CreateTexture(nil, "BACKGROUND", nil, 2); f.hills:SetAllPoints()
    f.hills:SetTexture("Interface\\AddOns\\Vortex_UI\\Media\\Window\\SetupArms.png")
    f.hills:SetTexCoord(0.18, 0.62, 0.30, 0.74); f.hills:SetVertexColor(0.30, 0.62, 0.42, 1); f.hills:SetBlendMode("ADD")
    f.edge = CreateFrame("Frame", nil, f); f.edge:SetAllPoints() -- (a square map's border)
    f.ring = f:CreateTexture(nil, "OVERLAY", nil, 2)
    f.ring:SetTexture(Media.textures.MAP_RING); f.ring:SetPoint("TOPLEFT", -8, 8); f.ring:SetPoint("BOTTOMRIGHT", 8, -8)
    f.me = W.Icon(f, "waypoint", 18, "text.primary", "OVERLAY"); f.me:SetPoint("CENTER")
    f.bar = CreateFrame("Frame", nil, stage) -- (the bar with the zone over the map)
    f.bar:SetSize(190, 20); f.bar:SetPoint("BOTTOM", f, "TOP", 0, 6)
    f.bar.fill = W.Texture(f.bar, "BACKGROUND"); f.bar.fill:SetAllPoints()
    f.zone = W.Text(f.bar, "body", "text.primary", "CENTER"); f.zone:SetPoint("CENTER")
    f.clock = W.Text(f, "number", "text.primary", "CENTER"); f.clock:SetPoint("BOTTOM", 0, 8)
    f.spot = W.Text(stage, "small", "text.secondary", "CENTER"); f.spot:SetPoint("TOP", f, "BOTTOM", 0, -10)
    f.pins = {}
    for i, name in ipairs({ "mail", "maps", "clock", "addon" }) do
        local b = CreateFrame("Frame", nil, stage)
        b:SetSize(26, 26)
        local a = math.rad(108 + i * 26)
        b:SetPoint("CENTER", f, "CENTER", 104 * math.cos(a), 104 * math.sin(a))
        b.icon = W.Icon(b, name, 14, "accent.primary"); b.icon:SetPoint("CENTER")
        f.pins[i] = b
    end
    return function()
        local round = m.db.shape == "ROUND"
        for _, t in ipairs({ f.land, f.hills }) do if round then Skin:ClipCircle(f, t) else Skin:Unclip(t) end end
        f.edge:SetShown(not round)
        Skin:Border(f.edge, "border.strong")
        local own = m.db.header -- (off: the game's gold around the map)
        f.ring:SetShown(round)
        if own then f.ring:SetVertexColor(Theme:Color("accent.primary")) else f.ring:SetVertexColor(0.78, 0.62, 0.26) end
        f.zone:SetText(GetMinimapZoneText and GetMinimapZoneText() or ""); f.bar:SetShown(m.db.zoneText)
        Skin:Text(f.zone, "body", "text.primary")
        if own then W.Color(f.bar.fill, "bg.base", 0.82)
        else f.bar.fill:SetVertexColor(0.17, 0.12, 0.06, 0.95); f.zone:SetTextColor(1, 0.82, 0) end
        Skin:Border(f.bar, own and "border.subtle" or "state.warning")
        f.clock:SetText("20:45"); f.clock:SetShown(m.db.clock)
        f.spot:SetText("48.2, 77.4"); f.spot:SetShown(m.db.coords)
        for i, b in ipairs(f.pins) do
            b:SetShown(i < 4 or m.db.bin)
            Skin:Panel(b, "raised", { border = own and "border.strong" or "state.warning", round = own and 4 or 13 })
            ns.Icons:Tint(b.icon, own and "accent.primary" or "state.warning")
        end
    end
end })

P:Register("setup-chat", { module = "Chat", width = 470, height = 190, build = function(stage, m)
    local f = window(stage, 460, 168)
    f.tabs = {}
    for i, name in ipairs({ GENERAL or "General", GUILD or "Guild", WHISPER or "Whisper" }) do
        local t = CreateFrame("Frame", nil, stage)
        t:SetSize(84, 24)
        t:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 8 + (i - 1) * 90, 5)
        t.text = W.Text(t, "small", "text.primary", "CENTER"); t.text:SetPoint("CENTER"); t.text:SetText(name)
        f.tabs[i] = t
    end
    f.lines = {}
    for i = 1, 5 do f.lines[i] = text(f, "body", "text.primary", 14, -14 - (i - 1) * 22, "") end
    f.copy = W.Icon(f, "copy", 14, "text.muted"); f.copy:SetPoint("TOPRIGHT", -12, -12)
    f.edit = CreateFrame("Frame", nil, f); f.edit:SetPoint("BOTTOMLEFT", 10, 10); f.edit:SetPoint("BOTTOMRIGHT", -10,
        10); f.edit:SetHeight(26)
    f.say = text(f.edit, "body", "text.muted", 10, -5, (SAY or "Say") .. ":")
    return function()
        local d = m.db
        f:Dress()
        f.accent:SetShown(d.skinWindows)
        for i, t in ipairs(f.tabs) do
            if d.pillTabs then
                Skin:Panel(t, i == 1 and "hover" or "raised", { border = i == 1 and "accent.primary" or "border.subtle", round = 7 })
            else Skin:Panel(t, nil, {}) end
            Skin:Text(t.text, "small", i == 1 and "accent.text" or "text.secondary")
        end
        local G, party = d.shortChannels and "[G]" or "[" .. (GUILD or "Guild") .. "]",
            d.shortChannels and "[P]" or "[" .. (PARTY or "Party") .. "]"
        local link = d.urls and Theme:Wrap("[vq8s.com]", "accent.primary") or "vq8s.com"
        local function who(i, name) return (d.roleIcons and "|A:groupfinder-icon-role-large-" .. ({ "tank", "heal", "dps",
            "dps" })[i] .. ":16:16|a " or "")
            .. U.WrapClass(ICE[i], name) end
        for i, l in ipairs({
            Theme:Wrap("20:41", "text.muted") .. "  |cff40ff40" .. G .. "|r " .. who(3, "Thalindra") .. ": " .. link,
            Theme:Wrap("20:42", "text.muted") .. "  |cffaaaaff" .. party .. "|r " .. who(1,
                "Garrok") .. ": |cffa335ee|Hitem:0|h[" .. L.PREVIEW_ITEM .. "]|h|r",
            Theme:Wrap("20:42", "text.muted") .. "  |cffaaaaff" .. party .. "|r " .. who(2, "Liriel") .. ": 1, 2, 3!",
            Theme:Wrap("20:43", "text.muted") .. "  |cffff80ff" .. who(4, "Moonpaw") .. ": |r|cffff80ff+15?|r",
            Theme:Wrap("20:44", "text.muted") .. "  |cff40ff40" .. G .. "|r " .. who(2, "Liriel") .. ": gg" }) do
            f.lines[i]:SetText(l)
        end
        f.copy:SetShown(d.copyButton)
        Skin:Panel(f.edit, "sunken", { border = "border.subtle", round = 6 })
    end
end })

P:Register("setup-bags", { module = "Bags", width = 560, height = 260, build = function(stage, m)
    local f = window(stage, 540, 244, L.BAGS)
    f.find = CreateFrame("Frame", nil, f); f.find:SetSize(190, 24); f.find:SetPoint("TOPRIGHT", -34, -8)
    f.glass = W.Icon(f.find, "search", 12, "text.muted"); f.glass:SetPoint("LEFT", 8, 0)
    f.slots, f.heads = {}, {}
    local groups = { { L.SETUP_BAG_GEAR, 1, 5 }, { L.SETUP_BAG_USE, 6, 10 }, { L.SETUP_BAG_TRADE, 11, 15 } }
    for g, info in ipairs(groups) do
        f.heads[g] = text(f, "small", "text.secondary", 14 + (g - 1) % 2 * 264, g == 3 and -136 or -44, info[1])
        for i = info[2], info[3] do
            local s = icon(f, 42, LOOT[i][1])
            s:SetPoint("TOPLEFT", 14 + (g - 1) % 2 * 264 + (i - info[2]) * 48, g == 3 and -154 or -62)
            s.count = W.Text(s, "number", "text.primary", "RIGHT"); s.count:SetPoint("BOTTOMRIGHT", -2, 2)
            s.count:SetText(i > 5 and i ~= 15 and tostring(i * 3) or ""); s.quality = LOOT[i][2]
            f.slots[i] = s
        end
    end
    f.gold = W.Text(f, "number", "text.primary", "RIGHT"); f.gold:SetPoint("BOTTOMRIGHT", -14, 14)
    f.gold:SetText("48,215|cffffd100g|r 37|cffc7c7cfs|r")
    f.free = text(f, "small", "text.muted", 280, -154, "")
    return function()
        f:Dress()
        Skin:Panel(f.find, "sunken", { border = "border.subtle", round = 6 })
        for _, s in ipairs(f.slots) do
            local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[s.quality] or { r = 0.5, g = 0.5, b = 0.5 }
            Skin:Border(s, "border.black")
            if m.db.quality and s.quality > 1 then Skin:SetBorderColor(s, c.r, c.g, c.b, 1) end
        end
        f.free:SetText(L.SETUP_BAG_FREE:format(38, 120))
    end
end })

P:Register("setup-quests", { module = "Quests", width = 620, height = 200, build = function(stage, m)
    local f = CreateFrame("Frame", nil, stage)
    f:SetSize(300, 176); f:SetPoint("CENTER", -120, 0)
    f.head = text(f, "heading", "accent.text", 0, 0, QUESTS_LABEL or "Quests")
    f.line = W.Texture(f, "ARTWORK", 1); f.line:SetPoint("TOPLEFT", 0, -20); f.line:SetSize(300, 2)
    f.rows, f.bars = {}, {}
    for i, y in ipairs({ -32, -104 }) do
        f.rows[i] = { text(f, "heading", "text.primary", 24, y, L["SETUP_QUEST_" .. i]), text(f, "body", "text.secondary", 24, y - 20,
            L["SETUP_GOAL_" .. i]) }
        local dot = W.Icon(f, "quest", 14, "accent.primary"); dot:SetPoint("TOPLEFT", 0, y); f.rows[i].dot = dot
        local bar = P.Bar(f, i == 1 and 0.7 or 0.35, 250, 8); bar:SetPoint("TOPLEFT", 24, y - 44)
        bar.bg = W.Texture(bar, "BACKGROUND"); bar.bg:SetAllPoints()
        f.bars[i] = bar
    end
    local a = CreateFrame("Frame", nil, stage)
    a:SetSize(120, 120); a:SetPoint("CENTER", 170, 6)
    a.icon = W.Icon(a, "waypoint", 72, "accent.primary"); a.icon:SetPoint("CENTER", 0, 14)
    a.far = W.Text(a, "heading", "text.primary", "CENTER"); a.far:SetPoint("BOTTOM", 0, 4)
    return function()
        local on, gold = m.db.restyle, { 1, 0.82, 0 }
        Skin:Text(f.head, "heading", "text.primary")
        if on then
            Skin:Gradient(f.line, "HORIZONTAL", "accent.primary", "accent.primary", 0.95, 0)
        else -- (the game's own look)
            f.head:SetTextColor(unpack(gold))
            f.line:SetGradient("HORIZONTAL", CreateColor(0.7, 0.55, 0.1, 1), CreateColor(0.7, 0.55, 0.1, 1))
        end
        for i, bar in ipairs(f.bars) do
            bar:SetStatusBarTexture(Theme:Bar()); bar:SetStatusBarColor(Theme:Color("accent.primary"))
            W.Color(bar.bg, "bg.sunken", 0.9); Skin:Border(bar, "border.black")
            local row = f.rows[i]
            Skin:Text(row[1], "heading", on and i == 1 and "accent.text" or "text.primary") -- (the first one is being followed)
            if not on then row[1]:SetTextColor(unpack(gold))
            elseif i == 2 and m.db.difficulty then row[1]:SetTextColor(0.25, 0.75, 0.25) end
            local goal = L["SETUP_GOAL_" .. i]
            row[2]:SetText(on and m.MarkCount(goal) or goal)
            ns.Icons:Tint(row.dot, on and (i == 1 and "accent.primary" or "text.secondary") or "state.warning")
        end
        a:SetShown(m.db.arrow)
        a.far:SetText(L.SETUP_QUEST_FAR:format(184))
    end
end })

P:Register("setup-windows", { module = "Skins", width = 620, height = 270, build = function(stage)
    local f = window(stage, 600, 254, UnitName and UnitName("player") or "Vortexia")
    f.slots = {}
    for i = 1, 10 do
        local s = icon(f, 36, LOOT[(i * 2) % 5 + 1][1]); s.quality = LOOT[(i * 2) % 5 + 1][2]
        s:SetPoint("TOPLEFT", i <= 5 and 16 or 246, -42 - ((i - 1) % 5) * 41)
        f.slots[i] = s
    end
    f.model = CreateFrame("Frame", nil, f); f.model:SetPoint("TOPLEFT", 60, -42); f.model:SetSize(178, 200)
    f.face = f.model:CreateTexture(nil, "ARTWORK"); f.face:SetSize(128, 128); f.face:SetPoint("CENTER", 0, 10)
    f.level = W.Text(f.model, "title", "accent.text", "CENTER"); f.level:SetPoint("BOTTOM", 0, 10); f.level:SetText("684.3")
    f.stats = {}
    for i, name in ipairs({ STAT_CRITICAL_STRIKE or "Critical Strike", STAT_HASTE or "Haste", STAT_MASTERY or "Mastery",
        STAT_VERSATILITY or "Versatility" }) do
        local y = -46 - (i - 1) * 48
        text(f, "body", "text.secondary", 306, y, name)
        text(f, "number", "text.primary", -18, y, ({ "24.8%", "18.3%", "41.6%", "9.2%" })[i], "RIGHT")
        local bar = P.Bar(f, ({ 0.5, 0.37, 0.83, 0.19 })[i], 276, 8); bar:SetPoint("TOPLEFT", 306, y - 22)
        bar.bg = W.Texture(bar, "BACKGROUND"); bar.bg:SetAllPoints()
        f.stats[i] = bar
    end
    return function()
        f:Dress()
        Skin:Panel(f.model, "sunken", { border = "border.subtle", round = 8 })
        SetPortraitTexture(f.face, "player")
        Skin:ClipCircle(f.model, f.face)
        for _, s in ipairs(f.slots) do
            local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[s.quality] or { r = 0.5, g = 0.5, b = 0.5 }
            Skin:Border(s, "border.black"); Skin:SetBorderColor(s, c.r, c.g, c.b, 1)
        end
        for i, bar in ipairs(f.stats) do
            bar:SetStatusBarTexture(Theme:Bar()); bar:SetStatusBarColor(Theme:Color(i % 2 == 0
                and "accent.secondary" or "accent.primary"))
            W.Color(bar.bg, "bg.sunken", 0.9); Skin:Border(bar, "border.black")
        end
    end
end })
