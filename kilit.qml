import QtQuick
import Quickshell
import "kilit"

// The lock screen runs as its own program (bin/kilit-nobet), so a crash of the shell never touches
// it. If this one dies while locked, Hyprland keeps the screen locked and the next start takes over.
ShellRoot {
    settings.watchFiles: false
    Lock {}
}
