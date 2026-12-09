import QtQuick
import Quickshell
import Quickshell.Wayland
import GlueHandheld

// Open apps as a centred card strip while Home is held; follows Windows.active.
PanelWindow {
    id: root

    readonly property real k: Math.min(screen.width / 800, screen.height / 450)

    visible: Session.switcher
    anchors { left: true; right: true }
    implicitHeight: 170 * k
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-switcher"
    // keys stay with the app; the pad drives this through the core
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        color: "#e6062066"
        Rectangle { width: parent.width; height: 1; color: "#668fb8ff" }
        Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: "#668fb8ff" }
    }

    ListView {
        id: strip
        anchors.fill: parent
        anchors.topMargin: 18 * root.k
        anchors.bottomMargin: 14 * root.k
        orientation: ListView.Horizontal
        spacing: 10 * root.k
        model: Windows.list
        currentIndex: Windows.list.indexOf(Windows.active)
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - 110 * root.k) / 2
        preferredHighlightEnd: (width + 110 * root.k) / 2
        highlightMoveDuration: Theme.duration
        interactive: true

        delegate: Item {
            id: card
            required property var modelData
            required property int index
            readonly property var app: Apps.all.find(a => (a.appId || "").toLowerCase() === (modelData.appId || "").toLowerCase()) ?? null
            readonly property bool focused: ListView.isCurrentItem
            width: 110 * root.k
            height: strip.height

            Item {
                width: parent.width
                height: width
                scale: card.focused ? 1 : 0.86
                Behavior on scale { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
                Tile {
                    anchors.fill: parent
                    item: card.app ?? { kind: "window", art: ({}), name: card.modelData.appId ?? "", appId: card.modelData.appId, icon: Quickshell.iconPath(card.modelData.appId || "", true) }
                    artSize: Math.round(110 * root.k)
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -2 * root.k
                    visible: card.focused
                    color: "transparent"
                    border.color: "#e8f4ff"
                    border.width: Math.max(2, 1.4 * root.k)
                }
            }
            Text {
                anchors.bottom: parent.bottom
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: card.app?.name ?? card.modelData.title ?? card.modelData.appId
                elide: Text.ElideRight
                color: card.focused ? "white" : "#b8d0ff"
                font.family: "Noto Sans"
                font.pixelSize: 11 * root.k
            }
            TapHandler { onTapped: Session.switchTo(card.modelData) }
        }
    }
}
