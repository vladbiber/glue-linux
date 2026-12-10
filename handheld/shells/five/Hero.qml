import QtQuick
import GlueHandheld

// Full-screen background, crossfaded: a chosen wallpaper, else the focused item's
// Steam hero, else its cover blurred and dimmed, else the navy gradient underneath.
Item {
    id: root
    property var app
    property int cur: 0
    readonly property string wallpaper: Settings.data.wallpaper
    readonly property var spec: {
        const art = app?.art ?? {};
        if (wallpaper)
            return { src: wallpaper.indexOf("://") < 0 ? "file://" + wallpaper : wallpaper, blur: false };
        if (art.hero)
            return { src: "file://" + art.hero, blur: false };
        if (art.portrait)
            return { src: "file://" + art.portrait, blur: true };
        return { src: "", blur: false };
    }
    onSpecChanged: {
        const a = cur ? b1 : b0, b = cur ? b0 : b1;
        if (a.src === spec.src && a.blur === spec.blur)
            return;
        fade.stop();
        b.z = 1;
        a.z = 0;
        b.opacity = 0;
        b.src = "";
        b.blur = spec.blur;
        b.src = spec.src;
        cur = 1 - cur;
        if (!spec.src)
            fade.restart();
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#0d1631" }
            GradientStop { position: 0.55; color: "#070b1c" }
            GradientStop { position: 1; color: "#020308" }
        }
    }
    Layer { id: b0; onReady: if (!root.cur) fade.restart() }
    Layer { id: b1; onReady: if (root.cur) fade.restart() }
    NumberAnimation {
        id: fade
        target: root.cur ? b1 : b0
        property: "opacity"
        to: 1
        duration: Theme.duration
        easing.type: Easing.OutCubic
        onFinished: {
            const old = root.cur ? b0 : b1;
            old.opacity = 0;
            old.src = "";
        }
    }

    component Layer: Item {
        id: layer
        property string src
        property bool blur
        signal ready()
        anchors.fill: parent
        opacity: 0
        Image {
            anchors.fill: parent
            source: layer.src
            fillMode: Image.PreserveAspectCrop
            // a tiny decode scaled up is the blur: no shader, no extra pass
            sourceSize.width: layer.blur ? 28 : layer.width
            sourceSize.height: layer.blur ? 0 : layer.height
            smooth: true
            asynchronous: true
            onStatusChanged: if (status === Image.Ready || status === Image.Error) layer.ready()
        }
        Rectangle {
            anchors.fill: parent
            visible: layer.blur
            color: "#8c050816"
        }
    }
}
