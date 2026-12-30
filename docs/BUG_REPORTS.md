# Bug reports (`VortexUIBugsDB`)

Vortex UI stores the errors it catches in an account-wide SavedVariable. The **Vortex Uploader** app (Windows)
reads it and sends new reports to VQ8S.com. This file is the addon side of the shared contract (schema 1); change
it only together with the uploader and the website.

## File

`World of Warcraft\_retail_\WTF\Account\<account>\SavedVariables\Vortex_UI.lua` (the game writes it on logout and
`/reload`). The same file also holds `VortexUIDB` (settings) and, until migration, `Phoenix_UIDB`.

```lua
VortexUIBugsDB = {
    schema = 1,
    installId = "3f9a0c17be42d905",   -- random 16 hex, created once, no personal data
    session = 42,                     -- +1 on every login and /reload
    share = true,                     -- "Send error reports to the author"; the uploader skips the account when false
    sharePerf = true,                 -- "Send the performance log too"; counts only together with share
    shareNotice = 2,                  -- which wording of the chat notice was shown; it counts up when more is sent
    reports = {                       -- newest last, capped (default 500)
        {
            id = "3f9a0c17be42d905-42-1",  -- <installId>-<session>-<n>
            hash = "a1b2c3d4e5f60718",      -- 16 hex, stable across sessions and line numbers
            kind = "error",                 -- "error" | "taint" | "warning"
            message = "Interface/AddOns/Foo/Foo.lua:12: attempt to index a nil value",
            stack = "[Interface/AddOns/Foo/Foo.lua]:12: in function <...>\n...",
            locals = "self = <table> {\n ...",  -- may be ""
            count = 3, firstSeen = 1792000000, lastSeen = 1792000420, session = 42,
            addonVersion = "2.0.0", interface = 120105, build = "12.1.5.70448", locale = "enUS",
            flavor = "retail", zone = "Dornogal", combat = false,
            context = { class = "MONK", spec = 270, level = 90, group = 5, instance = "party", difficulty = 8, encounter = nil,
                scale = 0.71, uptime = 840, trail = { "12 s: setting Chat.fontSize 14", "839 s: fight begins" } },
            source = "Foo",                 -- "Vortex_UI" | "<addon folder>" | "Blizzard" | "Unknown"
            uploaded = false,
            reported = true,                -- optional: the player marked it in the viewer; not sent, ignore
        },
    },
    sessions = {                      -- newest first, 30 at most; written at logout and /reload (Core/Health.lua)
        { id = "3f9a0c17be42d905-42-0", session = 42, time = 1792000420, length = 840, errors = 1, others = 0, dropped = 0,
          catcher = "own",            -- "own" | "buggrabber" | "lost" (another addon took the error handler over)
          modules = { "Bugs", ... }, addons = { { name = "Details", version = "1.2", loaded = true } },
          -- class, spec, level, group, instance, scale, versions as above
          perf = { frames = 84000, ms = 840000, worst = 80, over = { 9, 4, 0, 0 }, -- frames over 33, 50, 100, 250 ms
              stutters = { vortex = 2, addon = 1, loading = 0, game = 0 }, steps = { ... }, long = { ... }, cpu = { ... } } },
    },
}
```

A session under a minute without an error is not written. `perf` is missing while sharePerf is off.

## Field notes

* **kind**: `error` = Lua error from the error handler (or BugGrabber, read through its
  `BugGrabber.BugGrabbed` EventRegistry event); `taint` = `ADDON_ACTION_BLOCKED` /
  `ADDON_ACTION_FORBIDDEN` (message `"[EVENT] AddOn 'X' tried to call the protected function 'F'."`);
  `warning` = `LUA_WARNING`.
* **hash**: two 32-bit polynomial hashes over the message and the first three stack lines, after removing
  `Interface/AddOns/` prefixes, line numbers and memory addresses. Same bug, same hash, on every PC.
* **Dedupe**: within one session a repeat increases `count` and `lastSeen` on the existing report. A new session
  starts a new report with the same `hash`; group by `hash` across sessions and installs.
* **source**: the first `Interface/AddOns/<folder>/` found in the message, else in the stack. `Blizzard_*`
  folders become `"Blizzard"`. When nothing names an addon (rare, e.g. a bare `[string]` chunk) it is
  `"Unknown"`, which the contract's three named values do not list; the server should accept it.
* **addonVersion**: the TOC `Version` of Vortex UI (`2.0.0-dev` in an unpackaged checkout).
* **flavor / zone / combat**: `retail` or `forever`, the zone name when the report was first caught (plain text only), and whether combat lockdown was on. Optional: older reports lack them.
* **Limits**: message 2000 chars, stack and locals 6000 chars each (cut with `…`). Secret values (12.x) are
  never stored; they appear as `<secret value>`. Locals are not collected during a boss encounter.
* **Flood protection**: at most 10 captures per second (burst 30); skipped repeats are not stored.
* **share**: on by default and set to `true` on installs from before the setting existed. Only an explicit
  `false` stops the uploader; a missing value means on. The game writes the file on logout and `/reload`, so a change
  reaches the uploader from then. Reports caught while it is off are never sent, not even after it is switched back on.
* **Privacy**: before anything is stored (or hashed) the addon removes this character's name and realm, player
  GUIDs (`Player-<guid>`), BattleTags, the Windows user folder and the WoW account folder. String locals that look
  like text (spaces or non-ASCII: chat lines, tooltips, other players' names) become `"<text, N bytes>"`; short
  token-like values (`"player"`, `"BOTTOMLEFT"`) are kept. The uploader applies the same rules again before sending,
  and also removes every realm and character name that has a folder under the account.
* **uploaded** is always `false`; the addon cannot know, and the uploader marks nothing in the file. It keeps its
  own list of sent `id`s; the server dedupes by `id`.

## Upload

The uploader finds every `WTF\Account\*\SavedVariables\Vortex_UI.lua` of Retail and of WoW Forever, parses `VortexUIBugsDB` and posts new
reports to `https://vq8s.com/phoenix/api/ingest`. Download it from <https://vq8s.com/vortex-ui>. The settings page
*Bugs → Upload reports to VQ8S.com* holds the **Send error reports to the author** switch and shows the install ID
so players can quote it. `/vortex bugs share` toggles the switch, `/vortex bugs share on|off` sets it.

An upload has schema 2: errors with their `context`, each session as `kind = "heartbeat"`, and crashes of the game as `kind = "crash"`
(`uploader/crash.go` reads only named lines of the game's own `Errors/*_Crash_*.txt`; none is sent when an account of that game has
`share = false`). The receipt also names the errors of this install that a version has fixed, and the app writes both into
`Interface/AddOns/Vortex_UI/Sim/Delivery.lua` (`VortexUIDelivery`), which the addon reads at login. On the website: Performance and
Health in the admin, a line on the owner's Discord for a crash, a new error of the newest version or one that came back
(`worker/phoenix/alerts.mjs`, six an hour at most), sessions deleted after 90 days, one install deletable whole. What is sent is
listed for players on <https://vq8s.com/vortex-ui/sentinel>: change that page together with this.

## What is guaranteed, and what is not

From the moment the game has written the file, a report arrives: the uploader (1.4.0+) keeps it on the PC until the server's
receipt names it. Before that moment nobody can help: an addon cannot write to the disk, the game does it at `/reload`, logout
and exit. When the game itself crashes, what was caught since the last save is gone;
the app then reads from the game's crash file which addon, function and lines it was in.
