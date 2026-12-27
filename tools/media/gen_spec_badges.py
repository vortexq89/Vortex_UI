#!/usr/bin/env python3
"""Draws Vortex's own spec icons (UI/SpecIcon.lua, style "vortex"): a badge for every specialization and class.

The symbols are from game-icons.net (Lorc, Delapouite and others, CC BY 3.0, credited in Media/Icons/LICENSE-SPECS); the
plate, light, rim and colours are drawn here. As with the glyphs (gen_icons.py) every size on the screen has a picture of
its own, because the game does not shrink a picture well.
  python3 tools/media/gen_spec_badges.py            writes Media/Icons/SpecBadges.tga and Core/SpecIconData.lua
  python3 tools/media/gen_spec_badges.py --fetch D  copies the symbols from an unpacked @iconify-json/game-icons in D
"""
import io
import json
import pathlib
import sys

import cairosvg
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "tools" / "media" / "spec_glyphs"
SHEET = 1024
GUTTER = 1
SIZES = [48, 40, 36, 32, 28, 26, 24, 22, 21, 20, 19, 18, 17, 16, 15, 14, 13, 12]
SS = 8  # drawn this much larger, then brought down once

CLASS = {
    "WARRIOR": (198, 155, 109), "PALADIN": (244, 140, 186), "HUNTER": (170, 211, 114), "ROGUE": (255, 244, 104),
    "PRIEST": (232, 238, 250), "DEATHKNIGHT": (216, 44, 70), "SHAMAN": (22, 122, 232), "MAGE": (63, 199, 235),
    "WARLOCK": (143, 143, 246), "MONK": (0, 255, 152), "DRUID": (255, 124, 10), "DEMONHUNTER": (186, 62, 222),
    "EVOKER": (51, 170, 146),
}
# specialization ID (or class) -> class, symbol
BADGES = [
    (250, "DEATHKNIGHT", "droplets"), (251, "DEATHKNIGHT", "frozen-block"), (252, "DEATHKNIGHT", "raise-zombie"),
    (577, "DEMONHUNTER", "crossed-sabres"), (581, "DEMONHUNTER", "horned-helm"), (1480, "DEMONHUNTER", "vortex"),
    (102, "DRUID", "moon"), (103, "DRUID", "claw-slashes"), (104, "DRUID", "bear-head"), (105, "DRUID", "three-leaves"),
    (1467, "EVOKER", "spiked-dragon-head"), (1468, "EVOKER", "emerald"), (1473, "EVOKER", "hourglass"),
    (253, "HUNTER", "wolf-head"), (254, "HUNTER", "archery-target"), (255, "HUNTER", "barbed-spear"),
    (62, "MAGE", "star-swirl"), (63, "MAGE", "flame"), (64, "MAGE", "snowflake-2"),
    (268, "MONK", "beer-stein"), (269, "MONK", "fist"), (270, "MONK", "lotus"),
    (65, "PALADIN", "holy-grail"), (66, "PALADIN", "templar-shield"), (70, "PALADIN", "thor-hammer"),
    (256, "PRIEST", "yin-yang"), (257, "PRIEST", "angel-wings"), (258, "PRIEST", "tentacles-skull"),
    (259, "ROGUE", "poison-bottle"), (260, "ROGUE", "pirate-flag"), (261, "ROGUE", "hood"),
    (262, "SHAMAN", "lightning-trio"), (263, "SHAMAN", "fire-axe"), (264, "SHAMAN", "big-wave"),
    (265, "WARLOCK", "haunting"), (266, "WARLOCK", "daemon-skull"), (267, "WARLOCK", "burning-meteor"),
    (71, "WARRIOR", "broadsword"), (72, "WARRIOR", "crossed-axes"), (73, "WARRIOR", "bordered-shield"),
    ("WARRIOR", "WARRIOR", "crossed-swords"), ("PALADIN", "PALADIN", "winged-shield"), ("HUNTER", "HUNTER", "pocket-bow"),
    ("ROGUE", "ROGUE", "daggers"), ("PRIEST", "PRIEST", "ankh"), ("DEATHKNIGHT", "DEATHKNIGHT", "crowned-skull"),
    ("SHAMAN", "SHAMAN", "totem-head"), ("MAGE", "MAGE", "wizard-staff"), ("WARLOCK", "WARLOCK", "pentacle"),
    ("MONK", "MONK", "meditation"), ("DRUID", "DRUID", "oak"), ("DEMONHUNTER", "DEMONHUNTER", "evil-wings"),
    ("EVOKER", "EVOKER", "dragon-head"),
]
COLS = 14


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def ramp(n, top, bottom):
    t = np.linspace(0, 1, n)[:, None, None]
    line = np.array(top, float)[None, None] * (1 - t) + np.array(bottom, float)[None, None] * t
    return Image.fromarray(np.broadcast_to(line, (n, n, 3)).clip(0, 255).astype("uint8").copy())


def glyph(name, n):
    body = (SRC / f"{name}.svg").read_text(encoding="utf-8")
    return Image.open(io.BytesIO(cairosvg.svg2png(bytestring=body.encode(), output_width=n, output_height=n))).getchannel("A")


def badge(cls, symbol, px):
    n = px * SS
    colour = CLASS[cls]
    radius = round(n * 0.2)
    shape = Image.new("L", (n, n), 0)
    ImageDraw.Draw(shape).rounded_rectangle((0, 0, n - 1, n - 1), radius, fill=255)
    night = (15, 18, 38)
    plate = ramp(n, mix(night, colour, 0.40), mix(night, colour, 0.10))
    # light behind the symbol, from above
    y, x = np.mgrid[0:n, 0:n] / n
    light = np.clip(1 - np.hypot(x - 0.5, (y - 0.42) * 1.05) / 0.62, 0, 1) ** 1.7 * 0.42
    plate = Image.composite(Image.new("RGB", (n, n), tuple(map(int, colour))), plate, Image.fromarray((light * 255).astype("uint8")))
    # the symbol: larger on small badges, where every pixel counts
    g = round(n * (0.80 if px <= 18 else 0.74 if px <= 28 else 0.70))
    ink = Image.new("L", (n, n), 0)
    ink.paste(glyph(symbol, g), ((n - g) // 2, (n - g) // 2))
    if px > 18:
        drop = ImageChops.offset(ink, 0, round(n * 0.03)).filter(ImageFilter.GaussianBlur(n * 0.022))
        plate = Image.composite(Image.new("RGB", (n, n), (5, 6, 14)), plate, drop.point(lambda v: int(v * 0.75)))
    plate = Image.composite(ramp(n, mix(colour, (255, 255, 255), 0.88), mix(colour, (255, 255, 255), 0.45)), plate, ink)
    # one screen pixel of rim (two on large badges), lit from above
    w = SS * (2 if px >= 40 else 1)
    inner = Image.new("L", (n, n), 0)
    ImageDraw.Draw(inner).rounded_rectangle((w, w, n - 1 - w, n - 1 - w), max(1, radius - w), fill=255)
    plate = Image.composite(ramp(n, mix(colour, (255, 255, 255), 0.35), mix(night, colour, 0.62)), plate,
                            ImageChops.subtract(shape, inner))
    out = plate.resize((px, px), Image.LANCZOS)
    out.putalpha(shape.resize((px, px), Image.LANCZOS))
    return out


def main():
    sheet = Image.new("RGBA", (SHEET, SHEET), (0, 0, 0, 0))
    rows = -(-len(BADGES) // COLS)
    shelves, tiers = [], []  # [y, height, used width]: a block goes on the first shelf with room for it
    for px in SIZES:
        cell = px + 2 * GUTTER
        w, h = COLS * cell, rows * cell
        shelf = next((s for s in shelves if s[1] >= h and s[2] + w <= SHEET), None)
        if not shelf:
            shelf = [sum(s[1] for s in shelves), h, 0]
            shelves.append(shelf)
        if shelf[0] + h > SHEET:
            raise SystemExit(f"{px} px does not fit the sheet")
        x, y = shelf[2], shelf[0]
        shelf[2] += w
        for i, (_, cls, symbol) in enumerate(BADGES):
            sheet.paste(badge(cls, symbol, px), (x + i % COLS * cell + GUTTER, y + i // COLS * cell + GUTTER))
        tiers.append((px, cell, x, y))
    sheet.save(ROOT / "Media" / "Icons" / "SpecBadges.tga", compression=None)
    lines = ["local _, ns = ...", "", "-- GENERATED by tools/media/gen_spec_badges.py. Do not edit by hand.",
             "-- Vortex's own spec icons: symbols from game-icons.net (CC BY 3.0, Media/Icons/LICENSE-SPECS), the rest drawn there.",
             "ns.SpecIconData = {", f"    cols = {COLS},", "    tiers = {"]
    for px, cell, tx, ty in sorted(tiers):
        lines.append(f'        {{ file = "SpecBadges", px = {px}, cell = {cell}, gutter = {GUTTER}, x = {tx}, y = {ty}, '
                     f"width = {SHEET}, height = {SHEET} }},")
    lines += ["    },", "    index = { -- by specialization ID, and by class where the spec is not known"]
    for i, (key, _, symbol) in enumerate(BADGES, start=1):
        lines.append(f"        [{key}] = {i}, -- {symbol}" if isinstance(key, int) else f"        {key} = {i}, -- {symbol}")
    lines += ["    },", "}", ""]
    (ROOT / "Core" / "SpecIconData.lua").write_text("\n".join(lines), encoding="utf-8")
    print(f"{len(BADGES)} badges, {len(SIZES)} sizes, sheet used to {shelves[-1][0] + shelves[-1][1]} of {SHEET}")


def fetch(folder):
    icons = json.loads((pathlib.Path(folder) / "icons.json").read_text(encoding="utf-8"))["icons"]
    for _, _, symbol in BADGES:
        body = icons[symbol]["body"].replace("currentColor", "#fff")
        (SRC / f"{symbol}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">{body}</svg>\n',
                                           encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--fetch":
        fetch(sys.argv[2])
    main()
