pragma Singleton
import QtQuick
import Quickshell

// Monitors come and go when a cable is pulled or a monitor sleeps, usually in several quick steps.
Singleton {
    id: root
    // False from the first change until half a second after the last one, and while there is no
    // real monitor at all (Qt then lists a nameless placeholder).
    property bool settled: true
    readonly property list<ShellScreen> real: Quickshell.screens.filter(s => s.name !== "")

    Connections {
        target: Quickshell
        function onScreensChanged(): void {
            root.settled = false;
            calm.restart();
        }
    }
    Timer {
        id: calm
        interval: 500
        onTriggered: root.settled = root.real.length > 0
    }
}
