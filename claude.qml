//@ pragma AppId kabuk-claude
//@ pragma UseQApplication
import QtQuick
import Quickshell
import "claude"

// Claude Code as an app. bin/claude-ac opens it, or brings it to the front when it is open.
ShellRoot {
    settings.watchFiles: false
    Main {}
}
