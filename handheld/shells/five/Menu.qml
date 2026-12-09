import QtQuick
import GlueHandheld

// Options popover: items are {label, act}; the owner moves sel with the pad.
Rectangle {
    id: root
    property var items: []
    property int sel: 0
    property real s: 1
    readonly property bool open: items.length > 0

    function move(d) {
        sel = Math.max(0, Math.min(items.length - 1, sel + d));
    }
    function run(i) {
        const it = items[i ?? sel];
        if (it)
            it.act();
    }

    visible: open
    width: 380 * s
    height: list.height + 20 * s
    radius: 14 * s
    color: "#f21a1d29"
    border.color: "#1fffffff"
    border.width: 1
    onItemsChanged: sel = 0

    Column {
        id: list
        x: 10 * root.s
        y: 10 * root.s
        width: parent.width - 20 * root.s
        Repeater {
            model: root.items
            Rectangle {
                required property var modelData
                required property int index
                width: list.width
                height: 54 * root.s
                radius: 10 * root.s
                color: index === root.sel ? "#ffffff" : "transparent"
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 18 * root.s
                    text: parent.modelData.label
                    color: parent.index === root.sel ? "#0b0d17" : "white"
                    font.family: Theme.font
                    font.pixelSize: 21 * root.s
                }
                TapHandler {
                    onTapped: {
                        root.sel = parent.index;
                        root.run(parent.index);
                    }
                }
            }
        }
    }
}
