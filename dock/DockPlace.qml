pragma Singleton
import QtQuick
import Quickshell

Singleton {
    property var dock
    function rectFor(address: string): rect {
        return dock ? dock.tileRect(address) : Qt.rect(936, 1064, 48, 8)
    }
}
