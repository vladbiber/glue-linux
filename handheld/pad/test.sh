#!/bin/sh
# Feeds glue-pad a fake pad through a FIFO and checks what it prints.
set -u
D=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/glue-pad.XXXXXX")
PID=
trap 'kill $PID 2>/dev/null; rm -rf "$W"' EXIT
mkfifo "$W/pad" "$W/in"
cat > "$W/binds.conf" <<B
home+y = @keyboard
qam = @quickmenu
select+start = touch $W/ran
select+l3 = @mouse
B
exec 3<>"$W/in"
"$D/glue-pad" -t "$W/pad" -c "$W/binds.conf" <&3 >>"$W/out" 2>"$W/err" &
PID=$!
exec 4>"$W/pad"
sleep 0.2
k() { echo "k $1 $2" >&4; }
a() { echo "a $1 $2" >&4; }
v() { echo "v $1" >&4; }
K() { echo "K $1 $2" >&4; }
mark() { sleep "${2:-0.05}"; echo "-- $1" >> "$W/out"; }
fails=0
# lines printed between two marks
between() { sed -n "/^-- $1\$/,/^-- $2\$/p" "$W/out" | grep -v '^--'; }
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }

mark start
k 304 1; k 304 0;                       mark press
k 316 1; sleep 0.05; k 316 0; sleep 0.4; mark tap
k 316 1; k 316 0; sleep 0.08; k 316 1; sleep 0.05; k 316 0; sleep 0.4; mark double
k 316 1; sleep 0.45; k 311 1; k 311 0; k 310 1; k 310 0; k 316 0; mark hold
k 316 1; sleep 0.05; k 310 1; k 310 0; k 316 0; mark quick
k 316 1; k 316 0; k 304 1; k 304 0;     mark tapthen
a 1 -32768; sleep 0.65; a 1 0;          mark stick
a 16 -1; a 16 0;                        mark hat
a 2 255; a 2 0;                         mark trigger
k 316 1; k 308 1; k 308 0; k 316 0; sleep 0.4; mark bind
k 294 1; k 294 0;                       mark single
k 314 1; k 315 1; k 315 0; k 314 0;     mark cmd 0.3
echo "record 1" >&3; sleep 0.1; k 316 1; k 308 1; a 17 -1; a 17 0; k 308 0; k 316 0; sleep 0.1; echo "record 0" >&3; mark record 0.15
k 314 1; k 317 1; k 317 0; k 314 0; sleep 0.1; echo "mouse 0" >&3; mark mousebind 0.15
echo "mouse 1" >&3; sleep 0.1; k 304 1; k 304 0; sleep 0.1; k 316 1; k 316 0; sleep 0.5; echo "mouse 0" >&3; mark mouse 0.15
echo "mouse 2" >&3; sleep 0.1; k 304 1; k 304 0; k 305 1; k 305 0; a 17 1; a 17 0; sleep 0.1; echo "mouse 0" >&3; mark tv 0.15
echo "home+a = @x" > "$W/binds.conf";   mark reload 0.3
v 054c; k 307 1; k 307 0; k 308 1; k 308 0; mark sony
K 125 1; sleep 0.05; K 125 0; sleep 0.4; mark super
K 125 1; sleep 0.45; K 109 1; K 109 0; K 104 1; K 104 0; K 125 0; mark superhold
K 125 1; K 16 1; K 16 0; K 125 0; sleep 0.4; mark superq
K 125 1; K 28 1; K 28 0; K 125 0; sleep 0.4; mark supertab
K 125 1; K 59 1; K 59 0; K 125 0; sleep 0.4; mark superf1
K 172 1; K 172 0; sleep 0.08; K 172 1; K 172 0; sleep 0.4; mark remote
K 30 1; K 30 0; K 105 1; K 105 0; mark keys
echo b >&4;                             mark air

ok "ready and binds read"     'grep -qx "binds 4" "$W/out" && grep -qx ready "$W/out"'
ok "a press and release"      '[ "$(between start press | tr "\n" ,)" = "press a,release a," ]'
ok "home tap"                 '[ "$(between press tap)" = "home tap" ]'
ok "home double, no tap"      '[ "$(between tap double)" = "home double" ]'
ok "hold, next, prev, release" '[ "$(between double hold | tr "\n" ,)" = "home hold,home next,home prev,home release," ]'
ok "home+l1 before hold time" '[ "$(between hold quick | tr "\n" ,)" = "home hold,home prev,home release," ]'
ok "tap resolves on next press" '[ "$(between quick tapthen | tr "\n" ,)" = "home tap,press a,release a," ]'
ok "stick nav repeats"        '[ "$(between tapthen stick | grep -c "^nav up$")" -ge 3 ]'
ok "hat nav"                  '[ "$(between stick hat)" = "nav left" ]'
ok "analog trigger"           '[ "$(between hat trigger | tr "\n" ,)" = "press l2,release l2," ]'
ok "home+y bind, no home tap" '[ "$(between trigger bind)" = "action keyboard" ]'
ok "single button bind"       '[ "$(between bind single)" = "action quickmenu" ]'
ok "command bind runs"        '[ -e "$W/ran" ]'
ok "record: raw presses, no binds" '[ "$(between cmd record | tr "\n" ,)" = "record 1,press home,press y,press up,release up,release y,release home,record 0," ]'
ok "mouse bind toggles, tells the shell" '[ "$(between record mousebind | head -3 | tr "\n" ,)" = "press select,mouse 1,action mouse," ]'
ok "mouse mode clicks"        '[ "$(between mousebind mouse | tr "\n" ,)" = "mouse 1,u 272 1,u 272 0,home tap,mouse 0," ]'
ok "remote: enter, escape, arrows" '[ "$(between mouse tv | tr "\n" ,)" = "mouse 2,u 28 1,u 28 0,u 1 1,u 1 0,u 108 1,u 108 0,mouse 0," ]'
ok "binds reload on save"     '[ "$(between tv reload)" = "binds 1" ]'
ok "Sony: triangle is y, square x" '[ "$(between reload sony | tr "\n" ,)" = "pad add 054c test,press y,release y,press x,release x," ]'
ok "Super tap is home tap"    '[ "$(between sony super)" = "home tap" ]'
ok "Super held + PgDn/PgUp"   '[ "$(between super superhold | tr "\n" ,)" = "home hold,home next,home prev,home release," ]'
ok "Super+Q is no home"       '[ -z "$(between superhold superq)" ]'
ok "Super+Enter is the home+a bind" '[ "$(between superq supertab)" = "action x" ]'
ok "Super+F1 is QAM, no Home tap" '[ "$(between supertab superf1 | tr "\n" ,)" = "press qam,release qam," ]'
ok "remote Home double"       '[ "$(between superf1 remote)" = "home double" ]'
ok "other keys stay the app's" '[ -z "$(between remote keys)" ]'
ok "a pad over Bluetooth is told" '[ "$(between keys air)" = "bluetooth" ]'
kill -0 $PID 2>/dev/null; ok "still running" '[ $? -eq 0 ]'
[ $fails -eq 0 ] && echo "all passed" || { cat "$W/out"; cat "$W/err"; }
exit $fails
