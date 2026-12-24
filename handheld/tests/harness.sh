# Headless bench for the handheld desktops. Source it from sh/bash:
#   . ~/glue-linux/handheld/tests/harness.sh
#   hh_start home 1280x800       # a shell under handheld/shells, or a path
#   hh_win app1; hh_pad home; hh_shot home-01
#   hh_stop
# Own gluewc, own socket, own HOME and config dirs: the live session is never touched.
# Screenshots land in $HH_OUT (default handheld/tests/out). Power actions only log.
HH=${HH:-$HOME/glue-linux/handheld}
HH_OUT=${HH_OUT:-$HH/tests/out}
HH_PIDS=
# the gluewc build with handheld mode; the installed one may be older
HH_GLUEWC=${HH_GLUEWC:-$( [ -x "$HOME/gluewc/gluewc" ] && echo "$HOME/gluewc/gluewc" || command -v gluewc)}

hh_die() { echo "harness: $*" >&2; hh_stop; return 1; }

# a fake Steam library with drawn covers, in the bench HOME
hh_fakesteam() {
	python3 - "$1" <<'PY'
import sys, colorsys
from pathlib import Path
import subprocess
from PIL import Image, ImageDraw, ImageFont
fp = subprocess.run(["fc-match", "-f", "%{file}", "Noto Sans:bold"], capture_output=True, text=True).stdout
font = ImageFont.truetype(fp, 120) if fp.endswith((".ttf", ".otf")) else ImageFont.load_default(120)
home = Path(sys.argv[1]); s = home / ".local/share/Steam"
games = [("2000", "Skyline Drift"), ("2001", "Hollow Pines"), ("2002", "Neon Harbor"),
         ("2003", "Ember Knights"), ("2004", "Tidebreaker"), ("2005", "Paper Comets"),
         ("2006", "Iron Orchard"), ("2007", "Quiet Signal")]
(s / "steamapps").mkdir(parents=True, exist_ok=True)
for i, (appid, name) in enumerate(games):
    (s / "steamapps" / f"appmanifest_{appid}.acf").write_text(
        f'"AppState"\n{{\n\t"appid"\t\t"{appid}"\n\t"name"\t\t"{name}"\n\t"StateFlags"\t\t"4"\n\t"LastPlayed"\t\t"{1765000000 - i * 86400}"\n}}\n')
    d = s / "appcache/librarycache" / appid; d.mkdir(parents=True, exist_ok=True)
    r, g, b = (int(c * 255) for c in colorsys.hsv_to_rgb(i / len(games), 0.55, 0.75))
    for fname, (w, h) in {"library_600x900.jpg": (600, 900), "header.jpg": (460, 215), "library_hero.jpg": (1920, 620)}.items():
        im = Image.new("RGB", (w, h))
        dr = ImageDraw.Draw(im)
        for y in range(h):
            k = y / h
            dr.line([(0, y), (w, y)], fill=(int(r * (1 - k * 0.7)), int(g * (1 - k * 0.7)), int(b * (1 - k * 0.5))))
        dr.ellipse([w * 0.55, h * 0.1, w * 1.2, h * 0.1 + w * 0.65], fill=(min(r + 60, 255), min(g + 60, 255), min(b + 60, 255)))
        dr.text((w * 0.08, h * 0.8), name.upper(), fill=(255, 255, 255))
        im.save(d / fname, quality=85)
    # tightly cropped like Steam's logos, so the shells size it the way they will on a device
    logo = Image.new("RGBA", (1400, 200), (0, 0, 0, 0))
    ImageDraw.Draw(logo).text((10, 10), name.upper(), font=font, fill=(255, 255, 255, 255))
    logo.crop(logo.getbbox()).save(d / "logo.png")
PY
}

# a few desktop apps that open a bench window when launched
hh_fakeapps() {
	mkdir -p "$1/home/.local/share/applications" "$1/share"
	for d in icons pixmaps; do ln -s "/usr/share/$d" "$1/share/$d"; done
	while IFS='|' read -r id name icon; do
		printf '[Desktop Entry]\nType=Application\nName=%s\nIcon=%s\nExec=foot -a %s sleep 600\n' \
			"$name" "$icon" "$id" > "$1/home/.local/share/applications/$id.desktop"
	done <<-APPS
	web|Web Browser|web-browser
	files|Files|system-file-manager
	music|Music|multimedia-audio-player
	terminal|Terminal|utilities-terminal
	settings|Settings|preferences-system
	videos|Videos|video-x-generic
	APPS
	# like Spotify's Flatpak: the window goes by another name than the desktop file
	printf 'StartupWMClass=files-window\n' >> "$1/home/.local/share/applications/files.desktop"
	sed -i 's/foot -a files /foot -a files-window /' "$1/home/.local/share/applications/files.desktop"
	# HH_APPS=N: N more, for a library as long as a real install's
	i=0; while [ "$i" -lt "${HH_APPS:-0}" ]; do i=$((i + 1))
		printf '[Desktop Entry]\nType=Application\nName=Zz App %03d\nIcon=application-x-executable\nExec=true\n' "$i" \
			> "$1/home/.local/share/applications/zz$i.desktop"; done
}

# stand-ins so the bench never touches the host's volume, screen, network,
# power or a real Steam; every call is logged to $W/stubs.log
hh_stubs() {
	mkdir -p "$1/bin"
	for t in wpctl brightnessctl nmcli loginctl systemctl poweroff reboot shutdown rfkill bluetoothctl pactl flatpak curl; do
		cat > "$1/bin/$t" <<-STUB
		#!/bin/sh
		echo "$t \$*" >> "$1/stubs.log"
		case "$t \$*" in
		"brightnessctl -m"*) echo "panel,backlight,600,60%,1000";;
		nmcli*general*) echo connected; echo "yes:72:Bench Wifi";;
		nmcli*SECURITY*) printf 'yes:72:WPA2:Bench Wifi\nno:58:WPA2:Cafe Corner\nno:31::Library Guest\n';;
		nmcli*"connection show"*) echo "Bench Wifi:802-11-wireless";;
		"flatpak info"*) exit 1;;
		esac
		exit 0
		STUB
	done
	# a game "starts": a window with the app id Steam gives games
	cat > "$1/bin/steam" <<-STUB
	#!/bin/sh
	echo "steam \$*" >> "$1/stubs.log"
	id=\$(echo "\$*" | sed -n 's/.*rungameid\/\([0-9]*\).*/\1/p')
	# like a cold start: Steam's own window opens and closes before the game's
	[ -n "\$id" ] && [ -e "$1/steamfirst" ] && { foot -a steam -T Steam sleep 0.6 & sleep 1.5; }
	[ -n "\$id" ] && exec foot -a "steam_app_\$id" -T "game \$id" sleep 600
	exit 0
	STUB
	chmod +x "$1/bin/"*
}

hh_start() {
	shell=$1 size=${2:-1280x800}
	case $shell in /*) ;; *) shell=$HH/shells/$shell ;; esac
	[ -f "$shell/shell.qml" ] || { echo "harness: no $shell/shell.qml" >&2; return 1; }
	make -s -C "$HH/pad" glue-pad || return 1
	W=$(mktemp -d "${TMPDIR:-/tmp}/glue-hh.XXXXXX")
	mkdir -p "$W/home/.config/glue-handheld" "$W/home/.config/glue-pad" "$W/state" "$HH_OUT"
	mkfifo "$W/pad"
	cp "$HH/pad/binds.conf" "$W/home/.config/glue-pad/binds.conf"
	[ -n "${HH_SETTINGS:-}" ] && printf '%s\n' "$HH_SETTINGS" > "$W/home/.config/glue-handheld/settings.json"
	hh_fakesteam "$W/home" || return 1
	hh_fakeapps "$W"
	hh_stubs "$W"
	# HH_NESTED=1: a window on the current Wayland desktop instead of headless
	be=headless rd=pixman out=HEADLESS-1 parent=
	[ -n "${HH_NESTED:-}" ] && be=wayland rd=auto out=WL-1 parent=$WAYLAND_DISPLAY
	{ cat "$HH/session/gluewc.conf"; echo "output = $out mode=$size"
	  if [ -n "${HH_NESTED:-}" ]; then
		# the outer desktop keeps Super: the Home key stands in for the pad's Home button
		echo "bind_insert = Home = spawn:echo k 316 1 > $W/pad; sleep 0.05; echo k 316 0 > $W/pad"
	  else echo "animations = false"; fi; } > "$W/gluewc.conf"
	before=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | sort)
	env HOME="$W/home" XDG_CONFIG_HOME="$W/home/.config" XDG_STATE_HOME="$W/state" GLUEWC_CONFIG="$W/gluewc.conf" \
		WLR_BACKENDS=$be WLR_RENDERER=$rd WLR_LIBINPUT_NO_DEVICES=1 WAYLAND_DISPLAY=$parent DISPLAY= \
		"$HH_GLUEWC" -d >"$W/gluewc.log" 2>&1 &
	HH_GW=$!
	HH_PIDS="$HH_GW"
	SOCK=
	for i in $(seq 100); do
		SOCK=$(sed -n "s/.*Running compositor on wayland display '\(wayland-[0-9]*\)'.*/\1/p" "$W/gluewc.log")
		[ -n "$SOCK" ] && break
		sleep 0.1
	done
	[ -n "$SOCK" ] && [ "$SOCK" != wayland-0 ] || { hh_die "bad socket '$SOCK'"; return 1; }
	echo "$before" | grep -qx "$SOCK" && { hh_die "socket $SOCK is not new"; return 1; }
	kill -0 "$HH_GW" 2>/dev/null || { hh_die "gluewc died"; return 1; }
	export HH_SOCK=$SOCK HH_W=$W
	# gluewc adds the seat keyboard with the first virtual keyboard; that first key is lost
	WAYLAND_DISPLAY="$SOCK" wtype -s 50 2>/dev/null || true
	env HOME="$W/home" XDG_CONFIG_HOME="$W/home/.config" XDG_STATE_HOME="$W/state" XDG_DATA_HOME="$W/home/.local/share" XDG_DATA_DIRS="$W/share" WAYLAND_DISPLAY="$SOCK" DISPLAY= \
		QT_QPA_PLATFORM=wayland QML_IMPORT_PATH="$HH/qml" PATH="$W/bin:$HH/bin:$HH/pad:$PATH" PIPEWIRE_REMOTE=glue-hh-none \
		HYPRLAND_INSTANCE_SIGNATURE="gluewc-$SOCK" GLUE_PAD="$HH/pad/glue-pad" GLUE_PAD_ARGS="-t $W/pad" GLUE_HANDHELD_DRYRUN=1 GLUE_HANDHELD_DATA="$HH" \
		qs -p "$shell" >"$W/qs.log" 2>&1 &
	HH_QS=$!
	HH_PIDS="$HH_PIDS $HH_QS"
	for i in $(seq 100); do
		grep -q 'Configuration Loaded' "$W/qs.log" && break
		kill -0 "$HH_QS" 2>/dev/null || { cat "$W/qs.log" >&2; hh_die "qs died"; return 1; }
		sleep 0.1
	done
	sleep "${HH_SETTLE:-1.5}"
}

# hh_pad a | b | x | y | l1 | r1 | l2 | r2 | select | start | qam | l3 | r3
#        up | down | left | right | home | home2 (double) | homehold BUTTON... | combo B1 B2 | raw k|a CODE VALUE
hh_pad() {
	p() { timeout 2 sh -c "echo '$1' > '$HH_W/pad'"; }
	code() {
		case $1 in a) echo 304;; b) echo 305;; x) echo 307;; y) echo 308;; l1) echo 310;; r1) echo 311;;
		l2) echo 312;; r2) echo 313;; select) echo 314;; start) echo 315;; home) echo 316;;
		l3) echo 317;; r3) echo 318;; qam) echo 294;; esac
	}
	case $1 in
	up) p "a 17 -1"; p "a 17 0";;
	down) p "a 17 1"; p "a 17 0";;
	left) p "a 16 -1"; p "a 16 0";;
	right) p "a 16 1"; p "a 16 0";;
	home) p "k 316 1"; sleep 0.05; p "k 316 0"; sleep 0.35;;
	home2) p "k 316 1"; sleep 0.04; p "k 316 0"; sleep 0.08; p "k 316 1"; sleep 0.04; p "k 316 0";;
	homehold) shift; p "k 316 1"; sleep 0.45
		for b in "$@"; do c=$(code "$b"); p "k $c 1"; sleep 0.05; p "k $c 0"; sleep 0.25; done
		[ -n "${HH_KEEP_HOLD:-}" ] || p "k 316 0";;
	homeup) p "k 316 0";;
	combo) c1=$(code "$2") c2=$(code "$3"); p "k $c1 1"; sleep 0.05; p "k $c2 1"; sleep 0.05; p "k $c2 0"; sleep 0.05; p "k $c1 0";;
	raw) p "$2 $3 $4";;
	*) c=$(code "$1"); [ -n "$c" ] || { echo "harness: unknown button $1" >&2; return 1; }
	   p "k $c 1"; sleep 0.05; p "k $c 0";;
	esac
	sleep "${HH_STEP:-0.25}"
}

# a window that stays open; APPID shows in the switcher and running lists
hh_win() {
	WAYLAND_DISPLAY=$HH_SOCK foot -a "${1:-app}" -T "${2:-${1:-app}}" sleep 600 >/dev/null 2>&1 &
	HH_PIDS="$HH_PIDS $!"
	sleep "${HH_WINWAIT:-1}"
}

hh_stublog() { cat "$HH_W/stubs.log" 2>/dev/null; }
hh_shot() { WAYLAND_DISPLAY=$HH_SOCK grim "$HH_OUT/$1.png" && echo "$HH_OUT/$1.png"; }
hh_status() { WAYLAND_DISPLAY=$HH_SOCK "${HH_GLUEWC}-msg" status 2>/dev/null | head -1; }
# QML warnings and errors from the shell
hh_log() { sed 's/\x1b\[[0-9;]*m//g' "$HH_W/qs.log" | grep -iE 'warn|error|TypeError|ReferenceError|failed' | grep -vE 'qt\.qpa|qt\.svg|File does not exist|dropped operation|pipewire context|"org.bluez"' | tail -${1:-30}; }
hh_alive() { kill -0 "$HH_QS" 2>/dev/null && kill -0 "$HH_GW" 2>/dev/null; }

hh_stop() {
	for p in $HH_PIDS; do kill "$p" 2>/dev/null; done
	for p in $HH_PIDS; do wait "$p" 2>/dev/null; done
	HH_PIDS=
	# apps the shell launched exit with the compositor a moment later
	[ -n "${HH_W:-}" ] && [ -z "${HH_KEEP:-}" ] && { rm -rf "$HH_W" 2>/dev/null || { sleep 0.5; rm -rf "$HH_W"; }; }
	return 0
}
