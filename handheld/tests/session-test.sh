#!/bin/sh
# The login chain on the bench: glue-handheld-session -> gluewc -> glue-handheld-shell -> qs.
# gluewc-session is a stand-in that runs the bench gluewc headless; everything else is real.
HH=${HH:-$(cd "$(dirname "$0")/.." && pwd)}
. "$HH/tests/harness.sh"
fails=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
# descendants of a PID whose command line starts with $2
kids() {
	for c in $(ps -o pid= --ppid "$1"); do
		ps -o args= -p "$c" | grep -q "^$2" && echo "$c"
		kids "$c" "$2"
	done
}
loaded() { cat "$W/state/glue-handheld.log" 2>/dev/null | grep -c 'Configuration Loaded'; }

make -s -C "$HH/pad" glue-pad || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/glue-hh.XXXXXX")
mkdir -p "$W/home/.config/glue-handheld" "$W/home/.config/glue-pad" "$W/state" "$HH_OUT"
mkfifo "$W/pad"
cp "$HH/pad/binds.conf" "$W/home/.config/glue-pad/binds.conf"
echo '{ "steamAutostart": true }' > "$W/home/.config/glue-handheld/settings.json"
printf 'animations = false\noutput = HEADLESS-1 mode=1280x800\n' > "$W/home/.config/glue-handheld/gluewc.conf"
hh_fakesteam "$W/home"
hh_fakeapps "$W"
hh_stubs "$W"
# a laptop with a TV in: the TV mirrors the built-in panel
mkdir -p "$W/drm/card1-HDMI-A-1" "$W/drm/card2-eDP-1" "$W/drm/card2-DP-3"
echo connected | tee "$W/drm/card1-HDMI-A-1/status" > "$W/drm/card2-eDP-1/status"; echo disconnected > "$W/drm/card2-DP-3/status"
check "a TV mirrors the laptop panel" "[ \"\$(HOME=$W GLUE_DMI_DIR=$W GLUE_DRM_DIR=$W/drm $HH/bin/glue-handheld-output)\" = 'output = * mirror=eDP-1' ]"
check "no panel, no mirror" "[ -z \"\$(HOME=$W GLUE_DMI_DIR=$W GLUE_DRM_DIR=$W/none $HH/bin/glue-handheld-output)\" ]"
cat > "$W/bin/gluewc-session" <<EOF
#!/bin/sh
echo "gluewc-session \$*" >> "$W/stubs.log"
cp "\$GLUEWC_CONFIG" "$W/session.conf"
export XDG_SESSION_TYPE=wayland
exec "$HH_GLUEWC" -d "\$@" 2>"$W/gluewc.log"
EOF
chmod +x "$W/bin/gluewc-session"
before=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | sort)
env HOME="$W/home" XDG_CONFIG_HOME="$W/home/.config" XDG_STATE_HOME="$W/state" XDG_DATA_HOME="$W/home/.local/share" \
	XDG_DATA_DIRS="$W/share" PATH="$W/bin:$HH/bin:$HH/pad:$PATH" GLUE_HANDHELD_DATA="$HH" \
	WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WAYLAND_DISPLAY= DISPLAY= \
	PIPEWIRE_REMOTE=glue-hh-none GLUE_PAD="$HH/pad/glue-pad" GLUE_PAD_ARGS="-t $W/pad" GLUE_HANDHELD_DRYRUN=1 \
	QT_QPA_PLATFORM=wayland glue-handheld-session demo >/dev/null 2>&1 &
HH_GW=$!
HH_PIDS=$HH_GW
HH_W=$W
SOCK=
for i in $(seq 100); do
	SOCK=$(sed -n "s/.*Running compositor on wayland display '\(wayland-[0-9]*\)'.*/\1/p" "$W/gluewc.log" 2>/dev/null)
	[ -n "$SOCK" ] && break
	sleep 0.1
done
if [ -z "$SOCK" ] || [ "$SOCK" = wayland-0 ] || echo "$before" | grep -qx "$SOCK"; then
	echo "FAIL bench socket '$SOCK'"; hh_stop; exit 1
fi
HH_SOCK=$SOCK
for i in $(seq 100); do [ "$(loaded)" -ge 1 ] && break; sleep 0.1; done
sleep 1.5

check "session config has the handheld base" "grep -q '^handheld *= *true' '$W/session.conf'"
check "user overrides come last" "tail -1 '$W/session.conf' | grep -q HEADLESS-1"
check "gluewc starts the desktop" "grep -q 'gluewc-session -s glue-handheld-shell demo' '$W/stubs.log'"
check "desktop loaded" "[ \$(loaded) -ge 1 ]"
check "Steam started silently" "grep -q '^steam -silent' '$W/stubs.log'"

SH=$(kids "$HH_GW" /bin/sh | head -1)
QS=$(kids "$HH_GW" qs | head -1)
HH_PIDS="$HH_PIDS $SH"
check "the desktop runs under the session" "[ -n '$QS' ]"
[ -n "$QS" ] && kill "$QS"
for i in $(seq 100); do [ "$(loaded)" -ge 2 ] && break; sleep 0.1; done
check "a crashed desktop comes back" "[ \$(loaded) -ge 2 ]"
sleep 1.5
QS2=$(kids "$HH_GW" qs | head -1)
check "new desktop process" "[ -n '$QS2' ] && [ '$QS2' != '$QS' ]"
hh_pad right
hh_pad a
sleep 1.5
check "the pad drives the new desktop" "grep -q 'steam -gamepadui steam://rungameid/2001' '$W/stubs.log'"
hh_shot session-restarted >/dev/null
errs=$(sed 's/\x1b\[[0-9;]*m//g' "$W/state/glue-handheld.log" | grep -iE 'TypeError|ReferenceError|qml.*error' | head -5)
check "no QML errors" "[ -z \"\$errs\" ]"
[ -n "$errs" ] && echo "$errs"

hh_stop
rm -f "$XDG_RUNTIME_DIR/glue-handheld-gluewc.conf"
[ "$fails" = 0 ] && echo "all passed"
exit "$fails"
