import QtQuick
import GlueHandheld

// in-window so it needs no wtype and not the shared Osk, which loads Session and Apps
Rectangle {
    id: kb

    required property TextInput target
    property real u: 1
    signal submit()

    property bool shift: false
    property bool symbols: false
    property int row: 1
    property int col: 0

    readonly property var letters: [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "back"],
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "-"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l", "'", ";"],
        ["shift", "z", "x", "c", "v", "b", "n", "m", ",", ".", "/"],
        ["sym", "@", "space", "_", "enter"]
    ]
    readonly property var signs: [
        ["!", "@", "#", "$", "%", "^", "&", "*", "(", ")", "back"],
        ["~", "`", "=", "+", "[", "]", "{", "}", "\\", "|", "-"],
        [";", ":", "\"", "<", ">", "?", "€", "£", "°", "'", "¥"],
        ["shift", "§", "¿", "¡", "«", "»", "µ", "±", ",", ".", "/"],
        ["sym", "@", "space", "_", "enter"]
    ]
    readonly property var rows: symbols ? signs : letters
    readonly property var labels: ({ back: "Delete", enter: "Log in", shift: "Shift", space: "Space" })
    readonly property var spans: ({ sym: 2, space: 5, enter: 2 })
    readonly property real gap: 8 * u
    readonly property real keyH: 54 * u

    implicitHeight: keyH * 5 + gap * 4 + 28 * u
    radius: 22 * u
    color: Theme.panel

    function insert(s) {
        target.insert(target.cursorPosition, s);
    }
    function type(k) {
        if (k === "shift") {
            shift = !shift;
        } else if (k === "sym") {
            symbols = !symbols;
            shift = false;
        } else if (k === "back") {
            if (target.cursorPosition > 0)
                target.remove(target.cursorPosition - 1, target.cursorPosition);
        } else if (k === "enter") {
            submit();
        } else {
            insert(k === "space" ? " " : shift ? k.toUpperCase() : k);
            shift = false;
        }
    }
    function move(dir) {
        if (dir === "left" || dir === "right") {
            col = (col + (dir === "left" ? -1 : 1) + rows[row].length) % rows[row].length;
        } else {
            const nr = (row + (dir === "up" ? -1 : 1) + rows.length) % rows.length;
            col = Math.round(col * (rows[nr].length - 1) / (rows[row].length - 1));
            row = nr;
        }
    }
    // true when the button was a keyboard one
    function press(b) {
        const map = { a: rows[row][col], b: "back", x: "space", y: "shift" };
        if (!map[b])
            return false;
        type(map[b]);
        return true;
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14 * kb.u
        spacing: kb.gap
        Repeater {
            model: kb.rows
            Row {
                id: line
                required property var modelData
                required property int index
                readonly property real unit: (width - kb.gap * 10) / 11
                width: parent.width
                spacing: kb.gap
                Repeater {
                    model: line.modelData
                    Rectangle {
                        id: key
                        required property string modelData
                        required property int index
                        readonly property bool focused: kb.row === line.index && kb.col === index
                        readonly property int span: kb.spans[modelData] ?? 1
                        width: line.unit * span + kb.gap * (span - 1)
                        height: kb.keyH
                        radius: 12 * kb.u
                        color: focused ? Theme.accent : (modelData === "shift" && kb.shift) ? Qt.lighter(Theme.card, 1.8) : Theme.card
                        Behavior on color { ColorAnimation { duration: 90 } }
                        Text {
                            anchors.centerIn: parent
                            text: kb.labels[key.modelData] ?? (key.modelData === "sym" ? (kb.symbols ? "abc" : "#+=") : kb.shift ? key.modelData.toUpperCase() : key.modelData)
                            color: key.focused ? Theme.accentText : Theme.text
                            font.family: Theme.font
                            font.pixelSize: (key.modelData.length > 1 ? 16 : 21) * kb.u
                        }
                        TapHandler {
                            onTapped: {
                                kb.row = line.index;
                                kb.col = key.index;
                                kb.type(key.modelData);
                            }
                        }
                    }
                }
            }
        }
    }
}
