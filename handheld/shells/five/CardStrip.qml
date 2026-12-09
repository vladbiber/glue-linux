import QtQuick
import GlueHandheld

// Open apps as cards; the current one is bigger and sits at lead.
// before: show the cards ahead of it too (they slide off the left otherwise).
Item {
    id: root
    property var model: []
    property int current: 0
    property bool active: true
    property real lead: 0
    property bool before: false
    property real s: 1
    signal picked(int index)
    signal swiped(int index)
    readonly property real bigW: 365 * s
    readonly property real smallW: 300 * s
    readonly property real smallH: 332 * s
    readonly property real gap: 14 * s
    height: 438 * s

    Repeater {
        model: root.model
        AppCard {
            id: card
            required property var modelData
            required property int index
            readonly property bool big: index === root.current
            readonly property int d: index - root.current
            toplevel: modelData
            s: root.s
            focused: big && root.active
            width: big ? root.bigW : root.smallW
            height: big ? root.height : root.smallH
            y: root.height - height
            x: root.lead + (d <= 0 ? d * (root.smallW + root.gap) : root.bigW + root.gap + (d - 1) * (root.smallW + root.gap))
            opacity: d < 0 && !root.before ? 0 : 1
            visible: opacity > 0 && x < root.width && x + width > 0
            Behavior on x { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Theme.duration } }
            TapHandler { onTapped: root.picked(card.index) }
        }
    }
    DragHandler {
        target: null
        yAxis.enabled: false
        onActiveChanged: if (!active && root.model.length)
            root.swiped(Math.max(0, Math.min(root.model.length - 1, root.current - Math.round(translation.x / (root.smallW + root.gap)))))
    }
}
