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

    Home {}
    Switcher {}
    ControlCenter {}
    SettingsPanel {}
    Osk {}
}
