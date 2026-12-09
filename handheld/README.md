# Glue Handheld

Glue Linux for the Steam Deck and the ROG Ally: desktops you drive with the
controller, a console-like login, and Steam games on the home screen.

```
pad/        glue-pad: reads every controller, Home button logic, binds, mouse mode
qml/        GlueHandheld: the QML module every desktop is built on
shells/     the desktops (Quickshell configs): home, five, four, wave; demo is the bench's
session/    gluewc config and session scripts
bin/        helpers on PATH (glue-handheld-steam: the Steam library as JSON)
tests/      headless bench (harness.sh) and tests
```

The desktops run on gluewc with `handheld = true`: every app opens on a
workspace of its own and is shown. A desktop is a Quickshell config whose home
screen is a full-screen Overlay layer surface, hidden while an app is in front.

## GlueHandheld

`import GlueHandheld` (QML_IMPORT_PATH points at `qml/`).

### Pad (singleton)
The controller, through glue-pad. The keyboard maps onto the same signals with
`Keys.onPressed: e => e.accepted = Pad.key(e)` (arrows, Enter=a, Esc=b, Tab=y,
PgUp/PgDn=l1/r1, Menu=start, Home/Super=home tap, F1=quick menu).

| member | |
|---|---|
| `nav(dir)` | up down left right; repeats while held (d-pad and left stick) |
| `pressed(b)` / `released(b)` | a b x y l1 r1 l2 r2 select start l3 r3 qam p1..p4 |
| `home(kind)` | tap double hold prev next release; Session handles these |
| `action(name)` | from binds: quickmenu keyboard settings home |
| `pads`, `mouse`, `grab` | pads connected, mouse mode on, presses kept from the game |

### Session (singleton)
What is in front and what Home does. **Listen to Pad only while
`Session.front` names your surface**:

`front` is `keyboard` > `quickmenu` > `settings` > `switcher` > `home` > `""` (the app).

| member | |
|---|---|
| `homeShown` | show the home screen while true |
| `switcher` | true while Home is held with 2+ apps open; show your app switcher |
| `quickMenu`, `keyboard`, `settings` | the shared panels; `settings` is a section name or "" |
| `showHome()`, `hideHome()`, `toggleHome()` | |
| `switchTo(toplevel)` | bring an open app to the front |
| `openSettings(section)` | wallpaper controller steam display sound network power about |
| `launching` | an app was started and its window has not opened yet |

Home: tap = home, or back to the last app from home; double tap = the app
before this one; hold + L1/R1 = previous/next app.

### Apps (singleton)
App objects: `{id, kind: "app"|"steam"|"folder", name, icon, appId, entry|appid, art}`.
Steam `art` has file paths `portrait` (600x900), `header` (460x215), `hero`
(wide banner) and `logo` (transparent), each only when Steam has it.

| member | |
|---|---|
| `games` | Steam games, last played first |
| `desktop`, `all` | desktop apps; everything by name |
| `homeRow` | pinned, then folders, then recents (max 24) |
| `pinned`, `folders`, `recents` | |
| `launch(app)` | runs it, or brings it to the front when already open |
| `running(app)` | its open window or null |
| `pin(id)`, `unpin(id)`, `isPinned(id)`, `forget(id)` | |
| `addToFolder(name, id)`, `removeFromFolder(name, id)`, `renameFolder(name, to)`, `deleteFolder(name)` | |
| `refreshSteam()` | rescan (Session does it when home shows, at most every 30 s) |

### Windows (singleton)
`list` (open toplevels: `appId`, `title`, `activated`), `count`, `active`,
`recent` (most recently used first), `activate(t)`, `close(t)`, `previous()`,
`cycle(step)`, `forApp(appId)`, signal `opened(t)`.

### Sys (singleton)
`time`, `now`, `hasBattery`, `battery`, `charging`, `volume`, `muted`,
`setVolume(v)`, `toggleMute()`, `brightness` (-1 without a backlight),
`setBrightness(v)`, `online`, `wifi`, `wifiSignal`,
`power("poweroff"|"reboot"|"suspend"|"logout")`.

### Settings (singleton)
`Settings.data`: `wallpaper` (path, "" = the desktop's own background),
`steamAutostart`, `pins`, `folders`, `recents`, `accent`, `desktop` (per-desktop
extras keyed by shell name). Assign new values (`pins = [...]`), never mutate.

### Theme (singleton)
`panel card accent accentText text subtext radius font duration`: the shared
panels draw with these. Each desktop sets them once at start.

### Shared panels
Put these in every desktop's ShellRoot: `Osk {}`, `QuickMenu {}`, `SettingsPanel {}`.

## Bench

```sh
. tests/harness.sh
hh_start home 1280x800     # Ally/Deck landscape; the Deck runs 1280x800 after rotation
hh_win app1                # an open app
hh_pad a | b | x | y | l1 | r1 | start | select | qam | up | down | left | right
hh_pad home | home2 | homehold r1 | combo home x
hh_shot name               # tests/out/name.png
hh_log                     # QML warnings and errors
hh_stublog                 # what the desktop asked of steam, volume, power...
hh_stop
```

The bench has its own gluewc, HOME, Steam library (8 made-up games with drawn
covers) and six desktop apps. Steam, volume, brightness, network and power are
stand-ins that only log. `tests/core-test.sh` checks the core end to end.
