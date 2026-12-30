# Vortex UI build loop

The standing brief for every working session on Vortex UI. Read it first, do one turn of the loop, log the result at the bottom. The owner is VortexQ8.

## Mission

Vortex UI must be the easiest addon in World of Warcraft to make a UI your own, at EllesmereUI's quality and then past it: every EllesmereUI feature plus Vortex's extras, in Vortex's own look. A player should be able to change anything they can see by pointing at it. EllesmereUI's code is never copied; its methods are studied and rebuilt in Vortex's own architecture.

## Rules that never bend

1. AGENTS.md hard rules: no globals, theme tokens only, every string in all ten locales, lint clean, APIs verified for retail (12.1.7) and Forever (1.60.1), secret values never compared, nothing protected touched in combat.
2. Every gate green before a push: `python3 tools/test.py` (both games: luacheck, API, IDs, locales, the smoke harness, one made-up player end to end; `--quick` while working). The tests run on our machines; GitHub is the backup and runs nothing (owner, 22 Dec).
3. Git: branch `feat/phoenix-colors`, never `main`, never force. Commits are the owner's alone (27 Dec): author and committer
   `vortexq89 <vortexq89@users.noreply.github.com>` through the environment (never git config), no line about an assistant.
   Releases and the repo's page are done in the owner's own Chrome. The PC project folder (`C:\Users\Vorte\Phoenix_UI\repo`) is the working copy: edit there first, then commit, push to GitHub, then install to both clients (owner's standing instruction of 4 Dec). Lua 5.1 and luacheck for the PC's Linux shell: `. ../pctools/linux/env.sh`. A call there is limited to three minutes, so the long gates run in the cloud workspace on an exact copy of the PC tree.
4. English first; the other nine locales get the same keys and are polished later.
5. No FPS cost: nothing in the settings window runs when it is closed; no OnUpdate while idle; the frame budget test must hold.
6. Announce what players will notice: after a release or install that changes something users can see, write
   `docs/announce/<date>.txt` (one short, player-facing line per change, at most 8; no internal fixes) and run
   `python3 tools/announce.py docs/announce/<date>.txt`. It posts one embed in Vortex's colour to the vq8s.com
   Discord changelog channel (title "Vortex UI · <version> · <date>", link to vq8s.com/vortex-ui). The webhook is
   `DISCORD_WEBHOOK_VQ8S` in the git-ignored `.env` (cloud workspace and PC repo), never committed or printed. A
   failed post prints ANNOUNCE FAILED: tell the owner, never hold the release for it.
   **CurseForge and Wago** (owner, 28 Dec) get every release from the PC, after the GitHub release: `python3 tools/stores.py --tag
   v<version> --dry-run` shows what would go, the same without `--dry-run` sends it (`--hold` for a file CurseForge shall keep until
   it is released by hand). It packs the tag, never the working folder, wants the note of a passed full test on the tag's commit and
   the tag on GitHub, and refuses anything older than 2.4.1. The keys are `CF_API_KEY` and `WAGO_API_TOKEN` in the PC's `.env` only:
   never in a chat, a commit, a log or on GitHub. A failed upload prints STORES FAILED: tell the owner, the release stands.
7. **The game is the judge** (owner, 27 Dec: live, not only in previews): after an install `/vortex dev selftest settings` tries every
   setting in the running game and puts each back (about a minute, `/reload` saves the result), then `/vortex report full`, then
   what is new is looked at on the screen.
8. Say what was not verified. The offline renderer cannot see the game; anything only the game can show is listed as "needs an in-game look".

## The loop

One turn, in this order:

1. **Pick** the top open item of the backlog below (or what the owner just asked for; an owner message always goes first).
2. **Study** how EllesmereUI solves it: open its files under `_forever_/Interface/AddOns/EllesmereUI*`, read the method (what the player sees and can do), write two or three lines of findings into this file. Never paste its code.
3. **Design** the Vortex version so it is at least as easy: fewer clicks, the real thing shown, direct manipulation where possible. If Vortex can do something EllesmereUI cannot (undo, search, drag in preview), use it.
4. **Build** in the module's own code path: previews call the builders that draw the real frames, never a mock.
5. **Check the page end to end** with the page checklist.
6. **Gates**, then commit, push, pull on the PC, install to retail and Forever.
7. **Setup**: does what is new belong in the setup (a line in `I.HELPERS`, `Config/SetupChoices.lua`)? Say so in the log.
8. **Log** the turn (date, what changed, what needs an in-game look) and re-rank the backlog.

## Page checklist (every page touched in a turn)

- **Preview**: only if the page styles something drawn on screen. One sample of the element picked in the scope bar, centred, real size, drawn by the real builder, every part present, the player's own spells, name and class on it, motion live (casts fill, cooldowns sweep) unless Reduce motion is on. Tabs that change nothing on the sample hide it.
- **Direct editing**: every part of the sample is a hot spot. Click jumps to its settings and flashes the row; dragging an edge sizes it; dragging the body moves it.
- **Lists**: anything that is a list of spells, items, auras or names is shown as rows with the real icon and name, added from a picker of what the player really has, removed with one click, reordered by dragging. Never a box of typed IDs as the only way.
- **Icons**: real game art for spells and items; Vortex icon set for interface symbols; no placeholder squares.
- **Texts**: short label, one-line description, same word for the same idea on every page (duplicate scan `tools/check_dupes.py`), no jargon, no cut-off or overlapping text (`tools/smoke/layout_lint.py`).
- **Organising**: most used first; at most six tabs; sections fold; one owner per setting, link rows elsewhere; advanced options behind a cog.
- **Feedback**: a change shows on the sample and in the world at once; Undo names it; a module that is off says so.

## What EllesmereUI does (method notes)

- **Preview where it helps**: only on pages styling an on-screen element (action bars, unit frames, raid frames, nameplates, resource and cast bars, cooldown manager, data bars, Mythic+ timer, tooltip). None on chat, bags, minimap, damage meters, quest tracker, friends, group finder. Cleared on tabs it does not serve.
- **A 1:1 replica**: one sample at the real on-screen pixel size, built part by part to mirror the live frame (it keeps a hand-written copy; Vortex reuses the real builder, which cannot drift).
- **The player's own data**: class, spec, level, name, portrait and spell icons come from the character (spell textures from spells the character knows), so the sample looks like their game.
- **Click navigation**: invisible hit areas over each part scroll to and highlight the matching setting.
- **Direct manipulation in the cooldown manager**: the bar is shown with its real spells; click a slot to open a spell picker (the character's spells with icon and name), drag to reorder, right-click to remove.
- **Sample values re-rolled** when a tab opens, so text formats are seen with varied numbers.

## Backlog (top first)

The full ranked plan with the benchmark behind it is `docs/RANK1_PLAN.md` (T1 parity, T2 lead, T3 beyond). Every
turn starts with `bugs/watch_summary.md` and `bugs/reports.md` (daily watch and error reports); a new game build or a
Vortex error goes before this list.

1. **What the real game shows** goes first: the owner lets Claude use his PC (24 Dec), so every install is looked at in the game:
   login without an error, every settings page, Test frames, Layout mode, bags, character window, `/vortex report full`, `/vortex report`.
   Only Vortex's own windows are used; nobody plays the character or writes to anyone.
   **One WoW at a time** (owner, 28 Dec): close every running WoW, start the one to look at from Battle.net, close it when done. Two
   games on one account sign each other out.
2. **The owner's list of 29 Dec** (00:45, with the photo of the font picker; in this order after the effects round on
   `wip/effects`). Looked up first what Vortex has:
   - *Font preview*: fixed in 2.6.0 (above). *A better default font*: open; the default is Vortex Font (Bold for numbers).
   - *Action bar borders, a big collection* (black, class colour, Vortex, Phoenix with red flame, flat or none, many more), with a
     picker that shows each border on a button. Today: `border` spec with the shared styles and a colour (Buttons.lua, `Skin:BorderSpec`).
   - *Icons with depth, and many more of them* (menu row, window icons). Today: one flat glyph set (`Core/IconData.lua`).
   - *Move any frame*: there. Layout page, "Any frame": click a frame on the screen or type its name; it then moves, scales and
     fades per profile. Blizzard windows move with Shift+drag (Skins). Missing: nothing known; show it better (he did not find it).
   - *Minimap button*: both are there. The Vortex button on the minimap's edge (General > Behaviour, on by default) and the bin
     that collects other addons' buttons (Minimap > Button bin, on by default). The bin's button only shows when another addon
     brings a button, and he runs Vortex alone: say so in the bin's text, or show the empty bin once.
   - *Vcursive* (a Decursive of our own): new. Group frames already mark what you can remove (`HARMFUL|RAID`, in fights too).
     To build: a small grid of the group that shows only who has something you can remove, and a click that casts your removal
     on that member (secure button, set up out of a fight), with a choice by role.
   - *VigWigs and LittleVigs*: row 8 of the handover. BigWigs and LittleWigs are All Rights Reserved: their methods may be studied,
     their tables are not copied without their word (study 5.2, 5.5); the game's journal and Vortex's own recordings are the sources.
   - *Layout window*: more options and detail on its page and its bar. *The settings window*: a further design round.
   - *Map*: square with the theme's border as the default (in the effects round). *Things on mouse-over*: the chat's Copy button,
     its tabs and arrows, the minimap's zoom buttons, the cursor ring: all meant; the empty meter was fixed in 2.6.0.
3. **The handover of 28 Dec** (owner, 16:31; `claude/VUI_SESSION_BOARD.md` and `claude/VUI_ONE_ADDON_STUDY.md` in the project): ten
   rows in its order. Rows 1 to 3 are done: boss data from the game's journal (turn 95), Sim (turn 97), Vortex Scrolling Text T1
   with the Layout list (turn 98). Next: the small
   round (glows on the game's animations, one Effects switch, colour-blind and high-contrast palettes, spoken alerts), Victonator M1
   and M2, Scrolling Text T2, Victonator M3 and M4, boss packs on Retail, Scrolling Text T3 and T4 with Victonator M5, the visual
   round. Every finding is checked against the newest commit first; look at what Vortex has before building, no second module for one
   job. Boss timers from enemy casts: allowed on Forever (owner, 29 Dec), not on Retail.
   **CurseForge and Wago** (owner, 28 Dec 17:48: now, as row 1b): the pages are new and were made by the coordinating chat with the
   owner's yes: CurseForge project 1912782 ("Vortex UI Suite", account vortexq89) and Wago `j6jb2m6R` (addons.wago.io/addons/vortex-ui).
   Both numbers are in the TOC files, the README and the About page since 2.4.1; the numbers that stood there before named pages that
   are not this account's. Every release is uploaded from the PC with `tools/stores.py` after the GitHub release (keys in the PC's
   `.env`, never anywhere else; no GitHub Actions). The licence there is All Rights Reserved; the pictures in docs/pictures are from
   26 Dec and older than the setup, the layouts and the new looks.
   **From the owner, 28 Dec 22:34, behind the row in work**: (a) the minimap as a square in the theme's colour as the look Vortex
   starts with, where it is a circle now; (b) a blue flame around the outer border of the action bars, the minimap and the cast
   bar, if it can be built: it can, as drawn art the game plays itself (no script per frame), and belongs to the small round's
   effects; (c) "a checkbox or other things show at random under the mouse": looked for in the code (no check box of Vortex's is
   on the game screen; the empty damage meter came up under a passing pointer and waits for a resting one since 2.6.0) and still
   to be looked for in the game, over the chat, the minimap and the bars.
4. **The setup** is built (turn 92, `docs/SETUP_PLAN.md`): every new feature is asked whether it belongs there (`I.HELPERS`).
5. **Rare features of new addons** (owner, 27 Dec): look for new addons with something few have, and build what fits, better. Ideas
   only, never their code.
6. **Gallery of looks** on vq8s.com/vortex-ui (T2-9): profiles and looks are shared as text and chat links since turn 66.
7. **Studio for the action bars** (S6), and dragging parts whose rows are off. With it: a sample of their own for the Extra bars tab
   (the extra button, the vehicle exit, the ring: the tab shows none since 25 Dec, it showed bar 1), and a line under a bar that says
   when it hides (fade, mouseover, out of combat: quiet in the sample check until then).
8. **Performance numbers** per release (T3-21): `/vortex perf` and the build times in `/vortex report full` (turn 80). Measured in the
   game on 25 Dec: 27 ms to make one frame's rows of aura icons (ten buttons to a row, each dressed at once: dress fewer, or cheaper),
   and 87 MB once every settings page was open (widgets are never given back: build a page's hidden tabs only when they are opened).
9. **Patch 12.2.0**: read the PTR's API notes when they are out; the reference sources first.
10. Smaller: the other nine locales read page by page; names under spell tiles; a search result's path says "Share › Share" for
   Profiles. (The id snapshots are at the game's builds since turn 94: 12.1.7.71586 and 1.60.1.71619.)

Not built, with the reason (30 Dec, so nobody plans them again): **boss packs for Retail** (the name of an ability is secret in a
fight, so counts and phases need a table made by hand, and the good ones are not ours to take; the game's own timeline is there);
**disenchant, prospect and mill values** (the game's data has no table for them, and other addons' tables are theirs); **"current
expansion only" in the auction house** (the game keeps its own filter now); **selling from the bags** (the game's right-click puts an
item up while the sell tab is open); **price files from the app** (would need a server job for every realm; a scan of the house takes
one click); **grain on panels** (the gradients and window art do what it was for).
Not built because the game does it: potions, healthstone and trinkets in the Cooldown Manager (its spec-agnostic entries since 12.1).
Kept as text on purpose, though everything else is picked (no more typing, turns 49 to 51): encounter rules, group finder expressions,
muted sound IDs, chat keywords, combat text messages, the action bar visibility macro. Encounters' bar groups and the second panel of
Data Texts stay copied sections: their saved shapes differ, and a scope would need a migration for no visible gain.

## Log

Turns 1 to 74 are in `docs/BUILD_LOG_2026.md`.

- **24 Dec 2026, turn 75 (the settings window from the inside, owner)**: the last file of the first weeks, the page builder (`Config/Renderer.lua`, 2,420 lines), is seven files with one job each (docs/WINDOW_DESIGN.md, "Page"), without the parts nobody could reach any more (columns, pinned previews, breadcrumbs, counts, a second hint line). Every page and tab of both games was drawn before and after and compared; one lost rule (a row may share its line with a row of another kind) showed up that way and is back. New check `tools/pages.py`, part of the full test: all pages and tabs of both games, text on text, and a sample that is behind the window or outside its band. **Found with it**: the sample on Group Frames was never to be seen (its frames set their own strata under the window's), Unit Frames had the same on its first drawing, the arena sample stood over the tools and the settings. A sample's strata is its holder's now. **Names in every alphabet**: a name in Cyrillic, Korean or Chinese was boxes wherever a Latin face was set; `Skin:Names` gives such a text a font family with the game's own faces for the alphabets the picked one lacks. **WoW Forever** gets no folders for what it does not have (Mythic+, Group Finder, SimulationCraft). **Plain words**: about 90 descriptions spoke like a programmer (taint, CVar, viewer, secret, mover); they are written again in ten languages, and `tools/check_locales.py` fails on such words. Layout mode had up to six names in one language and has one now; two texts sent the player to Edit Mode for frames that Layout mode moves. **Notes in the code** that pointed at old task numbers or at other addons are gone or say what the code does (about 260 lines; the compiled code is the same), and `tools/check_comments.py` keeps it so. A table with the number of settings every page was planned to have was counted against on every pointer move over the sidebar and shown nowhere: gone. `/vortex report full` now says how long each page takes to open. Needs an in-game look: Group Frames page, a Russian or Korean name on any frame, the addon list of Forever.
- **24 Dec 2026, turn 76 (your spells on the raid frames)**: the largest thing EllesmereUI still had over Vortex, a buff manager for raid frames. Which spell an aura is stays secret in a fight, so the game's own aura container does the looking: `Vortex_UI_UnitFrames/Spots.lua` puts one on each button with a slot per spell, `SpellIDs.lua` knows the spells (the game's list of group buffs, every rank on Forever, auras with another ID learned from the first cast), `Vortex_UI_GroupFrames/Spells.lua` gives each its place. Six indicators take spells of the player's choice, as an icon, a square, a bar, the colour of the health bar or an outline, with a glow and a flash. The settings show three players up close (`close` on a tab), every part of them opens its settings, also those in a cog (`Config.ItemFor`), and an indicator is dragged to its place (`D.Nearest`). The container is the game's own code in the tests (`tools/smoke/aura_container.lua`, `spot_tests.lua`), with exactly the client's methods. **Found on the way**: the six old indicators did not follow auras in the live game; icon settings of the real buttons waited for a reload; icons swallowed clicks and mouseover heals. Then the pictures learned to draw the game's own icons (`VUI_REF`), and that showed what had been invisible in the game all along: the "Tight" glow had its light where the slices do not reach (aggro border, the target's nameplate, important casts, the hard shadow, the Glow border of the Vivid theme), and the ready check marks are atlas names since 12.x, given to `SetTexture`. Shadows and glows are one thing now, halos (`Core/Skin.lua`): twelve cells per sheet for twelve corner roundings, empty inside the outline. A big defensive lay over the debuffs, spells over the role and the crown: a raid button has zones now (docs/SCREEN_DESIGN.md) and a test for them. The target's aggro glow asked about the target's own threat, which an enemy does not have; it asks about the player's now. Square borders were not measured again on a new scale. The game's own quality border came back behind Vortex's on every item slot (a colour brings its alpha along), under a second tile. The pictures place edges as a graphics card does now, so a line of one pixel is one there too. The test game knows parents of frames and textures now, that a picture has to be a file and an atlas has to exist. Not yet seen in the real game: a healer's evening in a group, the glows, a ready check.
- **24 Dec 2026, turn 77 (your debuffs by spell on the nameplates)**: the same aura container as on the raid frames now carries nameplates, and learned **rows** (its aura groups): a fixed order in fights, a limit, spells left out, others' in grey, a glow from the moment a new cast loses nothing, types as edge colours. "Each spell in its own place" gives every spell you fight with a spot, in grey while it is missing; the list comes from the game's Cooldown Manager (`SpellIDs.lua`: damage spells that stay on an enemy, with the auras they leave, 164812 for Moonfire), so nobody types an ID. Four indicators as on the raid frames, one of which may colour the bar; `Picks.lua` and `Config/Indicators.lua` hold what both share, and the raid frames' indicators got the grey sign as well. `Vortex_UI_NamePlates/Auras.lua` replaces the rows that read auras in Lua on every UNIT_AURA of every plate. The page has a tab for each part and shows one plate at 2.2 times its size there; an indicator that changes its look goes to that look's usual place, and an icon dragged past the bar's end grows away from it. **Found on the way**: the debuffs lay on the name with the default font, the raid marker, the target's arrows and the elite sign on each other; everything beside a bar has an order now (`M:PlaceBeside`, docs/SCREEN_DESIGN.md) and a test. A row's icons cannot be moved in a fight, so rows hang on a frame of ours that can. The first quick bar of the timers in Encounters named a setting WoW Forever does not have. **What's new** in the game listed fixes only, cut in the middle of a word group: it starts with what is new now, in whole sentences, in a window made for it (`UI/WhatsNew.lua`). Not yet seen in the real game: a pull with many mobs (frame rate), an evening with damage over time spells, the grey signs.
- **24 Dec 2026, turn 78 (buffs and debuffs in fights, on every frame)**: while reading the client's API notes for turn 77 it came out that since 12.1 every function of `C_UnitAuras` that lists or names auras is an **error** for an addon in a fight, an encounter, a Mythic+ run and a PvP match (`RequiresUnitAuraAccess`), and a look-up by spell answers nothing. Vortex wrapped them in `pcall`, so nobody saw an error: the icons on target, focus, boss, arena, party and raid frames, the dispel colours, big defensives, filter indicators, the arena class icon, aura bars, aura glows and spec bars were simply empty or stood still in every fight. All of them are on the game's aura container now. The engine of turns 76 and 77 moved to the shared part of the addon (`UI/Auras/`: `Set.lua` what and where, `Looks.lua` how it looks, `Spells.lua` which auras a spell has) and learned: rows with several sizes and lines, rows for foes or friends only, spots on top of each other, a colour by aura type for a line, a wash or a square, an order by time, nothing that lasts for ever, looks of one's own (aura bars, spec bars, blessings), a container made only when there is somebody to look at. `Vortex_UI_UnitFrames/Auras.lua` and `Vortex_UI_GroupFrames/Auras.lua` say what each frame shows; about 1,200 lines that read auras are gone, and with them the work on every UNIT_AURA of 40 players. New for the player: yours first and in a fixed order on every enemy, the glow when a new cast loses nothing, a list of what never shows, the time on aura bars. The raid frames' "Corners" (whatever came first) is gone, saved settings take "Each spell in its own place" (migration 12). **The test game now refuses what the real one refuses**, by the client's own list, and `tools/check_api.py` lets only the few files ask that look first whether the game answers (`Secret.AurasClosed`). Found that way: reminders asked for flasks and food between two pulls of a Mythic+ run, and the mount line of a tooltip was an error there. **Found by the full test on the way**: seven tabs on Nameplates (Text and Status icons are one now), samples that kept the look of the last profile, and the sample nameplate, which never followed a setting until another kind of plate was picked. Not yet seen in the real game.
- **24 Dec 2026, turn 79 (samples that tell the truth, sounds for auras)**: a new check, `tools/follow.py` (`tools/smoke/follow.lua`, part of `tools/test.py`), changes every setting of every page with a sample the way a click does and compares what the sample draws. The first run over the small pages: 516 settings, 117 changed nothing, 48 left something behind. Each one was looked at: a bug in the addon, a gap in the sample, a row that should be grey, or a setting no sample can show (listed in the check with the reason). **Bugs it found**: the glow on an aura icon stayed after switching it off, the time on an icon ignored its place, a text kept a picked colour after a reset, the key colour of action buttons was written over by the game, the damage meter ignored its name and value colours, two boss warnings lay on top of each other, the signs of the raid marker bar were stretched from a tiny picture, glows kept the corner of the old scale, a kick mark stayed on a sample cast. **Samples**: every one at its real size, its own Scale included. Group Frames (`Vortex_UI_GroupFrames/Samples.lua`) sorts, names and filters its made-up players like the headers do and shows main tanks, pets and the marker bar; Nameplates is a scene per tab, a plate for each case with its name under it, and a click on it leads to its settings; unit frames carry their cast bar; samples stand in the order the game would give the auras. **Tabs**: where no setting goes by the picked element, a line says so instead of "Edit all" and "Copy settings from". **Sounds** (`Vortex_UI_Auras/Sounds.lua`): ten sounds for buffs and debuffs through the game's own `AddAuraSound`, which plays in fights; Buffs & Debuffs > Sounds shows the ones in use and one free card. The camera of the pictures learned opacity and upright bars, short numbers with decimals, and that nobody but you is there. **Seen in the real game** (owner: "you can use the PC, open Battle.net, open WoW, control the screen"): with the build of turn 78 on a Retail monk, every settings page and the log of the bug window. Found there and nowhere else: a text without a font has the height 0 and `SetFont` refuses that, so the Skins module stopped at login and all windows kept the game's look (the test game refuses it now too, and a window or a part of the module that fails leaves the others alone); notes with a `hidden` rule always showed; the bug window's bottom line ran under a button (that window is in the pictures now); headings with the same words three times in a row. **Found by the check on the way**: `page:SelectUnit` never left its tab, so Layout mode opened the player's settings for a boss frame; the overheal share was masked away by the round corners; the focus colour of arena frames, the places of the numbers on totems and diminishing returns, and the rows of three cooldown viewers were read by nobody. New: `wears` (Previews.lua): a sample dresses for the setting that is being changed; `Vortex_UI_Tracker/Samples.lua` draws the cooldown samples for Test and for the settings; `group` headings; words that count (`|4item:items;`).
- **24 Dec 2026, turn 80 (Studio for all frames, what can be purged, builds in turns)**: shipped together with turn 79, whose full test had found seven tests that leaned on the page another test had left open (and one that asked a setting whether it is grey without naming the element). **Studio** (`Config/Studio.lua`, docs/STUDIO.md S6): the Unit Frames Studio became one page with a tab each for unit frames, nameplates and group frames; the parts of the last two are the sections of their full pages, a click on the sample finds the section its setting stands in, the first part is open from the start, and the sample's states stand under it. Dragging and the wheel work there through a stand-in for the part's page (`partPage`), and **a text can be dragged at last**: the hint over it had promised that since turn 48, but its x and y stand with its font, where nobody looked (`D.PlaceOf`); it hangs on the nearest of nine points, like the indicators. **Purge and steal**: the aura container colours an enemy's buff by its type only when it can be stolen (`types = "purge"`, the game's `stealableFilter`), and a unit frame can show only those. **In turns**: `UI/Auras/Set.lua` makes at most 4 ms worth of containers in one frame and leaves the rest to the next ones; how many were made and how long it took is in `/vortex report full`. **Aura tooltips**: the tooltip over the game's aura buttons may not be touched by an addon, but takes a background and an edge by name (`AuraContainerInbound.SetTooltipBackdrop`); `Media/Textures/Edge<t>_<r>` are backdrop edges with round corners at their exact size.
- **24 Dec 2026, turn 81 (pinned players)**: `Vortex_UI_GroupFrames/Pinned.lua`: up to ten players in a secure header of their own that compares names itself (`nameList`, both with and without your realm: the game leaves it out in a raid and for your own), so nobody has to read the roster in a fight. Pinned from the unit menu (`Menu.ModifyMenu`, a tick), `/vortex pin`, or chips with everybody in your group. The three small groups (`M.SMALL`) share their settings rows, sample and mover code. The slash commands are a table now. **Hold Before** (footer, `Config:ShowBefore`): the oldest value of every path in the undo steps, put back on release, at the start of a fight and at a logout; the steps are forgotten with a change of profile, where Undo wrote the last profile's value into the new one. A right-click on Undo lists the last 15 changes; the picked one is taken back alone. Saved steps of a specialization (`U.Diff`) keep one order now: the journey had caught them changing places.
- **25 Dec 2026, turn 82 (the first look in the game itself)**: the owner let Claude use his PC, so e138cd1 was installed and looked at in Retail before anything went to GitHub. **What only the game showed**: (1) since turn 78 no frame showed a buff or debuff through the game's aura container: `Core/Corners.lua` hooked `OnShow` on the frame whose pictures it rounds, which for an icon is the game's aura button, and the game refuses to show such a button by a secret once a script listens (`Button:SetShown(): Cannot be called with secrets due to existing script handlers`); the announced feature of turn 78 never worked in the game. No script of ours on a frame with the `UntrustedScriptExecution` aspect now; its mask is kept loaded instead. (2) Seven errors at login: `WowTokenRedemptionFrame` is forbidden to addons (off the list, and every forbidden frame is passed by), and `SimpleHTML:GetFontObject(tag)` gives the page's own font, which has no height for a heading and cannot be set on the page again (`Skin.PageFont` asks for the one behind it; the same mistake waited in `Mail.lua` for whoever switched the look off). (3) Search results lay under the title, tabs and sample of the open page, and their two lines ran into each other. (4) `/vortex report full` did nothing until the settings had been open once. (5) The away screen stayed over the settings and Layout mode (a key or the mouse closes it; `SetPropagateKeyboardInput` stays forbidden, the first key is simply used up). (6) A row called ESSENCE (`Theme.PowerName`). (7) The handles of a sample floated beside it. **The offline game learned each refusal first**, and showed the error at the same line before the fix: a script on an aura button, a forbidden scope of the UI source (`blizzard_xml.py`), a font without a height, a page that will not take its own font, results over a page with a sample (`over_search` in the pages check). **Sample check**: the sample world has three spells that stay on an enemy, and the main tanks sample shows one more with "Every tank". After the fixes: login with 0 bugs, buffs on the target frame, Before, Undo and its list, Studio, Layout mode, the character window and its tabs, the aura tooltip, and `/vortex report full`: critical 0, 43 pages open in 2.2 s (Unit Frames 303 ms). **Measured there**: one frame's rows of icons take 27 ms to make (the builder of turn 80 spreads frames over pictures, but one frame is still one piece), and with every settings page opened once Vortex holds 87 MB (under 20 MB before): both go to the performance item of the backlog. Not ours: the owner's bar 2 lies 15 units over bar 1 (his own offset, 59 for 78). One click of mine landed on an action button (Provoke, no target, nothing cast): from now on nothing is clicked outside Vortex's windows and the micro menu.
- **25 Dec 2026, turn 82, before the push (a check that passed for the wrong reason)**: the full test failed on the sample check of
  the action bars only (3 silent, 6 stuck). The cause was not this turn's work: a glow asked its own frame for its size, which a
  button that has no place yet does not give, so on the sample (dressed first, put down afterwards) its dashes were drawn on one
  look and not on the next. Since turn 79 that flicker had made **43 settings of the action bars count as followed** that the
  sample never showed; the stricter check of this turn only moved the flicker to where it read as "stuck". `UI/Glow.lua` asks the
  owner for the size now, and the 43 were gone through one by one. **Shown on the sample now**: the look of a pressed, pointed-at
  and switched-on button (`M:StateLook`, the game's art by its atlas for "Blizzard"), the green frame of an item you wear and its
  quality colour (`M:QualityBorder`, shared with the real buttons), the number on a cooldown at the bars' own size and on a charge
  that comes back (`CooldownText:BarSize`), the global cooldown; each while its setting is being changed (`wears`, now a plain list
  for every sample), a fight shows three of them as well. **Was dead**: "Unusable tint" did nothing until a colour was picked (it
  is the grey of its colour box now). **Quiet, with the reason**: when a bar is there (the visibility rows, enabled), what a click
  or a drag does, a tooltip, what only moves, whose bars they are. **Beside another one only**: height (not square), wrap (two
  rows): the check sets the other one meanwhile (`WITH`). The Extra bars tab showed bar 1 over settings that are on no bar: no
  sample there until it has its own (backlog 3). **So that it cannot happen again**: the check writes the first setting of every
  round back as it is, and a sample which that alone draws another way is named restless; with the old glow it names the action
  bars at once. After it: action bars 74 settings, 0 silent, 0 stuck.
- **25 Dec 2026, turn 82, the second look in the game (f682e08 installed)**: login with 0 bugs, search results stand alone and can
  be read, the Extra bars tab has no bar over it, a fight on the sample shows the number on a cooldown. **Two more things only the
  game showed**: (1) on the owner's own bar 1 the seventh slot is empty, and the sample let exactly that slot wear the pressed look
  and the item: now the last slot with something in it up to the seventh. (2) With Action Bars > Extra bars open, Enter did not open
  the chat: a frame with a script for keys has the keyboard by itself, and the two "key to bind" buttons on that tab took every key
  while they were shown (so did the damage meter's keys, the Layout page's, and every box of Layout mode until the pointer had left
  it once). `UI/Widgets/KeyCapture.lua` and the boxes of `Modules/Movers` set the script only while they want keys. **The offline
  game learned it first** (`SetScript` for keys switches the keyboard on; with the old code the new test named ActionBars tab 4 and
  Layout mode). Typing blind is over as well: after a background look at the game the keyboard is somewhere else, so a command is
  typed only once the chat line is seen open.
- **26 Dec 2026, turn 82, the third look in the game (ca82185 installed)**: login with 0 bugs; with Extra bars open Enter opens the
  chat line. **One more the game showed**: the first `/vortex` after a login did nothing, the second opened the window. The day before
  it had been taken for a slip of the keyboard. A new frame is shown, so `Toggle` built the window, took it for open and closed it
  (`Window.lua` hides it when it is made; the other windows with a toggle did so already). The offline test had typed `/vortex` and
  then called `Toggle` without looking in between: it looks now. Something odd in the game is tried twice before it is explained.
- **26 Dec 2026, turn 83 (speed)**: a settings page makes the rows of a tab when the tab is opened (`page.items` describes every
  setting, `page:BuildTab`, `page:RowOf`), and a frame's aura rows are made over several pictures (`UI/Auras/Set.lua`). **Measured in
  the game** (d41246c, `/vortex report full`): 43 pages 2.2 s before, 1.5 s now; Nameplates 207 ms, now 57; Group Frames 184, now 104;
  memory with every page opened 87 MB, now 50. Unit Frames is one long page and stays at 366 ms: it needs real tabs (next turn).
- **Asked by the owner, 26 Dec**: (1) the settings are a maze, too many pages and tabs: a new, simpler structure; (2) the addon is
  renamed to **Vortex UI (VUI)**: name, logo, own colour theme (the Phoenix theme stays as a choice), repo, website and its intro.
  Structure first, then the name. Saved settings have to come along: the game keeps them by the addon's folder name.
- **26 Dec 2026, turn 84 (the menu)**: the owner called the settings a maze. **Eight entries** instead of a long list with headings
  (`Config/Groups.lua`: Home, Layout, Frames, Bars and cooldowns, Combat, Windows, Helpers, Look and profiles), one open at a time;
  **the same tabs in the same order** (Size and place, Look, Text, what only the page has, More); Unit Frames has six tabs instead of
  one endless page; **simple first** (the default for everyone who never chose; the end of a page says how many settings it leaves
  out); Home asks what you want to change (six tasks). Rules in `docs/WINDOW_DESIGN.md`, "Menu". Pictures of the simple view:
  `VUI_SIMPLE=1 python3 tools/pages.py …`. The full test still looks at every setting, not only the simple ones.
- **26 Dec 2026, turn 84, the look in the game (c791677 installed)**: login with 0 bugs, `/vortex` opens at the first try, the menu
  unfolds and folds, the button "4 more settings on this page" stands under the Studio. `/vortex report full`: critical 0, high 1 (the
  owner's own bar 2 over bar 1). Unit Frames took 366 ms to open and is no longer among the six slowest (under 60 ms); all 43 pages
  1.7 s, the slowest is now Fonts (216 ms). **Next**: the rename to Vortex UI; the owner picks one of four logos first.
- **26 Dec 2026, turn 85 (Phoenix UI is Vortex UI)**: the owner picked logo A (six blades round a white core). Folders, files, saved
  names, locale keys and texts renamed in one pass; "phoenix" is left as a theme only. **Settings**: a load-on-demand folder
  `Phoenix_UI` without code holds the old saved names, `Core/Inherit.lua` copies them once, migration 13 renames what is inside.
  **Look**: theme "Vortex" (aqua 2FD3F7, glow violet 5B3DF5, blue-violet surfaces) is the default, the emblem turns slowly round its
  core (`UI/EmblemFX.lua`), the window's watermark is the emblem and in the Phoenix theme still the wings. `/vortex`, `/vui`, `/pui`.
  The uploader takes its data folder along and reads `Vortex_UI.lua`; a new exe needs the ingest key and is not built. **Found on the
  way**: `Skin:Register` keeps one painter for an object, and two cards had given theirs away (Home's "This week", the share window).
- **26 Dec 2026, turn 85, the look in the game and the rest of the rename (7adc0f6 installed)**: first login says "Phoenix UI is now
  Vortex UI. Your settings came along.", 0 bugs, frames in their old places, all changed settings the same before and after; the
  second login says nothing more. `/vortex report full`: critical 0, high 1 (the owner's own bar 2 over bar 1). Forever is tested
  offline only. **GitHub**: the repo is `vortexq89/Vortex_UI`, the old address leads there. **vq8s.com**: the page is `/vortex-ui`,
  `/phoenix-ui` leads to it, project 05 on the front page has the new name and emblem; the admin address `/phoenix/admin` stays.
  Publishing from the PC's Linux shell needs a key nobody filled in: `PUBLISH-SITE.bat` in the site's folder does it with the
  owner's own sign-in. **Open**: a release under the new name (the download page still has 2.0.0-beta1), CurseForge and Wago, the
  uploader's new exe.
- **26 Dec 2026, turn 86 (the first download, 2.0.0-beta2)**: the owner said yes to a release under the new name. Beta 1 had only
  carried the Windows uploader, never the addon. `tools/package.py` packs the last commit by the rules of `.pkgmeta`, one zip for
  each game: the Forever zip leaves out the folders without a `_Forever.toc`. A release is a tag on the tested commit of
  `feat/phoenix-colors`, marked as a beta, with both zips; `main` stays as it is.
- **26 Dec 2026, turn 87 (2.0.0 without "beta", every settings page looked at)**: the owner asked for a full look at the design and
  the places of the settings before the release. All 132 pages and tabs were drawn as players see them and gone through one by one.
  Found and fixed: rows that repeated a button above the sample (test, move frames), macros on two tabs, notes that named tabs of
  another name, zeros that meant "off", fractions where a percent belongs, colours without names, "Layout mode" on pages with nothing
  to move, two leftover "Ember" words, a setup preview of plain blocks. New: a grey row names the switch that frees it
  (`Page.WhyGrey` tries each switch and puts it back), a reminder for unspent talent points. The rules are in `WINDOW_DESIGN.md`,
  the test is "settings say what to do".
  27 Dec, the owner on the licence: the code is all rights reserved too (`LICENSE`, every TOC). It said MIT until then.
- **27 Dec 2026, turn 88 (what was basic, owner: "before we release it")**: Vortex against EllesmereUI 10.2.3 feature by feature. Frames,
  nameplates, bags, meter, cast bars and the cooldown manager were level or ahead; the small helpers players ask for were missing or
  basic. Built: raid cooldowns (`Modules/Quality/RaidCooldowns.lua`: Rebirth's shared charges into text and sweep, Bloodlust and its
  lockout through the aura container), alerts, stats, crosshair, cursor with cooldown, cast and trail, skyriding bar, dungeon teleports
  (`Core/Teleports.lua` finds them by the dungeon's name in the spell's text), run summary, dialog keys, containers, hearth macro (the
  toys come from the Toy, ItemEffect and SpellEffect tables of 12.1.7.71586: all that cast the hearthstone's own effect), experience per
  hour, daily backups, chat bubbles. 53 new icons: 20 sections had worn the letters Aa, 15 a person, 11 a heart. Belongs in the setup
  (backlog 3): raid cooldowns and alerts by role, cursor ring, stats, skyriding bar, dialog keys. **To look at in the game**: vigor as the
  charges of Surge Forward, Rebirth's charges in a real key, bubbles in the open world, the summary after a real key.
- **27 Dec 2026, turn 89 (2.1.0; the game is the judge)**: the owner asked for four meter windows, spec icons of our own and one button
  for all addon buttons, and for testing in the running game instead of in previews. **Built**: five meter windows (dragged by the
  header, sized at the corner, a size of their own, opening beside the one the player placed), spec badges (`tools/media/gen_spec_badges.py`:
  40 specs and 13 classes, each size drawn for itself; symbols from game-icons.net, CC BY 3.0), the bin gathers buttons made without
  LibDBIcon too (`Vortex_UI_Minimap/Bin.lua`; `issecurevariable` tells who made a button).
  **`/vortex dev selftest settings`** tries every setting in the running game and puts it back: 1809 settings in two and a half
  minutes. The first run **closed the game**: an edit box has a nameless font of its own, and handing that back to the box makes the font
  its own parent (`Skin.GivenFont`). Switching the look of the world map off did it to any player of 2.0.0. The offline tests know these
  now: a text without a font refuses words, a third word for `CreateTexture` is a template, `SetVertexColor` brings an alpha.
  **Lessons**: type a command only when a picture shows the open chat line (a reload eats the Enter, and the next key is a key of the
  game: the character mounted); a `/run` line ends at 255 characters. Belongs in the setup (backlog 3): number of meter windows by role.
  **To look at in the game**: badges in a real fight in an instance (the class's stands in), the bin with many addons on.
- **27 Dec 2026, turn 90 (no lag, and a log that names who caused it; still 2.1.0)**: the owner saw the game stutter while Claude tested
  it. **The log first** (`Core/Perf.lua`): every step Vortex starts by itself is timed, a slow one is kept with module, cause, file, line
  and a tree of what ran inside, and a long frame is put down to Vortex, another addon, a loading screen or the game with the game's own
  profiler. `/vortex perf`, Help and errors > Diagnostics, `/vortex report` (`VortexUIBugsDB.perf`; `python3` reads it like the bug
  reports). What Vortex runs goes through `ns.After`, `ns.Ticker`, `ns.Hook`, `ns.HookScript`, `ns.Script`, `ns.OnUpdate` (checked by
  `tools/check_api.py`). **What it showed in the game, before -> after**: login 862 -> 215 ms (all windows were dressed at once:
  `ns.Spread`, 3 ms a frame); opening the settings measured every shape of the interface again, 276 -> 20 ms, and read the words of all
  3,000 settings, 50 ms, each time; the Fonts page 159 -> 24 ms (rows come in slices); a theme setting about 840 -> about 250 ms when every page had been
  opened (`ns.SeenFirst`: the screen first, the rest after; what is left is each module's own refresh, one after the other: next); a unit frame setting refreshed all units; the sound channel repainted
  everything; the bags' buttons 94 ms in one frame; every icon a macro changed laid out all bars again. Sliders and the colour picker are
  paced (`ns.Paced`). In a crowded Orgrimmar afterwards: 0.19 ms per frame, no step over 2 ms once loaded. **Learned about the
  profiler**: it counts what runs for a frame of the addon's own; a timer or hook set off by the game's code is billed to the game.
  `/vortex dev selftest settings` now also lists how long each change takes (17 ms on average, the slowest first). **Not seen yet**: a
  raid or a key; the owner's next evening of play writes the log by itself, and it is read first in the next turn.
- **27 Dec 2026, turn 91 (no lag, second round; 2.1.1)**: 2.1.0 is out (GitHub, Discord, website). The log of turn 90 said where to
  go on, and after each fix it named the next one. **Before -> after, in the game**: picking a theme about 250 -> 50 to 64 ms in the frame of
  the click (`ns.InTurn`, `ns.Events:ListenInTurn`: the modules answer one after the other, 8 ms a frame, all of them before a fight locks the
  frames); the group frames laid out all their buttons in one frame, 73 ms with nobody in a group (`dressButtons`, the visible ones first;
  this took their login from 57 to 20 ms as well); opening the settings 228 -> 60 ms (the search hint counted every setting, although the
  search reads them in pieces: the number comes from that now); the search's longest piece 43 -> 20 ms (the pages Fonts, Textures and Glows go
  through every module's settings). Every unit frame that was placed placed all cast bars again, nine times for one change
  (`VUI_UF_LAYOUT` names the unit). Longest frame of a session with the same steps: 283 -> 95 ms. **New**: `/vortex <words>` opens the page of
  that name or the settings that match. **Left**: the search's 20 ms, the click on a theme (Skin and Icons repaint what is visible at once), a real
  raid or key. Looked at in both games (Forever at
  28 Dec, 03:10: 0 bugs, theme click 56 ms, `/vortex appearance` as the first command 161 ms: it read every setting only to find a page by its
  name, no longer). One piece of 20 to 42 ms right after the settings load makes almost no memory of its own and falls on work that is cached:
  probably the end of a round of Lua's garbage collection, not proven. In the setup: nothing new. **Learned**: a game that stands idle
  for hours is signed out; it has to be started from Battle.net again, never by typing a password.
  **Out as 2.1.1** on 28 Dec, 03:40 (GitHub, Discord, website). Then the leftovers (owner): transfer packages, old screenshots and the
  2.0.0 zips on the PC, old copies in the workspace. Kept: the saved settings in `backups` and `backup-addon-lists`.
- **28 Dec 2026, turn 92 (the setup, and layouts for every role, owner)**: a setup like an installer (docs/SETUP_PLAN.md): one page for every part
  of the interface with the real thing on it, features, helpers for what you play, layout and size with a picture of the whole screen; it stays until
  it is finished, through reloads and fights. The first version (five small steps) and then the full-screen one were turned down; it is a window of
  80 % now, the game and every choice in sight around it. Then the owner's second point: the action bars were not organized. EllesmereUI's popular
  packs were looked at (KitnUI, inari, OakUI, Eltruism), their common rules written down, and `Modules/General/Layouts.lua` builds **Damage, Tank and
  Healer** from them with our own numbers: measured free of overlaps on nine screens, drawn with the real frames (`tools/screen.py --layout`), taken off
  without a trace. Empty bars hide, a reset frame goes to its place in the layout, bags and tooltip stand over the meter, quests end above it, a chat
  window under the meters becomes a tab. **Found with it**: a module switched on later never took its part of the compact fit (the event's arguments
  were read one place off), and the miniature bars offline were drawn upside down. Live in both games on the owner's characters, with his say-so to
  change his own style; the click that rebuilds everything takes 235 ms instead of 460 (one refresh per module, one module per frame).
  **Out as 2.2.0** on 28 Dec, 06:52 (GitHub, Discord, website).
- **28 Dec 2026, turn 93 (a calmer screen, owner: "Still the design can be improved overall"; 2.3.0)**: judged on this morning's pictures of
  his own game, weakest first (docs/SCREEN_DESIGN.md, "Nothing to say, nothing to see"). The **quest list** has its look back: it had been switched off on
  7 Nov because it changed fonts after the game had measured them; now nothing is touched after measuring. **Empty meters** and the ground of a
  **quiet chat** stay out of sight, **keys** are short, fit and leave empty slots alone, the **menu row, bags and chat buttons** lost the game's gold (on
  Forever two gold frames, posts between the bags and three buttons nobody had dressed). Offline the list is laid out by the game's own code now
  (`tools/smoke/blizzard_quests.lua`). **Seen only in the game**: Forever writes level and colour into the title itself; the chat's lines stood in the
  middle, because a font object brings its alignment along; Retail's backpack has no icon, only a frame. Live in both games: 0 bugs, no stutter in play.
  In the setup: the quest page shows the new list.
  **Out as 2.3.0** on 28 Dec, 09:55 (GitHub, website, Discord). **Left**: a real dungeon or raid with it; next to judge are the frames, the cooldown rows,
  the minimap's bar on Forever and the game's yellow help bubbles.
- **28 Dec 2026, turn 94 (around the map, owner: "Continue"; 2.4.0)**: the second round on the owner's screen (docs/SCREEN_DESIGN.md, "Around
  the map"). **The minimap**: the game's bar, tracking, calendar, addon count, zoom buttons and mail in Vortex's look
  (`Vortex_UI_Minimap/Header.lua`, setting `header`, also in the setup with a sample that shows both looks), the bronze ring gone from under
  Vortex's own on a round map (kept while the map turns), the sun and the moon on WoW Forever without their gold frame. **`ns.GameTile`**
  (UI/GameTile.lua) is the one flat tile for a small button of the game's; the chat's side buttons use it too. **Help bubbles**
  (`Vortex_UI_Skins/HelpTips.lua`, setting `helpTips`): dark panel, accent line and arrow. **Vortex's minimap button** is a disc with a fine rim
  (no texture of the game's left in it), **resting** a small moon. **Found live**: typing a setting's exact name into the search listed it
  sixteenth; results are ranked by what the name says now (the words as typed, every word, elsewhere), pages still first. A dead line
  (`MinimapCluster.BorderTop`, which no build has) is gone. **Tests**: strict stand-ins for tile, bar and bubble (on, the game lighting its
  pictures again, hover, off gives everything back), `M.UntilMidnight`, the button's colours, the search case. **Live, both games**: 0 bugs;
  the look switched off and on in the settings gives the game's art back and takes it again. **PC use**: each game's `wow.exe` has to be
  granted while it runs (the launcher's grant does not cover it), and Battle.net is opened with `computer_open_application` when File Explorer
  covers the desktop. **The full test found two things the part tests had not**: the calendar set a new timer for midnight on every
  refresh (one at a time now, and a timer that runs at once cannot set the next), and the new minus glyph had no art for themes that
  use the game's icons. Two damage meter settings shared the name "Window background"; the newer one is "Background opacity".
  **Out as 2.4.0** on 28 Dec, 17:19 (tag on `8dcbd31`; GitHub with both zips checked by SHA-256, website, Discord). **Open**: the offline
  screen has no game minimap (bar and buttons are only seen live). **Next** (owner, 28 Dec 16:31): the handover on the session board
  (`claude/VUI_SESSION_BOARD.md` in the project), starting with the boss data; the CurseForge and Wago pages come after it.
- **28 Dec 2026, turn 95 (handover row 1: boss data from the game's journal; 2.4.1)**: `Vortex_UI_Encounters/Data.lua` (2,912 lines, about
  960 bosses) was made by `tools/sync/boss_data.py` from the option lists of BigWigs and LittleWigs boss files, whose licence reserves all
  rights; it was in the public tags 2.1.0 to 2.4.0. Both files are gone. What an ability is now comes from the marks the game's journal
  sets beside it (`C_EncounterJournal.GetSectionIconFlags`, in both games): `J.Marks`, `J.SpellMarks` and `J.InstanceHere` in
  Core/Journal.lua, and `Vortex_UI_Encounters/Journal.lua` reads the instance you are in, boss by boss ahead of time (`ns.Spread`) and at
  once when a bar asks first. Roles are a set now, so an ability marked for damage dealers is another role's for a tank; what the journal
  calls deadly is emphasised by default (there is no journal mark for "count in", so that default is gone). The Boss modules list says
  the marks in the game's own words. **Read on the way, not seen in a fight**: a timeline event's spell is secret during an encounter
  (`ruleFor` skips a secret ID), so roles, defaults and the choices per ability reach only events whose spell the game leaves readable;
  the game's own "Hide abilities for other roles" works inside the client. Row 8 of the handover (boss packs by an event's length and
  order) is what makes choices per ability work in a fight. **Seen live** (Retail, The Nighthold, Krosus): "Searing Brand (Tank
  Alert)", "Felburst (Interruptible)", "Accelerate (Important)". The first look found the list of bosses empty: the journal answers
  only for the instance it has selected, on a difficulty that instance has; `J.Bosses` selects an instance that comes back empty and
  puts back what the journal had. WoW Forever has no Boss modules tab (no timeline there), so nothing asks the journal. And What's new
  came up again for 2.4.1 with the news of 2.4.0: it opens once per version line now. **Not done here, the owner's to decide**: a
  message to BigWigsMods, and the old releases and the Git history, which keep the table.
  **Out as 2.4.1** on 28 Dec, 19:10 (tag on `e08cbd5`; GitHub with both zips checked by SHA-256, both game folders, website, Discord).
  Its last commit (the store numbers and the About links) was not looked at in the game; the build before it was.
- **28 Dec 2026, turn 96 (handover row 1b: CurseForge and Wago from the PC; nothing uploaded)**: Vortex UI has pages of its own now,
  CurseForge 1912782 ("Vortex UI Suite") and Wago `j6jb2m6R`, both unlisted and empty. Their numbers are in both TOC files, the README and
  the About page since 2.4.1, in the place of two pages that belong to other accounts. `tools/stores.py` uploads a released tag to both:
  it packs the tag (`tools/package.py --ref`, never the working folder), wants the note of a passed full test on the tag's commit and the
  tag on GitHub, refuses anything older than 2.4.1, takes each site's game versions from the site itself, skips and names a site without
  a key, keeps a log so nothing goes twice, and a failed upload never fails the release. **Found on the PC**: the same tag packs to other
  bytes there (zlib 1.2.11) than here (zlib-ng), with every file inside identical. So the tool fetches the zips of the GitHub release,
  compares them file by file (name, checksum, size) with what the tag packs, and sends GitHub's own bytes: one file with one SHA-256 in
  all three places; a release that holds anything else stops everything. `tools/stores_test.py` (in `tools/test.py` as "stores") plays
  all of it without a network. The dry run for v2.4.1 on the PC shows both zips with the SHA-256 of the GitHub release, Wago knowing
  12.1.7 and 1.60.1, and "key not found" twice. **On hold** (owner, 28 Dec 18:31): no upload, by key or by hand, until he says so; the
  keys are his to put into the PC's `.env`. The first one goes out with `--hold`. **Next**: handover row 2, Sim.
- **28 Dec 2026, turn 97 (handover row 2: Sim; 2.5.0, app 1.3.0)**: looked first at what Vortex has: the Sim plugin writes a short profile
  for the Vortex app and nothing a player could take to a site. **The same text as the SimulationCraft addon** (public domain, the
  Unlicense, read in its own LICENSE): `X.Text` in Vortex_UI_Sim/Export.lua writes its header, the saved loadouts (and those of the
  other specs on request, with the spec number patched as that addon patches it), each item under its name and level, bags, bank and
  warband bank, the Great Vault, linked items, the upgrade currencies, watermarks and achievements, and the Adler-32 checksum; one
  line of its own says that Vortex wrote it. What that text names by number is data (`ExportData.lua`, made by
  `tools/sync/simc_export.py` from a reference copy of the addon in `tools/sync/simc-addon/`, never packed). **The proof runs without
  the game**: `tools/sync/simc_parity.lua` loads that addon's own files and Vortex's exporter into one made-up game and compares four
  characters line by line (335 lines, 0 differences; `python3 tools/test.py --only simc`); `/vortex dev simdiff` does the same in the
  game when both addons are loaded. **Found by it**: Vortex wrote `role=heal` for healers, so SimulationCraft measured healing; that
  addon writes attack or spell (and nothing for two specs its list forgot, which Vortex follows). **Copy window**: a button on the Sim
  page, `/vortex simc`, and `/simc` while that addon is not loaded; `nobags` and item links as that addon takes them. **Rotation**:
  the engine's options were read in its source (`use_blizzard_action_list`, `one_button_mode`, player.cpp at `2c9ccad`); a request
  names how it plays, the mode "Rotation cost" sims the game's two helps beside the best play, and an own list is a file in the app's
  data folder, checked line by line (`CleanActions`), never typed in the game. **Engine**: `tools/simc/pin.py` knows today's artifact
  names, reads the game build from the engine's own source and, without a signed-in gh, takes the artifact through nightly.link only
  when its SHA-256 is the digest GitHub records; pinned the nightly of 28 Dec (`caaaf73`, data 12.1.7.71586; it was 22 Oct for
  12.1.5). A result names that build and the page warns when it is older than the game. **Found in the app**: a copy of the pin on
  GitHub replaced the one in the exe even when it was older, and it was read from `main`, which this loop never touches; the app now
  reads the release branch and keeps the later of the two. **Watch**: SimulationCraft addon and engine, LittleWigs (LittleWigs_Forever
  ships inside it), BigWigs Forever, and by their installed copy Auctionator and MrGanksBattleText (no public source found), each with
  what to do when it moves, and the app's pin against the live game. **Seen live** (Retail, a Mistweaver in Orgrimmar, only Vortex on): `/vortex simc`
  and the button open the window with the text selected: "# Bmr - Mistweaver - … - EU/Kazzak", `role=attack`, three saved loadouts,
  the Omnium line, each item under its name and level, the bags, the currencies, watermarks and achievements of that character and
  the checksum; "0 bugs". The game calls its one-button help "Single-Button Assistant": the choice shows the game's own words in
  every language (its global strings), and Vortex's texts say the same. On WoW Forever `/vortex simc` is an unknown command and
  the bar says "0 bugs"; the What's new window there told Forever's players about a page they do not have, so news that need a
  feature (`ns.WhatsNewNeeds`, "2.5" needs Sim) are no longer announced where that feature is missing. **Setup**: nothing of this belongs there (a plugin the player
  turns on; no place on the screen). **Open**: the Vortex app has no download today (the last exe on GitHub is the Phoenix one of
  2.0.0-beta1; a new one needs the ingest key, the owner's), so the rotation choice and the new pin wait for app 1.3.0; whether
  Raidbots takes Vortex's header line was not tried on the site; the watch of 28 Dec also names EllesmereUI 10.2.6, BigWigs v433,
  DBM 12.1.30 and WindTools as moved since 5 Dec, to read in a later turn.
  **Found by the full test**: the new Sim test left the offline game "in a fight" and with made-up globals for every test after it
  (21 errors in the Retail rest part); it puts back what it changed now.
  **Out as 2.5.0** on 28 Dec, 22:13 (tag on `a4d8f7c`; GitHub with both zips checked by SHA-256, both game folders, website, Discord).
  **The PC's command line stopped answering** in this session right after the release was packed (five failures in a row, no retry).
  What it did went another way: the website was pushed to GitHub first and pulled on the PC with the PC's own git (GitKraken tools),
  then PUBLISH-SITE.bat; the PC repo took the tag and the branch head by a fetch the same way. Not possible without it: `sync.sh`
  (the install into both game folders) and `tools/stores.py` on the PC.
- **29 Dec 2026, turn 98 (handover row 3: Vortex Scrolling Text T1 and the Layout list; 2.6.0)**: looked first at what Vortex has.
  The scrolling text was there, its page offered six faces in one list and any font in the row under it, both writing the same
  setting; Layout mode had quick settings for three families of boxes and nothing to say about what the game places.
  **Scrolling text**: the page is Vortex Scrolling Text (the module keeps its key, CombatText, with the saved settings), six tabs
  with Vortex's own first and the game's numbers last. Fonts: one normal font from the full picker, a crit font with outline and
  opacity, a face of its own for an area and for an event (`M:FaceOf`: event, crit, area, normal). **Faces**: the classic faces of
  the installed scrolling text addon and 33 open candidates were drawn side by side; fifteen open families stand in for them
  (`Media/Fonts/FONTS.md`, group "combat"), each licence read in its own folder of google/fonts (three Apache 2.0, shipped as
  published, as are those whose licence reserves the name); no file of that addon is in the repo, and what it has installed still
  shows in the picker. `tools/media/gen_fonts.py --only` builds single families and leaves every other file byte for byte.
  FONTS.md was two families behind and said 107 files; it says 127 in 61 now, and so does the About text (it said 89). **Numbers**:
  as the game gives them, short, grouped or East Asian, through the game's own functions, which take hidden amounts
  (`ns.Numbers`; a hit keeps its decimals at every size). **Samples**: a settings row can carry a live sample (`sample` on the
  row, Config/Rows.lua); every event row shows its line (`M.SampleOf`), a trigger its message, and All on and All off. The sample
  check named three new settings silent (the two opacities and where crits go): the page's preview fades from the line's own
  opacity now and draws a crit where crits are sent. **Setup**: offered among the features through `switch`, the setting that
  turns a locked module's feature on (the module itself is a page that is always there).
  **Layout**: `GameParts.lua` draws every Edit Mode frame that is on the screen as a dimmed box, from the game's own list, name and
  rectangle, all only read (a test hands it frames that fail on any write); a click and a button on the bar lead to the game's Edit
  Mode. Quick settings for scrolling text areas, party and raid, meter windows and the three stacks of encounter bars; "Same width
  as" and "Same height as" write the setting once, scaled by how the two stand on the screen. The chat bar and the minimap's button
  bar can stand free as boxes (`docked` in `ns.EditMode:Register`: a saved place is only given while the frame is free). **Nothing
  forgotten**: `tools/check_layout.py` (check "boxes"): a module file that hangs a frame on the screen gives it to Layout mode or
  stands in the tool with its reason; 72 frames, 17 files with a reason. A run of the whole offline game that listed every frame
  on the screen without a box came to the same files. **From the game** (owner, 22:34): the empty meter window came up under a
  passing pointer; it waits 0.4 s for one that rests.
  **The font picker in the wrong faces** (owner's photo, 00:45): measured in the game with `/run` on 29 Dec, both games.
  `FontString:SetFont` for a file the game has not read answers false and keeps the old face; the wish stays on that text; the
  game reads the file when that text is next laid out (a new text: the next frame; a text that stands: only when its words or
  its place change) and a tenth of a second later the text wears it, over whatever was set in between, a "yes" included; a text
  without a place never gets it; a file that is read goes on any text at once; twelve asked at once were there in 0.3 s; a
  missing file is an error. So a card or row used for one entry after the other ended in the face of an earlier entry, and a
  font picked for the first time showed late or never. Two wrong cures came first and are gone: asking again every 0.2 s, and
  asking once and waiting (both left the wish on the real text). What stands (`Core/Skin.lua`): a text of our own, off the
  screen, asks for the file and gets new words; a look every 0.1 s sees when it wears it; then every text that waits gets the
  face. No text of Vortex is asked for a file the game has not read (`Skin.SetFont`, `Skin.SampleFont`; `tools/check_api.py`
  refuses a bare `:SetFont`). Also seen there: a colour's alpha is the text's alpha (`SetTextColor` after `SetAlpha(0)` shows the
  text again); a `/run` line is cut at 255 characters. The picker asks for the faces of the cards that stand there once the list
  is still for 0.12 s and shows a sample when its face has come. **Scrolling lines on each other**: a line that starts moves on
  every line that has not risen a line's height above the one below it (`makeRoom`, only when a line starts); the sample lines
  come 0.3 s apart and the settings window returns after them. **Test tools**: the runner printed only the last failure of a
  part, so a second failing test stood unseen; it prints all. Tests that depend on which fonts count as read forget them first
  (`Skin.FontReaders`). The screen check took the font-reading texts for labels outside the window: their holder says it is
  parked (`offstage`), and the dump leaves it out.
  **Out as 2.6.0** on 29 Dec, 03:30 (tag on `caa82ff`; full test 2146 s; GitHub with both zips checked by SHA-256, both game
  folders, website, Discord). Looked at in both games before: the picker with a fast filter and scrolling, a font picked for the
  first time on scrolling text (dropdown, preview, every event's sample), sample numbers, 0 bugs. The owner's settings were put
  back as they were (scrolling text off, its font "Default"). **Not done in this turn**: the PC's command line still does not
  answer, so no `sync.sh` and no test note on the PC (the uploader will ask for a run there); stores untouched, as told.
  **Seen and still open**: a row left on "Default" counts as changed when the setting's own default is a named font; a tooltip
  stayed up after its tab was left; Escape with the picker open closes the whole window when the filter has no focus.
  **Next, on the local branch `wip/effects`** (5be3280): the Effects switch, glows on the game's own animations with comet,
  shimmer and ring, the flame edge for bars, minimap and cast bar, with tests. Missing: changelog, the setup's question, the
  square minimap with the theme's border as the default, a look in the game. Then the owner's list of 29 Dec (backlog).
- **29 Dec 2026, turn 100 (effects and borders, 2.7.0; owner 16:54: "Lets complete everything, then upload to CurseForge and Wago")**:
  the effects round (one switch, glows on the game's animations, flames around bars, minimap and cast bar) and 34 icon borders
  (`Core/Borders.lua`, `tools/media/gen_borders.py`). **Seen in the game and put right before it went out**: the filter of every
  picker asked for the keyboard while the picker was still hidden, and the game gives a hidden field no focus, so typed letters went
  to the action bar keys (test: "media pickers"); flames were 7 pixels high at 1440p (20 units now, 32 at "full") and could only
  burn in the theme's colour (`theme.flame.color`); a border shone on empty slots as on spells (35 % there); bar 7 in Forever, with a
  background and nothing on it, stood there as an empty box with flames (`B.Bare`); a reset wrote six settings where one differed
  (149 ms, now one write).
  **Out as 2.7.0** on 29 Dec, 19:00 (tag on `5398b07`; full test 3027 s; GitHub with both zips checked by SHA-256, both game
  folders, website, Discord). Looked at in both games, 0 bugs.
  **Owner's decisions of 29 Dec**: boss timers from enemy casts are allowed on **Forever only**, with Vortex's own recorded timings
  (`UNIT_SPELLCAST_START` may be secret there too: still to be seen in a fight). The zips of 2.0.0 to 2.4.0 are taken down, notes and
  tags stay. The stores get their first file when everything on the list is done.
  **The website**: `tools/site_changelog.py <checkout>` writes the version into its changelog.
- **Turn 101, 30 Dec 2026: out as 2.9.0** (carries 2.8.0 too): GitHub release with both zips, website (changelog, feature list with
  Market, five new shots), Discord. The last checks found and mended: a second theme listener had taken the place of the first (borders
  and aura buttons kept their old look), Victonator took anything for a number, four samples lacked what their settings change, the tank
  layout's boss timers lay on the bosses' debuffs at 1920x1080, a found setting was not scrolled to in a tab opened for the first time
  (`UpdateScrollChildRect`), and the setup's picture of your own places had a round map and one chat window.
  Seen in both games: setup, search, Group Frames, both chat panels level, 0 bugs.
  **Next** (owner, 30 Dec): go through every place of the interface for font, visuals, wording and names, elements, order and lists.
- **Turn 102, 30 Dec 2026: out as 2.9.1, and the first files on CurseForge and Wago.** GitHub release (both zips checked by SHA-256),
  both game folders, website, Discord. Full test of `ba66626` 2451 s, all passed; its note reached the PC by bundle.
  **Stores** (`tools/stores.py --tag v2.9.1 --hold` on the PC, after a clean dry run): CurseForge took both files (Retail 10725259,
  Forever 10725261) and holds them for the owner's own release; Wago took both versions (HTTP 201). Both project pages are still
  unlisted: making them public is the owner's step. From here on each release goes to both with the same command.
  **The website's feature list** is written from the options in one go (harness with no tests, then the list), not with the full test.
  **Next**: the review goes on with the game screen, Layout mode, Victonator's panel, the window skins and the glows page.
- **Turn 103, 30 Dec 2026: 2.10.0 (theme edges; the second round of the interface review)**. Owner, 04:30: the blue border and flames
  on cast bar, map, player and target, group, raid, chat, meter, micro menu, game menu and the settings window too, each theme with its
  own border and effect, without losing frames. `UI/Flame.lua` now draws the theme's edge for nine parts; six new sheets from
  `tools/media/gen_effects.py`. A roster that stays as large or a theme that fades in only changes the colour, nothing starts over.
  The game's own menus get a frame of ours beside them (`Flame:Around`): the game arranges their children, ours must not be among them.
  **Found by looking in the game**: the strip under a recipe (2.9.0) never showed a number, since its button has no
  `SetEnabledState`, and every stand-in of the offline game answered it. A frame the addon makes without a template now has the methods
  of `tools/smoke/widget_methods.txt` and its own, no others. The price arrows had no glyph in the font (an empty box);
  `tools/check_locales.py` looks up every sign in the fonts.
  Layout mode chose a frame by itself when it opened; the bar asks for one now. The offline pictures draw a square map, and flames.
  Owner, 06:14: borders can be changed or hidden, each by itself: "None" and "Only a line of light" for all, a switch and a cog per place.
  **Out as 2.10.0** on 30 Dec, 07:04 (tag on `b9925c9`; full test 2683 s; GitHub with both zips checked by SHA-256, both game folders,
  website, Discord; CurseForge and Wago with `--hold`). Seen in both games, critical 0. **Frames per second** at one spot in
  Orgrimmar: 80 without movement, 81 with all edges at "subtle". The files of 2.9.1 at CurseForge must not be released: 2.10.0 takes
  their place. A full test is started by a command line of its own: its start script skips when "tools/test.py" stands in it.
  **Next**: new pictures for the website, the party and raid edge in a real group, Victonator at a real auction house.
- **30 Dec 2026, turn 104 (2.11.0; the rest of the study)**: owner, 07:09: everything open is finished before the stores, and the website
  is redone. Built: several boxes in Layout (`Modules/Movers/Several.lua`; the box chosen first stays where it is, one undo step),
  short moments (`UI/Moments.lua`, the game's own animations, none on raid frames and nameplates), blade corners and the raised border,
  eight sounds of our own (`tools/media/gen_sounds.py`), potion alert, distance, loot rolls (the game's roll windows are made invisible
  and tiny, never hidden, or a roll would be lost), restocking, a see-through world map, every enemy cast, worth of the bags, Sim's
  builds, buffs and drops (wait for the app 1.3.0). Victonator's strip stands under crafting orders and the window where orders are
  placed, and a tracked recipe says its cost on its tooltip.
  **Found by looking in the game**: a row that was measured beside a tall neighbour kept that height; loot rolls lay over the alerts.
  The recipe strip covered the Crafting Orders tab, and the quest list's fold buttons could hardly be seen.
  **Found by the full test**: a text naming powers Forever lacks, a version note without a title, and the first mend of the row height
  cut the colour grids: a row now remembers its own height only while it is stretched beside a taller one. The README is new.
  **Setup**: potion, distance and loot rolls are choices there. **Website**: `tools/site_features.py <checkout>` writes the list of
  settings, `tools/screen.py --theme X --scene dungeon --game 1920x1080@0.71` draws the pictures of the seven themes.
  **Out as 2.11.0** on 30 Dec, 10:19 (tag on `933459d`; full test 2846 s; GitHub with both zips checked by SHA-256, both game folders,
  website, Discord; CurseForge and Wago with `--hold`). Seen in Retail, critical 0. It takes the place of 2.9.1 and 2.10.0 in the stores.
  The study and `VUI_PLAN_CORRECTIONS.md` are worked off; what is not built stands above with its reason. **Open for the owner**:
  releasing 2.11.0 at CurseForge and making both pages public, and GitHub's front page: it shows `main`,
  which is still Phoenix UI under MIT, until the default branch is changed or `main` is brought up to date.
  **The Vortex app 1.3.0 is out** (30 Dec, 11:00; GitHub release `app-v1.3.0`, not marked as the latest, or it would take the addon's
  place). The ingest key was lost, so a new one was made on Cloudflare (owner, 10:37): the PC's `.env` keeps it as `PHOENIX_INGEST_KEY`,
  never on GitHub. All nine kinds of sim ran through the app with a real engine built from SimulationCraft's source (12.1.7), and the
  exe ran on the owner's PC and sent its reports. Not seen: a sim started in the game, with the app's own download of the engine.
- **30 Dec 2026, turn 105 (reports that arrive for certain; app 1.4.0, owner)**: he asked for a better way and a guarantee for the
  reports. Reading addon, app and website side by side showed five faults: the app only ever looked into `_retail_`, so no report of
  WoW Forever was ever sent; one report the server refused held up all others for half an hour, again and again; "sent" meant "the
  server answered", not "it is stored"; clearing the list in the game while offline lost what had not gone out; and
  `POST /phoenix/api/release` took the key that is in every copy of the app, so anyone could have set the download links of the status
  page. **App**: `outbox.go` (kept on the disk until the receipt names it), halving down to the one bad report, waits of 1 to 30
  minutes, a foreign sign-in page is no delivery, `news.go` (once a day, a tray item for a newer version, no self-update),
  `takeover_windows.go` (a newer exe used to do nothing while an older one ran; now it takes its place).
  **Website**: `stored` in the answer is read back from the database after the upload, `app.latest`, the release route wants the owner's
  token. **Guarantee**: from the moment the game has saved the file; what a crash of the game takes with it, no addon can save.
  GitHub's front page now shows `feat/phoenix-colors` (owner's yes). `PhoenixUploader.exe` is gone from the PC (owner's yes).
  **Ideas, not built**: send the performance log too (it widens what leaves a player's PC, so the owner decides); "delivered" on the
  Bugs page through a small file the app writes. A new app version: `config.go`, `APP.latest` in the website's `worker/phoenix/api.mjs`,
  `VUI_APP` in `components/vortex-ui/data.ts`, the link in its `docs/guide.md`.
  **Out** on 30 Dec, 12:02 (GitHub `app-v1.4.0` on `9fb845f`, full test 2793 s, exe checked by SHA-256; website). On the owner's PC the
  new exe took the place of the running 1.3.0 by itself, and the first five reports of WoW Forever reached the database.
- **30 Dec 2026, turn 106 (logs and reports without gaps; 2.12.0, app 1.5.1, owner)**: "on by default" for the performance log, and
  everything else the chain missed. The website had tables for sessions, performance and addon lists since autumn; nothing filled them.
  **Addon**: `Core/Health.lua` (trail of the last 15 things that happened in every report; one record per session, error-free ones too;
  folders of two versions are noticed; the app's answer), `Perf:Numbers`, `sharePerf`, another addon's flood no longer pushes out our
  errors, a new notice for whoever knew the old one, both switches in the setup (only the player's own click changes them).
  **App**: `sessions.go`, `crash.go` (kind, addon, Lua stack from the game's crash text), `delivery.go`, a file that cannot be read is
  tried again and then named. **Website**: Performance page, crashes on Health, `alerts.mjs`, one player's data deletable whole ("all"
  used to leave sessions behind), sessions gone after 90 days, the privacy page rewritten. The contract stands in `docs/BUG_REPORTS.md`.
  **Seen in Retail the same day**: a test error and three sessions were on the website a minute after each /reload, with what led to
  them; the crash of 27 Dec came in with its line (`Skin.lua:625`, fixed since 2.2.0) and was marked fixed; the Bugs page said when
  things were sent. The first numbers named hitches: `UpdateAddOnMemoryUsage` whenever the search read the plugins page (32 ms at
  every opening of the settings), and skyriding dots painted ten times a second; both changed. WoW Forever sent its session too, and showed
  that the app's scrubber took a folder called "20" for a name and ate line numbers. Each slow step now carries what ran inside it: login is 235 to 340 ms, most of it the action bars. That is
  the next thing to spread out.
  **Out** on 30 Dec, 14:22: 2.12.0 (tag on `ce62869`, full test 2827 s, GitHub with both zips by SHA-256, both game folders, website,
  Discord; CurseForge 10735638 and 10735640 and Wago with `--hold`) and the Vortex app 1.5.1 (`app-v1.5.1`). Seen in Retail and WoW
  Forever with 0 bugs; the last build (search and memory count) was not opened in the game again. **Owner**: at CurseForge release only 2.12.0.
- **30 Dec 2026, turn 107 (login time, 2.12.1)**: the performance log's own numbers led it. **App**: 1.5.1 sent its first sessions within
  a minute (sessions under 60 s without an error are left out on purpose, `SHORT` in `Core/Health.lua`).
  **Where the time went** (steps inside `ab.adopt` have names now): 60 of 84 ms ran in the secure layout snippet, because the game
  updates a button it can see at every attribute, parent and Show(). A bar is hidden until its buttons stand, and only attributes that
  differ are written. Boss, arena and target frames, cast bars and chat windows behind other tabs get their looks after the login.
  Noticed while reading it again: after a /reload in a fight an empty target frame would have stayed for the whole fight, so nothing
  waits then (test: "after a reload in a fight no unit frame waits for its inside").
  **Measured, old and new code in turn, 3 + 3 + 3 reloads in WoW Forever**: single readings are worth little (182 to 340 ms with the same
  code; the untouched group frames 20 to 48 ms at the same time). Measured against those: the login step is about 15 % shorter, the chat half,
  unit frames a quarter, action bars a tenth. The whole loading frame is 1.3 to 2 s, most of it the game's own. More is not worth
  the risk: it happens behind the loading screen.
  **Lesson**: two builds are compared by turns and against a module that did not change, never by one reading. "Open the application Wow"
  starts a second game when both are allowed (it took the Forever one, and what was typed for Retail went into its password field):
  games are only ever started from Battle.net, and nothing is typed before a picture shows the world.
  **The old reports, one by one** (33 open): most causes are gone from the code since 2.0.0. One was not: **UseContainerItem forbidden**
  (3 Nov, 26 Dec). The game's click on an item asks `self.isExtended` first (Retail), and `UpdateExtended`, which our bag called for
  every slot it painted, writes it, so the game took the click for the addon's own. Proven without using an item:
  `issecurevariable(button, "isExtended")` said false before and true after. The bag no longer calls `Initialize` or `UpdateExtended`
  (test in "bags window"). "Exceeded execution limit" (2.1.0, during the self-test) stays open: its cause is not proven.
  Offline, three stand-ins of the item button only learned their bag through `Initialize` (two full tests failed on it, 30 Dec); they
  take `SetBagID` and `SetID` now, as the game does.
  **Out as 2.12.1** on 31 Dec, 01:52 (tag on `9f8c307`; full test 3583 s; GitHub with both zips by SHA-256, both game folders, Discord;
  CurseForge 10752818 and 10752821 and Wago with `--hold`). **Owner**: at CurseForge release only 2.12.1.
