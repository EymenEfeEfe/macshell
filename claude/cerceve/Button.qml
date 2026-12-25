import QtQuick
import qs.common
import "../../stage/parts"
Rectangle {
    id: b
    property string symbol
    property string caption
    property color ink: "white"
    signal clicked()
    implicitWidth: row.width + 20
    implicitHeight: 32
    radius: height/2
    color: hover.hovered ? "#2cffffff" : "#15ffffff"
    HoverHandler { id: hover }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Icon { visible: !!text; text: b.symbol; size: 17; color: b.ink; anchors.verticalCenter: parent.verticalCenter }
        Label { visible: !!text; text: b.caption; font.pixelSize: 12; color: b.ink; anchors.verticalCenter: parent.verticalCenter }
    }
    TapHandler { onTapped: b.clicked() }
}
