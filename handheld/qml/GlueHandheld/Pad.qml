pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The controller, read by glue-pad. Shells listen to these signals; the
// keyboard is mapped onto the same signals through key().
Singleton {
    id: root

    signal nav(string dir)          // up down left right, repeats while held
    signal pressed(string button)   // a b x y l1 r1 l2 r2 select start l3 r3 qam p1..p4
    signal released(string button)
    signal home(string kind)        // tap double hold prev next release
    signal action(string name)      // from binds: quickmenu keyboard ...

    // what was in front when the event came in; listeners gate on this, not
    // Session.front, so a press that changes the front doesn't also reach the new one
    property string front: ""

    property var vendors: []        // one per pad connected, "054c" is Sony
    readonly property int pads: vendors.length
    // ✕ ○ □ △ instead of A B X Y: picked in settings, or whenever a PlayStation pad is in
    readonly property bool ps: Settings.data.buttons === "playstation" || (Settings.data.buttons !== "xbox" && vendors.indexOf("054c") >= 0)
    readonly property var _ps: ({ a: "✕", b: "○", x: "□", y: "△", start: "Options", select: "Share", home: "PS" })
    function label(b) {
        return ps ? (_ps[b.toLowerCase()] ?? b) : b;
    }
    property bool mouse: false
    // while our UI is in front, games do not see the presses
    property bool grab: false
    onGrabChanged: send("grab " + (grab ? 1 : 0))

    function send(line) {
        if (proc.running)
            proc.write(line + "\n");
    }

    // a pad or a remote is driving: gluewc hides the pointer until the mouse moves
    function hideCursor() {
        if (!mouse)
            Hyprland.dispatch("hidecursor");
    }
    Component.onCompleted: hideCursor()

    function handle(line) {
        front = Session.front;
        const sp = line.indexOf(" ");
        const cmd = sp < 0 ? line : line.slice(0, sp);
        const arg = sp < 0 ? "" : line.slice(sp + 1);
        if (["nav", "press", "home", "action", "bluetooth"].indexOf(cmd) >= 0) {
            // the press that wakes the screen does nothing else
            const slept = Idle.asleep;
            Idle.touch();
            if (slept)
                return;
        }
        if (cmd === "nav" || cmd === "press" || cmd === "home")
            hideCursor();
        switch (cmd) {
        case "nav": root.nav(arg); break;
        case "press": root.pressed(arg); break;
        case "release": root.released(arg); break;
        case "home": root.home(arg); break;
        case "action": root.action(arg); break;
        case "mouse": root.mouse = arg === "1"; break;
        case "pad": {
            const v = arg.split(" ")[1] || "", list = root.vendors.slice(), i = list.indexOf(v);
            if (arg.startsWith("add"))
                list.push(v);
            else if (list.length)
                list.splice(i >= 0 ? i : 0, 1);
            root.vendors = list;
            break;
        }
        }
    }

    // Keys.onPressed: event => event.accepted = Pad.key(event)
    // keyboards and TV remotes: Super and the remote's Home key go through glue-pad
    function key(event) {
        if ((event.isAutoRepeat && !(event.key >= Qt.Key_Left && event.key <= Qt.Key_Down)) || event.modifiers & Qt.MetaModifier)
            return true;
        if (Idle.asleep) {
            Idle.wake();
            return true;
        }
        front = Session.front;
        hideCursor();
        switch (event.key) {
        case Qt.Key_Up: nav("up"); return true;
        case Qt.Key_Down: nav("down"); return true;
        case Qt.Key_Left: nav("left"); return true;
        case Qt.Key_Right: nav("right"); return true;
        case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space: case Qt.Key_Select: pressed("a"); return true;
        case Qt.Key_Escape: case Qt.Key_Backspace: case Qt.Key_Back: pressed("b"); return true;
        case Qt.Key_Tab: pressed("y"); return true;
        case Qt.Key_PageUp: pressed("l1"); return true;
        case Qt.Key_PageDown: pressed("r1"); return true;
        case Qt.Key_Menu: case Qt.Key_MenuKB: pressed("start"); return true;
        case Qt.Key_Home: home("tap"); return true;
        case Qt.Key_F1: action("quickmenu"); return true;
        case Qt.Key_F2: action("bluetooth"); return true;
        }
        return false;
    }

    Process {
        id: proc
        running: true
        stdinEnabled: true
        // GLUE_PAD_ARGS="-t /path/fifo" feeds a fake pad in tests
        command: [Quickshell.env("GLUE_PAD") || "glue-pad"].concat((Quickshell.env("GLUE_PAD_ARGS") || "").split(" ").filter(s => s))
        stdout: SplitParser { onRead: line => root.handle(line) }
        onRunningChanged: if (running && root.grab) root.send("grab 1")
        onExited: restart.start()
    }
    Timer { id: restart; interval: 2000; onTriggered: proc.running = true }
}
