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

    Home {}
    Switcher {}
    QuickMenu {}
    SettingsPanel {}
    Osk {}
}
