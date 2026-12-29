#!/usr/bin/env python3
"""Rasterizes the Vortex icon set (Phosphor, MIT). The emblem and logo come from gen_brand.py.

Outputs (run from the repo root: python3 tools/media/gen_icons.py):
  Media/Icons/IconsSmall.tga, IconsMedium.tga, IconsLarge.tga, IconsHuge.tga   the glyphs, white, one block per size
  Media/Icons/Relief*.tga      the same glyphs as solid bodies lit from the upper left, in greys: the game multiplies a colour in
  Media/Icons/Color*.tga       the same again, each in the materials of icon_map.MATERIALS (gold, steel, ruby, leather ...)
  Media/Icons/LICENSE                                           Phosphor licence
  Core/IconData.lua                                             generated manifest (names, sizes, blocks)
The game samples a texture once per screen pixel and does not mipmap addon TGAs, so a glyph drawn smaller than its
picture loses pixels. Every size from 9 to 20 px therefore has its own picture, and larger ones step up; ns.Icons draws
a glyph at exactly one of these sizes. Up to 20 px the bold line set is used (its strokes are at least one whole pixel
wide there); above that the duotone set."""
import io
import pathlib
import re
import shutil
import sys

import cairosvg
import numpy as np
from PIL import Image
from scipy.ndimage import binary_fill_holes, distance_transform_edt, gaussian_filter

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from icon_map import ICONS, MATERIALS  # noqa: E402

SRC = ROOT / "tools" / "media" / "phosphor"
ICON_OUT = ROOT / "Media" / "Icons"
COLS = 16  # glyphs per row of a block
MAX_EDGE = 1024
DUOTONE_ALPHA = 0.3  # Phosphor ships 0.2; slightly stronger so the fill reads at 16 px on dark panels
# Micro-control glyphs keep only the line layer: Phosphor's duotone fill for these is a solid box that reads as a
# checkbox behind a close "x" or a check mark.
LINE_ONLY = {"close", "check", "add", "minus", "chevron-right", "chevron-down", "chevron-left", "resize", "grow", "shrink"}
SHEETS = [("IconsSmall", 1024, (20, 19, 18, 17, 16, 15, 14, 13, 12, 11, 10, 9, 22)),  # glyph sizes in screen pixels
          ("IconsMedium", 1024, (36, 24, 32, 28)),
          ("IconsLarge", 1024, (44,)), ("IconsHuge", 1024, (62,))]
# the two sets with depth: fewer small sizes, and none below 14 px, where a shaded body is only a smudge (the flat ones serve)
DEEP = [("Small", 1024, (20, 18, 16, 22, 14)), ("Medium", 1024, (36, 24, 32, 28)), ("Large", 1024, (44,)), ("Huge", 1024, (62,))]
GUTTER = 1
BOLD_UP_TO = 20


# shade, middle, light, shine of a material
METAL = {
    "gold": ("4a2503", "bd740f", "ffcc40", "fff6c4"), "steel": ("1b2636", "5d7288", "bccddb", "ffffff"),
    "ruby": ("3b0209", "a50f22", "f4455a", "ffd0d0"), "sapphire": ("06164a", "1650c4", "4fa8ff", "dff3ff"),
    "emerald": ("04301a", "0f8a45", "4be08a", "dcffe8"), "amethyst": ("22073f", "6f28c0", "b877ff", "f1ddff"),
    "ember": ("3f0a02", "c23a08", "ff8a2a", "fff0b0"), "cyan": ("033240", "0893b8", "3fe0ff", "e2fcff"),
    "leather": ("26120a", "6d3a1c", "b87842", "f0cfa0"), "paper": ("4b3a20", "b39a68", "efdcae", "fffbe8"),
    "bone": ("3d3a33", "9a9384", "e6dfcf", "ffffff"), "rose": ("40062a", "c02a78", "ff7ab8", "ffe3f1"),
    "grey": ("2a2a2a", "8c8c8c", "dcdcdc", "ffffff"),
}
LIGHTER = r'<(path|rect|circle|polygon|ellipse)[^>]*opacity="0\.2"[^>]*/>'  # Phosphor's shaded part


def pow2(n):
    p = 1
    while p < n:
        p *= 2
    return p


def bold_svg(name):
    return (SRC / f"{name}-bold.svg").read_text(encoding="utf-8").replace('fill="currentColor"', 'fill="#ffffff"')


def white_svg(name, line_only=False):
    svg = (SRC / f"{name}-duotone.svg").read_text(encoding="utf-8")
    svg = svg.replace('fill="currentColor"', 'fill="#ffffff"')
    if line_only:
        return re.sub(r'<(path|rect|circle|polygon)[^>]*opacity="0\.2"[^>]*/>', "", svg)
    return re.sub(r'opacity="0\.2"', f'opacity="{DUOTONE_ALPHA}"', svg)


def render(svg, size):
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=size, output_height=size)
    im = Image.open(io.BytesIO(png)).convert("RGBA")
    # pure white RGB everywhere (no dark fringes when tinted/filtered), alpha carries the glyph
    return Image.merge("RGBA", (Image.new("L", im.size, 255),) * 3 + (im.getchannel("A"),))


def cover(svg, px):
    svg = svg.replace("currentColor", "#fff")
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=px, output_height=px)
    return np.asarray(Image.open(io.BytesIO(png)).convert("RGBA"))[..., 3] / 255


def glyph_parts(name, glyph, px, bold):
    """The body and the lines of a glyph as two covers of px x px."""
    svg = (SRC / f"{glyph}-duotone.svg").read_text(encoding="utf-8")
    line = cover(re.sub(LIGHTER, "", svg), px)
    if bold:
        line = np.maximum(line, cover((SRC / f"{glyph}-bold.svg").read_text(encoding="utf-8"), px))
    material = MATERIALS.get(name)
    if not material:  # a control: its lines alone, as round bars
        return np.zeros((px, px)), line
    shaded = "".join(m.group(0).replace('opacity="0.2"', "") for m in re.finditer(LIGHTER, svg))
    body = cover(re.match(r"<svg[^>]*>", svg).group(0) + shaded + "</svg>", px)
    if len(material) > 2:
        body = np.maximum(body, binary_fill_holes(line > .5))
    return body, line


def ramp(material, t):
    stops = [[int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)] for c in METAL[material]]
    return np.stack([np.interp(t, (0, .35, .72, 1), [c[i] for c in stops]) for i in range(3)], -1)


def lit(h, ss, depth, shine):
    """Diffuse and shine of a height map in pixels under a lamp at the upper left."""
    gy, gx = np.gradient(gaussian_filter(h, ss * .35), 1 / ss)
    n = np.stack([-gx * depth, -gy * depth, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    lamp = np.array([-.45, -.68, .58])
    lamp /= np.linalg.norm(lamp)
    half = lamp + [0, 0, 1]
    half /= np.linalg.norm(half)
    return np.clip(n @ lamp, 0, 1), shine * np.clip(n @ half, 0, 1) ** 20


def dome(shape, radius, ss):
    t = np.clip(distance_transform_edt(shape > .5) / ss / radius, 0, 1)
    return np.sqrt(1 - (1 - t) ** 2) * radius


def deep(name, glyph, px, coloured):
    """The glyph as a solid thing: a shadow, a dark rim, a rounded body and its lines as raised bars on it."""
    ss = max(4, round(256 / px))
    n, pad = px * ss, int(ss * px * .045)
    body, line = (np.pad(m, pad)[:n, :n] for m in glyph_parts(name, glyph, n - 2 * pad, px <= BOLD_UP_TO))
    of_body, of_line = MATERIALS.get(name, ("grey", "grey"))[:2] if coloured else ("grey", "grey")
    whole, k, solid = np.maximum(body, line), px / 24, body.max() > .5
    out = np.zeros((n, n, 4))

    def lay(rgb, a):
        a = np.clip(a, 0, 1)[..., None]
        out[..., :3] = rgb * a + out[..., :3] * (1 - a)
        out[..., 3:] = a + out[..., 3:] * (1 - a)

    drop = (int(ss * .9 * k), int(ss * .35 * k))
    lay(np.zeros(3), np.roll(gaussian_filter(whole, ss * .7 * k), drop, (0, 1)) * .55)
    lay(ramp(of_line, np.zeros(1))[0] * .45, 1.4 - distance_transform_edt(whole < .5) / ss / (.55 * k))
    fall = .5 - np.linspace(0, 1, n)[:, None]  # lighter at the top
    big = dome(whole, 2.6 * k, ss) if solid else np.zeros((n, n))
    if solid:
        diff, spec = lit(big, ss, 1, .35)
        lay(np.clip(ramp(of_body, np.clip(diff * .85 - .08 + fall * .22, 0, 1)) + spec[..., None], 0, 1), whole)
        lay(np.zeros(3), np.clip(gaussian_filter(line, ss * .8 * k) * 1.1, 0, 1) * (1 - line) * .45 * (whole > .5))
    diff, spec = lit(dome(line, 1.1 * k, ss) + big * .35, ss, 1.15, .55)
    lay(np.clip(ramp(of_line, np.clip(diff * .95 + .10 + fall * .15, 0, 1)) + spec[..., None], 0, 1), line)
    small = out.reshape(px, ss, px, ss, 4).mean((1, 3))  # (premultiplied, so no edge takes the colour of nothing)
    small[..., :3] /= np.maximum(small[..., 3:], 1e-6)
    return Image.fromarray((small.clip(0, 1) * 255 + .5).astype("u1"), "RGBA")


def save_tga(im, path):
    # Uncompressed, like every other Vortex texture: RLE TGAs are documented as supported, but the 2.0 atlases
    # (RLE, 1024x2048) rendered nothing on a 12.1.5 client, so the shipped art uses the most conservative format.
    if max(im.size) > MAX_EDGE:
        raise SystemExit(f"{path.name}: {im.size[0]}x{im.size[1]} exceeds {MAX_EDGE} px")
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, compression=None)


def block(cols, glyph_px, gutter, bold, look=None):
    cell = glyph_px + 2 * gutter
    rows = (len(ICONS) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (255, 255, 255, 0))
    for i, (name, glyph) in enumerate(ICONS):
        if look:
            if look == "Relief" or name in MATERIALS:
                sheet.paste(deep(name, glyph, glyph_px, look == "Color"), (i % cols * cell + gutter, i // cols * cell + gutter))
            continue
        svg = bold_svg(glyph) if bold else white_svg(glyph, name in LINE_ONLY)
        sheet.paste(render(svg, glyph_px), (i % cols * cell + gutter, i // cols * cell + gutter))
    return sheet


def atlases(sheets, look=None):
    """Packs the blocks of a sheet side by side in shelves; the sheet's height is the power of two that holds them."""
    tiers = []
    for old in ICON_OUT.glob((look or "Icons") + "*.tga"):
        old.unlink()
    for file, width, sizes in sheets:
        x = y = shelf = 0
        placed = []
        for px in sizes:
            art = block(COLS, px, GUTTER, px <= BOLD_UP_TO, look)
            if x + art.width > width:
                x, y, shelf = 0, y + shelf, 0
            placed.append((art, x, y))
            tiers.append({"file": file, "px": px, "cell": px + 2 * GUTTER, "gutter": GUTTER, "x": x, "y": y, "width": width})
            x, shelf = x + art.width, max(shelf, art.height)
        height = pow2(y + shelf)
        sheet = Image.new("RGBA", (width, height), (255, 255, 255, 0))
        for art, ax, ay in placed:
            sheet.paste(art, (ax, ay))
        save_tga(sheet, ICON_OUT / f"{look or ''}{file}.tga")
        for tier in tiers:
            if tier["file"] == file:
                tier["height"] = height
    return sorted(tiers, key=lambda tier: tier["px"])


def write_tiers(lines, tiers, names):
    for t in tiers:
        lines.append("        { " + ", ".join(
            f'{k} = "{t[k]}"' if k in names else f"{k} = {t[k]}"
            for k in names + ("px", "cell", "gutter", "x", "y", "width", "height")) + " },")


def write_manifest(tiers, solid):
    lines = [
        "local _, ns = ...",
        "",
        "-- GENERATED by tools/media/gen_icons.py from tools/media/icon_map.py. Do not edit by hand.",
        "-- Glyphs: Phosphor Icons (bold up to 20 px, duotone above), MIT licence, see Media/Icons/LICENSE.",
        "-- tiers: one block of glyphs per size in screen pixels (px); x, y is the block's corner on its sheet.",
        "ns.IconData = {",
        f"    cols = {COLS},",
        "    tiers = {",
    ]
    write_tiers(lines, tiers, ("file",))
    lines += ["    },", "    -- the sets with depth: relief is in greys, color in its own colours, both laid out alike",
              "    deep = {"]
    write_tiers(lines, solid, ("relief", "color"))
    lines += ["    },", "    index = {"]
    for i, (name, _) in enumerate(ICONS, start=1):
        lines.append(f'        ["{name}"] = {i},')
    lines += ["    },", "    coloured = { -- the icons that are drawn in colour; the others are controls"]
    row = "       "
    for name, _ in ICONS:
        if name in MATERIALS:
            entry = f' ["{name}"] = true,'
            if len(row) + len(entry) > 130:
                lines.append(row)
                row = "       "
            row += entry
    lines += [row, "    },", "}", ""]
    (ROOT / "Core" / "IconData.lua").write_text("\n".join(lines), encoding="utf-8")


if __name__ == "__main__":
    ICON_OUT.mkdir(parents=True, exist_ok=True)
    shutil.copy(SRC / "LICENSE", ICON_OUT / "LICENSE")
    tiers = atlases(SHEETS)
    solid = atlases(DEEP, "Relief")
    atlases(DEEP, "Color")
    for tier in solid:
        tier["relief"], tier["color"] = "Relief" + tier["file"], "Color" + tier["file"]
    write_manifest(tiers, solid)
    total = sum(p.stat().st_size for p in ICON_OUT.glob("*.tga"))
    print(f"{len(ICONS)} icons, sizes {[t['px'] for t in tiers]}, {total / 1024:.0f} KiB of TGA")
