import QtQuick
import qs.common
import "../parts"

Rectangle {
    property alias text: label.text
    signal invoked()
    implicitWidth: label.implicitWidth + 20
    implicitHeight: 24
    radius: height / 2
    color: Theme.hover
    Label { id: label; anchors.centerIn: parent; font.pixelSize: 12 }
    MouseArea { anchors.fill: parent; onClicked: parent.invoked() }
}
