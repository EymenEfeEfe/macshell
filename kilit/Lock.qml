import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Mpris

Scope {
    id: root
    // The password was right; the faces are playing their exit.
    property bool leaving: false
    property bool again: false

    function lock(): void {
        if (leaving)
            again = true;
        else
            session.locked = true;
    }
    // Only reached after guard.accepted, which only a PAM success emits.
    function finish(): void {
        if (!leaving)
            return;
        leaving = false;
        session.locked = false;
        if (again) {
            again = false;
            Qt.callLater(lock);
        }
    }

    Auth {
        id: guard
        active: session.secure
        onAccepted: root.leaving = true
    }
    Timer {
        interval: 900
        running: root.leaving
        onTriggered: root.finish()
    }
    WlSessionLock {
        id: session
        WlSessionLockSurface {
            color: "black"
            Face {
                anchors.fill: parent
                auth: guard
                wallpaper: pathFile.text().trim()
                leaving: root.leaving
                onGone: root.finish()
            }
        }
    }
    FileView {
        id: pathFile
        path: Quickshell.env("HOME") + "/.local/state/caelestia/wallpaper/path.txt"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    // Started while the screen is already locked: the one before this died, take its place.
    Process {
        running: true
        command: ["hyprctl", "-j", "locked"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (JSON.parse(text).locked)
                        root.lock();
                } catch (e) {}
            }
        }
    }

    readonly property bool music: Mpris.players.values.some(p => p.isPlaying)
    IdleMonitor {
        enabled: !root.music
        timeout: 300
        onIsIdleChanged: if (isIdle) root.lock()
    }
    IdleMonitor {
        enabled: !root.music || session.locked
        timeout: 600
        onIsIdleChanged: Hyprland.dispatch('hl.dsp.dpms({ action = "' + (isIdle ? "disable" : "enable") + '" })')
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock() }
        function isLocked(): bool { return session.secure && !root.leaving }
    }
}
