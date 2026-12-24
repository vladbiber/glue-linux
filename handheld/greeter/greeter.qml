// Login screen for the handheld edition, run by greetd through glue-handheld-greeter.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Greetd
import GlueHandheld

ShellRoot {
    id: root

    readonly property color bg: "#0c0e12"
    readonly property color danger: "#ff8f87"

    property string mode: "users"   // users sessions power password busy
    property var users: []          // {name, full, face}
    property var sessions: []       // {id, name, exec, x11}
    property int sel: 0
    property int pick: 0            // highlighted row in the sessions or power list
    property string prompt: ""      // what greetd asks, "" until it asks
    property bool echo: false
    property bool checking: false   // a reply is with greetd
    property bool asked: false      // greetd waits on prompt
    property var pending: null      // typed before a session existed, sent at its first prompt
    property string message: ""
    // the current window's password field and keyboard, set by the window itself
    property Item field: null
    property Item kb: null
    property bool failed: false     // the wrong-password message stays over greetd's reply to the cancel
    onMessageChanged: if (message) console.log("greeter: says " + message)

    readonly property var user: users[sel] ?? null
    readonly property var session: sessionFor(user)
    readonly property var powerItems: [{ id: "reboot", name: "Restart" }, { id: "poweroff", name: "Power off" }]

    function sessionFor(u) {
        const id = (u && saved.sessions[u.name]) || saved.lastSession;
        // the edition's own desktop until someone picks another
        return sessions.find(s => s.id === id) ?? sessions.find(s => s.id === "wayland/glue-home") ?? sessions[0] ?? null;
    }

    function load(out) {
        const rows = out.split("\n").filter(l => l).map(l => l.split("\t"));
        users = rows.filter(r => r[0] === "user").map(r => ({ name: r[1], full: r[2] || r[1], face: r[3] || "" }));
        const seen = {};
        sessions = rows.filter(r => r[0] !== "user" && r[3]).map(r => ({ id: r[0] + "/" + r[1], x11: r[0] === "x11", name: r[2] || r[1], exec: r[3] }))
            .filter(s => !seen[s.id] && (seen[s.id] = true))
            .sort((a, b) => a.name.localeCompare(b.name));
        sel = Math.max(0, users.findIndex(u => u.name === saved.lastUser));
        console.log("greeter: users " + users.map(u => u.name).join(" ") + "; desktops " + sessions.map(s => s.id).join(" "));
    }

    function login() {
        if (!user)
            return;
        if (!Greetd.available) {
            message = "The login service is not running";
            return;
        }
        if (!session) {
            message = "No desktop is installed";
            return;
        }
        message = prompt = root.field.text = "";
        echo = checking = asked = false;
        root.kb.row = 1;
        root.kb.col = 0;
        root.kb.shift = root.kb.symbols = false;
        mode = "password";
    }
    // session starts on submit, not on A: Quickshell would read a pending cancel's success as a login
    function submit() {
        if (checking)
            return;
        checking = true;
        failed = false;
        message = "";
        if (asked) {
            asked = false;
            Greetd.respond(root.field.text);
        } else {
            pending = root.field.text;
            Greetd.createSession(user.name);
        }
    }
    function back() {
        if (Greetd.state !== GreetdState.Inactive)
            Greetd.cancelSession();
        mode = "users";
        message = prompt = root.field.text = "";
        checking = asked = false;
        pending = null;
    }
    function openList(which) {
        mode = which;
        pick = which === "sessions" ? Math.max(0, sessions.findIndex(s => s.id === session?.id)) : 0;
    }
    function choose() {
        if (mode === "sessions") {
            const s = Object.assign({}, saved.sessions);
            s[user?.name ?? ""] = sessions[pick].id;
            saved.sessions = s;
            saved.lastSession = sessions[pick].id;
        } else {
            Quickshell.execDetached(["loginctl", powerItems[pick].id]);
        }
        mode = "users";
    }

    Component.onCompleted: {
        Theme.panel = "#14171c";
        Theme.card = "#23272f";
        Theme.accent = "#8ab4ff";
        Theme.accentText = "#0c0e12";
        Theme.text = "#f1f3f6";
        Theme.subtext = "#8b919c";
        Theme.font = "Noto Sans";
        Theme.duration = 200;
    }

    FileView {
        id: stateFile
        path: (Quickshell.env("GLUE_GREETER_STATE") || Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/glue-greeter.json"
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: saved
            property string lastUser: ""
            property string lastSession: ""
            property var sessions: ({})
        }
    }

    // users: uid >= 1000 with a login shell; avatars only when readable, so Image never warns
    Process {
        running: true
        command: ["sh", "-c", `
            IFS=:
            while read -r name _ uid _ gecos home shell; do
                [ "$uid" -ge 1000 ] 2>/dev/null && [ "$uid" -lt 60000 ] || continue
                case $shell in ''|*nologin|*false) continue ;; esac
                face=
                for f in "/var/lib/AccountsService/icons/$name" "$home/.face"; do
                    [ -r "$f" ] && face=$f && break
                done
                printf 'user\\t%s\\t%s\\t%s\\n' "$name" "\${gecos%%,*}" "$face"
            done < "$1"
            for d in $2; do
                for t in wayland-sessions xsessions; do
                    for f in "$d/$t"/*.desktop; do
                        [ -f "$f" ] || continue
                        v() { sed -n "/^\\[Desktop Entry\\]/,/^\\[/s/^$1 *= *//p" "$f" | head -n 1; }
                        { [ "$(v Hidden)" = true ] || [ "$(v NoDisplay)" = true ]; } && continue
                        x=$(v TryExec)
                        [ -z "$x" ] || command -v "$x" >/dev/null || continue
                        id=\${f##*/}
                        k=wayland; [ $t = xsessions ] && k=x11
                        printf '%s\\t%s\\t%s\\t%s\\n' $k "\${id%.desktop}" "$(v Name)" "$(v Exec)"
                    done
                done
            done`, "sh",
            Quickshell.env("GLUE_GREETER_PASSWD") || "/etc/passwd",
            Quickshell.env("GLUE_GREETER_DATA_DIRS") || Quickshell.env("XDG_DATA_DIRS") || "/usr/local/share:/usr/share"]
        stdout: StdioCollector { onStreamFinished: root.load(text) }
    }

    Connections {
        target: Greetd
        function onAuthMessage(text, error, responseRequired, echoResponse) {
            if (responseRequired && root.pending !== null) {
                Greetd.respond(root.pending);
                root.pending = null;
            } else if (responseRequired) {
                root.asked = true;
                root.prompt = text.replace(/:\s*$/, "");
                root.echo = echoResponse;
                root.checking = false;
                root.field.text = "";
                root.field.forceActiveFocus();
            } else if (text) {
                root.message = text;
            }
        }
        function onAuthFailure() {
            root.message = "Wrong password, try again";
            root.failed = true;
            root.checking = root.asked = false;
            root.pending = null;
            root.field.text = "";
        }
        function onReadyToLaunch() {
            root.mode = "busy";
            saved.lastUser = root.user.name;
            stateFile.writeAdapter();
            launchTimer.start();
        }
        // greetd has already dropped the session
        // after an auth error Quickshell cancels, and greetd answers that with an error of its own
        function onError(text) {
            if (root.failed)
                return;
            root.mode = "password";
            root.checking = root.asked = false;
            root.pending = null;
            root.message = text;
        }
    }
    // the fade to black finishes before the session takes the screen
    Timer {
        id: launchTimer
        interval: 260
        onTriggered: {
            const s = root.session;
            console.log("greeter: starting " + s.id + " for " + root.user.name);
            Greetd.launch(s.x11 ? ["startx", "/usr/bin/env", s.exec] : [s.exec], ["XDG_SESSION_TYPE=" + (s.x11 ? "x11" : "wayland")], true);
        }
    }

    Connections {
        target: Pad
        function onNav(dir) {
            if (root.mode === "users") {
                if (dir === "left" || dir === "right")
                    root.sel = Math.max(0, Math.min(root.users.length - 1, root.sel + (dir === "left" ? -1 : 1)));
            } else if (root.mode === "password") {
                root.kb.move(dir);
            } else if (root.mode === "sessions" || root.mode === "power") {
                const n = root.mode === "sessions" ? root.sessions.length : 2;
                if (dir === "up" || dir === "down")
                    root.pick = Math.max(0, Math.min(n - 1, root.pick + (dir === "up" ? -1 : 1)));
            }
        }
        function onPressed(b) {
            switch (root.mode) {
            case "users":
                if (b === "a")
                    root.login();
                else if (b === "y" && root.sessions.length)
                    root.openList("sessions");
                else if (b === "x")
                    root.openList("power");
                break;
            case "sessions":
            case "power":
                if (b === "a")
                    root.choose();
                else if (b === "b" || b === "x" || b === "y")
                    root.mode = "users";
                break;
            case "password":
                if (b === "b" && !root.field.text)
                    root.back();
                else if (b === "start")
                    root.submit();
                else if (!root.checking)
                    root.kb.press(b);
                break;
            }
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    component Hint: Rectangle {
        property string label
        property real u: 1
        width: 28 * u
        height: width
        radius: width / 2
        color: "transparent"
        border.color: Theme.subtext
        border.width: Math.max(1, 1.5 * u)
        Text {
            anchors.centerIn: parent
            text: parent.label
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 13 * parent.u
            font.weight: Font.DemiBold
        }
    }

    component Avatar: Item {
        id: av
        property var user
        property real size: 120
        readonly property var palette: ["#5c7cfa", "#4ea8a3", "#c0789b", "#b8925a", "#7f8fa6", "#8f7fd1"]
        width: size
        height: size
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            visible: !(av.user?.face)
            color: av.palette[[...(av.user?.name ?? "")].reduce((h, c) => h + c.charCodeAt(0), 0) % av.palette.length]
            Text {
                anchors.centerIn: parent
                text: (av.user?.full ?? "?").charAt(0).toUpperCase()
                color: "#ffffff"
                font.family: Theme.font
                font.pixelSize: av.size * 0.42
                font.weight: Font.Medium
            }
        }
        ClippingRectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.card
            visible: !!av.user?.face
            Image {
                anchors.fill: parent
                source: av.user?.face ? "file://" + av.user.face : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(av.size * 2, av.size * 2)
                asynchronous: true
            }
        }
    }

    // wlroots 0.20 drops the screen on a VT switch and makes a new one: rebuild the window on it
    Variants {
        model: Sys.screen ? [Sys.screen] : []
        Scope {
            id: on
            required property var modelData
            PadFinder { screen: on.modelData; login: true; ready: root.mode === "users" }
            PanelWindow {
                id: win
                screen: on.modelData
                Component.onCompleted: { root.field = field; root.kb = kb; }
                readonly property real u: Math.min(width / 1280, height / 800)

                anchors { left: true; right: true; top: true; bottom: true }
                color: root.bg
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "glue-greeter"
                WlrLayershell.keyboardFocus: Session.finder ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#11141a" }
                        GradientStop { position: 1; color: root.bg }
                    }
                }

                // a tap beside an open list closes it
                TapHandler {
                    enabled: root.mode === "sessions" || root.mode === "power"
                    onTapped: root.mode = "users"
                }

                Item {
                    id: home
                    anchors.fill: parent
                    focus: root.mode !== "password"
                    opacity: root.mode === "users" ? 1 : root.mode === "sessions" || root.mode === "power" ? 0.4 : 0
                    // visible at once, as hidden items cannot take keyboard focus
                    visible: opacity > 0 || focus
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Keys.onPressed: e => e.accepted = Pad.key(e)

                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.13
                        spacing: 2 * win.u
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatTime(clock.date, "HH:mm")
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: 116 * win.u
                            font.weight: Font.Light
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatDate(clock.date, "dddd, d MMMM")
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: 22 * win.u
                        }
                    }

                    // shortcut: one row, fits about seven users at 1280 px; scroll it when a device has more
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.5
                        spacing: 44 * win.u
                        Repeater {
                            model: root.users
                            Column {
                                id: tile
                                required property var modelData
                                required property int index
                                readonly property bool current: index === root.sel
                                spacing: 18 * win.u
                                opacity: current ? 1 : 0.42
                                scale: current ? 1 : 0.88
                                Behavior on opacity { NumberAnimation { duration: 200 } }
                                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 148 * win.u
                                    height: width
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: width / 2
                                        color: "transparent"
                                        border.color: Theme.accent
                                        border.width: 3 * win.u
                                        opacity: tile.current ? 1 : 0
                                        Behavior on opacity { NumberAnimation { duration: 200 } }
                                    }
                                    Avatar {
                                        anchors.centerIn: parent
                                        user: tile.modelData
                                        size: 128 * win.u
                                    }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tile.modelData.full
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: 21 * win.u
                                }
                                TapHandler {
                                    enabled: root.mode === "users"
                                    onTapped: {
                                        root.sel = tile.index;
                                        root.login();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.83
                        text: root.message
                        color: root.danger
                        font.family: Theme.font
                        font.pixelSize: 17 * win.u
                    }

                    Row {
                        x: 36 * win.u
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 30 * win.u
                        spacing: 10 * win.u
                        Hint { label: "X"; u: win.u }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Power"
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: 16 * win.u
                        }
                        TapHandler { onTapped: root.openList("power") }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 36 * win.u
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 30 * win.u
                        spacing: 10 * win.u
                        visible: !!root.session
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.session?.name ?? ""
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: 16 * win.u
                        }
                        Hint { label: "Y"; u: win.u }
                        TapHandler { onTapped: root.openList("sessions") }
                    }
                }

                Rectangle {
                    id: menu
                    readonly property bool open: root.mode === "sessions" || root.mode === "power"
                    readonly property var items: root.mode === "power" ? root.powerItems : root.sessions
                    property bool atRight: true
                    onOpenChanged: if (open) atRight = root.mode === "sessions"

                    x: atRight ? parent.width - width - 28 * win.u : 28 * win.u
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 74 * win.u
                    width: 300 * win.u
                    height: Math.min(list.contentHeight, parent.height * 0.55) + 16 * win.u
                    radius: 18 * win.u
                    color: Theme.panel
                    opacity: open ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    ListView {
                        id: list
                        anchors.fill: parent
                        anchors.margins: 8 * win.u
                        clip: true
                        model: menu.items
                        currentIndex: root.pick
                        highlightMoveDuration: 120
                        highlight: Rectangle { radius: 12 * win.u; color: Theme.accent }
                        delegate: Item {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool current: ListView.isCurrentItem
                            width: list.width
                            height: 46 * win.u
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                x: 16 * win.u
                                width: parent.width - 48 * win.u
                                elide: Text.ElideRight
                                text: row.modelData.name
                                color: row.current ? Theme.accentText : Theme.text
                                font.family: Theme.font
                                font.pixelSize: 16 * win.u
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                anchors.rightMargin: 18 * win.u
                                width: 8 * win.u
                                height: width
                                radius: width / 2
                                color: row.current ? Theme.accentText : Theme.accent
                                visible: row.modelData.id === root.session?.id
                            }
                            TapHandler {
                                onTapped: {
                                    root.pick = row.index;
                                    root.choose();
                                }
                            }
                        }
                    }
                }

                Item {
                    id: auth
                    anchors.fill: parent
                    opacity: root.mode === "password" || root.mode === "busy" ? 1 : 0
                    visible: opacity > 0 || root.mode === "password"
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                    Column {
                        id: card
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Math.max(24 * win.u, (backHint.y - height) / 2)
                        spacing: 12 * win.u
                        Avatar {
                            anchors.horizontalCenter: parent.horizontalCenter
                            user: root.user
                            size: 96 * win.u
                        }
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 2 * win.u
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.user?.full ?? ""
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: 24 * win.u
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.session?.name ?? ""
                                color: Theme.subtext
                                font.family: Theme.font
                                font.pixelSize: 16 * win.u
                            }
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 380 * win.u
                            height: 54 * win.u
                            radius: height / 2
                            color: Theme.card
                            // not activeFocus: a pad-only device has no keyboard, so the window never gets it
                            border.color: root.checking ? "transparent" : Theme.accent
                            border.width: 2 * win.u
                            opacity: root.mode === "busy" ? 0 : root.checking ? 0.6 : 1
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                            TextInput {
                                id: field
                                anchors.fill: parent
                                anchors.leftMargin: 24 * win.u
                                anchors.rightMargin: 24 * win.u
                                verticalAlignment: TextInput.AlignVCenter
                                horizontalAlignment: TextInput.AlignHCenter
                                focus: root.mode === "password"
                                readOnly: root.checking
                                echoMode: root.echo ? TextInput.Normal : TextInput.Password
                                passwordCharacter: "●"
                                color: Theme.text
                                selectionColor: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 20 * win.u
                                font.letterSpacing: root.echo ? 0 : 4 * win.u
                                Keys.onReturnPressed: root.submit()
                                Keys.onEnterPressed: root.submit()
                                Keys.onEscapePressed: root.back()
                                Text {
                                    anchors.centerIn: parent
                                    visible: !field.text
                                    text: root.prompt || "Password"
                                    color: Theme.subtext
                                    font.family: Theme.font
                                    font.pixelSize: 18 * win.u
                                }
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.message || " "
                            color: root.danger
                            font.family: Theme.font
                            font.pixelSize: 16 * win.u
                        }
                    }

                    // B goes back from an empty field, as on the pad
                    Row {
                        id: backHint
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: kb.top
                        anchors.bottomMargin: 16 * win.u
                        spacing: 10 * win.u
                        opacity: root.mode === "busy" ? 0 : 1
                        Hint { label: "B"; u: win.u }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: field.text ? "Delete" : "Back"
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: 16 * win.u
                        }
                        TapHandler { onTapped: field.text ? kb.type("back") : root.back() }
                    }

                    Keyboard {
                        id: kb
                        target: field
                        u: win.u
                        width: Math.min(parent.width - 48 * win.u, 1100 * win.u)
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 24 * win.u
                        opacity: root.mode === "busy" ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                        onSubmit: root.submit()
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "black"
                    opacity: root.mode === "busy" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 240 } }
                }
            }
        }
    }
}
