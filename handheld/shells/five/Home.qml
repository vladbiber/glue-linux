import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import GlueHandheld

// The home screen: Games | Media, a row of tiles over the focused game's art,
// its logo with Play and options, and the Library grid behind the last tile.
PanelWindow {
    id: home
    // laid out on a 1600x900 grid; on 16:10 the extra height goes under the row
    readonly property real s: Math.min(width / 1600, height / 900)
    readonly property real bottom: height - 900 * s

    property int tab: 0             // 0 Games, 1 Media
    property int sel: 0
    property string zone: "row"     // top row detail library
    property bool lib: false        // the Library is open; zone is "library", or "top" on its icons
    property int topSel: 0          // Games Media search settings user
    property int detailSel: 0       // Play, options
    property string folderName: ""  // the Library shows this folder when set
    property int libSel: 0
    property bool searchFocus: false
    property bool searching: false
    property string lastId: ""
    property string launchedId: ""
    property var heroApp: null
    property bool subMenu: false
    property string menuAt: ""      // where the open menu hangs: detail top library

    readonly property var libraryTile: ({ id: "five:library", kind: "library", name: "Library", art: ({}) })
    readonly property var appsByUse: uniq(Apps.top.concat(Apps.all).filter(a => a.kind === "app"))
    readonly property var items: (tab ? appsByUse : uniq(Apps.top.concat(Apps.pinned, Apps.folders, Apps.games))).slice(0, 24).concat([libraryTile])
    readonly property var cur: items[Math.min(sel, items.length - 1)] ?? null
    readonly property var folderObj: Apps.folders.find(f => f.name === folderName) ?? null
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var libItems: (folderName ? (folderObj?.apps ?? []) : Apps.all).filter(a => !query || a.name.toLowerCase().indexOf(query) >= 0)
    readonly property var libCur: libItems[Math.min(libSel, libItems.length - 1)] ?? null
    readonly property string userName: Quickshell.env("USER") || "Player"

    visible: Session.homeShown
    anchors { left: true; right: true; top: true; bottom: true }
    color: "#05070d"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-home"
    // the on-screen keyboard types into the search box only while we hold the keyboard
    WlrLayershell.keyboardFocus: searching ? WlrKeyboardFocus.Exclusive : Session.front === "home" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    function uniq(list) {
        const seen = {};
        return list.filter(a => !seen[a.id] && (seen[a.id] = true));
    }
    function played(a) {
        if (!a?.lastPlayed)
            return "Not yet";
        const days = Math.floor((Date.now() / 1000 - a.lastPlayed) / 86400);
        return days < 1 ? "Today" : days < 2 ? "Yesterday" : Qt.formatDate(new Date(a.lastPlayed * 1000), "d MMM yyyy");
    }
    function clamp(v, lo, hi) {
        return Math.max(lo, Math.min(hi, v));
    }

    onItemsChanged: {
        const i = items.findIndex(a => a.id === lastId);
        sel = i >= 0 ? i : clamp(sel, 0, items.length - 1);
    }
    // only a move by the user pins the selection; a late Steam scan must not
    onSelChanged: lastId = items[sel]?.id ?? ""
    onCurChanged: heroTimer.restart()
    onVisibleChanged: {
        closeMenu();
        if (visible)
            heroApp = cur;
        else
            zone = "row", folderName = "", lib = false;
    }
    onLibItemsChanged: {
        libSel = clamp(libSel, 0, libItems.length - 1);
        if (!libItems.length)
            searchFocus = true;
    }
    // no decode while the pad scrolls past tiles
    Timer {
        id: heroTimer
        interval: 160
        onTriggered: home.heroApp = home.cur
    }
    Connections {
        target: Apps
        function onLaunched(app, running) { home.launchedId = app.id; }
    }
    Connections {
        target: Session
        function onKeyboardChanged() {
            if (!Session.keyboard && home.searching)
                home.stopSearch();
        }
    }

    function setTab(t) {
        zone = "row";
        lib = false;
        if (t === tab)
            return;
        tab = t;
        sel = 0;
        lastId = "";
    }
    function open(a) {
        if (!a)
            return;
        if (a.kind === "library")
            openLibrary("");
        else if (a.kind === "folder")
            openLibrary(a.name);
        else
            Apps.launch(a);
    }
    function openLibrary(folder) {
        folderName = folder;
        search.text = "";
        libSel = 0;
        searchFocus = !libItems.length;
        zone = "library";
        lib = true;
    }
    function startSearch() {
        if (!lib)
            openLibrary("");
        zone = "library";
        searchFocus = true;
        searching = true;
        search.forceActiveFocus();
        Session.keyboard = true;
    }
    function stopSearch() {
        searching = false;
        keys.forceActiveFocus();
        if (libItems.length)
            searchFocus = false;
    }

    function closeMenu() {
        menu.items = [];
        subMenu = false;
    }
    function openMenu(at, list) {
        menuAt = at;
        subMenu = false;
        menu.items = list;
    }
    function options(a) {
        if (!a || a.kind === "library")
            return [];
        if (a.kind === "folder")
            return [
                { label: "Open", act: () => { closeMenu(); open(a); } },
                { label: "Delete folder", act: () => { closeMenu(); Apps.deleteFolder(a.name); } }
            ];
        const w = Apps.running(a);
        const list = [Apps.isPinned(a.id)
            ? { label: "Unpin from home", act: () => { closeMenu(); Apps.unpin(a.id); } }
            : { label: "Pin to home", act: () => { closeMenu(); Apps.pin(a.id); } },
            { label: "Add to folder", act: () => { subMenu = true; menu.items = folderPick(a); } }];
        if (zone === "library" && folderName)
            list.push({ label: "Remove from " + folderName, act: () => { closeMenu(); Apps.removeFromFolder(folderName, a.id); } });
        if (Settings.data.recents.indexOf(a.id) >= 0)
            list.push({ label: "Remove from recents", act: () => { closeMenu(); Apps.forget(a.id); } });
        if (w)
            list.push({ label: "Close", act: () => { closeMenu(); Windows.close(w); } });
        return list;
    }
    function folderPick(a) {
        const names = Apps.folders.map(f => f.name);
        let n = 1;
        while (names.indexOf("Folder " + n) >= 0)
            n++;
        return names.map(name => ({ label: name, act: () => { closeMenu(); Apps.addToFolder(name, a.id); } }))
            .concat([{ label: "New folder", act: () => { closeMenu(); Apps.addToFolder("Folder " + n, a.id); } }]);
    }
    function showOptions() {
        if (zone === "library")
            openMenu("library", options(libCur));
        else if (zone !== "top")
            openMenu("detail", options(cur));
    }
    function userMenu() {
        openMenu("top", [
            { label: "Rest mode", act: () => { closeMenu(); Sys.power("rest"); } },
            { label: "Sleep", act: () => { closeMenu(); Sys.power("suspend"); } },
            { label: "Restart", act: () => { closeMenu(); Sys.power("reboot"); } },
            { label: "Power off", act: () => { closeMenu(); Sys.power("poweroff"); } },
            { label: "Log out", act: () => { closeMenu(); Sys.power("logout"); } }
        ]);
    }

    function nav(d) {
        const h = d === "left" ? -1 : d === "right" ? 1 : 0;
        const v = d === "up" ? -1 : d === "down" ? 1 : 0;
        if (menu.open)
            return menu.move(v);
        if (zone === "top") {
            if (h)
                topSel = clamp(topSel + h, lib ? 2 : 0, 4);
            else if (v > 0)
                zone = lib ? "library" : "row";
        } else if (zone === "row") {
            if (h)
                sel = clamp(sel + h, 0, items.length - 1);
            else if (v < 0)
                topSel = tab, zone = "top";
            else if (v > 0)
                detailSel = 0, zone = "detail";
        } else if (zone === "detail") {
            if (h)
                detailSel = clamp(detailSel + h, 0, cur?.kind === "library" ? 0 : 1);
            else if (v < 0)
                zone = "row";
        } else if (zone === "library") {
            const cols = grid.cols;
            if (searchFocus) {
                if (v > 0 && libItems.length)
                    searchFocus = false;
                else if (v < 0)
                    topSel = 2, zone = "top";
            } else if (h) {
                libSel = clamp(libSel + h, 0, libItems.length - 1);
            } else if (v < 0 && libSel < cols) {
                searchFocus = true;
            } else if (v) {
                libSel = clamp(libSel + v * cols, 0, libItems.length - 1);
            }
        }
    }
    function press(b) {
        if (menu.open) {
            if (b === "a")
                menu.run();
            else if (b === "b" && subMenu)
                showOptions();
            else if (b === "b" || b === "x" || b === "start")
                closeMenu();
            return;
        }
        if (b === "a")
            activate();
        else if (b === "b")
            back();
        else if (b === "x" || b === "start")
            showOptions();
        else if (b === "y")
            startSearch();
        else if ((b === "l1" || b === "r1") && !lib)
            setTab(b === "l1" ? 0 : 1);
    }
    function activate() {
        if (zone === "top") {
            if (topSel < 2)
                setTab(topSel);
            else if (topSel === 2)
                startSearch();
            else if (topSel === 3)
                Session.openSettings("");
            else
                userMenu();
        } else if (zone === "row" || (zone === "detail" && detailSel === 0)) {
            open(cur);
        } else if (zone === "detail") {
            showOptions();
        } else if (zone === "library") {
            searchFocus ? startSearch() : open(libCur);
        }
    }
    function back() {
        if (zone === "library") {
            if (search.text)
                search.text = "";
            else
                zone = "row", folderName = "", lib = false;
        } else if (zone === "row") {
            sel = 0;
        } else {
            zone = lib ? "library" : "row";
        }
    }

    Connections {
        target: Pad
        enabled: Pad.front === "home"
        function onNav(d) { home.nav(d); }
        function onPressed(b) { home.press(b); }
    }
    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => event.accepted = Pad.key(event)
    }

    Hero {
        anchors.fill: parent
        app: home.heroApp
    }
    // keeps white text readable on bright art
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#a6000000" }
            GradientStop { position: 0.6; color: "#00000000" }
        }
    }
    Rectangle {
        width: parent.width
        height: parent.height * 0.32
        gradient: Gradient {
            GradientStop { position: 0; color: "#8c000000" }
            GradientStop { position: 1; color: "#00000000" }
        }
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: parent.height * 0.4
        gradient: Gradient {
            GradientStop { position: 0; color: "#00000000" }
            GradientStop { position: 1; color: "#99000000" }
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: home.lib
        color: "#f2070a16"
    }

    // top bar
    Row {
        x: 60 * home.s
        y: 53 * home.s - height / 2
        spacing: 40 * home.s
        visible: !home.lib
        Repeater {
            model: ["Games", "Media"]
            TopItem {
                id: tabItem
                required property string modelData
                required property int index
                focused: home.zone === "top" && home.topSel === index
                onTapped: home.setTab(index)
                implicitWidth: tabText.implicitWidth + 36 * home.s
                Text {
                    id: tabText
                    anchors.centerIn: parent
                    text: tabItem.modelData
                    color: home.tab === tabItem.index ? "white" : "#a6ffffff"
                    font.family: Theme.font
                    font.pixelSize: 28 * home.s
                    font.weight: home.tab === tabItem.index ? Font.DemiBold : Font.Normal
                }
            }
        }
    }
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 72 * home.s
        y: 53 * home.s - height / 2
        spacing: 22 * home.s
        TopItem {
            focused: home.zone === "top" && home.topSel === 2
            onTapped: home.startSearch()
            Glyph { anchors.centerIn: parent; width: 30 * home.s; height: width; name: "search" }
        }
        TopItem {
            focused: home.zone === "top" && home.topSel === 3
            onTapped: Session.openSettings("")
            Glyph { anchors.centerIn: parent; width: 30 * home.s; height: width; name: "gear" }
        }
        TopItem {
            focused: home.zone === "top" && home.topSel === 4
            onTapped: home.userMenu()
            Rectangle {
                anchors.centerIn: parent
                width: 40 * home.s
                height: width
                radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0; color: "#6b7fd7" }
                    GradientStop { position: 1; color: "#39459a" }
                }
                Text {
                    anchors.centerIn: parent
                    text: home.userName[0].toUpperCase()
                    color: "white"
                    font.family: Theme.font
                    font.pixelSize: 21 * home.s
                    font.weight: Font.DemiBold
                }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Sys.hasBattery
            leftPadding: 18 * home.s
            text: Sys.battery + "%"
            color: "#ccffffff"
            font.family: Theme.font
            font.pixelSize: 22 * home.s
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 12 * home.s
            text: Sys.time
            color: "white"
            font.family: Theme.font
            font.pixelSize: 30 * home.s
            font.weight: Font.Light
        }
    }

    // tile row: the focused tile is big at the left edge, the rest follow
    Item {
        id: row
        readonly property real big: 148 * home.s
        readonly property real small: 88 * home.s
        readonly property real pitch: 95 * home.s
        x: 140 * home.s
        y: 100 * home.s
        width: home.width - x
        height: big
        visible: !home.lib

        Repeater {
            model: home.items
            Tile {
                id: tile
                required property var modelData
                required property int index
                readonly property int d: index - home.sel
                app: modelData
                outline: d === 0 && home.zone === "row" && !menu.open
                width: d === 0 ? row.big : row.small
                height: width
                y: d === 0 ? 0 : 5 * home.s
                x: d <= 0 ? d * row.pitch : row.big + 9 * home.s + (d - 1) * row.pitch
                opacity: d < 0 ? 0 : 1
                visible: opacity > 0 && x < row.width
                Behavior on x { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: Theme.duration; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Theme.duration } }
                TapHandler {
                    onTapped: {
                        if (tile.d === 0)
                            home.open(tile.modelData);
                        home.sel = tile.index;
                        home.zone = "row";
                    }
                }
            }
        }
        DragHandler {
            target: null
            yAxis.enabled: false
            onActiveChanged: if (!active)
                home.sel = home.clamp(home.sel - Math.round(translation.x / row.pitch), 0, home.items.length - 1)
        }
        Text {
            id: title
            x: row.big + 9 * home.s
            y: 119 * home.s - height / 2
            width: home.width * 0.5
            text: home.cur?.name ?? ""
            color: "white"
            elide: Text.ElideRight
            font.family: Theme.font
            font.pixelSize: 26 * home.s
            onTextChanged: titleFade.restart()
            NumberAnimation on opacity { id: titleFade; from: 0; to: 1; duration: Theme.duration }
        }
    }

    // the focused item: logo or name, Play and options
    Item {
        id: detail
        visible: !home.lib
        x: 140 * home.s
        width: home.width * 0.5
        height: home.height

        Image {
            id: logo
            readonly property string src: home.cur?.art?.logo ? "file://" + home.cur.art.logo : ""
            x: 0
            y: home.bottom + 662 * home.s - height
            width: 560 * home.s
            height: 210 * home.s
            visible: src !== "" && status === Image.Ready
            source: src
            fillMode: Image.PreserveAspectFit
            horizontalAlignment: Image.AlignLeft
            verticalAlignment: Image.AlignBottom
            sourceSize.width: 640
            asynchronous: true
        }
        Text {
            y: home.bottom + 662 * home.s - height
            width: 640 * home.s
            visible: !logo.visible
            text: home.cur?.name ?? ""
            color: "white"
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font.family: Theme.font
            font.pixelSize: 66 * home.s
            font.weight: Font.Bold
        }
        Row {
            y: home.bottom + 716 * home.s
            spacing: 16 * home.s
            Pill {
                id: play
                width: 276 * home.s
                focused: home.zone === "detail" && home.detailSel === 0
                text: home.cur?.kind === "library" || home.cur?.kind === "folder" ? "Open"
                    : Session.launching && home.launchedId === home.cur?.id ? "Starting…"
                    : Apps.running(home.cur) ? "Resume" : "Play"
                onTapped: home.open(home.cur)
            }
            Pill {
                id: more
                width: height
                visible: home.cur?.kind !== "library"
                focused: home.zone === "detail" && home.detailSel === 1
                onTapped: {
                    home.zone = "detail";
                    home.detailSel = 1;
                    home.showOptions();
                }
                Glyph {
                    anchors.centerIn: parent
                    width: 26 * home.s
                    height: width
                    name: "dots"
                    color: more.focused ? "#0b0d17" : "white"
                }
            }
        }
    }

    // the focused game's card on the right, like the console's: art, kind, when it was last played
    ClippingRectangle {
        id: card
        readonly property var a: home.cur
        readonly property string art: a?.art?.header ? "file://" + a.art.header : a?.art?.portrait ? "file://" + a.art.portrait : ""
        readonly property bool steam: a?.kind === "steam"
        visible: !home.lib && !!a && (a.kind === "steam" || a.kind === "app")
        anchors.right: parent.right
        anchors.rightMargin: 142 * home.s
        y: home.bottom + 774 * home.s - height
        width: 360 * home.s
        height: cardCol.height
        radius: 16 * home.s
        color: "#cc12151f"

        Column {
            id: cardCol
            width: parent.width
            Item {
                width: parent.width
                height: width * 0.72
                Rectangle { anchors.fill: parent; color: "#1b1e2b"; visible: card.art === "" }
                Image {
                    anchors.fill: parent
                    visible: card.art !== ""
                    source: card.art
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 460
                    asynchronous: true
                }
                Image {
                    id: cardIcon
                    anchors.centerIn: parent
                    width: parent.height * 0.5
                    height: width
                    visible: source != "" && status !== Image.Error
                    source: card.art === "" ? card.a?.icon ?? "" : ""
                    sourceSize: Qt.size(128, 128)
                    asynchronous: true
                }
                Text {
                    anchors.centerIn: parent
                    visible: card.art === "" && !cardIcon.visible
                    text: (card.a?.name ?? "?").charAt(0).toUpperCase()
                    color: "white"
                    font.family: Theme.font
                    font.pixelSize: parent.height * 0.4
                }
            }
            Item {
                width: parent.width
                height: 74 * home.s
                Rectangle {
                    x: 22 * home.s
                    anchors.verticalCenter: parent.verticalCenter
                    width: tag.implicitWidth + 20 * home.s
                    height: 30 * home.s
                    radius: 5 * home.s
                    color: "transparent"
                    border.color: "#a6ffffff"
                    border.width: Math.max(1, 1.5 * home.s)
                    Text {
                        id: tag
                        anchors.centerIn: parent
                        text: card.steam ? "Steam Game" : "App"
                        color: "white"
                        font.family: Theme.font
                        font.pixelSize: 17 * home.s
                        font.weight: Font.DemiBold
                    }
                }
            }
            Rectangle { width: parent.width; height: Math.max(1, home.s); color: "#26ffffff" }
            Row {
                width: parent.width
                height: 96 * home.s
                Repeater {
                    model: [[card.steam ? "Last played" : "Status", Apps.running(card.a) ? (card.steam ? "Playing now" : "Open now")
                                : card.steam ? home.played(card.a) : "Ready"],
                            ["Source", card.steam ? "Steam" : "Desktop"]]
                    Column {
                        required property var modelData
                        width: parent.width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 22 * home.s
                        spacing: 4 * home.s
                        Text {
                            text: modelData[0]
                            color: "#a6ffffff"
                            font.family: Theme.font
                            font.pixelSize: 16 * home.s
                        }
                        Text {
                            text: modelData[1]
                            color: "white"
                            font.family: Theme.font
                            font.pixelSize: 22 * home.s
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }

    // Library: everything (or one folder) in a grid
    Item {
        id: library
        anchors.fill: parent
        visible: home.lib

        Text {
            id: libTitle
            x: 96 * home.s
            y: 53 * home.s - height / 2
            text: home.folderName || "Library"
            color: "white"
            font.family: Theme.font
            font.pixelSize: 30 * home.s
            font.weight: Font.DemiBold
        }
        Text {
            anchors.left: libTitle.right
            anchors.leftMargin: 16 * home.s
            anchors.baseline: libTitle.baseline
            text: home.libItems.length
            color: "#80ffffff"
            font.family: Theme.font
            font.pixelSize: 24 * home.s
        }
        Rectangle {
            id: searchBox
            x: 140 * home.s
            y: 108 * home.s
            width: 520 * home.s
            height: 52 * home.s
            radius: height / 2
            readonly property bool lit: home.searchFocus && home.zone === "library"
            color: searchBox.lit ? "#ffffff" : "#26ffffff"
            Glyph {
                x: 18 * home.s
                anchors.verticalCenter: parent.verticalCenter
                width: 24 * home.s
                height: width
                name: "search"
                color: searchBox.lit ? "#0b0d17" : "#b3ffffff"
            }
            TextInput {
                id: search
                x: 56 * home.s
                width: parent.width - 76 * home.s
                anchors.verticalCenter: parent.verticalCenter
                color: searchBox.lit ? "#0b0d17" : "white"
                font.family: Theme.font
                font.pixelSize: 22 * home.s
                clip: true
                onTextChanged: home.libSel = 0
                onAccepted: Session.keyboard = false
                Text {
                    visible: !search.text
                    text: "Search games and apps"
                    color: searchBox.lit ? "#800b0d17" : "#80ffffff"
                    font: search.font
                }
            }
            TapHandler { onTapped: home.startSearch() }
        }
        GridView {
            id: grid
            readonly property real tile: 148 * home.s
            readonly property int cols: Math.max(1, Math.floor(width / (tile + 28 * home.s)))
            x: 140 * home.s
            y: 196 * home.s
            width: home.width - 2 * x
            height: home.height - y - 64 * home.s
            clip: true
            cellWidth: width / cols
            cellHeight: tile + 64 * home.s
            model: home.libItems
            currentIndex: home.libSel
            highlightMoveDuration: Theme.duration
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                width: grid.cellWidth
                height: grid.cellHeight
                Tile {
                    x: 6 * home.s
                    y: 6 * home.s
                    width: grid.tile
                    height: width
                    app: cell.modelData
                    outline: cell.index === home.libSel && !home.searchFocus && !menu.open
                }
                Text {
                    x: 6 * home.s
                    y: grid.tile + 16 * home.s
                    width: grid.tile
                    text: cell.modelData.name
                    color: cell.index === home.libSel ? "white" : "#b3ffffff"
                    elide: Text.ElideRight
                    font.family: Theme.font
                    font.pixelSize: 18 * home.s
                }
                TapHandler {
                    onTapped: {
                        if (cell.index === home.libSel && !home.searchFocus)
                            home.open(cell.modelData);
                        home.libSel = cell.index;
                        home.searchFocus = false;
                    }
                }
            }
        }
        Text {
            x: 140 * home.s
            y: 260 * home.s
            visible: !home.libItems.length
            text: home.query ? "Nothing matches “" + search.text.trim() + "”" : "Nothing here yet"
            color: "#99ffffff"
            font.family: Theme.font
            font.pixelSize: 24 * home.s
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 72 * home.s
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 22 * home.s
            spacing: 28 * home.s
            visible: !Session.keyboard
            Hint { s: home.s; button: "A"; label: "Open" }
            Hint { s: home.s; button: "X"; label: "Options" }
            Hint { s: home.s; button: "Y"; label: "Search" }
            Hint { s: home.s; button: "B"; label: "Back" }
        }
    }

    // for the bench: qs ipc call five state
    IpcHandler {
        target: "five"
        function state(): string {
            const it = grid.currentItem;
            return JSON.stringify({ zone: home.zone, lib: home.lib, tab: home.tab, sel: home.sel, item: home.cur?.name ?? "",
                items: home.items.map(a => a.name), topSel: home.topSel, libSel: home.libSel, libCount: home.libItems.length,
                libItem: home.libCur?.name ?? "", searchFocus: home.searchFocus, menu: menu.items.map(m => m.label),
                shown: !!it && it.y >= grid.contentY - 1 && it.y + it.height <= grid.contentY + grid.height + 1,
                front: Session.front, ps: Pad.ps, hint: Pad.label("A") });
        }
    }

    Menu {
        id: menu
        s: home.s
        x: home.menuAt === "detail" ? detail.x + more.x + more.width + 18 * home.s
            : home.width - width - 72 * home.s
        y: home.menuAt === "detail" ? Math.min(home.height - height - 24 * home.s, home.bottom + 773 * home.s - height)
            : home.menuAt === "top" ? 96 * home.s : 196 * home.s
    }

    component TopItem: Item {
        id: ti
        property bool focused
        signal tapped()
        implicitWidth: 56 * home.s
        implicitHeight: 56 * home.s
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: "transparent"
            border.color: "#f2ffffff"
            border.width: Math.max(2, 2.5 * home.s)
            visible: ti.focused
        }
        TapHandler { onTapped: ti.tapped() }
    }
    component Pill: Rectangle {
        id: pill
        property bool focused
        property string text
        signal tapped()
        height: 58 * home.s
        radius: height / 2
        color: focused ? "#ffffff" : "#40ffffff"
        Behavior on color { ColorAnimation { duration: Theme.duration } }
        Text {
            anchors.centerIn: parent
            text: pill.text
            color: pill.focused ? "#0b0d17" : "white"
            font.family: Theme.font
            font.pixelSize: 23 * home.s
            font.weight: Font.DemiBold
        }
        TapHandler { onTapped: pill.tapped() }
    }
}
