import QtQuick

// Pad focus over the children of body that have focusable: true (PanelItem and the like).
// columns > 1 walks a grid. move() returns false at an edge so the panel can go back.
QtObject {
    id: nav

    property Item body
    property Flickable flick
    property int columns: 1
    property bool shown: true       // draw the focus
    property Item current: null

    onShownChanged: if (current) current.focused = shown
    onBodyChanged: Qt.callLater(() => focus(0))

    function items() {
        const r = [];
        const ch = body ? body.children : [];
        for (let i = 0; i < ch.length; i++)
            if (ch[i].focusable && ch[i].visible)
                r.push(ch[i]);
        return r;
    }
    function index() {
        return items().indexOf(current);
    }
    function focus(i) {
        const l = items();
        if (current)
            current.focused = false;
        current = l.length ? l[Math.max(0, Math.min(l.length - 1, i))] : null;
        if (current) {
            current.focused = shown;
            Qt.callLater(reveal);
        }
    }
    function move(dir) {
        const l = items();
        const n = l.length;
        let i = l.indexOf(current);
        if (!n)
            return false;
        if (i < 0) {
            focus(0);
            return true;
        }
        if (dir === "left" || dir === "right") {
            const col = i % columns;
            if (columns === 1 || (dir === "left" ? col === 0 : col === columns - 1 || i === n - 1))
                return false;
            focus(i + (dir === "left" ? -1 : 1));
            return true;
        }
        let j = i + (dir === "up" ? -columns : columns);
        // down into a shorter last row lands on its last item
        if (j >= n && Math.floor(i / columns) < Math.floor((n - 1) / columns))
            j = n - 1;
        if (j < 0 || j >= n)
            return false;
        focus(j);
        return true;
    }
    function activate() {
        if (current)
            current.activated();
    }
    function reveal() {
        if (!flick || !current)
            return;
        const p = current.mapToItem(flick.contentItem, 0, 0);
        const m = 16;
        let y = flick.contentY;
        if (p.y - m < y)
            y = p.y - m;
        else if (p.y + current.height + m > y + flick.height)
            y = p.y + current.height + m - flick.height;
        flick.contentY = Math.max(0, Math.min(y, flick.contentHeight - flick.height));
    }
}
