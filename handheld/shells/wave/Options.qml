import QtQuick
import GlueHandheld

// The options panel (Y), sliding in from the right edge.
// mode: options and folders pick a row, info lists {t, v}, name edits `field`.
Item {
    id: p

    property bool open: false
    property string mode
    property var rows: []
    property int sel: 0
    property real u: 1
    property real midY: 500 * u
    property bool typing: false
    property alias field: input
    signal picked(int index)
    signal dismissed

    visible: slide.x < width

    // a tap beside the panel closes it
    Item {
        width: slide.x
        height: p.height
        TapHandler { onTapped: p.dismissed() }
    }

    Rectangle {
        id: slide
        width: Math.max(p.width * 0.32, 400 * p.u)
        height: p.height
        x: p.open ? p.width - width : p.width
        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#b0000000" }
            GradientStop { position: 0.3; color: "#d8000000" }
            GradientStop { position: 1; color: "#e8000000" }
        }
        Rectangle { width: 1; height: parent.height; color: "#50ffffff" }

        Column {
            id: list
            visible: p.mode === "options" || p.mode === "folders"
            x: 30 * p.u
            width: parent.width - 60 * p.u
            // a long folder list slides up so the picked row stays above the hints
            y: Math.min(Math.max(90 * p.u, p.midY - height / 2), p.height - 140 * p.u - (p.sel + 1) * 64 * p.u)
            Repeater {
                model: list.visible ? p.rows : []
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    width: list.width
                    height: 64 * p.u
                    Rectangle {
                        anchors.fill: parent
                        visible: row.index === p.sel
                        radius: 4 * p.u
                        color: "#22ffffff"
                        border.color: "white"
                        border.width: Math.max(1, 1.5 * p.u)
                    }
                    Text {
                        x: 22 * p.u
                        width: parent.width - 44 * p.u
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.t
                        color: "white"
                        elide: Text.ElideRight
                        font.family: "Noto Sans"
                        font.pixelSize: 27 * p.u
                    }
                    TapHandler { onTapped: { p.sel = row.index; p.picked(row.index); } }
                }
            }
        }

        Column {
            id: info
            visible: p.mode === "info"
            x: 40 * p.u
            width: parent.width - 80 * p.u
            y: Math.max(90 * p.u, p.midY - height / 2)
            spacing: 18 * p.u
            Text {
                text: "Information"
                color: "white"
                font.family: "Noto Sans"
                font.pixelSize: 30 * p.u
            }
            Rectangle { width: parent.width; height: 1; color: "#60ffffff" }
            Repeater {
                model: info.visible ? p.rows : []
                Column {
                    required property var modelData
                    width: info.width
                    Text { text: modelData.t; color: "#a0ffffff"; font.family: "Noto Sans"; font.pixelSize: 19 * p.u }
                    Text { width: parent.width; text: modelData.v; color: "white"; wrapMode: Text.Wrap; font.family: "Noto Sans"; font.pixelSize: 25 * p.u }
                }
            }
        }

        Column {
            visible: p.mode === "name"
            x: 40 * p.u
            width: parent.width - 80 * p.u
            y: 150 * p.u
            spacing: 16 * p.u
            Text { text: "New Folder"; color: "white"; font.family: "Noto Sans"; font.pixelSize: 30 * p.u }
            Rectangle {
                width: parent.width
                height: 60 * p.u
                radius: 4 * p.u
                color: "#22ffffff"
                border.color: "white"
                border.width: Math.max(1, 1.5 * p.u)
                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 18 * p.u
                    anchors.rightMargin: 18 * p.u
                    verticalAlignment: TextInput.AlignVCenter
                    color: "white"
                    selectionColor: "#60ffffff"
                    clip: true
                    maximumLength: 40
                    font.family: "Noto Sans"
                    font.pixelSize: 26 * p.u
                }
                Text {
                    x: 18 * p.u
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !input.text
                    text: "Folder name"
                    color: "#80ffffff"
                    font.family: "Noto Sans"
                    font.pixelSize: 26 * p.u
                }
            }
            Text {
                width: parent.width
                text: p.typing ? "Type the name, then Enter on the keyboard." : "Press " + Pad.label("A") + " to open the keyboard."
                color: "#c0ffffff"
                wrapMode: Text.Wrap
                font.family: "Noto Sans"
                font.pixelSize: 20 * p.u
            }
        }

        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 36 * p.u
            spacing: 28 * p.u
            visible: !p.typing
            Hint { u: p.u; key: "A"; label: p.mode === "name" ? "Keyboard" : "Select"; visible: p.mode !== "info" }
            Hint { u: p.u; key: "B"; label: "Back" }
        }
    }
}
