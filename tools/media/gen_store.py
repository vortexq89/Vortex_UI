#!/usr/bin/env python3
"""The pictures of the store pages (CurseForge, Wago): banner, section headings, link buttons, icon tiles, the theme sheet.

    python3 tools/media/gen_store.py OUT    # e.g. ../vq8-website/public/vortex-ui/store

They are served from vq8s.com/vortex-ui/store/, and the text of both pages names them. Drawn by
Chrome from the addon's own parts: the emblem, Phosphor's duotone icons (MIT), Vortex Font, Cinzel for the wordmark only, and
the pictures of docs/pictures. Headings and theme sheet are drawn at twice the width a store shows; buttons and icon tiles are
shown at their own size there, so they are drawn at it.
"""
import base64
import pathlib
import subprocess
import sys
import tempfile

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
AQUA, VIOLET, INK, MUTED = "#2FD3F7", "#5B3DF5", "#EAF6FF", "#A9B8D4"

HEADINGS = {  # file: icon, words
    "why": ("sparkle", "Why Vortex"),
    "themes": ("palette", "Seven themes"),
    "looks": ("image-square", "How it looks"),
    "inside": ("squares-four", "What is inside"),
    "install": ("download-simple", "Install"),
    "commands": ("terminal-window", "Commands"),
    "help": ("bug", "Something wrong?"),
}
BUTTONS = {"website": ("globe", "Website"), "guide": ("book-open", "Guide"), "changes": ("scroll", "Changes"), "github": ("github-logo", "GitHub")}
TILES = {
    "frames": "user-square", "cleanse": "hand-heart", "bars": "squares-four", "bosses": "timer", "combat": "sword", "market": "coins",
    "sim": "chart-line-up", "world": "compass", "everyday": "chat-circle-dots", "care": "shield-check",
}
THEMES = [  # name, colour, look, its place in docs/pictures/themes.jpg
    ("Vortex", "#2FD3F7", "blue flames", 0, 0), ("Phoenix", "#FF8A1F", "sparks", 804, 0),
    ("Clean", "#4C9BFF", "ice", 0, 238), ("Vivid", "#A66BFF", "lightning", 804, 238),
    ("Grove", "#3FD68C", "vines", 0, 476), ("Crimson", "#FF5468", "thorns", 804, 476),
    ("Moonlight", "#C9D2E3", "mist and stars", 402, 714),
]


def data(path, mime):
    return f"data:{mime};base64," + base64.b64encode(pathlib.Path(path).read_bytes()).decode()


def font(name, file, weight):
    return f"@font-face{{font-family:{name};font-weight:{weight};src:url({data(ROOT / 'Media/Fonts' / file, 'font/ttf')})}}"


FONTS = font("Vortex", "VortexFont-Bold.ttf", 700) + font("Vortex", "VortexFont-SemiBold.ttf", 600) + font(
    "Vortex", "VortexFont-Regular.ttf", 400) + font("Brand", "Cinzel-Bold.ttf", 700)
EMBLEM = data(ROOT / "tools/media/brand/vortex.svg", "image/svg+xml")


def icon(name, size, colour=AQUA):
    svg = (ROOT / f"tools/media/phosphor/{name}-duotone.svg").read_text()
    return svg.replace("<svg ", f'<svg width="{size}" height="{size}" style="color:{colour};fill:{colour};flex:none" ', 1)


def shoot(out, name, width, height, body, css="", quality=None):
    html = f"<meta charset=utf-8><style>{FONTS}*{{box-sizing:border-box;margin:0}}html,body{{width:{width}px;height:{height}px;" \
           f"overflow:hidden;background:transparent;font-family:Vortex;color:{INK}}}{css}</style>{body}"
    with tempfile.TemporaryDirectory() as tmp:
        page, png = pathlib.Path(tmp) / "p.html", pathlib.Path(tmp) / "p.png"
        page.write_text(html, encoding="utf-8")
        subprocess.run(["google-chrome", "--headless=new", "--no-sandbox", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                        "--default-background-color=00000000", f"--window-size={width},{height + 200}", f"--screenshot={png}", page.as_uri()],
                       check=True, capture_output=True)
        image = Image.open(png).convert("RGBA").crop((0, 0, width, height))
    if quality:
        image.convert("RGB").save(out / f"{name}.jpg", quality=quality, optimize=True, progressive=True)
    else:
        image.save(out / f"{name}.png", optimize=True)


def banner(out):
    css = f"""
    .b{{position:relative;width:1400px;height:700px;background:#070A16;overflow:hidden}}
    .shot{{position:absolute;right:-60px;top:-6px;width:1262px;height:710px}}
    .veil{{position:absolute;inset:0;background:linear-gradient(90deg,#070A16 0%,#070A16 46%,rgba(7,10,22,.8) 54%,rgba(7,10,22,.1) 74%,rgba(7,10,22,0) 100%)}}
    .art{{position:absolute;left:-250px;top:-210px;width:1120px;opacity:.13}}
    .t{{position:absolute;left:76px;top:0;height:700px;display:flex;flex-direction:column;justify-content:center;width:640px}}
    .mark{{display:flex;align-items:center;gap:26px}} .mark img{{width:132px;filter:drop-shadow(0 0 26px rgba(47,211,247,.45))}}
    .mark b{{font:700 82px Brand;letter-spacing:.01em}}
    p{{font-size:33px;line-height:1.32;margin-top:34px;font-weight:600;width:560px}}
    .g{{margin-top:34px;display:flex;gap:34px;font-size:24px;color:{MUTED};font-weight:600}} .g span{{display:flex;align-items:center;gap:11px}}
    .e{{position:absolute;left:0;right:0;bottom:0;height:5px;background:linear-gradient(90deg,{AQUA},{VIOLET})}}"""
    shot = data(ROOT / "docs/pictures/hero.jpg", "image/jpeg")
    shoot(out, "banner", 1400, 700, f"""<div class=b><img class=shot src="{shot}"><div class=veil></div><img class=art src="{EMBLEM}">
    <div class=t><div class=mark><img src="{EMBLEM}"><b>Vortex UI</b></div>
    <p>One interface for World of Warcraft that looks like it was made in one go.</p>
    <div class=g><span>{icon('sword', 32)}Retail</span><span>{icon('shield', 32)}WoW Forever</span><span>{icon('globe', 32)}10 languages</span></div>
    </div><div class=e></div></div>""", css, 88)


def headings(out):
    css = f"""
    .h{{position:relative;width:1200px;height:112px;border-radius:16px;overflow:hidden;display:flex;align-items:center;gap:24px;padding:0 34px;
      background:linear-gradient(90deg,#141B38 0%,#0D1226 55%,#0A0E1E 100%)}}
    .h b{{font-size:47px;letter-spacing:-.01em}} .h img{{position:absolute;right:-34px;top:-94px;width:300px;opacity:.22}}
    .h i{{position:absolute;left:0;bottom:0;height:4px;width:100%;background:linear-gradient(90deg,{AQUA},{VIOLET} 55%,transparent)}}"""
    for name, (glyph, words) in HEADINGS.items():
        shoot(out, "h-" + name, 1200, 112, f'<div class=h>{icon(glyph, 60)}<b>{words}</b><img src="{EMBLEM}"><i></i></div>', css)


def buttons(out):
    css = f""".b{{width:126px;height:42px;border-radius:8px;display:flex;align-items:center;justify-content:center;gap:8px;font-size:15px;font-weight:600;
      background:#141B38;border:1px solid #2B5E86}}"""
    for name, (glyph, words) in BUTTONS.items():
        shoot(out, "b-" + name, 126, 42, f"<div class=b>{icon(glyph, 20)}{words}</div>", css)


def tiles(out):
    css = ".t{width:52px;height:52px;border-radius:10px;display:flex;align-items:center;justify-content:center;" \
          "background:linear-gradient(160deg,#1C2550,#0F1530);border:1px solid #2B4F7A}"
    for name, glyph in TILES.items():
        shoot(out, "i-" + name, 52, 52, f"<div class=t>{icon(glyph, 32)}</div>", css)


def themes(out):
    sheet = Image.open(ROOT / "docs/pictures/themes.jpg").convert("RGB")
    cards = ""
    with tempfile.TemporaryDirectory() as tmp:
        for name, colour, edge, x, y in THEMES:
            part = pathlib.Path(tmp) / f"{name}.jpg"
            sheet.crop((x, y, x + 796, y + 216)).save(part, quality=95)
            cards += f'<div class=c style="--c:{colour}"><img src="{data(part, "image/jpeg")}"><div class=n><b>{name}</b><span>{edge}</span></div></div>'
    cards += f'<div class="c l"><img src="{EMBLEM}"><p>Every place can have another edge, a still line of light, or none.</p></div>'
    css = f"""body{{background:#070A16}} .g{{display:grid;grid-template-columns:1fr 1fr;gap:16px;padding:16px;width:1400px}}
    .c{{border-radius:12px;overflow:hidden;background:#0D1226;height:240px;border:1px solid #1E2848}} .c>img{{display:block;width:100%;height:185px;object-fit:cover}}
    .n{{display:flex;align-items:center;justify-content:space-between;height:54px;padding:0 20px;border-top:3px solid var(--c)}}
    .n b{{font-size:25px;color:var(--c)}} .n span{{font-size:21px;color:{MUTED}}}
    .l{{display:flex;align-items:center;gap:26px;padding:0 44px}} .l>img{{width:120px;height:120px}} .l p{{font-size:25px;line-height:1.35;font-weight:600}}"""
    shoot(out, "themes", 1400, 1040, f"<div class=g>{cards}</div>", css, 88)


def main():
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for draw in (banner, headings, buttons, tiles, themes):
        draw(out)
    for name in ("setup", "unitframes", "raid", "town"):
        Image.open(ROOT / f"docs/pictures/{name}.jpg").save(out / f"{name}.jpg", quality=88, optimize=True, progressive=True)
    print(sum(1 for _ in out.iterdir()), "pictures,", sum(f.stat().st_size for f in out.iterdir()) // 1024, "KB")


if __name__ == "__main__":
    main()
