pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// Open apps. With gluewc in handheld mode every app has its own workspace,
// so activating a window also shows its workspace.
Singleton {
    id: root

    readonly property var list: ToplevelManager.toplevels.values
    readonly property int count: list.length
    // ToplevelManager.activeToplevel drops to null when focus moves by IPC; the flags are right
    readonly property var active: list.find(t => t.activated) ?? null
    property var recent: []     // most recently used first
    property int _last: 0

    signal opened(var toplevel)
    signal closed(bool front)   // front: it was the app last in front

    // a restarted shell finds apps already open, so onListChanged never fires for them
    Component.onCompleted: Hyprland.refreshToplevels()
    onActiveChanged: if (active) recent = [active].concat(recent.filter(t => t !== active))
    onListChanged: {
        // Hyprland.toplevels stays empty until asked; activate() looks windows up there
        Hyprland.refreshToplevels();
        const front = recent.length > 0 && list.indexOf(recent[0]) < 0;
        recent = recent.filter(t => list.indexOf(t) >= 0);
        if (list.length > _last && list.length > 0)
            opened(list[list.length - 1]);
        else if (list.length < _last)
            closed(front);
        _last = list.length;
    }

    // foreign-toplevel activate needs a Wayland input event first, and the pad
    // never sends one; gluewc's Hyprland IPC focuses (and shows) the window directly
    function activate(t) {
        if (!t)
            return;
        const h = Hyprland.toplevels.values.find(x => x.wayland === t);
        if (h)
            Hyprland.dispatch("focuswindow address:0x" + _addr(h));
        else
            t.activate();
    }
    // like a console's Close: an app still there 3 s later is killed, also when it
    // reopened the same window, unless it opened another one (a "save changes?" dialog)
    property var _closing: []
    function _addr(h) {
        return String(h.address).replace(/^0x/, "");
    }
    function close(t) {
        if (!t)
            return;
        const h = Hyprland.toplevels.values.find(x => x.wayland === t);
        if (h)
            _closing.push({ addr: _addr(h), app: t.appId, n: list.filter(x => x.appId === t.appId).length });
        t.close();
        closeTimer.restart();
    }
    Timer {
        id: closeTimer
        interval: 3000
        onTriggered: {
            for (const c of root._closing) {
                const h = Hyprland.toplevels.values.find(x => root._addr(x) === c.addr);
                if (h && h.wayland?.appId === c.app && root.list.filter(x => x.appId === c.app).length <= c.n)
                    Hyprland.dispatch("killwindow address:0x" + c.addr);
            }
            root._closing = [];
        }
    }
    // the app before the current one: two quick taps flip between two apps
    function previous() {
        activate(recent.length > 1 ? recent[1] : recent[0]);
    }
    function cycle(step) {
        if (!count)
            return;
        const cur = list.indexOf(recent[0]);
        activate(list[((cur < 0 ? 0 : cur) + step + count) % count]);
    }
    // first window of a running app, matched by app id
    function forApp(appId) {
        const id = (appId || "").toLowerCase();
        return list.find(t => (t.appId || "").toLowerCase() === id) ?? null;
    }
}
