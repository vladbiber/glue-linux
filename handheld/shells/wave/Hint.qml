import QtQuick
import GlueHandheld

// A button hint: the letter (or PlayStation symbol) in a thin ring, then what it does.
Row {
    id: h
    property string key
    property string label
    property real u: 1
    readonly property alias shown: letter.text
    spacing: 9 * u

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 30 * h.u
        height: width
        radius: width / 2
        color: "transparent"
        border.color: "white"
        border.width: Math.max(1, 1.6 * h.u)
        Text {
            id: letter
            anchors.centerIn: parent
            visible: !sym.name
            text: Pad.label(h.key)
            color: "white"
            font.family: "Noto Sans"
            font.bold: true
            font.pixelSize: 16 * h.u
        }
        // the PlayStation symbols are drawn: fonts give them odd sizes (○ comes out tiny)
        Glyph {
            id: sym
            anchors.centerIn: parent
            width: 15 * h.u
            height: width
            visible: !!name
            name: ({ "✕": "cross", "○": "ring", "□": "square", "△": "triangle" })[letter.text] ?? ""
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: h.label
        color: "white"
        font.family: "Noto Sans"
        font.pixelSize: 21 * h.u
    }
}
