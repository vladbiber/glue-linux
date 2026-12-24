pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire

// Clock, battery, volume, brightness, Wi-Fi and power for the top bars.
Singleton {
    id: root

    // the built-in panel when there is one: a TV plugged in mirrors it (glue-handheld-output)
    readonly property var screen: Quickshell.screens.find(s => /^(eDP|LVDS|DSI)/.test(s.name)) ?? Quickshell.screens[0] ?? null

    // XR glasses, by description: wl_output has no model; GLUE_GLASSES=1 pretends in the bench
    readonly property bool glasses: !!Quickshell.env("GLUE_GLASSES") || Hyprland.monitors.values.some(m => /viture/i.test(m.description))

    readonly property date now: clock.date
    readonly property string time: Qt.formatTime(clock.date, "HH:mm")

    readonly property bool hasBattery: UPower.devices.values.some(d => d.isLaptopBattery)
    readonly property int battery: Math.round(UPower.displayDevice.percentage <= 1 ? UPower.displayDevice.percentage * 100 : UPower.displayDevice.percentage)
    readonly property bool charging: !UPower.onBattery

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    function setVolume(v) {
        if (sink?.audio)
            sink.audio.volume = Math.max(0, Math.min(1, v));
    }
    function toggleMute() {
        if (sink?.audio)
            sink.audio.muted = !sink.audio.muted;
    }
    PwObjectTracker { objects: [root.sink] }

    // a PlayStation pad on a USB cable is a sound card with a headphone jack: play there while
    // it is plugged in, and go back after (over Bluetooth Linux has no audio for it)
    readonly property var padSink: Pipewire.nodes.values.find(n => n.isSink && !n.isStream && n.audio && isPadSink(n)) ?? null
    property var _before: null
    function isPadSink(n) {
        return /wireless controller|dualsense|dualshock/i.test((n.description || "") + " " + (n.name || ""));
    }
    onPadSinkChanged: {
        if (padSink) {
            _before = sink !== padSink ? sink : null;
            Pipewire.preferredDefaultAudioSink = padSink;
        } else if (_before) {
            Pipewire.preferredDefaultAudioSink = _before;
            _before = null;
        }
    }

    property real brightness: -1    // 0..1, -1 without a backlight
    function setBrightness(v) {
        brightness = Math.max(0.05, Math.min(1, v));
        Quickshell.execDetached(["brightnessctl", "-q", "set", Math.round(brightness * 100) + "%"]);
    }
    property string backlight: ""
    Process {
        id: readBrightness
        running: true
        command: ["brightnessctl", "-m", "-c", "backlight"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",");
                if (f.length > 3) {
                    root.backlight = f[0];
                    root.brightness = parseInt(f[3]) / 100;
                }
            }
        }
    }
    // the brightness keys and pad binds change it behind our back
    FileView {
        path: root.backlight ? "/sys/class/backlight/" + root.backlight + "/brightness" : ""
        watchChanges: true
        onFileChanged: readBrightness.running = true
    }

    property bool online: false
    property string wifi: ""        // connected network
    property int wifiSignal: 0      // 0..100
    Process {
        id: net
        command: ["sh", "-c", "nmcli -t -f STATE general; nmcli -t -f ACTIVE,SIGNAL,SSID dev wifi list --rescan no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.online = lines[0] === "connected";
                const cur = lines.slice(1).find(l => l.startsWith("yes:"));
                root.wifi = cur ? cur.split(":").slice(2).join(":") : "";
                root.wifiSignal = cur ? parseInt(cur.split(":")[1]) || 0 : 0;
            }
        }
    }
    Timer { interval: 15000; running: true; repeat: true; triggeredOnStart: true; onTriggered: net.running = true }

    // rest poweroff reboot suspend logout; rest closes everything and waits, screen off, for the
    // controller or a remote login (glue-handheld-session); GLUE_HANDHELD_DRYRUN only logs
    function power(action) {
        if (Quickshell.env("GLUE_HANDHELD_DRYRUN")) {
            console.log("glue-handheld: power " + action);
            return;
        }
        if (action === "logout")
            Quickshell.execDetached(["gluewc-msg", "quit"]);
        else if (action === "rest")
            Quickshell.execDetached(["glue-handheld-rest"]);
        else
            Quickshell.execDetached(["loginctl", action]);
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }
}
