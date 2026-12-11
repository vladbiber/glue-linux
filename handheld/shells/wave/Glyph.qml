import QtQuick
import QtQuick.Shapes

// White line-art glyphs on a 24x24 grid, drawn here so no icon pack ships with the shell.
// f: filled (odd-even, so inner shapes cut holes), s: stroked.
Shape {
    id: g

    property string name
    property color color: "white"
    readonly property var p: paths[name] ?? paths.grid
    readonly property var paths: ({
        user: { f: "M12 2.5a4.6 4.6 0 1 1 0 9.2a4.6 4.6 0 1 1 0-9.2zM2.8 21.5c0-4.6 4.1-7.8 9.2-7.8s9.2 3.2 9.2 7.8z" },
        sliders: { f: "M3 5.5h18v2H3zM3 11h18v2H3zM3 16.5h18v2H3z", k: "M8 4a2.5 2.5 0 1 1 0 5a2.5 2.5 0 1 1 0-5zM16 9.5a2.5 2.5 0 1 1 0 5a2.5 2.5 0 1 1 0-5zM10 15a2.5 2.5 0 1 1 0 5a2.5 2.5 0 1 1 0-5z" },
        star: { f: "M12 2.6L14.47 9.2L21.51 9.51L15.99 13.9L17.88 20.69L12 16.8L6.12 20.69L8.01 13.9L2.49 9.51L9.53 9.2z" },
        pad: { f: "M7 6h10c3 0 5 2.2 5.4 5l.9 6.2c.3 2.4-2.6 3.8-4.3 2L16 17H8l-3 2.2c-1.7 1.8-4.6.4-4.3-2L1.6 11C2 8.2 4 6 7 6zM6 9h1.6v1.9h1.9v1.6H7.6v1.9H6v-1.9H4.1v-1.6H6zM16.5 8.6a1.15 1.15 0 1 1 0 2.3a1.15 1.15 0 1 1 0-2.3zM18.9 11a1.15 1.15 0 1 1 0 2.3a1.15 1.15 0 1 1 0-2.3z" },
        grid: { f: "M3 3h8v8H3zM13 3h8v8h-8zM3 13h8v8H3zM13 13h8v8h-8z" },
        windows: { f: "M7 3h14v12h-2V5H7zM3 7h14v14H3z" },
        wifi: { f: "M12 17.8a1.7 1.7 0 1 1 0 3.4a1.7 1.7 0 1 1 0-3.4z", s: "M2.6 9.4a13.5 13.5 0 0 1 18.8 0M5.9 12.7a8.9 8.9 0 0 1 12.2 0M9.1 15.9a4.3 4.3 0 0 1 5.8 0" },
        power: { s: "M7.2 6.2a8 8 0 1 0 9.6 0M12 2.8v8.4" },
        bluetooth: { s: "M6.5 7.5l11 9-5.5 4.5V3l5.5 4.5-11 9" },
        restart: { f: "M21 3v6.6h-6.6z", s: "M20 12a8 8 0 1 1-2.4-5.7" },
        moon: { f: "M14.5 2.5A9.5 9.5 0 1 0 21.5 16A7.6 7.6 0 0 1 14.5 2.5z" },
        logout: { s: "M10 4H4.5v16H10M9 12h11M16 8l4 4-4 4" },
        image: { f: "M2 4h20v16H2zM3.8 5.8v12.4h16.4V5.8zM5.2 16.8l4.6-5.6 3.3 3.8 2.4-2.8 3.3 4.6zM16 7.5a1.6 1.6 0 1 1 0 3.2a1.6 1.6 0 1 1 0-3.2z" },
        display: { f: "M2 3.5h20v13H2zM3.8 5.3v9.4h16.4V5.3zM8.5 18.5h7v2h-7z" },
        speaker: { f: "M3 9h4l5-4v14l-5-4H3z", s: "M15.4 8.6a4.8 4.8 0 0 1 0 6.8M18.3 5.7a8.9 8.9 0 0 1 0 12.6" },
        bolt: { f: "M13.5 2L4 14h7l-1.5 8L19 10h-7z" },
        info: { f: "M12 2a10 10 0 1 1 0 20a10 10 0 1 1 0-20zM11 10h2v7.5h-2zM12 5.8a1.35 1.35 0 1 1 0 2.7a1.35 1.35 0 1 1 0-2.7z" },
        folder: { f: "M2 5h7.2l2 2.2H22V19H2z" },
        cross: { s: "M5.3 5.3l13.4 13.4M18.7 5.3L5.3 18.7" },
        ring: { s: "M12 4.5a7.5 7.5 0 1 1 0 15a7.5 7.5 0 1 1 0-15z" },
        square: { s: "M5.5 5.5h13v13h-13z" },
        triangle: { s: "M12 4.3l8 13.9H4z" },
        shelf: { f: "M3 4h4.4v16H3zM9.2 4h4.4v16H9.2zM14.9 5.3l4.2-1.1 4 15.4-4.2 1.1z" }
    })

    preferredRendererType: Shape.CurveRenderer
    transform: Scale { xScale: g.width / 24; yScale: g.height / 24 }

    ShapePath {
        fillColor: g.color
        strokeColor: "transparent"
        fillRule: ShapePath.OddEvenFill
        PathSvg { path: g.p.f ?? "" }
    }
    ShapePath {
        // slider knobs overlap their bars, so they fill on their own
        fillColor: g.color
        strokeColor: "transparent"
        PathSvg { path: g.p.k ?? "" }
    }
    ShapePath {
        fillColor: "transparent"
        strokeColor: g.p.s ? g.color : "transparent"
        strokeWidth: 2.2
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg { path: g.p.s ?? "" }
    }
}
