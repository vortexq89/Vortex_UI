# The setup

Built for 2.2.0 (28 December 2026) after the owner's wish of 27 and 28 December: dedicated, professional, tailored to the player; a complete
default layout or the player's own style; every element at a planned place at every scale, which is found automatically, the lowest
recommended one, or what the player picks.

| File (`Vortex_UI_Options/Config/`) | What it does |
|---|---|
| `SetupChoices.lua` | the choices, without a window: `Config.Setup` (`I:UseLayout`, `UseSize`, `UseSet`, `UseRole`, `UsePlay`, `UseHelper`, `UseTheme`, `Cancel`, `Finish`) |
| `SetupScreen.lua` | the picture of the whole screen, from the modules' own defaults (`S.Plan`), the game's preset (`S.Game`) or the frames as they stand (`S.Now`) |
| `Setup.lua` | the window: rail, five steps, `Config:ShowSetup(step)` |

## The steps

1. **Layout**: *Vortex's layout* sets every place and size of Vortex's frames back to the plan (how they look stays), puts on the layout set for
   the role and the screen, the automatic fit and size. *Your own style* moves nothing; on a first install the game keeps its frames and
   Vortex dresses them.
2. **Size**: Automatic, Smallest recommended, the game's own, Custom, each with its percentage, and whether everything fits.
3. **What you play**: role (from the specialization), dungeons, raids, PvP, quests. They pick the layout set and the helpers. What the player
   switches by hand stays, whatever is picked afterwards.
4. **Theme**: the same cards as on the Appearance page.
5. **Finish**: every answer in one line that leads back to its step, the game layout made for Vortex, Arrange my UI.

Every choice is live. What was there before (`ui.setup`: settings, places, the game's scale) is kept until Finish, so Cancel, a crash or a reload loses
nothing, and the setup goes on at its step. A first install starts with Vortex's layout on; later nothing changes until something is picked.

**A new feature** that belongs to a role or to what somebody plays gets a line in `I.HELPERS`; one with a place on the screen must stand clear of
everything else (smoke test "setup helpers' places").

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

Tests: "layout sets", "default layout", "setup picture", "setup sizes", "setup helpers' places", "setup", and the journey of a new player.
