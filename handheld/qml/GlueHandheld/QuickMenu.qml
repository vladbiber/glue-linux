import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Wayland

// Quick menu over anything (QAM button, Home+Start): volume, brightness,
// Wi-Fi, Bluetooth, keyboard, mouse mode, settings, power. Colours come from Theme.
PanelWindow {
    id: root

    property string page: "main"    // main power
    property string armed: ""       // power action waiting for a second A
    readonly property real u: screen ? Math.max(1, Math.min(screen.width / 1280, screen.height / 800)) : 1
    readonly property var powers: [
        { id: "rest", name: "Rest mode" }, { id: "suspend", name: "Suspend" }, { id: "reboot", name: "Restart" },
        { id: "poweroff", name: "Power off" }, { id: "logout", name: "Log out" }
    ]

    visible: Session.quickMenu
    anchors { top: true; bottom: true; right: true }
    implicitWidth: screen ? Math.round(Math.max(380 * u, screen.width * 0.3)) : 400
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-quickmenu"
    // the keyboard drives it too, but only while it is in front
    WlrLayershell.keyboardFocus: Session.front === "quickmenu" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    onVisibleChanged: if (visible) go("main")

    function go(p) {
        page = p;
        armed = "";
        Qt.callLater(() => nav.focus(0));
    }
    function back() {
        if (page !== "main")
            go("main");
        else
            Session.quickMenu = false;
    }
    function power(id) {
        if (armed !== id) {
            armed = id;
            return;
        }
        Session.quickMenu = false;
        Sys.power(id);
    }

    PanelNav {
        id: nav
        body: list
        flick: flick
        onCurrentChanged: root.armed = ""
    }
    // A press that changes what is in front would also reach the panel that comes
    // up: input starts one event after the menu is in front, and presses act one event later.
    property bool listening: false
    Connections {
        target: Session
        function onFrontChanged() { Qt.callLater(() => root.listening = Session.front === "quickmenu"); }
    }
    Connections {
        target: Pad
        enabled: root.listening && Pad.front === "quickmenu"
        function onNav(d) {
            if ((d === "left" || d === "right") && nav.current?.kind === "slider")
                nav.current.adjust(d === "left" ? -1 : 1);
            else
                nav.move(d);
        }
        function onPressed(b) {
            Qt.callLater(() => {
                if (b === "a")
                    nav.activate();
                else if (b === "b" || b === "qam")
                    root.back();
            });
        }
    }

    Rectangle {
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => e.accepted = Pad.key(e)
        color: Theme.panel
        topLeftRadius: Theme.radius * 1.6
        bottomLeftRadius: Theme.radius * 1.6

        Text {
            id: title
            x: 24 * root.u
            y: 22 * root.u
            text: root.page === "power" ? "Power" : "Quick settings"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 24 * root.u
            font.weight: Font.DemiBold
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 24 * root.u
            anchors.verticalCenter: title.verticalCenter
            text: Sys.time + (Sys.hasBattery ? "   " + Sys.battery + "%" + (Sys.charging ? " +" : "") : "")
            color: Theme.subtext
            font.family: Theme.font
            font.pixelSize: 16 * root.u
        }

        Flickable {
            id: flick
            anchors { left: parent.left; right: parent.right; top: title.bottom; bottom: hints.top; margins: 16 * root.u; topMargin: 18 * root.u }
            contentHeight: list.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: list
                width: flick.width
                spacing: 10 * root.u

                PanelItem {
                    visible: root.page === "main"
                    kind: "slider"
                    text: "Volume"
                    detail: !Sys.sink ? "No output" : Sys.muted ? "Muted" : Math.round(Sys.volume * 100) + "%"
                    hint: Sys.muted ? "Unmute" : "Mute"
                    value: Sys.volume
                    onSlid: v => Sys.setVolume(v)
                    onActivated: Sys.toggleMute()
                }
                PanelItem {
                    visible: root.page === "main" && Sys.brightness >= 0
                    kind: "slider"
                    text: "Brightness"
                    detail: Math.round(Sys.brightness * 100) + "%"
                    value: Sys.brightness
                    onSlid: v => Sys.setBrightness(v)
                }
                PanelItem {
                    visible: root.page === "main"
                    text: "Wi-Fi"
                    detail: Sys.wifi || (Sys.online ? "Wired" : "Not connected")
                    hint: "Networks"
                    onActivated: Session.openSettings("network")
                }
                PanelItem {
                    readonly property var on: Bluetooth.devices.values.filter(d => d.connected)
                    visible: root.page === "main"
                    text: "Bluetooth"
                    detail: !Bluetooth.defaultAdapter ? "Not found" : !Bluetooth.defaultAdapter.enabled ? "Off"
                        : on.length ? on.map(d => d.name).join(", ") : "On"
                    hint: "Devices"
                    onActivated: Session.openSettings("bluetooth")
                }
                PanelItem {
                    visible: root.page === "main"
                    kind: "toggle"
                    text: "On-screen keyboard"
                    checked: Session.keyboard
                    onActivated: {
                        Session.keyboard = !Session.keyboard;
                        if (Session.keyboard)
                            Session.quickMenu = false;
                    }
                }
                PanelItem {
                    visible: root.page === "main"
                    kind: "toggle"
                    text: "Mouse mode"
                    detail: "Stick moves, A clicks"
                    checked: Session.mouseOn
                    onActivated: {
                        const on = !Session.mouseOn;
                        Session.toggleMouse();
                        // in mouse mode the pad drives the pointer, so the menu gets out of the way
                        if (on)
                            Session.quickMenu = false;
                    }
                }
                PanelItem {
                    visible: root.page === "main" && Sys.glasses
                    kind: "toggle"
                    text: "Glasses as a TV"
                    detail: "Stays in one place"
                    checked: Settings.data.tv
                    onActivated: Settings.data.tv = !Settings.data.tv
                }
                PanelItem {
                    visible: root.page === "main" && Sys.glasses && Settings.data.tv
                    text: "Put the TV in front of me"
                    hint: "Place"
                    onActivated: Session.recenter()
                }
                PanelItem {
                    visible: root.page === "main"
                    text: "Settings"
                    onActivated: Session.openSettings("")
                }
                PanelItem {
                    visible: root.page === "main"
                    text: "Power"
                    detail: "Rest, suspend, restart, power off"
                    onActivated: root.go("power")
                }
                Repeater {
                    model: root.page === "power" ? root.powers : []
                    PanelItem {
                        required property var modelData
                        text: modelData.name
                        detail: root.armed === modelData.id ? "Press A again" : modelData.id === "rest" ? "Closes apps, screen off" : ""
                        hint: root.armed === modelData.id ? "Confirm" : "Select"
                        onActivated: root.power(modelData.id)
                    }
                }
            }
        }

        Row {
            id: hints
            anchors { left: parent.left; bottom: parent.bottom; margins: 24 * root.u }
            spacing: 22 * root.u
            PadHint { button: "A"; label: nav.current?.hint || "Select"; onTapped: nav.activate() }
            PadHint { button: "B"; label: root.page === "main" ? "Close" : "Back"; onTapped: root.back() }
            PadHint { button: "←→"; label: "Adjust"; visible: nav.current?.kind === "slider" }
        }
    }
}
