import QtQuick
import Quickshell
import Quickshell.Widgets
import GlueHandheld

// A card: Steam art, an app icon on a tint, a folder's 2x2 preview, or the library.
Item {
    id: t

    property var app: null
    property var window: null           // an open toplevel, shown as its app
    property bool focused: false
    property bool running: false
    property bool pinned: false
    property bool label: true

    readonly property var a: window ? (Apps.all.find(x => x.appId.toLowerCase() === (window.appId || "").toLowerCase())
        ?? { kind: "app", name: window.title || window.appId || "App", icon: Quickshell.iconPath(window.appId || "", true) || "", art: ({}) }) : app
    readonly property string kind: a?.kind ?? "app"
    readonly property string cover: kind === "steam" && a.art.portrait ? "file://" + a.art.portrait : ""
    readonly property real r: Math.max(4, Math.round(width * 0.07))

    function tint(name, l) {
        let h = 0;
        for (let i = 0; i < (name || "").length; i++)
            h = (h * 31 + name.charCodeAt(i)) % 360;
        return Qt.hsla(h / 360, 0.3, l, 1);
    }

    ClippingRectangle {
        anchors.fill: parent
        radius: t.r
        color: t.kind === "folder" || t.kind === "library" ? "#262b37" : t.tint(t.a?.name, 0.2)

        Rectangle {
            anchors.fill: parent
            visible: !t.cover && t.kind !== "folder" && t.kind !== "library"
            gradient: Gradient {
                GradientStop { position: 0; color: t.tint(t.a?.name, 0.36) }
                GradientStop { position: 1; color: t.tint(t.a?.name, 0.18) }
            }
        }
        Image {
            anchors.fill: parent
            visible: t.cover !== ""
            source: t.cover
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 256
            asynchronous: true
        }
        // a game without portrait art: its header banner across the middle
        Image {
            width: parent.width
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -parent.height * 0.08
            visible: !t.cover && t.kind === "steam" && !!t.a.art.header
            source: visible ? "file://" + t.a.art.header : ""
            fillMode: Image.PreserveAspectFit
            sourceSize.width: 256
            asynchronous: true
        }
        Image {
            readonly property real side: Math.round(t.width * (t.label ? 0.5 : 0.72))
            width: side
            height: side
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: t.label ? -parent.height * 0.06 : 0
            visible: t.kind === "app" && !!t.a?.icon
            source: visible ? t.a.icon : ""
            sourceSize: Qt.size(128, 128)
            asynchronous: true
        }
        Text {
            anchors.centerIn: parent
            visible: t.kind === "app" && !t.a?.icon
            text: (t.a?.name || "?").charAt(0).toUpperCase()
            color: "white"
            font.family: Theme.font
            font.pixelSize: t.width * 0.42
            font.weight: Font.DemiBold
        }

        Grid {
            visible: t.kind === "folder"
            x: t.width * 0.09
            y: x
            columns: 2
            spacing: t.width * 0.05
            readonly property real cw: (t.width * 0.82 - spacing) / 2
            Repeater {
                model: t.kind === "folder" ? t.a.apps.slice(0, 4) : []
                Rectangle {
                    id: cell
                    required property var modelData
                    width: parent.cw
                    height: width * 1.22
                    radius: t.r * 0.45
                    color: t.tint(modelData.name, 0.3)
                    Image {
                        anchors.fill: parent
                        visible: !!cell.modelData.art.portrait
                        source: visible ? "file://" + cell.modelData.art.portrait : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 128
                        asynchronous: true
                    }
                    Image {
                        anchors.centerIn: parent
                        width: parent.width * 0.62
                        height: width
                        visible: !cell.modelData.art.portrait && !!cell.modelData.icon
                        source: visible ? cell.modelData.icon : ""
                        sourceSize: Qt.size(64, 64)
                        asynchronous: true
                    }
                }
            }
        }

        Grid {
            visible: t.kind === "library"
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -parent.height * 0.06
            columns: 3
            spacing: t.width * 0.06
            Repeater {
                model: t.kind === "library" ? 9 : 0
                Rectangle {
                    width: t.width * 0.13
                    height: width
                    radius: width * 0.3
                    color: "white"
                    opacity: 0.85
                }
            }
        }

        Text {
            visible: t.label && !t.cover && t.kind !== "steam"
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: t.width * 0.08 }
            horizontalAlignment: Text.AlignHCenter
            text: t.kind === "folder" ? t.a.name + "\n" + t.a.apps.length + (t.a.apps.length === 1 ? " item" : " items") : t.a?.name ?? ""
            color: "white"
            elide: Text.ElideRight
            maximumLineCount: 2
            lineHeight: 0.95
            font.family: Theme.font
            font.pixelSize: Math.max(11, t.width * 0.085)
            font.weight: Font.Medium
        }
        // a game without any art still needs its name
        Text {
            visible: t.kind === "steam" && !t.cover
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: t.width * 0.08 }
            horizontalAlignment: Text.AlignHCenter
            text: t.a?.name ?? ""
            color: "white"
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.family: Theme.font
            font.pixelSize: Math.max(11, t.width * 0.095)
            font.weight: Font.DemiBold
        }
    }

    Rectangle {
        visible: t.pinned
        anchors { top: parent.top; right: parent.right; margins: t.width * 0.05 }
        width: Math.max(18, t.width * 0.15)
        height: width
        radius: width / 2
        color: "#cc0b0d12"
        Icon {
            anchors.centerIn: parent
            width: parent.width * 0.66
            height: width
            name: "pin"
            stroke: 2.2
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -Math.max(3, Math.round(t.width * 0.03))
        radius: t.r - anchors.margins
        color: "transparent"
        border.width: Math.max(2, Math.round(t.width * 0.018))
        border.color: "white"
        opacity: t.focused ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.duration } }
    }

    Rectangle {
        visible: t.running
        anchors { top: parent.bottom; topMargin: Math.max(5, t.width * 0.05); horizontalCenter: parent.horizontalCenter }
        width: Math.max(14, t.width * 0.14)
        height: Math.max(3, t.width * 0.025)
        radius: height / 2
        color: Theme.accent
    }
}
