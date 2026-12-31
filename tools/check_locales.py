#!/usr/bin/env python3
"""Locale coverage: every key the code uses must exist in Locales/enUS.lua, and every enUS key must be used.
Every translation (Locales/<locale>.lua) must define exactly the enUS keys, with the same format specifiers,
line breaks and colour codes, none of them still in English, and be listed in Locales/Locales.xml. The English texts are written for players: no words that
only an addon author knows (JARGON).

Keys are found as L.KEY / L["KEY"] and as UPPER_SNAKE string literals in option schemas and module
definitions (label/desc/text/button/title fields, value labels). Exit code 1 on any problem."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = [p for d in ("Core", "UI", "Modules", "Vortex_UI_Options") + tuple(x.name for x in ROOT.glob("Vortex_UI_*") if x.is_dir() and x.name != "Vortex_UI_Data") for p in (ROOT / d).rglob("*.lua")]
KEY = r"[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*"
USE_PATTERNS = [
    re.compile(r"\bL\.(" + KEY + r")\b"),
    re.compile(r"\bL\[\"(" + KEY + r")\"\]"),
    re.compile(r"\b(?:label|desc|text|button|title|err|status|heading|zero|defaultLabel)\s*=\s*\"(" + KEY + r")\""),
    re.compile(r"\breturn\s+(?:nil|false),\s*\"(" + KEY + r")\""),
    re.compile(r"\"(CAT_[A-Z]+)\""),
    re.compile(r"\"(SHARE_ERR_[A-Z]+)\""),                       # reasons ns.Share hands on
    re.compile(r"\blabel\s*=[^,\n]*\([^)\n]*\) and \"(" + KEY + r")\" or \"" + KEY + r"\""),
    re.compile(r"\blabel\s*=[^,\n]*\([^)\n]*\) and \"" + KEY + r"\" or \"(" + KEY + r")\""),
    re.compile(r"\blabel\s+or\s+\"(" + KEY + r")\""),
    re.compile(r"\bOpt\.\w+\([^,()]+,\s*\"(" + KEY + r")\""),  # ns.Opt row builders: Opt.Text(path, "KEY")
    re.compile(r"\bsample\s*=\s*\"(" + KEY + r")\""),          # preview sample captions  # option kit defaults: label = label or "KEY"
]
# Locale keys built dynamically: prefix .. VALUE
DYNAMIC = re.compile(r"(?:L\[|LocaleHas\()\"(" + KEY + r"_)\"\s*\.\.")
# "UF_" .. a unit is one of these: as a prefix it would cover up every forgotten UF_ word
UNITS = {"UF_" + u for u in ("PLAYER", "TARGET", "TARGETTARGET", "FOCUS", "FOCUSTARGET", "PET", "BOSS", "ARENA", "ARENAPET")}

used, dynamic_prefixes, literals = dict.fromkeys(UNITS, "a unit's name"), set(), set()
for path in SRC:
    text = path.read_text(encoding="utf-8")
    literals.update(re.findall(r"\"(UF_[A-Z0-9_]+)\"", text))
    for pat in USE_PATTERNS:
        for m in pat.finditer(text):
            used.setdefault(m.group(1), str(path.relative_to(ROOT)))
    dynamic_prefixes.update(DYNAMIC.findall(text))
    for block in re.findall(r"\blabels\s*=\s*\{([^}]*)\}", text):  # swatch group captions
        for key in re.findall(r"\"(" + KEY + r")\"", block):
            used.setdefault(key, str(path.relative_to(ROOT)))

en = (ROOT / "Locales" / "enUS.lua").read_text(encoding="utf-8")
defined = set(re.findall(r"^\s*(" + KEY + r")\s*=", en, re.M))
dupes = sorted({k for k in re.findall(r"^\s*(" + KEY + r")\s*=", en, re.M)
                if len(re.findall(r"^\s*" + k + r"\s*=", en, re.M)) > 1})

missing = sorted(k for k in used if k not in defined)
dynamic_prefixes.discard("UF_")
unused = sorted(k for k in defined if k not in used and k not in literals and not any(k.startswith(p) for p in dynamic_prefixes))
for k in missing:
    print(f"missing: {k}  (first used in {used[k]})")
for k in unused:
    print(f"unused:  {k}")
for k in dupes:
    print(f"duplicate: {k}")
print(f"{len(used)} keys used, {len(defined)} defined, {len(missing)} missing, {len(unused)} unused, {len(dupes)} duplicate")

# ---------------------------------------------------------------- translations
ENTRY = re.compile(r'^\s*(' + KEY + r')\s*=\s*"((?:[^"\\]|\\.)*)"\s*,?\s*$', re.M)
SPEC = re.compile(r"%(?:\d+\$)?[-+ 0#]*\d*(?:\.\d+)?[sdifgxXc]")
MARKS = ("\\n", "|c", "|r", "|T", "|t")
en_values = dict(ENTRY.findall(en))
JARGON = re.compile(r"\b(secret|secure|taint\w*|parked|CVars?|GUIDs?|APIs?|engine|widgets?|movers?|stub|payload|boolean|nil|regex|atlas|callback|UIParent"
                    r"|SavedVariables|hook\w*|token|interpolat\w*|metatable|OnUpdate|Lua|XML|serializ\w*|registers|registered|C_[A-Z]\w+"
                    r"|[A-Z]{3,}_[A-Z_]{3,})\b")
FOR_AUTHORS = ("DIAG", "BUGS", "ERR", "CVAR", "ABOUT_DEV", "SLASH", "CREDITS")  # the error reader, diagnostics and the like
jargon = [(k, JARGON.search(v).group(0)) for k, v in en_values.items() if JARGON.search(v) and not k.startswith(FOR_AUTHORS)]
for k, word in jargon:
    print(f"not plain English: {k} says '{word}'")
NAMES = ("BUGS_FIELD_CLIENT", "COMBATTEXT", "FCT_SCROLL_ENABLE", "SKINS_PGF", "QUESTS_SLICE_MIDNIGHT",
         "QUESTS_SLICE_TWW")  # the same in every language
xml = (ROOT / "Locales" / "Locales.xml").read_text(encoding="utf-8")
PLUS = re.compile(r"\b(?:[Cc]lick|with) \+")
PAGES = ("QUALITY", "UNITFRAMES", "GROUPFRAMES", "NAMEPLATES", "CASTBARS", "ACTIONBARS", "COMBATTEXT", "ITEMLEVEL", "DATATEXTS", "TRACKER",
         "DAMAGEMETER", "AUTOMATION", "MINIMAP", "CHAT", "BAGS")
problems = 0
for path in sorted((ROOT / "Locales").glob("*.lua")):
    if path.name in ("Locales.lua", "enUS.lua"):
        continue
    text = path.read_text(encoding="utf-8")
    entries = ENTRY.findall(text)
    keys = [k for k, _ in entries]
    have = dict(entries)
    bad = []
    bad += [f"missing {k}" for k in sorted(defined - set(have))]
    bad += [f"unknown {k}" for k in sorted(set(have) - defined)]
    bad += [f"duplicate {k}" for k in sorted({k for k in keys if keys.count(k) > 1})]
    for k, v in have.items():
        ev = en_values.get(k)
        if ev is None:
            continue
        if v == ev and len(re.findall(r"[A-Za-z]{3,}", v)) > 2 and k not in NAMES:
            bad.append(f"{k}: still in English")
        if sorted(SPEC.findall(ev.replace("%%", ""))) != sorted(SPEC.findall(v.replace("%%", ""))):
            bad.append(f"{k}: format specifiers differ from enUS")
        if "|4" in v and not re.search(r"%d[^%]*\|4[^:;|]+:[^;|]+;", v):
            bad.append(f"{k}: |4one:many; needs a number before it")
        bad += [f"{k}: {m!r} count differs from enUS" for m in MARKS if ev.count(m) != v.count(m)]
        # help that points somewhere points there in every language: the + that adds a spell, a page by its own name
        if PLUS.search(ev) and "+" not in v:
            bad.append(f"{k}: enUS says to click +, this does not")
        bad += [f"{k}: names {en_values[p]!r}, which is {have.get(p)!r} here" for p in PAGES
                if re.search(re.escape(en_values[p]) + " [>›]", ev) and have.get(p, "").lower() not in v.lower()]
    if f'file="{path.name}"' not in xml:
        bad.append("not listed in Locales.xml")
    for b in bad:
        print(f"{path.stem}: {b}")
    problems += len(bad)
    print(f"{path.stem}: {len(have)}/{len(defined)} keys")

# Every letter and sign must be in Vortex's own font (or the one that stands in for Cyrillic): what it lacks is an empty box on the
# screen. The East Asian languages are written in the game's fonts.
try:
    from fontTools.ttLib import TTFont
except ImportError:
    print("fontTools is not installed: signs the font lacks are not looked for")
else:
    glyphs = set()
    for name in ("VortexFont-Regular", "PTSansNarrow-Regular"):
        glyphs |= set(TTFont(ROOT / "Media" / "Fonts" / f"{name}.ttf", lazy=True).getBestCmap())
    latin = [p for p in (ROOT / "Locales").glob("*.lua") if p.stem not in ("koKR", "zhCN", "zhTW")]
    for path in latin + SRC:
        for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for s in re.findall(r'"(?:[^"\\]|\\.)*"', re.sub(r"--.*", "", line)):
                lacking = {c for c in s if ord(c) > 126 and ord(c) not in glyphs}
                if lacking:
                    print(f"{path.relative_to(ROOT)}:{n}: the font has no {' '.join(sorted(lacking))}")
                    problems += 1
sys.exit(1 if missing or unused or dupes or problems or jargon else 0)
