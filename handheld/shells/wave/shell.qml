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

    Home {}
    Switcher {}
    QuickMenu {}
    SettingsPanel {}
    Osk {}
}
