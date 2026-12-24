import QtQuick
import Quickshell
import Quickshell.Wayland
import GlueHandheld

// The home screen: function area (up), content row, info area (down), library and options.
PanelWindow {
    id: root

    // layout is measured on an 800x450 frame; positions follow each axis, sizes the smaller one
    readonly property real kx: ui.width / 800
    readonly property real ky: ui.height / 450
    readonly property real k: Math.min(kx, ky)
    readonly property int dur: Theme.duration

    property string mode: "row"     // func row info lib
    property string selId: ""
    property int fsel: 0
    property int isel: 0
    property string lfolder: ""
    property var menu: []           // options panel entries {label, act}; act returns true to keep it open
    property int msel: 0
    property string menuTitle: ""
    property bool naming: false
    property var nameFor: null

    readonly property string userName: Quickshell.env("USER") || "Player"
    readonly property var libraryItem: ({ id: "glue:library", kind: "library", name: "Library", art: ({}) })
    // pins, folders and recents first, then the rest of the games; apps already in a folder stay inside it
    readonly property var base: {
        const seen = new Set(Apps.homeRow.map(a => a.id).concat(...Apps.folders.map(f => f.apps.map(a => a.id))));
        const fill = (Apps.games.length ? Apps.games : Apps.starter.length ? Apps.starter : Apps.desktop).filter(a => !seen.has(a.id));
        return Apps.homeRow.concat(fill).slice(0, 24);
    }
    // open apps first, most recent first, then the ten last used; windows without a launcher entry still get a tile
    readonly property var openItems: Windows.recent.concat(Windows.list.filter(t => Windows.recent.indexOf(t) < 0)).map((t, i) =>
        Apps.all.find(a => (a.appId || "").toLowerCase() === (t.appId || "").toLowerCase())
        ?? { id: "win:" + i + ":" + t.appId, kind: "window", name: t.title || t.appId, appId: t.appId, toplevel: t, art: ({}),
             icon: Quickshell.iconPath(t.appId || "", true) })
    readonly property var items: dedupe(openItems.concat(Apps.top, base)).concat([libraryItem])
    readonly property int sel: Math.max(0, items.findIndex(i => i.id === selId))
    readonly property var cur: items[sel] ?? null

    readonly property var funcs: [
        { name: "Library", glyph: "library", info: "Every game and app on this device", act: () => openLibrary("") },
        { name: "Wallpaper", glyph: "wallpaper", info: "Change the home screen background", act: () => Session.openSettings("wallpaper") },
        { name: "Controller", glyph: "controller", info: "Buttons, sticks and mouse mode", act: () => Session.openSettings("controller") },
        { name: "Quick menu", glyph: "quickmenu", info: "Volume, brightness, Wi-Fi and more", act: () => Session.quickMenu = true },
        { name: "Settings", glyph: "settings", info: "Display, sound, network and the system", act: () => Session.openSettings("") },
        { name: "Power", glyph: "power", info: "Sleep, restart or turn off", act: () => showMenu("Power", [
            { label: "Rest mode", act: () => Sys.power("rest") },
            { label: "Sleep", act: () => Sys.power("suspend") },
            { label: "Restart", act: () => Sys.power("reboot") },
            { label: "Turn off", act: () => Sys.power("poweroff") },
            { label: "Log out", act: () => Sys.power("logout") }]) }
    ]

    function dedupe(list) {
        const seen = {};
        return list.filter(a => !seen[a.id] && (seen[a.id] = true));
    }
    function select(i) {
        selId = items[Math.max(0, Math.min(items.length - 1, i))]?.id ?? "";
    }
    function runningOf(it) {
        return !it ? null : it.kind === "window" ? it.toplevel : Apps.running(it);
    }
    function hasInfo(it) {
        return !!it && (it.kind === "app" || it.kind === "steam" || it.kind === "window");
    }
    function activate(it) {
        if (!it)
            return;
        if (it.kind === "library")
            openLibrary("");
        else if (it.kind === "folder")
            openLibrary(it.name);
        else if (it.kind === "window")
            Session.switchTo(it.toplevel);
        else
            Apps.launch(it);
    }
    function openLibrary(folder) {
        lfolder = folder;
        library.setTab(Apps.games.length ? 0 : 1);
        library.current = 0;
        library.side = !folder && !library.items.length;
        mode = "lib";
    }
    function lastPlayed(it) {
        if (!it)
            return "";
        if (runningOf(it))
            return "Running now";
        if (it.kind !== "steam")
            return "Desktop app";
        if (!it.lastPlayed)
            return "Not played yet";
        const days = Math.floor((Date.now() / 1000 - it.lastPlayed) / 86400);
        return "Last played " + (days < 1 ? "today" : days < 2 ? "yesterday" : days < 30 ? days + " days ago"
            : Qt.formatDate(new Date(it.lastPlayed * 1000), "d MMM yyyy"));
    }

    function showMenu(title, entries) {
        menuTitle = title;
        menu = entries;
        msel = 0;
        return true;
    }
    function closeMenu() {
        menu = [];
    }
    function openOptions(it) {
        if (!it || it.kind === "library")
            return;
        const m = [];
        if (it.kind === "app" || it.kind === "steam") {
            m.push(Apps.isPinned(it.id) ? { label: "Unpin from home", act: () => Apps.unpin(it.id) } : { label: "Pin to home", act: () => Apps.pin(it.id) });
            m.push({ label: "Add to folder", act: () => showMenu("Add to folder", [{ label: "New folder", act: () => startNaming(it) }]
                .concat(Apps.folders.map(f => ({ label: f.name, act: () => Apps.addToFolder(f.name, it.id) })))) });
        }
        if (mode === "lib" && lfolder)
            m.push({ label: "Remove from folder", act: () => Apps.removeFromFolder(lfolder, it.id) });
        if (Settings.data.recents.indexOf(it.id) >= 0)
            m.push({ label: "Remove from recents", act: () => Apps.forget(it.id) });
        if (it.kind === "folder")
            m.push({ label: "Delete folder", act: () => Apps.deleteFolder(it.name) });
        const w = runningOf(it);
        if (w)
            m.push({ label: "Close app", act: () => Windows.close(w) });
        showMenu(it.name, m);
    }
    function startNaming(it) {
        nameFor = it;
        nameInput.text = "";
        naming = true;
        nameInput.forceActiveFocus();
        Session.keyboard = true;
    }
    function finishNaming(ok) {
        const name = nameInput.text.trim();
        if (ok && name && nameFor)
            Apps.addToFolder(name, nameFor.id);
        naming = false;
        Session.keyboard = false;
        keys.forceActiveFocus();
    }

    function nav(d) {
        const h = d === "left" ? -1 : d === "right" ? 1 : 0;
        if (naming)
            return;
        if (menu.length) {
            if (!h)
                msel = Math.max(0, Math.min(menu.length - 1, msel + (d === "up" ? -1 : 1)));
            return;
        }
        switch (mode) {
        case "row":
            if (h)
                select(sel + h);
            else if (d === "up")
                mode = "func";
            else if (hasInfo(cur)) {
                isel = 0;
                mode = "info";
            }
            break;
        case "func":
            if (h)
                fsel = Math.max(0, Math.min(funcs.length - 1, fsel + h));
            else if (d === "down")
                mode = "row";
            break;
        case "info":
            if (d === "down")
                isel = Math.min(1, isel + 1);
            else if (d === "up" && isel)
                isel--;
            else if (d === "up")
                mode = "row";
            break;
        case "lib":
            library.nav(d);
            break;
        }
    }
    function press(b) {
        if (naming) {
            if (b === "a")
                Session.keyboard = true;
            else if (b === "b" || b === "start")
                finishNaming(b === "start");
            return;
        }
        if (menu.length) {
            if (b === "a") {
                const e = menu[msel];
                if (!e.act())
                    closeMenu();
            } else if (b === "b" || b === "start") {
                closeMenu();
            }
            return;
        }
        switch (mode) {
        case "row":
            if (b === "a")
                activate(cur);
            else if (b === "start")
                openOptions(cur);
            break;
        case "func":
            if (b === "a")
                funcs[fsel].act();
            else if (b === "b")
                mode = "row";
            break;
        case "info":
            if (b === "a")
                isel ? openOptions(cur) : activate(cur);
            else if (b === "start")
                openOptions(cur);
            else if (b === "b")
                mode = "row";
            break;
        case "lib":
            if (b === "a" && library.side)
                library.nav("right");
            else if (b === "a")
                activate(library.item);
            else if (b === "start" && !library.side)
                openOptions(library.item);
            else if (b === "b")
                mode = "row";
            else if (b === "l1" || b === "r1")
                library.setTab(library.tab + (b === "l1" ? -1 : 1));
            break;
        }
    }

    visible: Session.homeShown
    anchors { left: true; right: true; top: true; bottom: true }
    color: "#2a3e9a"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-home"
    WlrLayershell.keyboardFocus: naming ? WlrKeyboardFocus.Exclusive : Session.front === "home" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // back to the first tile, like the console, each time home comes up
    onVisibleChanged: if (visible) {
        mode = "row";
        menu = [];
        if (naming)
            finishNaming(false);
        selId = "";
    }

    Connections {
        target: Pad
        enabled: Pad.front === "home"
        function onNav(d) { root.nav(d); }
        function onPressed(b) { root.press(b); }
    }

    Item {
        id: ui
        anchors.fill: parent
        clip: true

        Item {
            id: keys
            focus: true
            Keys.onPressed: e => e.accepted = Pad.key(e)
        }

        // the backdrop shifts with the focus, like the console
        Item {
            id: backdrop
            width: parent.width
            height: parent.height * 1.2
            y: -parent.height * 0.1 + (root.mode === "func" ? 34 : root.mode === "info" ? -24 : 0) * root.ky
            Behavior on y { NumberAnimation { duration: root.dur * 2.2; easing.type: Easing.OutCubic } }

            Waves {
                anchors.fill: parent
                visible: !Settings.data.wallpaper
                running: visible && Session.front === "home"
            }
            Image {
                anchors.fill: parent
                visible: !!Settings.data.wallpaper
                source: Settings.data.wallpaper ? (Settings.data.wallpaper.indexOf("://") < 0 ? "file://" : "") + Settings.data.wallpaper : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: ui.width
                asynchronous: true
            }
        }

        // the home page: function area, content row, info area
        Item {
            id: page
            anchors.fill: parent
            opacity: root.mode === "lib" ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: root.dur } }

            readonly property real small: 83 * root.k
            readonly property real big: root.mode === "func" ? small : 142 * root.k
            readonly property real bar: 30 * root.k
            readonly property real gap: 3 * root.k
            readonly property real fx: 118 * root.kx
            readonly property real rowY: (root.mode === "func" ? 378 : root.mode === "info" ? 16 : 86) * root.ky
            readonly property real infoY: rowY + 142 * root.k + bar + 8 * root.ky
            // small tiles hang a little below the focused one's top edge
            readonly property real drop: (big - small) * 0.3

            // top bar: clock and battery
            Row {
                anchors { right: parent.right; rightMargin: 40 * root.kx }
                y: 40 * root.ky - height / 2
                spacing: 14 * root.k
                opacity: root.mode === "info" ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: root.dur } }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6 * root.k
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20 * root.k
                        height: width
                        radius: 3 * root.k
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#7fb2ff" }
                            GradientStop { position: 1; color: "#2f63c9" }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: root.userName[0].toUpperCase()
                            color: "white"
                            font.family: "Noto Sans"
                            font.pixelSize: 11 * root.k
                            font.weight: Font.DemiBold
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        rightPadding: 8 * root.k
                        text: root.userName
                        color: "white"
                        font.family: "Noto Sans"
                        font.pixelSize: 12 * root.k
                    }
                }
                Row {
                    visible: Sys.hasBattery
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4 * root.k
                    Glyph { width: 18 * root.k; height: width; name: "battery"; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: Sys.battery + "%"
                        color: "white"
                        font.family: "Noto Sans"
                        font.pixelSize: 12 * root.k
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Text {
                    text: Sys.time
                    color: "white"
                    font.family: "Noto Sans"
                    font.pixelSize: 16 * root.k
                }
            }

            Rectangle {
                x: 30 * root.kx
                y: 61 * root.ky
                width: ui.width - 60 * root.kx
                height: Math.max(1, 0.6 * root.k)
                color: "#4dffffff"
                opacity: root.mode === "row" ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: root.dur } }
            }

            // function area: small icons in the top bar that drop down and grow when focused
            Text {
                x: 400 * root.kx - width / 2
                y: 160 * root.ky
                width: 500 * root.kx
                horizontalAlignment: Text.AlignHCenter
                text: root.funcs[root.fsel].info
                color: "white"
                font.family: "Noto Sans"
                font.pixelSize: 15 * root.k
                opacity: root.mode === "func" ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: root.dur } }
            }
            Repeater {
                model: root.funcs
                Item {
                    id: fn
                    required property var modelData
                    required property int index
                    readonly property bool open: root.mode === "func"
                    readonly property bool focused: open && root.fsel === index
                    readonly property real size: (focused ? 34 : open ? 24 : 17) * root.k
                    width: 60 * root.k
                    height: 60 * root.k
                    x: (open ? (400 + (index - 2.5) * 120) * root.kx : 50 * root.kx + index * 34 * root.k) - width / 2
                    y: (open ? 300 : 40) * root.ky - height / 2
                    opacity: root.mode === "info" ? 0 : 1
                    Behavior on x { NumberAnimation { duration: root.dur * 1.5; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: root.dur * 1.5; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: root.dur } }

                    Glyph {
                        anchors.centerIn: parent
                        width: fn.size
                        height: width
                        name: fn.modelData.glyph
                        color: fn.focused ? "#ffffff" : "#e6eeff"
                        stroke: fn.focused ? 1.9 : 1.6
                        Behavior on width { NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height / 2 + 26 * root.k
                        text: fn.modelData.name
                        color: "white"
                        font.family: "Noto Sans"
                        font.pixelSize: 12 * root.k
                        visible: fn.focused
                    }
                    TapHandler {
                        onTapped: {
                            root.fsel = fn.index;
                            root.mode = "func";
                            fn.modelData.act();
                        }
                    }
                }
            }

            // content row: the focused tile sits at a fixed spot and the row slides under it
            Item {
                id: row
                anchors.fill: parent
                DragHandler {
                    id: swipe
                    target: null
                    xAxis.enabled: true
                    yAxis.enabled: false
                    property int from: 0
                    onActiveChanged: if (active) from = root.sel
                    onTranslationChanged: if (active && root.mode !== "func") root.select(from - Math.round(translation.x / (page.small + page.gap)))
                }
                Repeater {
                    model: root.items
                    Item {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property int d: index - root.sel
                        readonly property bool focused: d === 0 && root.mode !== "func"
                        property real size: focused ? page.big : page.small
                        x: root.mode === "func" ? 14 * root.kx + index * (page.small + page.gap)
                            : d < 0 ? page.fx + d * (page.small + page.gap) - page.gap * 1.5
                            : d === 0 ? page.fx : page.fx + page.big + page.gap * 2.5 + (d - 1) * (page.small + page.gap)
                        y: page.rowY + (focused ? 0 : page.drop)
                        width: size
                        height: size + (focused ? page.bar : 0)
                        visible: x + width > 0 && x < ui.width
                        Behavior on x { NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: root.dur * 1.5; easing.type: Easing.OutCubic } }
                        Behavior on size { NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }

                        Tile {
                            width: cell.size
                            height: cell.size
                            item: cell.modelData
                            running: !!root.runningOf(cell.modelData)
                            artSize: Math.round(142 * root.k)
                        }
                        Rectangle {
                            y: cell.size
                            width: cell.size
                            height: cell.height - cell.size
                            color: "#e60d1323"
                            clip: true
                            Text {
                                anchors.centerIn: parent
                                text: Session.launching ? "Starting…" : cell.modelData.kind === "folder" || cell.modelData.kind === "library" ? "Open"
                                    : root.runningOf(cell.modelData) ? "Resume" : "Start"
                                color: "white"
                                font.family: "Noto Sans"
                                font.pixelSize: 12 * root.k
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -3.5 * root.k
                            visible: cell.focused
                            color: "transparent"
                            border.color: "#5574c6f3"
                            border.width: 2.5 * root.k
                        }
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -1.2 * root.k
                            visible: cell.focused
                            color: "transparent"
                            border.color: "#a8dcfb"
                            border.width: Math.max(2, 1.3 * root.k)
                        }
                        TapHandler {
                            onTapped: {
                                if (cell.focused)
                                    root.activate(cell.modelData);
                                else
                                    root.select(cell.index);
                                root.mode = "row";
                            }
                        }
                    }
                }
            }

            Text {
                x: page.fx + page.big + 8 * root.k
                y: (page.rowY + page.drop + page.small + page.infoY) / 2 - height / 2
                width: ui.width - x - 30 * root.kx
                text: root.cur?.name ?? ""
                elide: Text.ElideRight
                color: "white"
                font.family: "Noto Sans"
                font.weight: Font.Light
                font.pixelSize: 23 * root.k
                opacity: root.mode === "func" ? 0 : 1
                Behavior on y { NumberAnimation { duration: root.dur * 1.5; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: root.dur } }
            }

            // info area: Start and Options under the tile, the game's art and when it was played beside them
            Item {
                id: info
                readonly property var it: root.cur
                readonly property string art: !it ? "" : it.art?.hero ? "file://" + it.art.hero
                    : it.art?.header ? "file://" + it.art.header : it.art?.portrait ? "file://" + it.art.portrait : ""
                x: page.fx
                y: page.infoY
                width: ui.width - x - 30 * root.kx
                height: 392 * root.ky - y
                visible: root.hasInfo(it) && opacity > 0
                opacity: root.mode === "row" ? 0.9 : root.mode === "info" ? 1 : 0
                Behavior on y { NumberAnimation { duration: root.dur * 1.5; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: root.dur } }

                Rectangle {
                    width: 142 * root.k
                    height: list.height + 6 * root.k
                    color: "#d90f162a"
                    Column {
                        id: list
                        y: 3 * root.k
                        width: parent.width
                        Repeater {
                            model: [root.runningOf(info.it) ? "Resume" : "Start", "Options"]
                            Rectangle {
                                id: entry
                                required property string modelData
                                required property int index
                                readonly property bool focused: root.mode === "info" && root.isel === index
                                width: parent.width
                                height: 22 * root.k
                                color: focused ? "#3f6fc8" : "transparent"
                                border.color: focused ? "#a8dcfb" : "transparent"
                                border.width: Math.max(1, root.k)
                                Text {
                                    x: 8 * root.k
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: entry.modelData
                                    color: "white"
                                    font.family: "Noto Sans"
                                    font.pixelSize: 11 * root.k
                                }
                                TapHandler {
                                    onTapped: {
                                        root.mode = "info";
                                        root.isel = entry.index;
                                        root.press("a");
                                    }
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    x: 142 * root.k + page.gap * 2.5
                    width: parent.width - x
                    height: parent.height
                    clip: true
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#1d5fd2" }
                        GradientStop { position: 1; color: "#0c45b6" }
                    }
                    Image {
                        anchors.fill: parent
                        visible: info.art !== ""
                        source: info.art
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: Math.round(parent.width)
                        asynchronous: true
                    }
                    Image {
                        id: cardIcon
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: (parent.height - cap.height) / 2 - height / 2
                        width: Math.min(parent.width, parent.height) * 0.4
                        height: width
                        visible: source != "" && status !== Image.Error
                        source: info.art === "" ? info.it?.icon ?? "" : ""
                        sourceSize: Qt.size(128, 128)
                        asynchronous: true
                    }
                    Text {
                        anchors.centerIn: cardIcon
                        visible: info.art === "" && !cardIcon.visible
                        text: (info.it?.name ?? "?").charAt(0).toUpperCase()
                        color: "white"
                        font.family: "Noto Sans"
                        font.weight: Font.Light
                        font.pixelSize: cardIcon.height * 0.8
                    }
                    Rectangle {
                        id: cap
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 36 * root.k
                        color: "#e604071a"
                        Column {
                            x: 8 * root.k
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 16 * root.k
                            Text {
                                width: parent.width
                                text: root.lastPlayed(info.it)
                                elide: Text.ElideRight
                                color: "white"
                                font.family: "Noto Sans"
                                font.pixelSize: 12 * root.k
                                font.weight: Font.DemiBold
                            }
                            Text {
                                width: parent.width
                                text: info.it?.kind === "steam" ? "Steam" : info.it?.appId ?? ""
                                elide: Text.ElideRight
                                color: "#b8c6dc"
                                font.family: "Noto Sans"
                                font.pixelSize: 10 * root.k
                            }
                        }
                    }
                }
            }
        }

        Library {
            id: library
            anchors.fill: parent
            k: root.k
            kx: root.kx
            ky: root.ky
            folder: root.lfolder ? Apps.folders.find(f => f.name === root.lfolder) ?? null : null
            opacity: root.mode === "lib" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: root.dur } }
            onActivated: it => root.activate(it)
        }

        // hints
        Item {
            id: hints
            width: parent.width
            y: 395 * root.ky
            height: parent.height - y
            opacity: root.mode === "func" ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: root.dur } }
            readonly property var list: root.naming ? [["a", "Keyboard"], ["start", "Done"], ["b", "Cancel"]]
                : root.menu.length ? [["a", "Enter"], ["b", "Back"]]
                : root.mode === "lib" ? (root.lfolder ? [["a", "Start"], ["b", "Back"], ["start", "Options"]]
                    : library.side ? [["a", "Open"], ["b", "Back"], ["l1", ""], ["r1", "Games / Apps"]]
                    : [["a", "Start"], ["b", "Back"], ["l1", ""], ["r1", "Games / Apps"], ["start", "Options"]])
                : root.mode === "info" ? [["a", "Enter"], ["b", "Back"], ["start", "Options"]]
                : [["a", root.cur?.kind === "library" || root.cur?.kind === "folder" ? "Open" : root.runningOf(root.cur) ? "Resume" : "Start"], ["start", "Options"]]

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "#d9030619" }
                    GradientStop { position: 1; color: "#f2020308" }
                }
            }
            Row {
                x: 40 * root.kx
                y: 11 * root.ky - height / 2
                spacing: 6 * root.k
                Repeater {
                    model: hints.list
                    Row {
                        id: hint
                        required property var modelData
                        spacing: 5 * root.k
                        Rectangle {
                            readonly property bool round: hint.modelData[0].length === 1
                            // PlayStation pads: the symbols in the circles, OPTIONS spelled out
                            readonly property bool glyph: hint.modelData[0] === "start" && !Pad.ps
                            anchors.verticalCenter: parent.verticalCenter
                            width: round ? height : glyph ? 26 * root.k : Math.max(26 * root.k, key.implicitWidth + 8 * root.k)
                            height: 17 * root.k
                            radius: round ? height / 2 : 4 * root.k
                            color: "transparent"
                            border.color: "white"
                            border.width: Math.max(1, root.k * 0.8)
                            Text {
                                id: key
                                anchors.centerIn: parent
                                visible: !parent.glyph
                                text: Pad.label(hint.modelData[0]).toUpperCase()
                                color: "white"
                                font.family: "Noto Sans"
                                font.pixelSize: 9.5 * root.k
                            }
                            Glyph {
                                anchors.centerIn: parent
                                visible: parent.glyph
                                width: 13 * root.k
                                height: width
                                name: "menu"
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: hint.modelData[1]
                            color: "white"
                            font.family: "Noto Sans"
                            font.pixelSize: 12.5 * root.k
                            rightPadding: hint.modelData[1] ? 12 * root.k : 0
                        }
                    }
                }
            }
        }

        // options panel from the right
        Rectangle {
            anchors.fill: parent
            color: "#5c000a2a"
            opacity: root.menu.length ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: root.dur } }
            TapHandler { onTapped: root.closeMenu() }
        }
        Rectangle {
            id: panel
            width: Math.max(280 * root.k, ui.width * 0.35)
            height: parent.height
            x: root.menu.length ? ui.width - width : ui.width
            visible: x < ui.width
            color: "#f2000510"
            Behavior on x { NumberAnimation { duration: root.dur; easing.type: Easing.OutCubic } }

            Text {
                x: 14 * root.k
                y: 80 * root.ky
                width: parent.width - 28 * root.k
                text: root.menuTitle
                elide: Text.ElideRight
                color: "#9fb4d8"
                font.family: "Noto Sans"
                font.pixelSize: 12 * root.k
            }
            Column {
                x: 4 * root.k
                y: 104 * root.ky
                width: parent.width - 30 * root.k
                Repeater {
                    model: root.menu
                    Rectangle {
                        id: entry
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: 31 * root.k
                        color: "transparent"
                        border.color: root.msel === index ? "#f0f6ff" : "transparent"
                        border.width: Math.max(2, 1.4 * root.k)
                        Text {
                            x: 10 * root.k
                            anchors.verticalCenter: parent.verticalCenter
                            text: entry.modelData.label
                            color: "white"
                            font.family: "Noto Sans"
                            font.pixelSize: 13.5 * root.k
                        }
                        TapHandler {
                            onTapped: {
                                root.msel = entry.index;
                                root.press("a");
                            }
                        }
                    }
                }
            }
        }

        // new folder name, typed on the shared keyboard
        Rectangle {
            visible: root.naming
            anchors.horizontalCenter: parent.horizontalCenter
            y: 60 * root.ky
            width: 420 * root.k
            height: 110 * root.k
            color: "#f2061c5c"
            border.color: "#668fb8ff"
            border.width: 1
            Text {
                x: 16 * root.k
                y: 14 * root.k
                text: "New folder"
                color: "white"
                font.family: "Noto Sans"
                font.pixelSize: 15 * root.k
            }
            Rectangle {
                x: 16 * root.k
                y: 48 * root.k
                width: parent.width - 32 * root.k
                height: 38 * root.k
                color: "#22ffffff"
                border.color: "#f0f6ff"
                border.width: Math.max(2, 1.4 * root.k)
                TextInput {
                    id: nameInput
                    anchors.fill: parent
                    anchors.margins: 10 * root.k
                    verticalAlignment: TextInput.AlignVCenter
                    color: "white"
                    font.family: "Noto Sans"
                    font.pixelSize: 15 * root.k
                    maximumLength: 40
                    onAccepted: root.finishNaming(true)
                    Keys.onEscapePressed: root.finishNaming(false)
                }
                TapHandler { onTapped: Session.keyboard = true }
            }
        }
    }
}
