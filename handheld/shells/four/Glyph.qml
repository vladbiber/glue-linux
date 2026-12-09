import QtQuick
import QtQuick.Shapes

// Line icons drawn on a 24x24 grid.
Item {
    id: root

    property string name
    property color color: "white"
    property real stroke: 1.7

    readonly property var paths: ({
        library: "M4 4h6.5v6.5H4z M13.5 4H20v6.5h-6.5z M4 13.5h6.5V20H4z M13.5 13.5H20V20h-6.5z",
        apps: "M4 4h3v3H4z M10.5 4h3v3h-3z M17 4h3v3h-3z M4 10.5h3v3H4z M10.5 10.5h3v3h-3z M17 10.5h3v3h-3z M4 17h3v3H4z M10.5 17h3v3h-3z M17 17h3v3h-3z",
        wallpaper: "M3 5h18v14H3z M3 16l5-5 4 4 3-3 6 6 M16.5 7.5a1.5 1.5 0 1 0 0.01 0",
        controller: "M7.5 7h9c3 0 5.5 3.5 5.5 8c0 2.5-1 4-2.5 4c-2 0-3-3-5-3h-5c-2 0-3 3-5 3C3 19 2 17.5 2 15c0-4.5 2.5-8 5.5-8z M7 10.5v4 M5 12.5h4 M16 11h.01 M18 13.5h.01",
        quickmenu: "M4 6h16 M4 12h16 M4 18h16 M9 4v4 M15 10v4 M7 16v4",
        settings: "M19.4 10.3L21.9 10.5L21.9 13.5L19.4 13.7L18.4 16.1L20 17.9L17.9 20L16.1 18.4L13.7 19.4L13.5 21.9L10.5 21.9L10.3 19.4L7.9 18.4L6.1 20L4 17.9L5.6 16.1L4.6 13.7L2.1 13.5L2.1 10.5L4.6 10.3L5.6 7.9L4 6.1L6.1 4L7.9 5.6L10.3 4.6L10.5 2.1L13.5 2.1L13.7 4.6L16.1 5.6L17.9 4L20 6.1L18.4 7.9Z M12 9a3 3 0 1 0 0.01 0",
        power: "M12 3v8 M7.1 6.3a7.5 7.5 0 1 0 9.8 0",
        folder: "M3 6h6.5l2 2H21v11H3z",
        menu: "M5 7h14 M5 12h14 M5 17h14",
        play: "M8 5l11 7l-11 7z",
        battery: "M3 8h16v8H3z M21 11v2"
    })

    implicitWidth: 24
    implicitHeight: 24

    Shape {
        width: 24
        height: 24
        scale: Math.min(root.width, root.height) / 24
        transformOrigin: Item.TopLeft
        x: (root.width - 24 * scale) / 2
        y: (root.height - 24 * scale) / 2
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.color
            strokeWidth: root.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.paths[root.name] ?? "" }
        }
    }
}
