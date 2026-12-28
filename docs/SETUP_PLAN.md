# The setup: plan

What the setup becomes for the step to CurseForge and Wago. Asked for by the owner on 27 and 28 December 2026: dedicated,
professional, tailored to the player; a complete default layout or the player's own style; every element at a planned place at every
scale, which is found automatically, the lowest recommended one, or what the player picks.

## What the player is asked

1. **Vortex's layout, or your own style.** Two large pictures, drawn from the real frames.
   * *Vortex's layout*: every frame, bar and window at its planned place, for the role and the screen.
   * *Your style*: nothing the player placed moves. On a first install that is the game's own layout with Vortex's look and helpers;
     later it is the profile as it stands. The setup then only offers what is missing.
2. **How big.** Three choices, each shown live: *Automatic* (recommended), *Smallest recommended* (most room), *My own* (slider).
   A size that leaves the layout too little room says so and names the nearest one that fits; it is never refused.
3. **What you play**: role (known from the specialization, can be changed) and dungeons, raids, PvP, questing. This picks the layout
   set, raid cooldowns and alerts, how many meter windows, cursor ring, stats, skyriding bar, dialog keys.
4. **Look**: the themes.
5. **Done**: what was chosen in one list, each line leads back to its step. One button to use it, one to put everything back.

Five steps instead of nine. Bars, unit frames, chat and windows are part of 1 and 3 and no longer lists of switches.

## Sizes

A layout needs room in UI units: 768 / scale tall. Measured on 28 December for all four sets (classic, wide, healer, low) on 16:9, 16:10,
21:9 and 32:9 at 40, 53, 64, 71, 80, 100 and 115 %, with raids of 20 and 40:

| Room | Result |
|---|---|
| 1366 x 768 and more | no overlap, nothing off the screen (below 1080 tall the boss warnings and timeline are not counted, see below) |
| 1229 x 768 (16:10 at 100 %) | 4 to 7 overlaps: boss frames, focus target, raid beside the cooldown rows |
| 668 tall (115 %) | 8 to 49 overlaps on every shape |
| under 1080 tall (more than 71 %) | the boss warnings and the timeline meet raid frames, debuffs or boss frames |

So the first proposal, to be judged by eye in the game on the owner's screen:

* *Automatic*: pixel perfect, but not under 64 % and not over 71 %. 1080p 71 %, 1440p 64 %, 4K 64 %.
* *Smallest recommended*: pixel perfect, but not under 53 %. 1080p 71 %, 1440p 53 %, 4K 53 %.
* Above 71 % the compact fit goes on by itself; above 100 % (or under 1366 wide) the setup says that parts will overlap, and which.

## Order of work

1. The 28 screens become the test's own list, with the boss overlays counted from 1080 tall up, so no later change breaks a size unseen.
2. Close the gaps: 16:10 at 100 %, and a short layout for 100 to 115 %.
3. Look at the places themselves, not only at overlaps: what belongs together stands together, the middle of the screen stays free,
   both sides weigh the same. One picture per set and size.
4. The scale choice, then the new steps, then the pictures of the first step.
5. The old steps and their texts go in the same change (ten languages, tests, docs): no leftovers.
6. The journey test plays both ways on a new character: Vortex's layout and own style, and back.
