import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import GlueHandheld

// The home screen: top bar, the row of games and apps, the open apps at the bottom.
PanelWindow {
    id: home

    readonly property real u: Math.min(width / 1280, height / 800)
    readonly property real side: 56 * u
    readonly property real baseW: 146 * u
    readonly property real focusW: 182 * u

    property string zone: "row"         // row top recent dock
    property int topIdx: 1
    property int dockIdx: 0
    property int recentIdx: 0
    readonly property int recentSel: Math.max(0, Math.min(recentIdx, Apps.top.length - 1))
    readonly property var recentApp: Apps.top[recentSel] ?? null
    readonly property int dockSel: Math.max(0, Math.min(dockIdx, Windows.count - 1))
    readonly property var dockWin: Windows.list[dockSel] ?? null

    readonly property var library: ({ id: "library", kind: "library", name: "Library", art: ({}) })
    // pins, folders and recents, topped up with the Steam games (or apps) not already there
    readonly property var live: {
        const seen = new Set(Apps.homeRow.map(a => a.id).concat(...Apps.folders.map(f => f.apps.map(a => a.id))));
        const fill = (Apps.games.length ? Apps.games : Apps.starter.length ? Apps.starter : Apps.desktop).filter(a => !seen.has(a.id));
        return Apps.homeRow.concat(fill).slice(0, 24).concat([library]);
    }
    property var items: []
    property string focusId: ""
    readonly property var cur: items[row.currentIndex] ?? null
    readonly property var curWin: Apps.running(cur)
    property string starting: ""

    readonly property var topButtons: [
        { icon: "sliders", text: "Quick menu", run: () => Session.quickMenu = true },
        { icon: "settings", text: "Settings", run: () => Session.openSettings("") },
        { icon: "power", text: "Power", run: () => Session.openSettings("power") }
    ]

    visible: Session.homeShown || stage.opacity > 0
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-home"
    // the on-screen keyboard types into the focused surface
    WlrLayershell.keyboardFocus: prompt.open ? WlrKeyboardFocus.Exclusive : Session.front === "home" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // keep the row still while an app starts or the home is away; then only rebuild on real changes
    function sync() {
        if (Session.launching || !Session.homeShown)
            return;
        const key = l => l.map(a => a.id + (a.apps ? a.apps.map(x => x.id).join() : "") + (a.art?.portrait || "")).join("|");
        if (key(live) === key(items))
            return;
        items = live;
        Qt.callLater(() => {
            const i = items.findIndex(a => a.id === focusId);
            row.currentIndex = i >= 0 ? i : Math.min(row.currentIndex, items.length - 1);
            row.positionViewAtIndex(row.currentIndex, ListView.Beginning);
        });
    }
    onLiveChanged: sync()
    Component.onCompleted: sync()
    Connections {
        target: Session
        function onLaunchingChanged() {
            if (!Session.launching)
                home.starting = "";
            home.sync();
        }
        function onHomeShownChanged() {
            if (!Session.homeShown)
                return;
            menu.open = folder.open = browser.open = false;
            if (prompt.open)
                prompt.close();
            home.zone = "row";
            home.recentIdx = 0;
            home.sync();
        }
    }
    Connections {
        target: Windows
        function onCountChanged() {
            if (!Windows.count && home.zone === "dock")
                home.zone = "row";
        }
    }
    Connections {
        target: Apps
        function onTopChanged() {
            if (!Apps.top.length && home.zone === "recent")
                home.zone = "row";
        }
    }

    function step(n) {
        row.currentIndex = Math.max(0, Math.min(items.length - 1, row.currentIndex + n));
        focusId = cur?.id ?? "";
    }
    function activate(a) {
        if (!a)
            return;
        if (a.kind === "library")
            browser.show(Apps.games.length ? 0 : 1);
        else if (a.kind === "folder")
            openFolder(a.name);
        else {
            if (!Apps.running(a))
                starting = a.id;
            Apps.launch(a);
        }
    }
    function openFolder(name) {
        folder.name = name;
        folder.show(0);
    }
    function uniqueFolder(base) {
        const names = (Settings.data.folders || []).map(f => f.name);
        for (let n = 1; ; n++)
            if (names.indexOf(base + " " + n) < 0)
                return base + " " + n;
    }
    function folderTaken(n) {
        return (Settings.data.folders || []).some(f => f.name === n);
    }

    // options for an app; inFolder: the folder it was opened from
    function options(a, inFolder) {
        if (!a || a.kind === "library")
            return;
        if (a.kind === "folder") {
            menu.show(a.name, [
                { text: "Open", run: () => openFolder(a.name) },
                { text: "Rename folder", run: () => renameFolder(a.name) },
                { text: "Delete folder", run: () => Apps.deleteFolder(a.name) }
            ]);
            return;
        }
        const w = Apps.running(a);
        const list = [{ text: w ? "Resume" : a.kind === "steam" ? "Play" : "Open", run: () => activate(a) }];
        list.push(Apps.isPinned(a.id) ? { text: "Unpin from Home", run: () => Apps.unpin(a.id) } : { text: "Pin to Home", run: () => Apps.pin(a.id) });
        list.push({ text: "Add to folder", run: () => pickFolder(a, inFolder) });
        if (inFolder)
            list.push({ text: "Remove from folder", run: () => Apps.removeFromFolder(inFolder, a.id) });
        if ((Settings.data.recents || []).indexOf(a.id) >= 0)
            list.push({ text: "Remove from recents", run: () => Apps.forget(a.id) });
        if (w)
            list.push({ text: "Close", run: () => Windows.close(w) });
        if (inFolder) {
            list.push({ text: "Rename folder", run: () => renameFolder(inFolder) });
            list.push({ text: "Delete folder", run: () => Apps.deleteFolder(inFolder) });
        }
        menu.show(a.name, list);
    }
    function pickFolder(a, except) {
        const list = (Settings.data.folders || []).filter(f => f.name !== except).map(f => ({ text: f.name, run: () => Apps.addToFolder(f.name, a.id) }));
        list.push({ text: "New folder…", run: () => prompt.show("New folder for " + a.name, uniqueFolder("Folder"), n => {
            if (folderTaken(n))
                return "There is already a folder called " + n;
            Apps.addToFolder(n, a.id);
            return "";
        }) });
        menu.show("Add to folder", list);
    }
    function renameFolder(name) {
        prompt.show("Rename folder", name, n => {
            if (n !== name && folderTaken(n))
                return "There is already a folder called " + n;
            Apps.renameFolder(name, n);
            if (folder.name === name)
                folder.name = n;
            return "";
        });
    }
    function windowOptions(w) {
        menu.show(dockTitle(w), [
            { text: "Switch to", run: () => Session.switchTo(w) },
            { text: "Close", run: () => Windows.close(w) }
        ]);
    }
    function dockTitle(w) {
        const a = Apps.all.find(x => x.appId.toLowerCase() === (w.appId || "").toLowerCase());
        return a ? a.name : w.title || w.appId || "App";
    }

    function nav(d) {
        if (prompt.open)
            return;
        if (menu.open)
            return menu.nav(d);
        if (folder.open)
            return folder.nav(d);
        if (browser.open)
            return browser.nav(d);
        if (zone === "row") {
            if (d === "left" || d === "right")
                step(d === "left" ? -1 : 1);
            else if (d === "up")
                zone = "top";
            else if (d === "down" && Apps.top.length)
                zone = "recent";
            else if (d === "down" && Windows.count)
                zone = "dock";
        } else if (zone === "recent") {
            if (d === "left" || d === "right")
                recentIdx = Math.max(0, Math.min(Apps.top.length - 1, recentSel + (d === "left" ? -1 : 1)));
            else if (d === "up")
                zone = "row";
            else if (d === "down" && Windows.count)
                zone = "dock";
        } else if (zone === "top") {
            if (d === "left" || d === "right")
                topIdx = Math.max(0, Math.min(topButtons.length - 1, topIdx + (d === "left" ? -1 : 1)));
            else if (d === "down")
                zone = "row";
        } else {
            if (d === "left" || d === "right")
                dockIdx = Math.max(0, Math.min(Windows.count - 1, dockSel + (d === "left" ? -1 : 1)));
            else if (d === "up")
                zone = Apps.top.length ? "recent" : "row";
        }
    }
    function press(b) {
        if (prompt.open)
            return prompt.press(b);
        if (menu.open)
            return menu.press(b);
        if (folder.open)
            return folder.press(b);
        if (browser.open)
            return browser.press(b);
        if (zone === "row") {
            if (b === "a")
                activate(cur);
            else if (b === "start")
                options(cur);
            else if (b === "y")
                activate(library);
        } else if (zone === "recent") {
            if (b === "a")
                activate(recentApp);
            else if (b === "start")
                options(recentApp);
            else if (b === "b")
                zone = "row";
        } else if (zone === "top") {
            if (b === "a")
                topButtons[topIdx].run();
            else if (b === "b")
                zone = "row";
        } else {
            if (b === "a")
                Session.switchTo(dockWin);
            else if (b === "x")
                Windows.close(dockWin);
            else if (b === "b")
                zone = "row";
        }
    }

    Connections {
        target: Pad
        enabled: Pad.front === "home"
        function onNav(d) { home.nav(d); }
        function onPressed(b) { home.press(b); }
    }

    readonly property var hints: prompt.open ? [["a", "Done"], ["b", "Cancel"], ["y", "Keyboard"]]
        : menu.open ? [["a", "Select"], ["b", "Back"]]
        : folder.open ? [["a", "Open"], ["start", "Options"], ["b", "Back"]]
        : browser.open ? (browser.atTabs ? [["a", "Select"], ["lr", "Tabs"], ["b", "Back"]] : [["a", "Open"], ["start", "Options"], ["lr", "Tabs"], ["b", "Back"]])
        : zone === "top" ? [["a", "Select"], ["b", "Back"]]
        : zone === "dock" ? [["a", "Switch"], ["x", "Close"], ["b", "Back"]]
        : zone === "recent" ? [["a", Apps.running(recentApp) ? "Resume" : recentApp?.kind === "steam" ? "Play" : "Open"], ["start", "Options"], ["b", "Back"]]
        : cur?.kind === "library" ? [["a", "Open"]]
        : [["a", playLabel], ["start", "Options"], ["y", "Library"]]
    readonly property string playLabel: !cur ? "" : starting === cur.id ? "Starting…" : curWin ? "Resume"
        : cur.kind === "steam" ? "Play" : cur.kind === "library" ? "Open library" : cur.kind === "folder" ? "Open folder" : "Open"

    Item {
        id: stage
        anchors.fill: parent
        focus: true
        opacity: Session.homeShown ? 1 : 0
        scale: Session.homeShown ? 1 : 1.03
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Keys.onPressed: e => e.accepted = Pad.key(e)

        // our own background: deep ink with two soft glows, drawn once
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "#151a2c" }
                GradientStop { position: 0.55; color: "#0b0d15" }
                GradientStop { position: 1; color: "#08090d" }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: home.width * 0.82; centerY: home.height * 0.05
                    centerRadius: home.width * 0.6
                    focalX: centerX; focalY: centerY
                    GradientStop { position: 0; color: "#552f4d9a" }
                    GradientStop { position: 1; color: "#002f4d9a" }
                }
                PathRectangle { width: home.width; height: home.height }
            }
            ShapePath {
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: home.width * 0.08; centerY: home.height * 1.0
                    centerRadius: home.width * 0.55
                    focalX: centerX; focalY: centerY
                    GradientStop { position: 0; color: "#40743a8c" }
                    GradientStop { position: 1; color: "#00743a8c" }
                }
                PathRectangle { width: home.width; height: home.height }
            }
        }
        Image {
            readonly property string wp: Settings.data.wallpaper
            anchors.fill: parent
            visible: status === Image.Ready
            source: wp ? (wp.startsWith("/") ? "file://" + wp : wp) : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(home.width, home.height)
            asynchronous: true
        }

        // the focused game's hero art, crossfaded, unless a wallpaper was chosen; waits so a fast scroll loads nothing
        Item {
            id: hero
            anchors.fill: parent
            property string want: !Settings.data.wallpaper && home.cur?.kind === "steam" && home.cur.art.hero ? "file://" + home.cur.art.hero : ""
            property bool flip: false
            onWantChanged: heroWait.restart()
            Timer {
                id: heroWait
                interval: 180
                onTriggered: {
                    if ((hero.flip ? h1 : h0).source.toString() === hero.want)
                        return;
                    hero.flip = !hero.flip;
                    (hero.flip ? h1 : h0).source = hero.want;
                }
            }
            Image {
                id: h0
                anchors.fill: parent
                opacity: !hero.flip && source != "" && status === Image.Ready ? 1 : 0
                visible: opacity > 0
                fillMode: Image.PreserveAspectCrop
                sourceSize.height: home.height
                asynchronous: true
                Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }
            }
            Image {
                id: h1
                anchors.fill: parent
                opacity: hero.flip && source != "" && status === Image.Ready ? 1 : 0
                visible: opacity > 0
                fillMode: Image.PreserveAspectCrop
                sourceSize.height: home.height
                asynchronous: true
                Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "#8c000000" }
                GradientStop { position: 0.2; color: "#33000000" }
                GradientStop { position: 0.55; color: "#66000000" }
                GradientStop { position: 1; color: "#e6000000" }
            }
        }
        Rectangle {
            width: parent.width * 0.6
            height: parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#80000000" }
                GradientStop { position: 1; color: "#00000000" }
            }
        }

        // top bar
        Item {
            id: top
            width: parent.width
            height: 76 * home.u

            Row {
                x: home.side
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14 * home.u
                Text {
                    id: clock
                    text: Sys.time
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 26 * home.u
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.baseline: clock.baseline
                    text: Qt.formatDate(Sys.now, "dddd, d MMMM")
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pixelSize: 16 * home.u
                }
            }

            Row {
                anchors { right: parent.right; rightMargin: home.side - 8 * home.u; verticalCenter: parent.verticalCenter }
                spacing: 22 * home.u

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 16 * home.u
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22 * home.u
                        height: width
                        name: "wifi"
                        lit: Sys.wifi ? 1 + Math.ceil(Sys.wifiSignal / 34) : Sys.online ? 4 : 1
                    }
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22 * home.u
                        height: width
                        name: Sys.muted ? "muted" : "volume"
                        lit: Sys.muted ? 9 : 1 + Math.ceil(Sys.volume * 2)
                    }
                    Row {
                        visible: Sys.hasBattery
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6 * home.u
                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 26 * home.u
                            height: 13 * home.u
                            Rectangle {
                                width: parent.width - 3 * home.u
                                height: parent.height
                                radius: 3 * home.u
                                color: "transparent"
                                border.color: Theme.text
                                border.width: 1.5 * home.u
                                Rectangle {
                                    x: 2.5 * home.u
                                    y: 2.5 * home.u
                                    height: parent.height - 5 * home.u
                                    width: Math.max(1, (parent.width - 5 * home.u) * Sys.battery / 100)
                                    radius: 1.5 * home.u
                                    color: Sys.charging ? "#7be3a0" : Sys.battery <= 15 ? "#ff7a7a" : Theme.text
                                }
                            }
                            Rectangle {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                width: 2 * home.u
                                height: 5 * home.u
                                radius: 1
                                color: Theme.text
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sys.battery + "%"
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: 15 * home.u
                        }
                    }
                    TapHandler { onTapped: Session.quickMenu = true }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 26 * home.u
                    color: "#40ffffff"
                }

                Row {
                    spacing: 10 * home.u
                    Repeater {
                        model: home.topButtons
                        Item {
                            id: tb
                            required property var modelData
                            required property int index
                            readonly property bool cur: home.zone === "top" && home.topIdx === index && !menu.open
                            width: 46 * home.u
                            height: 46 * home.u
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: tb.cur ? "white" : "#1fffffff"
                                scale: tb.cur ? 1.08 : 1
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on scale { NumberAnimation { duration: 120 } }
                                Icon {
                                    anchors.centerIn: parent
                                    width: 24 * home.u
                                    height: width
                                    name: tb.modelData.icon
                                    color: tb.cur ? "#0d1017" : "white"
                                    stroke: 1.9
                                }
                            }
                            Text {
                                anchors { top: parent.bottom; topMargin: 10 * home.u; horizontalCenter: parent.horizontalCenter }
                                visible: tb.cur
                                text: tb.modelData.text
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: 14 * home.u
                                font.weight: Font.Medium
                            }
                            TapHandler {
                                onTapped: {
                                    home.topIdx = tb.index;
                                    tb.modelData.run();
                                }
                            }
                        }
                    }
                }
            }
        }

        // the home row
        ListView {
            id: row
            y: 112 * home.u
            width: parent.width
            height: home.focusW * 1.5 + 24 * home.u
            orientation: ListView.Horizontal
            spacing: 16 * home.u
            model: home.items
            preferredHighlightBegin: home.side
            preferredHighlightEnd: home.side + home.focusW
            highlightRangeMode: ListView.StrictlyEnforceRange
            highlightMoveDuration: 240
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 2 * home.focusW
            onMovementEnded: home.focusId = home.cur?.id ?? ""

            delegate: Item {
                id: slot
                required property var modelData
                required property int index
                readonly property bool cur: ListView.isCurrentItem
                width: cur ? home.focusW : home.baseW
                height: row.height
                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Tile {
                    width: parent.width
                    height: width * 1.5
                    app: slot.modelData
                    focused: slot.cur && home.zone === "row" && !menu.open
                    running: !!Apps.running(slot.modelData)
                    pinned: Apps.isPinned(slot.modelData.id)
                    opacity: slot.cur || home.zone !== "row" ? 1 : 0.82
                    Behavior on opacity { NumberAnimation { duration: Theme.duration } }
                }
                TapHandler {
                    onTapped: {
                        home.zone = "row";
                        if (slot.cur) {
                            home.activate(slot.modelData);
                        } else {
                            row.currentIndex = slot.index;
                            home.focusId = slot.modelData.id;
                        }
                    }
                    onLongPressed: {
                        home.zone = "row";
                        row.currentIndex = slot.index;
                        home.focusId = slot.modelData.id;
                        home.options(slot.modelData);
                    }
                }
            }
        }

        // what the focused card is, and the big button
        Column {
            id: info
            x: home.side
            y: row.y + home.focusW * 1.5 + 30 * home.u
            spacing: 6 * home.u
            Text {
                text: home.cur?.name ?? ""
                width: home.width - 2 * home.side
                elide: Text.ElideRight
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 34 * home.u
                font.weight: Font.DemiBold
            }
            Text {
                text: {
                    const a = home.cur;
                    if (!a)
                        return "";
                    if (a.kind === "library")
                        return Apps.games.length + " games, " + Apps.desktop.length + " apps";
                    if (a.kind === "folder")
                        return "Folder, " + a.apps.length + (a.apps.length === 1 ? " item" : " items");
                    const parts = [home.curWin ? "Running" : a.kind === "steam" ? "Steam game" : "App"];
                    if (!home.curWin && a.lastPlayed)
                        parts.push("last played " + Qt.formatDate(new Date(a.lastPlayed * 1000), "d MMM yyyy"));
                    if (Apps.isPinned(a.id))
                        parts.push("pinned");
                    return parts.join(" · ");
                }
                color: Theme.subtext
                font.family: Theme.font
                font.pixelSize: 16 * home.u
            }
            Item { width: 1; height: 14 * home.u }
            Rectangle {
                id: play
                width: playRow.implicitWidth + 44 * home.u
                height: 52 * home.u
                radius: height / 2
                color: Theme.accent
                opacity: home.zone === "row" ? 1 : 0.55
                Behavior on opacity { NumberAnimation { duration: Theme.duration } }
                Row {
                    id: playRow
                    anchors.centerIn: parent
                    spacing: 12 * home.u
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26 * home.u
                        height: width
                        radius: width / 2
                        color: Theme.accentText
                        Text {
                            anchors.centerIn: parent
                            text: Pad.label("A")
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 13 * home.u
                            font.weight: Font.Bold
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: home.playLabel
                        color: Theme.accentText
                        font.family: Theme.font
                        font.pixelSize: 19 * home.u
                        font.weight: Font.DemiBold
                    }
                }
                TapHandler { onTapped: home.activate(home.cur) }
            }
        }

        // the ten last used, newest first
        Column {
            x: home.side
            anchors { bottom: dock.top; bottomMargin: 18 * home.u }
            visible: Apps.top.length > 0
            spacing: 10 * home.u
            Text {
                text: home.zone === "recent" && home.recentApp ? "Recent  ·  " + home.recentApp.name : "Recent"
                color: home.zone === "recent" ? Theme.text : Theme.subtext
                font.family: Theme.font
                font.pixelSize: 15 * home.u
                font.weight: Font.Medium
            }
            Row {
                spacing: 12 * home.u
                Repeater {
                    model: Apps.top
                    Tile {
                        id: rt
                        required property var modelData
                        required property int index
                        width: 64 * home.u
                        height: width
                        app: modelData
                        label: false
                        focused: home.zone === "recent" && home.recentSel === index && !menu.open
                        running: !!Apps.running(modelData)
                        scale: focused ? 1.1 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
                        TapHandler {
                            onTapped: {
                                home.zone = "recent";
                                home.recentIdx = rt.index;
                                home.activate(rt.modelData);
                            }
                            onLongPressed: {
                                home.zone = "recent";
                                home.recentIdx = rt.index;
                                home.options(rt.modelData);
                            }
                        }
                    }
                }
            }
        }

        // the open apps
        Rectangle {
            id: dock
            anchors.bottom: parent.bottom
            width: parent.width
            height: 80 * home.u
            color: "#a60a0d13"
            Rectangle { width: parent.width; height: 1; color: "#14ffffff" }

            ListView {
                id: dockList
                x: home.side - 12 * home.u
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - hintRow.width - 2 * home.side
                height: 56 * home.u
                orientation: ListView.Horizontal
                spacing: 10 * home.u
                clip: true
                model: Windows.list
                currentIndex: home.dockSel
                highlightMoveDuration: 160
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: chip
                    required property var modelData
                    required property int index
                    readonly property bool active: modelData === Windows.active
                    readonly property bool cur: home.zone === "dock" && index === home.dockSel && !menu.open
                    width: chipRow.implicitWidth + 28 * home.u
                    height: dockList.height
                    radius: 16 * home.u
                    color: cur ? "white" : active ? "#29ffffff" : "#12ffffff"
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Row {
                        id: chipRow
                        x: 10 * home.u
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12 * home.u
                        Tile {
                            id: chipTile
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36 * home.u
                            height: width
                            window: chip.modelData
                            label: false
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: chipTile.a?.name ?? ""
                                width: Math.min(implicitWidth, 190 * home.u)
                                elide: Text.ElideRight
                                color: chip.cur ? "#0d1017" : Theme.text
                                font.family: Theme.font
                                font.pixelSize: 15 * home.u
                                font.weight: Font.Medium
                            }
                            Text {
                                visible: chip.active
                                text: "Last used"
                                color: chip.cur ? "#990d1017" : Theme.subtext
                                font.family: Theme.font
                                font.pixelSize: 12 * home.u
                            }
                        }
                    }
                    Rectangle {
                        visible: chip.active
                        anchors { bottom: parent.bottom; bottomMargin: 4 * home.u; horizontalCenter: parent.horizontalCenter }
                        width: 18 * home.u
                        height: 3 * home.u
                        radius: height / 2
                        color: chip.cur ? "#0d1017" : Theme.accent
                    }
                    TapHandler {
                        onTapped: Session.switchTo(chip.modelData)
                        onLongPressed: {
                            home.zone = "dock";
                            home.dockIdx = chip.index;
                            home.windowOptions(chip.modelData);
                        }
                    }
                }
            }
            Text {
                x: home.side
                anchors.verticalCenter: parent.verticalCenter
                visible: Windows.count === 0
                text: Session.launching ? "Starting…" : "No apps open"
                color: Theme.subtext
                font.family: Theme.font
                font.pixelSize: 15 * home.u
            }
        }

        Browser {
            id: browser
            u: home.u
            full: true
            title: "Library"
            active: !folder.open && !menu.open && !prompt.open
            tabs: [{ name: "Games", apps: Apps.games }, { name: "Apps", apps: Apps.desktop.slice().sort((a, b) => a.name.localeCompare(b.name)) }, { name: "All", apps: Apps.all }]
            onLaunch: a => home.activate(a)
            onOptions: a => home.options(a)
        }
        Browser {
            id: folder
            property string name
            readonly property var live: Apps.folders.find(f => f.name === name) ?? null
            u: home.u
            full: false
            title: name
            active: !menu.open && !prompt.open
            tabs: [{ name: name, apps: live ? live.apps : [] }]
            onLaunch: a => home.activate(a)
            onOptions: a => home.options(a, name)
            // emptied or deleted
            onLiveChanged: if (!live && !prompt.open) open = false
        }
        Menu {
            id: menu
            u: home.u
        }
        Prompt {
            id: prompt
            u: home.u
            onOpenChanged: if (!open) stage.forceActiveFocus()
        }

        Row {
            id: hintRow
            visible: !Session.keyboard
            z: 10
            anchors { right: parent.right; rightMargin: home.side - 12 * home.u; bottom: parent.bottom; bottomMargin: 27 * home.u }
            spacing: 22 * home.u
            Repeater {
                model: home.hints
                Hint {
                    required property var modelData
                    u: home.u
                    key: modelData[0]
                    text: modelData[1]
                    onTapped: home.press(modelData[0] === "lr" ? "r1" : modelData[0])
                }
            }
        }
    }
}
