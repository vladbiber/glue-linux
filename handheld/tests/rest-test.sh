#!/bin/sh
# Light sleep, rest mode's wait and pairing a controller, with a fake bluetoothctl.
. "$(dirname "$0")/harness.sh"
fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
state() { sed -n 's/.*glue-handheld: front /front /p' "$HH_W/qs.log" | tail -1; }
dozing() { pgrep -f "^/bin/sh $HH/bin/glue-handheld-doze" | head -1; }
key() { WAYLAND_DISPLAY=$HH_SOCK wtype -k "$1"; sleep 0.5; }
stopped() { grep -q '^State:.T' "/proc/$1/status"; }
until_() { i=0; until eval "$2"; do i=$((i+1)); [ $i -gt "$1" ] && return 1; sleep 0.5; done; }
PATH="$HH/../packages/glue-settings:$PATH"
export GLUE_IDLE_TICK=400
HH_SETTINGS='{ "sleepAfter": 5 }' hh_start demo || exit 1
# a controller in pairing mode while $HH_W/pairing exists, connected once paired
cat > "$HH_W/bin/bluetoothctl" <<S
#!/bin/sh
echo "bluetoothctl \$*" >> "$HH_W/stubs.log"
case "\$*" in
*"scan on") sleep 8 ;;
"devices Connected") [ -e "$HH_W/joined" ] && echo "Device AA:BB:CC:DD:EE:FF DualSense" ;;
devices) echo "Device AA:BB:CC:DD:EE:FF DualSense"; echo "Device 11-22 11-22-33-44-55-66" ;;
*pair\ *) touch "$HH_W/joined" ;;
info*) echo "	Icon: input-gaming"
	[ -e "$HH_W/joined" ] && printf '\tPaired: yes\n\tConnected: yes\n' || printf '\tPaired: no\n\tConnected: no\n'
	[ -e "$HH_W/pairing" ] && printf '\tRSSI: 0xffffffc9 (-55)\n' ;;
esac
exit 0
S
cat > "$HH_W/bin/pactl" <<S
#!/bin/sh
[ -e "$HH_W/sound" ] && echo "	Corked: no"
exit 0
S
key Shift_L
WAYLAND_DISPLAY=$HH_SOCK foot -a steam_app_77 sleep 600 >/dev/null 2>&1 & GAME=$!; HH_PIDS="$HH_PIDS $GAME"
WAYLAND_DISPLAY=$HH_SOCK foot -a player sleep 600 >/dev/null 2>&1 & APP=$!; HH_PIDS="$HH_PIDS $APP"
touch "$HH_W/sound"; sleep 14
ok "sound keeps it awake"               '[ -z "$(dozing)" ]'
rm "$HH_W/sound"
ok "idle: light sleep"                  'until_ 40 "[ -n \"\$(dozing)\" ]"'
sleep 2
ok "it stays asleep"                    '[ -n "$(dozing)" ]'
ok "the game is paused, the app is not" 'stopped $GAME && ! stopped $APP'
ok "the screen is off"                  '! hh_shot rest-dark >/dev/null 2>&1 || [ -n "$(WAYLAND_DISPLAY=$HH_SOCK "$HH_GLUEWC-hyprctl" monitors -j | grep "\"dpmsStatus\": *false")" ]'
F=$(state); hh_pad qam; sleep 1
ok "a button wakes it and does nothing else" '[ -z "$(dozing)" ] && [ "$(state)" = "$F" ]'
ok "the game goes on"                   '! stopped $GAME'
until_ 40 '[ -n "$(dozing)" ]'; kill -9 "$HH_QS"; sleep 1.5
ok "a crashed desktop wakes the game"   '[ -z "$(dozing)" ] && ! stopped $GAME'
hh_stop

export GLUE_IDLE_TICK=
hh_start demo || exit 1
cat > "$HH_W/bin/bluetoothctl" <<S
#!/bin/sh
echo "bluetoothctl \$*" >> "$HH_W/stubs.log"
case "\$*" in
*"scan on") trap 'rm -f "$HH_W/scanning"; exit' TERM; touch "$HH_W/scanning"; sleep 8 & wait; rm -f "$HH_W/scanning" ;;
"devices Connected") echo "Device AA:BB:CC:DD:EE:FF DualSense" ;;
devices) echo "Device AA:BB:CC:DD:EE:FF DualSense"; echo "Device 11:22:33:44:55:66 11-22-33-44-55-66" ;;
# like the real radio: no answer during a search, and the first try is lost
*pair\ *) [ -e "$HH_W/scanning" ] || { [ -e "$HH_W/tried" ] && touch "$HH_W/joined"; touch "$HH_W/tried"; } ;;
info*) echo "	Icon: input-gaming"
	[ -e "$HH_W/joined" ] && printf '\tPaired: yes\n\tConnected: yes\n' || printf '\tPaired: no\n\tConnected: no\n'
	[ -e "$HH_W/pairing" ] && printf '\tRSSI: 0xffffffc9 (-55)\n' ;;
esac
exit 0
S
key Shift_L; hh_shot rest-tip >/dev/null
touch "$HH_W/pairing"
ok "a controller in pairing mode is asked about" 'until_ 40 "state | grep -q \"^front finder\""'
hh_shot rest-ask >/dev/null; key Escape; sleep 9
ok "Esc: not now, and not again"        'state | grep -q "^front home" && ! hh_stublog | grep -q "pair AA"'
rm "$HH_W/pairing"; sleep 18; touch "$HH_W/pairing"
ok "pairing mode again asks again"      'until_ 40 "state | grep -q \"^front finder\""'
key Return; until_ 20 '[ -e "$HH_W/joined" ]'; sleep 2
ok "pairing waits out the search and tries again" '[ -e "$HH_W/joined" ]'
ok "Enter pairs and trusts it"          'hh_stublog | grep -q "NoInputNoOutput pair AA:BB:CC:DD:EE:FF" && hh_stublog | grep -q "trust AA:BB"'
ok "and gives home back"                'state | grep -q "^front home"'
key F2
ok "F2 opens Bluetooth"                 'state | grep -q "settings bluetooth"'
ok "no QML errors"                      '[ -z "$(hh_log)" ]'
[ $fails -eq 0 ] || { hh_log; hh_stublog | tail -20; }

# rest mode's wait
wakeon() {
	PATH="$HH_W/bin:$HH/bin:$HH/pad:$PATH" GLUE_WAKE_PAD_ARGS="-t $HH_W/pad2" glue-handheld-wake </dev/null & P=$!
	sleep 2; kill -0 $P 2>/dev/null || return 1
	timeout 2 sh -c "echo '$1' > '$HH_W/pad2'"; sleep 1
	! kill -0 $P 2>/dev/null
}
mkfifo "$HH_W/pad2"
ok "rest: controllers are switched off, a press wakes" 'wakeon "k 304 1" && hh_stublog | grep -q "disconnect AA:BB"'
ok "rest: a controller over Bluetooth wakes" 'wakeon b'
hh_stop
[ $fails -eq 0 ] && echo "all passed"
exit $fails
