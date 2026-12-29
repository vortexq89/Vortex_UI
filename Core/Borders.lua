local _, ns = ...
local Skin, Theme, Media = ns.Skin, ns.Theme, ns.Media

--[[ The border collection for icons: action buttons, cooldowns, buffs. A border is one picture that lies around the icon
    (tools/media/gen_borders.py), or one of the plain lines of Core/Skin.lua in a colour that is part of the choice.

      tint     "class" | "accent" | "black": the colour of a grey picture or of a line until the player picks one behind the cog.
               A picture without a tint is painted in its own colours, and nothing is multiplied into it
      base     the plain style a line is drawn with
      ring     the colour of the outline when the buttons have a shape of their own (a painted square frame does not fit a
               hexagon)
    The style's value is what a profile keeps: never renamed. ]]
local B = {}
ns.Borders = B

local INSIDE = 96 / 16 -- the icon lies on 96 of the picture's 128 texels: a sixth of it all around is the border's room
B.ART = {
    { value = "art_bevel_black", label = "BORDER_ART_BEVEL_BLACK", group = "black", file = Media.textures.FRAME_BEVEL, tint = "black" },
    { value = "art_onyx", label = "BORDER_ART_ONYX", group = "black", file = Media.textures.FRAME_ONYX, ring = { .10, .10, .13 } },
    { value = "art_double_black", label = "BORDER_ART_DOUBLE_BLACK", group = "black", file = Media.textures.FRAME_DOUBLE, tint = "black" },
    { value = "art_corners_black", label = "BORDER_ART_CORNERS_BLACK", group = "black",
      file = Media.textures.FRAME_CORNERS, tint = "black" },
    { value = "art_iron", label = "BORDER_ART_IRON", group = "black", file = Media.textures.FRAME_IRON, ring = { .30, .32, .35 } },
    { value = "line_class", label = "BORDER_LINE_CLASS", group = "class", base = "solid", tint = "class" },
    { value = "glow_class", label = "BORDER_GLOW_CLASS", group = "class", base = "glow", tint = "class" },
    { value = "art_bevel_class", label = "BORDER_ART_BEVEL_CLASS", group = "class",
      file = Media.textures.FRAME_BEVEL, tint = "class" },
    { value = "art_double_class", label = "BORDER_ART_DOUBLE_CLASS", group = "class",
      file = Media.textures.FRAME_DOUBLE, tint = "class" },
    { value = "art_corners_class", label = "BORDER_ART_CORNERS_CLASS", group = "class",
      file = Media.textures.FRAME_CORNERS, tint = "class" },
    { value = "art_neon_class", label = "BORDER_ART_NEON_CLASS", group = "class",
      file = Media.textures.FRAME_NEON, tint = "class" },
    { value = "art_studs_class", label = "BORDER_ART_STUDS_CLASS", group = "class",
      file = Media.textures.FRAME_STUDS, tint = "class" },
    { value = "art_rope_class", label = "BORDER_ART_ROPE_CLASS", group = "class",
      file = Media.textures.FRAME_ROPE, tint = "class" },
    { value = "line_accent", label = "BORDER_LINE_ACCENT", group = "vortex", base = "solid", tint = "accent" },
    { value = "art_bevel_accent", label = "BORDER_ART_BEVEL_ACCENT", group = "vortex",
      file = Media.textures.FRAME_BEVEL, tint = "accent" },
    { value = "art_neon_accent", label = "BORDER_ART_NEON_ACCENT", group = "vortex", file = Media.textures.FRAME_NEON, tint = "accent" },
    { value = "art_blades", label = "BORDER_ART_BLADES", group = "vortex", file = Media.textures.FRAME_BLADES, ring = { .18, .83, .97 } },
    { value = "art_crystal", label = "BORDER_ART_CRYSTAL", group = "vortex", file = Media.textures.FRAME_CRYSTAL, ring = { .49, .38, 1 } },
    { value = "art_storm", label = "BORDER_ART_STORM", group = "vortex", file = Media.textures.FRAME_STORM, ring = { .25, .50, 1 } },
    { value = "art_phoenix", label = "BORDER_ART_PHOENIX", group = "phoenix", file = Media.textures.FRAME_PHOENIX, ring = { 1, .45, .10 } },
    { value = "art_embers", label = "BORDER_ART_EMBERS", group = "phoenix", file = Media.textures.FRAME_EMBERS, ring = { .85, .25, .06 } },
    { value = "art_feather", label = "BORDER_ART_FEATHER", group = "phoenix",
      file = Media.textures.FRAME_FEATHER, ring = { .95, .62, .18 } },
    { value = "art_steel", label = "BORDER_ART_STEEL", group = "metal", file = Media.textures.FRAME_STEEL, ring = { .65, .71, .76 } },
    { value = "art_silver", label = "BORDER_ART_SILVER", group = "metal", file = Media.textures.FRAME_SILVER, ring = { .80, .83, .87 } },
    { value = "art_gold", label = "BORDER_ART_GOLD", group = "metal", file = Media.textures.FRAME_GOLD, ring = { .94, .75, .27 } },
    { value = "art_royal", label = "BORDER_ART_ROYAL", group = "metal", file = Media.textures.FRAME_ROYAL, ring = { .94, .75, .27 } },
    { value = "art_bronze", label = "BORDER_ART_BRONZE", group = "metal", file = Media.textures.FRAME_BRONZE, ring = { .72, .47, .25 } },
    { value = "art_frost", label = "BORDER_ART_FROST", group = "element", file = Media.textures.FRAME_FROST, ring = { .55, .83, 1 } },
    { value = "art_fel", label = "BORDER_ART_FEL", group = "element", file = Media.textures.FRAME_FEL, ring = { .45, .90, .20 } },
    { value = "art_void", label = "BORDER_ART_VOID", group = "element", file = Media.textures.FRAME_VOID, ring = { .48, .25, .82 } },
    { value = "art_arcane", label = "BORDER_ART_ARCANE", group = "element", file = Media.textures.FRAME_ARCANE, ring = { .82, .45, 1 } },
    { value = "art_blood", label = "BORDER_ART_BLOOD", group = "element", file = Media.textures.FRAME_BLOOD, ring = { .75, .10, .16 } },
    { value = "art_grove", label = "BORDER_ART_GROVE", group = "element", file = Media.textures.FRAME_GROVE, ring = { .45, .70, .25 } },
    { value = "art_holy", label = "BORDER_ART_HOLY", group = "element", file = Media.textures.FRAME_HOLY, ring = { 1, .90, .60 } },
}
local byValue = {}
for _, e in ipairs(B.ART) do byValue[e.value] = e end

function B.Get(style) return byValue[style] end

-- The colour of a grey picture or a coloured line: the player's, else the one the choice stands for.
function B.Color(e, color)
    if type(color) == "table" and e.tint then return Skin:SpecColor(color) end
    if e.tint == "class" then return Skin:SpecColor({ token = "class" }) end
    if e.tint == "accent" then return Theme:Color("accent.primary") end
    if e.tint == "black" then return 0.16, 0.16, 0.18, 1 end -- (black times grey is black: a little light keeps the bevel)
    return 1, 1, 1, 1
end

-- The colour of the outline on a button with a shape of its own.
function B.RingColor(e, color)
    if e.ring then return e.ring[1], e.ring[2], e.ring[3], 1 end
    return B.Color(e, color)
end

local worn = setmetatable({}, { __mode = "k" }) -- frame -> its picture
local function fit(frame)
    local t = worn[frame]
    local w, h = frame:GetWidth(), frame:GetHeight()
    if ns.Secret.IsSecret(w) or ns.Secret.IsSecret(h) or not (w and h) or w < 1 or h < 1 then w, h = 36, 36 end
    local x, y = w / INSIDE, h / INSIDE
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", -x, y)
    t:SetPoint("BOTTOMRIGHT", x, -y)
end

function B.Show(frame, e, color)
    local t = worn[frame]
    if not t then
        t = frame:CreateTexture(nil, "BORDER", nil, 7)
        worn[frame] = t
        -- (its size often comes after its border; a button of the game's aura container takes no script and has its size)
        if not Skin.Sealed(frame) then
            ns.HookScript(frame, "OnSizeChanged", function() if worn[frame]:IsShown() then fit(frame) end end)
        end
    end
    t:SetTexture(e.file)
    t:SetVertexColor(B.Color(e, color))
    fit(frame)
    t:Show()
end

function B.Hide(frame) if worn[frame] then worn[frame]:Hide() end end
function B.Fade(frame, alpha) if worn[frame] then worn[frame]:SetAlpha(alpha) end end
function B.PictureOf(frame) return worn[frame] end -- (for the tests)
