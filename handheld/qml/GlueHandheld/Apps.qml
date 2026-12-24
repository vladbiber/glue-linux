pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Everything that can be launched: desktop apps and installed Steam games.
// An app: {id, kind: "app"|"steam", name, icon, appId, entry | appid, art}
// art (Steam): portrait, header, hero, logo file paths when Steam has them.
Singleton {
    id: root

    property var steam: []
    signal launched(var app, bool running)

    readonly property var desktop: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && (e.execString || "").indexOf("steam://rungameid") < 0)
        .map(e => ({ id: "app:" + e.id, kind: "app", name: e.name, icon: Quickshell.iconPath(e.icon, true) || "", appId: e.id, entry: e, art: ({}) }))
    // last played first (glue-handheld-steam sorts them)
    readonly property var games: steam.map(g => ({ id: "steam:" + g.appid, kind: "steam", name: g.name,
        icon: g.portrait ? "file://" + g.portrait : g.header ? "file://" + g.header : "",
        appId: "steam_app_" + g.appid, appid: g.appid, lastPlayed: g.lastPlayed, art: g }))
    readonly property var all: games.concat(desktop).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var recents: ids(Settings.data.recents)
    // the ten last used: launched from here, or played through Steam
    readonly property var top: all.map(a => ({ a: a, t: lastUsed(a) })).filter(x => x.t > 0)
        .sort((x, y) => y.t - x.t).slice(0, 10).map(x => x.a)
    function lastUsed(a) {
        const r = Settings.data.recents.indexOf(a.id);
        // recents from before launch times were kept still count, behind every timed one
        const u = (Settings.data.used || {})[a.id] || 0;
        const t = Math.max(u > 0 ? u : (r >= 0 ? 100 - r : 0), (a.lastPlayed || 0) * 1000);
        // a negative time is when it was removed from recents: only later use brings it back
        return t > -u ? t : 0;
    }
    readonly property var pinned: ids(Settings.data.pins)
    readonly property var folders: (Settings.data.folders || []).map(f => ({ id: "folder:" + f.name, kind: "folder", name: f.name, apps: ids(f.apps) }))
    // what a fresh home fills with when there are no games; the rest is in the library
    readonly property var starter: ids(["app:steam", "app:org.glue.Apps", "app:firefox", "app:org.gnome.Nautilus", "app:mpv", "app:org.glue.Welcome"])
    // the home row: pinned apps and folders first, then the recent ones
    readonly property var homeRow: pinned.concat(folders, recents.filter(a => pinned.indexOf(a) < 0)).slice(0, 24)

    function byId(id) {
        return all.find(a => a.id === id) ?? null;
    }
    function ids(list) {
        return (list || []).map(byId).filter(a => a);
    }
    function running(app) {
        return app ? Windows.forApp(app.appId) ?? Windows.forApp(app.entry?.startupClass || "\n") : null;
    }
    // the app a window belongs to: its id, or the window class its desktop file names (Spotify's Flatpak)
    function forWindow(appId) {
        const id = (appId || "").toLowerCase();
        return id ? all.find(a => a.appId.toLowerCase() === id) ?? all.find(a => (a.entry?.startupClass || "").toLowerCase() === id) ?? null : null;
    }

    function launch(app) {
        if (!app || app.kind === "folder")
            return;
        Settings.data.recents = [app.id].concat(Settings.data.recents.filter(x => x !== app.id)).slice(0, 24);
        Settings.data.used = Object.assign({}, Settings.data.used, { [app.id]: Date.now() });
        const w = running(app);
        if (app.id === "app:steam") {
            // Big Picture: the pad moves through all of Steam, not only its games
            Quickshell.execDetached(["steam", "-gamepadui", "steam://open/bigpicture"]);
            if (w)
                Windows.activate(w);
            launched(app, !!w);
            return;
        }
        if (w) {
            Windows.activate(w);
            launched(app, true);
            return;
        }
        launched(app, false);
        if (app.kind === "steam")
            Quickshell.execDetached(["steam", "-gamepadui", "steam://rungameid/" + app.appid]);
        else
            app.entry.execute();
    }

    function isPinned(id) {
        return Settings.data.pins.indexOf(id) >= 0;
    }
    function pin(id) {
        if (!isPinned(id))
            Settings.data.pins = Settings.data.pins.concat([id]);
    }
    function unpin(id) {
        Settings.data.pins = Settings.data.pins.filter(x => x !== id);
    }
    function forget(id) {
        Settings.data.recents = Settings.data.recents.filter(x => x !== id);
        Settings.data.used = Object.assign({}, Settings.data.used, { [id]: -Date.now() });
    }

    function _folders(edit) {
        const fs = JSON.parse(JSON.stringify(Settings.data.folders || []));
        edit(fs);
        Settings.data.folders = fs.filter(f => f.apps.length);
    }
    function addToFolder(name, id) {
        _folders(fs => {
            let f = fs.find(f => f.name === name);
            if (!f)
                fs.push(f = { name: name, apps: [] });
            if (f.apps.indexOf(id) < 0)
                f.apps.push(id);
        });
    }
    function removeFromFolder(name, id) {
        _folders(fs => fs.forEach(f => { if (f.name === name) f.apps = f.apps.filter(x => x !== id); }));
    }
    function renameFolder(name, to) {
        _folders(fs => fs.forEach(f => { if (f.name === name) f.name = to; }));
    }
    function deleteFolder(name) {
        _folders(fs => fs.forEach(f => { if (f.name === name) f.apps = []; }));
    }

    // TV apps (glue-handheld-tvapps): "" installing installed failed
    property string tvState: ""
    readonly property bool tvInstalled: desktop.some(a => a.appId === "chrome-www.netflix.com__-Default")
    function installTv() {
        if (tv.running)
            return;
        tvState = "installing";
        tv.running = true;
    }
    Process {
        id: tv
        command: ["glue-handheld-tvapps"]
        onExited: code => root.tvState = code === 0 ? "installed" : "failed"
    }

    function refreshSteam() {
        scan.running = true;
    }
    Process {
        id: scan
        running: true
        command: ["glue-handheld-steam"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.steam = JSON.parse(text); } catch (e) {}
            }
        }
    }
}
