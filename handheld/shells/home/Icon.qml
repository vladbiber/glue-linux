import QtQuick
import QtQuick.Shapes

// Line icons as SVG paths on a 24x24 grid. Strokes from `lit` on are dimmed (signal and volume levels).
Item {
    id: root

    property string name
    property color color: "white"
    property int lit: 99
    property real stroke: 2

    implicitWidth: 24
    implicitHeight: 24

    readonly property var paths: ({
        settings: ["M19.07 9.81 L21.46 10.38 L21.46 13.62 L19.07 14.19 L18.55 15.45 L19.84 17.54 L17.54 19.84 L15.45 18.55 L14.19 19.07 L13.62 21.46 L10.38 21.46 L9.81 19.07 L8.55 18.55 L6.46 19.84 L4.16 17.54 L5.45 15.45 L4.93 14.19 L2.54 13.62 L2.54 10.38 L4.93 9.81 L5.45 8.55 L4.16 6.46 L6.46 4.16 L8.55 5.45 L9.81 4.93 L10.38 2.54 L13.62 2.54 L14.19 4.93 L15.45 5.45 L17.54 4.16 L19.84 6.46 L18.55 8.55Z M15 12 A3 3 0 1 1 9 12 A3 3 0 1 1 15 12Z"],
        power: ["M17.14 6.87 A8 8 0 1 1 6.86 6.87 M12 3 V11.5"],
        sliders: ["M4 7 H10.5 M15.5 7 H20 M15.5 7 A2.5 2.5 0 1 1 10.5 7 A2.5 2.5 0 1 1 15.5 7Z M4 17 H6.5 M11.5 17 H20 M11.5 17 A2.5 2.5 0 1 1 6.5 17 A2.5 2.5 0 1 1 11.5 17Z"],
        wifi: ["M12 19.5 H12.01", "M9.17 16.17 A4 4 0 0 1 14.83 16.17", "M6.34 13.34 A8 8 0 0 1 17.66 13.34", "M3.51 10.51 A12 12 0 0 1 20.49 10.51"],
        volume: ["M3.5 9.5 H7 L11.5 5.5 V18.5 L7 14.5 H3.5Z", "M15 9.4 A3.6 3.6 0 0 1 15 14.6", "M17.6 6.9 A7 7 0 0 1 17.6 17.1"],
        muted: ["M3.5 9.5 H7 L11.5 5.5 V18.5 L7 14.5 H3.5Z M15.5 9.5 L20.5 14.5 M20.5 9.5 L15.5 14.5"],
        pin: ["M9 3.5 H15 M10.5 3.5 V9 L7.5 13 H16.5 L13.5 9 V3.5 M12 13 V20.5"]
    })[name] ?? []

    Repeater {
        model: root.paths
        Shape {
            id: s
            required property string modelData
            required property int index
            width: 24
            height: 24
            scale: root.width / 24
            transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer
            opacity: index < root.lit ? 1 : 0.3
            ShapePath {
                strokeColor: root.color
                strokeWidth: root.stroke
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: s.modelData }
            }
        }
    }
}
