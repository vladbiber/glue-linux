import QtQuick
import Quickshell
import Quickshell.Wayland

// Settings over anything, opened with Session.openSettings(section).
// Colours come from Theme.
// shortcut: placeholder until the shared panels are built
PanelWindow {
    id: root
    visible: Session.settings !== ""
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glue-settings"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    Rectangle {
        anchors.fill: parent
        color: Theme.panel
        Text { anchors.centerIn: parent; text: "Settings: " + Session.settings; color: Theme.text; font.family: Theme.font }
    }
}
