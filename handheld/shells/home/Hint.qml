import QtQuick
import GlueHandheld

// A button hint: the controller button and what it does. Tapping it does the same.
Row {
    id: h

    property string key             // a b x y start lr
    property string text
    property real u: 1
    signal tapped

    spacing: 8 * u

    Rectangle {
        readonly property bool round: key.length === 1
        // Xbox Menu is three lines; a PlayStation pad says Options
        readonly property bool lines: key === "start" && !Pad.ps
        anchors.verticalCenter: parent.verticalCenter
        width: round ? height : lines ? 34 * h.u : glyph.implicitWidth + 14 * h.u
        height: 26 * h.u
        radius: round ? height / 2 : 7 * h.u
        color: "#f2f4f8"
        Text {
            id: glyph
            anchors.centerIn: parent
            visible: !parent.lines
            text: ({ lr: "L1  R1" })[h.key] ?? Pad.label(h.key.toUpperCase())
            color: "#0d1017"
            font.family: Theme.font
            font.pixelSize: 13 * h.u
            font.weight: Font.Bold
        }
        Column {
            anchors.centerIn: parent
            visible: parent.lines
            spacing: 2.5 * h.u
            Repeater {
                model: 3
                Rectangle { width: 13 * h.u; height: 2 * h.u; radius: 1; color: "#0d1017" }
            }
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: h.text
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: 15 * h.u
    }
    TapHandler { onTapped: h.tapped() }
}
