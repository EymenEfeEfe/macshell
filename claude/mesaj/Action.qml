import QtQuick
import "../../common"

// Capsule button: text, or a round icon when only `symbol` is given.
Rectangle {
    id: root
    property string label
    property string symbol
    property bool primary: false
    property int size: 34
    signal clicked()
    implicitWidth: label ? caption.implicitWidth + (symbol ? 48 : 32) : size
    implicitHeight: size
    radius: height / 2
    color: primary ? (mouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent) : mouse.containsMouse ? "#2effffff" : "#18ffffff"
    scale: mouse.pressed ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: 90 } }
    Row {
        anchors.centerIn: parent
        spacing: 6
        Icon { visible: !!root.symbol; text: root.symbol; size: root.size * 0.5; color: root.primary ? "#10141a" : "white"; anchors.verticalCenter: parent.verticalCenter }
        Text {
            id: caption
            visible: !!root.label
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            textFormat: Text.PlainText
            color: root.primary ? "#10141a" : "white"
            font.family: Theme.ui
            font.pixelSize: 13
            font.weight: root.primary ? Font.DemiBold : Font.Medium
        }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
