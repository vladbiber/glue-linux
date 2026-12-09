import QtQuick

// Simple line icons drawn once on a 24x24 grid, so no icon pack is needed.
Canvas {
    id: root
    property string name
    property color color: "white"
    implicitWidth: 24
    implicitHeight: 24
    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    // a paint while the window is hidden leaves a black texture
    onVisibleChanged: if (visible) requestPaint()
    Connections {
        target: root.Window.window
        function onVisibleChanged() { if (root.Window.window.visible) root.requestPaint(); }
    }

    onPaint: {
        const c = getContext("2d");
        c.reset();
        c.scale(width / 24, height / 24);
        c.fillStyle = c.strokeStyle = root.color;
        c.lineWidth = 2.2;
        c.lineCap = c.lineJoin = "round";
        const circle = (x, y, r) => { c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); };
        const poly = pts => { c.beginPath(); c.moveTo(pts[0], pts[1]); for (let i = 2; i < pts.length; i += 2) c.lineTo(pts[i], pts[i + 1]); c.closePath(); };
        const line = (x1, y1, x2, y2) => { c.beginPath(); c.moveTo(x1, y1); c.lineTo(x2, y2); c.stroke(); };
        const arc = (x, y, r, a, b) => { c.beginPath(); c.arc(x, y, r, a * Math.PI / 180, b * Math.PI / 180); c.stroke(); };
        switch (name) {
        case "search":
            c.lineWidth = 2.6; circle(10, 10, 6.5); c.stroke(); line(15, 15, 21, 21); break;
        case "gear":
            c.save(); c.translate(12, 12);
            for (let i = 0; i < 8; i++) { c.rotate(Math.PI / 4); c.fillRect(-2.2, -11, 4.4, 5); }
            c.restore(); circle(12, 12, 7.6); c.fill();
            c.globalCompositeOperation = "destination-out"; circle(12, 12, 3.2); c.fill(); break;
        case "power":
            arc(12, 13, 8, -55, 235); line(12, 3, 12, 11); break;
        case "home":
            poly([3, 11.5, 12, 3.5, 21, 11.5, 19, 11.5, 19, 21, 14.5, 21, 14.5, 15, 9.5, 15, 9.5, 21, 5, 21, 5, 11.5]); c.fill(); break;
        case "volume":
        case "mute":
            poly([3, 9, 7, 9, 12.5, 4.5, 12.5, 19.5, 7, 15, 3, 15]); c.fill();
            if (name === "mute") { line(16, 9, 21, 15); line(21, 9, 16, 15); }
            else { arc(12.5, 12, 4, -50, 50); arc(12.5, 12, 8, -50, 50); }
            break;
        case "sun":
            circle(12, 12, 4.2); c.fill();
            for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4; line(12 + Math.cos(a) * 7, 12 + Math.sin(a) * 7, 12 + Math.cos(a) * 9.8, 12 + Math.sin(a) * 9.8); }
            break;
        case "wifi":
            c.lineWidth = 2.4; arc(12, 19.5, 5, -135, -45); arc(12, 19.5, 10, -135, -45); arc(12, 19.5, 15, -135, -45);
            circle(12, 19.5, 1.9); c.fill(); break;
        case "keyboard":
            c.lineWidth = 1.8; c.beginPath(); c.roundedRect(2, 6, 20, 13, 2.5, 2.5); c.stroke();
            for (let r = 0; r < 2; r++) for (let k = 0; k < 5; k++) c.fillRect(4.6 + k * 3.3, 8.6 + r * 3.2, 1.9, 1.9);
            c.fillRect(7.5, 15, 9, 1.9); break;
        case "mouse":
            c.lineWidth = 1.9; c.beginPath(); c.roundedRect(6.5, 2.5, 11, 19, 5.5, 5.5); c.stroke(); line(12, 3, 12, 9); break;
        case "grid":
            for (let r = 0; r < 3; r++) for (let k = 0; k < 3; k++) { c.beginPath(); c.roundedRect(3 + k * 6.5, 3 + r * 6.5, 5, 5, 1.2, 1.2); c.fill(); }
            break;
        case "dots":
            for (const x of [5, 12, 19]) { circle(x, 12, 2.1); c.fill(); }
            break;
        case "folder":
            poly([2, 5, 9, 5, 11, 7.5, 22, 7.5, 22, 20, 2, 20]); c.fill(); break;
        case "apps":
            for (let r = 0; r < 2; r++) for (let k = 0; k < 2; k++) { c.beginPath(); c.roundedRect(3 + k * 10, 3 + r * 10, 8, 8, 2, 2); c.fill(); }
            break;
        }
    }
}
