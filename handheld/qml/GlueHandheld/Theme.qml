pragma Singleton

import QtQuick
import Quickshell

// Colours and font of the shared panels (keyboard, quick menu, settings).
// Each desktop sets these once at start to match its own look.
Singleton {
    property color panel: "#ee15171c"     // panel background
    property color card: "#2affffff"      // item background
    property color accent: "#ffffff"      // focused item
    property color accentText: "#101114"  // text on the focused item
    property color text: "#ffffff"
    property color subtext: "#99ffffff"
    property real radius: 10
    property string font: "Noto Sans"     // the ISO ships noto-fonts
    property int duration: 160            // base animation length, ms
}
