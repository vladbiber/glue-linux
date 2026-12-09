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

    Home {}
    Switcher {}
    Osk {}
    QuickMenu {}
    SettingsPanel {}
}
