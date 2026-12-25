import QtQuick
import qs.common
Item {
    id: panel
    property var rows: []
    property int current: -1
    property bool blink
    property real maxHeight
    signal hoverRow(int i)
    signal choose(int i)
    width: Math.min(480, Math.max(164,...rows.map(r => metrics.advanceWidth(r.text || "") + metrics.advanceWidth(r.shortcut || "") + 62)))
    height: Math.min(maxHeight, list.contentHeight + 12)
    FontMetrics { id: metrics; font.family: Theme.ui; font.pixelSize: 13 }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    ListView {
        id: list
        anchors.fill: parent
        anchors.margins: 6
        clip: true
        model: panel.rows
        currentIndex: panel.current
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: cell
            required property int index
            required property var modelData
            width: list.width
            height: modelData.separator ? 11 : 24
            radius: 8
            color: panel.current === index && !panel.blink && !modelData.separator && modelData.enabled !== false ? Theme.accent : "transparent"
            opacity: modelData.enabled === false ? 0.35 : 1
            Rectangle { visible: !!cell.modelData.separator; anchors.centerIn: parent; width: parent.width-10; height: 1; color: "#1fffffff" }
            component Label: Text { anchors.verticalCenter: parent.verticalCenter; color: "white"; font.family: Theme.ui; font.pixelSize: 13; textFormat: Text.PlainText }
            Label { x: 4; text: cell.modelData.checked ? "✓" : "" }
            Label { x: 20; width: Math.max(0,end.x-x-8); elide: Text.ElideRight; text: cell.modelData.text || "" }
            Label { id: end; anchors.right: parent.right; anchors.rightMargin: 8; opacity: 0.55; text: cell.modelData.children || cell.modelData.branch ? "›" : cell.modelData.shortcut || "" }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: panel.hoverRow(cell.index)
                onClicked: panel.choose(cell.index)
            }
        }
    }
    function offset(i) { return 6 + rows.slice(0,i).reduce((n,r) => n+(r.separator ? 11 : 24),0)-list.contentY }
}
