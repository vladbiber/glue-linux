import QtQuick
import Quickshell
import Quickshell.Wayland
import GlueHandheld

// While Home is held: the open apps as cards, following the active one.
PanelWindow {
    id: sw
    readonly property real s: Math.min(width / 1600, height / 900)

    visible: Session.switcher
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-five-switcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#4d000000" }
            GradientStop { position: 0.5; color: "#b3020309" }
            GradientStop { position: 1; color: "#f2020309" }
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: strip.y - 70 * sw.s
        text: "Open apps"
        color: "white"
        font.family: Theme.font
        font.pixelSize: 28 * sw.s
        font.weight: Font.DemiBold
    }
    CardStrip {
        id: strip
        y: 700 * sw.s - height
        width: sw.width
        s: sw.s
        lead: (width - bigW) / 2
        before: true
        model: Windows.list
        current: Math.max(0, Windows.list.indexOf(Windows.active))
        onPicked: i => Session.switchTo(Windows.list[i])
        onSwiped: i => Windows.activate(Windows.list[i])
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 760 * sw.s
        spacing: 30 * sw.s
        Hint { s: sw.s; button: "L1"; label: "Previous" }
        Hint { s: sw.s; button: "R1"; label: "Next" }
    }
}
