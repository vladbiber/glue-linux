import QtQuick
import Quickshell
import Quickshell.Wayland
import GlueHandheld

// While Home is held: the open apps in a strip that follows Windows.active as L1/R1 cycle.
PanelWindow {
    id: sw

    readonly property real u: Math.min(width / 1280, height / 800)

    visible: Session.switcher || box.opacity > 0
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-switcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: box
        anchors.fill: parent
        opacity: Session.switcher ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Rectangle {
            anchors.fill: parent
            color: "#b3080a0f"
        }

        ListView {
            id: strip
            readonly property real cardW: 150 * sw.u
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -20 * sw.u
            width: parent.width
            height: cardW * 1.5 * 1.12 + 70 * sw.u
            orientation: ListView.Horizontal
            spacing: 26 * sw.u
            interactive: false
            model: Windows.list
            currentIndex: Windows.list.indexOf(Windows.active)
            // centre the current card; short lists sit in the middle
            readonly property real fill: count * (cardW + spacing) - spacing
            leftMargin: Math.max(0, (width - fill) / 2)
            preferredHighlightBegin: (width - cardW) / 2
            preferredHighlightEnd: (width + cardW) / 2
            highlightRangeMode: fill > width ? ListView.StrictlyEnforceRange : ListView.NoHighlightRange
            highlightMoveDuration: 180

            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool cur: ListView.isCurrentItem
                width: strip.cardW
                height: strip.height
                Tile {
                    id: tile
                    y: strip.cardW * 0.08
                    width: strip.cardW
                    height: width * 1.5
                    window: card.modelData
                    label: false
                    focused: card.cur
                    scale: card.cur ? 1.12 : 0.94
                    opacity: card.cur ? 1 : 0.7
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
                Text {
                    anchors { top: tile.bottom; topMargin: 30 * sw.u; horizontalCenter: parent.horizontalCenter }
                    width: strip.cardW + 40 * sw.u
                    horizontalAlignment: Text.AlignHCenter
                    text: tile.a?.name ?? ""
                    elide: Text.ElideRight
                    color: card.cur ? Theme.text : Theme.subtext
                    font.family: Theme.font
                    font.pixelSize: 16 * sw.u
                    font.weight: card.cur ? Font.DemiBold : Font.Normal
                }
                TapHandler { onTapped: Session.switchTo(card.modelData) }
            }
        }

        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 * sw.u }
            spacing: 28 * sw.u
            Hint { u: sw.u; key: "lr"; text: "Switch"; onTapped: Windows.cycle(1) }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Release " + Pad.label("Home") + " to open"
                color: Theme.subtext
                font.family: Theme.font
                font.pixelSize: 15 * sw.u
            }
        }
    }
}
