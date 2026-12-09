import QtQuick
import GlueHandheld

// The options menu: a title and a list of {text, run}. A runs, B closes.
Item {
    id: m

    property real u: 1
    property bool open: false
    property string title
    property var items: []
    property int idx: 0

    function show(t, list) {
        title = t;
        items = list;
        idx = 0;
        open = true;
    }
    function run(i) {
        const it = items[i];
        open = false;
        if (it)
            it.run();       // may open a submenu
    }
    function nav(d) {
        if (d === "up" || d === "down")
            idx = (idx + (d === "up" ? -1 : 1) + items.length) % items.length;
    }
    function press(b) {
        if (b === "a")
            run(idx);
        else if (b === "b" || b === "start")
            open = false;
    }

    anchors.fill: parent
    opacity: open ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.duration } }

    Rectangle {
        anchors.fill: parent
        color: "#99000000"
        TapHandler { onTapped: m.open = false }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 420 * m.u
        height: col.implicitHeight + 24 * m.u
        radius: 22 * m.u
        color: Theme.panel
        border.color: "#1fffffff"
        scale: m.open ? 1 : 0.96
        Behavior on scale { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }

        Column {
            id: col
            x: 12 * m.u
            y: 12 * m.u
            width: parent.width - 24 * m.u
            Text {
                width: parent.width
                leftPadding: 14 * m.u
                topPadding: 8 * m.u
                bottomPadding: 12 * m.u
                text: m.title
                elide: Text.ElideRight
                color: Theme.subtext
                font.family: Theme.font
                font.pixelSize: 15 * m.u
                font.weight: Font.Medium
            }
            Repeater {
                model: m.items
                Rectangle {
                    id: item
                    required property var modelData
                    required property int index
                    readonly property bool cur: index === m.idx
                    width: col.width
                    height: 52 * m.u
                    radius: 14 * m.u
                    color: cur ? Theme.accent : "transparent"
                    Behavior on color { ColorAnimation { duration: 90 } }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 16 * m.u
                        text: item.modelData.text
                        color: item.cur ? Theme.accentText : Theme.text
                        font.family: Theme.font
                        font.pixelSize: 18 * m.u
                        font.weight: item.cur ? Font.DemiBold : Font.Normal
                    }
                    TapHandler {
                        onTapped: {
                            m.idx = item.index;
                            m.run(item.index);
                        }
                    }
                }
            }
        }
    }
}
