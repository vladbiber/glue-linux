import QtQuick
import Quickshell.Widgets
import GlueHandheld

// A card for an open app: its art or icon, the kind and the name.
Item {
    id: root
    property var toplevel
    property bool focused
    property real s: 1
    readonly property string appId: (toplevel?.appId ?? "").toLowerCase()
    readonly property var app: Apps.all.find(a => (a.appId || "").toLowerCase() === appId) ?? null
    readonly property var art: app?.art ?? {}
    readonly property string cover: art.portrait ? "file://" + art.portrait : art.header ? "file://" + art.header : ""

    ClippingRectangle {
        anchors.fill: parent
        radius: 14 * root.s
        color: "#222738"

        Image {
            anchors.fill: parent
            visible: root.cover !== ""
            source: root.cover
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 400
            asynchronous: true
        }
        Image {
            id: icon
            x: (parent.width - width) / 2
            y: parent.height * 0.36 - height / 2
            width: parent.width * 0.34
            height: width
            visible: root.cover === ""
            source: visible ? (root.app?.icon ?? "") : ""
            sourceSize: Qt.size(128, 128)
            asynchronous: true
        }
        Text {
            anchors.centerIn: icon
            visible: icon.visible && icon.status !== Image.Ready && icon.status !== Image.Loading
            text: (root.app?.name || root.toplevel?.appId || "?")[0].toUpperCase()
            color: "white"
            font.family: Theme.font
            font.pixelSize: icon.width * 0.8
            font.weight: Font.DemiBold
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.45; color: "#00000000" }
                GradientStop { position: 1; color: "#e6050711" }
            }
        }
        Column {
            x: 22 * root.s
            width: parent.width - 44 * root.s
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 22 * root.s
            spacing: 4 * root.s
            Text {
                text: root.app?.kind === "steam" ? "Game" : "App"
                color: "#b3ffffff"
                font.family: Theme.font
                font.pixelSize: 18 * root.s
            }
            Text {
                width: parent.width
                text: root.app?.name ?? (root.toplevel?.title || root.appId)
                color: "white"
                elide: Text.ElideRight
                font.family: Theme.font
                font.pixelSize: 23 * root.s
                font.weight: Font.DemiBold
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3 * root.s
        radius: 16 * root.s
        color: "transparent"
        border.color: "#e6ffffff"
        border.width: Math.max(2, 2.5 * root.s)
        visible: root.focused
    }
}
