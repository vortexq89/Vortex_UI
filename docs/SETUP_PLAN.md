# The setup

Built for 2.2.0 (28 December 2026) after the owner's wishes of 27 and 28 December: like an installer, over the whole screen, in Vortex's own
art; the player chooses every part of the interface and the major features himself; it never closes before it is finished; a complete
default layout or his own; every element at a planned place at every scale.

| File (`Vortex_UI_Options/Config/`) | What it does |
|---|---|
| `SetupChoices.lua` | the choices, without a window: `Config.Setup` (`UseEverything`, `UsePart`, `UseLayout`, `UseSize`, `UseSet`, `UseRole`, `UsePlay`, `UseHelper`, `UseTheme`, `Cancel`, `Finish`) |
| `SetupParts.lua` | the parts (`Config.SETUP_PARTS`), the features (`SETUP_FEATURES`), and samples for parts without one on their page |
| `SetupScreen.lua` | the miniature of the whole screen: from the modules' defaults (`S.Plan`), the game's preset (`S.Game`) or the frames as they stand (`S.Now`) |
| `Setup.lua` | the window: a canvas of 1600 x 900 scaled to the screen, the turning vortex, rail, pages, `Config:ShowSetup(page)` |

The art (`Media/Window/SetupArms.png`, `SetupDust.png`) is drawn by `tools/media/gen_setup_art.py`: light on black, tinted by the theme.

## The pages

1. **Start**: everything from Vortex (straight to the last page), choose every part, or your own style.
2. **Theme**, 3. **What you play** (role, content, helpers).
4. **One page for each part**: who draws it (Vortex, the game's in Vortex's look, left to the game), the real sample, large, and the rows of the
   module's own page that decide most.
5. **Features**: whole modules, each with a switch.
6. **Layout and size**: Vortex's places or the player's, the size, the layout set, the miniature, and whether everything fits.
7. **Finish**: every answer in one line that leads back, the game layout made for Vortex, Arrange my UI.

Rules: a choice never closes the setup (smoke test "setup stays open" presses every one); a fight hides it and it comes back; a reload in the
middle goes on at the same page; leaving early is a question. Every choice is live. What was there before (`ui.setup`) is kept until Finish, so
Cancel puts it back. A first install starts with Vortex's layout on; later nothing changes until something is picked.

**A new feature**: a module that draws something gets a line in `SETUP_PARTS`, a whole feature one in `SETUP_FEATURES`, a helper for a role or for
what somebody plays one in `I.HELPERS`; what has a place on the screen must stand clear of everything else (smoke test "setup helpers' places").

## Sizes

A layout needs room in UI units: 768 / scale tall. Measured on 28 December for all four sets on 16:9, 16:10, 21:9 and 32:9 at 40 to 115 %,
with raids of 20 and 40:

| Room | Result |
|---|---|
| 1365 x 768 and more, compact fit below 1080 tall | no overlap, nothing off the screen, boss warnings and timeline included |
| less (16:10 at 100 %, everything above 100 %) | 4 to 49 overlaps |

* `General.ScaleFor("auto")`: pixel perfect, but not under 64 %. 1080p 71 %, 1440p and 4K 64 %, 16:10 at 1200 lines 64 %.
* `General.ScaleFor("small")`: pixel perfect, but not under 53 %. 1080p 71 %, 1440p and 4K 53 %.
* Neither goes over `General.LargestScale()`, the largest that leaves 1365 x 768. A larger one of the player's own is allowed; the setup says that
  parts will cover each other and up to which size everything fits.
* `fitAuto`: the compact fit under 1080 units tall and the layout set for the width come and go by themselves.

Tests: "layout sets", "default layout", "setup picture", "setup sizes", "setup helpers' places", "setup", "setup stays open", and the journey of a
new player. Pictures: `python3 tools/pages.py retail --pages setup --out DIR [--screen 3440x1440]`.
