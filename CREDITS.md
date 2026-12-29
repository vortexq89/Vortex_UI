# Credits

Vortex UI is original code. It bundles these third-party assets, each under its own licence (texts in the
folders named).

## Fonts

- **Vortex Font** (Regular, SemiBold, Bold) - the default UI font. A modified version of
  **Inter Tight** (Copyright 2022 The Inter Project Authors): three weights chosen for the game's text rendering, tabular
  figures by default, centred on the capitals, built by `tools/media/vortex_font/build.py`. Licence: `Media/Fonts/Licenses/OFL-VortexFont.txt`.
- **Vortex Classic** - the default up to 2.7, made the same way from **Sofia Sans Semi Condensed** by Lettersoup
  (Copyright 2019 The Sofia Sans Project Authors). Licence: `Media/Fonts/Licenses/OFL-VortexClassic.txt`.
- **PT Sans Narrow** by ParaType (SIL OFL 1.1) - used on Russian clients in place of fonts without Cyrillic.
- The other bundled families and their licences are listed in `Media/Fonts/FONTS.md`.
- **Expressway** (Typodermic Fonts) is **not** part of Vortex UI. When another addon already installed on the
  player's PC provides it (ElvUI, EllesmereUI or a LibSharedMedia pack), Vortex UI can use that copy at run time
  (Settings > Appearance > Fonts > "Use Expressway when installed", off by default). Nothing of Expressway is copied, traced or shipped.

## Icons and media

- Phosphor icons (MIT) - `Media/Icons/LICENSE`.
- game-icons.net by Lorc, Delapouite and others (CC BY 3.0): the symbols on the spec badges - `Media/Icons/LICENSE-SPECS`.

## Text for sim sites

- The text the Sim plugin writes for Raidbots and SimulationCraft follows the export of the **SimulationCraft addon**
  (simulationcraft/simc-addon, by Theck, navv_ and seriallos), which is public domain under the Unlicense. Its format is
  followed line for line, and `Vortex_UI_Sim/ExportData.lua` holds the game numbers that format uses, made from that addon by
  `tools/sync/simc_export.py`. A reference copy of its files, with its licence, lives in `tools/sync/simc-addon/` for the
  test that compares both exports; it is not part of the addon players download.

## Spec icon styles

The spec icon styles (UI/SpecIcon.lua) use the game's own spec icons as the client draws them; nothing is
redistributed. Every mask, ring, frame and effect on top (diamond, shield, octagon, squircle masks and rings, gloss,
inner shade, ember frame) is Vortex's own, procedurally drawn by tools/media/gen_spec_icons.py. No WoW
class or spec icon set is used: none we found is CC0 or permissively licensed. The style "Vortex" is a badge of our own for every
spec (tools/media/gen_spec_badges.py): symbols from game-icons.net, everything else drawn there.

## Vortex's own art

The logo, the emblem, the window backgrounds, the bar textures, the corner, ring and disc shapes and every mask are original
Vortex art, drawn by the scripts in `tools/media/` or by VortexQ8, under `Media/LICENSE.md`.

## Combat text fonts
- Grenze Black (Media/Fonts/Grenze-Black.ttf): © 2019 The Grenze Project Authors, SIL OFL 1.1, no Reserved Font Name;
  a static wght 900 instance, subset by tools/media/gen_fonts.py. Licence: Media/Fonts/Licenses/OFL-Grenze.txt.
- Metamorphous (Media/Fonts/Metamorphous-Regular.ttf): © 2011-2012 Sorkin Type Co, SIL OFL 1.1 with the Reserved Font
  Name "Metamorphous"; shipped unmodified. Licence: Media/Fonts/Licenses/OFL-Metamorphous.txt.
- The fifteen faces of the group "Combat text" (Bangers, Luckiest Guy, Chewy, Lilita One, Permanent Marker, Kaushan Script,
  Caesar Dressing, Uncial Antiqua, New Rocker, Pirata One, Racing Sans One, Audiowide, Fugaz One, Bungee, Shojumaru): from
  google/fonts, each © its own authors under the SIL OFL 1.1, or Apache 2.0 for Luckiest Guy, Chewy and Permanent Marker.
  The list with every licence file is `Media/Fonts/FONTS.md`. They stand in for the classic faces of scrolling text addons,
  whose own font files carry no licence and are not shipped; what such an addon has installed still shows in the font picker.
