import QtQuick
import QtQuick.Shapes

// Deep blue backdrop with slow light waves; moves only while running.
Item {
    id: root

    property bool running: false
    property real t: 0

    // 15 fps is plenty for motion this slow
    Timer {
        interval: 66
        repeat: true
        running: root.running
        onTriggered: root.t += 0.066
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#0d46b4" }
            GradientStop { position: 0.45; color: "#0536a0" }
            GradientStop { position: 1; color: "#03287f" }
        }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#1a5fd0ff" }
            GradientStop { position: 0.6; color: "#00000000" }
            GradientStop { position: 1; color: "#22001a60" }
        }
    }

    // drawn at a quarter of the resolution: cheap, and soft like light
    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        layer.samples: 4
        layer.textureSize: Qt.size(Math.max(1, width / 4), Math.max(1, height / 4))

        Repeater {
            // y0 y1 thickness speed phase alpha
            model: [[0.78, 0.30, 0.10, 0.050, 0.0, 0.16], [0.95, 0.52, 0.06, 0.037, 2.1, 0.12], [0.62, 0.12, 0.04, 0.061, 4.0, 0.10]]
            Shape {
                required property var modelData
                readonly property var w: modelData
                width: 1000
                height: 1000
                transform: Scale { xScale: root.width * 1.4 / 1000; yScale: root.height / 1000 }
                x: -root.width * 0.2 + Math.sin(root.t * w[3] + w[4]) * root.width * 0.06
                y: Math.cos(root.t * w[3] * 0.7 + w[4]) * root.height * 0.025
                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        x1: 0; y1: 0; x2: 1000; y2: 0
                        GradientStop { position: 0; color: "#0090c8ff" }
                        GradientStop { position: 0.45; color: Qt.rgba(0.6, 0.82, 1, w[5]) }
                        GradientStop { position: 1; color: "#0090c8ff" }
                    }
                    startX: 0; startY: w[0] * 1000
                    PathCubic { x: 1000; y: w[1] * 1000; control1X: 350; control1Y: w[0] * 1000 + 60; control2X: 600; control2Y: w[1] * 1000 + 240 }
                    PathLine { x: 1000; y: (w[1] + w[2]) * 1000 }
                    PathCubic { x: 0; y: (w[0] + w[2] * 1.8) * 1000; control1X: 600; control1Y: (w[1] + w[2]) * 1000 + 300; control2X: 350; control2Y: (w[0] + w[2]) * 1000 + 120 }
                }
            }
        }
    }

    Repeater {
        model: 14
        Rectangle {
            required property int index
            readonly property real fx: (index * 0.618) % 1
            readonly property real speed: 0.004 + (index % 5) * 0.0015
            width: Math.max(2, root.height * (0.003 + (index % 4) * 0.0018))
            height: width
            radius: width / 2
            color: "#cfe6ff"
            opacity: 0.18 + (index % 3) * 0.12
            x: fx * root.width + Math.sin(root.t * 0.15 + index) * root.width * 0.01
            y: (((index * 0.37) % 1 - root.t * speed) % 1 + 1) % 1 * root.height
        }
    }
}
