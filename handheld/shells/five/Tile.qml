import QtQuick
import Quickshell.Widgets
import GlueHandheld

// A square home tile: game art, an app icon on a dark tile, a folder or the Library.
Item {
    id: root
    property var app
    property bool outline: false
    readonly property var art: app?.art ?? {}
    readonly property string cover: art.portrait ? "file://" + art.portrait : art.header ? "file://" + art.header : ""

    ClippingRectangle {
        anchors.fill: parent
        radius: width * 0.085
        color: "#1b1e2b"

        Image {
            anchors.fill: parent
            visible: root.cover !== ""
            source: root.cover
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 200
            asynchronous: true
        }
        Image {
            id: icon
            anchors.centerIn: parent
            width: parent.width * 0.52
            height: width
            visible: root.cover === "" && root.app?.kind === "app"
            source: visible ? root.app.icon : ""
            sourceSize: Qt.size(128, 128)
            asynchronous: true
        }
        // no icon theme: the initial stands in
        Text {
            anchors.centerIn: parent
            visible: icon.visible && icon.status !== Image.Ready && icon.status !== Image.Loading
            text: (root.app?.name ?? "?")[0].toUpperCase()
            color: "white"
            font.family: Theme.font
            font.pixelSize: root.width * 0.4
            font.weight: Font.DemiBold
        }
        Grid {
            anchors.centerIn: parent
            visible: root.app?.kind === "folder"
            columns: 2
            spacing: parent.width * 0.05
            Repeater {
                model: root.app?.kind === "folder" ? root.app.apps.slice(0, 4) : []
                Image {
                    required property var modelData
                    width: root.width * 0.36
                    height: width
                    source: modelData.art?.portrait ? "file://" + modelData.art.portrait : modelData.icon
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 96
                    asynchronous: true
                }
            }
        }
        Glyph {
            anchors.centerIn: parent
            width: parent.width * 0.4
            height: width
            visible: root.app?.kind === "library"
            name: "grid"
        }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -Math.max(2, root.width * 0.022)
        radius: root.width * 0.1
        color: "transparent"
        border.color: "#f2ffffff"
        border.width: Math.max(2, root.width * 0.016)
        visible: root.outline
    }
}
