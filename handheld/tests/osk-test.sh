#!/bin/sh
# On-screen keyboard: Paste reaches a terminal, which wants Ctrl+Shift+V.
. "$(dirname "$0")/harness.sh"
fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
hh_start demo || exit 1
WAYLAND_DISPLAY=$HH_SOCK foot -a foot sh -c "cat > $HH_W/typed" >/dev/null 2>&1 & T=$!; sleep 1.2; hh_pad home; sleep 0.5
printf lipit | WAYLAND_DISPLAY=$HH_SOCK wl-copy; sleep 0.3
hh_pad combo home x; sleep 0.4
for _ in 1 2 3; do hh_pad down; done; for _ in 1 2 3 4 5 6; do hh_pad right; done
hh_shot osk >/dev/null
hh_pad a; sleep 0.6; hh_pad start; sleep 0.5
ok "Paste in a terminal" 'grep -qx lipit "$HH_W/typed"'
ok "no QML errors" '[ -z "$(hh_log)" ]'
kill $T; hh_stop
[ $fails -eq 0 ] && echo "all passed"
exit $fails
