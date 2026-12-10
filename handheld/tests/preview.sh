#!/bin/sh
# A handheld desktop in a window on the current Wayland desktop, with the bench's fake games and apps.
#   handheld/tests/preview.sh [home|five|four|wave] [WIDTHxHEIGHT]
# Arrows, Enter and Escape move around, the Home key is the pad's Home button; close the window or press Ctrl+C to quit. Power actions only log.
[ -n "$WAYLAND_DISPLAY" ] || { echo "preview: needs a Wayland desktop" >&2; exit 1; }
. "$(dirname "$(readlink -f "$0")")/harness.sh"
HH_NESTED=1
HH_SETTLE=0
hh_start "${1:-home}" "${2:-1280x800}" || exit 1
trap 'hh_stop; exit 0' INT TERM HUP
# gluewc keeps running when its window is closed: stop once the output is gone
while hh_alive && WAYLAND_DISPLAY=$HH_SOCK "${HH_GLUEWC}-msg" status 2>/dev/null | grep -q .; do sleep 1; done
hh_stop
