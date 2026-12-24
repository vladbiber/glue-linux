#!/bin/sh
# Glue Wave on the bench: categories, a game launch, the options panel,
# a settings section, the power confirm, the switcher, the recent list and a Sony pad.
#   [HH_APPS=300] sh wave-test.sh [1280x800|1920x1080]
. "$(dirname "$0")/harness.sh"

fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
st() { qs ipc --pid "$HH_QS" call wave state; }
has() { st | grep -qF "$1"; }
conf() { cat "$HH_W/home/.config/glue-handheld/settings.json"; }

hh_start wave "${1:-1280x800}" || exit 1
# the bench seat has no keyboard until the first virtual one, whose first key is lost
WAYLAND_DISPLAY=$HH_SOCK wtype -s 50
# a 300-app library used to keep the shell busy for seconds after start
t0=$(date +%s%N); st >/dev/null; t1=$(date +%s%N)
ok "answers at once after start" '[ $(( (t1 - t0) / 1000000 )) -lt 3000 ]'
ok "shell up, no QML errors" '[ -z "$(hh_log)" ]'
ok "opens on Game, last played first" 'has "\"cat\":\"Game\",\"sel\":0,\"item\":\"Skyline Drift\""'
ok "letter hints without a Sony pad" 'has "\"ps\":false" && has "\"hints\":[\"A Select\",\"Y Options\"]"'
ok "ribbon shader compiled" 'has "\"shader\":\"compiled\""'
hh_shot wave-a >/dev/null; sleep 0.6; hh_shot wave-b >/dev/null
ok "ribbon moves" '! cmp -s "$HH_OUT/wave-a.png" "$HH_OUT/wave-b.png"'
rm -f "$HH_OUT/wave-a.png" "$HH_OUT/wave-b.png"

hh_pad right
ok "right: Apps" 'has "\"cat\":\"Apps\""'
ok "Apps: the library is sorted" 'has "\"items\":[\"Files\",\"Music\",\"Settings\""'
# long lists: the held stick repeats, L2/R2 jump ten
n=$((6 + ${HH_APPS:-0}))
sel() { st | sed -n 's/.*"sel":\([0-9]*\),.*/\1/p'; }
hh_pad raw a 1 32767; sleep 1.2; hh_pad raw a 1 0
s1=$(sel)
ok "held stick scrolls the library" '[ "$s1" -ge $(( n - 1 < 8 ? n - 1 : 8 )) ]'
hh_shot apps-long >/dev/null
hh_pad r2
ok "R2 jumps ten down" '[ "$(sel)" -eq $(( s1 + 10 > n - 1 ? n - 1 : s1 + 10 )) ]'
for i in 1 2 3 4; do hh_pad l2; done
ok "L2 jumps back to the top" 'has "\"cat\":\"Apps\",\"sel\":0,\"item\":\"Files\""'
hh_pad left; hh_pad left
ok "left: Pinned, empty" 'has "\"cat\":\"Pinned\",\"sel\":0,\"item\":\"There are no items.\""'
for i in 1 2 3; do hh_pad left; done
ok "stops at Users" 'has "\"cat\":\"Users\""'
hh_pad r1; hh_pad r1; hh_pad r1
ok "R1 jumps back to Game" 'has "\"cat\":\"Game\""'
hh_pad down; hh_pad down; hh_pad up
ok "down/up through the games" 'has "\"item\":\"Hollow Pines\""'

# options: pin, then a new folder named on the keyboard
hh_pad y
ok "Y opens the options" 'has "\"panel\":\"options\",\"rows\":[\"Pin\",\"Add to Folder\",\"Information\"]"'
hh_pad a
ok "Pin pins the game" 'conf | grep -q "steam:2001"'
ok "panel closes after a pick" 'has "\"panel\":\"\""'
hh_pad y; hh_pad down; hh_pad a
ok "Add to Folder lists New Folder" 'has "\"panel\":\"folders\",\"rows\":[\"New Folder\"]"'
hh_pad a
ok "New Folder opens the keyboard" 'has "\"panel\":\"name\"" && has "\"front\":\"keyboard\""'
hh_pad a; hh_pad right; hh_pad a; hh_pad start; sleep 0.5
ok "typed name makes the folder" 'conf | tr -d " \n" | grep -q "{\"apps\":\[\"steam:2001\"\],\"name\":\"qw\"}"'
ok "keyboard and panel close" 'has "\"panel\":\"\"" && has "\"front\":\"home\""'
hh_pad y; hh_pad down; hh_pad down; hh_pad a
ok "Information shows" 'has "\"panel\":\"info\""'
hh_pad b
hh_pad left
ok "Pinned lists the game and the folder" 'has "\"cat\":\"Pinned\"" && has "\"items\":[\"Hollow Pines\",\"qw\"]"'
hh_pad down; hh_pad a
ok "A opens the folder" 'has "\"folder\":\"qw\"" && has "\"item\":\"Hollow Pines\""'
hh_pad b
ok "B leaves the folder" 'has "\"folder\":\"\""'

# a settings section
hh_pad left; hh_pad down; hh_pad down; hh_pad down; hh_pad a
ok "Settings > Display opens the panel" 'has "\"settings\":\"display\"" && has "\"front\":\"settings\""'
hh_pad home
ok "Home closes it" 'has "\"settings\":\"\"" && has "\"front\":\"home\""'

# power asks first; the bench only logs it
hh_pad left; hh_pad down; hh_pad down; hh_pad down; hh_pad a
ok "Suspend asks" 'has "\"confirm\":\"suspend\""'
hh_pad b
ok "B says no" 'has "\"confirm\":\"\"" && ! grep -q "power suspend" "$HH_W/qs.log"'
hh_pad a; hh_pad left; hh_pad a
ok "Yes suspends (dry run)" 'grep -q "glue-handheld: power suspend" "$HH_W/qs.log" && ! hh_stublog | grep -q loginctl'

# launch a game and an app
for i in 1 2 3; do hh_pad right; done
hh_pad up; hh_pad a; sleep 1.5
ok "A launches the game through Steam" 'hh_stublog | grep -q "steam -gamepadui steam://rungameid/2000"'
ok "home hides when it opens" 'has "\"front\":\"\"" && has "\"active\":\"steam_app_2000\""'
hh_pad home
ok "Home brings it back" 'has "\"front\":\"home\""'
hh_pad right; hh_pad a; sleep 1.5
ok "Apps: A launches the app" 'has "\"windows\":2" && has "\"front\":\"\""'
hh_pad home
hh_pad right
ok "Running lists both" 'has "\"cat\":\"Running\"" && has "\"windows\":2" && ! has "There are no items"'
hh_shot running >/dev/null

# the switcher follows the active app while Home is held
HH_KEEP_HOLD=1 hh_pad homehold
ok "held Home shows the switcher" 'has "\"switcher\":true"'
before=$(st | sed -n 's/.*"active":"\([^"]*\)".*/\1/p')
hh_pad r1
ok "R1 moves to the other app" '! has "\"active\":\"$before\""'
hh_shot switcher >/dev/null
hh_pad homeup
ok "release hides it" 'has "\"switcher\":false"'
hh_pad home

# X closes from Running
ok "back on Running" 'has "\"cat\":\"Running\""'
hh_pad x; sleep 1
ok "X closes the window" 'has "\"windows\":1"'

# a list that shrank under the selection: the next press still moves
hh_win bench1; hh_win bench2
hh_pad down; hh_pad down
ok "Running: down to the third window" 'has "\"cat\":\"Running\",\"sel\":2,"'
hh_pad x; sleep 1
hh_pad up
ok "up moves at once after closing the last one" 'has "\"windows\":2" && has "\"cat\":\"Running\",\"sel\":0,"'

# the ten last used lead the Game column
hh_pad l1; hh_pad l1
ok "Game: the app just launched leads" 'has "\"cat\":\"Game\",\"sel\":0,\"item\":\"Files\"" && has "\"items\":[\"Files\",\"Skyline Drift\",\"Hollow Pines\","'
ok "no game listed twice" '[ "$(st | grep -o "\"Skyline Drift\"" | wc -l)" -eq 1 ]'
hh_shot recent >/dev/null
hh_pad down; hh_pad down; hh_pad a; sleep 1.5
ok "a game launched from further down" 'hh_stublog | grep -q "rungameid/2001"'
hh_pad home
ok "comes back first and focused" 'has "\"cat\":\"Game\",\"sel\":0,\"item\":\"Hollow Pines\""'

# a Sony pad: the hints show the PlayStation symbols
hh_pad raw v 054c
ok "Sony pad: hints turn to symbols" 'has "\"ps\":true" && has "\"hints\":[\"✕ Select\",\"△ Options\"]"'
hh_shot ps-home >/dev/null
# glue-pad swaps north and west for Sony: code 307 (the bench's x) is triangle
hh_pad x
ok "triangle opens the options" 'has "\"panel\":\"options\""'
hh_shot ps-options >/dev/null
hh_pad b
ok "circle closes them" 'has "\"panel\":\"\""'

ok "no QML errors at the end" '[ -z "$(hh_log)" ]'
ok "still running" 'hh_alive'

[ $fails -eq 0 ] || { hh_log; sed "s/\x1b\[[0-9;]*m//g" "$HH_W/qs.log" | grep -v svg | tail -12; }
hh_stop
[ $fails -eq 0 ] && echo "all passed"
exit $fails
