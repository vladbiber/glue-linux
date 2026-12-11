import QtQuick

// A button hint for the hint bars: the button in a pill, then what it does.
// Tapping it does the same, so touch can reach everything the pad can.
Row {
    id: hint
    property string button
    property string label
    signal tapped()
    readonly property real u: Math.max(1, Math.min(Screen.width / 1280, Screen.height / 800))
    spacing: 8 * u
    Rectangle {
        width: Math.max(height, key.implicitWidth + 14 * hint.u)
        height: 26 * hint.u
        radius: height / 2
        color: Theme.card
        Text {
            id: key
            anchors.centerIn: parent
            text: Pad.label(hint.button)
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 13 * hint.u
            font.weight: Font.Bold
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: hint.label
        color: Theme.subtext
        font.family: Theme.font
        font.pixelSize: 15 * hint.u
    }
    TapHandler {
        margin: 8 * hint.u
        onTapped: hint.tapped()
    }
}
