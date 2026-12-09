// Smallest shell on the GlueHandheld core: a row of apps over the open ones.
// The bench uses it to check the core; the real desktops live next to it.
import QtQuick
import Quickshell
import Quickshell.Wayland
import GlueHandheld

ShellRoot {
    PanelWindow {
        id: home
        property int sel: 0
        readonly property var items: Apps.homeRow.length ? Apps.homeRow : Apps.games.concat(Apps.desktop).slice(0, 8)

        visible: Session.homeShown
        anchors { left: true; right: true; top: true; bottom: true }
        color: "#101318"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "glue-home"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Connections {
            target: Pad
            enabled: Session.front === "home"
            function onNav(d) {
                if (d === "left" || d === "right")
                    home.sel = Math.max(0, Math.min(home.items.length - 1, home.sel + (d === "left" ? -1 : 1)));
            }
            function onPressed(b) {
                if (b === "a")
                    Apps.launch(home.items[home.sel]);
            }
        }
        Item {
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => event.accepted = Pad.key(event)
        }
        Text {
            x: 24; y: 20
            color: "white"
            font.pixelSize: 20
            text: Sys.time + "   open " + Windows.count + "   front " + Session.front + "   games " + Apps.games.length
        }
        Row {
            anchors.centerIn: parent
            spacing: 16
            Repeater {
                model: home.items
                Rectangle {
                    required property var modelData
                    required property int index
                    width: 120; height: 170; radius: 12
                    color: index === home.sel ? "#3d7bff" : "#2a2f38"
                    Image {
                        anchors.fill: parent; anchors.margins: 6
                        source: parent.modelData.art.portrait ? "file://" + parent.modelData.art.portrait : parent.modelData.icon
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 240
                        asynchronous: true
                    }
                    Text { anchors.bottom: parent.bottom; anchors.margins: 6; x: 8; text: parent.modelData.name; color: "white" }
                }
            }
        }
    }
    PanelWindow {
        visible: Session.switcher
        anchors.bottom: true
        implicitWidth: 600; implicitHeight: 80
        color: "#cc000000"
        WlrLayershell.layer: WlrLayer.Overlay
        Text { anchors.centerIn: parent; color: "white"; font.pixelSize: 22; text: "switch: " + (Windows.active?.appId ?? "-") }
    }
    QuickMenu {}
    SettingsPanel {}
    Osk {}
}
