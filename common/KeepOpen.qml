import QtQuick
import Quickshell

// Hyprland closes a layer window when its monitor goes away, and nothing opens it again. This does.
// For windows that are always open and are not remade per screen by Variants.
Timer {
    required property QsWindow window
    interval: 200
    repeat: true
    running: Screens.settled && !window.visible
    onTriggered: window.visible = true
}
