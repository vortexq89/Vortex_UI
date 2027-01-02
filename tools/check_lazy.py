#!/usr/bin/env python3
"""Checks the lazy units (Core/Lazy.lua): the files a TOC lists between "# lazy" and "# lazy end".

  python3 tools/check_lazy.py

Every unit is written the way tools/package.py puts it into the packages and read back by the game's own Lua: the text that reaches
Lazy:Text has to be the file's code byte for byte, with the unit's name and the file's own arguments, and it has to compile.
A page of settings has to be named after the one module whose settings it registers, because ns.options[key] looks for
"Vortex_UI_Options/Options/<key>.lua", and a sample's kind has to be named with its file in FILES of Previews/Previews.lua.
Reads the work tree, not the last commit.
"""
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import package  # noqa: E402

READ_BACK = r"""
local list, bad = arg[1], 0
local function fail(unit, why) bad = bad + 1; io.stderr:write(unit .. ": " .. why .. "\n") end
for line in io.lines(list) do
    local unit, packed, source = line:match("^(.-)\t(.-)\t(.-)$")
    local f = assert(io.open(source, "rb")); local code = f:read("*a"):gsub("\r\n", "\n"); f:close()
    local got
    local ns = { Lazy = { Text = function(_, ...) got = { n = select("#", ...), ... } end } }
    local chunk, problem = loadfile(packed)
    if not chunk then fail(unit, problem) else
        chunk("Addon", ns)
        if not got then fail(unit, "hands nothing to Lazy:Text")
        elseif got[1] ~= unit then fail(unit, "is handed over as " .. tostring(got[1]))
        elseif got[2] ~= code then fail(unit, "the text is not the file's code")
        elseif got.n ~= 4 or got[3] ~= "Addon" or got[4] ~= ns then fail(unit, "the file's own arguments are not passed on")
        else
            local ok, why = loadstring(got[2], "@Interface/AddOns/" .. unit)
            if not ok then fail(unit, why) end
        end
    end
end
os.exit(bad == 0 and 0 or 1)
"""

TABLES = {"Config": "Config", "Opt": "Opt", "ns.Opt": "Opt", "ns.Config": "Config"}
NAME = r"(?:ns\.Config|ns\.Opt|Config|Opt)[.:]\w+"


def unasked(units):
    """What a lazy file leaves on Config or ns.Opt and another file uses has to be named in a Lazy:Behind or Lazy:Method:
    whoever asks for it first would find nil (the shared look of 2.17.6, which needed Config.MirrorCollect)."""
    def split(name):
        table, key = re.split(r"[.:](?=\w+$)", name)
        return TABLES[table], key

    sources = {p.relative_to(ROOT).as_posix(): p.read_text(encoding="utf-8") for p in ROOT.glob("Vortex_UI_Options/**/*.lua")}
    made, plain = {}, set()
    for name, text in sources.items():
        found = {split(n) for line in re.findall(rf"^({NAME}(?:, {NAME})*) = ", text, re.M) for n in line.split(", ")}
        found |= {split(n) for n in re.findall(rf"^function ({NAME})", text, re.M)}
        if name in units:
            for key in found:
                made[key] = name
        else:
            plain |= found
    known = set()
    for call in re.findall(r"Lazy:(?:Behind|Method)\(([^)]*)\)", sources["Vortex_UI_Options/Config/OnDemand.lua"]):
        table = TABLES.get(call.split(",")[0].strip())
        known |= {(table, key) for key in re.findall(r'"(\w+)"', call)}
    out = []
    for (table, key), home in sorted(made.items()):
        if (table, key) in known or (table, key) in plain:
            continue
        users = [n for n, text in sources.items()
                 if n != home and units.get(n) != units[home] and re.search(rf"\b{table}[.:]{key}\b", text)]
        if users:
            out.append(f"{home}: {table}.{key} is used in {users[0]}, and nothing in OnDemand.lua compiles the file for it")
    return out


def main():
    files = {p.relative_to(ROOT).as_posix(): p.read_bytes() for p in [*ROOT.glob("*.toc"), *ROOT.glob("*/*.toc")]}
    beside = {name.split("/")[0] for name in files if "/" in name}
    units = package.lazy_units(files, beside)
    problems = []
    for name in sorted(units):
        if not (ROOT / name).is_file():
            problems.append(f"{name}: listed as lazy, but there is no such file")
    for name in sorted(n for n in units if "/Options/" in n and (ROOT / n).is_file()):
        keys = re.findall(r'^ns:RegisterOptions\("(\w+)"', (ROOT / name).read_text(encoding="utf-8"), re.M)
        if keys != [pathlib.PurePosixPath(name).stem]:
            problems.append(f"{name}: registers {', '.join(keys) or 'nothing'}; ns.options looks for the page by its file's name")
    registry = (ROOT / "Vortex_UI_Options/Previews/Previews.lua").read_text(encoding="utf-8")
    named = dict(re.findall(r'(\w+) = "(\w+)"', registry.split("local FILES = {")[1].split("\n}")[0]))
    found = {}
    for name in sorted(n for n in units if "/Previews/" in n and (ROOT / n).is_file()):
        for kind in re.findall(r'^P:Register\("(\w+)"', (ROOT / name).read_text(encoding="utf-8"), re.M):
            found[kind] = pathlib.PurePosixPath(name).stem
    for kind in sorted(set(named) | set(found)):
        if named.get(kind) != found.get(kind):
            problems.append(f"sample {kind}: FILES says {named.get(kind)}, and it is registered in {found.get(kind)}")
    problems += unasked(units)
    with tempfile.TemporaryDirectory() as tmp:
        tmp, rows = pathlib.Path(tmp), []
        for i, (name, unit) in enumerate(sorted(units.items())):
            if (ROOT / name).is_file():
                packed = tmp / f"{i}.lua"
                packed.write_bytes(package.as_text(unit, (ROOT / name).read_bytes()))
                rows.append(f"{unit}\t{packed}\t{ROOT / name}")
        (tmp / "list.txt").write_text("\n".join(rows) + "\n", encoding="utf-8")
        (tmp / "read.lua").write_text(READ_BACK, encoding="utf-8")
        r = subprocess.run(["lua5.1", str(tmp / "read.lua"), str(tmp / "list.txt")], capture_output=True, text=True)
        problems += [line for line in (r.stdout + r.stderr).splitlines() if line.strip()]
        if r.returncode != 0 and not problems:
            problems.append("the units could not be read back")
    for p in problems:
        print(p)
    print(f"check_lazy: {len(units)} units, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
