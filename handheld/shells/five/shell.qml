// Glue Five: a tile row over full-screen game art, a bottom control strip,
// and a card switcher. Dark navy, white text, soft 250 ms motion.
import QtQuick
import Quickshell
import GlueHandheld

ShellRoot {
    Component.onCompleted: {
        Theme.panel = "#f20d1020";
        Theme.card = "#24ffffff";
        Theme.accent = "#ffffff";
        Theme.accentText = "#0b0d17";
        Theme.text = "#ffffff";
        Theme.subtext = "#a6ffffff";
        Theme.radius = 12;
        Theme.duration = 250;
        Theme.font = "Noto Sans";
    }

    // wlroots 0.20 drops the screen on a VT switch and makes a new one: rebuild the windows on it
    Variants {
        model: Sys.screen ? [Sys.screen] : []
        Scope {
            id: on
            required property var modelData
            Home { screen: on.modelData }
            Switcher { screen: on.modelData }
            ControlCenter { screen: on.modelData }
            SettingsPanel { screen: on.modelData }
            Osk { screen: on.modelData }
            Osd { screen: on.modelData }
            PadFinder { screen: on.modelData; ready: Session.front === "home" || Session.front === "finder" }
        }
    }
}
