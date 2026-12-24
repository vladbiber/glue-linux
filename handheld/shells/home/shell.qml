// Glue Home: the flagship handheld desktop. Top bar, a row of games and apps
// with pins and folders, the open apps at the bottom, a library of everything.
import QtQuick
import Quickshell
import GlueHandheld

ShellRoot {
    Binding { target: Theme; property: "accent"; value: Settings.data.accent || "#a9c1ff" }
    Component.onCompleted: {
        Theme.panel = "#f2141821";
        Theme.card = "#1fffffff";
        Theme.accentText = "#0b1020";
        Theme.text = "#ffffff";
        Theme.subtext = "#a6ffffff";
        Theme.radius = 14;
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
            Osk { screen: on.modelData }
            Osd { screen: on.modelData }
            PadFinder { screen: on.modelData; ready: Session.front === "home" || Session.front === "finder" }
            QuickMenu { screen: on.modelData }
            SettingsPanel { screen: on.modelData }
        }
    }
}
