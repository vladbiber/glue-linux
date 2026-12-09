import QtQuick
import QtQuick.Shapes
import GlueHandheld

// The background: a gradient whose colour follows the month (or the wallpaper)
// with the flowing ribbon on top. The ribbon renders at a third of the size,
// at most 30 fps, and only while `running`.
Item {
    id: root

    property bool running: false
    property real time: 0
    property string shader: ""      // compiled, fallback or the error, for the tests

    // own palette, one base colour per month
    readonly property var months: ["#a7b0bd", "#c39a2e", "#76a33a", "#c9719f", "#3a9456", "#8a57bb", "#2a9aa3", "#3779c6", "#6249b0", "#c97a28", "#8a5537", "#ad2f37"]
    readonly property color base: months[Sys.now.getMonth()]
    // dimmer at night, brightest mid-afternoon
    readonly property real lit: 0.62 + 0.38 * (0.5 - 0.5 * Math.cos((Sys.now.getHours() + Sys.now.getMinutes() / 60 - 3) / 24 * 2 * Math.PI))
    readonly property bool soft: GraphicsInfo.api === GraphicsInfo.Software
    readonly property string wallpaper: Settings.data.wallpaper

    function shade(f) {
        return Qt.rgba(base.r * f * lit, base.g * f * lit, base.b * f * lit, 1);
    }

    Rectangle {
        anchors.fill: parent
        visible: wall.status !== Image.Ready
        gradient: Gradient {
            GradientStop { position: 0; color: root.shade(1.05) }
            GradientStop { position: 0.5; color: root.shade(0.74) }
            GradientStop { position: 1; color: root.shade(0.36) }
        }
    }
    Image {
        id: wall
        anchors.fill: parent
        visible: status === Image.Ready
        source: !root.wallpaper ? "" : root.wallpaper.startsWith("/") ? "file://" + root.wallpaper : root.wallpaper
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(root.width, root.height)
        asynchronous: true
    }

    Timer {
        interval: root.soft ? 100 : 33
        repeat: true
        running: root.running
        onTriggered: root.time += interval / 1000
    }

    Loader {
        anchors.fill: parent
        active: GraphicsInfo.api !== GraphicsInfo.Unknown
        sourceComponent: root.soft || root.shader.startsWith("error") ? fallback : shader
    }

    Component {
        id: shader
        Item {
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(width / 3, height / 3)
            ShaderEffect {
                anchors.fill: parent
                property real time: root.time
                fragmentShader: "shaders/wave.frag.qsb"
                onStatusChanged: if (status !== ShaderEffect.Uncompiled) root.shader = status === ShaderEffect.Compiled ? "compiled" : "error: " + log
            }
        }
    }

    // software rendering has no shaders: two plain sheets at 10 fps
    Component {
        id: fallback
        Shape {
            id: sh
            readonly property real t: root.time
            Component.onCompleted: if (!root.shader) root.shader = "fallback"
            function at(k, x) {
                return height * (0.6 + 0.05 * x + 0.06 * Math.sin(x * 2.7 + t * 0.19 + k) + 0.028 * Math.sin(x * 5.1 - t * 0.29 + k * 1.9));
            }
            ShapePath {
                strokeColor: "#55ffffff"
                strokeWidth: 1.5
                fillColor: "#1cffffff"
                startX: 0; startY: sh.at(0, 0)
                PathCubic { x: sh.width; y: sh.at(0, 1); control1X: sh.width / 3; control1Y: sh.at(0, 1 / 3); control2X: sh.width * 2 / 3; control2Y: sh.at(0, 2 / 3) }
                PathLine { x: sh.width; y: sh.at(1, 1) }
                PathCubic { x: 0; y: sh.at(1, 0); control1X: sh.width * 2 / 3; control1Y: sh.at(1, 2 / 3); control2X: sh.width / 3; control2Y: sh.at(1, 1 / 3) }
            }
            ShapePath {
                strokeColor: "#40ffffff"
                strokeWidth: 1
                fillColor: "#14ffffff"
                startX: 0; startY: sh.at(2.3, 0)
                PathCubic { x: sh.width; y: sh.at(2.3, 1); control1X: sh.width / 3; control1Y: sh.at(2.3, 1 / 3); control2X: sh.width * 2 / 3; control2Y: sh.at(2.3, 2 / 3) }
                PathLine { x: sh.width; y: sh.at(3.4, 1) }
                PathCubic { x: 0; y: sh.at(3.4, 0); control1X: sh.width * 2 / 3; control1Y: sh.at(3.4, 2 / 3); control2X: sh.width / 3; control2Y: sh.at(3.4, 1 / 3) }
            }
        }
    }
}
