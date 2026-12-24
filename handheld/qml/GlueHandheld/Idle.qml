pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Light sleep: after Settings.sleepAfter minutes without input the screens go off and games
// are paused; any key, button or a controller that connects brings everything back.
// Sound keeps it awake, unless it comes from a game left alone. glue-miniserver puts the
// machine itself to sleep once nothing runs on it.
Singleton {
    id: root

    readonly property bool asleep: doze.running && !waking
    property bool waking: false
    property real last: Date.now()      // the last input

    function touch() {
        last = Date.now();
        if (asleep)
            wake();
    }
    function wake() {
        waking = true;
        doze.stdinEnabled = false;      // glue-handheld-doze ends with its input
    }
    function isGame(t) {
        const e = DesktopEntries.heuristicLookup(t?.appId || "");
        return /^(steam_app_|gamescope|retroarch|org\.vinegarhq\.sober|cs2)/i.test(t?.appId || "") || (e?.categories ?? []).indexOf("Game") >= 0;
    }
    function sleep() {
        if (doze.running)
            return;
        const pids = Hyprland.toplevels.values.filter(h => isGame(h.wayland)).map(h => h.lastIpcObject?.pid).filter(p => p > 1);
        console.log("glue-handheld: light sleep, paused " + pids.join(" "));
        waking = false;
        doze.command = ["glue-miniserver", "-w", "glue-handheld-doze"].concat(pids);
        doze.stdinEnabled = true;
        doze.running = true;
    }

    IdleMonitor {
        id: seat
        // seconds; the pad is not a seat device, Pad reports it through touch()
        timeout: 5
        respectInhibitors: false
        onIsIdleChanged: if (!isIdle) root.touch()
    }
    Timer {
        // GLUE_IDLE_TICK: the bench does not wait minutes
        readonly property real minute: Number(Quickshell.env("GLUE_IDLE_TICK")) || 60000
        interval: minute / 4
        repeat: true
        // the login screen stays up
        running: Settings.data.autoSleep && !doze.running && !Quickshell.env("GLUE_GREETER")
        onRunningChanged: root.last = Date.now()
        onTriggered: {
            if (!seat.isIdle)
                root.last = Date.now();
            else if (Date.now() - root.last >= Settings.data.sleepAfter * minute && !sound.running)
                sound.running = true;
        }
    }
    Process {
        id: sound
        command: ["pactl", "list", "sink-inputs"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector {
            onStreamFinished: {
                if (/Corked: no/.test(text) && !(Session.front === "" && root.isGame(Windows.active)))
                    root.last = Date.now();
                else if (seat.isIdle && Settings.data.autoSleep)
                    root.sleep();
            }
        }
    }
    Process {
        id: doze
        onExited: { root.waking = false; root.last = Date.now(); }
    }
}
