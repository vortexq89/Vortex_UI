#!/usr/bin/env python3
"""Writes the website's list of modules and settings (components/vortex-ui/features.json) from the addon's own pages.

    python3 tools/site_features.py <website checkout>

The test harness loads the addon as Retail does, and the pages say the rest in English."""
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
CUT = "-- Core alone (no plugin folders)"
WRITER = r'''
ns.Launcher:Load()
local L, out = ns.L, assert(io.open(os.getenv("VUI_FEATURES_OUT"), "w"))
local SKIP = { header = true, tab = true, group = true, description = true }
local function write(...)
    local words = { ... }
    for i, w in ipairs(words) do words[i] = tostring(w):gsub("[\t\n]", " ") end
    out:write(table.concat(words, "\t"), "\n")
end
for _, g in ipairs(ns.Config.GROUPS) do for _, key in ipairs(g.entries) do
    local m, schema = ns.modules[key], ns.options[key]
    if m and schema then
        write("module", g.key, L[g.label], key, L[m.label], L[m.desc or (m.label .. "_DESC")] or "")
        for _, it in ipairs(schema) do
            if it.label and not SKIP[it.type] then write("setting", L[it.label], type(it.desc) == "string" and L[it.desc] or "") end
        end
    end
end end
out:close()
os.exit(0)
'''


def plain(text):
    text = re.sub(r"\|T[^|]*\|t|\|A[^|]*\|a|\|c(?:n[^:]*:|[0-9a-fA-F]{8})|\|r", "", text).replace("|n", " ")
    return re.sub(r"\s+", " ", text).strip()


def main():
    page = pathlib.Path(sys.argv[1]) / "components" / "vortex-ui" / "features.json"
    harness = (ROOT / "tools/smoke/harness.lua").read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as tmp:
        script, rows = pathlib.Path(tmp) / "harness.lua", pathlib.Path(tmp) / "rows.tsv"
        script.write_text(harness[:harness.index(CUT)] + WRITER, encoding="utf-8")
        r = subprocess.run(["lua5.1", str(script), ".", "retail"], cwd=ROOT, capture_output=True, text=True,
                           env=dict(os.environ, VUI_FEATURES_OUT=str(rows)))
        if r.returncode or not rows.exists():
            raise SystemExit(f"the pages could not be read: {(r.stdout + r.stderr)[-600:]}")
        lines = [line.split("\t") for line in rows.read_text(encoding="utf-8").splitlines()]
    parts, module = {}, None
    for kind, *v in lines:
        if kind == "module":
            group, group_label, name, label, desc = map(plain, v)
            module = {"name": name, "label": label, "desc": desc, "settings": []}
            parts.setdefault(group, {"key": group, "label": group_label, "modules": []})["modules"].append(module)
        else:
            label, desc = map(plain, v)
            if label and all(s["label"] != label for s in module["settings"]):
                module["settings"].append({"label": label, "desc": desc})
    text = {"generatedFrom": "the addon's settings pages (Vortex_UI_Options/Options)", "parts": list(parts.values())}
    page.write_text(json.dumps(text, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    modules = [m for p in parts.values() for m in p["modules"]]
    print(f"{len(modules)} modules, {sum(len(m['settings']) for m in modules)} settings in {page}")


if __name__ == "__main__":
    main()
