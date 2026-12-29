#!/usr/bin/env python3
"""Nothing a module puts on the screen is forgotten in Layout mode.

A module file that hangs a frame of its own straight on the screen (CreateFrame with UIParent as the parent) either gives it to
Layout mode in the same file (Movers:Register, ns.EditMode:Register, or the module's own helper for it), or stands in NO_BOX
below with the reason it has no box: a window that is dragged by its title, something that follows the pointer or fills the
screen, a frame that only holds keys. A new file that does neither fails here, and so does a line of NO_BOX that is no longer
true, so the list stays an honest inventory. The settings window (Vortex_UI_Options) is one window and is left out.

  python3 tools/check_layout.py     exit code 1 on any find
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ON_SCREEN = re.compile(r'CreateFrame\(\s*"[A-Za-z]+"\s*,\s*[^,()]+,\s*UIParent\b')
GIVEN = re.compile(r"[Mm]overs:Register\(|EditMode:Register\(|\bM:Register\(|:Movable\(")
NO_BOX = {
    "Vortex_UI_Market/History.lua": "a chart under a tooltip, beside the auction house",
    "Modules/Movers/Tools.lua": "Layout mode's own lines and the dark behind the boxes",
    "Modules/Bugs/Viewer.lua": "a window, dragged by its title bar",
    "Modules/Movers/GameParts.lua": "Layout mode's own: the dimmed boxes for what the game places",
    "Modules/Movers/Popup.lua": "Layout mode's own: the quick settings of a box",
    "Modules/Movers/Toolbar.lua": "Layout mode's own: its bar",
    "Modules/Quality/Cursor.lua": "follows the pointer",
    "Vortex_UI_AFK/AFK.lua": "fills the screen",
    "Vortex_UI_ActionBars/Ring.lua": "opens at the pointer",
    "Vortex_UI_Automation/PartyMode.lua": "fills the screen: lights along its edges",
    "Vortex_UI_Automation/Training.lua": "a window, dragged by its title bar",
    "Vortex_UI_Bags/Characters.lua": "a window, dragged where the player wants it",
    "Vortex_UI_GroupFinder/Helpers.lua": "fills the screen and shows nothing: it holds the sign-up keys",
    "Vortex_UI_GroupFinder/Panel.lua": "hangs on the game's group finder window",
    "Vortex_UI_GroupFrames/Samples.lua": "the test group, which stands where the real group's box is",
    "Vortex_UI_MythicPlus/Keystones.lua": "a window beside the game's Mythic+ window",
    "Vortex_UI_NamePlates/Update.lua": "the test nameplates, a sample in the middle of the screen",
    "Vortex_UI_Skins/CollectionsWindow.lua": "a button laid over a row of the game's toy list",
    "Vortex_UI_Skins/DialogKeys.lua": "shows nothing: it holds the number keys of a dialog",
}


def strip_comments(source):
    source = re.sub(r"--\[(=*)\[.*?\]\1\]", "", source, flags=re.S)
    return re.sub(r"--[^\n]*", "", source)


def main():
    folders = ["Modules"] + sorted(p.name for p in ROOT.glob("Vortex_UI_*") if p.is_dir() and p.name != "Vortex_UI_Options")
    found, seen, frames = 0, set(), 0
    for path in (p for d in folders for p in sorted((ROOT / d).rglob("*.lua"))):
        rel = path.relative_to(ROOT).as_posix()
        code = strip_comments(path.read_text(encoding="utf-8"))
        made = len(ON_SCREEN.findall(code))
        if not made:
            continue
        frames += made
        given = GIVEN.search(code) is not None
        if rel in NO_BOX:
            seen.add(rel)
            if given:
                found += 1
                print("%s: gives a frame to Layout mode now; take it out of NO_BOX (tools/check_layout.py)" % rel)
        elif not given:
            found += 1
            print("%s: puts a frame on the screen that Layout mode does not know. Register it, or say in NO_BOX "
                  "(tools/check_layout.py) why it has no box" % rel)
    for rel in sorted(set(NO_BOX) - seen):
        found += 1
        print("%s: stands in NO_BOX and puts no frame on the screen any more; take the line out" % rel)
    print("check_layout: %d frames on the screen, %d files without a box by their reason, %d problems"
          % (frames, len(NO_BOX), found))
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
