import QtQuick
import Quickshell
import Quickshell.Wayland

// Quick menu over anything (QAM button, Home+Start): volume, brightness,
// Wi-Fi, keyboard, mouse mode, settings, power. Colours come from Theme.
// shortcut: placeholder until the shared panels are built
PanelWindow {
    id: root
    visible: Session.quickMenu
    anchors { top: true; bottom: true; right: true }
    implicitWidth: Math.round(screen.width * 0.3)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-quickmenu"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    Rectangle {
        anchors.fill: parent
        color: Theme.panel
        Text { anchors.centerIn: parent; text: "Quick menu"; color: Theme.text; font.family: Theme.font }
    }
}
