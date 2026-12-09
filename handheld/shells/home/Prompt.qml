import QtQuick
import GlueHandheld

// Asks for a name, typed on the on-screen keyboard. done(name) returns "" or an error to show.
Item {
    id: p

    property real u: 1
    property bool open: false
    property string title
    property string error
    property var done: null

    function show(t, text, fn) {
        title = t;
        done = fn;
        error = "";
        field.text = text;
        open = true;
        field.selectAll();
        field.forceActiveFocus();
        Session.keyboard = true;
    }
    function commit() {
        const n = field.text.trim();
        const err = n ? done(n) : "Type a name";
        if (err) {
            error = err;
            return;
        }
        close();
    }
    function close() {
        open = false;
        Session.keyboard = false;
    }
    function press(b) {
        if (b === "a")
            commit();
        else if (b === "b")
            close();
        else if (b === "y")
            Session.keyboard = true;
    }

    anchors.fill: parent
    opacity: open ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.duration } }

    Rectangle {
        anchors.fill: parent
        color: "#b3000000"
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        // above the on-screen keyboard
        y: Math.max(24 * p.u, (p.height * 0.58 - height) / 2)
        width: 520 * p.u
        height: col.implicitHeight + 48 * p.u
        radius: 24 * p.u
        color: Theme.panel
        border.color: "#1fffffff"

        Column {
            id: col
            x: 28 * p.u
            y: 24 * p.u
            width: parent.width - 56 * p.u
            spacing: 16 * p.u
            Text {
                text: p.title
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 22 * p.u
                font.weight: Font.DemiBold
            }
            Rectangle {
                width: parent.width
                height: 54 * p.u
                radius: 14 * p.u
                color: "#14ffffff"
                border.color: field.activeFocus ? Theme.accent : "#33ffffff"
                border.width: 2
                TapHandler {
                    onTapped: {
                        field.forceActiveFocus();
                        Session.keyboard = true;
                    }
                }
                TextInput {
                    id: field
                    anchors.fill: parent
                    anchors.leftMargin: 18 * p.u
                    anchors.rightMargin: 18 * p.u
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    maximumLength: 32
                    clip: true
                    font.family: Theme.font
                    font.pixelSize: 20 * p.u
                    onTextEdited: p.error = ""
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                            p.commit();
                            e.accepted = true;
                        } else if (e.key === Qt.Key_Escape) {
                            p.close();
                            e.accepted = true;
                        }
                    }
                }
            }
            Text {
                visible: p.error !== ""
                text: p.error
                color: "#ff8a8a"
                font.family: Theme.font
                font.pixelSize: 15 * p.u
            }
            Row {
                anchors.right: parent.right
                spacing: 12 * p.u
                Repeater {
                    model: [["Cancel", "b"], ["Done", "a"]]
                    Rectangle {
                        id: btn
                        required property var modelData
                        width: 120 * p.u
                        height: 46 * p.u
                        radius: height / 2
                        color: modelData[1] === "a" ? Theme.accent : "#1fffffff"
                        Text {
                            anchors.centerIn: parent
                            text: btn.modelData[0]
                            color: btn.modelData[1] === "a" ? Theme.accentText : Theme.text
                            font.family: Theme.font
                            font.pixelSize: 17 * p.u
                            font.weight: Font.Medium
                        }
                        TapHandler { onTapped: p.press(btn.modelData[1]) }
                    }
                }
            }
        }
    }
}
