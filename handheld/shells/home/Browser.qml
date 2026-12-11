import QtQuick
import GlueHandheld

// A grid of apps over the home: the library (full screen, tabs on L1/R1 or up from the top row) or a folder (a panel).
Item {
    id: b

    property real u: 1
    property bool open: false
    property bool full: true
    property string title
    property var tabs: []           // [{name, apps}]
    property int tab: 0
    property bool active: true      // has the pad: draw the focus ring
    property bool atTabs: false     // the pad is on the tab strip, not the grid
    readonly property var apps: tabs[tab]?.apps ?? []
    readonly property var current: apps[grid.currentIndex] ?? null
    property int keep: 0

    signal launch(var app)
    signal options(var app)

    function show(t) {
        tab = t || 0;
        keep = 0;
        grid.currentIndex = 0;
        grid.positionViewAtBeginning();
        atTabs = !apps.length && tabs.length > 1;
        open = true;
    }
    function nav(d) {
        if (atTabs) {
            if (d === "left" || d === "right") {
                show((tab + (d === "left" ? -1 : 1) + tabs.length) % tabs.length);
                atTabs = true;
            } else if (d === "down" && apps.length) {
                atTabs = false;
            }
            return;
        }
        const i = grid.currentIndex;
        if (d === "left") grid.moveCurrentIndexLeft();
        else if (d === "right") grid.moveCurrentIndexRight();
        else if (d === "up") grid.moveCurrentIndexUp();
        else if (d === "down") grid.moveCurrentIndexDown();
        if (grid.currentIndex === i) {
            const cols = Math.max(1, Math.floor(grid.width / grid.cellWidth));
            if ((d === "up" || !apps.length) && tabs.length > 1)
                atTabs = true;
            // nothing right below, but a shorter last row: go to its end
            else if (d === "down" && Math.floor(i / cols) < Math.floor((apps.length - 1) / cols))
                grid.currentIndex = apps.length - 1;
        }
        keep = grid.currentIndex;
    }
    function press(btn) {
        if (atTabs && btn === "a")
            atTabs = !apps.length;
        else if (btn === "a")
            launch(current);
        else if (btn === "start" && current && !atTabs)
            options(current);
        else if (btn === "b")
            open = false;
        else if ((btn === "l1" || btn === "r1") && tabs.length > 1)
            show((tab + (btn === "l1" ? -1 : 1) + tabs.length) % tabs.length);
    }

    // a model change resets the view; stay near where we were
    onAppsChanged: Qt.callLater(() => grid.currentIndex = Math.max(0, Math.min(keep, apps.length - 1)))

    anchors.fill: parent
    opacity: open ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.duration } }

    Rectangle {
        anchors.fill: parent
        color: b.full ? "#0c0f17" : "#a6000000"
        TapHandler { onTapped: if (!b.full) b.open = false }
    }

    Rectangle {
        id: panel
        readonly property real cellW: 152 * b.u
        readonly property real cellH: 262 * b.u
        readonly property int cols: Math.max(1, Math.floor((b.width - (b.full ? 112 : 160) * b.u) / cellW))
        readonly property int span: b.full ? cols : Math.min(cols, Math.max(3, b.apps.length))
        anchors.horizontalCenter: parent.horizontalCenter
        y: b.full ? 0 : 92 * b.u
        width: b.full ? b.width : span * cellW + 64 * b.u
        height: b.full ? b.height : Math.min(b.height - 200 * b.u, head.height + Math.ceil(b.apps.length / span) * cellH + 64 * b.u)
        radius: b.full ? 0 : 26 * b.u
        color: b.full ? "transparent" : Theme.panel
        border.color: b.full ? "transparent" : "#1fffffff"
        scale: b.open ? 1 : 0.97
        Behavior on scale { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; enabled: !b.full }

        Row {
            id: head
            x: grid.x + (panel.cellW - 128 * b.u) / 2
            y: b.full ? 28 * b.u : 24 * b.u
            height: 52 * b.u
            spacing: 28 * b.u
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: b.title
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: (b.full ? 30 : 24) * b.u
                font.weight: Font.DemiBold
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8 * b.u
                visible: b.tabs.length > 1
                Repeater {
                    model: b.tabs
                    Rectangle {
                        id: tabItem
                        required property var modelData
                        required property int index
                        readonly property bool cur: index === b.tab
                        readonly property bool lit: cur && b.atTabs && b.active
                        width: tabText.implicitWidth + 36 * b.u
                        height: 40 * b.u
                        radius: height / 2
                        color: lit ? "white" : cur ? Theme.accent : "#1affffff"
                        scale: lit ? 1.08 : 1
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Text {
                            id: tabText
                            anchors.centerIn: parent
                            text: tabItem.modelData.name + "  " + tabItem.modelData.apps.length
                            color: tabItem.lit ? "#0d1017" : tabItem.cur ? Theme.accentText : Theme.text
                            font.family: Theme.font
                            font.pixelSize: 16 * b.u
                            font.weight: Font.Medium
                        }
                        TapHandler { onTapped: b.show(tabItem.index) }
                    }
                }
            }
        }

        GridView {
            id: grid
            anchors { top: head.bottom; topMargin: 12 * b.u; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            width: panel.span * panel.cellW
            cellWidth: panel.cellW
            cellHeight: panel.cellH
            clip: true
            topMargin: 10 * b.u
            bottomMargin: b.full ? 90 * b.u : 16 * b.u
            model: b.apps
            highlightMoveDuration: 160
            keyNavigationWraps: false
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                width: grid.cellWidth
                height: grid.cellHeight
                Tile {
                    id: tile
                    x: (parent.width - width) / 2
                    y: 6 * b.u
                    width: 128 * b.u
                    height: 192 * b.u
                    app: cell.modelData
                    label: false
                    focused: b.active && !b.atTabs && cell.GridView.isCurrentItem
                    running: !!Apps.running(cell.modelData)
                    pinned: Apps.isPinned(cell.modelData.id)
                    scale: focused ? 1.06 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
                }
                Text {
                    anchors { top: tile.bottom; topMargin: 14 * b.u; horizontalCenter: parent.horizontalCenter }
                    width: tile.width + 10 * b.u
                    horizontalAlignment: Text.AlignHCenter
                    text: cell.modelData.name
                    elide: Text.ElideRight
                    color: tile.focused ? Theme.text : Theme.subtext
                    font.family: Theme.font
                    font.pixelSize: 14 * b.u
                }
                TapHandler {
                    onTapped: {
                        grid.currentIndex = b.keep = cell.index;
                        b.launch(cell.modelData);
                    }
                    onLongPressed: {
                        grid.currentIndex = b.keep = cell.index;
                        b.options(cell.modelData);
                    }
                }
            }
        }

        Text {
            anchors.centerIn: grid
            visible: b.apps.length === 0
            text: "Nothing here yet"
            color: Theme.subtext
            font.family: Theme.font
            font.pixelSize: 18 * b.u
        }
    }
}
