import QtQuick
import Quickshell
import Quickshell.Wayland
import GlueHandheld

// The bottom strip over anything: open apps as cards, then a row of controls.
PanelWindow {
    id: cc
    readonly property real s: Math.min(width / 1600, height / 900)
    property int row: 0         // 0 cards, 1 icons
    property int card: 0
    property int icon: 0
    property string pop: ""     // volume brightness wifi power
    // most recently used first, like the console's cards
    readonly property var apps: Windows.recent.concat(Windows.list.filter(t => Windows.recent.indexOf(t) < 0))
    readonly property var icons: [
        { id: "home", glyph: "home", label: "Home" },
        { id: "volume", glyph: Sys.muted ? "mute" : "volume", label: "Sound" }
    ].concat(Sys.brightness >= 0 ? [{ id: "brightness", glyph: "sun", label: "Brightness" }] : [], [
        { id: "wifi", glyph: "wifi", label: Sys.wifi || "Network" },
        { id: "keyboard", glyph: "keyboard", label: "Keyboard" },
        { id: "mouse", glyph: "mouse", label: Session.mouseOn ? "Mouse mode on" : "Mouse mode" },
        { id: "settings", glyph: "gear", label: "Settings" },
        { id: "power", glyph: "power", label: "Power" }
    ])

    visible: Session.quickMenu
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-five-control"
    // the keyboard drives it too, but only while it is in front
    WlrLayershell.keyboardFocus: Session.front === "quickmenu" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    onVisibleChanged: if (visible) {
        row = apps.length ? 0 : 1;
        card = Math.max(0, apps.indexOf(Windows.active));
        icon = 0;
        pop = "";
    }
    // later: apps is first read inside other bindings, which must not change under them
    onAppsChanged: Qt.callLater(fixSel)
    function fixSel() {
        card = Math.min(card, Math.max(0, apps.length - 1));
        if (!apps.length)
            row = 1;
    }

    function close() {
        Session.quickMenu = false;
    }
    function activate(id) {
        switch (id) {
        case "home": Session.showHome(); break;
        case "keyboard": close(); Session.keyboard = true; break;
        case "mouse": {
            const on = !Session.mouseOn;
            Session.toggleMouse();
            if (on)
                close();
            break;
        }
        case "settings": Session.openSettings(""); break;
        default: pop = id;
        }
    }
    function power(action) {
        close();
        Sys.power(action);
    }
    function adjust(d) {
        if (pop === "volume")
            Sys.setVolume(Math.round((Sys.volume + d) * 20) / 20);
        else if (pop === "brightness")
            Sys.setBrightness(Math.round((Sys.brightness + d) * 20) / 20);
    }

    Connections {
        target: Pad
        enabled: Pad.front === "quickmenu"
        function onNav(d) {
            if (cc.pop === "power")
                powerMenu.move(d === "up" ? -1 : d === "down" ? 1 : 0);
            else if (cc.pop === "volume" || cc.pop === "brightness")
                d === "left" || d === "right" ? cc.adjust(d === "left" ? -0.05 : 0.05) : (cc.pop = "");
            else if (cc.pop)
                cc.pop = "";
            else if (d === "down")
                cc.row = 1;
            else if (d === "up" && cc.apps.length)
                cc.row = 0;
            else if (cc.row === 0 && (d === "left" || d === "right"))
                cc.card = Math.max(0, Math.min(cc.apps.length - 1, cc.card + (d === "left" ? -1 : 1)));
            else if (cc.row === 1 && (d === "left" || d === "right"))
                cc.icon = Math.max(0, Math.min(cc.icons.length - 1, cc.icon + (d === "left" ? -1 : 1)));
        }
        function onPressed(b) {
            if (b === "b")
                cc.pop ? (cc.pop = "") : cc.close();
            else if (b === "x" && !cc.pop && cc.row === 0 && cc.apps.length)
                Windows.close(cc.apps[cc.card]);
            else if (b !== "a")
                return;
            else if (cc.pop === "power")
                powerMenu.run();
            else if (cc.pop === "volume")
                Sys.toggleMute();
            else if (cc.pop === "wifi")
                Session.openSettings("network");
            else if (!cc.pop && cc.row === 0 && cc.apps.length)
                Session.switchTo(cc.apps[cc.card]);
            else if (!cc.pop && cc.row === 1)
                cc.activate(cc.icons[cc.icon].id);
        }
    }

    // tapping above the strip closes it
    TapHandler { onTapped: cc.close() }
    Rectangle {
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => e.accepted = Pad.key(e)
        gradient: Gradient {
            GradientStop { position: 0; color: "#33000000" }
            GradientStop { position: 0.3; color: "#59000000" }
            GradientStop { position: 0.55; color: "#ff020309" }
            GradientStop { position: 1; color: "#ff020309" }
        }
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 72 * cc.s
        y: 53 * cc.s - height / 2
        text: Sys.time
        color: "white"
        font.family: Theme.font
        font.pixelSize: 30 * cc.s
        font.weight: Font.Light
    }

    CardStrip {
        id: strip
        x: 67 * cc.s
        y: 740 * cc.s - height
        width: cc.width - x
        s: cc.s
        model: cc.apps
        current: cc.card
        active: cc.row === 0
        visible: !cc.pop
        onPicked: i => {
            if (i === cc.card) Session.switchTo(cc.apps[i]);
            cc.card = i;
            cc.row = 0;
        }
        onSwiped: i => cc.card = i
    }
    Text {
        x: 140 * cc.s
        y: 600 * cc.s
        visible: !cc.apps.length && !cc.pop
        text: "No apps open"
        color: "#99ffffff"
        font.family: Theme.font
        font.pixelSize: 26 * cc.s
    }
    Row {
        x: 67 * cc.s + strip.bigW / 2 - width / 2
        y: 773 * cc.s - height / 2
        spacing: 28 * cc.s
        visible: cc.row === 0 && cc.apps.length > 0 && !cc.pop
        Hint { s: cc.s; button: "A"; label: "Switch to" }
        Hint { s: cc.s; button: "X"; label: "Close" }
    }

    Row {
        id: iconRow
        anchors.horizontalCenter: parent.horizontalCenter
        y: 842 * cc.s - height / 2
        spacing: 33 * cc.s
        Repeater {
            id: iconRep
            model: cc.icons
            Item {
                id: ic
                required property var modelData
                required property int index
                readonly property bool focused: cc.row === 1 && cc.icon === index
                width: 60 * cc.s
                height: width
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: ic.focused ? "#ffffff" : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.duration } }
                }
                Glyph {
                    anchors.centerIn: parent
                    width: 30 * cc.s
                    height: width
                    name: ic.modelData.glyph
                    color: ic.focused ? "#0b0d17" : "#b3ffffff"
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom
                    width: 6 * cc.s
                    height: width
                    radius: width / 2
                    visible: ic.modelData.id === "mouse" && Session.mouseOn
                    color: "white"
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.top
                    anchors.bottomMargin: 10 * cc.s
                    visible: ic.focused && !cc.pop
                    text: ic.modelData.label
                    color: "white"
                    font.family: Theme.font
                    font.pixelSize: 19 * cc.s
                }
                TapHandler {
                    onTapped: {
                        cc.row = 1;
                        cc.icon = ic.index;
                        cc.activate(ic.modelData.id);
                    }
                }
            }
        }
    }

    // the card a control opens, above its icon
    Rectangle {
        id: popCard
        readonly property Item anchor: iconRep.count ? iconRep.itemAt(cc.icon) : null
        visible: cc.pop !== "" && cc.pop !== "power"
        width: 440 * cc.s
        height: popCol.height + 48 * cc.s
        x: Math.max(24 * cc.s, Math.min(cc.width - width - 24 * cc.s, iconRow.x + (anchor ? anchor.x + anchor.width / 2 : 0) - width / 2))
        y: iconRow.y - 34 * cc.s - height
        radius: 16 * cc.s
        color: "#f21a1d29"
        border.color: "#1fffffff"
        border.width: 1
        TapHandler {}

        Column {
            id: popCol
            x: 26 * cc.s
            y: 24 * cc.s
            width: parent.width - 52 * cc.s
            spacing: 18 * cc.s
            Item {
                width: parent.width
                height: 30 * cc.s
                Text {
                    text: ({ volume: "Sound", brightness: "Brightness", wifi: "Wi-Fi" })[cc.pop] ?? ""
                    color: "white"
                    font.family: Theme.font
                    font.pixelSize: 24 * cc.s
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.right: parent.right
                    visible: cc.pop !== "wifi"
                    text: cc.pop === "volume" && Sys.muted ? "Muted" : Math.round((cc.pop === "volume" ? Sys.volume : Sys.brightness) * 100) + "%"
                    color: "#b3ffffff"
                    font.family: Theme.font
                    font.pixelSize: 22 * cc.s
                }
            }
            Item {
                width: parent.width
                height: 36 * cc.s
                visible: cc.pop === "volume" || cc.pop === "brightness"
                Rectangle {
                    id: track
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 8 * cc.s
                    radius: height / 2
                    color: "#33ffffff"
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, cc.pop === "volume" ? Sys.volume : Sys.brightness))
                        height: parent.height
                        radius: height / 2
                        color: cc.pop === "volume" && Sys.muted ? "#66ffffff" : "white"
                        Rectangle {
                            anchors.horizontalCenter: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24 * cc.s
                            height: width
                            radius: width / 2
                            color: "white"
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    function set(mx) {
                        const v = Math.max(0, Math.min(1, mx / width));
                        cc.pop === "volume" ? Sys.setVolume(v) : Sys.setBrightness(v);
                    }
                    onPressed: m => set(m.x)
                    onPositionChanged: m => set(m.x)
                }
            }
            Text {
                visible: cc.pop === "wifi"
                text: Sys.wifi ? Sys.wifi + "  ·  " + Sys.wifiSignal + "%" : Sys.online ? "Connected" : "Not connected"
                color: "#ccffffff"
                font.family: Theme.font
                font.pixelSize: 21 * cc.s
            }
            Row {
                spacing: 26 * cc.s
                Hint { s: cc.s; button: "A"; label: cc.pop === "volume" ? (Sys.muted ? "Unmute" : "Mute") : "Network settings"; visible: cc.pop === "volume" || cc.pop === "wifi" }
                Hint { s: cc.s; button: "B"; label: "Back" }
            }
        }
    }
    Menu {
        id: powerMenu
        s: cc.s
        x: Math.max(24 * cc.s, Math.min(cc.width - width - 24 * cc.s, iconRow.x + iconRow.width - width / 2))
        y: iconRow.y - 34 * cc.s - height
        items: cc.pop === "power" ? [
            { label: "Rest mode", act: () => cc.power("rest") },
            { label: "Sleep", act: () => cc.power("suspend") },
            { label: "Restart", act: () => cc.power("reboot") },
            { label: "Power off", act: () => cc.power("poweroff") },
            { label: "Log out", act: () => cc.power("logout") }
        ] : []
    }
}
