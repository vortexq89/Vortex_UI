#!/usr/bin/env python3
"""Puts the newest version of CHANGES.md at the top of the website's changelog (components/vortex-ui/CHANGELOG.md).

    python3 tools/site_changelog.py <website checkout> [version]

The words are the same; the day behind each title goes, and a sentence after the title starts with a capital. A version
that is there already is written again in its place."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]


def section(version):
    text = (ROOT / "CHANGES.md").read_text(encoding="utf-8")
    m = re.search(rf"^## {re.escape(version)}\b[^\n]*\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    if not m:
        raise SystemExit(f"CHANGES.md has no version {version}")
    body = re.sub(r" \(\d{1,2} \w{3}\)", "", m.group(1)).strip().replace("### ", "## ")
    body = re.sub(r"^(## \w+)\n(?!\n)", r"\1\n\n", body, flags=re.M)
    return f"# {version}\n\n" + re.sub(r"^(- \*\*[^*]+\*\*: )(\w)", lambda g: g[1] + g[2].upper(), body, flags=re.M) + "\n\n"


def main():
    version = sys.argv[2] if len(sys.argv) > 2 else re.search(r"^## Version: (\S+)", (ROOT / "Vortex_UI.toc").read_text(), re.M).group(1)
    page = pathlib.Path(sys.argv[1]) / "components" / "vortex-ui" / "CHANGELOG.md"
    text = re.sub(rf"^# {re.escape(version)}\n.*?(?=^# \d)", "", page.read_text(encoding="utf-8"), flags=re.M | re.S)
    at = re.search(r"^# \d", text, re.M).start()
    page.write_text(text[:at] + section(version) + text[at:], encoding="utf-8")
    print(f"{page}: {version}")


if __name__ == "__main__":
    main()
