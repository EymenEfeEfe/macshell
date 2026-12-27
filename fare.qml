//@ pragma AppId kabuk-fare
//@ pragma UseQApplication
import QtQuick
import Quickshell
import "fare"

// Settings for the SteelSeries mouse. bin/fare-ac opens it, or brings it to the front when it is open.
ShellRoot {
    settings.watchFiles: false
    Main {}
}
