#!/bin/sh
# The login screen against a fake greetd: users, desktops, wrong and right password, remembered choice.
HH_OUT=${HH_OUT:-$(cd "$(dirname "$0")" && pwd)/out/greeter}
. "$(dirname "$0")/harness.sh"
fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
T=$(mktemp -d "${TMPDIR:-/tmp}/glue-greeter-test.XXXXXX")
FAKE=
cleanup() { [ -n "$FAKE" ] && kill "$FAKE" 2>/dev/null; hh_stop; rm -rf "$T"; }
trap cleanup EXIT
trap 'exit 1' INT TERM

mkdir -p "$T/home/alice" "$T/home/bob" "$T/data/wayland-sessions" "$T/data/xsessions" "$T/state"
cat > "$T/passwd" <<EOF
root:x:0:0::/root:/bin/bash
greeter:x:973:973:greetd greeter user:/:/bin/bash
alice:x:1000:1000:Alice Moreau,,,:$T/home/alice:/bin/bash
bob:x:1001:1001::$T/home/bob:/bin/zsh
svc:x:1002:1002::/var/lib/svc:/usr/bin/nologin
nobody:x:65534:65534:Nobody:/:/usr/bin/nologin
EOF
python3 -c 'from PIL import Image, ImageDraw
im = Image.new("RGB", (256, 256), (46, 64, 92)); d = ImageDraw.Draw(im)
d.ellipse([78, 48, 178, 148], fill=(236, 200, 170)); d.ellipse([38, 150, 218, 330], fill=(214, 120, 90))
im.save("'"$T"'/home/alice/.face", "PNG")'
desk() { printf '[Desktop Entry]\nName=%s\nExec=%s\n%s\n' "$2" "$3" "$4" > "$T/data/$1.desktop"; }
desk wayland-sessions/glue-home "Glue Home" "glue-handheld-session home" "TryExec=sh"
desk wayland-sessions/gluewc gluewc gluewc-session ""
desk wayland-sessions/hidden "Hidden" nothing "NoDisplay=true"
desk xsessions/missing "Missing" missing "TryExec=/nonexistent/bin"
desk xsessions/glue-gluewin "gluewin (controller)" glue-handheld-gluewin "Type=XSession"
export GLUE_GREETER_PASSWD="$T/passwd" GLUE_GREETER_DATA_DIRS="$T/data" GLUE_GREETER_STATE="$T/state" GREETD_SOCK="$T/greetd.sock"

fake() {
	[ -n "$FAKE" ] && kill "$FAKE" 2>/dev/null
	python3 "$HH/greeter/fake-greetd.py" "$GREETD_SOCK" "$T/$1" & FAKE=$!
	for i in $(seq 50); do [ -S "$GREETD_SOCK" ] && return; sleep 0.1; done
}
qlog() { grep -c "$1" "$HH_W/qs.log"; }
sent() { grep -c "$2" "$T/$1"; }
# Quickshell cancels the session itself after an auth error, and greetd answers that cancel with an error
known='"error_type": "auth_error"|unable to send message: Connection refused'
# glue: g l u e from q, where every login starts
glue() {
	hh_pad down; for i in 1 2 3 4; do hh_pad right; done; hh_pad a
	for i in 1 2 3 4; do hh_pad right; done; hh_pad a
	hh_pad up; hh_pad left; hh_pad left; hh_pad a
	for i in 1 2 3 4; do hh_pad left; done; hh_pad a
}

fake greetd1.log
hh_start "$HH/greeter" 1280x800 || exit 1
hh_shot greeter-users >/dev/null
ok "shell up, no QML errors"            '[ -z "$(hh_log)" ]'
ok "only real users, by uid and shell"  '[ $(qlog "greeter: users alice bob;") = 1 ]'
ok "hidden and missing desktops left out" '[ $(qlog "desktops wayland/glue-home wayland/gluewc x11/glue-gluewin$") = 1 ]'
hh_pad x; hh_pad down; hh_pad a
ok "power off goes through loginctl"    'hh_stublog | grep -qx "loginctl poweroff"'
hh_pad right; hh_pad y; hh_pad down; hh_pad down; hh_shot greeter-desktops >/dev/null; hh_pad a
ok "desktop choice saved for bob"       'grep -q "\"bob\": \"x11/glue-gluewin\"" "$T/state/glue-greeter.json"'
hh_pad a; ok "A opens the password screen, no session yet" '[ ! -s "$T/greetd1.log" ]'
hh_pad a; hh_pad start; sleep 0.5; hh_shot greeter-wrong >/dev/null
ok "wrong password shows an error"      '[ $(qlog "greeter: says Wrong password") = 1 ] && [ $(sent greetd1.log "\"response\": \"q\"") = 1 ]'
ok "not greetd's reply to the cancel"    '[ $(qlog "greeter: says unable") = 0 ] && [ $(sent greetd1.log cancel_session) -ge 1 ]'
glue; hh_shot greeter-typed >/dev/null; hh_pad start; sleep 1
ok "right password starts the session"  '[ $(sent greetd1.log "\"response\": \"glue\"") = 1 ]'
ok "X desktop goes through startx"      'grep -q "\"cmd\": \[\"startx\", \"/usr/bin/env\", \"glue-handheld-gluewin\"\], \"env\": \[\"XDG_SESSION_TYPE=x11\"\]" "$T/greetd1.log"'
ok "greeter quits after start_session"  '! kill -0 "$HH_QS" 2>/dev/null'
ok "no QML errors but the known one"    '[ -z "$(hh_log | grep -vE "$known")" ]'
[ $fails -eq 0 ] || { hh_log; cat "$T/greetd1.log"; }
hh_stop

fake greetd2.log
hh_start "$HH/greeter" 1920x1080 || exit 1
hh_shot greeter-users-1080 >/dev/null
hh_pad a; hh_shot greeter-password-1080 >/dev/null; glue; hh_pad start; sleep 1
ok "last user comes up first"           'grep -q "\"username\": \"bob\"" "$T/greetd2.log"'
ok "bob's desktop is remembered"        'grep -q "\"glue-handheld-gluewin\"" "$T/greetd2.log"'
ok "no QML errors at 1920x1080"         '[ -z "$(hh_log)" ]'
[ $fails -eq 0 ] || { hh_log; cat "$T/greetd2.log"; }
[ $fails -eq 0 ] && echo "all passed"
exit $fails
