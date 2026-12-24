pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// glue-pad binds (~/.config/glue-pad/binds.conf): read, record, add, delete.
// glue-pad reloads the file itself when it changes.
Singleton {
    id: root

    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/glue-pad/binds.conf"
    readonly property var buttons: ["home", "qam", "select", "start", "l1", "r1", "l2", "r2", "l3", "r3",
        "a", "b", "x", "y", "up", "down", "left", "right", "p1", "p2", "p3", "p4"]
    readonly property var presets: [
        { name: "Quick menu", cmd: "@quickmenu" },
        { name: "Keyboard", cmd: "@keyboard" },
        { name: "Mouse mode", cmd: "@mouse" },
        { name: "Settings", cmd: "@settings" },
        { name: "Home", cmd: "@home" },
        { name: "Put the glasses TV in front", cmd: "gluewc-hyprctl dispatch wm:xr_recenter" },
        { name: "Screenshot", cmd: "mkdir -p ~/Pictures/Screenshots && grim ~/Pictures/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png" },
        { name: "Volume up", cmd: "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+" },
        { name: "Volume down", cmd: "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-" },
        { name: "Brightness up", cmd: "brightnessctl -q set 5%+" },
        { name: "Brightness down", cmd: "brightnessctl -q set 5%-" }
    ]
    property var lines: []          // the file, comments kept
    readonly property var list: lines.map(parse).filter(b => b)    // [{combo, cmd}]

    property bool recording: false
    property var _held: []
    property var _best: []
    signal recorded(string combo)   // "" when nothing was held in time

    function reload() {
        reader.running = true;
    }
    // "x + Home" -> "home+x"; "" when a name is unknown
    function norm(combo) {
        const p = combo.split(/[+\s]+/).filter(s => s);
        if (!p.length || p.some(b => buttons.indexOf(b) < 0))
            return "";
        return p.sort((a, b) => buttons.indexOf(a) - buttons.indexOf(b)).join("+");
    }
    function parse(line) {
        const eq = line.indexOf("=");
        if (line.startsWith("#") || eq < 0)
            return null;
        const combo = norm(line.slice(0, eq));
        const cmd = line.slice(eq + 1).trim();
        return combo && cmd ? { combo: combo, cmd: cmd } : null;
    }
    function find(combo) {
        return list.find(b => b.combo === combo) ?? null;
    }
    function label(cmd) {
        return presets.find(p => p.cmd === cmd)?.name ?? cmd;
    }
    function pretty(combo) {
        const names = { home: "Home", qam: "Quick access", select: "Select", start: "Start", up: "Up", down: "Down", left: "Left", right: "Right" };
        return combo.split("+").map(b => Pad.label(names[b] ?? b.toUpperCase())).join(" + ");
    }
    // why a combo cannot be bound, "" when it can
    function taken(combo) {
        if (!combo)
            return "Nothing was held. Try again.";
        if (["home", "home+l1", "home+r1"].indexOf(combo) >= 0)
            return "Home, Home + L1 and Home + R1 belong to the desktop.";
        if (combo.indexOf("+") < 0 && ["qam", "p1", "p2", "p3", "p4"].indexOf(combo) < 0)
            return "One button alone would stop working everywhere. Hold two, or use a back button.";
        return "";
    }
    function set(combo, cmd) {
        lines = lines.filter(l => parse(l)?.combo !== combo).concat([combo + " = " + cmd.trim()]);
        file.setText(lines.join("\n").replace(/\n*$/, "\n"));
    }
    function remove(combo) {
        lines = lines.filter(l => parse(l)?.combo !== combo);
        file.setText(lines.join("\n").replace(/\n*$/, "\n"));
    }

    // glue-pad's record mode: every button arrives as press/release and no bind runs.
    // The combo is the most buttons held at once; it ends when all are let go.
    function record() {
        recording = true;
        // after the current signal: the press that started recording is not part of the combo
        Qt.callLater(() => { _held = []; _best = []; });
        Pad.send("record 1");
        giveUp.restart();
    }
    function stopRecording() {
        if (!recording)
            return;
        recording = false;
        giveUp.stop();
        Pad.send("record 0");
    }
    Connections {
        target: Pad
        enabled: root.recording
        function onPressed(b) {
            if (root._held.indexOf(b) < 0)
                root._held = root._held.concat([b]);
            if (root._held.length > root._best.length)
                root._best = root._held;
        }
        function onReleased(b) {
            root._held = root._held.filter(x => x !== b);
            if (!root._held.length && root._best.length) {
                root.stopRecording();
                root.recorded(root.norm(root._best.join("+")));
            }
        }
    }
    Timer {
        id: giveUp
        interval: 8000
        onTriggered: {
            root.stopRecording();
            root.recorded("");
        }
    }

    Process {
        id: reader
        command: ["sh", "-c", 'for f in "$1" /etc/glue-pad/binds.conf "$2"; do [ -r "$f" ] && exec cat "$f"; done', "sh",
            root.path, Qt.resolvedUrl("../../pad/binds.conf").toString().replace(/^file:\/\//, "")]
        stdout: StdioCollector {
            onStreamFinished: root.lines = text.replace(/\n+$/, "").split("\n")
        }
    }
    FileView {
        id: file
        path: root.path
        preload: false
        atomicWrites: true
        printErrors: false
    }
}
