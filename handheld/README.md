# Glue Handheld

Glue Linux for the Steam Deck and the ROG Ally: desktops you drive with the
controller, a console-like login, and Steam games on the home screen.

```
pad/        glue-pad: reads every controller, Home button logic, binds, mouse mode
qml/        GlueHandheld: the QML module every desktop is built on
shells/     the desktops (Quickshell configs): home, five, four, wave; demo is the bench's
session/    gluewc config and the login screen's session entries
bin/        on PATH: session scripts, glue-handheld-steam (the Steam library as JSON)
            glue-handheld-tvapps (Settings > Apps > TV apps: Flathub per user, sites as Chrome apps)
libexec/    /usr/lib/glue-handheld/bin: steamos-session-select, hhd-run
tests/      headless bench (harness.sh), tests, preview.sh
```

The desktops run on gluewc with `handheld = true`: every app opens on a
workspace of its own and is shown. A desktop is a Quickshell config whose home
screen is a full-screen Overlay layer surface, hidden while an app is in front.

## GlueHandheld

`import GlueHandheld` (QML_IMPORT_PATH points at `qml/`).

### Pad (singleton)
The controller, through glue-pad. A keyboard or TV remote is a remote too: the
focused panel maps keys onto the same signals with
`Keys.onPressed: e => e.accepted = Pad.key(e)` (arrows, Enter/Space/Select=a,
Esc/Backspace/Back=b, Tab=y, PgUp/PgDn=l1/r1, Menu=start, Home=home tap,
F1=quick menu). Super and the remote's Home key are the Home button everywhere,
games included: glue-pad reads them (never grabbed) and gluewc keeps them from
apps. While Super is held those keys are pad buttons, so Super+PgDn steps
through the apps, Super+F1 opens the quick menu and every Home+ bind works;
`Pad.key` ignores keys with Super held. Volume, mute and brightness keys work
in every desktop and show a pop-up (`Osd`).

| member | |
|---|---|
| `nav(dir)` | up down left right; repeats while held (d-pad and left stick) |
| `pressed(b)` / `released(b)` | a b x y l1 r1 l2 r2 select start l3 r3 qam p1..p4 |
| `home(kind)` | tap double hold prev next release; Session handles these |
| `action(name)` | from binds: quickmenu keyboard settings home |
| `pads`, `mouse`, `grab` | pads connected, mouse mode on, presses kept from the game |
| `front` | `Session.front` when the current event came in |

### Session (singleton)
What is in front and what Home does. **Listen to Pad only while
`Pad.front` names your surface** (`Connections { target: Pad; enabled: Pad.front === "home" }`).
`Pad.front` is taken per event, so a press that closes a panel does not also
reach the screen under it. Ask for the keyboard (`WlrKeyboardFocus.OnDemand`)
only while `Session.front` is yours: gluewc gives it to the oldest layer that wants it.

`front` is `keyboard` > `quickmenu` > `settings` > `switcher` > `home` > `""` (the app).
`appMouse`: an app in front that is not a game (Steam, Game category, gamescope,
RetroArch, Sober, cs2) gets mouse mode, unless Settings turns it off. Home stays
Home in mouse mode; only `glue-pad -m` (a desktop) sends Super.
`padMode` 2: VacuumTube gets arrows, Enter and Escape. In both the pad is hidden
from a game left open behind. gluewc's `textfield` event (a click or tap in a text
field) opens the on-screen keyboard while a pad is connected.

The console desktops (Glue Home, Four, Five, Wave) run `glue-pad -e`: it asks
the root service `glue-padd` for the controllers, which udev then hides from
everyone else (event nodes and the Sony, Nintendo, Steam and Xbox hidraw), and
gives games a copy of each pad without Home. Rumble goes through the copy. When
glue-pad exits the controllers are visible again. Steam's autostart waits for
the hiding, so Steam never holds the hidraw and never sees Home. Without the
service glue-pad works as before. Gaming Mode, gluewin and the login screen
leave the controllers alone.

| member | |
|---|---|
| `homeShown` | show the home screen while true |
| `switcher` | true while Home is held with 2+ apps open; show your app switcher |
| `quickMenu`, `keyboard`, `settings` | the shared panels; `settings` is a section name or "" |
| `showHome()`, `hideHome()`, `toggleHome()` | |
| `switchTo(toplevel)` | bring an open app to the front |
| `openSettings(section)` | wallpaper controller steam display sound network bluetooth power about |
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
`cycle(step)`, `forApp(appId)`, signal `opened(t)`. `close(t)` kills an app
still open 3 s later, unless it answered with another window (a "save?" dialog).

### Sys (singleton)
`time`, `now`, `hasBattery`, `battery`, `charging`, `volume`, `muted`,
`setVolume(v)`, `toggleMute()`, `brightness` (-1 without a backlight),
`setBrightness(v)`, `online`, `wifi`, `wifiSignal`,
`power("rest"|"poweroff"|"reboot"|"suspend"|"logout")`.

### Idle (singleton) and rest mode
- Light sleep: after `sleepAfter` minutes without input or sound (`autoSleep` off = never)
  the screens go off and games are stopped (`glue-handheld-doze`). `asleep`, `wake()`, `sleep()`.
- Rest mode: `power("rest")` or `glue-handheld-rest` (over SSH too) ends the desktop with
  everything it started; `glue-handheld-session` then waits on the blank console in
  `glue-handheld-wake`. `glue-handheld-rest off` opens the desktop again.
- Both run under `glue-miniserver -w`: lid ignored, asleep after 15 minutes with no job and
  no connection, woken by a magic packet or a paired controller (71-glue-bluetooth-wake.rules).
- Both switch wireless controllers off; one connecting again wakes the desktop.

### PadFinder
With no controller connected: how to connect one, and a question before pairing one found in
pairing mode (`glue-handheld-btpad`). `ready` says when the screen is free for it.

### Settings (singleton)
`Settings.data`: `wallpaper` (path, "" = the desktop's own background; a chosen
wallpaper also replaces the game-art backgrounds in Home and Five),
`tv`, `tvSize`, `tvX`, `tvY` (XR glasses as a TV: gluewc `wm:tv`), `steamAutostart`, `autoSleep`, `sleepAfter` (minutes), `pins`, `folders`, `recents`, `accent`, `appMouse`, `mouseApps`
(app id: mouse mode picked by hand there), `desktop` (per-desktop
extras keyed by shell name). Assign new values (`pins = [...]`), never mutate.

### Binds (singleton)
The pad binds file (`~/.config/glue-pad/binds.conf`, else `/etc/glue-pad`):
`list`, `set(combo, action)`, `remove(combo)`, `record()` (the next combo comes
back through `recorded(combo)`). Writes are atomic; glue-pad reloads on its own.

### Theme (singleton)
`panel card accent accentText text subtext radius font duration`: the shared
panels draw with these. Each desktop sets them once at start.

### Shared panels
Put these in every desktop's ShellRoot: `Osk {}`, `Osd {}`, `QuickMenu {}` (or a quick menu of its own), `SettingsPanel {}`.
Settings has wallpaper (`wallpapers/`, our own, made by `make.py`), controller
binds, Steam, display, sound, network, Bluetooth (pairs controllers), power and about.

## Login screen

`greeter/` is the console-style login: user cards, a password on the
on-screen keyboard, and the desktop chooser in a corner. `glue-handheld-greeter`
runs it in gluewc as greetd's greeter user (`greeter/greetd-config.toml`); the
installer's greeter wrapper starts it instead of ReGreet when
`/etc/glue/edition` is `handheld`. It remembers the last user and desktop in
`/var/lib/glue-greeter`. `tests/greeter-test.sh` drives it against a fake greetd.

## Sessions

The login screen starts one of `session/wayland-sessions/*.desktop`:

| entry | runs |
|---|---|
| Glue Home, Five, Four, Wave | `glue-handheld-session <shell>` |
| Steam Gaming Mode | `glue-handheld-gamemode`: gamescope + Steam's Big Picture; "Switch to Desktop" quits back to the login screen |
| gluewin (controller) | `glue-handheld-gluewin`: gluewin with glue-pad in mouse mode |

`glue-handheld-session` writes the gluewc config to `$XDG_RUNTIME_DIR`: the
handheld base (`session/gluewc.conf`), then `glue-handheld-output` (the Deck's
panel is portrait: `transform=270`; the Ally needs nothing), then
`~/.config/glue-handheld/gluewc.conf` so the user's lines win. Inside gluewc
`glue-handheld-shell` starts Steam with `-silent` when `steamAutostart` is on and
restarts the desktop when it dies (after 5 quick deaths it falls back to Home).
Its log is `~/.local/state/glue-handheld.log`. `tests/session-test.sh` runs the
whole chain on the bench.

## Package and ISO

`packages/glue-handheld` packages this tree: glue-pad, the desktops, sessions,
the login screen (with sysusers/tmpfiles entries: `greeter` in `input`, its
state dir), wallpapers, the uinput rule (group `input`, `uaccess`), and `hhd`
and `glue-padd` services for dinit, runit and OpenRC (hhd ships only systemd
units; it idles on the Deck, where Steam owns the controller).

`GLUE_EDITION=handheld ./build.sh` builds the handheld ISO
(`out/*-handheld.iso`): Steam from `[lib32]`, gamescope, hhd, the Deck's
audio DSP and Wi-Fi firmware (`iso-profile/handheld/packages`), hhd enabled,
the live user in `input`, and `/etc/glue/edition` = `handheld`, which makes the
live session start Glue Home (Glue Welcome stays open for Install). The
offline install clones all of it; the installer offers the CachyOS handheld
kernel (`linux-cachyos-deckify`).

Not done yet: touch was written but never driven (the bench has none), real
greetd/PAM, the Deck's speaker EQ (Valve's filter-chain, `steamdeck-dsp`
profiles are installed but not wired into PipeWire), and a test on real
hardware. In the console desktops Steam sees the copy, not the pad, so the
gyro, touchpad and light bar are gone in Steam there; the Deck's own controller
through the copy is untested.

## Bench

To look at a desktop on a running Wayland desktop, in a window, with the
bench's games and apps (arrows, Enter and Escape move around, the Home key is the
pad's Home button; close the window to quit):

```sh
tests/preview.sh home      # or five, four, wave
```

Source it from sh or bash; under zsh `hh_stop` kills nothing.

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
stand-ins that only log. `tests/core-test.sh` checks the core end to end;
`panels-test.sh`, `session-test.sh`, `greeter-test.sh` and one `<shell>-test.sh`
per desktop cover the rest. The first `wtype` key after the bench starts is lost
(gluewc adds the seat keyboard with the first virtual keyboard); `hh_start`
sends an empty `wtype -s 50` first.
