import QtQuick
import Quickshell
import Quickshell.Wayland

// Volume and brightness pop-up for the hardware keys, like a console's.
// Not over the panels that already show both. Colours come from Theme.
PanelWindow {
    id: root

    property string what: ""    // volume brightness
    property bool ready: false  // the first values are the start-up state, not a key press
    readonly property real u: screen ? Math.max(1, Math.min(screen.width / 1280, screen.height / 800)) : 1
    readonly property real value: what === "volume" ? (Sys.muted ? 0 : Sys.volume) : Sys.brightness

    visible: what !== "" && (Session.front === "" || Session.front === "home")
    anchors.top: true
    margins.top: Math.round(28 * u)
    implicitWidth: Math.round(300 * u)
    implicitHeight: Math.round(54 * u)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function show(w) {
        if (!ready)
            return;
        what = w;
        hide.restart();
    }
    Timer { id: hide; interval: 1400; onTriggered: root.what = "" }
    Timer { running: true; interval: 1500; onTriggered: root.ready = true }
    Connections {
        target: Sys
        function onVolumeChanged() { root.show("volume"); }
        function onMutedChanged() { root.show("volume"); }
        function onBrightnessChanged() { root.show("brightness"); }
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.panel

        Text {
            id: label
            anchors { left: parent.left; leftMargin: 22 * root.u; verticalCenter: parent.verticalCenter }
            width: 96 * root.u
            text: root.what === "brightness" ? "Brightness" : Sys.muted ? "Muted" : "Volume"
            color: Theme.text
            font { family: Theme.font; pixelSize: 15 * root.u; weight: Font.DemiBold }
        }
        Rectangle {
            id: track
            anchors { left: label.right; right: pct.left; rightMargin: 12 * root.u; verticalCenter: parent.verticalCenter }
            height: 6 * root.u
            radius: height / 2
            color: Theme.card
            Rectangle {
                width: track.width * Math.max(0, Math.min(1, root.value))
                height: parent.height
                radius: parent.radius
                color: Theme.text
                Behavior on width { NumberAnimation { duration: 90 } }
            }
        }
        Text {
            id: pct
            anchors { right: parent.right; rightMargin: 22 * root.u; verticalCenter: parent.verticalCenter }
            width: 40 * root.u
            horizontalAlignment: Text.AlignRight
            text: Math.round(root.value * 100) + "%"
            color: Theme.subtext
            font { family: Theme.font; pixelSize: 14 * root.u }
        }
    }
}
