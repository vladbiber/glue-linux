import QtQuick
import GlueHandheld

// Everything installed: Games / Apps tabs (L1/R1 or the d-pad) beside a grid, or one folder's apps.
Item {
    id: root

    property real k: 1
    property real kx: 1
    property real ky: 1
    property var folder: null
    property int tab: 0
    property bool side: false       // focus on the Games / Apps column
    property alias current: grid.currentIndex
    readonly property var tabs: [{ name: "Games", glyph: "controller", list: Apps.games }, { name: "Apps", glyph: "apps", list: Apps.desktop }]
    readonly property var items: (folder ? folder.apps : tabs[tab].list).slice().sort((a, b) => a.name.localeCompare(b.name))
    readonly property var item: items[grid.currentIndex] ?? null

    signal activated(var item)

    function nav(d) {
        if (side && !folder) {
            if (d === "up" || d === "down")
                setTab(tab + (d === "up" ? -1 : 1));
            else if (d === "right" && items.length)
                side = false;
            return;
        }
        // GridView has no columns property
        const c = Math.max(1, Math.round(grid.width / grid.cellWidth)), i = grid.currentIndex;
        if (!folder && (!items.length || (d === "left" && i % c === 0))) {
            side = true;
            return;
        }
        let n = d === "left" ? i - 1 : d === "right" ? i + 1 : d === "up" ? i - c : i + c;
        // down into a short last row lands on its last item
        if (d === "down" && n >= items.length && Math.floor(i / c) < Math.floor((items.length - 1) / c))
            n = items.length - 1;
        if (n >= 0 && n < items.length && !((d === "left" || d === "right") && Math.floor(n / c) !== Math.floor(i / c)))
            grid.currentIndex = n;
    }
    function setTab(t) {
        if (folder || t < 0 || t > 1)
            return;
        tab = t;
        grid.currentIndex = 0;
    }

    Text {
        x: 44 * root.kx
        y: 39 * root.ky - height / 2
        text: root.folder ? root.folder.name : "Library"
        color: "white"
        font.family: "Noto Sans"
        font.weight: Font.Light
        font.pixelSize: 23 * root.k
    }
    Rectangle {
        y: 57 * root.ky
        width: parent.width
        height: Math.max(1, root.k * 0.6)
        color: "#668fb8ff"
    }

    Column {
        visible: !root.folder
        x: 57 * root.kx
        y: 76 * root.ky
        width: 146 * root.k
        spacing: 4 * root.k
        Repeater {
            model: root.tabs
            Rectangle {
                id: tabItem
                required property var modelData
                required property int index
                width: parent.width
                height: 34 * root.k
                readonly property bool lit: root.tab === index && root.side
                color: lit ? "#f0f6ff" : root.tab === index ? "#26ffffff" : "transparent"
                border.color: root.tab === index ? "#f0f6ff" : "transparent"
                border.width: Math.max(2, root.k * 1.2)
                Glyph {
                    x: 8 * root.k
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20 * root.k
                    height: width
                    name: tabItem.modelData.glyph
                    color: tabItem.lit ? "#0a2f8a" : "white"
                }
                Text {
                    x: 38 * root.k
                    anchors.verticalCenter: parent.verticalCenter
                    text: tabItem.modelData.name
                    color: tabItem.lit ? "#0a2f8a" : "white"
                    font.family: "Noto Sans"
                    font.pixelSize: 13 * root.k
                }
                Text {
                    anchors { right: parent.right; rightMargin: 10 * root.k; verticalCenter: parent.verticalCenter }
                    text: tabItem.modelData.list.length
                    color: tabItem.lit ? "#0a2f8a" : "white"
                    font.family: "Noto Sans"
                    font.pixelSize: 10 * root.k
                }
                TapHandler { onTapped: root.setTab(tabItem.index) }
            }
        }
    }

    GridView {
        id: grid
        x: (root.folder ? 57 : 246) * root.kx
        y: 72 * root.ky
        width: Math.floor((parent.width - x - 40 * root.kx) / cellWidth) * cellWidth
        height: 382 * root.ky - y
        cellWidth: 166 * root.k
        cellHeight: 83 * root.k
        clip: true
        model: root.items
        highlightRangeMode: GridView.ApplyRange
        preferredHighlightBegin: 0
        preferredHighlightEnd: height
        highlightMoveDuration: 200
        boundsBehavior: Flickable.StopAtBounds

        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool focused: GridView.isCurrentItem
            width: grid.cellWidth
            height: grid.cellHeight
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1.5 * root.k
                color: "#2c64d0"
                Tile {
                    width: parent.height
                    height: width
                    item: cell.modelData
                    running: !!Apps.running(cell.modelData)
                    artSize: 200
                }
                Text {
                    x: parent.height + 6 * root.k
                    y: 6 * root.k
                    width: parent.width - x - 6 * root.k
                    text: cell.modelData.name
                    color: "white"
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    font.family: "Noto Sans"
                    font.pixelSize: 10.5 * root.k
                }
            }
            Rectangle {
                anchors.fill: parent
                visible: cell.focused && !root.side
                color: "transparent"
                border.color: "#f0f6ff"
                border.width: Math.max(2, root.k * 1.2)
            }
            TapHandler {
                onTapped: {
                    if (cell.focused && !root.side)
                        root.activated(cell.modelData);
                    grid.currentIndex = cell.index;
                    root.side = false;
                }
            }
        }
    }
    Text {
        visible: root.items.length === 0
        anchors.centerIn: grid
        text: root.folder ? "This folder is empty" : "Nothing here yet"
        color: "#b8d0ff"
        font.family: "Noto Sans"
        font.pixelSize: 13 * root.k
    }
}
