import QtQuick
import Quickshell
import Quickshell.Wayland
import GlueHandheld

// Held Home: the open apps on a band across the middle, centred on the active one.
PanelWindow {
    id: sw

    readonly property real u: (screen?.height ?? 1080) / 1080
    readonly property int at: Math.max(0, Windows.list.indexOf(Windows.active))
    readonly property real tile: 230 * u
    readonly property real step: tile + 34 * u

    visible: Session.switcher
    anchors { left: true; right: true }
    implicitHeight: Math.round(320 * u)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-switcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#c8000000" }
            GradientStop { position: 0.5; color: "#e0000000" }
            GradientStop { position: 1; color: "#c8000000" }
        }
        Rectangle { width: parent.width; height: 1; color: "#80ffffff" }
        Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: "#80ffffff" }
    }

    Item {
        x: sw.width / 2 - sw.at * sw.step
        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        y: 135 * sw.u
        Repeater {
            model: sw.visible ? Windows.list : []
            Item {
                id: t
                required property var modelData
                required property int index
                readonly property bool cur: modelData === Windows.active
                readonly property var app: Apps.all.find(a => a.appId.toLowerCase() === (modelData.appId || "").toLowerCase()) ?? null
                readonly property string art: app?.art?.header ? "file://" + app.art.header : ""
                x: t.index * sw.step - sw.tile / 2
                width: sw.tile
                height: sw.tile * 215 / 460
                y: -height / 2
                scale: cur ? 1.2 : 0.9
                opacity: cur ? 1 : 0.6
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    radius: 4 * sw.u
                    color: "#26ffffff"
                    border.color: t.cur ? "white" : "transparent"
                    border.width: Math.max(1, 1.5 * sw.u)
                    clip: true
                    Image {
                        anchors.fill: parent
                        anchors.margins: t.art ? 0 : parent.height * 0.2
                        source: t.art || (t.app?.icon ?? "")
                        visible: status === Image.Ready
                        fillMode: t.art ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                        sourceSize: t.art ? Qt.size(230, 108) : Qt.size(128, 128)
                        asynchronous: true
                    }
                    Glyph {
                        anchors.centerIn: parent
                        width: parent.height * 0.5
                        height: width
                        visible: !t.art && !t.app?.icon
                        name: "windows"
                    }
                }
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 240 * sw.u
        width: parent.width * 0.6
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: Windows.active ? (Windows.active.title || Windows.active.appId) : ""
        color: "white"
        font.family: "Noto Sans"
        font.pixelSize: 28 * sw.u
    }
}
