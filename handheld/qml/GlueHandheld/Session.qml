pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// What is in front and what the Home button does. Same for every desktop:
//   tap        home, or back to the last app when home is shown
//   double tap the app before this one (flips between two apps)
//   hold + L1/R1  previous/next open app, switcher shown while held
Singleton {
    id: root

    property bool _home: true
    readonly property bool homeShown: _home || Windows.count === 0
    property bool switcher: false
    property bool quickMenu: false
    property bool keyboard: false
    property string settings: ""    // open settings section, "" when closed
    property bool launching: false
    property string _expect: ""     // the window a launch waits for, "" takes any
    property bool finder: false     // PadFinder asks about a controller
    // who gets the pad now: keyboard, quickmenu, settings, switcher, finder, home, or "" for the app
    readonly property string front: keyboard ? "keyboard" : quickMenu ? "quickmenu" : settings ? "settings" : switcher ? "switcher" : homeShown ? (finder ? "finder" : "home") : ""

    function showHome() {
        quickMenu = false;
        _home = true;
    }
    function hideHome() {
        if (Windows.count)
            _home = false;
    }
    function toggleHome() {
        if (homeShown && Windows.count) {
            Windows.activate(Windows.recent[0] ?? Windows.list[0]);
            _home = false;
        } else {
            showHome();
        }
    }
    // section: wallpaper, controller, steam, display, sound, network, power, about
    function openSettings(section) {
        quickMenu = false;
        settings = section || "wallpaper";
    }
    function switchTo(toplevel) {
        Windows.activate(toplevel);
        quickMenu = false;
        _home = false;
    }

    onHomeShownChanged: if (homeShown && Date.now() - _scanned > 30000) {
        _scanned = Date.now();
        Apps.refreshSteam();
    }
    property real _scanned: Date.now()

    // gluewc draws the glasses' TV
    readonly property string tv: "wm:tv:" + [Settings.data.tv ? 1 : 0, Settings.data.tvSize, Settings.data.tvX, Settings.data.tvY].join(",")
    onTvChanged: tvSend.restart()
    Timer { id: tvSend; interval: 30; running: Sys.glasses; onTriggered: if (Sys.glasses && !Quickshell.env("GLUE_GREETER")) Hyprland.dispatch(root.tv) }
    function recenter() {
        Hyprland.dispatch("wm:xr_recenter");
    }

    // starts the idle timer, which nothing else here looks at
    readonly property bool asleep: Idle.asleep

    Binding { target: Pad; property: "grab"; value: root.front !== "" }

    // apps without pad support: while one is in front the stick moves the pointer and A clicks
    readonly property bool appMouse: front === "" && Windows.active !== null && mouseFor(Windows.active.appId)
    // YouTube's TV app listens only to Steam's virtual pad while Steam runs, even a hung one: it gets remote keys
    readonly property int padMode: appMouse ? 1 : front === "" && /vacuumtube/i.test(Windows.active?.appId ?? "") ? 2 : 0
    onPadModeChanged: Pad.send("mouse " + padMode)
    function mouseFor(appId) {
        return Settings.data.mouseApps[appId || ""] ?? (Settings.data.appMouse && !padApp(appId));
    }
    // the app in front, also while a menu over it holds the focus (no window is active then)
    readonly property var _app: homeShown ? null : Windows.active ?? Windows.recent[0] ?? null
    // the menus show and flip the app's pick: Pad.mouse is off while a menu is in front
    readonly property bool mouseOn: _app ? mouseFor(_app.appId) : Pad.mouse
    function toggleMouse() {
        if (_app)
            keepMouse(!mouseOn);
        else
            Pad.send("mouse " + (Pad.mouse ? 0 : 1));
    }
    // a mouse toggle made over an app sticks for that app
    function keepMouse(on) {
        const id = _app?.appId;
        if (!id)
            return;
        const m = Object.assign({}, Settings.data.mouseApps);
        delete m[id];
        if (on !== (Settings.data.appMouse && !padApp(id)))
            m[id] = on;
        Settings.data.mouseApps = m;
    }
    // games, and apps that read the pad themselves (Kodi) or get it as a remote (YouTube's TV interface)
    function padApp(appId) {
        const e = DesktopEntries.heuristicLookup(appId || "");
        const own = /^(steam|gamescope|retroarch|org\.vinegarhq\.sober|cs2|kodi|tv\.kodi|vacuumtube|rocks\.shy\.vacuumtube)/i;
        return own.test(appId || "") || own.test(e?.id ?? "") || (e?.categories ?? []).indexOf("Game") >= 0;
    }

    Connections {
        target: Pad
        function onHome(kind) {
            switch (kind) {
            case "tap":
                if (root.keyboard || root.quickMenu || root.settings) {
                    root.keyboard = root.quickMenu = false;
                    root.settings = "";
                } else {
                    root.toggleHome();
                }
                break;
            case "double":
                if (Windows.count) {
                    Windows.previous();
                    root.quickMenu = false;
                    root._home = false;
                }
                break;
            case "hold": root.switcher = Windows.count > 1; break;
            case "prev": Windows.cycle(-1); root._home = false; break;
            case "next": Windows.cycle(1); root._home = false; break;
            case "release": root.switcher = false; break;
            }
        }
        function onAction(name) {
            if (name === "quickmenu")
                root.quickMenu = !root.quickMenu;
            else if (name === "mouse")
                root.keepMouse(Pad.mouse);
            else if (name === "keyboard")
                root.keyboard = !root.keyboard;
            else if (name === "home")
                root.toggleHome();
            else if (name === "bluetooth")
                root.openSettings("bluetooth");
            else if (name === "settings")
                root.settings ? (root.settings = "") : root.openSettings("");
        }
    }
    // gluewc: the pad's pointer or a tap landed in an app's text field
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "textfield" && Pad.pads && root.front === "")
                root.keyboard = true;
        }
    }
    Connections {
        target: Windows
        function onOpened(t) {
            if (!root.launching)
                return;
            root._home = false;
            // Steam's own windows can open before the game's
            if (!root._expect || (t?.appId ?? "").toLowerCase() === root._expect)
                root.launching = false;
        }
        function onClosed(front) {
            if (front)
                closedTimer.restart();
        }
    }
    // the app in front closed: home rather than an empty screen, unless focus went to a window beside it
    Timer { id: closedTimer; interval: 300; onTriggered: if (!Windows.list.some(t => t.activated)) root._home = true }
    Connections {
        target: Apps
        function onLaunched(app, running) {
            if (running) {
                root._home = false;
            } else {
                root._expect = app.kind === "steam" ? app.appId.toLowerCase() : "";
                root.launching = true;
                launchTimeout.restart();
            }
        }
    }
    Timer { id: launchTimeout; interval: 60000; onTriggered: root.launching = false }
}
