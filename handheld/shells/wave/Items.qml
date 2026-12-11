import QtQuick

// One category's items, stacked on the column's x: earlier ones above the
// category row, the selected one under it, later ones below.
// An entry: {title, sub, icon (url), glyph, wide (cover art)}.
Item {
    id: col

    property var model: []
    property int sel: 0
    property real u: 1
    property bool focused: false
    property real pulse: 0
    property bool collapsed: false  // a folder of this column is open: only the selected icon stays
    property real textWidth: 600
    signal tapped(int index)

    // centre y for an item `d` steps from the selection (1080p layout, scaled by u)
    function yOf(d) {
        return (d === 0 ? 500 : d < 0 ? 120 + (d + 1) * 80 : 680 + (d - 1) * 80) * u;
    }

    // the model lands after it settles: DesktopEntries adds apps one by one at start,
    // and a rebuild per app kept a 300-app library frozen for seconds
    property var shown: []
    onModelChanged: settle.restart()
    Timer { id: settle; interval: 30; running: true; onTriggered: col.shown = col.model }

    Repeater {
        model: col.shown
        Item {
            id: it
            required property var modelData
            required property int index
            readonly property bool cur: index === col.sel
            readonly property real h: (modelData.wide ? (cur ? 84 : 52) : modelData.icon ? (cur ? 92 : 58) : (cur ? 66 : 44)) * col.u

            y: col.yOf(index - col.sel)
            Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            visible: y > -60 * col.u && y < col.height + 60 * col.u && opacity > 0
            opacity: col.collapsed && !cur ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 180 } }

            Item {
                id: ico
                width: it.modelData.wide ? it.h * 460 / 215 : it.h
                height: it.h
                x: -width / 2
                y: -height / 2
                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                // the gentle pulse rides on the ribbon's clock, so it costs no extra frames
                scale: it.cur && col.focused ? 1 + 0.035 * Math.sin(col.pulse) : 1
                Image {
                    anchors.fill: parent
                    visible: !!it.modelData.icon
                    source: it.visible ? it.modelData.icon ?? "" : ""
                    sourceSize: it.modelData.wide ? Qt.size(230, 108) : Qt.size(128, 128)
                    fillMode: it.modelData.wide ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                }
                Glyph {
                    anchors.fill: parent
                    visible: !it.modelData.icon && !!it.modelData.glyph
                    name: it.modelData.glyph ?? ""
                }
            }

            Column {
                x: 120 * col.u
                y: -height / 2
                width: col.textWidth
                opacity: col.collapsed ? 0 : it.cur ? 1 : 0.62
                Behavior on opacity { NumberAnimation { duration: 180 } }
                Text {
                    width: parent.width
                    text: it.modelData.title
                    color: "white"
                    elide: Text.ElideRight
                    font.family: "Noto Sans"
                    font.pixelSize: (it.cur ? 31 : 28) * col.u
                    style: it.cur ? Text.Raised : Text.Normal
                    styleColor: "#40000000"
                }
                Text {
                    width: parent.width
                    visible: !!it.modelData.sub
                    text: it.modelData.sub ?? ""
                    color: "white"
                    opacity: 0.85
                    elide: Text.ElideRight
                    font.family: "Noto Sans"
                    font.pixelSize: 20 * col.u
                }
            }

            // the tap area spans the icon and the title
            Item {
                x: -ico.width / 2
                y: -40 * col.u
                width: ico.width / 2 + 120 * col.u + col.textWidth
                height: 80 * col.u
                TapHandler { onTapped: col.tapped(it.index) }
            }
        }
    }
}
