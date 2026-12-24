import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// No controller connected: says how to connect one, and asks before pairing one found in
// pairing mode. The laptop's keyboard, mouse or touch answers. Desktops and login screen.
PanelWindow {
    id: root

    property bool ready             // the screen is free for it: home, or the login screen's users
    property bool login: false      // no settings to open there
    property var found: null        // {addr, name} waiting for an answer
    property var dismissed: ({})
    property string state: ""       // "" connecting failed
    property bool adapter: false
    readonly property bool searching: ready && Pad.pads === 0 && !Idle.asleep && state !== "connecting"
    readonly property bool asking: Pad.pads === 0 && ready && (found !== null || state !== "")
    readonly property real u: screen ? Math.max(1, Math.min(screen.width / 1280, screen.height / 800)) : 1

    visible: ready && Pad.pads === 0 && adapter
    anchors.bottom: true
    margins.bottom: Math.round(19 * u)
    implicitWidth: Math.round(620 * u)
    implicitHeight: Math.round((asking ? 190 : 44) * u)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-pad-finder"
    WlrLayershell.keyboardFocus: asking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onAskingChanged: if (asking) keys.forceActiveFocus()
    // the home screen lets go of the keyboard meanwhile
    Binding { target: Session; property: "finder"; value: root.asking }

    function read(line) {
        adapter = true;
        const m = line.match(/^pad (\S+) (.*)$/);
        if (m)
            _round.push({ addr: m[1], name: m[2] });
        else if (line === "end") {
            // gone from the air: forget the "Not now" too
            const d = {};
            for (const p of _round)
                if (dismissed[p.addr])
                    d[p.addr] = true;
            dismissed = d;
            if (state === "")
                found = _round.find(p => !d[p.addr]) ?? null;
            _round = [];
        }
    }
    property var _round: []
    function accept() {
        if (state === "failed") {
            state = "";
            found = null;
        } else if (found && state === "") {
            console.log("glue-handheld: pairing " + found.addr);
            state = "connecting";
            joiner.command = ["glue-handheld-btpad", "connect", found.addr];
            joiner.running = true;
        }
    }
    function refuse() {
        if (state === "connecting")
            return;
        if (found)
            dismissed = Object.assign({}, dismissed, { [found.addr]: true });
        state = "";
        found = null;
    }

    Process {
        id: check
        running: true
        command: ["sh", "-c", "ls /sys/class/bluetooth"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.adapter = true }
    }
    Process {
        id: finder
        running: root.searching
        command: ["glue-handheld-btpad", "find"]
        stdout: SplitParser { onRead: line => root.read(line) }
    }
    Process {
        id: joiner
        onExited: code => {
            root.found = null;
            root.state = code === 0 ? "" : "failed";
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.asking ? parent.width : tip.width + 32 * root.u
        height: parent.height
        radius: root.asking ? Theme.radius * 1.6 : height / 2
        color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, root.asking ? 1 : 0.8)
        TapHandler { enabled: !root.asking && !root.login; onTapped: Session.openSettings("bluetooth") }

        Text {
            id: tip
            visible: !root.asking
            anchors.centerIn: parent
            text: "Connect a controller: hold PS + Share" + (root.login ? " (Xbox: the pair button)" : "    F2 or click: Bluetooth")
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 15 * root.u
        }
        Item {
            id: keys
            anchors.fill: parent
            anchors.margins: 24 * root.u
            visible: root.asking
            focus: true
            Keys.onPressed: e => {
                e.accepted = true;
                if (e.isAutoRepeat)
                    return;
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space)
                    root.accept();
                else if (e.key === Qt.Key_Escape || e.key === Qt.Key_Backspace)
                    root.refuse();
            }
            Text {
                id: question
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.state === "connecting" ? "Connecting…" : root.state === "failed" ? "Could not connect" : "Controller found: " + (root.found?.name ?? "")
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 22 * root.u
                font.weight: Font.DemiBold
            }
            Text {
                anchors.top: question.bottom
                anchors.topMargin: 8 * root.u
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.state === "connecting" ? "Keep it close, this takes a few seconds"
                    : root.state === "failed" ? "Hold PS + Share until the light flashes, then try again" : "Connect it to this machine?"
                color: Theme.subtext
                font.family: Theme.font
                font.pixelSize: 15 * root.u
            }
            Row {
                visible: root.state !== "connecting"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                spacing: 14 * root.u
                PanelItem {
                    width: 270 * root.u
                    focused: true
                    text: root.state === "failed" ? "OK" : "Connect"
                    detail: "Enter"
                    onActivated: root.accept()
                }
                PanelItem {
                    visible: root.state === ""
                    width: 270 * root.u
                    text: "Not now"
                    detail: "Esc"
                    onActivated: root.refuse()
                }
            }
        }
    }
}
