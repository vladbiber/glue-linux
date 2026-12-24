#!/bin/sh
# The shared panels on the demo shell: quick menu and settings, driven only by the pad.
HH_OUT=${HH_OUT:-$HOME/glue-linux/handheld/tests/out/panels}
. "$(dirname "$0")/harness.sh"
fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
# what the demo shell last logged: front, open settings section, mouse mode
state() { sed -n 's/.*glue-handheld: front /front /p' "$HH_W/qs.log" | tail -1; }
stubs() { hh_stublog | grep -c -- "$1"; }
binds() { cat "$HH_W/home/.config/glue-pad/binds.conf"; }
json() { cat "$HH_W/home/.config/glue-handheld/settings.json" 2>/dev/null; }
press() { for b in "$@"; do hh_pad "$b"; done; }
down() { i=0; while [ $i -lt "$1" ]; do hh_pad down; i=$((i+1)); done; }
# the quick menu rows: volume brightness wifi bluetooth keyboard mouse settings power
rows=6     # before Settings
settings() { press qam; down $rows; press a; sleep 0.5; }

hh_start demo 1280x800 || exit 1
# the headless seat has no keyboard until the first virtual one, and that first key is lost
WAYLAND_DISPLAY=$HH_SOCK wtype -k Shift_L
ok "shell up, no QML errors"            '[ -z "$(hh_log)" ]'

press qam;                               sleep 0.4; hh_shot qm-1280 >/dev/null
ok "QAM opens the quick menu"           'state | grep -q "^front quickmenu"'
press down right;                        sleep 0.3
ok "right raises the brightness"        '[ "$(stubs "brightnessctl -q set 65%")" = 1 ]'
press b
ok "B closes it"                        'state | grep -q "^front home"'
hh_pad combo home start;                 sleep 0.3
ok "Home+Start opens it"                'state | grep -q "^front quickmenu"'
down 7; press a down a;                  hh_shot qm-power >/dev/null
ok "power waits for a second A"         '! grep -q "glue-handheld: power" "$HH_W/qs.log"'
press a;                                 sleep 0.3
ok "second A suspends and closes"       'grep -q "glue-handheld: power suspend" "$HH_W/qs.log" && state | grep -q "^front home"'
press qam; down 4; press a;              sleep 0.3
ok "keyboard toggle shows the OSK"      'state | grep -q "^front keyboard"'
hh_pad home;                             press qam; down 5; press a; sleep 0.3
ok "mouse toggle turns mouse mode on"   'state | grep -q "mouse true mode"'
hh_pad combo home select;                sleep 0.3
ok "Home+Select turns it off"           'state | grep -q "mouse false mode"'

settings;                                hh_shot settings-list >/dev/null
ok "Settings opens settings"            'state | grep -q "^front settings settings wallpaper"'
press r1 r1;                             S1=$(state); press l1
ok "R1 and L1 switch sections"          'echo "$S1" | grep -q "settings steam" && state | grep -q "settings controller"'
press l1 a right right;                  hh_shot wallpaper-focus >/dev/null; press a; sleep 0.5
ok "A sets the wallpaper"               'json | grep -q "\"wallpaper\": *\".*/wallpapers/bokeh-night.jpg\""'
press b b;                               sleep 1; hh_shot home-wallpaper >/dev/null
ok "B goes back, then closes"           'state | grep -q "^front home"'

settings; press r1 a a;                  sleep 0.3; hh_shot bind-record >/dev/null
hh_pad combo home a;                     sleep 0.4; hh_shot bind-pick >/dev/null
down 9; press a;                         sleep 0.5
ok "a recorded Home+A gets a preset"    'binds | grep -qx "home+a = brightnessctl -q set 5%+"'
press b b;                               n=$(stubs "brightnessctl -q set 5%+")
hh_pad combo home a;                     sleep 0.5
ok "glue-pad runs the new bind"         '[ "$(stubs "brightnessctl -q set 5%+")" = $((n+1)) ]'
settings; press r1 a a;                  hh_pad combo home l1; sleep 0.4; hh_shot bind-refused >/dev/null
ok "Home+L1 is refused"                 '! binds | grep -q "^home+l1"'
press a;                                 hh_pad combo home b; sleep 0.4
down 11; press a;                        sleep 0.5; press a right a; sleep 0.4; hh_shot bind-custom >/dev/null; press start; sleep 0.5
ok "custom command typed on the OSK"    'binds | grep -qx "home+b = qw"'
down 14; press a;                        hh_shot bind-edit >/dev/null; press down a; sleep 0.5
ok "Delete removes the bind"            '! binds | grep -q "^home+b" && binds | grep -q "^home+a" && binds | head -1 | grep -q "^#"'

press r1 a a;                            sleep 0.3
ok "Steam autostart toggles"            'json | grep -q "\"steamAutostart\": *true"'
press down down a;                       sleep 3; hh_shot tvapps >/dev/null
ok "TV apps install from Flathub, per user" 'hh_stublog | grep -q "flatpak install --user --noninteractive flathub rocks.shy.VacuumTube"'
ok "Netflix lands in the library"       'grep "glue-handheld-apps:" "$HH_W/qs.log" | tail -1 | grep -q "Netflix.*Twitch\|Twitch.*Netflix"'
press b r1 a left;                       sleep 0.3
ok "display brightness slider"          '[ "$(stubs "brightnessctl -q set 60%")" = 1 ]'
press b r1 r1;                           sleep 1; hh_shot network >/dev/null
ok "Wi-Fi scan runs while it is open"   'hh_stublog | grep -q "nmcli -t -f ACTIVE,SIGNAL,SECURITY,SSID dev wifi list"'
press a down a;                          sleep 0.5; hh_shot network-prompt >/dev/null
press a right a right a;                 sleep 0.4; hh_shot network-typed >/dev/null; press start; sleep 0.8
# the OSK keeps its cursor: it is still on w from the command above
ok "password typed on the OSK joins"    'hh_stublog | grep -qx "nmcli dev wifi connect Cafe Corner password wer"'
press down a;                            sleep 0.8
ok "an open network needs no password"  'hh_stublog | grep -qx "nmcli dev wifi connect Library Guest"'
hh_shot network-done >/dev/null
press b r1;                              sleep 0.5; hh_shot bluetooth >/dev/null
ok "Bluetooth has its section"          'state | grep -q "settings bluetooth"'
press r1;                                scans=$(stubs "SECURITY")
press a down down a;                     hh_shot settings-power >/dev/null
ok "power asks before acting"           '! grep -q "glue-handheld: power reboot" "$HH_W/qs.log"'
press b r1;                              sleep 0.5; hh_shot about >/dev/null; press a
ok "A on About changes nothing"         'state | grep -q "settings about"'
press l1 a down down a a;                     sleep 0.3
ok "restart after the second A"         'grep -q "glue-handheld: power reboot" "$HH_W/qs.log" && state | grep -q "^front home"'
sleep 10
ok "no Wi-Fi scans once it is closed"   '[ "$(stubs "SECURITY")" = "$scans" ]'

# a keyboard as the remote: Super+F1 over an app, then arrows and Esc in the menu
key() { WAYLAND_DISPLAY=$HH_SOCK wtype -k "$1"; sleep 0.3; }
hh_win kbapp; hh_pad home;               n=$(stubs "brightnessctl -q set 65%")
hh_pad raw K 125 1; hh_pad raw K 59 1; hh_pad raw K 59 0; hh_pad raw K 125 0; sleep 0.3
ok "Super+F1 opens the quick menu over an app" 'state | grep -q "^front quickmenu"'
key Down; key Right
ok "arrows drive it"                    '[ "$(stubs "brightnessctl -q set 65%")" = $((n+1)) ]'
key Escape
ok "Esc gives the app back"             'state | grep -q "^front  .* active kbapp"'
ok "still alive"                        'hh_alive'
ok "no QML errors at the end"           '[ -z "$(hh_log)" ]'
[ $fails -eq 0 ] || { hh_log; hh_stublog | tail -8; }
hh_stop

export GLUE_GLASSES=1; rows=8
HH_SETTINGS='{ "tv": true }' hh_start demo 1920x1080 || exit 1
# with glasses on: the quick menu has their switch, Display the TV's size and place
tvstate() { cat "$HH_W/state/gluewc/tv" 2>/dev/null; }
ok "the glasses' TV is on in gluewc"    '[ "$(tvstate)" = "1 85 0 0" ]'
settings
press r1 r1 r1 a down down right right;  sleep 0.4; hh_shot tv-1920 >/dev/null
ok "the size slider reaches gluewc"     '[ "$(tvstate)" = "1 95 0 0" ]'
press down right;                        sleep 0.4
ok "and the height"                     '[ "$(tvstate)" = "1 95 0 2" ]'
press b b
WAYLAND_DISPLAY=$HH_SOCK wtype -k Shift_L
press qam;                               sleep 0.4; hh_shot qm-1920 >/dev/null
press b;                                 settings; hh_shot wallpaper-1920 >/dev/null
press r1 a;                              hh_shot controller-1920 >/dev/null
press b r1 r1 r1 r1;                     sleep 1; press a down a; sleep 0.5; press a right a; hh_shot network-prompt-1920 >/dev/null
press start b r1 r1 r1;                  sleep 0.5; hh_shot about-1920 >/dev/null
ok "1920x1080: no QML errors"           '[ -z "$(hh_log)" ]'
[ $fails -eq 0 ] || hh_log
hh_stop
[ $fails -eq 0 ] && echo "all passed"
exit $fails
