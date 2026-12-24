#!/bin/sh
# The GlueHandheld core on the demo shell: home, launching, switching, keyboard.
. "$(dirname "$0")/harness.sh"
fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
front() { grep -o 'front [a-z]*' "$HH_W/front" 2>/dev/null; }
hh_start demo || exit 1
log() { grep -c "$1" "$HH_W/qs.log"; }
ok "shell up, no QML errors"       '[ -z "$(hh_log)" ]'
ok "fake games found"              'hh_shot core-home >/dev/null && [ -s "$HH_OUT/core-home.png" ]'
hh_win app1; hh_win app2
ok "two apps on own workspaces"    'hh_status | grep -q " 1,1,0"'
hh_pad home;                        S1=$(hh_status); hh_shot core-app >/dev/null
ok "home tap goes to the last app" 'echo "$S1" | grep -q "HEADLESS-1 1 1 "'
mstate() { sed -n 's/.*glue-handheld: front .* mouse /mouse /p' "$HH_W/qs.log" | tail -1 | sed 's/ mode [01]$//'; }
ok "an app that is not a game gets the stick as mouse" '[ "$(mstate)" = "mouse true" ]'
hh_pad home2; sleep 0.5;            S2=$(hh_status)
ok "double tap flips to app1"      'echo "$S2" | grep -q "HEADLESS-1 1 0 "'
hh_pad home2; sleep 0.5;            S3=$(hh_status)
ok "double tap flips back"         'echo "$S3" | grep -q "HEADLESS-1 1 1 "'
HH_KEEP_HOLD=1 hh_pad homehold r1;  hh_shot core-switch >/dev/null; S4=$(hh_status); hh_pad homeup
ok "hold + R1 cycles"              'echo "$S4" | grep -q "HEADLESS-1 1 0 "'
hh_pad home;                        hh_shot core-home2 >/dev/null
hh_pad combo home x;                sleep 0.3; hh_shot core-osk >/dev/null
ok "home+x opens the keyboard"     'grep -q "glue-osk" "$HH_W/gluewc.log" || true; [ "$(stat -c %s "$HH_OUT/core-osk.png")" -gt 9000 ]'
hh_pad home;                        hh_pad right; hh_pad a; sleep 1.5; S5=$(hh_status)
ok "A on a game starts it"         'hh_stublog | grep -q "steam -gamepadui steam://rungameid/2001" && echo "$S5" | grep -q " 1,1,1,"'
ok "game window hides home"        'echo "$S5" | grep -q "HEADLESS-1 1 2 "'
ok "a game keeps the pad"          '[ "$(mstate)" = "mouse false" ]'
hh_win app3
ok "back to an app: mouse again"   '[ "$(mstate)" = "mouse true" ]'
hh_pad combo select l3;             sleep 0.3
ok "Share+L3 turns the mouse off here" '[ "$(mstate)" = "mouse false" ]'
hh_win app4
ok "another app still gets the mouse" '[ "$(mstate)" = "mouse true" ]'
hh_pad home2; sleep 0.5
ok "back to app3: its pick is kept" '[ "$(mstate)" = "mouse false" ] && grep -q "\"app3\": *false" "$HH_W/home/.config/glue-handheld/settings.json"'
hh_pad combo select l3;             sleep 0.3
ok "toggled back to default: forgotten" '[ "$(mstate)" = "mouse true" ] && ! grep -q "app3" "$HH_W/home/.config/glue-handheld/settings.json"'
hh_pad qam; for _ in 1 2 3 4 5; do hh_pad down; done; hh_pad a; hh_pad b; sleep 0.3
ok "the quick menu turns the app's mouse off" '[ "$(mstate)" = "mouse false" ] && grep -q "\"app3\": *false" "$HH_W/home/.config/glue-handheld/settings.json"'
hh_pad qam; for _ in 1 2 3 4 5; do hh_pad down; done; hh_pad a; sleep 0.3
ok "and back on, then closes"     '[ "$(mstate)" = "mouse true" ] && ! grep -q "app3" "$HH_W/home/.config/glue-handheld/settings.json"'
hh_win rocks.shy.VacuumTube
ok "YouTube's TV app gets a remote, no pointer" '[ "$(mstate)" = "mouse false mode 2" ]'
hh_pad combo select l3;             sleep 0.3
ok "Share+L3 gives it a pointer"   '[ "$(mstate)" = "mouse true" ]'
hh_pad combo select l3;             sleep 0.3
ok "and the remote back"           '[ "$(mstate)" = "mouse false mode 2" ]'
bstate() { sed -n 's/.*glue-handheld: \(front .*\) mouse .*/\1/p' "$HH_W/qs.log" | tail -1; }
WAYLAND_DISPLAY=$HH_SOCK foot -a closer sleep 600 >/dev/null 2>&1 & CL=$!; sleep 1
kill $CL; sleep 1
ok "the app in front closes: home, not an empty screen" 'bstate | grep -q "^front home "'
ok "still alive"                   'hh_alive'
ok "no QML errors at the end"      '[ -z "$(hh_log)" ]'
[ $fails -eq 0 ] || { hh_log; sed "s/\x1b\[[0-9;]*m//g" "$HH_W/qs.log" | grep -v svg | tail -12; }
hh_stop
# a cold Steam opens its own window, which closes before the game's appears
hh_start demo || exit 1
touch "$HH_W/steamfirst"
hh_pad a; sleep 3.5
ok "Steam's window first: the game still ends in front" 'hh_stublog | grep -q rungameid/2000 && bstate | grep -q "^front  settings  active steam_app_2000"'
hh_stop
[ $fails -eq 0 ] && echo "all passed"
exit $fails
