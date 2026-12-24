#!/bin/sh
# Glue Five on the bench: launch, tabs, options and pins, library, top 10, PS hints, control center, switcher.
HH_OUT=${HH_OUT:-$HOME/glue-linux/handheld/tests/out/five}
. "$(dirname "$0")/harness.sh"
fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
size=${1:-1280x800}
tag=five-$size
cfg() { cat "$HH_W/home/.config/glue-handheld/settings.json" 2>/dev/null; }
st() { qs ipc --pid "$HH_QS" call five state 2>/dev/null; }
has() { st | grep -qF "$1"; }
get() { st | python3 -c 'import sys, json; print(json.load(sys.stdin)[sys.argv[1]])' "$1"; }
# the button hint strip at the bottom right changed between two shots
hintsdiffer() { python3 -c 'import sys; from PIL import Image, ImageChops
a, b = (Image.open(f).convert("RGB") for f in sys.argv[1:]); w, h = a.size; box = (w // 2, h * 95 // 100, w, h)
sys.exit(0 if ImageChops.difference(a.crop(box), b.crop(box)).getbbox() else 1)' "$HH_OUT/$1.png" "$HH_OUT/$2.png"; }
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

# Library from its tile: the d-pad walks the grid, up reaches the search box and the icons above
for i in 1 2 3 4 5 6 7 8 9 10 11; do HH_STEP=0.05 hh_pad right; done
hh_pad a;                             sleep 0.4; hh_shot "$tag-library" >/dev/null
ok "A on the Library tile opens it"  'has "\"zone\":\"library\",\"lib\":true"'
hh_pad down; L1=$(get libSel); hh_pad right
ok "d-pad moves through the library" '[ "$L1" -gt 0 ] && [ "$(get libSel)" -eq $((L1 + 1)) ]'
hh_pad up; hh_pad up;                 S0=$(st); hh_pad up; S1=$(st); hh_pad right; hh_pad b
ok "up: search box, then the icons"  'echo "$S0" | grep -qF "\"zone\":\"library\"" && echo "$S0" | grep -qF "\"searchFocus\":true" && echo "$S1" | grep -qF "\"zone\":\"top\",\"lib\":true"'
ok "B from the icons, back in it"    'has "\"zone\":\"library\",\"lib\":true"'
hh_pad down; for i in $(seq 50); do HH_STEP=0.03 hh_pad down; done; sleep 0.6
hh_shot "$tag-library-end" >/dev/null
ok "the whole list scrolls, focus in view" '[ "$(get libSel)" -eq $(($(get libCount) - 1)) ] && has "\"shown\":true"'
hh_pad b
ok "B leaves the library"            'has "\"zone\":\"row\",\"lib\":false"'

# a search with no match leaves the pad free
hh_pad y;                             sleep 0.6
WAYLAND_DISPLAY=$HH_SOCK wtype "qqqq" 2>/dev/null; sleep 0.4
hh_pad start;                         sleep 0.3; S0=$(st); hh_pad up; S1=$(st); hh_pad b; hh_pad b
ok "no matches: search box, up still moves" 'echo "$S0" | grep -qF "\"libCount\":0,\"libItem\":\"\",\"searchFocus\":true" && echo "$S1" | grep -qF "\"zone\":\"top\""'
ok "B clears the search"             'has "\"zone\":\"library\"" && [ "$(get libCount)" -gt 0 ]'

# then search by typing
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

# the app just launched leads the row; the pinned game is further along it
hh_pad home;                          hh_pad l1
ok "the app just launched comes first" 'has "\"items\":[\"Files\",\"Neon Harbor\","'
for i in 1 2 3 4 5 6; do has '"item":"Hollow Pines"' && break; HH_STEP=0.1 hh_pad right; done
hh_pad down
hh_shot "$tag-detail" >/dev/null
hh_pad a;                             sleep 1.5; S1=$(hh_status)
ok "Play starts the game"            'hh_stublog | grep -q "rungameid/2001"'
ok "the game window hides home"      'echo "$S1" | grep -q "HEADLESS-1 1 2 "'

# control center: cards of the open apps, then the icons
hh_pad qam;                           sleep 0.4; hh_shot "$tag-control" >/dev/null
hh_pad right; hh_pad a;               sleep 0.5; S2=$(hh_status)
ok "control center switches apps"    'echo "$S2" | grep -q "HEADLESS-1 1 1 "'
hh_pad raw K 125 1; hh_pad raw K 59 1; hh_pad raw K 59 0; hh_pad raw K 125 0; sleep 0.3; F1=$(get front)
WAYLAND_DISPLAY=$HH_SOCK wtype -k Escape; sleep 0.3
ok "keyboard: Super+F1 opens it, Esc closes" '[ "$F1" = quickmenu ] && [ -z "$(get front)" ]'
hh_pad qam; hh_pad down; hh_pad right; hh_pad right; hh_pad a; hh_pad right; sleep 0.3
hh_shot "$tag-brightness" >/dev/null
ok "brightness card sets brightness" 'hh_stublog | grep -q "brightnessctl -q set"'
hh_pad b
for i in 1 2 3 4 5 6; do HH_STEP=0.05 hh_pad right; done
hh_pad a; hh_pad down; hh_pad down; hh_pad a; sleep 0.3
ok "power > Restart is a dry run"    'grep -q "power reboot" "$HH_W/qs.log"'

# switcher while Home is held
HH_KEEP_HOLD=1 hh_pad homehold r1;    hh_shot "$tag-switcher" >/dev/null; S3=$(hh_status); hh_pad homeup
ok "hold Home + R1 cycles apps"      'echo "$S3" | grep -q "HEADLESS-1 1 2 "'

# a Sony pad turns the hints into PlayStation symbols (it also swaps codes 307/308: no x/y after this)
hh_pad home
for i in $(seq 12); do HH_STEP=0.05 hh_pad right; done
hh_pad a;                             sleep 0.4; hh_shot "$tag-hints" >/dev/null
hh_pad raw v 054c;                    sleep 0.4; hh_shot "$tag-hints-ps" >/dev/null
ok "Sony pad: hints show PS symbols" 'has "\"ps\":true,\"hint\":\"✕\"" && hintsdiffer "$tag-hints" "$tag-hints-ps"'
hh_pad b
ok "still alive"                     'hh_alive'
ok "no QML errors at the end"        '[ -z "$(hh_log)" ]'
[ $fails -eq 0 ] || { hh_log; sed "s/\x1b\[[0-9;]*m//g" "$HH_W/qs.log" | grep -v svg | tail -12; }
hh_stop
[ $fails -eq 0 ] && echo "all passed"
exit $fails
