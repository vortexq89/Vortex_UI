#!/usr/bin/env python3
"""Keep Vortex's Sim export in step with the SimulationCraft addon, whose text it writes.

The SimulationCraft addon (simulationcraft/simc-addon; Theck, navv_, seriallos) is public domain: its LICENSE is the
Unlicense. A reference copy of the files that build its export lives in tools/sync/simc-addon/ (never packed into
Vortex UI), and two things are made from it:

  1. Vortex_UI_Sim/ExportData.lua: what that export names by number or by a fixed word (roles and names of the
     specs, regions, the currencies, items and achievements of the "Additional Character Info" block, the Zandalari
     loa buffs, which slot an equip location is listed under), and the version of the addon it was read from.
  2. the proof: tools/sync/simc_parity.lua loads the reference copy and Vortex's own exporter into the same made-up
     game and compares the two texts line by line (python3 tools/test.py --only simc).

    python3 tools/sync/simc_export.py                 # write ExportData.lua again from the reference copy
    python3 tools/sync/simc_export.py --check         # is ExportData.lua what the reference copy gives? (the test)
    python3 tools/sync/simc_export.py --from DIR      # a newer addon: take its files as the reference copy, then write
                                                      # (DIR is its folder, e.g. <WoW>/_retail_/Interface/AddOns/Simulationcraft)

After --from, run the parity test: a line it reports is a line Vortex_UI_Sim/Export.lua has to learn.
"""
import argparse
import pathlib
import re
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
REF = ROOT / "tools" / "sync" / "simc-addon"
OUT = ROOT / "Vortex_UI_Sim" / "ExportData.lua"
FILES = ("core.lua", "extras.lua", "bonusrolls.lua", "LICENSE", "Simulationcraft.toc")
# the client's own names of the loa buffs, for the check of every spell number in the code (tools/check_ids.py)
LOA_NAMES = {"akunda": "Embrace of Akunda", "bwonsamdi": "Embrace of Bwonsamdi", "paku": "Embrace of Pa'ku",
             "gonk": "Embrace of Gonk", "kimbul": "Embrace of Kimbul", "kragwa": "Embrace of Krag'wa"}


def table(text, name):
    m = re.search(r"^Simulationcraft\.%s\s*=\s*\{(.*?)^\}" % re.escape(name), text, re.M | re.S)
    if not m:
        sys.exit("the SimulationCraft addon has no table %s any more: read its extras.lua" % name)
    return re.sub(r"--[^\n]*", "", m.group(1))


def keyed_words(text, name):
    return {int(k): v.replace("\\'", "'") for k, v in re.findall(r"\[(\d+)\]\s*=\s*'((?:[^'\\]|\\.)*)'", table(text, name))}


def keys(text, name):
    return sorted(int(k) for k in re.findall(r"\[(\d+)\]\s*=", table(text, name)))


def numbers(text, name):
    return [int(n) for n in re.findall(r"\b(\d+)\b", table(text, name))]


def named_numbers(text, name):
    return dict((k, int(v)) for k, v in re.findall(r"\b([A-Z0-9_]+)\s*=\s*(\d+)", table(text, name)))


def lua_map(d, quote=True, per_line=6, indent="        "):
    items = ["[%d] = %s" % (k, '"%s"' % v if quote else v) for k, v in sorted(d.items())]
    lines = [", ".join(items[i:i + per_line]) + "," for i in range(0, len(items), per_line)]
    return ("\n" + indent).join(lines)


def lua_list(values, per_line=14, indent="        "):
    items = [str(v) for v in values]
    lines = [", ".join(items[i:i + per_line]) + "," for i in range(0, len(items), per_line)]
    return ("\n" + indent).join(lines)


def build():
    extras = (REF / "extras.lua").read_text(encoding="utf-8")
    core = (REF / "core.lua").read_text(encoding="utf-8")
    toc = (REF / "Simulationcraft.toc").read_text(encoding="utf-8")
    version = re.search(r"^## Version:\s*(\S+)", toc, re.M).group(1)
    requires = re.search(r"# Requires SimulationCraft (\S+) or newer", core).group(1)
    loadout = re.search(r"^local SUPPORTED_LOADOUT_SERIALIZATION_VERSION = (\d+)", core, re.M).group(1)
    slots = named_numbers(extras, "invTypeToSlotNum")
    slot_lines = ", ".join("%s = %d" % kv for kv in sorted(slots.items(), key=lambda kv: (kv[1], kv[0])))
    slot_lines = "\n        ".join(part.rstrip() for part in re.findall(r".{1,118}(?:, |$)", slot_lines) if part.strip())
    loas = sorted(keyed_words(extras, "zandalariLoaBuffs").items())
    unknown = [word for _, word in loas if word not in LOA_NAMES]
    if unknown:
        sys.exit("a loa this tool has no spell name for: %s (add it to LOA_NAMES)" % ", ".join(unknown))
    loa_lines = "\n        ".join(
        "%s, -- spellIDs(retail): %s" % (", ".join('[%d] = "%s"' % kv for kv in loas[i:i + 2]),
                                 ", ".join(LOA_NAMES[word] for _, word in loas[i:i + 2]))
        for i in range(0, len(loas), 2))
    return '''local _, ns = ...

--[[ What the SimulationCraft addon's export names by number or by a fixed word.

    Made by tools/sync/simc_export.py from the SimulationCraft addon %(version)s (simulationcraft/simc-addon by Theck,
    navv_ and seriallos, public domain under the Unlicense): do not edit, run the tool. Vortex writes the same text as
    that addon (Export.lua), so sites and programs that read it get what they expect; these lists are the part of it
    that changes with every season. ]]
ns.SimExportData = {
    version = "%(version)s",
    requires = "%(requires)s", -- the oldest SimulationCraft that reads this text, as the addon states it
    loadoutVersion = %(loadout)s, -- the version of the game's talent text this export is written for
    -- role by spec: healers are simmed as damage dealers
    roles = {
        %(roles)s
    },
    specs = {
        %(specs)s
    },
    regions = { %(regions)s },
    -- the buff of each Zandalari loa
    loas = {
        %(loas)s
    },
    -- equip location -> the slot it is listed under (rings under the first ring, weapons under the main hand)
    slots = {
        %(slots)s,
    },
    upgradeCurrencies = {
        %(upgrade_currencies)s
    },
    upgradeItems = {
        %(upgrade_items)s
    },
    catalystCurrencies = { %(catalyst)s },
    bonusRollCurrencies = { %(bonus)s },
    upgradeAchievements = {
        %(achievements)s
    },
}
''' % {
        "version": version, "requires": requires, "loadout": loadout,
        "roles": lua_map(keyed_words(extras, "RoleTable"), per_line=6),
        "specs": lua_map(keyed_words(extras, "SpecNames"), per_line=5),
        "regions": lua_map(keyed_words(extras, "RegionString"), per_line=8).rstrip(","),
        "loas": loa_lines,
        "slots": slot_lines.rstrip(","),
        "upgrade_currencies": lua_list(keys(extras, "upgradeCurrencies")),
        "upgrade_items": lua_list(keys(extras, "upgradeItems"), per_line=12),
        "catalyst": lua_list(keys(extras, "catalystCurrencies")).rstrip(","),
        "bonus": lua_list(keys(extras, "bonusRollCurrencies")).rstrip(","),
        "achievements": lua_list(numbers(extras, "upgradeAchievements"), per_line=14),
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="only say whether ExportData.lua is up to date")
    ap.add_argument("--from", dest="source", help="the folder of a newer SimulationCraft addon to take as the reference copy")
    a = ap.parse_args()
    if a.source:
        src = pathlib.Path(a.source)
        missing = [f for f in FILES if not (src / f).exists()]
        if missing:
            sys.exit("%s has no %s: is it the SimulationCraft addon's folder?" % (src, ", ".join(missing)))
        if "unencumbered software released into the public domain" not in (src / "LICENSE").read_text(encoding="utf-8"):
            sys.exit("its LICENSE is no longer the Unlicense: read it before anything of it is taken")
        REF.mkdir(parents=True, exist_ok=True)
        for f in FILES:
            (REF / f).write_bytes((src / f).read_bytes().replace(b"\r\n", b"\n"))
    text = build()
    if a.check:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            print("simc_export: Vortex_UI_Sim/ExportData.lua is not what the reference copy gives: run tools/sync/simc_export.py")
            return 1
        print("simc_export: ExportData.lua matches the SimulationCraft addon %s" % re.search(r'version = "([^"]+)"', text).group(1))
        return 0
    OUT.write_text(text, encoding="utf-8")
    print("wrote %s from the SimulationCraft addon %s" % (OUT.relative_to(ROOT), re.search(r'version = "([^"]+)"', text).group(1)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
