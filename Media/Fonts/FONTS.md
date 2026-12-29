# Bundled fonts

Vortex_UI ships 130 font files in 62 families (13.0 MB). All of them may be redistributed
with the addon under the SIL Open Font License 1.1, the Ubuntu Font Licence 1.0 or Apache 2.0, and each
licence text travels with the files in `Licenses/`. Every face is registered with LibSharedMedia as
"Vortex <Family> <Weight>", so other addons can use them too.

Everything except Roboto and Roboto Condensed is built by `tools/media/gen_fonts.py` from the google/fonts
repository:

- Fonts whose licence declares a Reserved Font Name, and Ubuntu (UFL), are copied **byte-for-byte as
  published**, because modified versions may not carry those names. Only static releases are used for them.
- All other fonts are instanced from their variable masters to static weights where needed and **subset** to
  Latin, Latin-1, Latin Extended-A/B and Additional, Greek, Cyrillic, general punctuation, currency signs and
  a few symbols, keeping kerning and hinting. Copyright notices stay in the font files.

Fonts without Cyrillic are hidden from the pickers on Russian clients, and text set in them falls back to
Roboto. Korean and Chinese clients use the game font throughout, since none of these fonts cover CJK.

## Default font: Vortex Font

**Vortex Font** (Regular, SemiBold, Bold; `VortexFont-*.ttf`) is the default for every UI text role. It is an
SIL OFL 1.1 derivative of Inter Tight (weights 500, 620 and 720 of the variable master) with tabular figures by default
and a line box centred on the capitals. **Vortex Classic** (`VortexClassic-*.ttf`), the default up to 2.7, is the same
work on Sofia Sans Semi Condensed. Both are built by `tools/media/vortex_font/build.py`; the licence with both copyright
lines is `Licenses/OFL-VortexFont.txt`. They cover Latin, Greek and Cyrillic.

When another addon on the PC already provides **Expressway** (ElvUI, EllesmereUI or a LibSharedMedia pack), Vortex UI
can use it at run time (Appearance > Fonts > "Use Expressway when installed", off by default); Expressway itself is never shipped.

| Family | Weights | Group | Cyrillic | Shipped | Licence | Size |
|---|---|---|---|---|---|---|
| Vortex Font | Regular, SemiBold, Bold | core | yes | modified (OFL) | SIL OFL 1.1 — Licenses/OFL-VortexFont.txt | 414 KB |
| Vortex Classic | Regular, SemiBold, Bold | core | yes | modified (OFL) | SIL OFL 1.1 — Licenses/OFL-VortexClassic.txt | 259 KB |
| Roboto | Regular, Medium, Bold | core | yes | as published | Apache 2.0 — Licenses/LICENSE-Roboto.txt | 429 KB |
| Roboto Condensed | Regular, Medium, SemiBold, Bold | core | yes | as published | Apache 2.0 — Licenses/LICENSE-Roboto.txt | 571 KB |
| Inter | Regular, Medium, SemiBold, Bold | sans | yes | subset | SIL OFL 1.1 — Licenses/OFL-Inter.txt | 484 KB |
| Barlow | Regular, Medium, SemiBold, Bold | sans | no | subset | SIL OFL 1.1 — Licenses/OFL-Barlow.txt | 245 KB |
| Barlow Semi Condensed | Medium, SemiBold, Bold | condensed | no | subset | SIL OFL 1.1 — Licenses/OFL-BarlowSemiCondensed.txt | 190 KB |
| Barlow Condensed | Medium, SemiBold, Bold | condensed | no | subset | SIL OFL 1.1 — Licenses/OFL-BarlowCondensed.txt | 186 KB |
| Rajdhani | Medium, SemiBold, Bold | display | no | subset | SIL OFL 1.1 — Licenses/OFL-Rajdhani.txt | 202 KB |
| Oswald | Regular, Medium, SemiBold | condensed | yes | subset | SIL OFL 1.1 — Licenses/OFL-Oswald.txt | 198 KB |
| Exo 2 | Medium, SemiBold, Bold | display | yes | subset | SIL OFL 1.1 — Licenses/OFL-Exo2.txt | 322 KB |
| Montserrat | Medium, SemiBold, Bold | sans | yes | subset | SIL OFL 1.1 — Licenses/OFL-Montserrat.txt | 316 KB |
| Fira Sans | Regular, Medium, SemiBold, Bold | sans | yes | subset | SIL OFL 1.1 — Licenses/OFL-FiraSans.txt | 759 KB |
| Fira Sans Condensed | Medium, SemiBold | condensed | yes | subset | SIL OFL 1.1 — Licenses/OFL-FiraSansCondensed.txt | 377 KB |
| Noto Sans | Regular, Medium, Bold | sans | yes | subset | SIL OFL 1.1 — Licenses/OFL-NotoSans.txt | 386 KB |
| Open Sans | Regular, SemiBold, Bold | sans | yes | subset | SIL OFL 1.1 — Licenses/OFL-OpenSans.txt | 232 KB |
| Lato | Regular, Bold | sans | yes | as published | SIL OFL 1.1 — Licenses/OFL-Lato.txt | 1282 KB |
| Ubuntu | Regular, Medium, Bold | sans | yes | as published | Ubuntu Font Licence 1.0 — Licenses/UFL-Ubuntu.txt | 999 KB |
| Manrope | Medium, Bold | sans | yes | subset | SIL OFL 1.1 — Licenses/OFL-Manrope.txt | 158 KB |
| Space Grotesk | Medium, Bold | sans | no | subset | SIL OFL 1.1 — Licenses/OFL-SpaceGrotesk.txt | 96 KB |
| Sora | SemiBold | sans | no | subset | SIL OFL 1.1 — Licenses/OFL-Sora.txt | 32 KB |
| Titillium Web | Regular, SemiBold, Bold | sans | no | subset | SIL OFL 1.1 — Licenses/OFL-TitilliumWeb.txt | 140 KB |
| Archivo Narrow | Medium, SemiBold, Bold | condensed | no | subset | SIL OFL 1.1 — Licenses/OFL-ArchivoNarrow.txt | 105 KB |
| PT Sans Narrow | Regular, Bold | condensed | yes | as published | SIL OFL 1.1 — Licenses/OFL-PTSansNarrow.txt | 863 KB |
| Saira Semi Condensed | Medium, SemiBold, Bold | condensed | no | as published | SIL OFL 1.1 — Licenses/OFL-SairaSemiCondensed.txt | 281 KB |
| Khand | Medium, SemiBold | condensed | no | subset | SIL OFL 1.1 — Licenses/OFL-Khand.txt | 96 KB |
| Teko | Medium, SemiBold | display | no | subset | SIL OFL 1.1 — Licenses/OFL-Teko.txt | 44 KB |
| Kanit | Medium, SemiBold | display | no | subset | SIL OFL 1.1 — Licenses/OFL-Kanit.txt | 236 KB |
| Chakra Petch | Medium, SemiBold, Bold | display | no | subset | SIL OFL 1.1 — Licenses/OFL-ChakraPetch.txt | 111 KB |
| Oxanium | Medium, Bold | display | no | subset | SIL OFL 1.1 — Licenses/OFL-Oxanium.txt | 46 KB |
| Play | Regular, Bold | display | yes | as published | SIL OFL 1.1 — Licenses/OFL-Play.txt | 400 KB |
| Quantico | Regular, Bold | display | no | as published | SIL OFL 1.1 — Licenses/OFL-Quantico.txt | 41 KB |
| Bebas Neue | Regular | display | no | subset | SIL OFL 1.1 — Licenses/OFL-BebasNeue.txt | 37 KB |
| Russo One | Regular | display | yes | as published | SIL OFL 1.1 — Licenses/OFL-RussoOne.txt | 38 KB |
| Black Ops One | Regular | display | no | subset | SIL OFL 1.1 — Licenses/OFL-BlackOpsOne.txt | 125 KB |
| Cinzel | Regular, Bold | serif | no | subset | SIL OFL 1.1 — Licenses/OFL-Cinzel.txt | 82 KB |
| JetBrains Mono | Medium, Bold | mono | yes | subset | SIL OFL 1.1 — Licenses/OFL-JetBrainsMono.txt | 82 KB |
| Roboto Mono | Medium | mono | yes | subset | SIL OFL 1.1 — Licenses/OFL-RobotoMono.txt | 66 KB |
| Noto Sans SemiCondensed | Medium, SemiBold, Bold | condensed | yes | subset | SIL OFL 1.1 — Licenses/OFL-NotoSansSemiCondensed.txt | 384 KB |
| Poppins | Medium, SemiBold, Bold | sans | no | subset | SIL OFL 1.1 — Licenses/OFL-Poppins.txt | 69 KB |
| Changa | Medium, SemiBold, Bold | display | no | subset | SIL OFL 1.1 — Licenses/OFL-Changa.txt | 70 KB |
| Exo | Medium, SemiBold, Bold | display | no | subset | SIL OFL 1.1 — Licenses/OFL-Exo.txt | 132 KB |
| Cinzel Decorative | Regular, Bold | serif | no | as published | SIL OFL 1.1 — Licenses/OFL-CinzelDecorative.txt | 119 KB |
| Fira Code | Medium, Bold | mono | yes | subset | SIL OFL 1.1 — Licenses/OFL-FiraCode.txt | 114 KB |
| Chivo Mono | Medium, Bold | mono | no | subset | SIL OFL 1.1 — Licenses/OFL-ChivoMono.txt | 71 KB |
| Grenze | Black | serif | no | subset | SIL OFL 1.1 — Licenses/OFL-Grenze.txt | 38 KB |
| Metamorphous | Regular | serif | no | as published | SIL OFL 1.1 — Licenses/OFL-Metamorphous.txt | 133 KB |
| Bangers | Regular | combat | no | subset | SIL OFL 1.1 — Licenses/OFL-Bangers.txt | 73 KB |
| Luckiest Guy | Regular | combat | no | as published | Apache 2.0 — Licenses/LICENSE-LuckiestGuy.txt | 72 KB |
| Chewy | Regular | combat | no | as published | Apache 2.0 — Licenses/LICENSE-Chewy.txt | 40 KB |
| Lilita One | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-LilitaOne.txt | 27 KB |
| Permanent Marker | Regular | combat | no | as published | Apache 2.0 — Licenses/LICENSE-PermanentMarker.txt | 73 KB |
| Kaushan Script | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-KaushanScript.txt | 206 KB |
| Caesar Dressing | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-CaesarDressing.txt | 88 KB |
| Uncial Antiqua | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-UncialAntiqua.txt | 62 KB |
| New Rocker | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-NewRocker.txt | 169 KB |
| Pirata One | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-PirataOne.txt | 55 KB |
| Racing Sans One | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-RacingSansOne.txt | 142 KB |
| Audiowide | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-Audiowide.txt | 68 KB |
| Fugaz One | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-FugazOne.txt | 27 KB |
| Bungee | Regular | combat | no | subset | SIL OFL 1.1 — Licenses/OFL-Bungee.txt | 42 KB |
| Shojumaru | Regular | combat | no | as published | SIL OFL 1.1 — Licenses/OFL-Shojumaru.txt | 70 KB |

Poppins, Changa, Exo, Cinzel Decorative, Fira Code, Chivo Mono and Noto Sans SemiCondensed were added in 2.0 Phase 2. Other
addons bundle some of these without their licences; Vortex takes them from the google/fonts originals instead.

## Faces for scrolling text (group "combat")

The fifteen faces of the group "combat" came with 2.6.0 for Vortex Scrolling Text: comic (Bangers, Luckiest Guy, Chewy,
Lilita One), brush and script (Permanent Marker, Kaushan Script, Shojumaru), Greek-styled (Caesar Dressing), uncial and
blackletter (Uncial Antiqua, New Rocker, Pirata One), racing and techno (Racing Sans One, Fugaz One, Audiowide, Bungee).
They were chosen by drawing the classic faces of scrolling text addons and open candidates side by side; no file of
another addon is in here. Each licence was read in the family's own folder of google/fonts on 28 December 2026. The three
under Apache 2.0 and those whose licence reserves the font's name ship byte for byte as published.
`python3 tools/media/gen_fonts.py <google/fonts> --only <Key>,<Key>` builds single families and leaves every other file as it is.
