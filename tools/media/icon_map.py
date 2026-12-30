"""Vortex icon names -> Phosphor duotone glyphs (tools/media/phosphor/<glyph>-duotone.svg).
Order is the atlas order; append new icons at the end so existing indices stay stable."""
ICONS = [
    # navigation: pages and modules
    ("home", "house"), ("general", "palette"), ("skins", "paint-brush"), ("actionbars", "squares-four"),
    ("unitframes", "user-square"), ("groupframes", "users-three"), ("castbars", "hourglass-medium"),
    ("auras", "sparkle"), ("nameplates", "identification-badge"), ("tooltip", "chat-centered-text"),
    ("itemlevel", "shield-star"), ("minimap", "compass"), ("datatexts", "chart-bar"), ("cooldowntext", "timer"),
    ("combattext", "text-aa"), ("damagemeter", "chart-bar-horizontal"), ("spellhistory", "clock-counter-clockwise"),
    ("pvp", "sword"), ("chat", "chat-circle-dots"), ("afk", "moon-stars"), ("quality", "magic-wand"),
    ("automation", "robot"), ("mythicplus", "key"), ("profiles", "user-switch"), ("about", "info"),
    # sidebar categories
    ("cat-combat", "crosshair"), ("cat-utility", "wrench"), ("cat-vortex", "fire"),
    # actions and controls
    ("search", "magnifying-glass"), ("close", "x"), ("reload", "arrow-clockwise"), ("editmode", "arrows-out-cardinal"),
    ("check", "check"), ("chevron-right", "caret-right"), ("chevron-down", "caret-down"), ("export", "export"),
    ("import", "download-simple"), ("copy", "copy"), ("duplicate", "copy-simple"), ("add", "plus"),
    ("delete", "trash"), ("reset", "arrow-counter-clockwise"), ("rename", "pencil-simple"), ("preview", "eye"),
    ("resize", "arrow-down-right"), ("link", "link"), ("github", "github-logo"), ("web", "globe"),
    ("terminal", "terminal-window"), ("heart", "heart"), ("addon", "puzzle-piece"), ("user", "user"),
    ("spec", "swap"), ("lock", "lock-simple"), ("warning", "warning"), ("success", "check-circle"),
    ("error", "x-circle"), ("theme", "paint-bucket"),
    # data bar
    ("fps", "gauge"), ("latency", "wifi-high"), ("speed", "person-simple-run"), ("durability", "shield"),
    ("gold", "coins"), ("clock", "clock"),
    # fallback for unknown names
    ("question", "question"),
    # bugs (error catcher)
    ("bugs", "bug"), ("taint", "shield-warning"), ("upload", "cloud-arrow-up"), ("bell", "bell-ringing"),
    ("sound", "speaker-high"), ("fingerprint", "fingerprint"), ("filter", "funnel"), ("chevron-left", "caret-left"),
    # movers
    ("movers", "frame-corners"), ("grid", "grid-four"), ("snap", "magnet"), ("opacity", "circle-half"),
    ("arrow-up", "arrow-up"), ("arrow-down", "arrow-down"), ("arrow-left", "arrow-left"), ("arrow-right", "arrow-right"),
    # mythic+ timer
    ("boss", "crown-simple"), ("deaths", "skull"), ("forces", "users-four"),
    # chat
    ("keyboard", "keyboard"),
    # options: sub-option cogs, fonts page
    ("cog", "gear-six"), ("fonts", "text-aa"),
    # 2.0 Phase 2: layout groups, previews, tools
    ("hide", "eye-slash"), ("diagnostics", "pulse"), ("maps", "map-trifold"),
    ("presets", "sparkle"), ("textures", "image-square"), ("items", "backpack"), ("tracker", "timer"),
    ("test", "flask"),
    # 2.0 P2: data texts and the minimap button bin
    ("mail", "envelope-simple"), ("friends", "users"), ("guild", "users-three"), ("bin", "squares-four"),
    # 2.0 S1: encounters (boss timeline, warnings, pull and break timers)
    ("encounters", "siren"), ("break", "coffee"),
    # 2.0 S2: sim (SimulationCraft through the Vortex app)
    ("sim", "chart-line-up"),
    # 2.0 S6: settings window v2 (rail groups, apply-to-all, sound preview, style pickers, layout mode)
    ("interface", "app-window"), ("content", "compass"), ("apply-all", "arrows-left-right"), ("play", "play"),
    ("border", "bounding-box"), ("palette", "palette"), ("layout", "layout"),
    # design v4: the sidebar's module switch
    ("power", "power"),
    # a window's grow and shrink buttons (Skins)
    ("grow", "arrows-out-simple"), ("shrink", "arrows-in-simple"),
    # bags and bank: clean up, process
    ("sort", "sort-ascending"), ("process", "hammer"),
    # one meaning, one icon: sections that shared a heart, a backpack or the letters Aa, and the on-screen helpers
    ("power-bar", "drop"), ("bolt", "lightning"), ("credits", "hand-heart"), ("pet", "paw-print"),
    ("pin", "push-pin"), ("blessing", "hands-praying"), ("loot", "treasure-chest"), ("gear", "t-shirt"),
    ("recipe", "scroll"), ("train", "graduation-cap"), ("council", "gavel"), ("mount", "horse"),
    ("fish", "fish"), ("party", "confetti"), ("announce", "megaphone"), ("vendor", "storefront"),
    ("talk", "chats-circle"), ("access", "person-simple-circle"), ("log", "notebook"),
    ("sliders", "sliders-horizontal"), ("gamepad", "game-controller"), ("pull", "flag"),
    ("journal", "book-open"), ("portrait", "user-focus"), ("threat", "flame"), ("level", "trend-up"),
    ("waypoint", "navigation-arrow"), ("map-pin", "map-pin"), ("camera", "video-camera"), ("size", "ruler"),
    ("absorb", "shield-plus"), ("defensive", "shield-check"), ("dispel", "bandaids"), ("trophy", "trophy"),
    ("interrupt", "hand-palm"), ("totem", "tree"), ("ring", "circle-dashed"), ("marker", "star"),
    ("specicon", "diamond"), ("name", "identification-card"), ("spell", "magic-wand"),
    ("numbers", "number-circle-nine"), ("battleres", "first-aid-kit"), ("stats", "chart-donut"),
    ("crosshair", "crosshair-simple"), ("cursor", "cursor"), ("skyriding", "wind"), ("portal", "door-open"),
    ("backup", "archive"), ("bubble", "chat-teardrop-text"),
    ("quest", "seal-question"), ("target", "target"), ("hearth", "house-line"), ("mouse", "mouse-left-click"),
    ("window", "browser"), ("eye", "eye"), ("imbue", "fire-simple"), ("minus", "minus"),
    # layout mode: the middle of the screen, the mirror image
    ("center", "align-center-horizontal"), ("middle", "align-center-vertical"), ("mirror", "flip-horizontal"),
    # several boxes: their edges on one line, the same gap between them
    ("align-left", "align-left"), ("align-right", "align-right"), ("align-top", "align-top"), ("align-bottom", "align-bottom"),
    ("even-x", "columns"), ("even-y", "rows"),
    ("dice", "dice-five"), ("restock", "shopping-cart"),
]

# What an icon is made of in the set "in colour": name -> (body, line[, full]). full fills every closed shape of the glyph, where
# Phosphor shades only a part. A name that is not here is a control (an arrow, a check mark) and always takes the theme's colour.
MATERIALS = {
    "home": ("leather", "gold", True), "general": ("leather", "gold"), "skins": ("ember", "steel"),
    "actionbars": ("sapphire", "steel"), "unitframes": ("sapphire", "steel"), "groupframes": ("emerald", "steel"),
    "castbars": ("sapphire", "gold", True), "auras": ("gold", "gold"), "nameplates": ("paper", "steel"),
    "tooltip": ("cyan", "steel"), "itemlevel": ("sapphire", "gold"), "minimap": ("ruby", "gold"),
    "datatexts": ("amethyst", "amethyst", True), "cooldowntext": ("paper", "gold"), "combattext": ("ember", "ember"),
    "damagemeter": ("ruby", "ruby", True), "spellhistory": ("sapphire", "steel"), "pvp": ("steel", "gold", True),
    "chat": ("emerald", "steel"), "afk": ("amethyst", "gold"), "quality": ("amethyst", "gold", True),
    "automation": ("steel", "cyan"), "mythicplus": ("gold", "gold"), "profiles": ("sapphire", "gold"),
    "about": ("cyan", "steel"), "cat-combat": ("ruby", "steel"), "cat-utility": ("steel", "steel"),
    "cat-vortex": ("cyan", "cyan"), "export": ("cyan", "steel"), "import": ("cyan", "steel"), "delete": ("ruby", "steel"),
    "rename": ("gold", "leather", True), "preview": ("cyan", "steel"), "link": ("steel", "steel"),
    "github": ("grey", "steel"), "web": ("sapphire", "cyan"), "terminal": ("steel", "emerald"), "heart": ("ruby", "rose"),
    "addon": ("emerald", "emerald"), "user": ("sapphire", "steel"), "spec": ("amethyst", "gold"), "lock": ("gold", "steel"),
    "warning": ("gold", "ember"), "success": ("emerald", "steel"), "error": ("ruby", "steel"), "theme": ("ember", "steel"),
    "fps": ("emerald", "steel"), "latency": ("cyan", "cyan"), "speed": ("emerald", "emerald"),
    "durability": ("steel", "gold"), "gold": ("gold", "gold"), "clock": ("paper", "gold"), "question": ("cyan", "steel"),
    "bugs": ("ruby", "steel"), "taint": ("ruby", "gold"), "upload": ("cyan", "steel"), "bell": ("gold", "gold"),
    "sound": ("cyan", "steel"), "fingerprint": ("amethyst", "amethyst"), "filter": ("steel", "cyan"),
    "movers": ("cyan", "steel"), "grid": ("sapphire", "steel"), "snap": ("ruby", "steel"), "opacity": ("steel", "steel"),
    "boss": ("gold", "ruby"), "deaths": ("bone", "steel"), "forces": ("ruby", "steel"), "keyboard": ("steel", "steel"),
    "cog": ("steel", "steel"), "fonts": ("gold", "gold"), "hide": ("steel", "steel"), "diagnostics": ("emerald", "emerald"),
    "maps": ("emerald", "paper"), "presets": ("gold", "gold"), "textures": ("sapphire", "gold"),
    "items": ("leather", "gold"), "tracker": ("paper", "gold"), "test": ("emerald", "steel"), "mail": ("paper", "gold"),
    "friends": ("emerald", "steel"), "guild": ("sapphire", "gold"), "bin": ("sapphire", "steel"),
    "encounters": ("ruby", "steel"), "break": ("leather", "paper"), "sim": ("emerald", "steel"),
    "interface": ("sapphire", "steel"), "content": ("ruby", "gold"), "border": ("steel", "gold"),
    "palette": ("leather", "gold"), "layout": ("sapphire", "steel"), "power": ("ember", "ember"),
    "process": ("steel", "leather", True), "power-bar": ("sapphire", "cyan"), "bolt": ("gold", "gold"),
    "credits": ("rose", "gold"), "pet": ("leather", "leather"), "pin": ("ruby", "steel"), "blessing": ("paper", "gold"),
    "loot": ("leather", "gold"), "gear": ("sapphire", "gold"), "recipe": ("paper", "gold"), "train": ("sapphire", "gold"),
    "council": ("leather", "gold", True), "mount": ("leather", "gold"), "fish": ("cyan", "steel"),
    "party": ("amethyst", "gold"), "announce": ("ruby", "gold"), "vendor": ("ruby", "gold", True), "talk": ("cyan", "steel"),
    "access": ("sapphire", "steel"), "log": ("leather", "gold"), "sliders": ("cyan", "steel"), "gamepad": ("steel", "cyan"),
    "pull": ("ruby", "steel"), "journal": ("paper", "leather"), "portrait": ("sapphire", "gold"),
    "threat": ("ember", "ember"), "level": ("emerald", "emerald"), "waypoint": ("cyan", "steel"),
    "map-pin": ("ruby", "steel"), "camera": ("steel", "ruby"), "size": ("gold", "leather"), "absorb": ("gold", "gold"),
    "defensive": ("steel", "emerald"), "dispel": ("paper", "rose"), "trophy": ("gold", "gold"),
    "interrupt": ("ruby", "rose"), "totem": ("emerald", "leather"), "ring": ("gold", "gold"), "marker": ("gold", "gold"),
    "specicon": ("cyan", "cyan"), "name": ("paper", "steel"), "spell": ("amethyst", "gold", True),
    "numbers": ("sapphire", "gold"), "battleres": ("ruby", "steel"), "stats": ("amethyst", "gold"),
    "crosshair": ("ruby", "steel"), "cursor": ("steel", "steel"), "skyriding": ("cyan", "cyan"),
    "portal": ("leather", "gold"), "backup": ("leather", "gold"), "bubble": ("emerald", "steel"), "quest": ("gold", "ember"),
    "target": ("ruby", "paper", True), "hearth": ("sapphire", "gold", True), "mouse": ("steel", "steel"),
    "dice": ("ruby", "bone"), "restock": ("gold", "steel"), "window": ("sapphire", "steel"), "eye": ("emerald", "steel"), "imbue": ("ember", "gold"),
}
