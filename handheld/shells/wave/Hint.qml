import QtQuick

// A button hint: the letter in a thin ring, then what it does.
Row {
    id: h
    property string key
    property string label
    property real u: 1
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
            anchors.centerIn: parent
            text: h.key
            color: "white"
            font.family: "Noto Sans"
            font.bold: true
            font.pixelSize: 16 * h.u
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
