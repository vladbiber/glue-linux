#!/bin/sh
# Glue Five on the bench: launch, tabs, options and pins, control center, switcher.
HH_OUT=${HH_OUT:-$HOME/glue-linux/handheld/tests/out/five}
. "$(dirname "$0")/harness.sh"
fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
size=${1:-1280x800}
tag=five-$size
cfg() { cat "$HH_W/home/.config/glue-handheld/settings.json" 2>/dev/null; }
hh_start five "$size" || exit 1
sleep 1
ok "shell up, no QML errors"         '[ -z "$(hh_log)" ]'
hh_shot "$tag-home" >/dev/null

# options on the second game: Pin, then Add to folder > New folder
hh_pad right; hh_pad x;               hh_shot "$tag-options" >/dev/null
hh_pad a;                             sleep 0.5
ok "X > Pin pins the game"           'cfg | grep -q "steam:2001"'
hh_pad x; hh_pad down; hh_pad a;      hh_pad a; sleep 0.5
ok "Add to folder makes Folder 1"    'cfg | grep -q "Folder 1"'
hh_shot "$tag-pinned" >/dev/null

# Library from its tile, then search by typing
for i in 1 2 3 4 5 6 7 8 9 10 11; do HH_STEP=0.05 hh_pad right; done
hh_pad a;                             sleep 0.4; hh_shot "$tag-library" >/dev/null
hh_pad y;                             sleep 0.6
WAYLAND_DISPLAY=$HH_SOCK wtype "harb" 2>/dev/null; sleep 0.4
hh_shot "$tag-search" >/dev/null
hh_pad start; hh_pad a;              sleep 1.5
ok "search, Enter, A starts the match" 'hh_stublog | grep -q "rungameid/2002"'
hh_pad home;                          sleep 0.3

# Media tab: R1, then A starts its first app
hh_pad r1;                            sleep 0.4; hh_shot "$tag-media" >/dev/null
hh_pad a;                             sleep 1.5
ok "R1 > A starts a desktop app"     'cfg | grep -q "\"app:" && hh_status | grep -q " 1,"'

# the pinned game from Games, by its Play button
hh_pad home;                          hh_pad l1; hh_pad down
hh_shot "$tag-detail" >/dev/null
hh_pad a;                             sleep 1.5; S1=$(hh_status)
ok "Play starts the game"            'hh_stublog | grep -q "rungameid/2001"'
ok "the game window hides home"      'echo "$S1" | grep -q "HEADLESS-1 1 2 "'

# control center: cards of the open apps, then the icons
hh_pad qam;                           sleep 0.4; hh_shot "$tag-control" >/dev/null
hh_pad right; hh_pad a;               sleep 0.5; S2=$(hh_status)
ok "control center switches apps"    'echo "$S2" | grep -q "HEADLESS-1 1 1 "'
hh_pad qam; hh_pad down; hh_pad right; hh_pad right; hh_pad a; hh_pad right; sleep 0.3
hh_shot "$tag-brightness" >/dev/null
ok "brightness card sets brightness" 'hh_stublog | grep -q "brightnessctl -q set"'
hh_pad b
for i in 1 2 3 4 5 6; do HH_STEP=0.05 hh_pad right; done
hh_pad a; hh_pad down; hh_pad a;      sleep 0.3
ok "power > Restart is a dry run"    'grep -q "power reboot" "$HH_W/qs.log"'

# switcher while Home is held
HH_KEEP_HOLD=1 hh_pad homehold r1;    hh_shot "$tag-switcher" >/dev/null; S3=$(hh_status); hh_pad homeup
ok "hold Home + R1 cycles apps"      'echo "$S3" | grep -q "HEADLESS-1 1 2 "'
ok "still alive"                     'hh_alive'
ok "no QML errors at the end"        '[ -z "$(hh_log)" ]'
[ $fails -eq 0 ] || { hh_log; sed "s/\x1b\[[0-9;]*m//g" "$HH_W/qs.log" | grep -v svg | tail -12; }
hh_stop
[ $fails -eq 0 ] && echo "all passed"
exit $fails
