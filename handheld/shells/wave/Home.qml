import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import GlueHandheld

// The home screen: a row of categories over a column of items, on the ribbon.
PanelWindow {
    id: home

    readonly property real u: height / 1080
    readonly property real colX: Math.round(width * 0.295)
    readonly property real gap: 200 * u

    readonly property var cats: [
        { name: "Users", glyph: "user" }, { name: "Settings", glyph: "sliders" }, { name: "Pinned", glyph: "star" },
        { name: "Game", glyph: "pad" }, { name: "Apps", glyph: "grid" }, { name: "Running", glyph: "windows" },
        { name: "Network", glyph: "wifi" }
    ]
    property int cat: 3
    property var sels: [0, 0, 0, 0, 0, 0, 0]
    property string folder: ""      // open folder, "" at the top level
    property int fsel: 0
    property string confirm: ""     // power action waiting for yes or no
    property bool confirmYes: false

    readonly property var lists: [usersList, settingsList, pinnedList, gameList, appsList, runningList, networkList]
    readonly property var current: lists[cat][Math.min(sels[cat], lists[cat].length - 1)]
    readonly property var folderList: fill((Apps.folders.find(f => f.name === folder)?.apps ?? []).map(appEntry))
    readonly property var target: folder ? folderList[Math.min(fsel, folderList.length - 1)] : current

    readonly property var usersList: [
        { title: "Turn Off", glyph: "power", power: "poweroff" }, { title: "Restart", glyph: "restart", power: "reboot" },
        { title: "Rest Mode", glyph: "moon", power: "rest" }, { title: "Suspend", glyph: "moon", power: "suspend" }, { title: "Log Out", glyph: "logout", power: "logout" }
    ]
    readonly property var settingsList: [
        { title: "Wallpaper", glyph: "image", section: "wallpaper" }, { title: "Controller", glyph: "pad", section: "controller" },
        { title: "Steam", glyph: "shelf", section: "steam" }, { title: "Display", glyph: "display", section: "display" },
        { title: "Sound", glyph: "speaker", section: "sound" }, { title: "Network", glyph: "wifi", section: "network" },
        { title: "Bluetooth", glyph: "bluetooth", section: "bluetooth" },
        { title: "Power", glyph: "bolt", section: "power" }, { title: "About", glyph: "info", section: "about" }
    ]
    readonly property var pinnedList: fill(Apps.pinned.map(appEntry).concat(Apps.folders.map(f => ({
        title: f.name, sub: f.apps.length + (f.apps.length === 1 ? " item" : " items"), glyph: "folder", folder: f.name }))))
    // the ten last used (apps too) lead the column the shell opens on, then the other games
    readonly property var gameList: fill(Apps.top.map(a => Object.assign(appEntry(a), { sub: Apps.running(a) ? "Running" : recentSub(a) }))
        .concat(Apps.games.filter(g => Apps.top.indexOf(g) < 0).map(appEntry)))
    readonly property var appsList: fill(Apps.desktop.slice().sort((a, b) => a.name.localeCompare(b.name)).map(appEntry))
    readonly property var runningList: fill(Windows.list.map(t => {
        const a = Apps.all.find(a => a.appId.toLowerCase() === (t.appId || "").toLowerCase());
        const e = a ? appEntry(a) : { glyph: "windows" };
        return { title: t.title || (a ? a.name : t.appId), sub: a ? a.name : t.appId, icon: e.icon, wide: e.wide, glyph: e.glyph, app: a, win: t };
    }))
    readonly property var networkList: [{
        title: Sys.wifi || (Sys.online ? "Connected" : "Not connected"),
        sub: Sys.wifi ? "Wi-Fi, signal " + Sys.wifiSignal + "%" : "Network settings", glyph: "wifi", section: "network"
    }]

    function appEntry(a) {
        const art = a.art?.header;
        const last = a.lastPlayed ? "Last played " + Qt.formatDate(new Date(a.lastPlayed * 1000), "d/M/yyyy") : "";
        return { title: a.name, sub: Apps.running(a) ? "Running" : last, icon: art ? "file://" + art : a.icon, wide: !!art, glyph: "grid", app: a };
    }
    function recentSub(a) {
        const t = Apps.lastUsed(a);
        return "Recent" + (t > 1e12 ? ", " + Qt.formatDate(new Date(t), "d/M/yyyy") : "");
    }
    function fill(list) {
        return list.length ? list : [{ title: "There are no items.", empty: true }];
    }

    function setSel(i) {
        const s = sels.slice();
        s[cat] = Math.max(0, Math.min(lists[cat].length - 1, i));
        sels = s;
    }
    // from the shown item: a list that shrank under the selection must not eat a press
    function move(d) {
        const n = (folder ? folderList : lists[cat]).length - 1;
        if (folder)
            fsel = Math.max(0, Math.min(n, Math.min(fsel, n) + d));
        else
            setSel(Math.min(sels[cat], n) + d);
    }
    function setCat(i) {
        cat = Math.max(0, Math.min(cats.length - 1, i));
    }

    function activate(e) {
        if (!e || e.empty)
            return;
        if (e.power) {
            confirm = e.power;
            confirmYes = false;
        } else if (e.section) {
            Session.openSettings(e.section);
        } else if (e.folder) {
            folder = e.folder;
            fsel = 0;
        } else if (e.win) {
            Session.switchTo(e.win);
        } else if (e.app) {
            Apps.launch(e.app);
            // it now leads the Game column
            if (cat === 3 && !folder)
                setSel(0);
        }
    }
    function closeWindow(e) {
        const w = e?.win ?? (e?.app ? Apps.running(e.app) : null);
        if (w)
            Windows.close(w);
    }

    // the options panel lists what can be done with the selected item
    property var optActs: []
    function openOptions() {
        const e = target;
        if (!e || e.empty || !(e.app || e.win || e.folder))
            return;
        const acts = [];
        if (e.app && !e.win) {
            acts.push(Apps.isPinned(e.app.id) ? { t: "Unpin", a: "unpin" } : { t: "Pin", a: "pin" });
            acts.push(folder ? { t: "Remove from Folder", a: "unfolder" } : { t: "Add to Folder", a: "folder" });
            if (Settings.data.recents.indexOf(e.app.id) >= 0)
                acts.push({ t: "Remove from Recents", a: "forget" });
        }
        if (e.folder)
            acts.push({ t: "Delete Folder", a: "delete" });
        if (e.win || (e.app && Apps.running(e.app)))
            acts.push({ t: "Close", a: "close" });
        acts.push({ t: "Information", a: "info" });
        optActs = acts;
        options.rows = acts;
        options.mode = "options";
        options.sel = 0;
        options.open = true;
    }
    function closeOptions() {
        if (options.mode === "name")
            Session.keyboard = false;
        options.open = false;
        keys.forceActiveFocus();
    }
    function pick(i) {
        const e = target;
        if (options.mode === "folders") {
            if (i < Apps.folders.length) {
                Apps.addToFolder(Apps.folders[i].name, e.app.id);
                closeOptions();
            } else {
                nameFolder();
            }
            return;
        }
        switch (optActs[i].a) {
        case "pin": Apps.pin(e.app.id); break;
        case "unpin": Apps.unpin(e.app.id); break;
        case "forget": Apps.forget(e.app.id); break;
        case "unfolder": Apps.removeFromFolder(folder, e.app.id); break;
        case "delete": Apps.deleteFolder(e.folder); break;
        case "close": closeWindow(e); break;
        case "folder":
            options.rows = Apps.folders.map(f => ({ t: f.name })).concat([{ t: "New Folder" }]);
            options.mode = "folders";
            options.sel = 0;
            return;
        case "info":
            options.rows = info(e);
            options.mode = "info";
            return;
        }
        closeOptions();
    }
    function nameFolder() {
        options.mode = "name";
        options.field.text = "";
        options.field.forceActiveFocus();
        Session.keyboard = true;
    }
    function info(e) {
        const a = e.app, w = e.win ?? (a ? Apps.running(a) : null);
        const rows = [{ t: "Name", v: a ? a.name : e.title }];
        if (e.folder)
            return rows.concat([{ t: "Type", v: "Folder" }, { t: "Contents", v: e.sub }]);
        rows.push({ t: "Type", v: a?.kind === "steam" ? "Steam game" : a ? "Application" : "Window" });
        if (a?.kind === "steam")
            rows.push({ t: "Steam App ID", v: String(a.appid) });
        if (a?.lastPlayed)
            rows.push({ t: "Last Played", v: Qt.formatDateTime(new Date(a.lastPlayed * 1000), "d/M/yyyy HH:mm") });
        rows.push({ t: "Status", v: w ? "Running" + (w.title ? ": " + w.title : "") : "Not running" });
        return rows;
    }

    onFolderListChanged: if (folder && folderList[0].empty) folder = ""
    onVisibleChanged: if (!visible) {
        closeOptions();
        confirm = "";
    }

    visible: Session.homeShown
    anchors { left: true; right: true; top: true; bottom: true }
    color: "black"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-home"
    WlrLayershell.keyboardFocus: options.open && options.mode === "name" ? WlrKeyboardFocus.Exclusive : Session.front === "home" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Connections {
        target: Pad
        enabled: Pad.front === "home"
        function onNav(d) {
            if (home.confirm) {
                if (d === "left" || d === "right")
                    home.confirmYes = !home.confirmYes;
            } else if (options.open) {
                if ((options.mode === "options" || options.mode === "folders") && (d === "up" || d === "down"))
                    options.sel = Math.max(0, Math.min(options.rows.length - 1, options.sel + (d === "up" ? -1 : 1)));
            } else if (d === "up" || d === "down") {
                home.move(d === "up" ? -1 : 1);
            } else if (home.folder) {
                if (d === "left")
                    home.folder = "";
            } else {
                home.setCat(home.cat + (d === "left" ? -1 : 1));
            }
        }
        function onPressed(b) {
            if (home.confirm) {
                if (b === "a" && home.confirmYes)
                    Sys.power(home.confirm);
                if (b === "a" || b === "b")
                    home.confirm = "";
            } else if (options.open) {
                if (b === "b" || b === "y")
                    home.closeOptions();
                else if (b === "a" && options.mode === "name")
                    home.nameFolder();
                else if (b === "a" && options.mode !== "info")
                    home.pick(options.sel);
            } else if (b === "a") {
                home.activate(home.target);
            } else if (b === "y") {
                home.openOptions();
            } else if (b === "x") {
                home.closeWindow(home.target);
            } else if (b === "b") {
                if (home.folder)
                    home.folder = "";
                else
                    Session.hideHome();
            } else if (b === "l1" || b === "r1") {
                if (!home.folder)
                    home.setCat(home.cat + (b === "l1" ? -1 : 1));
            } else if (b === "l2" || b === "r2") {
                home.move(b === "l2" ? -10 : 10);
            }
        }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => event.accepted = Pad.key(event)
    }

    Wave {
        id: wave
        anchors.fill: parent
        running: home.visible
    }

    // swipes: sideways for categories, up and down through the items
    DragHandler {
        id: swipe
        target: null
        enabled: !options.open && !home.confirm
        property real ox: 0
        property real oy: 0
        property string axis: ""
        onActiveChanged: { ox = oy = 0; axis = ""; }
        onActiveTranslationChanged: {
            const dx = activeTranslation.x - ox, dy = activeTranslation.y - oy;
            if (!axis && Math.max(Math.abs(dx), Math.abs(dy)) > 24 * home.u)
                axis = Math.abs(dx) > Math.abs(dy) ? "x" : "y";
            if (axis === "x" && Math.abs(dx) > 140 * home.u && !home.folder) {
                home.setCat(home.cat + (dx < 0 ? 1 : -1));
                ox = activeTranslation.x;
            } else if (axis === "y" && Math.abs(dy) > 70 * home.u) {
                home.move(dy < 0 ? 1 : -1);
                oy = activeTranslation.y;
            }
        }
    }

    // the whole menu slides left while a folder is open
    Item {
        id: menu
        width: parent.width
        height: parent.height
        x: home.folder ? -300 * home.u : 0
        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        Repeater {
            model: home.cats
            Items {
                required property int index
                x: home.colX + (index - home.cat) * home.gap
                Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                height: home.height
                opacity: index === home.cat ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 180 } }
                visible: opacity > 0
                u: home.u
                model: home.lists[index]
                sel: Math.min(home.sels[index], home.lists[index].length - 1)
                focused: index === home.cat && !home.folder && !options.open && !home.confirm
                pulse: wave.time * 2.4
                collapsed: !!home.folder
                textWidth: home.width - home.colX - 220 * home.u
                onTapped: i => {
                    if (home.folder || index !== home.cat)
                        return;
                    if (i === sel)
                        home.activate(home.current);
                    else
                        home.setSel(i);
                }
            }
        }

        Repeater {
            model: home.cats
            Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool cur: index === home.cat
                x: home.colX + (index - home.cat) * home.gap
                y: 290 * home.u
                Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Glyph {
                    readonly property real size: (cell.cur ? 84 : 66) * home.u
                    width: size
                    height: size
                    x: -width / 2
                    y: -height / 2
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    name: cell.modelData.glyph
                    opacity: cell.cur ? 1 : 0.6
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 46 * home.u
                    opacity: cell.cur && !home.folder ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                    text: cell.modelData.name
                    color: "white"
                    font.family: "Noto Sans"
                    font.pixelSize: 26 * home.u
                }
                Item {
                    x: -home.gap / 2
                    y: -60 * home.u
                    width: home.gap
                    height: 120 * home.u
                    TapHandler { onTapped: { home.folder = ""; home.setCat(cell.index); } }
                }
            }
        }
    }

    // a folder's contents, in the column the folder left
    Items {
        x: home.colX
        height: home.height
        opacity: home.folder ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        visible: opacity > 0
        u: home.u
        model: home.folder ? home.folderList : []
        sel: home.fsel
        focused: !options.open
        pulse: wave.time * 2.4
        textWidth: home.width - home.colX - 220 * home.u
        onTapped: i => {
            if (i === home.fsel)
                home.activate(home.target);
            else
                home.fsel = i;
        }
    }

    // date and time, in a thin pill running off the right edge
    Rectangle {
        x: home.width - width + height / 2
        y: 78 * home.u
        width: clock.implicitWidth + 90 * home.u
        height: 46 * home.u
        radius: height / 2
        color: "#26000000"
        border.color: "#b0ffffff"
        border.width: Math.max(1, 1.4 * home.u)
        Row {
            id: clock
            x: 26 * home.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 22 * home.u
            Text {
                visible: Sys.hasBattery
                text: Sys.battery + "%"
                color: "white"
                font.family: "Noto Sans"
                font.pixelSize: 24 * home.u
            }
            Text {
                text: Qt.formatDate(Sys.now, "d/M") + " " + Sys.time
                color: "white"
                font.family: "Noto Sans"
                font.pixelSize: 26 * home.u
            }
        }
    }

    Row {
        id: hints
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 60 * home.u
        anchors.bottomMargin: 40 * home.u
        spacing: 30 * home.u
        opacity: options.open || home.confirm ? 0 : 0.8
        Hint { u: home.u; key: "A"; label: "Select"; visible: !home.target?.empty }
        Hint { u: home.u; key: "X"; label: "Close"; visible: !!home.target?.win }
        Hint { u: home.u; key: "Y"; label: "Options"; visible: !!(home.target?.app || home.target?.win || home.target?.folder) }
        Hint { u: home.u; key: "B"; label: "Back"; visible: !!home.folder }
    }

    Options {
        id: options
        anchors.fill: parent
        u: home.u
        typing: Session.keyboard
        onPicked: i => home.pick(i)
        onDismissed: home.closeOptions()
        field.onAccepted: {
            const name = field.text.trim();
            if (name && home.target?.app)
                Apps.addToFolder(name, home.target.app.id);
            home.closeOptions();
        }
    }

    // yes or no for the power actions, on a band across the screen
    Rectangle {
        visible: !!home.confirm
        anchors.fill: parent
        color: "#80000000"
        TapHandler { onTapped: home.confirm = "" }
        Rectangle {
            width: parent.width
            height: 300 * home.u
            anchors.verticalCenter: parent.verticalCenter
            color: "#d0000000"
            Rectangle { width: parent.width; height: 1; color: "#90ffffff" }
            Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: "#90ffffff" }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 70 * home.u
                text: ({ poweroff: "Turn off the system?", reboot: "Restart the system?", rest: "Close everything and rest?", suspend: "Suspend the system?", logout: "Log out?" })[home.confirm] ?? ""
                color: "white"
                font.family: "Noto Sans"
                font.pixelSize: 32 * home.u
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 160 * home.u
                spacing: 40 * home.u
                Repeater {
                    model: ["Yes", "No"]
                    Rectangle {
                        required property string modelData
                        required property int index
                        readonly property bool cur: (index === 0) === home.confirmYes
                        width: 180 * home.u
                        height: 58 * home.u
                        radius: 4 * home.u
                        color: cur ? "#30ffffff" : "transparent"
                        border.color: cur ? "white" : "#50ffffff"
                        border.width: Math.max(1, 1.5 * home.u)
                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData
                            color: "white"
                            font.family: "Noto Sans"
                            font.pixelSize: 27 * home.u
                        }
                        TapHandler {
                            onTapped: {
                                if (parent.index === 0)
                                    Sys.power(home.confirm);
                                home.confirm = "";
                            }
                        }
                    }
                }
            }
        }
    }

    // read by tests/wave-test.sh through qs ipc
    IpcHandler {
        target: "wave"
        function state(): string {
            return JSON.stringify({ cat: home.cats[home.cat].name, sel: home.sels[home.cat], item: home.target?.title ?? "",
                items: (home.folder ? home.folderList : home.lists[home.cat]).map(e => e.title),
                folder: home.folder, panel: options.open ? options.mode : "", rows: options.open ? options.rows.map(r => r.t) : [],
                confirm: home.confirm, front: Session.front, settings: Session.settings, switcher: Session.switcher,
                windows: Windows.count, active: Windows.active?.appId ?? "", shader: wave.shader,
                ps: Pad.ps, hints: Array.from(hints.children).filter(h => h.visible).map(h => h.shown + " " + h.label) });
        }
    }
}
