import QtQuick
import Quickshell
import GlueHandheld

// Glue Four: a blue console-style home with a content row, function area and library.
ShellRoot {
    Component.onCompleted: {
        Theme.panel = "#f2082470";
        Theme.card = "#26ffffff";
        Theme.accent = "#ffffff";
        Theme.accentText = "#0a2f8a";
        Theme.text = "#ffffff";
        Theme.subtext = "#b3d0e0ff";
        Theme.radius = 2;
        Theme.font = "Noto Sans";
        Theme.duration = 200;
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
