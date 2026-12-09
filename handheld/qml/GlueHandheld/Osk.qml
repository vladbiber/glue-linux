import QtQuick
import Quickshell
import Quickshell.Wayland

// On-screen keyboard, shown while Session.keyboard is on. The app keeps the
// keyboard focus and gets the text through wtype. Pad: d-pad moves, A types,
// B deletes, X space, Y shift, start enter, L1/R1 move the cursor. Touch works too.
PanelWindow {
    id: root

    property color base: "#ee15171c"
    property color keyColor: "#2affffff"
    property color focusColor: "#ffffff"
    property color textColor: "#ffffff"
    property color focusText: "#101114"
    property real radius: 10
    property string fontFamily: "Inter"
    property bool shift: false
    property int row: 1
    property int col: 0

    readonly property var rows: [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "back"],
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "-"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l", "'", "enter"],
        ["shift", "z", "x", "c", "v", "b", "n", "m", ",", ".", "/"],
        ["@", "left", "space", "right", "hide"]
    ]
    readonly property var labels: ({ back: "⌫", enter: "Enter", shift: "Shift", space: "Space", left: "←", right: "→", hide: "Hide" })

    visible: Session.keyboard
    anchors { left: true; right: true; bottom: true }
    implicitHeight: Math.round(Math.min(screen.height * 0.42, screen.width * 0.32))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-osk"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function type(k) {
        if (k === "shift") {
            shift = !shift;
        } else if (k === "hide") {
            Session.keyboard = false;
        } else if (k === "back" || k === "enter" || k === "left" || k === "right") {
            Quickshell.execDetached(["wtype", "-k", ({ back: "BackSpace", enter: "Return", left: "Left", right: "Right" })[k]]);
        } else {
            Quickshell.execDetached(["wtype", "--", k === "space" ? " " : shift ? k.toUpperCase() : k]);
            shift = false;
        }
    }
    function move(dr, dc) {
        if (dr) {
            const nr = (row + dr + rows.length) % rows.length;
            col = Math.round(col * (rows[nr].length - 1) / (rows[row].length - 1));
            row = nr;
        } else {
            col = (col + dc + rows[row].length) % rows[row].length;
        }
    }

    Connections {
        target: Pad
        enabled: root.visible
        function onNav(dir) { root.move(dir === "up" ? -1 : dir === "down" ? 1 : 0, dir === "left" ? -1 : dir === "right" ? 1 : 0); }
        function onPressed(b) {
            const map = { a: root.rows[root.row][root.col], b: "back", x: "space", y: "shift", start: "enter", l1: "left", r1: "right" };
            if (map[b])
                root.type(map[b]);
        }
    }

    Rectangle {
        anchors.fill: parent
        color: root.base
        topLeftRadius: root.radius * 1.6
        topRightRadius: root.radius * 1.6

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            Repeater {
                model: root.rows
                Row {
                    id: line
                    required property var modelData
                    required property int index
                    readonly property real unit: (parent.width - spacing * 10) / 11
                    spacing: 8
                    height: (root.implicitHeight - 24 - 8 * 4) / 5
                    Repeater {
                        model: line.modelData
                        Rectangle {
                            id: key
                            required property string modelData
                            required property int index
                            readonly property bool focused: root.row === line.index && root.col === index
                            readonly property int span: ({ space: 5, hide: 3 })[modelData] ?? 1
                            width: line.unit * span + line.spacing * (span - 1)
                            height: line.height
                            radius: root.radius
                            color: focused ? root.focusColor : (modelData === "shift" && root.shift) ? Qt.lighter(root.keyColor, 2) : root.keyColor
                            Behavior on color { ColorAnimation { duration: 90 } }
                            Text {
                                anchors.centerIn: parent
                                text: root.labels[key.modelData] ?? (root.shift ? key.modelData.toUpperCase() : key.modelData)
                                color: key.focused ? root.focusText : root.textColor
                                font.family: root.fontFamily
                                font.pixelSize: Math.max(14, line.height * 0.36)
                            }
                            TapHandler {
                                onTapped: {
                                    root.row = line.index;
                                    root.col = key.index;
                                    root.type(key.modelData);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
