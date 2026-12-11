import QtQuick
import GlueHandheld

// A button hint: the letter (or PlayStation symbol) in a ring, then what it does.
Row {
    id: root
    property string button
    property string label
    property real s: 1
    spacing: 8 * s
    Rectangle {
        width: Math.max(26 * root.s, letter.implicitWidth + 16 * root.s)
        height: 26 * root.s
        radius: height / 2
        color: "transparent"
        border.color: "white"
        border.width: Math.max(1.5, 1.8 * root.s)
        anchors.verticalCenter: parent.verticalCenter
        Text {
            id: letter
            anchors.centerIn: parent
            text: Pad.label(root.button)
            color: "white"
            font.family: Theme.font
            font.pixelSize: 14 * root.s
            font.bold: true
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: "white"
        font.family: Theme.font
        font.pixelSize: 19 * root.s
    }
}
