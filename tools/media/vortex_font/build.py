"""The two typefaces of the interface, both cut from OFL variable fonts that reserve no name.

  Vortex Font     the default, from Inter Tight (Copyright 2016 The Inter Project Authors)
  Vortex Classic  the default up to 2.7, from Sofia Sans Semi Condensed (Copyright 2019 The Sofia Sans Project Authors)

    python3 tools/media/vortex_font/build.py <google/fonts checkout> [out dir]

What is changed, and why:
  weights   three cuts of the variable master, picked on the game's own kind of rendering (greyscale, no subpixels): one for
            sentences, one for numbers and names on bars, one for titles
  figures   the tabular figures become the plain ones, so timers and health numbers never jitter (the game cannot ask a
            font for its tabular set)
  size      the em is set so that a line is as wide in both: saved sizes and every layout still fit
  metrics   the line box is centred on the capitals; text set to the middle of a bar sits in its middle
  coverage  Latin, Greek and Cyrillic, punctuation, currency and a few symbols; hints dropped (the game does not use them)"""
import pathlib
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = pathlib.Path(__file__).resolve().parents[3]
# name -> source, share of the design's em that makes one em here, (style, weight of the master, weight it says it is)
FACES = {
    "Vortex Font": ("ofl/intertight/InterTight[wght].ttf", 1.0, (("Regular", 500, 400), ("SemiBold", 620, 600), ("Bold", 720, 700))),
    "Vortex Classic": ("ofl/sofiasanssemicondensed/SofiaSansSemiCondensed[wght].ttf", 0.935,
                       (("Regular", 540, 400), ("SemiBold", 670, 600), ("Bold", 790, 700))),
}
RANGES = ((0x20, 0x7E), (0xA0, 0x24F), (0x259, 0x259), (0x2BB, 0x2DD), (0x300, 0x304), (0x306, 0x308), (0x30A, 0x30C), (0x323, 0x328),
          (0x370, 0x3FF), (0x400, 0x4FF), (0x1E00, 0x1EFF), (0x2010, 0x2044), (0x20A0, 0x20BF), (0x2116, 0x2122), (0x2190, 0x2193),
          (0x2212, 0x2265))
LINE = 1.2  # line box, in ems


def build(source, family, share, style, weight, css):
    font = instancer.instantiateVariableFont(TTFont(source), {"wght": weight})
    tabular = {}
    gsub = font["GSUB"].table
    for rec in gsub.FeatureList.FeatureRecord:
        if rec.FeatureTag == "tnum":
            for i in rec.Feature.LookupListIndex:
                for sub in gsub.LookupList.Lookup[i].SubTable:
                    tabular.update(getattr(getattr(sub, "ExtSubTable", sub), "mapping", {}))
    for table in font["cmap"].tables:
        for cp, name in list(table.cmap.items()):
            if 0x30 <= cp <= 0x39 and name in tabular:
                table.cmap[cp] = tabular[name]

    opt = subset.Options()
    opt.hinting, opt.layout_features, opt.name_IDs, opt.notdef_outline = False, ["kern", "mark", "mkmk", "ccmp", "locl"], ["*"], True
    cut = subset.Subsetter(opt)
    cut.populate(unicodes=[c for a, b in RANGES for c in range(a, b + 1)])
    cut.subset(font)

    em = font["head"].unitsPerEm = round(font["head"].unitsPerEm * share)
    cap, half = font["OS/2"].sCapHeight, LINE * em / 2
    up, down = round(cap / 2 + half), round(cap / 2 - half)
    hhea, os2 = font["hhea"], font["OS/2"]
    hhea.ascent, hhea.descent, hhea.lineGap = up, down, 0
    os2.sTypoAscender, os2.sTypoDescender, os2.sTypoLineGap, os2.usWinAscent, os2.usWinDescent = up, down, 0, up, -down
    os2.usWeightClass = css

    wide = max(font["hmtx"][font.getBestCmap()[c]][0] for c in range(0x30, 0x3A))
    for c in range(0x30, 0x3A):  # (a cut between two masters rounds one figure a unit off)
        glyph = font.getBestCmap()[c]
        font["hmtx"][glyph] = (wide, font["hmtx"][glyph][1])
    names = font["name"]
    for rec in list(names.names):
        if rec.nameID in (1, 2, 3, 4, 6, 16, 17, 21, 22, 25):
            names.removeNames(nameID=rec.nameID)
    full = family if style == "Regular" else "%s %s" % (family, style)
    for i, text in ((1, full if style == "SemiBold" else family), (2, "Bold" if style == "Bold" else "Regular"), (3, "3.0;VUI;" + full),
                    (4, full), (6, family.replace(" ", "") + "-" + style), (16, family), (17, style)):
        names.setName(text, i, 3, 1, 0x409)
    names.setName("Version 3.000", 5, 3, 1, 0x409)
    return font


def main():
    out = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "Media" / "Fonts"
    for family, (source, share, cuts) in FACES.items():
        for style, weight, css in cuts:
            font = build(pathlib.Path(sys.argv[1]) / source, family, share, style, weight, css)
            path = out / f"{family.replace(' ', '')}-{style}.ttf"
            font.save(path)
            digits = {font["hmtx"][font.getBestCmap()[c]][0] for c in range(0x30, 0x3A)}
            print(path.name, path.stat().st_size, "characters", len(font.getBestCmap()), "digit widths", digits)


if __name__ == "__main__":
    main()
