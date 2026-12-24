#!/bin/sh
# Glue Four on the bench: launch, open apps first, switcher, function area, library, options, folders,
# PlayStation hints, then no games + 300 apps: empty Games tab, long list, the last launched app first.
. "$(dirname "$0")/harness.sh"
fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
# r,g,b of one pixel in a shot
px() { python3 -c "from PIL import Image; print(*Image.open('$HH_OUT/$1.png').convert('RGB').getpixel(($2, $3)))"; }
white() { set -- $(px "$@"); [ "$1" -gt 220 ] && [ "$2" -gt 220 ] && [ "$3" -gt 220 ]; }
bluish() { set -- $(px "$@"); [ "$3" -gt $(($1 + 50)) ]; }
green() { set -- $(px "$@"); [ "$2" -gt 200 ] && [ "$1" -lt 140 ]; }
# any white pixel in column X from row Y0 to Y1
whitecol() { python3 -c "from PIL import Image; im = Image.open('$HH_OUT/$1.png').convert('RGB'); exit(not any(min(im.getpixel(($2, y))) > 220 for y in range($3, $4)))"; }
# right end of the white text in the hint bar
hintend() { python3 -c "from PIL import Image; im = Image.open('$HH_OUT/$1.png').convert('RGB'); print(max([x for x in range(im.width) for y in range(704, 740) if min(im.getpixel((x, y))) > 200] or [0]))"; }
layers() { grep -c "new layer_surface" "$HH_W/gluewc.log"; }
settings() { cat "$HH_W/home/.config/glue-handheld/settings.json" 2>/dev/null; }
recents() { settings | python3 -c "import json, sys; print(*json.load(sys.stdin)['recents'])"; }

hh_start four || exit 1
ok "shell up, no QML errors"            '[ -z "$(hh_log)" ]'
hh_shot four-home >/dev/null
ok "home is the blue backdrop"          'bluish four-home 60 600'

hh_pad a; sleep 1.5;                     S1=$(hh_status)
ok "A starts the first game"            'hh_stublog | grep -q "rungameid/2000" && echo "$S1" | grep -q "HEADLESS-1 1 0 1,"'
hh_win web "Web Browser"
hh_pad home;                             hh_shot four-running >/dev/null
ok "running app gets its mark"          'green four-running 394 174'
ok "row keeps the other games after a launch" '! bluish four-running 720 230'
hh_pad right; hh_pad a; sleep 0.5;      S2=$(hh_status)
ok "second tile is the running game, resumed not relaunched" 'echo "$S2" | grep -q "HEADLESS-1 1 0 " && [ "$(hh_stublog | grep -c rungameid/2000)" -eq 1 ]'

HH_KEEP_HOLD=1 hh_pad homehold r1;      hh_shot four-switcher >/dev/null; S3=$(hh_status); hh_pad homeup
ok "hold + R1 shows the switcher and cycles" 'echo "$S3" | grep -q "HEADLESS-1 1 1 " && bluish four-switcher 60 400'

hh_pad home; hh_pad up; sleep 0.4;      hh_shot four-func >/dev/null
for i in 1 2 3 4 5; do hh_pad right; done
hh_pad a;                                hh_shot four-power >/dev/null; hh_pad down; hh_pad a; sleep 0.3
ok "function area: Power > Sleep"       'grep -q "glue-handheld: power suspend" "$HH_W/qs.log"'
L=$(layers); for i in 1 2 3 4; do hh_pad left; done; hh_pad a; sleep 0.5
ok "function area: Wallpaper opens settings" '[ "$(layers)" -gt "$L" ]'
hh_pad b; sleep 0.3

hh_pad left; hh_pad a; sleep 0.4;       hh_shot four-lib >/dev/null
hh_pad r1; sleep 0.4;                    hh_shot four-lib-apps >/dev/null
ok "library opens on Games"             'white four-lib 92 160 && ! white four-lib 92 220'
ok "R1 switches to Apps"                'white four-lib-apps 92 220 && ! white four-lib-apps 92 160'
hh_pad l1; sleep 0.3;                    hh_shot four-lib-games >/dev/null
ok "L1 goes back to Games"              'white four-lib-games 92 160'
hh_pad right; hh_pad down; sleep 0.3;   hh_shot four-lib-moved >/dev/null
ok "d-pad moves in the grid"            '! white four-lib-moved 394 160 && white four-lib-moved 660 300'
hh_pad left; hh_pad left; sleep 0.3;    hh_shot four-lib-side >/dev/null
ok "left from the first column focuses Games / Apps" 'white four-lib-side 100 145 && ! white four-lib-side 394 300'
hh_pad down; sleep 0.3;                  hh_shot four-lib-side2 >/dev/null
ok "down on the column picks Apps"      'white four-lib-side2 100 205 && ! white four-lib-side2 100 145'
hh_pad right; sleep 0.3;                 hh_shot four-lib-apps2 >/dev/null
ok "right enters the Apps grid"         'white four-lib-apps2 394 160 && white four-lib-apps2 92 220 && ! white four-lib-apps2 100 205'

hh_pad start; sleep 0.3;                 hh_shot four-options >/dev/null; hh_pad a; sleep 0.5
ok "options: pin to home"               'settings | tr -d " \n" | grep -q "\"pins\":\[\"app:files\""'
hh_pad start; hh_pad down; hh_pad a; hh_pad a; sleep 0.5; hh_shot four-name >/dev/null
# first wtype key after start is dropped by the bench compositor, so type twice
hh_pad a; sleep 0.3; hh_pad a; sleep 0.3; hh_pad start; sleep 0.8
ok "options: new folder named on the keyboard" 'settings | tr -d " \n" | grep -Eq "\"apps\":\[\"app:files\"\],\"name\":\"q+\""'

hh_pad b; sleep 0.3;                     hh_shot four-home2 >/dev/null
hh_pad raw v 054c; sleep 0.4;            hh_shot four-home-ps >/dev/null
ok "Sony pad: hints switch to the PlayStation labels" '[ "$(hintend four-home-ps)" -gt "$(($(hintend four-home2) + 20))" ]'
ok "still alive"                        'hh_alive'
ok "no QML errors at the end"           '[ -z "$(hh_log)" ]'
[ $fails -eq 0 ] || { hh_log; settings; sed "s/\x1b\[[0-9;]*m//g" "$HH_W/qs.log" | grep -v svg | tail -12; }
hh_stop

hh_start four 1920x1080 || exit 1
hh_shot four-1080-home >/dev/null; hh_pad up; sleep 0.4; hh_shot four-1080-func >/dev/null
hh_pad down; hh_pad down; sleep 0.4;     hh_shot four-1080-info >/dev/null
hh_pad up; hh_pad up; hh_pad a; sleep 0.4; hh_shot four-1080-lib >/dev/null
ok "1920x1080: no QML errors"           '[ -z "$(hh_log)" ] && hh_alive'
hh_stop

# no Steam: the Games tab is empty
hh_fakesteam() { :; }
HH_APPS=300 hh_start four || exit 1
hh_pad up; hh_pad a; sleep 1;            hh_shot four-nogames >/dev/null
ok "no games: library opens in the Apps grid" 'white four-nogames 394 160 && white four-nogames 92 220'
hh_pad left; hh_pad up; sleep 0.3;       hh_shot four-empty >/dev/null
hh_pad right; hh_pad a; sleep 0.3;       hh_shot four-empty2 >/dev/null
ok "empty Games tab: focus stays on the column" 'white four-empty 100 145 && white four-empty2 100 145'
hh_pad down; hh_pad a; sleep 0.3;        hh_shot four-empty3 >/dev/null
ok "down, A: into the Apps grid"         'white four-empty3 394 160 && ! white four-empty3 100 205'
for i in $(seq 20); do HH_STEP=0.05 hh_pad down; done; sleep 0.5; hh_shot four-long >/dev/null
ok "306 apps: the focus scrolls into view" 'whitecol four-long 394 300 679 && ! white four-long 394 160'
hh_pad a; sleep 0.3; hh_pad b; sleep 0.4; hh_shot four-recent >/dev/null; hh_pad a; sleep 0.6
ok "home row leads with the app just launched" '[ "$(recents)" = app:zz55 ]'
ok "no games: no QML errors"            '[ -z "$(hh_log)" ] && hh_alive'
[ $fails -eq 0 ] || { hh_log; settings; }
hh_stop
[ $fails -eq 0 ] && echo "all passed"
exit $fails
