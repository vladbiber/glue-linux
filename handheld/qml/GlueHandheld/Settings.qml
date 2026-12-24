pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// ~/.config/glue-handheld/settings.json, shared by every handheld desktop.
// Assign new arrays (pins = [...]) so the file is written.
Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/glue-handheld"
    property alias data: adapter

    FileView {
        id: file
        path: root.dir + "/settings.json"
        watchChanges: true
        atomicWrites: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }

        JsonAdapter {
            id: adapter
            property string wallpaper: ""        // empty: the desktop's own background
            property bool steamAutostart: false  // read by glue-handheld-session
            property bool autoSleep: true        // light sleep when nobody plays or watches
            property int sleepAfter: 15          // minutes
            property bool tv: false              // XR glasses show a TV fixed in the room
            property int tvSize: 85              // percent of the view
            property int tvX: 0                  // degrees right
            property int tvY: 0                  // degrees up
            property var pins: []                // app ids, in order
            property var folders: []             // [{name, apps: [ids]}]
            property var recents: []             // app ids, newest first
            property var used: ({})              // app id: last launch, ms
            property string buttons: "auto"      // auto playstation xbox
            property bool appMouse: true         // the stick drives the pointer in apps that are not games
            property var mouseApps: ({})         // app id: mouse mode picked by hand in that app
            property string accent: ""
            property var desktop: ({})           // per-desktop extras, keyed by shell name
        }
    }
}
