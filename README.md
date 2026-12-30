<p align="center">
  <img src="docs/pictures/hero.jpg" alt="Vortex UI on the game screen" width="100%">
</p>

<h1 align="center">🌀 Vortex UI</h1>

<p align="center">
  <b>One interface for World of Warcraft that looks like it was made in one go.</b><br>
  ⚔️ Retail 12.1.7 &nbsp;·&nbsp; 🛡️ WoW Forever 1.60.1 &nbsp;·&nbsp; 🌍 10 languages &nbsp;·&nbsp; 👤 by <b>VortexQ8</b>
</p>

<p align="center">
  <a href="https://vq8s.com/vortex-ui">🌐 Website</a> ·
  <a href="https://www.curseforge.com/projects/1912782">📦 CurseForge</a> ·
  <a href="https://addons.wago.io/addons/vortex-ui">📦 Wago</a> ·
  <a href="https://vq8s.com/vortex-ui/docs">📖 Guide</a> ·
  <a href="https://github.com/vortexq89/Vortex_UI/releases">⬇️ Download</a> ·
  <a href="CHANGES.md">📜 Changes</a>
</p>

---

## ✨ Why Vortex

- 🎨 **One design.** Seven themes change colour, shape, font and the **moving edge** of everything at once: blue flames, sparks, ice,
  lightning, vines, thorns or mist.
- 🧭 **A setup that asks, then shows.** Pick a theme, say what you play, and choose part by part what Vortex takes over: ours, the
  game's own in our look, or left alone. Nothing closes before you are done, and Cancel puts everything back.
- 🛡️ **A layout for your role.** Damage, tank or healer: bars in one block, chat in both corners, meters over the right one, and your
  group where your role looks. A fresh install is finished on every screen from 1366 x 768 up.
- 🖱️ **Point at it, change it.** Settings open on a live sample. Click a part, drag it, turn the wheel, and undo the last 15 changes.
- 🧩 **Everything moves.** Layout mode takes any frame, yours or the game's. Shift+click several, line them up, space them evenly.
- 🪶 **Light in a fight.** The edges rest while you fight, each system loads only while it is on, and `/vortex perf` names whatever
  made the game stutter.
- 🔒 **Made for today's game.** Built for the secret values of 12.x: no combat log, no taint, no libraries you have to install.
- 🧪 **Tested before you get it.** Every release is played through offline for both games, drawn on the screen and looked at live.

## 🎨 Seven themes

![The same fight in all seven themes](docs/pictures/themes.jpg)

| Theme | Look | Edge |
|---|---|---|
| 🌀 **Vortex** | bright aqua over deep violet | blue flames |
| 🔥 **Phoenix** | warm orange, cut corners | sparks |
| ❄️ **Clean** | cool blue, flat and crisp | ice |
| ⚡ **Vivid** | arcane violet, blade corners | lightning |
| 🌿 **Grove** | forest green, very round | vines |
| 🌹 **Crimson** | deep red, tight corners | thorns |
| 🌙 **Moonlight** | silver on graphite | mist and stars |

Every place can have another edge, a still line of light, or none.

## 🖼️ How it looks

| 🧭 The setup | 🏠 The settings |
|---|---|
| ![The setup's theme page](docs/pictures/setup.jpg) | ![Home page of the settings](docs/pictures/home.jpg) |
| 🧩 **A page with its live sample** | 🎯 **A healer in a raid** |
| ![Unit frames settings with a live sample](docs/pictures/unitframes.jpg) | ![Raid frames under the character](docs/pictures/raid.jpg) |

![Bags sorted by category, with a tooltip](docs/pictures/town.jpg)

<sub>Drawn by the addon itself outside the game, with a plain landscape and stand-in icons.</sub>

## 🧰 What is inside

31 modules, more than 1,700 settings, one search for all of them.

| | |
|---|---|
| ❤️ **Frames** | Player, target, focus, pet, boss and arena frames, class resources, totems; party, raid, tank and pet frames; nameplates; cast bars with ticks, kick marker and swing timer; buffs and debuffs |
| 🧼 **Vcursive** | A square for everybody in your group that lights up when you can remove something, and one click removes it |
| ⌨️ **Bars** | Eight action bars, stance and pet bar, item bar, quick ring, quick keybinds, range and power colours, glows; Cooldown Manager with your own bars and reminders |
| ⏱️ **VigWigs and LittleVigs** | Boss timers and warnings for raids and dungeons, every boss and its abilities in one browser, pull and break timers, a countdown voice. On WoW Forever the timers learn from your own pulls |
| ⚔️ **Combat** | Damage meter with breakdowns, **Vortex Scrolling Text** (areas you place, any font, a sample of every event), potion and range helpers, threat (Forever) |
| 💰 **Victonator** | Auction prices on every item, cost and profit under every recipe and crafting order, shopping lists, selling and cancelling |
| 📈 **Sim** | Your character as text for Raidbots and SimulationCraft (Retail) |
| 🗺️ **World** | Minimap and one button for all addon buttons, quest list, arrow and map pins, group finder filters, Mythic+ timer and keystones (Retail) |
| 💬 **Every day** | Chat, bags and bank, tooltip, item levels, data bar, repair, selling junk and restocking, loot rolls, AFK screen, the game's windows in the Vortex look |
| 🐞 **Care** | Catches errors from every addon, profiles per character and specialization, sharing by code in chat, undo |

Whatever WoW Forever does not have is left out there instead of shown broken.

## 📥 Install

> Coming from **Phoenix UI**? This is the same addon with a new name. Put all folders in, `Phoenix_UI` too: it hands your settings
> over at the first login.

1. Download the newest [release](https://github.com/vortexq89/Vortex_UI/releases): the Retail zip or the Forever zip.
2. Put **every** folder of the zip (`Vortex_UI` and all `Vortex_UI_*`) into `World of Warcraft/_retail_/Interface/AddOns`, or into
   `_forever_/Interface/AddOns`.
3. Log in. The setup asks what you play, shows the layout for it, and finds the right size for your screen. Or it keeps your own style.

Open the settings with `/vortex`, from the Esc menu or from the minimap button.

## ⌨️ Commands

| | |
|---|---|
| `/vortex` or `/vui` | open the settings |
| `/vortex layout` | Layout mode: move and size everything |
| `/vortex install` | run the setup again |
| `/vortex <words>` | find a page or a setting, for example `/vortex raid health` |
| `/vortex profile <name>` | switch the profile |
| `/vortex bugs`, `/vortex perf` | errors, and what made the game stutter |
| `/vortex help` | every command |

## 🐞 Something wrong?

Vortex writes errors down by itself: the **Bugs** page shows them, ready to copy. With the
[Vortex app](https://vq8s.com/vortex-ui) for Windows they can be sent to the author; names, realms and chat are removed first, and
one switch turns it off. What is stored and sent: [docs/BUG_REPORTS.md](docs/BUG_REPORTS.md).

## 🛠️ For developers

```bash
python3 tools/test.py               # everything, for both games, on this machine (--quick while working)
python3 tools/screen.py retail --out pictures   # the game screen as pictures, without the game
python3 tools/package.py --out dist  # the two zips players download, from the last commit (or --ref v2.12.0)
python3 tools/stores.py --tag v2.12.0 --dry-run   # what would go to CurseForge and Wago; without --dry-run it is sent
python3 tools/test.py --only simc    # the Sim export against the SimulationCraft addon's own code (tools/sync/)
tools/install_hooks.sh              # once per clone: only a commit that passed can be pushed
```

| 📄 | |
|---|---|
| [AGENTS.md](AGENTS.md) | the rules of this repository |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | how the code is built |
| [docs/WINDOW_DESIGN.md](docs/WINDOW_DESIGN.md), [docs/SCREEN_DESIGN.md](docs/SCREEN_DESIGN.md) | how it looks, and why |
| [docs/PLUGIN_API.md](docs/PLUGIN_API.md) | write your own plugin |
| [docs/TESTING.md](docs/TESTING.md) | the check in the game before a release |

GitHub stores the code and runs nothing: tests, packing and the uploads to CurseForge and Wago all happen on the author's machine,
and their keys never leave it.

## 🙏 Credits and licence

Libraries: LibStub, CallbackHandler, LibSharedMedia, LibEditMode. The text for sim sites follows the format of the
[SimulationCraft addon](https://github.com/simulationcraft/simc-addon) (Theck, navv_, seriallos; public domain). Icons: [Phosphor](https://phosphoricons.com) (MIT). Fonts under the
SIL Open Font License, the Ubuntu Font Licence or Apache 2.0. All of it is listed in [CREDITS.md](CREDITS.md) and
[Media/Fonts/FONTS.md](Media/Fonts/FONTS.md).

Vortex UI: © 2024-2026 VortexQ8, [all rights reserved](LICENSE). It is free to use. Artwork, name and logo: [Media/LICENSE.md](Media/LICENSE.md).
