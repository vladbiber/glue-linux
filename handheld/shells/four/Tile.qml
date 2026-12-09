import QtQuick
import Quickshell
import GlueHandheld

// A square tile: Steam art, an app icon on blue, a folder's first four, or a glyph.
Rectangle {
    id: root

    property var item: null
    property bool running: false
    property int artSize: 256   // decode size, the largest this tile gets

    readonly property string art: !item ? "" : item.art?.portrait ? "file://" + item.art.portrait
        : item.art?.header ? "file://" + item.art.header : item.kind === "steam" ? item.icon : ""
    readonly property string glyph: item?.kind === "library" ? "library" : ""

    color: "#1352c4"
    gradient: art ? null : blue
    clip: true

    Gradient {
        id: blue
        GradientStop { position: 0; color: "#1d5fd2" }
        GradientStop { position: 1; color: "#0c45b6" }
    }

    Image {
        anchors.fill: parent
        visible: root.art !== ""
        source: root.art
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: root.artSize
        asynchronous: true
    }
    Image {
        id: icon
        anchors.centerIn: parent
        width: parent.width * 0.5
        height: width
        visible: source != "" && status !== Image.Error
        source: !root.art && !root.glyph && root.item?.kind !== "folder" ? root.item?.icon ?? "" : ""
        sourceSize.width: root.artSize / 2
        sourceSize.height: root.artSize / 2
        asynchronous: true
    }
    // no icon in the theme: the first letter stands in
    Text {
        anchors.centerIn: parent
        visible: !root.art && !root.glyph && root.item?.kind !== "folder" && !icon.visible
        text: (root.item?.name ?? "?").charAt(0).toUpperCase()
        color: "white"
        font.family: "Noto Sans"
        font.weight: Font.Light
        font.pixelSize: root.height * 0.42
    }
    Glyph {
        anchors.centerIn: parent
        width: parent.width * 0.42
        height: width
        visible: root.glyph !== ""
        name: root.glyph
        stroke: 1.4
    }
    Grid {
        visible: root.item?.kind === "folder"
        anchors.fill: parent
        anchors.margins: parent.width * 0.08
        columns: 2
        spacing: parent.width * 0.04
        Repeater {
            model: root.item?.kind === "folder" ? root.item.apps.slice(0, 4) : []
            Rectangle {
                required property var modelData
                width: (root.width * 0.84 - root.width * 0.04) / 2
                height: width
                color: "#2a6ad8"
                Image {
                    readonly property string art: parent.modelData.art?.portrait ? "file://" + parent.modelData.art.portrait : ""
                    anchors.fill: parent
                    anchors.margins: art ? 0 : parent.width * 0.2
                    source: art || parent.modelData.icon
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: root.artSize / 2
                    asynchronous: true
                }
            }
        }
    }
    // running mark
    Rectangle {
        visible: root.running
        anchors { top: parent.top; right: parent.right; margins: parent.width * 0.05 }
        width: Math.max(8, parent.width * 0.09)
        height: width
        radius: width / 2
        color: "#4cff9a"
        border.color: "#0b2a6e"
        border.width: Math.max(1, width * 0.18)
    }
}
