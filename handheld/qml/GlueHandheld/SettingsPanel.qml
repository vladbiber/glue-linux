import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland

// Settings over anything, opened with Session.openSettings(section): sections on
// the left, the open one on the right. Pad: d-pad moves, A selects, B goes back
// then closes, L1/R1 switch sections. Colours come from Theme.
PanelWindow {
    id: root

    readonly property var sections: [
        { id: "wallpaper", name: "Wallpaper" }, { id: "controller", name: "Controller" },
        { id: "steam", name: "Apps" }, { id: "display", name: "Display" }, { id: "sound", name: "Sound" },
        { id: "network", name: "Network" }, { id: "bluetooth", name: "Bluetooth" }, { id: "power", name: "Power" },
        { id: "about", name: "About" }
    ]
    readonly property var pages: ({ wallpaper: wallpaperPage, controller: controllerPage, steam: steamPage, display: displayPage,
        sound: soundPage, network: networkPage, bluetooth: bluetoothPage, power: powerPage, about: aboutPage })
    readonly property int index: Math.max(0, sections.findIndex(s => s.id === Session.settings))
    readonly property real u: screen ? Math.max(1, Math.min(screen.width / 1280, screen.height / 800)) : 1
    readonly property Item page: loader.item
    readonly property string dataDir: Quickshell.env("GLUE_HANDHELD_DATA") || "/usr/share/glue-handheld"
    property bool inContent: false

    visible: Session.settings !== ""
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-settings"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    onVisibleChanged: {
        inContent = false;
        prompt.shown = false;
        if (visible)
            keys.forceActiveFocus();
    }
    Connections {
        target: Session
        function onSettingsChanged() {
            if (Session.settings && !root.pages[Session.settings])
                Session.settings = "wallpaper";
        }
    }

    function step(d) {
        inContent = false;
        Session.settings = sections[Math.max(0, Math.min(sections.length - 1, index + d))].id;
    }
    function enter() {
        if (!cnav.items().length)
            return;
        inContent = true;
        if (!cnav.current)
            cnav.focus(0);
    }
    function back() {
        if (prompt.shown)
            prompt.close();
        else if (Binds.recording)
            return;
        else if (page?.back && page.back())
            return;
        else if (inContent)
            inContent = false;
        else
            Session.settings = "";
    }

    PanelNav {
        id: cnav
        body: root.page?.body ?? null
        flick: root.page?.flick ?? null
        columns: root.page?.columns ?? 1
        shown: root.inContent
    }
    // as in QuickMenu: input starts one event after settings is in front, presses act one event later
    property bool listening: false
    Connections {
        target: Session
        function onFrontChanged() { Qt.callLater(() => root.listening = Session.front === "settings"); }
    }
    Connections {
        target: Pad
        enabled: root.listening && Pad.front === "settings"
        function onNav(d) {
            if (Binds.recording || prompt.shown)
                return;
            if (!root.inContent) {
                if (d === "up" || d === "down")
                    root.step(d === "up" ? -1 : 1);
                else if (d === "right")
                    root.enter();
                return;
            }
            if ((d === "left" || d === "right") && cnav.current?.kind === "slider")
                cnav.current.adjust(d === "left" ? -1 : 1);
            else if (!cnav.move(d) && d === "left")
                root.inContent = false;
        }
        function onPressed(b) {
            Qt.callLater(() => {
                if (Binds.recording)
                    return;
                if (prompt.shown)
                    prompt.pad(b);
                else if (b === "l1" || b === "r1")
                    root.step(b === "l1" ? -1 : 1);
                else if (b === "b")
                    root.back();
                else if (b === "a")
                    root.inContent ? cnav.activate() : root.enter();
                else if (b === "y" && root.inContent && root.page?.altHint)
                    root.page.alt(cnav.current);
            });
        }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => e.accepted = Pad.key(e)

        // full screen: the theme's panel colour without its see-through
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 1)
        }

        Text {
            id: heading
            x: 36 * root.u
            y: 30 * root.u
            text: "Settings"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 30 * root.u
            font.weight: Font.DemiBold
        }
        Column {
            id: sectionList
            x: heading.x
            y: heading.y + heading.height + 24 * root.u
            width: 260 * root.u
            spacing: 8 * root.u
            Repeater {
                model: root.sections
                PanelItem {
                    required property var modelData
                    text: modelData.name
                    selected: Session.settings === modelData.id
                    focused: selected && !root.inContent
                    focusable: false
                    TapHandler { onTapped: { Session.settings = parent.modelData.id; root.inContent = false; } }
                }
            }
        }

        Text {
            id: title
            x: sectionList.x + sectionList.width + 44 * root.u
            y: sectionList.y + 10 * root.u
            text: root.sections[root.index].name
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 22 * root.u
            font.weight: Font.DemiBold
        }
        Loader {
            id: loader
            anchors { left: title.left; right: parent.right; top: title.bottom; bottom: hints.top
                rightMargin: 40 * root.u; topMargin: 18 * root.u; bottomMargin: 18 * root.u }
            active: root.visible
            sourceComponent: root.pages[Session.settings] ?? null
        }

        Row {
            id: hints
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: 36 * root.u; bottomMargin: 24 * root.u }
            spacing: 26 * root.u
            visible: !Binds.recording
            PadHint {
                button: "A"
                visible: root.inContent || !root.page?.readOnly
                label: root.inContent ? cnav.current?.hint || "Select" : "Open"
                onTapped: root.inContent ? cnav.activate() : root.enter()
            }
            PadHint {
                button: "B"
                label: root.inContent || root.page?.mode && root.page.mode !== "list" ? "Back" : "Close"
                onTapped: root.back()
            }
            PadHint {
                button: "Y"
                label: root.page?.altHint ?? ""
                visible: root.inContent && label !== ""
                onTapped: root.page.alt(cnav.current)
            }
            PadHint { button: "←→"; label: "Adjust"; visible: root.inContent && cnav.current?.kind === "slider" }
            PadHint { button: "L1"; label: "Previous"; onTapped: root.step(-1) }
            PadHint { button: "R1"; label: "Next"; onTapped: root.step(1) }
        }

        // a text field typed with the on-screen keyboard; the panel holds the keyboard focus
        Rectangle {
            id: prompt
            property bool shown: false
            property string question
            property var done: null

            function ask(t, password, cb) {
                question = t;
                field.text = "";
                field.echoMode = password ? TextInput.Password : TextInput.Normal;
                done = cb;
                shown = true;
                field.forceActiveFocus();
                Session.keyboard = true;
            }
            function close() {
                shown = false;
                Session.keyboard = false;
                keys.forceActiveFocus();
            }
            function submit() {
                const cb = done, t = field.text;
                close();
                if (cb)
                    cb(t);
            }
            function pad(b) {
                if (b === "a")
                    Session.keyboard = true;
                else if (b === "start")
                    submit();
                else if (b === "b")
                    close();
            }

            visible: shown
            anchors.fill: parent
            color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 1)
            TapHandler {}

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 48 * root.u
                width: Math.min(680 * root.u, parent.width - 80 * root.u)
                height: box.height + 48 * root.u
                radius: Theme.radius * 1.6
                color: Theme.card

                Column {
                    id: box
                    x: 24 * root.u
                    y: 24 * root.u
                    width: parent.width - 48 * root.u
                    spacing: 16 * root.u
                    Text {
                        text: prompt.question
                        width: parent.width
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: 20 * root.u
                        font.weight: Font.DemiBold
                    }
                    Rectangle {
                        width: parent.width
                        height: 52 * root.u
                        radius: Theme.radius
                        color: Theme.panel
                        border.width: 2 * root.u
                        border.color: Theme.accent
                        TextInput {
                            id: field
                            anchors.fill: parent
                            anchors.leftMargin: 16 * root.u
                            anchors.rightMargin: 16 * root.u
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            color: Theme.text
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            passwordMaskDelay: 900
                            font.family: Theme.font
                            font.pixelSize: 18 * root.u
                            onAccepted: prompt.submit()
                        }
                        TapHandler { onTapped: { field.forceActiveFocus(); Session.keyboard = true; } }
                    }
                    Row {
                        spacing: 26 * root.u
                        PadHint { button: "A"; label: "Keyboard"; onTapped: Session.keyboard = true }
                        PadHint { button: "Start"; label: "Done"; onTapped: prompt.submit() }
                        PadHint { button: "B"; label: "Cancel"; onTapped: prompt.close() }
                    }
                }
            }
        }
    }

    component Note: Text {
        readonly property real u: Math.max(1, Math.min(Screen.width / 1280, Screen.height / 800))
        width: parent ? parent.width : 0
        wrapMode: Text.WordWrap
        color: Theme.subtext
        font.family: Theme.font
        font.pixelSize: 16 * u
        bottomPadding: 4 * u
    }

    // a wallpaper in the grid; path "" is the desktop's own background
    component WallTile: Rectangle {
        id: tile
        property string path
        property string name
        property bool focused
        property bool focusable: true
        readonly property real u: Math.max(1, Math.min(Screen.width / 1280, Screen.height / 800))
        readonly property bool current: Settings.data.wallpaper === path
        signal activated()
        onActivated: Settings.data.wallpaper = path

        height: width * 0.625 + 34 * u
        radius: Theme.radius
        color: focused ? Theme.accent : Theme.card
        Accessible.role: Accessible.Button
        Accessible.name: name

        Rectangle {
            id: frame
            x: 5 * tile.u
            y: 5 * tile.u
            width: tile.width - 10 * tile.u
            height: tile.width * 0.625 - 10 * tile.u
            radius: Theme.radius * 0.7
            color: Theme.panel
            clip: true
            Image {
                anchors.fill: parent
                visible: tile.path !== ""
                source: tile.path ? "file://" + tile.path : ""
                sourceSize.width: 360
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Text {
                visible: tile.path === ""
                anchors.centerIn: parent
                text: "Desktop\ndefault"
                horizontalAlignment: Text.AlignHCenter
                color: Theme.subtext
                font.family: Theme.font
                font.pixelSize: 16 * tile.u
            }
        }
        Text {
            x: 10 * tile.u
            anchors.top: frame.bottom
            anchors.topMargin: 5 * tile.u
            width: tile.width - 20 * tile.u - (badge.visible ? badge.width : 0)
            elide: Text.ElideRight
            text: tile.name
            color: tile.focused ? Theme.accentText : Theme.text
            font.family: Theme.font
            font.pixelSize: 14 * tile.u
        }
        Rectangle {
            id: badge
            visible: tile.current
            anchors.right: parent.right
            anchors.rightMargin: 8 * tile.u
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6 * tile.u
            width: used.implicitWidth + 14 * tile.u
            height: 20 * tile.u
            radius: height / 2
            color: tile.focused ? Theme.accentText : Theme.accent
            Text {
                id: used
                anchors.centerIn: parent
                text: "In use"
                color: tile.focused ? Theme.accent : Theme.accentText
                font.family: Theme.font
                font.pixelSize: 12 * tile.u
                font.weight: Font.DemiBold
            }
        }
        TapHandler { onTapped: tile.activated() }
    }

    Component {
        id: wallpaperPage
        Flickable {
            id: fl
            property Item body: grid
            property Flickable flick: fl
            property int columns: grid.columns
            readonly property var filters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
            contentHeight: grid.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Grid {
                id: grid
                readonly property real tw: (width - spacing * (columns - 1)) / columns
                width: fl.width
                columns: Math.max(3, Math.floor(width / (250 * root.u)))
                spacing: 14 * root.u
                WallTile { width: grid.tw; name: "Desktop default" }
                Repeater {
                    model: FolderListModel { folder: "file://" + root.dataDir + "/wallpapers"; nameFilters: fl.filters; showDirs: false }
                    WallTile {
                        required property string filePath
                        required property string fileBaseName
                        width: grid.tw
                        path: filePath
                        name: fileBaseName.replace(/[-_]+/g, " ").replace(/^./, c => c.toUpperCase())
                    }
                }
                Repeater {
                    model: FolderListModel { folder: "file://" + Quickshell.env("HOME") + "/Pictures/Wallpapers"; nameFilters: fl.filters; showDirs: false }
                    WallTile {
                        required property string filePath
                        required property string fileBaseName
                        width: grid.tw
                        path: filePath
                        name: fileBaseName
                    }
                }
            }
        }
    }

    Component {
        id: controllerPage
        Flickable {
            id: fl
            property string mode: "list"    // list record pick edit
            property string combo
            property string note            // why the last recording was refused
            property Item body: col
            property Flickable flick: fl
            readonly property var bind: Binds.find(combo)

            function go(m) {
                mode = m;
                Qt.callLater(() => cnav.focus(0));
            }
            function back() {
                if (mode === "list")
                    return false;
                go("list");
                return true;
            }
            Component.onCompleted: Binds.reload()
            Component.onDestruction: Binds.stopRecording()
            Connections {
                target: Binds
                function onRecorded(c) {
                    fl.note = Binds.taken(c);
                    fl.combo = c;
                    fl.go(fl.note ? "list" : "pick");
                }
            }

            contentHeight: col.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: col
                width: fl.width
                spacing: 10 * root.u

                Note { visible: fl.mode === "list" && fl.note !== ""; text: fl.note; color: Theme.text }
                PanelItem {
                    visible: fl.mode === "list"
                    text: "Add a bind"
                    detail: "Record a button combo"
                    hint: "Record"
                    onActivated: {
                        fl.note = "";
                        fl.mode = "record";
                        Binds.record();
                    }
                }
                Repeater {
                    model: fl.mode === "list" ? Binds.list : []
                    PanelItem {
                        required property var modelData
                        text: Binds.pretty(modelData.combo)
                        detail: Binds.label(modelData.cmd)
                        hint: "Edit"
                        onActivated: {
                            fl.combo = modelData.combo;
                            fl.go("edit");
                        }
                    }
                }
                PanelItem {
                    visible: fl.mode === "list"
                    text: "Stick as mouse in apps"
                    detail: Settings.data.appMouse ? "On: apps that are not games" : "Off"
                    hint: "Change"
                    onActivated: Settings.data.appMouse = !Settings.data.appMouse
                }
                PanelItem {
                    visible: fl.mode === "list"
                    text: "Button icons"
                    detail: ({ playstation: "PlayStation  ✕ ○ □ △", xbox: "Xbox  A B X Y" })[Settings.data.buttons] ?? "Automatic"
                    hint: "Change"
                    onActivated: Settings.data.buttons = ({ auto: "playstation", playstation: "xbox" })[Settings.data.buttons] ?? "auto"
                }

                Text {
                    visible: fl.mode === "record"
                    width: parent.width
                    topPadding: 60 * root.u
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: Binds.recording ? "Hold the buttons for the new bind,\nthen let go." : ""
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 24 * root.u
                }
                Note {
                    visible: fl.mode === "record"
                    horizontalAlignment: Text.AlignHCenter
                    text: "Home works too. Nothing held for 8 seconds cancels."
                }

                Note {
                    visible: fl.mode === "pick" || fl.mode === "edit"
                    color: Theme.text
                    font.pixelSize: 18 * root.u
                    text: Binds.pretty(fl.combo) + (fl.bind ? ": " + Binds.label(fl.bind.cmd) : "")
                }
                Note { visible: fl.mode === "pick"; text: fl.bind ? "Pick a new action. It replaces the one above." : "Pick what it does." }
                Repeater {
                    model: fl.mode === "pick" ? Binds.presets : []
                    PanelItem {
                        required property var modelData
                        text: modelData.name
                        onActivated: {
                            Binds.set(fl.combo, modelData.cmd);
                            fl.go("list");
                        }
                    }
                }
                PanelItem {
                    visible: fl.mode === "pick"
                    text: "Custom command"
                    detail: "Type a shell command"
                    hint: "Type"
                    onActivated: prompt.ask("Command for " + Binds.pretty(fl.combo), false, t => {
                        if (t.trim()) {
                            Binds.set(fl.combo, t);
                            fl.go("list");
                        }
                    })
                }
                PanelItem {
                    visible: fl.mode === "edit"
                    text: "Change action"
                    onActivated: fl.go("pick")
                }
                PanelItem {
                    visible: fl.mode === "edit"
                    text: "Delete bind"
                    hint: "Delete"
                    onActivated: {
                        Binds.remove(fl.combo);
                        fl.go("list");
                    }
                }
            }
        }
    }

    Component {
        id: steamPage
        Column {
            property Item body: this
            spacing: 10 * root.u
            PanelItem {
                kind: "toggle"
                text: "Start Steam with the desktop"
                checked: Settings.data.steamAutostart
                onActivated: Settings.data.steamAutostart = !Settings.data.steamAutostart
            }
            PanelItem {
                text: "Rescan library"
                detail: Apps.games.length + (Apps.games.length === 1 ? " game" : " games")
                hint: "Rescan"
                onActivated: Apps.refreshSteam()
            }
            PanelItem {
                text: "TV apps"
                detail: Apps.tvState === "installing" ? "Installing, this takes a few minutes"
                    : Apps.tvState === "failed" ? "Could not install, check the network"
                    : Apps.tvInstalled ? "Installed" : "YouTube, Netflix, Disney+, Prime Video, HBO Max, Twitch, Stremio, Spotify, Kodi"
                hint: Apps.tvState === "installing" ? "" : Apps.tvInstalled ? "Reinstall" : "Install"
                onActivated: Apps.installTv()
            }
        }
    }

    Component {
        id: displayPage
        Column {
            property Item body: this
            spacing: 10 * root.u
            PanelItem {
                visible: Sys.brightness >= 0
                kind: "slider"
                text: "Brightness"
                detail: Math.round(Sys.brightness * 100) + "%"
                value: Sys.brightness
                onSlid: v => Sys.setBrightness(v)
            }
            Note { visible: Sys.brightness < 0; text: "This screen has no brightness control." }
            PanelItem {
                visible: Sys.glasses
                kind: "toggle"
                text: "Glasses as a TV"
                detail: "Stays in one place in the room"
                checked: Settings.data.tv
                onActivated: Settings.data.tv = !Settings.data.tv
            }
            PanelItem {
                visible: Sys.glasses && Settings.data.tv
                kind: "slider"
                text: "TV size"
                detail: Settings.data.tvSize + "%"
                hint: "Default"
                value: (Settings.data.tvSize - 40) / 100
                onSlid: v => Settings.data.tvSize = Math.round(v * 20) * 5 + 40
                onActivated: Settings.data.tvSize = 85
            }
            PanelItem {
                visible: Sys.glasses && Settings.data.tv
                kind: "slider"
                text: "TV height"
                detail: (Settings.data.tvY > 0 ? "+" : "") + Settings.data.tvY + "°"
                hint: "Middle"
                value: (Settings.data.tvY + 20) / 40
                onSlid: v => Settings.data.tvY = Math.round(v * 20) * 2 - 20
                onActivated: Settings.data.tvY = 0
            }
            PanelItem {
                visible: Sys.glasses && Settings.data.tv
                kind: "slider"
                text: "TV left or right"
                detail: (Settings.data.tvX > 0 ? "+" : "") + Settings.data.tvX + "°"
                hint: "Middle"
                value: (Settings.data.tvX + 40) / 80
                onSlid: v => Settings.data.tvX = Math.round(v * 20) * 4 - 40
                onActivated: Settings.data.tvX = 0
            }
            PanelItem {
                visible: Sys.glasses && Settings.data.tv
                text: "Put the TV in front of me"
                hint: "Place"
                onActivated: Session.recenter()
            }
            PanelItem {
                text: "Wallpaper"
                detail: Settings.data.wallpaper ? Settings.data.wallpaper.replace(/^.*\//, "") : "Desktop default"
                onActivated: Session.settings = "wallpaper"
            }
        }
    }

    Component {
        id: soundPage
        Column {
            property Item body: this
            spacing: 10 * root.u
            PanelItem {
                kind: "slider"
                text: "Volume"
                detail: !Sys.sink ? "No output" : Sys.muted ? "Muted" : Math.round(Sys.volume * 100) + "%"
                hint: Sys.muted ? "Unmute" : "Mute"
                value: Sys.volume
                onSlid: v => Sys.setVolume(v)
                onActivated: Sys.toggleMute()
            }
            PanelItem {
                kind: "toggle"
                text: "Mute"
                checked: Sys.muted
                onActivated: Sys.toggleMute()
            }
            Note { visible: !Sys.sink; text: "No sound output found." }
            Note {
                visible: Pad.vendors.indexOf("054c") >= 0 && !Sys.padSink
                text: "Headphones in the PlayStation controller need its USB cable: over Bluetooth Linux has no sound for it."
            }
            // speakers, the monitor's HDMI, Bluetooth headphones: the one picked plays everything
            Repeater {
                model: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
                PanelItem {
                    required property var modelData
                    text: modelData.description || modelData.nickname || modelData.name
                    detail: modelData === Sys.sink ? "In use" : ""
                    hint: "Use"
                    selected: modelData === Sys.sink
                    onActivated: Pipewire.preferredDefaultAudioSink = modelData
                }
            }
        }
    }

    Component {
        id: networkPage
        Flickable {
            id: fl
            property var nets: []       // [{ssid, signal, secure, active}]
            property var saved: []      // ssids with a saved connection
            property string busy        // ssid being joined
            property string status
            property Item body: col
            property Flickable flick: fl

            // nmcli -t escapes ':' and '\' with a backslash
            function fields(l) {
                const r = [""];
                for (let i = 0; i < l.length; i++) {
                    if (l[i] === "\\" && i + 1 < l.length)
                        r[r.length - 1] += l[++i];
                    else if (l[i] === ":")
                        r.push("");
                    else
                        r[r.length - 1] += l[i];
                }
                return r;
            }
            function parse(text) {
                const parts = text.split("\n--\n");
                const seen = {};
                const list = [];
                for (const l of (parts[0] || "").split("\n")) {
                    const f = fields(l);
                    if (f.length < 4 || !f[3])
                        continue;
                    const n = { ssid: f[3], signal: parseInt(f[1]) || 0, secure: f[2] !== "" && f[2] !== "--", active: f[0] === "yes" };
                    if (seen[n.ssid]) {
                        seen[n.ssid].active = seen[n.ssid].active || n.active;
                        continue;
                    }
                    seen[n.ssid] = n;
                    list.push(n);
                }
                list.sort((a, b) => b.active - a.active || b.signal - a.signal);
                saved = (parts[1] || "").split("\n").map(fields).filter(f => f[1] === "802-11-wireless").map(f => f[0]);
                if (JSON.stringify(list) === JSON.stringify(nets))
                    return;
                const keep = cnav.current?.modelData?.ssid;
                nets = list;
                if (root.inContent)
                    Qt.callLater(() => cnav.focus(Math.max(0, nets.findIndex(n => n.ssid === keep))));
            }
            function join(n, pw) {
                busy = n.ssid;
                status = "Connecting to " + n.ssid + "…";
                joiner.command = ["nmcli", "dev", "wifi", "connect", n.ssid].concat(pw ? ["password", pw] : []);
                joiner.running = true;
            }
            function pick(n) {
                if (n.active || busy)
                    return;
                if (!n.secure || saved.indexOf(n.ssid) >= 0)
                    join(n, "");
                else
                    prompt.ask("Password for " + n.ssid, true, pw => { if (pw) fl.join(n, pw); });
            }

            // polls only while this section is open
            Timer {
                interval: 10000
                running: true
                repeat: true
                triggeredOnStart: true
                onTriggered: scan.running = true
            }
            Process {
                id: scan
                command: ["sh", "-c", "nmcli -t -f ACTIVE,SIGNAL,SECURITY,SSID dev wifi list; echo --; nmcli -t -f NAME,TYPE connection show"]
                stdout: StdioCollector { onStreamFinished: fl.parse(text) }
            }
            Process {
                id: joiner
                stderr: StdioCollector { id: joinErr }
                onExited: code => {
                    const why = joinErr.text.trim().split("\n").pop().replace(/^Error: /, "");
                    fl.status = code === 0 ? "Connected to " + fl.busy : "Could not connect to " + fl.busy + (why ? ": " + why : "");
                    fl.busy = "";
                    scan.running = true;
                }
            }

            contentHeight: col.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: col
                width: fl.width
                spacing: 10 * root.u
                Note {
                    color: Theme.text
                    text: fl.status || (Sys.wifi ? "Connected to " + Sys.wifi : Sys.online ? "Connected by cable" : "Not connected")
                }
                Note { visible: !fl.nets.length; text: "Looking for networks…" }
                Repeater {
                    model: fl.nets
                    PanelItem {
                        required property var modelData
                        text: modelData.ssid
                        detail: [modelData.active ? "Connected" : fl.busy === modelData.ssid ? "Connecting…" : modelData.secure ? "Secured" : "Open",
                            modelData.signal + "%"].join("  ·  ")
                        hint: modelData.active ? "Connected" : "Connect"
                        selected: modelData.active
                        onActivated: fl.pick(modelData)
                    }
                }
            }
        }
    }

    Component {
        id: bluetoothPage
        Flickable {
            id: bt
            readonly property var adapter: Bluetooth.defaultAdapter
            readonly property var devices: (adapter?.devices.values ?? [])
                .filter(d => d.paired || d.deviceName)
                .sort((a, b) => b.connected - a.connected || b.paired - a.paired || a.name.localeCompare(b.name))
            property string pending     // address being paired: trust and connect it once paired
            property Item body: col
            property Flickable flick: bt
            readonly property string altHint: cnav.current?.dev?.paired ? "Forget" : ""
            function alt(it) {
                if (it?.dev?.paired)
                    it.dev.forget();
            }
            function use(d) {
                if (joiner.running || d.state === BluetoothDeviceState.Connecting)
                    return;
                failed = "";
                if (d.connected) {
                    d.disconnect();
                } else if (!d.paired && d.icon === "input-gaming") {
                    pending = d.address;
                    joiner.command = ["glue-handheld-btpad", "connect", d.address];
                    joiner.running = true;
                } else if (d.paired) {
                    d.trusted = true;
                    d.connect();
                } else if (!d.pairing) {
                    pending = d.address;
                    d.pair();
                }
            }

            // searches and accepts pairing only while this section is open; the dry run never touches the radio
            readonly property bool live: !!adapter?.enabled && !Quickshell.env("GLUE_HANDHELD_DRYRUN")
            // a search makes pairing time out and games lag; a destroyed Binding does not put the old value back
            readonly property bool search: live && !joiner.running && !devices.some(d => d.pairing || d.state === BluetoothDeviceState.Connecting)
            Binding { target: bt.adapter; property: "discovering"; value: bt.search; when: bt.live }
            Component.onDestruction: if (live) { adapter.discovering = false; adapter.pairable = false; }
            property string failed
            Process {
                id: joiner
                onExited: code => {
                    bt.failed = code ? bt.pending : "";
                    bt.pending = "";
                }
            }
            Binding { target: bt.adapter; property: "pairable"; value: true; when: bt.live }

            contentHeight: col.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: col
                width: bt.width
                spacing: 10 * root.u
                Note { visible: !bt.adapter; text: "No Bluetooth adapter found." }
                PanelItem {
                    visible: !!bt.adapter
                    kind: "toggle"
                    text: "Bluetooth"
                    checked: !!bt.adapter?.enabled
                    onActivated: bt.adapter.enabled = !bt.adapter.enabled
                }
                Note {
                    visible: !!bt.adapter?.enabled
                    text: "To pair a controller, put it in pairing mode and pick it below. PS4: hold Share and PS until the light bar flashes. "
                        + "PS5: hold Create and PS. Xbox: hold the pair button on top."
                }
                Repeater {
                    model: bt.adapter?.enabled ? bt.devices : []
                    PanelItem {
                        required property var modelData
                        readonly property var dev: modelData
                        text: dev.name || dev.address
                        detail: dev.connected ? "Connected" + (dev.batteryAvailable ? "  ·  " + Math.round(dev.battery * 100) + "%" : "")
                            : dev.pairing || joiner.running && bt.pending === dev.address ? "Pairing…"
                            : bt.failed === dev.address ? "Did not answer: hold Share and PS until it flashes, then try again" : dev.paired ? "Paired" : "Found"
                        hint: dev.connected ? "Disconnect" : dev.paired ? "Connect" : "Pair"
                        selected: dev.connected
                        onActivated: bt.use(dev)
                        Connections {
                            target: dev
                            function onPairedChanged() {
                                if (!dev.paired || bt.pending !== dev.address)
                                    return;
                                bt.pending = "";
                                dev.trusted = true;
                                dev.connect();
                            }
                        }
                    }
                }
                Note { visible: !!bt.adapter?.enabled && !bt.devices.length; text: "Looking for devices…" }
            }
        }
    }

    Component {
        id: powerPage
        Column {
            id: pp
            property Item body: this
            property string armed       // waits for a second A
            spacing: 10 * root.u
            Connections {
                target: cnav
                function onCurrentChanged() { pp.armed = ""; }
            }
            Repeater {
                model: [{ id: "rest", name: "Rest mode" }, { id: "suspend", name: "Suspend" }, { id: "reboot", name: "Restart" },
                    { id: "poweroff", name: "Power off" }, { id: "logout", name: "Log out" }]
                PanelItem {
                    required property var modelData
                    text: modelData.name
                    detail: pp.armed === modelData.id ? "Press A again" : modelData.id === "rest" ? "Closes apps, screen off, wakes from the controller" : ""
                    hint: pp.armed === modelData.id ? "Confirm" : "Select"
                    onActivated: {
                        if (pp.armed !== modelData.id) {
                            pp.armed = modelData.id;
                            return;
                        }
                        pp.armed = "";
                        Session.settings = "";
                        Sys.power(modelData.id);
                    }
                }
            }
            PanelItem {
                kind: "toggle"
                text: "Light sleep when idle"
                detail: "Screen off, games paused"
                checked: Settings.data.autoSleep
                onActivated: Settings.data.autoSleep = !Settings.data.autoSleep
            }
            PanelItem {
                readonly property var steps: [5, 10, 15, 30, 60]
                visible: Settings.data.autoSleep
                text: "Light sleep after"
                detail: Settings.data.sleepAfter + " minutes"
                hint: "Change"
                onActivated: Settings.data.sleepAfter = steps[(steps.indexOf(Settings.data.sleepAfter) + 1) % steps.length]
            }
        }
    }

    Component {
        id: aboutPage
        Column {
            id: ap
            property Item body: this
            readonly property bool readOnly: true
            property var info: []
            spacing: 10 * root.u
            Process {
                running: true
                command: ["sh", "-c", "cat /sys/class/dmi/id/product_name 2>/dev/null || echo; uname -r; (. /etc/os-release; echo \"${PRETTY_NAME:-$NAME}\"); awk '/MemTotal/ { printf \"%.1f GB\\n\", $2 / 1048576 }' /proc/meminfo"]
                stdout: StdioCollector { onStreamFinished: ap.info = text.split("\n") }
            }
            Repeater {
                model: [["Device", ({ Jupiter: "Steam Deck LCD", Galileo: "Steam Deck OLED", RC71L: "ROG Ally", RC72LA: "ROG Ally X" })[ap.info[0]] ?? ap.info[0]],
                    ["Kernel", ap.info[1]], ["System", ap.info[2]], ["Memory", ap.info[3]]]
                PanelItem {
                    required property var modelData
                    focusable: false
                    text: modelData[0]
                    detail: modelData[1] || "Unknown"
                }
            }
        }
    }
}
