import QtQuick

// One row of the shared panels: a button, a toggle or a slider. PanelNav sets focused.
Rectangle {
    id: row

    property string text
    property string detail              // right-hand text
    property string kind: "button"      // button toggle slider
    property string hint                // what A does here, for the hint bar
    property bool checked
    property real value                 // slider, 0..1
    property real step: 0.05
    property bool focused
    property bool selected
    property bool focusable: true
    readonly property real u: Math.max(1, Math.min(Screen.width / 1280, Screen.height / 800))
    readonly property color fg: focused ? Theme.accentText : Theme.text

    signal activated()
    signal slid(real value)

    function adjust(d) {
        slid(Math.max(0, Math.min(1, value + d * step)));
    }

    width: parent ? parent.width : 0
    height: (kind === "slider" ? 80 : 56) * u
    radius: Theme.radius
    color: focused ? Theme.accent : Theme.card
    Behavior on color { ColorAnimation { duration: Theme.duration } }
    Accessible.role: kind === "slider" ? Accessible.Slider : kind === "toggle" ? Accessible.CheckBox : Accessible.Button
    Accessible.name: row.text
    Accessible.description: row.detail

    Rectangle {
        visible: row.selected && !row.focused
        x: 6 * row.u
        anchors.verticalCenter: label.verticalCenter
        width: 4 * row.u
        height: 24 * row.u
        radius: width / 2
        color: Theme.accent
    }
    Text {
        id: label
        x: 20 * row.u
        y: row.kind === "slider" ? 14 * row.u : (row.height - height) / 2
        width: row.width - x - (detailText.text ? detailText.width + 16 * row.u : 0) - detailText.anchors.rightMargin
        text: row.text
        color: row.fg
        elide: Text.ElideRight
        font.family: Theme.font
        font.pixelSize: 17 * row.u
        font.weight: row.selected ? Font.DemiBold : Font.Normal
    }
    Text {
        id: detailText
        anchors.right: parent.right
        anchors.rightMargin: (row.kind === "toggle" ? 80 : 20) * row.u
        anchors.verticalCenter: label.verticalCenter
        // the label keeps its full width first
        width: Math.max(0, Math.min(implicitWidth, row.width - label.x - label.implicitWidth - 16 * row.u - anchors.rightMargin))
        elide: Text.ElideRight
        text: row.detail
        color: row.fg
        opacity: 0.7
        font.family: Theme.font
        font.pixelSize: 15 * row.u
    }
    Rectangle {
        visible: row.kind === "toggle"
        anchors.right: parent.right
        anchors.rightMargin: 20 * row.u
        anchors.verticalCenter: parent.verticalCenter
        width: 46 * row.u
        height: 26 * row.u
        radius: height / 2
        color: row.checked ? (row.focused ? Theme.accentText : Theme.accent) : "transparent"
        border.width: row.checked ? 0 : 2 * row.u
        border.color: row.fg
        Rectangle {
            width: parent.height - 8 * row.u
            height: width
            radius: width / 2
            y: 4 * row.u
            x: row.checked ? parent.width - width - 4 * row.u : 4 * row.u
            color: row.checked ? (row.focused ? Theme.accent : Theme.accentText) : row.fg
            Behavior on x { NumberAnimation { duration: Theme.duration } }
        }
    }
    Item {
        id: bar
        visible: row.kind === "slider"
        x: 20 * row.u
        y: label.y + label.height + 14 * row.u
        width: row.width - 40 * row.u
        height: 8 * row.u
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: row.fg
            opacity: 0.22
        }
        Rectangle {
            width: Math.max(height, parent.width * row.value)
            height: parent.height
            radius: height / 2
            color: row.focused ? Theme.accentText : Theme.accent
        }
        Rectangle {
            width: 20 * row.u
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(parent.width - width, parent.width * row.value - width / 2))
            color: row.focused ? Theme.accentText : Theme.accent
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -16 * row.u
            preventStealing: true
            function set(m) { row.slid(Math.max(0, Math.min(1, (m.x - 16 * row.u) / bar.width))); }
            onPressed: m => set(m)
            onPositionChanged: m => set(m)
        }
    }
    TapHandler {
        enabled: row.focusable
        onTapped: row.activated()
    }
}
