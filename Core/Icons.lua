local _, ns = ...

--[[ ns.Icons — the Vortex icon system (Phosphor duotone glyphs, MIT; see Media/Icons/LICENSE).
    Glyphs are white, with one picture for each size in *physical* pixels (Core/IconData.lua): the game samples a texture
    once per screen pixel and does not mipmap addon TGAs, so a glyph squeezed smaller than its picture broke into dots.
    Every icon takes the size nearest to the one asked for and is drawn at exactly that size, one texel to one pixel;
    it is measured again when the UI scale or resolution changes. Colour comes from theme tokens via SetVertexColor.

    Three looks (Appearance > Icons, theme.icons): "color" draws things in their own materials and controls (arrows, check
    marks) in the theme's colour; "relief" draws all of them as lit bodies in the theme's colour; "flat" is the line set.
    Under 13 px every look is flat: a shaded body of that size is a smudge.

    Icons:Create(parent, name, size, token[, layer, sublevel]) -> texture
    Icons:Apply(tex, name[, size])      set/replace the glyph (unknown names fall back to "question")
    Icons:Tint(tex, token[, alpha])     base colour token
    Icons:Look(tex, look[, colour])     a look of its own for one texture (nil: the addon's; "mono": never in colour, as on a
                                        button), and a fixed colour { r, g, b }
    Icons:SetState(tex, state)          nil/"normal" | "hover" | "active" | "danger" | "disabled"
    Icons:Markup(name, size[, token])   inline |T..|t string for FontStrings
    Icons:Has(name) / Icons:Owns(tex)   known glyph name / texture is a tracked glyph
    Icons:Brand(tex, kind, width)       "emblem" | "logo" art at the best resolution for width
    Icons:GetTier(tex) -> file, cell    sheet and glyph size a texture currently uses ]]
local I = {}
ns.Icons = I
local D = ns.IconData
local Theme = ns.Theme

local DIR = "Interface\\AddOns\\" .. ns.ADDON .. "\\Media\\Icons\\"
I.FALLBACK = "question"
I.EMBLEM_SMALL = ns.C.TEXTURES .. "Emblem64" -- TOC IconTexture and the Addon Compartment
I.missing = {}                                 -- names requested but not in the set (checked by the smoke test)

local BRAND = {
    emblem = { { px = 64, file = "Emblem64" }, { px = 128, file = "Emblem128" }, { px = 256, file = "Emblem256" } },
    -- the emblem as light only (tools/media/gen_emblem_tint.py): painted with the live accent family
    tinted = { { px = 64, file = "EmblemTint64" }, { px = 128, file = "EmblemTint128" }, { px = 256, file = "EmblemTint256" } },
    logo = { { px = 512, file = "Logo512" }, { px = 1024, file = "Logo1024" } },
}
local STATE_TOKEN = { hover = "text.primary", active = "accent.primary", danger = "state.danger", disabled = "text.muted" }

local tracked = setmetatable({}, { __mode = "k" }) -- texture -> { name, size, token, alpha, state, brand, width, look, own }

local DEEP, DEEP_FROM = { tiers = D.deep }, 13
-- The sheets a glyph of px screen pixels comes from: which field of a tier names them, their tiers, whether they bring colours.
local function setOf(name, look, px)
    look = look or Theme.settings.icons or "color"
    if look == "mono" then look = Theme.settings.icons == "flat" and "flat" or "relief" end
    if look == "flat" or px < DEEP_FROM then return "file", D, false end
    if look == "color" and D.coloured[name] then return "color", DEEP, true end
    return "relief", DEEP, false
end
-- colours a set of icons can be cast in, apart from the theme's (the micro menu)
I.CAST = {
    gold = { 1, .80, .34 }, silver = { .88, .92, .98 }, ember = { 1, .47, .17 }, frost = { .55, .85, 1 },
    fel = { .56, .95, .27 }, arcane = { .78, .52, 1 }, blood = { 1, .30, .32 },
}

--[[ Game-icon fallback. If /vortex diag finds that our atlases did not load on this client (or the user picks
    "Game icons" on Tools > Diagnostics), glyphs are drawn from stock game files instead. Line-art interface
    files keep the theme tint; full-colour spell icons (sidebar and module art) are drawn untinted and zoomed.
    Anything unmapped shows a small neutral dot rather than a broken square. ]]
local B, IC = "Interface\\Buttons\\", "Interface\\Icons\\"
local GAME_LINE = {
    close = B .. "UI-StopButton", check = B .. "UI-CheckBox-Check", search = "Interface\\Common\\UI-Searchbox-Icon",
    reload = B .. "UI-RefreshButton", reset = B .. "UI-RefreshButton", add = B .. "UI-PlusButton-Up",
    minus = B .. "UI-MinusButton-Up",
    ["chevron-right"] = B .. "UI-SpellbookIcon-NextPage-Up", ["chevron-left"] = B .. "UI-SpellbookIcon-PrevPage-Up",
    ["chevron-down"] = B .. "UI-MinusButton-Up", lock = B .. "LockButton-Locked-Up",
    warning = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", question = "Interface\\Common\\help-i",
    error = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", ["arrow-up"] = B .. "UI-PlusButton-Up",
    ["arrow-down"] = B .. "UI-MinusButton-Up", success = B .. "UI-CheckBox-Check",
}
local GAME_ART = {
    home = "INV_Misc_Rune_01", general = "INV_Misc_Gear_01", theme = "INV_Misc_Gem_Variety_01",
    unitframes = "Achievement_Character_Human_Male", groupframes = "Achievement_GuildPerk_EverybodysFriend",
    nameplates = "Ability_Hunter_MarkedForDeath", actionbars = "INV_Misc_Book_09", cooldowntext = "INV_Misc_PocketWatch_01",
    ["cat-combat"] = "Ability_Warrior_BattleShout", castbars = "Spell_Nature_Lightning", auras = "Spell_Holy_PowerWordShield",
    combattext = "Spell_Fire_Fireball02", spellhistory = "Spell_Arcane_TeleportDalaran", damagemeter = "Ability_Warrior_Rampage",
    mythicplus = "INV_Relics_Hourglass", pvp = "Achievement_BG_winWSG", chat = "INV_Letter_15", afk = "Spell_Nature_Sleep",
    maps = "INV_Misc_Map_01", minimap = "INV_Misc_Map02", datatexts = "INV_Misc_Note_01", tooltip = "INV_Misc_Note_05",
    itemlevel = "INV_Chest_Plate04", quality = "INV_Misc_EngGizmos_30", automation = "INV_Gizmo_02",
    skins = "INV_Fabric_Silk_02", ["cat-utility"] = "Trade_Engineering", movers = "Ability_Rogue_Sprint",
    profiles = "INV_Misc_Book_11", bugs = "INV_Misc_Bugsprayer", diagnostics = "INV_Misc_Spyglass_03",
    about = "INV_Misc_Book_07", fonts = "INV_Inscription_Scroll", textures = "INV_Fabric_Linen_01",
    sound = "INV_Misc_Bell_01", tracker = "INV_Misc_PocketWatch_02", presets = "INV_Enchant_ShardBrilliantLarge",
    -- every other name the UI asks for, so game-icon mode never shows a placeholder dot (smoke-tested)
    interface = "INV_Misc_Spyglass_03", content = "INV_Misc_Map_01", ["cat-vortex"] = "INV_Enchant_ShardBrilliantLarge",
    addon = "INV_Misc_Gear_01", bell = "INV_Misc_Bell_01", border = "INV_Fabric_Linen_01", boss = "Ability_Warrior_Rampage",
    ["break"] = "Spell_Nature_Sleep", clock = "INV_Misc_PocketWatch_01", cog = "Trade_Engineering", copy = "INV_Inscription_Scroll",
    deaths = "Ability_Hunter_MarkedForDeath", editmode = "Ability_Rogue_Sprint", encounters = "Ability_Warrior_Rampage",
    export = "INV_Letter_15", import = "INV_Letter_15", upload = "INV_Letter_15", filter = "INV_Misc_Spyglass_03",
    forces = "Achievement_GuildPerk_EverybodysFriend", friends = "Achievement_GuildPerk_EverybodysFriend",
    github = "INV_Misc_Book_09", gold = "INV_Misc_Gem_Variety_01", grid = "INV_Misc_EngGizmos_30", heart = "Spell_Holy_PowerWordShield",
    hide = "INV_Fabric_Linen_01", items = "INV_Chest_Plate04", keyboard = "INV_Misc_Note_01", layout = "Ability_Rogue_Sprint",
    power = "INV_Misc_EngGizmos_30", sort = "INV_Inscription_Scroll", process = "Trade_Engineering",
    link = "INV_Misc_Rune_01", mail = "INV_Letter_15", opacity = "INV_Fabric_Linen_01", palette = "INV_Misc_Gem_Variety_01",
    preview = "INV_Misc_Spyglass_03", sim = "INV_Misc_EngGizmos_30", snap = "INV_Misc_EngGizmos_30", spec = "Ability_Hunter_MarkedForDeath",
    speed = "Ability_Rogue_Sprint", taint = "INV_Fabric_Linen_01", terminal = "INV_Misc_Note_05", test = "INV_Misc_EngGizmos_30",
    durability = "INV_Chest_Plate04", fps = "INV_Misc_PocketWatch_02", latency = "INV_Misc_Map02",
    resize = "INV_Misc_EngGizmos_30", user = "Achievement_Character_Human_Male", web = "INV_Misc_Map02",
    bin = "INV_Misc_Bugsprayer", delete = "INV_Misc_Bugsprayer",
    ["apply-all"] = "INV_Enchant_ShardBrilliantLarge", ["arrow-left"] = "INV_Misc_Book_09", ["arrow-right"] = "INV_Misc_Book_09",
    duplicate = "INV_Inscription_Scroll", fingerprint = "INV_Misc_Spyglass_03", guild = "Achievement_GuildPerk_EverybodysFriend",
    play = "Spell_Nature_Lightning", rename = "INV_Inscription_Scroll",
    absorb = "Spell_Holy_PowerWordShield", access = "Achievement_Character_Human_Male",
    announce = "Ability_Warrior_BattleShout", backup = "INV_Box_01", blessing = "Spell_Holy_GreaterBlessingofKings",
    bolt = "Spell_Nature_Lightning", bubble = "INV_Letter_15", camera = "INV_Misc_Spyglass_03",
    council = "INV_Hammer_01", credits = "INV_ValentinesCandy", crosshair = "Ability_Hunter_SniperShot",
    cursor = "INV_Misc_Spyglass_02", defensive = "INV_Shield_04", dispel = "Spell_Holy_DispelMagic",
    eye = "Ability_EyeOfTheOwl", fish = "INV_Misc_Fish_02", gamepad = "INV_Gizmo_01", gear = "INV_Chest_Plate04",
    grow = "Ability_Rogue_Sprint", hearth = "INV_Misc_Rune_01", imbue = "Spell_Fire_FlameTounge",
    interrupt = "Ability_Kick", level = "Spell_ChargePositive", log = "INV_Misc_Note_01", loot = "INV_Box_02",
    marker = "INV_Misc_Gem_Variety_01", mount = "Ability_Mount_RidingHorse", mouse = "INV_Gizmo_02",
    name = "INV_Misc_Note_02", numbers = "INV_Misc_Note_05", party = "INV_Misc_MissileLarge_Red",
    pet = "Ability_Hunter_BeastCall", pin = "INV_Misc_Note_06", portrait = "Achievement_Character_Human_Male",
    pull = "INV_BannerPVP_02", quest = "INV_Letter_05", recipe = "INV_Scroll_03", ring = "INV_Jewelry_Ring_01",
    size = "INV_Misc_EngGizmos_30", sliders = "Trade_Engineering", skyriding = "Ability_Druid_FlightForm",
    specicon = "Ability_Hunter_MarkedForDeath", spell = "Spell_Holy_MagicalSentry", stats = "Spell_Holy_WordFortitude",
    talk = "INV_Letter_15", target = "Ability_Hunter_MasterMarksman", threat = "Ability_Physical_Taunt",
    totem = "Spell_Nature_StoneClawTotem", train = "INV_Misc_Book_09", trophy = "INV_Misc_Trophy_Argent",
    vendor = "INV_Misc_Bag_10", waypoint = "INV_Misc_Map02", window = "INV_Misc_Book_11",
    battleres = "Spell_Nature_Reincarnation", journal = "INV_Misc_Book_07", portal = "Spell_Arcane_PortalDalaran",
    ["map-pin"] = "INV_Misc_Map_01", ["power-bar"] = "INV_Potion_76",
    center = "INV_Misc_EngGizmos_30", middle = "INV_Misc_EngGizmos_30", mirror = "INV_Misc_EngGizmos_30",
    ["align-left"] = "INV_Misc_EngGizmos_30", ["align-right"] = "INV_Misc_EngGizmos_30", ["align-top"] = "INV_Misc_EngGizmos_30",
    ["align-bottom"] = "INV_Misc_EngGizmos_30", ["even-x"] = "INV_Misc_EngGizmos_30", ["even-y"] = "INV_Misc_EngGizmos_30",
    dice = "INV_Misc_Gem_Variety_01", restock = "INV_Misc_Bag_10",
}
function I.GameMapped(name)
    return GAME_LINE[name] ~= nil or GAME_ART[name] ~= nil
end
local GAME_DOT = "Interface\\Common\\Indicator-Gray"
I.game = false

local function gameIcon(name)
    if GAME_LINE[name] then return GAME_LINE[name], false end
    if GAME_ART[name] then return IC .. GAME_ART[name], true end
    return GAME_DOT, false
end

local function physicalPixels(tex, size)
    local parent = tex:GetParent()
    local scale = parent and parent:GetEffectiveScale() or UIParent:GetEffectiveScale()
    return size * scale / PixelUtil.GetPixelToUIUnitFactor()
end

-- the drawn size nearest to px (the larger of two equally near)
local function tierFor(px, data)
    local best
    for _, t in ipairs((data or D).tiers) do
        if not best or math.abs(t.px - px) <= math.abs(best.px - px) then best = t end
    end
    return best
end

local function texels(t, index, cols)
    cols = cols or D.cols
    local col, row = (index - 1) % cols, math.floor((index - 1) / cols)
    local left, top = t.x + col * t.cell + t.gutter, t.y + row * t.cell + t.gutter
    return left, left + t.px, top, top + t.px
end
local function texCoords(t, index, cols)
    local l, r, top, bottom = texels(t, index, cols)
    return l / t.width, r / t.width, top / t.height, bottom / t.height
end

-- Draws picture `index` of another sheet made the same way (ns.SpecIconData) on tex, pixel for pixel near `size`.
function I:Sheet(tex, data, index, size)
    local px = physicalPixels(tex, size)
    local t = tierFor(px, data)
    local fit = px > t.px + 4 and size or size * t.px / px
    tex:SetTexture(DIR .. t.file)
    tex:SetTexCoord(texCoords(t, index, data.cols))
    tex:SetSize(fit, fit)
end

local function indexOf(name)
    local index = D.index[name]
    if index then return index end
    I.missing[tostring(name)] = true
    ns:Debug("unknown icon %s", tostring(name))
    return D.index[I.FALLBACK]
end

local function paint(tex, s)
    local token = (s.state and STATE_TOKEN[s.state]) or s.token or "text.secondary"
    local r, g, b, a = Theme:Color(token)
    if s.own and not s.state then r, g, b = s.own[1], s.own[2], s.own[3] end
    if s.art or s.full then r, g, b = 1, 1, 1 end -- what brings its own colours is not tinted
    if tex.SetDesaturated and s.full then tex:SetDesaturated(s.state == "disabled") end
    -- (a quiet text colour is a faint white: laid over gold it only makes it dull)
    local alpha = s.alpha or (s.full and (token == "text.muted" and 0.75 or 1)) or a
    if s.state == "disabled" then alpha = alpha * 0.6 end
    tex:SetVertexColor(r, g, b, alpha)
end

local function state(tex)
    local s = tracked[tex]
    if not s then s = {}; tracked[tex] = s end
    return s
end

function I:Has(name)
    return D.index[name] ~= nil
end

-- True for textures showing a tintable glyph (W.Color routes those through Tint so theme refreshes agree).
function I:Owns(tex)
    local s = tracked[tex]
    return s ~= nil and s.name ~= nil
end

-- Stop treating a texture as a Vortex glyph (it is about to show game art): no tint, full texture.
function I:Release(tex)
    if not tracked[tex] then return end
    tracked[tex] = nil
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetVertexColor(1, 1, 1, 1)
end

function I:Apply(tex, name, size)
    local s = state(tex)
    s.name = name
    s.size = size or s.size or tex:GetWidth()
    if s.size <= 0 then s.size = 16 end
    -- a texture held by one anchor and no size is drawn at the file's own size (the whole sheet): the
    -- "orange staircase" over the previews. Give a single-anchored glyph its size.
    local free = size and (tex:GetNumPoints() or 0) < 2
    if I.game then
        if free then tex:SetSize(size, size) end
        local file, art = gameIcon(name)
        -- small icons (section headers, badges, chips) sit next to line glyphs: game art there is drawn as a
        -- one-colour theme-tinted silhouette so a row never mixes colour art and glyphs (defect #18)
        local small = art and (s.size or 0) < 18
        s.tier, s.art, s.mono = nil, art and not small, small or nil
        tex:SetTexture(file)
        if tex.SetDesaturated then tex:SetDesaturated(small and true or false) end
        if art then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) else tex:SetTexCoord(0, 1, 0, 1) end
        indexOf(name) -- still records unknown names
        return
    end
    s.art, s.mono = nil, nil
    if tex.SetDesaturated then tex:SetDesaturated(false) end
    local px = physicalPixels(tex, s.size)
    local from, data, full = setOf(name, s.says == "flat" and "flat" or s.look or s.says, px)
    local t = tierFor(px, data)
    local was = s.full
    s.tier, s.sheet, s.full = t, t[from], full
    -- exactly the picture's size on the screen; a glyph beyond the largest picture is scaled as before
    if free or s.fitted then
        local fit = px > t.px + 4 and s.size or s.size * t.px / px
        tex:SetSize(fit, fit)
        s.fitted = true
    end
    tex:SetTexture(DIR .. s.sheet)
    tex:SetTexCoord(texCoords(t, indexOf(name)))
    if (was or full) and was ~= full and s.token then paint(tex, s) end -- (a glyph that changes to or from one in colour)
end

-- Another size for a glyph that stands somewhere already.
function I:Resize(tex, size)
    local s = state(tex)
    if s.name then s.fitted = true; self:Apply(tex, s.name, size) end
end

function I:Look(tex, look, own)
    local s = state(tex)
    s.look, s.own = look, own
    if s.name then self:Apply(tex, s.name, s.size); paint(tex, s) end
end

-- Read-only view of every tracked texture (texture -> state) for /vortex diag.
function I:Tracked() return tracked end
-- true when the texture currently shows full-colour game art (game-icon mode), not a tinted glyph
function I:IsArt(tex) local s = tracked[tex]; return s and s.art and true or false end

-- Atlas currently used by a texture (file name, cell size); for diagnostics and the smoke test.
function I:GetTier(tex)
    local s = tracked[tex]
    if s and s.tier then return s.sheet, s.tier.px end
end

function I:Tint(tex, token, alpha)
    local s = state(tex)
    s.token, s.alpha = token, alpha
    -- a colour that says something (green: fine, red: wrong) goes before the icon's own, and a dark one on a bright button
    -- leaves nothing of a shaded body to see
    local kind = type(token) == "string" and token:match("^%a+")
    local says = kind == "state" and "mono" or kind == "bg" and "flat" or nil
    if s.says ~= says then
        s.says = says
        if s.name then self:Apply(tex, s.name, s.size) end
    end
    paint(tex, s)
end

function I:SetState(tex, st)
    local s = state(tex)
    s.state = st ~= "normal" and st or nil
    paint(tex, s)
end

function I:Create(parent, name, size, token, layer, sublevel)
    size = size or 16
    local tex = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel or 0)
    tex:SetSize(size, size)
    self:Apply(tex, name, size)
    self:Tint(tex, token or "text.secondary")
    return tex
end

-- Inline icon for FontStrings, e.g. the data bar. Uses the tier for `size` at the current UI scale.
function I:Markup(name, size, token)
    if I.game then return ("|T%s:%d:%d|t"):format((gameIcon(name)), size, size) end
    local px = size * UIParent:GetEffectiveScale() / PixelUtil.GetPixelToUIUnitFactor()
    local from, data, full = setOf(name, nil, px)
    local t = tierFor(px, data)
    local left, right, top, bottom = texels(t, indexOf(name))
    local r, gr, b = Theme:Color(token or "text.secondary")
    if full then r, gr, b = 1, 1, 1 end
    return ("|T%s%s:%d:%d:0:0:%d:%d:%d:%d:%d:%d:%d:%d:%d|t"):format(DIR, t[from], size, size, t.width, t.height,
        left, right, top, bottom,
        math.floor(r * 255 + 0.5), math.floor(gr * 255 + 0.5), math.floor(b * 255 + 0.5))
end

--[[ The window's emblem follows the addon colour. With the Vortex colours it is the brand art
    itself; with any other accent it is the light-only emblem painted top to bottom from the light accent to the
    deep one, with the hot highlights (EmblemShine256, ADD) as a lit sheen. ]]
local function accentEmblem(tex, s)
    local preset = Theme.settings and Theme.settings.preset
    local own = preset == nil or preset == "vortex"
    local list = BRAND[own and "emblem" or "tinted"]
    local px = physicalPixels(tex, s.width)
    local pick = list[#list]
    for _, entry in ipairs(list) do
        if entry.px >= px then pick = entry; break end
    end
    tex:SetTexture(ns.C.TEXTURES .. pick.file)
    tex:SetTexCoord(0, 1, 0, 1)
    if own then
        tex:SetVertexColor(1, 1, 1, 1)
    else
        local tr, tg, tb = Theme:Color("accent.secondary")
        local br, bg, bb = Theme:Color("accent.glow")
        tex:SetGradient("VERTICAL", CreateColor(br, bg, bb, 1), CreateColor(tr, tg, tb, 1))
    end
    if s.shine then
        s.shine:SetShown(not own)
        local r, g, b = Theme:Color("accent.secondary")
        s.shine:SetVertexColor(math.min(1, r + 0.35), math.min(1, g + 0.35), math.min(1, b + 0.35), 0.6)
    end
end

-- The accent-following emblem (see above). Adds the sheen layer on the texture's parent.
function I:AccentEmblem(tex, width)
    local s = state(tex)
    s.brand, s.width, s.accent = "emblem", width, true
    if not s.shine and tex.GetParent then
        local layer, sub = tex:GetDrawLayer()
        s.shine = tex:GetParent():CreateTexture(nil, layer or "ARTWORK", nil, math.min(7, (sub or 0) + 1))
        s.shine:SetTexture(ns.C.TEXTURES .. "EmblemShine256")
        s.shine:SetBlendMode("ADD")
        s.shine:SetAllPoints(tex)
    end
    accentEmblem(tex, s)
end

-- The sheen layer of an accent-following emblem.
function I:Sheen(tex) return state(tex).shine end

-- Coloured brand art (not tinted). width is the on-screen width in UI units.
function I:Brand(tex, kind, width)
    local s = state(tex)
    if s.accent then return accentEmblem(tex, s) end
    s.brand, s.width = kind, width
    local px = physicalPixels(tex, width)
    local list = BRAND[kind]
    local pick = list[#list]
    for _, entry in ipairs(list) do
        if entry.px >= px then pick = entry; break end
    end
    tex:SetTexture(ns.C.TEXTURES .. pick.file)
    tex:SetTexCoord(0, 1, 0, 1)
end

local function refresh(tex)
    local s = tracked[tex]
    if s.brand then
        I:Brand(tex, s.brand, s.width)
    elseif s.name then
        I:Apply(tex, s.name, s.size)
        paint(tex, s)
    end
end
local function refreshAll() ns.SeenFirst(tracked, refresh) end
-- the glyphs visible on root, as Skin:Within gives its objects (their colour only: a fade changes nothing else)
local function recolor(tex)
    local s = tracked[tex]
    if s.accent then accentEmblem(tex, s) elseif s.name then paint(tex, s) end
end
function I:Within(root)
    local tree, out = ns.Skin.Tree(root), {}
    for tex in pairs(tracked) do if tree(tex) then out[#out + 1] = { tex, recolor } end end
    return out
end
ns.Events:Listen("VUI_THEME_CHANGED", I, refreshAll)

--[[ Icon source: always Vortex's own glyphs. The old automatic switch to stock game icons, when a
    diagnostics run found an atlas that had not loaded, swapped the whole window to spell icons; a saved
    "game" choice is cleared once. ]]
function I:Source()
    local g = ns.DB and ns.DB.sv and ns.DB.sv.global
    if g and g.icons ~= nil then g.icons = nil end
    return "vortex"
end

function I:AtlasFailed()
    local d = ns.DB and ns.DB.sv and ns.DB.sv.global.diag
    if type(d) ~= "table" or d.version ~= ns.version or type(d.media) ~= "table" then return false end
    for _, r in ipairs(d.media) do
        if r.kind == "icons" and not r.ok then return true end
    end
    return false
end

function I:UpdateSource()
    self:Source()
    local game = false
    if game ~= I.game then
        I.game = game
        refreshAll()
    end
    return game
end

function I:SetSource()
    return self:UpdateSource()
end

ns.Events:On("PLAYER_LOGIN", I, function() I:UpdateSource() end)
ns.Events:Listen("VUI_DIAG_DONE", I, function() I:UpdateSource() end)
ns.Events:On("UI_SCALE_CHANGED", I, refreshAll)
ns.Events:On("DISPLAY_SIZE_CHANGED", I, refreshAll)
