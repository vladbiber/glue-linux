#!/bin/sh
# Glue Home on the bench, pad only: pin, folders, launch, library, recent row, bottom bar, switcher, PS glyphs.
. "$(dirname "$0")/harness.sh"
fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
cfg() { tr -d ' \n' < "$HH_W/home/.config/glue-handheld/settings.json" 2>/dev/null; }
first() { for _ in 1 2 3 4 5 6; do hh_pad left; done; }
hh_start home || exit 1
sleep 0.5
ok "shell up, no QML errors"          '[ -z "$(hh_log)" ]'
cpu() { awk '{print $14+$15}' "/proc/$HH_QS/stat"; }
c0=$(cpu); sleep 4
ok "idle home stays idle (<1% CPU)"   '[ $(($(cpu) - c0)) -le 4 ]'
hh_shot home-row >/dev/null

# row: Skyline Drift, Hollow Pines, ...; Start opens the options of the focused game
hh_pad right; hh_pad start; hh_pad down; hh_pad a; sleep 0.3
ok "Start > Pin to Home"              'cfg | grep -q "\"pins\":\[\"steam:2001\"\]"'

# the pinned game moved to the front and kept the focus; the keyboard names the folder
hh_pad start; hh_pad down; hh_pad down; hh_pad a; hh_pad a; sleep 0.6
hh_shot home-prompt >/dev/null
for k in a a a start; do hh_pad $k; done; sleep 0.5
ok "Add to folder > New folder"       'cfg | grep -q "\"folders\":\[{\"apps\":\[\"steam:2001\"\],\"name\":\"q*\"}\]"'

# row: Hollow Pines, the folder, Skyline Drift, ...
first; hh_pad right; hh_pad right; hh_pad start; hh_pad down; hh_pad down; hh_pad a; hh_pad a; sleep 0.5
ok "Add to an existing folder"        'cfg | grep -q "\"apps\":\[\"steam:2001\",\"steam:2000\"\]"'
hh_shot home-folder-card >/dev/null

first; hh_pad right; hh_pad a; sleep 0.5; hh_shot home-folder >/dev/null
hh_pad a; sleep 1.5
ok "A in a folder starts the game"    'hh_stublog | grep -q "steam -gamepadui steam://rungameid/2001" && hh_status | grep -q " 1,0,"'

hh_pad home; sleep 0.5
# tabs: R1 to Apps, L1 back to Games, then up onto the tabs, right to Apps, down into the grid
hh_pad y; sleep 0.4; hh_pad r1; hh_pad l1; hh_pad up; hh_shot home-library-tabs >/dev/null
hh_pad right; hh_pad down; sleep 0.3; hh_shot home-library >/dev/null
hh_pad a; sleep 1.5
ok "Library: d-pad to Apps > A opens Files" 'hh_status | grep -q "HEADLESS-1 1 1 1,1,0" && cfg | grep -q "\"recents\":\[\"app:files\",\"steam:2001\"\]"'

hh_pad home; sleep 0.5; hh_pad down; sleep 0.3; hh_pad a; sleep 1.5; hh_status
ok "Files again: its window, no second one" 'hh_status | grep -q "HEADLESS-1 1 1 1,1,0"'

# Recent row above the bottom bar, newest first: Files, Hollow Pines, then Steam's last played
hh_pad home; sleep 0.5; hh_pad down; sleep 0.3; hh_shot home-recent >/dev/null
hh_pad right; hh_pad a; sleep 0.8
ok "Recent: Files first, Hollow Pines 2nd" 'hh_status | grep -q "HEADLESS-1 1 0 " && ! hh_stublog | grep -q rungameid/2000'
hh_pad home; sleep 0.5; hh_pad down; hh_pad right; hh_pad a; sleep 0.8
ok "Recent: a launch moves to the front" 'hh_status | grep -q "HEADLESS-1 1 1 "'

hh_pad home; sleep 0.5; hh_pad down; hh_pad down; sleep 0.3; hh_shot home-dock >/dev/null
hh_pad a; sleep 0.8
ok "bottom bar A switches"            'hh_status | grep -q "HEADLESS-1 1 0 "'

hh_pad home; sleep 0.5
HH_KEEP_HOLD=1 hh_pad homehold r1;    S=$(hh_status); hh_shot home-switch >/dev/null; hh_pad homeup; sleep 0.5
hh_shot home-switch-after >/dev/null
ok "hold Home + R1: switcher cycles"  'echo "$S" | grep -q "HEADLESS-1 1 1 " && ! cmp -s "$HH_OUT/home-switch.png" "$HH_OUT/home-switch-after.png"'

hh_pad home; sleep 0.5; hh_pad down; hh_pad down; hh_pad x; sleep 1
ok "bottom bar X closes"              'hh_status | grep -q " 0,1,0"'
hh_pad b

# row: Hollow Pines (pinned), the folder, Files (recent), ...
first; hh_pad right; hh_pad right; hh_pad start; for _ in 1 2 3; do hh_pad down; done; hh_pad a; sleep 0.3
ok "Remove from recents"              'cfg | grep -q "\"recents\":\[\"steam:2001\"\]"'
ok "removed app leaves the top 10"   'cfg | grep -q "\"used\":{[^}]*:-1[0-9]\{12\}"'
first; hh_pad start; hh_pad down; hh_pad a; sleep 0.3
ok "Unpin from Home"                  'cfg | grep -q "\"pins\":\[\]"'
first; hh_pad start; hh_pad down; hh_pad a; sleep 0.6
for k in right a a start; do hh_pad $k; done; sleep 0.5
ok "Rename folder"                    'cfg | grep -q "\"name\":\"ww*\""'
first; hh_pad start; hh_pad down; hh_pad down; hh_pad a; sleep 0.3
ok "Delete folder"                    'cfg | grep -q "\"folders\":\[\]"'

# HH_APPS=N: the far corner of a long library, d-pad only; the last row is short
if [ "${HH_APPS:-0}" -ge 100 ]; then
	hh_pad y; sleep 0.4; hh_pad up; hh_pad right; hh_pad down
	for _ in 1 2 3 4 5 6; do hh_pad right; done
	for _ in $(seq $((HH_APPS / 7 + 3))); do HH_STEP=0.08 hh_pad down; done; sleep 0.5
	hh_shot home-library-end >/dev/null
	hh_pad a; sleep 0.5
	ok "long library: down to the last app" 'cfg | grep -q "\"recents\":\[\"app:zz$HH_APPS\""'
	hh_pad b
fi

# an app that ignores the close request goes after 3 s; Home stays in front, the app is the dock's last
hh_win stuck; P=${HH_PIDS##* }; kill -STOP "$P"
for _ in 1 2 3; do hh_pad down; done; for _ in 1 2 3 4; do hh_pad right; done; hh_pad x; sleep 4
ok "X kills an app that ignores it"   '! ps -o stat= -p "$P" | grep -qv Z'

# a Sony pad: the play button and hints switch to the PlayStation symbols; last, as its Y and X codes swap
band() { python3 -c 'import sys, hashlib; from PIL import Image; im = Image.open(sys.argv[1]); print(hashlib.md5(im.crop((0, im.height * 55 // 100, im.width, im.height)).tobytes()).hexdigest())' "$HH_OUT/$1.png"; }
hh_shot home-xbox >/dev/null; hh_pad raw v 054c; sleep 0.5; hh_shot home-ps >/dev/null
ok "Sony pad: PS glyphs, no errors"   '[ "$(band home-xbox)" != "$(band home-ps)" ] && [ -z "$(hh_log)" ]'

ok "still alive"                      'hh_alive'
ok "no QML errors at the end"         '[ -z "$(hh_log)" ]'
[ $fails -eq 0 ] || { hh_log; cfg; echo; hh_status; sed "s/\x1b\[[0-9;]*m//g" "$HH_W/qs.log" | grep -v svg | tail -12; }
hh_stop
[ $fails -eq 0 ] && echo "all passed"
exit $fails
