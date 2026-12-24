// Glue Wave: a category bar over a flowing ribbon, for the handheld edition.
import QtQuick
import Quickshell
import GlueHandheld

ShellRoot {
    Component.onCompleted: {
        Theme.panel = "#cc0b0c10";
        Theme.card = "#1fffffff";
        Theme.accent = "#33ffffff";
        Theme.accentText = "#ffffff";
        Theme.text = "#ffffff";
        Theme.subtext = "#99ffffff";
        Theme.radius = 4;
        Theme.font = "Noto Sans";
        Theme.duration = 180;
    }

    // wlroots 0.20 drops the screen on a VT switch and makes a new one: rebuild the windows on it
    Variants {
        model: Sys.screen ? [Sys.screen] : []
        Scope {
            id: on
            required property var modelData
            Home { screen: on.modelData }
            Switcher { screen: on.modelData }
            QuickMenu { screen: on.modelData }
            SettingsPanel { screen: on.modelData }
            Osk { screen: on.modelData }
            Osd { screen: on.modelData }
            PadFinder { screen: on.modelData; ready: Session.front === "home" || Session.front === "finder" }
        }
    }
}
