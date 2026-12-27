import QtQuick
import qs.common

// One group of settings: a title, something on the right of it, and the content below.
Rectangle {
    id: root
    required property string glyph
    required property string title
    property string note
    property alias side: corner.data
    default property alias content: body.data
    readonly property int pad: 18

    radius: 20
    color: Qt.rgba(1, 1, 1, 0.055)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.06)
    implicitHeight: column.height + 2 * pad

    Column {
        id: column
        x: root.pad; y: root.pad
        width: root.width - 2 * root.pad
        spacing: 14
        Item {
            width: parent.width
            height: 24
            Icon { id: mark; anchors.verticalCenter: parent.verticalCenter; size: 19; color: Theme.dim; text: root.glyph }
            Yazi {
                id: heading
                anchors { left: mark.right; leftMargin: 9; verticalCenter: parent.verticalCenter }
                text: root.title
                font { pixelSize: 14; weight: Font.DemiBold }
            }
            Item {
                id: corner
                anchors { right: parent.right; left: heading.right; leftMargin: 12; top: parent.top; bottom: parent.bottom }
            }
        }
        Column { id: body; width: parent.width; spacing: 14 }
        Yazi {
            visible: !!text
            width: parent.width
            text: root.note
            font.pixelSize: 12
            color: Theme.dim
            wrapMode: Text.WordWrap
        }
    }
}
