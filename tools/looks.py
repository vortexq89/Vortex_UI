#!/usr/bin/env python3
"""The gallery of looks on the website (/vortex-ui/looks): each look below becomes a string to paste (Profiles > Share) and a picture
of a dungeon fight, both made by the addon itself.

  python3 tools/looks.py /path/to/website            all of them: components/vortex-ui/looks.json and public/vortex-ui/looks/*.webp
                                                      (the whole screen, and <key>-near.webp for the card)
  python3 tools/looks.py /path/to/website --only goldleaf     that one, the others stay as they are
  python3 tools/looks.py --check                     every look can be made, read again and changes only the look

A look is a theme to start from and the settings of Appearance it changes (theme.<name>). Pictures need Pillow, numpy and fontTools."""
import argparse
import base64
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
FEW = {"bars": False, "minimap": True, "cast": False, "units": True, "group": False, "chat": False, "meter": False, "menu": False, "window": True}


def rgb(h):
    return {k: round(int(h[i:i + 2], 16) / 255, 3) for k, i in (("r", 0), ("g", 2), ("b", 4))}


LOOKS = [
    {"key": "goldleaf", "name": "Goldleaf", "kind": "Warm", "body": "Old gold on graphite with scooped corners, brushed bars and a few slow sparks.",
     "theme": "moonlight", "set": {"preset": "custom", "custom": rgb("E8B65A"), "barTexture": "Brushed", "corners": 7, "cornerShape": "SCOOP",
                                   "icons": "relief", "flame.look": "embers", "flame.color": "holy"}},
    {"key": "plain-steel", "name": "Plain Steel", "kind": "Quiet", "body": "Flat bars, square corners, one thin black line. Nothing moves.",
     "theme": "moonlight", "set": {"preset": "silver", "barTexture": "Flat", "corners": 0, "cornerShape": "ROUND", "borderStyle": "pixel",
                                   "icons": "flat", "effects": "off", "flame.look": "none"}},
    {"key": "deep-tide", "name": "Deep Tide", "kind": "Cool", "body": "Sea green with round corners, glassy bars and mist along the edges.",
     "theme": "grove", "set": {"preset": "custom", "custom": rgb("2EC4B6"), "barTexture": "Glass", "corners": 11, "flame.look": "mist"}},
    {"key": "felfire", "name": "Felfire", "kind": "Loud", "body": "Acid green flames, cut corners and striped bars.",
     "theme": "vortex", "set": {"preset": "custom", "custom": rgb("8FE03A"), "barTexture": "Ember", "corners": 4, "cornerShape": "CUT",
                                "borderStyle": "glow", "effects": "full", "flame.look": "flame", "flame.color": "fel"}},
    {"key": "rosewood", "name": "Rosewood", "kind": "Warm", "body": "Dusky rose with soft bars and round corners. Only a line of light on the edges.",
     "theme": "crimson", "set": {"preset": "custom", "custom": rgb("E88FA8"), "barTexture": "Soft", "borderStyle": "vortex", "corners": 11,
                                 "cornerShape": "ROUND", "flame.look": "line"}},
    {"key": "class-act", "name": "Class Act", "kind": "Yours", "body": "Your class colour everywhere, flames included. It changes with the character you play.",
     "theme": "vortex", "set": {"preset": "class", "barTexture": "Satin", "corners": 4, "flame.look": "flame", "flame.color": "class"}},
    {"key": "clear-view", "name": "Clear View", "kind": "Easy to read", "body": "High contrast: black ground, white lines and outlined numbers. Nothing moves.",
     "theme": "clean", "set": {"preset": "azure", "contrast": True, "barTexture": "Flat", "corners": 2, "cornerShape": "ROUND", "borderStyle": "solid",
                               "outline": "OUTLINE", "effects": "off", "flame.look": "none", "icons": "flat"}},
    {"key": "storm-glass", "name": "Storm Glass", "kind": "Loud", "body": "Electric blue, blade corners and lightning that crackles around the bars.",
     "theme": "vivid", "set": {"preset": "custom", "custom": rgb("6C8CFF"), "barTexture": "Sheen", "corners": 7, "cornerShape": "BLADE",
                               "borderStyle": "glow", "effects": "full", "flame.look": "arcs"}},
    {"key": "hearthside", "name": "Hearthside", "kind": "Quiet", "body": "Lantern orange, matte bars and embers around your own frame and the map only.",
     "theme": "phoenix", "set": {"preset": "custom", "custom": rgb("FFA85C"), "barTexture": "Matte", "corners": 7, "cornerShape": "ROUND",
                                 "flame": FEW, "flame.look": "embers"}},
]


def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, dict):
        return "{ %s }" % ", ".join("[%s] = %s" % (json.dumps(k), lua(x)) for k, x in v.items())
    return json.dumps(v)


# The game's own C_EncodingUtil is not here: this writes the CBOR as it does (texts as byte strings, 64-bit fractions), in hex.
CBOR = """
local out
local function head(kind, n)
    local size = n < 24 and 0 or n < 256 and 1 or n < 65536 and 2 or 4
    out[#out + 1] = ("%02x"):format(kind * 32 + (size == 0 and n or size == 1 and 24 or size == 2 and 25 or 26))
    if size > 0 then out[#out + 1] = ("%0" .. size * 2 .. "x"):format(n) end
end
local function fraction(v)
    local m, e = math.frexp(math.abs(v))
    m = (m * 2 - 1) * 2 ^ 52
    local high = math.floor(m / 2 ^ 32)
    out[#out + 1] = ("fb%08x%08x"):format((v < 0 and 2 ^ 31 or 0) + (e + 1022) * 2 ^ 20 + high, m - high * 2 ^ 32)
end
local function put(v)
    local t = type(v)
    if t == "string" then head(2, #v); out[#out + 1] = (v:gsub(".", function(c) return ("%02x"):format(c:byte()) end))
    elseif t == "boolean" then out[#out + 1] = v and "f5" or "f4"
    elseif t == "number" and v == math.floor(v) then if v < 0 then head(1, -1 - v) else head(0, v) end
    elseif t == "number" then fraction(v)
    else
        local n = 0
        for _ in pairs(v) do n = n + 1 end
        if n == #v then head(4, n); for _, x in ipairs(v) do put(x) end
        else
            head(5, n)
            local keys = {}
            for k in pairs(v) do keys[#keys + 1] = k end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            for _, k in ipairs(keys) do put(k); put(v[k]) end
        end
    end
end
local last
env.C_EncodingUtil.SerializeCBOR = function(t) out, last = {}, t; put(t); return table.concat(out) end
env.C_EncodingUtil.DeserializeCBOR = function() return last end
"""


def script(look):
    """Puts the look on; says LOOK <string> <settings that differ from the default look>, after reading the string again."""
    sets = []
    for k, v in look["set"].items():
        sets += [("%s.%s" % (k, part), x) for part, x in v.items()] if k == "flame" else [(k, v)]
    lines = [CBOR, "local C, G, U = ns.Config, ns.modules.General, ns.Util", "C:ApplyPreset(%s)" % lua(look["theme"]),
             # (a choice the row does not know would be dropped by whoever pastes it)
             "local rows = {}; for _, p in ipairs(C:LookPaths()) do if p[1] == G then rows[p[2]] = p[4] or true end end"]
    for path, v in sets:
        lines.append("do local path, v = 'theme.%s', %s; assert(U.GetPath(G.db, path) ~= nil and rows[path:match('^theme%%.%%a+')], 'no such setting: ' .. path);"
                     " local r = rows[path]; if type(r) == 'table' and r.values and r.type == 'select' then local ok; for _, c in ipairs(r.values) do"
                     " ok = ok or c.value == v end; assert(ok, path .. ' cannot be ' .. tostring(v)) end; ns.DB:Set(G, path, v) end" % (path, lua(v)))
    lines += ["rawset(env, 'time', function() return 1798675200 end)", # (the same look gives the same string)
              "ns.version = %s" % lua(re.search(r"(?m)^## Version: (\S+)", (ROOT / "Vortex_UI.toc").read_text(encoding="utf-8")).group(1)),
              "local text = ns.Profiles:Export(nil, { look = C:GetLook(), title = %s, author = 'VortexQ8' })" % lua(look["name"]),
              "local payload = assert(ns.Profiles:Decode(text)); assert(payload.look and payload.title == %s)" % lua(look["name"]),
              "local _, differ = C:LookValues(payload); assert(differ == 0, 'the string is another look: ' .. differ)",
              "print('LOOK ' .. text)"]
    return " ".join(lines)


def run(cmd, env=None):
    return subprocess.run(cmd, cwd=ROOT, env=dict(os.environ, **(env or {})), capture_output=True, text=True)


def make(look, tmp, picture):
    out = tmp / look["key"]
    out.mkdir()
    env = {"VUI_SHOT_OUT": str(out), "VUI_SHOT_METRICS": str(tmp / "metrics.lua"), "VUI_SHOT_LUA": script(look)}
    if picture:
        env.update(VUI_SHOT_HUD="1", VUI_SHOT_GAME="2560x1440@0.65", VUI_SHOT_SCENES="dungeon", VUI_SHOT_LAYOUT="dps")
    else:
        env.update(VUI_SHOT_PAGES="home")
    r = run(["lua5.1", "tools/smoke/harness.lua", ".", "retail"], env)
    text = [line[5:] for line in r.stdout.splitlines() if line.startswith("LOOK ")]
    if not text or r.returncode:
        raise SystemExit("looks: %s was not made\n%s" % (look["key"], (r.stdout + r.stderr)[-1500:]))
    if picture:
        sys.path.insert(0, str(ROOT / "tools" / "smoke"))
        import game_art
        from PIL import Image
        name = str(out / "hud_dungeon")
        d = run([sys.executable, "tools/smoke/shot_render.py", name + ".json", name + ".png"], dict(game_art.drawing_env("retail"), VUI_SHOT_SCENE="dungeon"))
        if d.returncode:
            raise SystemExit("looks: no picture of %s\n%s" % (look["key"], (d.stdout + d.stderr)[-1500:]))
        picture.parent.mkdir(parents=True, exist_ok=True)
        whole = Image.open(name + ".png").convert("RGB")
        whole.resize((1600, 900), Image.LANCZOS).save(picture, quality=84, method=6)
        w, h = whole.size # (the card shows your own frame, the bars and what you fight, as large as they are)
        near = whole.crop((int(w * 0.265), int(h * 0.68), int(w * 0.735), h))
        near.resize((960, round(960 * near.height / near.width)), Image.LANCZOS).save(picture.with_name(look["key"] + "-near.webp"), quality=86, method=6)
    # (the game packs with plain deflate and writes base64)
    pack = zlib.compressobj(9, zlib.DEFLATED, -15)
    return "!VUI2!" + base64.b64encode(pack.compress(bytes.fromhex(text[0][6:])) + pack.flush()).decode()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("website", nargs="?")
    p.add_argument("--only")
    p.add_argument("--check", action="store_true")
    a = p.parse_args()
    site = pathlib.Path(a.website) if a.website else None
    if not (site or a.check):
        p.error("where is the website?")
    page = site and site / "components" / "vortex-ui" / "looks.json"
    old = {e["key"]: e for e in json.loads(page.read_text(encoding="utf-8"))["looks"]} if page and page.exists() else {}
    looks = []
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        run([sys.executable, "tools/smoke/shot_metrics.py", str(tmp / "metrics.lua")])
        for look in LOOKS:
            if a.only and a.only != look["key"]:
                looks += [old[look["key"]]] if look["key"] in old else []
                continue
            text = make(look, tmp, None if a.check else site / "public" / "vortex-ui" / "looks" / (look["key"] + ".webp"))
            looks.append({"key": look["key"], "name": look["name"], "kind": look["kind"], "body": look["body"], "code": text})
            print("%-12s %d characters" % (look["key"], len(text)), flush=True)
    if not a.check:
        page.write_text(json.dumps({"generatedFrom": "tools/looks.py in the addon's repository", "looks": looks}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("looks: %d, 0 errors" % len(looks))


if __name__ == "__main__":
    main()
