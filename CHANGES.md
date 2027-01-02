# Vortex UI changelog

Until 26 December 2026 this addon was called **Phoenix UI**. Entries from before then use the new name too.

## 2.18.0 (2 Jan 2027)

### New
- **Send an error or an idea without the app** (2 Jan): `/vortex send` shows a code for your phone and a link for your browser. The page behind it shows everything first, takes a few words of yours, and sends only when you press Send. There is a button for it on the Bugs page, in the list of errors and under About.
- **A question after an error of Vortex UI** (2 Jan): it asks once whether you want to send it, never in a fight, a dungeon or a raid, and never while the Vortex app sends by itself. The setup and the Bugs page have the switch.

### Changed
- **Closing the setup without a change no longer holds the game up** (2 Jan): only the parts you changed are put back.
- **`/vortex <page>` opens as smoothly as `/vortex`** (2 Jan), also as the first thing you type after a login.

### Fixed
- **A shared look opens again** (2 Jan): clicking a look somebody linked in chat gave an error when you had not been on the Appearance page before. The styles' "follow the theme" part did nothing in the same case.
- **The setup's last helpers no longer lie on "Cancel setup"** (2 Jan).

## 2.17.8 (2 Jan 2027)

### Changed
- **Pages with a live sample open more smoothly** (2 Jan): the first drawing of the sample gets a frame of its own, right after the page. In Vortex Studio the settings of the first part come a frame after the samples.

## 2.17.7 (2 Jan 2027)

### Changed
- **German: one word for one thing** (2 Jan): every bar is a Leiste (some were Balken), every sound a Ton (some were Klang or Sound), Layout mode is always Anordnen-Modus, and the setup is always the Einrichtung. Its cancel button says "Einrichtung abbrechen", as the texts beside it already called it.
- **The Plugins and Diagnostics pages open without a hitch** (2 Jan): the memory of each plugin and the two long texts of the diagnostics arrive a frame after the page, in place of holding it back.

## 2.17.6 (2 Jan 2027)

### Changed
- **The settings load less again when they first open** (2 Jan): Vortex Studio, Profiles, the six Appearance pages, Diagnostics, About, Plugins and Social are read when you open them. With the setup before them, that is more than a third of the window's code that a visit no longer waits for.
- **The search reads the settings once** (2 Jan): it read all three thousand of them again at every opening of the window. Now it does so only when the list of pages has changed, and `/vortex <words>` answers at once from the second time on.

## 2.17.5 (2 Jan 2027)

### Changed
- **The settings load a fifth less code when they first open** (2 Jan): the setup, the window of a shared code and the boss list are read when they are opened, like the pages before them.

## 2.17.4 (2 Jan 2027)

### Changed
- **The first opening of the settings no longer holds the game up** (2 Jan): it is done in three short steps, one frame after the other, in place of one long one.

## 2.17.3 (1 Jan 2027)

### Changed
- **The settings open faster the first time** (1 Jan): a page's settings and its live sample are prepared when you open that page. Before, all thirty pages were prepared at once when the window first opened.

## 2.17.2 (1 Jan 2027)

### Changed
- **Opening the settings is smoother** (1 Jan): when the window or its sample gets its size, only that window is measured, no longer everything Vortex ever drew.
- **Full bags open faster the first time** (1 Jan): a slot gets its lock, coin, arrow or glow when it needs one, not in advance.

## 2.17.1 (1 Jan 2027)

### Changed
- **Prepared for the next patches** (1 Jan): adapted to the public code of the test versions of Retail 12.2.0 and WoW Forever 1.60.2: the bank, the execute mark on nameplates, health text that hides at full health, the colour of health, the power threshold, grey icons on your own cooldown bars, and flight times in the flight window. Nothing changes in today's game.

## 2.17.0 (31 Dec 2026)

### New
- **Room in full bags** (31 Dec): when something does not fit, a small window names the grey stack that is worth least, and a click destroys it. Nothing goes without your click, and never an item you marked "keep". It waits until a fight is over. Switch it off under Automation; `/vortex automation room` opens it at any time.

### Fixed
- **Nine languages** (31 Dec): 13 help texts still told you to type spell numbers, although you pick spells with the + button; many names of pages and settings now match what stands on the screen.

## 2.16.0 (31 Dec 2026)

### New
- **The Cooldown Manager answers your keys** (31 Dec): the icon of a spell lights up as you press it, in the game's rows and in your own bars. The switch is with the other short moments under General.
- **Supplies in the Data Bar** (31 Dec): how many of the things on your restock list you still have, and on WoW Forever your arrows or bullets. What runs low turns red.
- **Three new reminders** (31 Dec): supplies running low, and on WoW Forever a pet that wants food and new spells at your class trainer. They also work outside dungeons and raids.

### Changed
- **The training planner** (31 Dec, WoW Forever) counts the levels you gained since your last visit to the trainer.
- **The five-second line** (31 Dec, WoW Forever) is white, easy to see on every class colour.

### Fixed
- **Reminders** (31 Dec): long names under the icons have more room, and "Show on screen" shows what you switched on, not Retail's flask and food on WoW Forever.

## 2.15.0 (31 Dec 2026)

### New
- **Death journal** (31 Dec): every hit that led to each of your deaths, who did it, how much health you had left, and whether it could have been avoided; and what kills you most. For all your characters. Open it with `/vortex deaths`, under Quality of Life, or with a click on yourself in the damage meter's list of deaths. If you like, it opens by itself after the fight.
- **Five-second rule** (31 Dec, WoW Forever): a thin line on your mana bar counts down the five seconds after a spell that costs mana. When it is gone, your full regeneration is back.
- **The Studio shows the settings of your own cast bar too** (31 Dec): latency, channel ticks and more.

### Fixed
- **Names under the reminders** (31 Dec) are not cut off any more.
- **Vcursive's sample** (31 Dec) is easier to see while Vcursive is off.
- **The search** (31 Dec) no longer lists a result without a name.

## 2.14.0 (31 Dec 2026)

### New
- **The Studio does action bars and cast bars** (31 Dec): click the key on a button, a count, a spell's icon or the timer, and only the settings of that part open beside the list of all parts.
- **Vcursive has a sample** (31 Dec): a raid of twenty on its settings page shows size, order, roles and what lights up while you change it. "Show on screen" shows it in place too.
- **Reminders have a sample** (31 Dec): every reminder you switched on, the movement alert and the aura bars, in the Cooldown Manager's settings.

### Fixed
- **The hint** (31 Dec) no longer covers the small window that opens when you click a part of a sample.
- **Vcursive in Layout mode** (31 Dec) looks as it does in the game.

## 2.13.1 (31 Dec 2026)

### New
- **The last tab of Cast Bars shows its sample too** (31 Dec): latency, ticks, the swing timer and everything about enemy casts change in front of you.

### Fixed
- **Settings for enemy casts** (31 Dec) were on your own cast bar's page and missing on Target, Focus and Boss: the interrupt tick, the glow and colour of important casts, and casts at you. They are where they belong now.
- **Important casts are violet** (31 Dec) on cast bars and nameplates. They had the same gold as "your interrupt is not ready". A colour you picked yourself stays.
- **The power bar in a sample** (31 Dec) can be clicked and dragged: the frame's lower edge was in the way.

## 2.13.0 (31 Dec 2026)

### New
- **Drag icons where you want them** (31 Dec): in the samples of Unit Frames and Group Frames, drag the leader's crown and the role icon to any spot on the frame. Their switches have a cog with the exact place.
- **Drag to the other side** (31 Dec): drag the raid marker, the portrait, the power bar or a cast bar's icon in a sample, and it goes to the side you drag it to.
- **Looks to copy** (31 Dec): vq8s.com/vortex-ui/looks has ready-made looks with pictures. Type `/vortex import` and paste one; Undo takes it off again.

### Fixed
- **Dragging in the samples** (31 Dec) stopped after the first step: a text or icon now follows the pointer until you let go, and one Undo takes the whole move back.
- **The hint on a part of a sample** (31 Dec) offers dragging and the mouse wheel only where they do something.
- **Small icons in the samples** (31 Dec) can be clicked and dragged anywhere on them.
- **The box to paste a profile into** (31 Dec) takes the cursor wherever you click in it.
- **The mouse wheel in the samples** (31 Dec) sizes debuffs that are set to be as big as buffs, and the damage meter's bars.

## 2.12.3 (31 Dec 2026)

### New
- **Why is my bar not there?** (31 Dec): under the sample on Action Bars, a line says when that bar hides or dims, such as "Shows only in combat." or "Hidden until you point at it." Click the line to change it.

### Fixed
- **Search results** (31 Dec) no longer say a name twice in the line that tells you where a setting is.

## 2.12.2 (31 Dec 2026)

### New
- **See your extra bars while you set them up** (31 Dec): Action Bars > Extra bars shows the extra button, the vehicle exit, the item bar and the quick ring side by side at their real size. Click one to change it.
- **All links in one place** (31 Dec): the About page has the website, the Wiki and the page to report a bug, beside CurseForge, Wago and GitHub.

## 2.12.1 (30 Dec 2026)

### New
- **The performance log looks inside long steps** (30 Dec): a report says which part of the login and of the first opening of the settings took how long.

### Fixed
- **Using items from the bags** (30 Dec): in Retail the game could refuse a right-click on a potion, hearthstone or other usable item in Vortex UI's bags, with a message that an addon was blocked. It no longer does.
- **A slightly shorter login** (30 Dec): Vortex UI builds what you see first. Boss, arena and target frames, cast bars and chat windows behind other tabs get their looks in the moments after, and each action button is drawn once instead of several times.

## 2.12.0 (30 Dec 2026)

### New
- **Reports that explain themselves** (30 Dec): an error now remembers what happened just before it, such as a setting you changed or a fight that began. Each session leaves a short record too, so an error that is rare can be told from one that is common.
- **The performance log helps too** (30 Dec): with the Vortex app, what made your game stutter reaches the author as well. It is on by default and has its own switch: Bugs > Send the performance log too, or `/vortex bugs perf off`.
- **See what became of your reports** (30 Dec): the Bugs page says when they were last sent, how many are confirmed and how many wait. An error that a newer version has fixed says so in the list.
- **Crashes of the game** (30 Dec): when the game itself crashes, the Vortex app 1.5.1 reads from the game's crash file what kind of crash it was, the addon and line it was in, the versions and the loaded addons. Nothing about your character.
- **A half-copied update is noticed** (30 Dec): if some of Vortex UI's folders are from another version, it tells you to install it again.

### Changed
- An addon that fails all the time can no longer push Vortex UI's own errors out of the list.
- The setup asks about both kinds of reports.

### Fixed
- **Three small hitches** (30 Dec) that the new log found: opening the settings no longer counts the memory of every addon (about 30 ms), the search reads the settings in smaller pieces, and the skyriding bar paints its Second Wind dots only when they change.

## 2.11.0 (30 Dec 2026)

### New
- **Move several frames at once** (30 Dec): in Layout mode, Shift+click adds boxes to the one you chose. They move together, line up by an edge or their middle, and take the same gap between them. One Undo takes it all back.
- **Short moments** (30 Dec): light runs over your cast bar when a cast is done, the bar shakes when it is interrupted, a ring opens around a cooldown that is back, a new class point lights up, and a new target and the start of a fight show for a blink. Each has a switch under Appearance > Glows and effects. Raid frames and nameplates stay calm.
- **Potion ready** (30 Dec): one more alert, with a sound if you like: it says when you can drink the next potion.
- **Distance to your target** (30 Dec): a number beside your character, red when none of your spells reaches. Quality of Life > Combat.
- **Restock at merchants** (30 Dec): Alt+click an item at a merchant, give a number and press "Always have this many". From then on every merchant who sells it fills your bags up to it.
- **Loot rolls in one stack** (30 Dec): name, item level, time left and the dice in Vortex's look, in place of the game's four windows. Off at first: Quality of Life > Loot.
- **Every enemy cast around you** (30 Dec): the bars for casts on you can show all of them, whoever they are aimed at (Cast Bars > Target, behind the cog).
- **Sim: compare your talent builds, and what drops** (30 Dec): all builds you saved for your spec against each other, the loot of any dungeon or raid of the season beside your own gear before you go there, and switches for raid buffs and for food, flask and potions. The Vortex app 1.3.0 for Windows does the calculating.
- **Eight alert sounds of our own** (30 Dec): Crystal, Bell, Ready, Warning, Alarm, Pop, Whoosh and Gong, in every sound picker.
- **Blade corners and a raised border** (30 Dec): a shape that cuts two opposite corners, which the Vivid theme wears now, and a border with light on its upper edge.
- **Victonator counts crafting orders** (30 Dec): the strip with cost and profit stands under them too, with your pay and without what the customer sent. Before you place an order it says what the materials cost against buying the finished thing. A tracked recipe says it all on its tooltip.

### Changed
- **See through the world map** (30 Dec): Minimap > Extras has an opacity for it.
- Point at your gold in the bags to see what they are worth at the auction house.
- The tab Loot feed is called Loot; it holds the rolls too.

### Fixed
- **The strip under a recipe** (30 Dec) lay over the Crafting Orders tab; it hangs below the tabs now.
- **The fold buttons of the quest list** (30 Dec) could hardly be seen; they are larger and stand out on any ground.
- **Looks shared from an older version** (30 Dec): they could miss settings that came later; those are filled in now.

## 2.10.0 (30 Dec 2026)

### New
- **Every theme has an edge of its own** (30 Dec): Vortex burns in blue flames, Phoenix throws sparks, Clean grows ice, Vivid crackles with lightning, Grove sways with vines, Crimson has thorns, and Moonlight drifts in mist and stars. The theme cards and the setup show it.
- **The theme's edge goes all around the screen** (30 Dec): besides action bars, minimap and cast bar it now frames your player, target and focus, party and raid, chat, damage meter, micro menu, game menu and the settings window. Appearance > Glows and effects has a switch for each, and behind its cog another edge for that place alone. You can pick any edge for any theme, only a still line of light, or none at all.
- **Victonator shows what it does** (30 Dec): its page has a live sample of an item's tooltip and of the strip under a recipe, and both follow the settings.

### Changed
- In a fight, and with Effects off, the edge stays as a still line of light instead of going out.
- **The Layout bar says what to do** (30 Dec): it asks for a frame instead of choosing one for you; the tools come with the frame, and scale and opacity are named.
- **What's new tells new from improved** (30 Dec): the full changelog has a part of its own for what got better.
- Victonator: "Auction undercut" is called "Price just under the lowest offer", which is what it does.

### Fixed
- **Cost and profit under a recipe were missing** (30 Dec): the strip under the profession window stayed empty since 2.9.0.
- **The arrow for a dear or cheap price was an empty box** (30 Dec) in most fonts; it is a picture now.
- **Group headings lay under the target marker** (30 Dec) of the first raid frame.
- "East Asian" number style showed two empty boxes in its name in most languages.

## 2.9.1 (30 Dec 2026)

### Changed
- **Every page and window of the settings looked through again** (30 Dec), for order, names and wording. Times and shares say what they are ("6 s", "60%"); the quality of life samples show what the open tab sets and nothing else; reminders are sorted into what they remind you of and how; Vortex's own windows have short names, with loot, talks and quests in a part of their own.
- **All ten languages are complete** (30 Dec): 146 texts that were still in English in the others, most of them of the minimap, the reminders and the boss sounds, are translated.
- Layout has three tabs: how Vortex's places follow Edit Mode stands under Layout mode now. On Group Frames, More is called Click casting, which is what it holds.
- "Vortex look" and "Keybinds" have one name everywhere.

### Fixed
- **The setup said "This bar is empty"** (30 Dec) under the action bars of a new player.

## 2.9.0 (30 Dec 2026)

### New
- **A new default layout with both corners filled** (29 Dec): a chat panel at the left for talk and one just as large at the right for loot, money, experience, reputation and trade; over the right one two damage meter windows side by side, damage and healing, your role's first. Bosses, quests, bags and tooltips stand clear of them, and the micro menu and bags lie in one strip under the panel. For damage, tank and healer, on every screen with the room for it. The setup shows it in the picture and lets you leave out either part; later it is under General > Display.
- **The setup shows what is new** (29 Dec): pages and features that came with a version are marked "New" when you open it again, and What's new has a button for it. The theme page also asks for corners, corner shape and how much may move, the chat page for the second panel, the info bar page for texts of your other addons.
- **Victonator: prices everywhere** (29 Dec): what one costs in the auction house on every item's tooltip, with the age of the price and an arrow when it is dear or cheap, and with Shift the whole stack. Press Scan prices at the auction house (the game allows one full scan in 15 minutes); everything you search for there is remembered too. Both games.
- **Victonator: what a recipe costs** (29 Dec): under the profession window stand the cheapest materials, the best ones, what is still to buy, what the result sells for, and the profit after the auction house's cut. One click puts the missing materials on a shopping list.
- **Victonator: a panel beside the auction house** (29 Dec). While you buy: shopping lists that count what you already have and open the next thing you need with the number filled in. While you sell: everything in your bags, the most valuable first, with a warning when a merchant pays more or your price is far from the usual one. Beside your auctions: which ones were undercut. Buying, posting and cancelling stay your own click.
- **Vcursive** (29 Dec): a small square for everybody in your group, beside any raid frames. It lights up in the colour of a magic, curse, poison or disease you can take off, and one click takes it off, in a fight too. Left, right and middle click are yours to set, the squares can be sorted by role or show only the roles you look after, and four keys take something off your tank, your healer, yourself or whoever the mouse is on. Under Group Frames > Vcursive; the setup offers it.
- **VigWigs and LittleVigs** (29 Dec): a browser of every raid and dungeon boss with its abilities, under Encounters. Give an ability the name you call it by ("Soak", "Kick 2") and every bar, text and spoken warning uses it.
- **Boss timers on WoW Forever** (29 Dec): that game gives addons no timers, so Vortex learns them. It notes when a boss casts what, and from your second pull on it shows when the next one is due. The more you fight a boss, the better they get, and it can be switched off.
- **Scrolling Text knows your hits** (29 Dec): your own white hits, damage over time, pet, misses and interrupts have lines of their own, with the spell's icon, the colour of its school, and what was absorbed, blocked or resisted. Each area can scroll from the left or right and has its own crit style. Cooldowns that are back and Vortex's alerts can appear there too.
- **Every theme has its own corners** (29 Dec): Phoenix and Crimson are cut, Moonlight is scooped, the others stay round, on every bar, icon, frame and window. Appearance > Themes > Corner shape picks one for all themes. Any bar can also have whole shaped ends, and any icon can be a circle.
- **One icon on the minimap for all your addons** (29 Dec): point at the Vortex button on the map's edge and the buttons of your other addons open under it. A small corner button, a bar under the map and a bar anywhere are the other choices, on a tab of their own: Minimap > Addon buttons.
- **A better Layout mode** (29 Dec): lines show what a box lines up with while you drag it, and buttons put a box in the middle of the screen or on its mirror side. Boxes can be shown by group (frames, bars, combat, windows), all of them are in one list with a search, and the game behind them is darkened as much as you like.
- **Pick a frame on the screen** (29 Dec), straight from the Layout bar: click any frame of the game or of another addon and it gets a box to move it by.
- **Spoken alerts** (29 Dec): every sound setting can say something instead, in the game's own voice: twelve ready phrases ("Interrupt", "Dispel", "Move"), or any words you type into the sound picker. The voice, its speed and its volume are the ones of the game's Text to Speech options.
- **Colours for every pair of eyes** (29 Dec): Appearance > Colours > Colour vision changes the colours of friend and foe, good and bad, and of magic, curse, disease and poison to ones you can tell apart when red and green, or blue and green, look alike to you. High contrast makes panels black, lines white and small texts brighter in every theme. The setup asks for the first one.

- **Your other addons on the info bar** (29 Dec): texts that addons offer for such bars (LibDataBroker) can stand among Vortex's own, under Info bar > Shows.
- **Price history** (29 Dec): Victonator keeps thirty days of prices for what is on your shopping lists and what you look up, as small bars beside the auction house. Lists exported from Auctionator can be read.
- **For addon authors** (29 Dec): the plugin interface 1.3 has Vortex's own controls, its look for any window, blocks for the info bar, themes, prices and scrolling text. Guide and a sample are in the project.

### Changed
- The Layout page has four tabs: Layout mode, Frames, Blizzard windows, Layout profiles.
- Auction undercut moved from Automation to Victonator and is on for new users: the price is set just under the lowest offer when you sell, and you still press Post. Your own choice is kept.
- Group Frames: texts, status icons and the raid marker bar share a tab.

### Fixed
- **A setting found by the search was not always in view** (30 Dec): the page opened at the top when that tab had not been open before.
- **The setup's picture of your own places** (30 Dec) shows the second chat window and the minimap in its shape, where they stand.
- **Escape left Layout mode only with the pointer on a box** (29 Dec), and opened the game menu otherwise.
- **Raid frames in the middle stood off centre** (29 Dec) when fewer than eight groups were there: they are centred on the groups that have somebody in them.
- **The Vortex button stood away from a square minimap** (29 Dec): it follows the sides of the map now.

## 2.8.0 (29 Dec 2026)

### New
- **Icons with depth** (29 Dec): 149 icons are drawn as solid things in their own materials: gold trophies, ruby gems, leather bags, steel gears. Arrows, check marks and the icons on buttons stay in your theme's colour, and so does an icon whose colour says something (green: fine, red: wrong). Appearance > Icon look also offers 3D in your theme's colour and the flat lines of before. The setup asks for it too.
- **Twelve icon sets for the menu row** (29 Dec): 3D in colour, in your theme's or class colour, gold, silver, embers, frost, fel, arcane, blood, or flat, under Skins > Menu row. The buttons can wear any of the 44 icon borders, and their background can be faded out.
- **A new Vortex Font** (29 Dec), clearer in small sizes and calmer in long numbers, for every text of the interface. The one before it is still there: "Vortex Classic" in every font list.

### Changed
- Icons in the settings window, on Home and in the setup are larger.
- Layout mode puts the settings window away when it opens, however it was opened.

### Fixed
- **The hint on a Layout box showed "\n"** (29 Dec) in the middle of its words, in every language.
- **A chat tab's name ended in dots** (29 Dec) in a font that is wider than the game's.

## 2.7.0 (29 Dec 2026)

### New
- **A collection of 34 icon borders** (29 Dec) for action buttons, cooldowns, buffs and the spell history: black (bevel, onyx, double, corners, iron), your class colour (line, glow, bevel, double, corners, neon, studs, rope), Vortex (blades, crystal, storm, and three in your theme's colour), Phoenix (red flames, burning rock, wings), metal (steel, silver, gold, royal gold, bronze) and the elements (frost, fel, void, arcane, blood, grove, holy). The plain lines, and no border at all, are still there. The picker shows each one around your own spells.
- **Effects: off, subtle or full** (29 Dec): one switch on Appearance > Glows and effects says how much may move. Glows are the game's own animations now, so nothing of Vortex runs while they play, and there are three new ones: comet, shimmer and ring.
- **A flame around the action bars, the minimap and the cast bar** (29 Dec), in your theme's colour (blue in Vortex, red in Phoenix), your class colour, or a fire of its own: Vortex blue, Phoenix red, fel green, arcane violet, holy gold. At "subtle" it rests in a fight; each of the three has a switch of its own.
- **The minimap is a square in your theme's colour** (29 Dec) unless you picked a shape yourself. Round is still there under Minimap > Map shape.

### Fixed
- **Escape in the font picker closed the whole settings window** (29 Dec): it closes the picker now, and you can type a name as soon as a list of fonts, textures, sounds or borders opens.
- **A tooltip stayed on the screen after a click on another tab** (29 Dec).
- **An action bar with nothing on it stood on the screen as an empty box** (29 Dec) when it has a background or a border: both, and its flames, come with the first spell now, and while you drag one.
- **"Default" meant two things in the font pickers** (29 Dec): where a setting starts with a font of its own, the empty choice is called "Follow Appearance" now, which is what it does.

## 2.6.0 (29 Dec 2026)

### New
- **Vortex Scrolling Text** (29 Dec): Combat Text has its new name. Its own tabs come first (General, Areas, Events, Fonts and crits, Triggers) and the game's own floating numbers are the last one. The setup offers it among the features.
- **Any font for scrolling text** (29 Dec): the normal font is picked from every font Vortex ships and every font another addon brings, where it was a list of six. Crits can have a face, an outline and an opacity of their own, each area can have its own face, and so can each event. A line takes the event's face first, then the crit face, then its area's, then the normal font.
- **Fifteen faces made for scrolling text** (29 Dec), in the font picker's new group "Combat text": comic (Bangers, Luckiest Guy, Chewy, Lilita One), brush and script (Permanent Marker, Kaushan Script, Shojumaru), Greek-styled (Caesar Dressing), uncial and blackletter (Uncial Antiqua, New Rocker, Pirata One), racing and techno (Racing Sans One, Fugaz One, Audiowide, Bungee). All are free-licensed and each ships with its licence text; any other font addon you have installed shows in the same picker.
- **Number format** (29 Dec): scrolling numbers as the game gives them (31044), short (31.0K, with 0 to 2 decimals), grouped (31,044) or in East Asian units. Hidden amounts in dungeons and raids are written the same way.
- **A sample on every event** (29 Dec): each row of the Events tab shows its line as it will look, in its words, colour and face, and follows what you change behind its cog. "All on" and "All off" switch every event at once. A trigger's message shows as it will read.
- **Layout mode shows what the game places** (29 Dec): the minimap, the chat, the quest list, the menu and bag bar and every other part of the game's own Edit Mode stand as dimmed boxes where they are. They cannot be dragged there; a click, and a new button on the Layout bar, lead to the game's Edit Mode. A switch on the Layout page turns the dimmed boxes off.
- **The same width or height as another frame** (29 Dec): the cog on a Layout box has "Same width as" and "Same height as" for unit frames, cast bars, scrolling text areas, meter windows and encounter bars. Pick a frame and the setting is written once, so the two line up.
- **Quick settings on more Layout boxes** (29 Dec): scrolling text areas (width, height, text size, time on screen), party and raid frames (width and height of a frame), damage meter windows (width, rows, row height) and the three stacks of encounter bars.
- **Chat bar and minimap buttons anywhere** (29 Dec): the chat bar has a third place, "Anywhere", and the minimap's button bin a third style, "Bar anywhere". Each is then a box of its own in Layout mode.

### Fixed
- **An empty damage meter flashed up under the mouse** (29 Dec): a window with nothing to show came up whenever the pointer crossed its place. It appears now when the pointer rests on it for a moment, and is gone again when the pointer has left.
- **The About page counted 89 fonts** (29 Dec): Vortex ships 127 now, in 61 families, and says so.
- **A font picked for the first time did not show** (29 Dec): the game reads a font file only when a text that asks for it is next drawn, and a wish that waited won over any font set in between. A newly picked font showed late or not at all, and the font picker drew its samples in the fonts of other cards. Vortex now has the game read a font first and puts it on a text only when it is there, everywhere it sets one; a card in the picker shows its sample when its font has come.
- **The font picker listed a "Font" and a "Condensed"** (29 Dec): they are called Vortex Font and Roboto Condensed, as they are.
- **Sample numbers lay on each other** (29 Dec): "Show sample numbers" sent every line in the same instant, and the settings window stayed closed afterwards. The lines come one after the other now, and the window is back when the last one has gone. And in a fight too: a line that starts moves the ones before it on, so lines that come fast no longer lie on each other.
- **"No bugs caught" was cut off** (29 Dec) in the bug list, in the middle of its second sentence.

## 2.5.0 (28 Dec 2026)

### New
- **Copy for Raidbots** (28 Dec): the Sim page has a button, and the chat has `/vortex simc`, that show your character as the same text the SimulationCraft addon writes: its header, your talents with the saved loadouts, every item with its name and item level, the gear in your bags, bank and warband bank, the Great Vault's choices, the currencies and achievements of the upgrade system, and the checksum. Paste it at raidbots.com or into the SimulationCraft program; no app is needed. `/simc` answers too while that addon is not installed, item links typed after the command are added, and `nobags` leaves the bags out. Two switches on the page do the same for the bags and add the loadouts of your other specs.
- **Rotation** (28 Dec): on the Sim page you choose how a sim plays your character: SimulationCraft's own priority list, the game's Assisted Highlight, its Single-Button Assistant, or an action list of your own (a file named `rotation.simc` in the Vortex app's data folder). A new mode, Rotation cost, sims the game's two rotation helps beside the best play and shows what they cost you in percent. This part needs the Vortex app 1.3.0.

### Changed
- **A sim result names its SimulationCraft** (28 Dec): the build that made it and the game version that build is made for, with a warning when it is older than the game (results of the Vortex app 1.3.0 and later).

### Fixed
- **Healers were simmed as healers** (28 Dec): Vortex wrote `role=heal` for them, so SimulationCraft measured healing. It writes what the SimulationCraft addon writes now: a healer is simmed for damage, as on Raidbots.

## 2.4.1 (28 Dec 2026)

### Changed
- **Boss abilities from the game's journal** (28 Dec): whose an ability is (tank, healer, damage dealer) and what is deadly comes from the marks the game's own journal sets beside it, read for the dungeon or raid you are in. Encounters > Boss modules shows those marks after each ability, and what the journal calls deadly is emphasised on the bars unless you choose otherwise. "Hide abilities for other roles" follows the same marks, damage dealers included.

### Fixed
- **Boss data from other addons** (28 Dec): Vortex no longer ships a table of boss abilities made from BigWigs and LittleWigs files. Their work is theirs; the game's journal is the source now.
- **Boss modules had no bosses** (28 Dec) for many raids and dungeons: the list under Encounters > Boss modules stayed empty when the game's journal had another instance open.
- **What's new came up again** (28 Dec) after a small fix release with the news you had already read. It shows once per version line now (2.4, not again for 2.4.1).
- **The CurseForge and Wago links** (28 Dec) on the About page led to pages that are not Vortex UI's. They name its own new pages now, which open to everyone once the first files are up there.

## 2.4.0 (28 Dec 2026)

### New
- **The minimap without the gold** (28 Dec): the bar with the zone and the clock is one quiet dark bar, and tracking, calendar, the addon count and the zoom buttons are flat tiles that take your accent under the pointer. The calendar shows today's date, new mail is an envelope in your accent, and a round map has Vortex's fine ring alone. On WoW Forever the sun and the moon lose their gold frame. Clicks, menus and tooltips stay the game's. Minimap > Vortex look for bar and buttons switches it off, and the setup asks as well.
- **Help bubbles in Vortex's look** (28 Dec): the game's yellow hint boxes ("You can now choose …") are dark panels with a line and an arrow in your accent (Skins > Help bubbles).

### Changed
- **Vortex's minimap button** (28 Dec) is a dark disc with a fine rim, no longer in a gold ring.
- **Resting** (28 Dec) is a small moon over your frame, where "Zzz" stood.

### Fixed
- **Searching a setting by its name** (28 Dec) listed it far down, behind every setting that only mentions one of the words. It leads the list now.
- **A round minimap** (28 Dec) showed the game's bronze ring under Vortex's own.
- **Two settings of the damage meter** (28 Dec) shared the name "Window background". The one that lets the world through is "Background opacity" now.

## 2.3.0 (28 Dec 2026)

### New
- **The quest list in Vortex's look** (28 Dec): calm headings instead of the gold ones, small round buttons in grey, white titles, and colour only where it says something: the quest you follow and every count wear your accent, "Ready for turn-in" is green, and a quest that is easier or harder than your level keeps its colour. A soft shade behind it keeps the words readable over snow and sand. The game still runs the list; Quests > Tracker switches the look off.
- **An empty damage meter is out of the way** (28 Dec): a window with nothing to show stays out of sight between fights, until you point at its place or the first fight fills it (Damage Meter > Hide empty windows). Its background lets the world through; how much is a setting.
- **A quiet chat** (28 Dec): when the lines have faded, the window's background goes with them. A new line, the pointer or typing brings both back.

### Changed
- **The menu row and the bags** (28 Dec) wear Vortex's look from the start: flat tiles with clear pictures. On WoW Forever the gold frames around both rows are gone, and the key ring, the legacy and the profession button match.
- **The buttons beside the chat** (28 Dec: friends, channels, voice, menu) are quiet tiles as well, no longer yellow.
- **Keys on the action buttons** (28 Dec) are shorter and always fit: `s1` for Shift-1, `cF` for Ctrl-F, `sM4` for Shift and mouse button 4. A slot with nothing in it shows no key, until you drag something or set keys.
- **Chat in Vortex's letters** (28 Dec), at the size of each window. Chat > Restyle chat text takes it back.
- **The setup shows the new quest list** (28 Dec), with and without Vortex's look.

### Fixed
- **Long key names** (28 Dec) ran out of their button and over the one beside it.
- **The menu row on WoW Forever** (28 Dec) left the profession and the legacy button in the game's look, and the guild button its emblem.
- **The quest list** (28 Dec) could put a title on its first line when Vortex's look was switched on.

## 2.2.0 (28 Dec 2026)

### New
- **Layouts for Damage, Tank and Healer** (28 Dec): the action bars are one block at the bottom, the side bars a block on each side of it. Cooldowns, cast bar, player and target stand together under your character, and nothing covers it. Healers have the group right there, tanks have the group and the bosses beside the frames, everyone else at the edges. Pick one in the setup or under General > Display > Layout. Your own layout stays until you do.
- **A new setup in a window of its own** (28 Dec): build your interface part by part, or take everything from Vortex with one click. Action bars, unit frames, nameplates, bags, chat and ten more each have a page with the real thing, large and live. Open it with `/vortex install`.
- **Your choice for every part** (28 Dec): Vortex's own, the game's in Vortex's look, or left to the game, with the settings that matter beside it. Whole features have a page of switches.
- **The right size for your screen** (28 Dec): Automatic works out a sharp, readable size with room for everything, Smallest recommended gives the most room, or pick your own. A picture of your screen shows the result. Also under General > Display.
- **Tell it what you play** (28 Dec): your role and dungeons, raids, PvP or quests decide where things stand and which helpers are on. Each role shows its layout as a small picture.
- **The layout follows your screen** (28 Dec): a new resolution or size, and Vortex's frames find their places again by themselves (General > Display > Layout fit: Automatic).

### Changed
- **The setup stays until you finish** (28 Dec): after a reload, a fight or a crash it goes on at the same page, and "Cancel setup" puts back everything it changed.
- **A bar with nothing on it is hidden** (28 Dec), also when it shows its empty slots. It is there as soon as you drag something.
- **Resetting a frame** (28 Dec) in Layout mode puts it at its place in the layout you chose.
- **The bags open over the damage meter** (28 Dec), not on it.

### Fixed
- **Stats on the screen** (28 Dec) stood on the party frames by default. They are above the chat now, unless you moved them.
- **The loot feed** (28 Dec) touched the cooldown icons on small screens.
- **The damage meter's clock** (28 Dec) lay on the word beside it in narrow windows.

## 2.1.1 (28 Dec 2026)

### New
- **`/vortex` finds things** (27 Dec): `/vortex appearance` opens that page, `/vortex raid health` shows every setting about it.

### Changed
- **A new theme, colour or font without a hitch** (27 Dec): what you look at changes at once, and the parts of Vortex follow one after the other within a moment instead of all in one long frame.
- **Smoother background work** (27 Dec): the bags get ready and the settings search is read in smaller pieces, and opening the settings no longer counts all of them first.
- **Raid and party frames** (27 Dec) take a new look a few players per frame, whoever you see first.

### Fixed
- **Cast bars under unit frames** (27 Dec) were placed nine times over for every change of the unit frames. Now it is once, and only the one that changed.

## 2.1.0 (27 Dec 2026)

### New
- **Up to five meter windows** (27 Dec): one for damage, one for healing, one for kicks, whatever you like. "New window" and "Close this window" are in each window's own menu (the cog), and the preset "Everything" opens damage, healing, kicks and dispels at once.
- **Meter windows you can grab** (27 Dec): drag one by its header, size it at its lower right corner. Each can have a size of its own.
- **Spec icons in Vortex's own style** (27 Dec): a badge for each of the 40 specs, drawn for every size from 12 pixels up, in the class colour. Pick "Vortex" under General > Spec icons, or for the damage meter alone. The game's icons in 15 looks are still there.
- **One button for all your addons** (27 Dec): the button on the minimap now also gathers buttons other addons made in their own way, shows them all in Vortex's look, and stands in the corner you choose (Minimap > Buttons).
- **See what made the game stutter** (27 Dec): Vortex times everything it does. `/vortex perf`, or Help and errors > Diagnostics, says who it was, where, when and why: Vortex UI, another addon, a loading screen or the game itself.

### Changed
- **Faster login and no hitches** (27 Dec): the game's windows are dressed a few at a time after the loading screen, which was half a second in one go. Long settings pages build up while you look at them, and the settings window opens faster.
- **Settings follow your hand** (27 Dec): a new colour, corner or font is drawn on what you see first and on the rest right after, one unit frame changes without the others, and a slider that moves a lot never holds the game up.
- **Less work while you play** (27 Dec): the action bars are laid out again only when a slot was really filled or emptied.

### Fixed
- **The game could close when you switched off the look of the world map** (27 Dec, Skins). The search box of the map got its own font back, and the game went round in circles until it gave up. Found by trying every setting in the running game.
- **The list of kicks in Mythic+** (27 Dec) gave an error for each player when you turned it on in a group.

## 2.0.0 (27 Dec 2026)

### New
- **Battle resurrections and Bloodlust on the screen** (27 Dec, Retail): how many resurrections the group has left and when the next comes, and whether Bloodlust is ready, running or how long you must wait. In fights too, for every class.
- **Alerts in one place** (27 Dec): who just died, a whisper, armor about to break, a fight that begins or ends. Each with its own sound if you like.
- **Your stats, live** (27 Dec): critical strike, haste, mastery and more as a small list, each in its own colour.
- **A cursor that tells you more** (27 Dec): the global cooldown runs around the ring, your cast on a second one, with a dot, a trail of light, three widths and your colours.
- **A crosshair** (27 Dec) in four shapes, so you always see where you stand.
- **A skyriding bar** (27 Dec, Retail): vigor, speed, Second Wind and Whirling Surge.
- **Dungeon teleports** (27 Dec, Retail): this season's dungeons in one window, a click takes you there. `/vortex tp` opens it.
- **A summary after every key** (27 Dec, Retail): time, chests and rating, and for each player damage, healing, kicks, deaths and the item received.
- **Your profile is backed up every day** (27 Dec), the last seven days, and comes back with two clicks (Profiles).
- **Number keys in dialogs** (27 Dec): 1 to 9 pick a quest, a reward or an answer, Space accepts. In the Vortex gossip and quest windows.
- **Small things** (27 Dec): containers open by themselves, a hearth macro with a different toy each time, experience per hour and time to the next level on the data bar, chat bubbles in your style.
- **More than fifty new icons** (27 Dec): every section of the settings has one that says what it is about.
- **A grey setting says why** (26 Dec): point at it and it names the switch that frees it.
- **A reminder for talent points you have not spent** (26 Dec), beside the ones for flask, food and buffs. Switch it off under Cooldown Manager > Reminders.

### Changed
- **Every settings page gone over** (26 Dec): each setting stands once and where you look for it. Test buttons and "move frames" rows that said the same as the buttons above the sample are gone, all macros are on one tab, and the data bar starts with what it shows.
- **Values you can read** (26 Dec): scales and opacity in percent, and a slider at zero says Off, Any or Auto where zero is not an amount.
- **Class, power and cast colours with their names** (26 Dec) beside them, all in one list.
- **"Layout mode" on a page picks what you are editing** (26 Dec), and shows only where there is something to move.
- **The first setup shows your real frames and spells** (26 Dec) while you choose, instead of plain blocks.
- **Combat Text** (26 Dec) keeps the game's numbers and Vortex's numbers apart; the tabs for Vortex's say so and turn them on.
- **Phoenix UI is now Vortex UI** (26 Dec), VUI for short: a new name, a new logo and a look of its own, bright aqua over deep violet. The Phoenix theme stays, one click on the Home page.
- **Your settings come along** (26 Dec) at the first login, with profiles, places and share codes. The small Phoenix_UI folder in the download is only there for that; the old settings file is copied, not changed.
- **`/vortex` or `/vui`** (26 Dec) opens the settings; `/pui` still works.
- **A new menu for the settings** (26 Dec): eight entries instead of a long list: Home, Layout, Frames, Bars and cooldowns, Combat, Windows, Helpers, Look and profiles. A click opens one and folds the other.
- **The same tabs in the same order** (26 Dec) on the big pages: Size and place, Look, Text, what only that page has, More. Unit Frames, one very long page until now, has six tabs.
- **Simple first** (26 Dec): the settings start with what most players use. The end of a page says how many more it has, and one click shows them. Nothing was removed. Your own choice, if you made one, stays.
- **Home asks what you want to change** (26 Dec): move something, colours, bigger texts, party and raid, copy or share a setup, run the setup again.

### Fixed
- **"This week" on the Home page and the window for something shared with you** (26 Dec) change their colours with the theme. They kept those of the theme before.
- **Buffs and debuffs on your target, focus, boss, party and raid frames** (25 Dec): in the real game they did not show at all since the day before, and the bug window got an error each time such a frame came up. Found by looking at the game itself; they show again.
- **Seven errors at login** (25 Dec) are gone: the window of the game's shop, which no addon may touch, and pages of text (a letter, a book, a quest) whose headings have no font of their own. Those windows wear the Vortex look in full again, switching the look off gives a letter its own font back, and Shift-drag moves the game's windows again.
- **Search in the settings** (25 Dec): the results stand alone. In the game the title, the tabs and the sample of the page that was open showed through them, and a result's name ran into the line under it.
- **"/vortex report full"** (25 Dec) works right after a login. Until the settings had been open once it said it was checking and did nothing.
- **Combat Text, power gains** (25 Dec): the row for an Evoker's Essence is called Essence, not ESSENCE.
- **The sample of the main tanks** (25 Dec) in the settings shows one more tank while "Every tank" is on.
- **The away screen** (25 Dec) goes at any key, as it says, and when the mouse moves. It stayed over the settings and Layout mode until your character moved or you clicked on it.
- **The two handles under a sample in the settings** (25 Dec) stay in the corner of the sample's box. Beside a small sample they stood in the middle of nothing.
- **Settings pages open faster and take less memory** (26 Dec): a page makes the settings of a tab when you open that tab. Nameplates, Group Frames, Action Bars, Cast Bars and Buffs & Debuffs make less than half of what they did.
- **Buff and debuff rows** (26 Dec) of a frame are made over several pictures, so a new target or the first pull after a login does not hold the game up.
- **The first `/vortex` after a login or a reload** (26 Dec) opens the settings. It built the window and closed it again in the same moment, so you had to type it twice; the minimap button did the same.
- **Keys while the settings are open** (25 Dec): on a page with a key to bind (Action Bars > Extra bars, the damage meter's keys, the Layout page) Enter did not open the chat and no key reached the game, until you left that page. Layout mode did the same until the pointer had been on a box. A key is taken now only while you are binding one, and in Layout mode only while the pointer is on a box. Found in the game itself.
- **Unusable tint on the action bars** (25 Dec): switched on, it is the grey its colour box shows. It was the game's own grey until you picked a colour, so the switch alone did nothing.
- **Action Bars > Extra bars** (25 Dec) no longer shows a bar above settings that are not about a bar: the extra button, the vehicle exit, the game menu, the bags, the item bar and the ring.
- **Undo after changing the profile** (24 Dec) no longer writes a value of the last profile into the new one.
- **Many enemies at once** (24 Dec): their buff and debuff icons are made over a few pictures instead of all in one, so a large pull no longer makes the game stutter.
- **The game's windows in the Vortex look** (24 Dec): on some characters one window without a font stopped the whole look, and every window kept the game's own. One that fails no longer stops the others.
- **Settings of boss, arena and small frames** (24 Dec): "Settings" on their box in Layout mode opens their own tab. It opened the player's.
- **Notes in the settings** (24 Dec) show only when they are true. Some told you about Edit Mode or a missing folder when nothing was wrong. If quest places are switched off in the AddOns list, one button turns them on again.
- **Heals past full health** (24 Dec) on unit frames are visible again: they were cut off at the frame's edge.
- **Rows in the Cooldown Manager settings** (24 Dec): the number of rows counts for Utility and tracked buffs too, once you choose to hide extra icons.
- **Arena frames** (24 Dec): the colour you pick for your focus is the one you see. The time on diminishing returns and on totems stands where you put it.
- **The bug window** (24 Dec): the line at the bottom no longer runs under "Export", and the picked report can be read.
- **The colour of keys on the action bars** (24 Dec): the one you pick stays. The game wrote its own grey or red over it each time it looked at the range.
- **A text's colour set back to its default** (24 Dec) is back at once, not after a reload.
- **Cast bars** (24 Dec): the name of the spell's target takes the colour you pick. Without one it wears its class colour.
- **Size and move handles under a sample** (24 Dec) are there from the start. They came only after you had changed a setting.
- **Rows that do nothing just now** (24 Dec) are grey: border and shadow size with a border style that has no use for them, the font of a text that shows nothing, a fixed colour while another way of colouring is picked.
- **Tabs that count for every element** (24 Dec) say so, instead of offering "Edit all" and "Copy settings from…" for something that is the same for all. Weapon enchants and private auras no longer vanish from their tab while you have Debuffs picked.
- **Boss warnings** (24 Dec): two at once stand in rows of their own, each with its icon right beside the words.
- **Damage meter** (24 Dec): the colours you pick for names and values are the ones you see.
- **Time and stacks on buff and debuff icons** (24 Dec): the time stands where you put it, and the number of stacks keeps clear of it. "2" and "2" no longer read as 22.
- **Glow on an aura icon** (24 Dec) goes when you switch it off, not at the next reload.
- **Dragging a slider in the settings** (24 Dec) runs smoother: a sample that has to shrink repaints itself, not everything Vortex has on the screen.
- **Raid marker bar** (24 Dec): the signs for "clear" and "ready check" are sharp at every size.
- **Reminders in Mythic+** (24 Dec): between two pulls they no longer ask for a flask or food you have. The game keeps your buffs to itself in a run, so Vortex says nothing instead of guessing.
- **The bar of your specialization** (24 Dec): Ironfur, Ignore Pain, Sweeping Strikes, Soul Fragments and Ebon Might run on in fights.
- **Boss frames** (24 Dec): a raid marker no longer lies on the cast bar of the boss above. A boss's second power bar lies along the bottom of its health, not under the cast bar.
- **Paladin blessings** (24 Dec): the window follows in fights, with the picture and the time of the blessing that lasts longest.
- **The sample nameplate in the settings** (24 Dec) shows every change at once. It kept its old size and colours until you switched between enemy and friendly plates.
- **Icons on a nameplate** (24 Dec): debuffs no longer lie on the name. The raid marker, the elite and quest signs, the arrows of your target and an enemy's buffs stand side by side, not on top of each other.
- **Four signs you never saw** (24 Dec): the red glow around whoever has aggro, the glow around your target's nameplate, the one on important casts and the marks of a ready check were switched on and stayed invisible. You see them now. On your target frame the red glow shows when it turns to you, or when it leaves you if you are the tank. While you are alone it stays dark.
- **Shadows and glows with round corners** (24 Dec): they go around a rounded frame without a gap at its corners. The Vivid theme and the "Glow" border show what they were meant to look like.
- **Clicks on icons of the raid frames** (24 Dec): a click or a mouseover heal on a buff or debuff icon reaches the player under it.
- **Icons on party and raid frames** (24 Dec): size, number and place change at once, not after a reload, and the six aura indicators follow the fight.
- **A big defensive over the debuffs** (24 Dec): role and defensive stand above the debuffs now, and your own spells on the right. Nothing on a party or raid button covers anything else.
- **Borders after changing the UI scale** (24 Dec): square ones kept their old thickness until a reload.
- **Item slots in the character and inspect windows** (24 Dec): one fine border around each piece. The game's own square one showed behind it.
- **The arrow that folds a section of the settings** (24 Dec) takes a click itself now, not only the title beside it.
- **Group Frames settings** (24 Dec): the sample group was drawn behind the window, so its page showed an empty space. You see your group now while you change it. The arena sample no longer runs over the buttons above it, and every sample stands in the middle of its light.
- **Names in other alphabets** (24 Dec): a Russian, Korean or Chinese name is written out on frames, nameplates, cast bars, meters, keystones, tooltips, friends and mail, whatever font you picked.
- **Item level numbers** (24 Dec): blue and purple ones are brighter, so you can read them on a busy icon.
- **Thin lines** (24 Dec) in Vortex's windows are one pixel everywhere. Some were two, by where they fell on the screen.
- **Two tabs lit at once** (24 Dec): in Dungeons & Raids, friends, mail and other windows of the game, the tab you left stayed lit beside the new one. One tab is lit now, and all of a window's tabs have one text size.
- **The leader's score over the dungeon's name** (24 Dec) in the group finder: it has its own place on the last line.
- **An x on the word Close** (24 Dec) in the game's Settings window, and greyed-out buttons that shone in your accent.
- **Switching a window's look off** (24 Dec) brings back every piece of the game's own at once. Some borders stayed away until a reload.
- **Moving the PvP page** (24 Dec): Shift+drag on it moves the whole window instead of pulling the page out of it.
- **Cash-on-delivery mail** (24 Dec): the red mark stands on the right letters when you turn the page of the inbox.
- **Blank icons on action bars, buffs, cooldowns and the character window** (23 Dec): the last build cut the game's icons to round corners in a way the game answers with an empty or tiny picture. Every icon shows again, rounded.
- **White boxes around buffs and lines twice as thick** (23 Dec): buffs have no white frame, and a line is exactly one pixel at every UI scale.
- **Cooldown rows over the action bars** (23 Dec): if your Edit Mode layout has the cooldown rows where Vortex's bars are, they stand above the bars instead of on top of them.
- **Group Finder filters** (23 Dec): "Mythic+" no longer lies over the next heading.
- **Three settings that did nothing** (23 Dec): "Who pinged" on the minimap, the Banner style of reminders and the dividers of the data bar work now.
- **Raid and party frames** (23 Dec): names stand at one height with or without a power bar, and ready checks, summons and phases have their own line under them. The crown of an elite target no longer lies on its cast bar.
- **Texts on top of each other** (23 Dec) in Vortex's own calendar, reputation, friends, achievements, collections and Adventure Guide windows.
- **Debuff borders** (23 Dec): the coloured border follows the round corners instead of stopping before them.
- **Very round corners** (23 Dec): pictures and bars are cut to the same corner as their outline, up to the roundest setting.
- **Shared looks** (23 Dec): a friend's Moonlight or Crimson arrives exactly as they wear it.
- **Damage meter "Reset" and "..."** (23 Dec) are icons with a tooltip now, so long mode names have room.
- **Frames no longer lie on top of each other on a new install** (23 Dec): the focus cast bar over your own frame, the target's debuffs over the action bars and the damage meter, and levels over buffs. Checked with every frame shown, from the smallest screens up.
- **White boxes** (23 Dec): chat windows, bag slots and two small lists had a hard white border, and dead or offline players a white bar. Both were colours that did not exist.
- **Damage meter title** (23 Dec): it stayed orange when you picked another theme.
- **Bag window** (23 Dec): it opens clear of the damage meter and of bars 4 and 5.
- **Reminder labels** (23 Dec): "Weapon oil or stone" and its neighbours ran into each other. Each label keeps under its own icon now.
- **Raid status icons** (23 Dec): ready checks, summons and phases sit under the player's name instead of covering it.
- **No more pixelated corners and icons** (23 Dec): rounded corners, switches, slider knobs and small icons were squeezed out of larger pictures, and the game drops pixels when it does that. Each one is now drawn for its exact size on your screen, at any resolution and UI scale.
- **Slider knobs** (23 Dec): the track was painted over the knob.
- **Layout mode's toolbar** (23 Dec): Redo and "Show hidden frames" sat on top of each other. The boxes over your frames are now see-through glass, so you can see what you are moving.
- **Hard white lines** (23 Dec): the ones under page titles and between the setup's rows are soft hairlines now.
- **Finish in the setup** (23 Dec): the game blocked the reload after the new settings were written. Vortex now always asks for one more click: at the end of the setup, after picking modules, in General > Display and when you turn Vortex off.
- **Cut-off names in the settings** (23 Dec): a setting whose name or choices do not fit in half a line now gets the whole line, so nothing ends in "…". The Fonts, Textures and Glows pages have a section per module with short names.
- **Bars 4 and 5 and the second meter** (23 Dec): they stand a little higher, clear of the game's bags.
- **Layout mode** (23 Dec): small boxes show only their name instead of a name and a cut-off position.
- **Import: Merge or Replace** (23 Dec): the choice stood outside the window, so it could not be changed.
- **Sending bug reports to a player** (23 Dec): long lists lost parts on the way, because the game takes only about one message a second.
- **The setup's texts and buttons** (23 Dec): the scale step no longer writes over its own buttons, every explanation has the room it needs, and no button is cut short in the longer languages.
- **Two looks that lied** (23 Dec): "Clean" promised cool blue and "Vivid" violet, but both stayed orange. They now wear their colours.
- **General and Combat Text pages** (22 Dec): their title and description are back, and their Reset button is in the corner instead of over the sidebar.
- **Features that stayed off after a login** (22 Dec): parts of 16 modules only started after you touched a setting or changed zone. Now they start with the game: the vehicle exit button, the threat window, minimap, tooltip, quest, bag, chat and cooldown extras among them.
- **Two damage meters** (22 Dec): the game's own meter no longer comes back beside Vortex's at every login.
- **Exporting a profile** (22 Dec): an export or a profile copy no longer disturbs the settings in use (Home could raise an error afterwards).
- **Empty button boxes gone from the middle of the screen** (22 Dec): action bars 6 to 8 that you use in the game's own settings now come over to Vortex, instead of staying behind as rows of empty boxes.
- **Damage meter clock and rates** (22 Dec): a fight the game left open over a logout no longer shows a clock of days and "(0.0)" beside every name.
- **Short key names from the first login** (22 Dec): action buttons show S-M4 instead of a cut "s-Mi..." right after logging in, not only after a reload.
- **Settings window errors** (22 Dec): opening a search result whose setting is hidden, and changing the UI scale while the window is open, no longer raise an error.
- **Casts on me** (22 Dec): the number of bars starts at 4 on a new profile (it was empty).
- **The Home button opens Vortex's Layout mode** (22 Dec): it opened Blizzard's Edit Mode, which cannot move a Vortex frame.
- **Vortex no longer damages the game's own interface** (6 Dec): the world map and quest log are no longer covered by a backdrop; talent borders keep their colours; the calendar, premade group finder and currency tab are no longer overlapped by Vortex additions; the objective tracker, Blizzard's fonts, the tooltip fonts, the micro menu and the minimap stay as the game draws them unless you turn Vortex's restyle on; Blizzard nameplates no longer show through under Vortex's; totems show in combat; the player cast bar can no longer disappear; turning a Vortex unit frame or action bar off gives Blizzard's back; settings Vortex changes (damage meter, boss timeline, cooldown text) are restored exactly.

The versions before 2.0.0, when this was Phoenix UI, are on the [website](https://vq8s.com/vortex-ui/changelog).
