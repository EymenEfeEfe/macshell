import QtQuick
import qs.common

// Segmented control: one of a few choices, with a white pill that slides to it.
Rectangle {
    id: root
    required property var choices // [{ text, value }]
    property var value
    signal chosen(value: var)
    readonly property int current: choices.findIndex(c => c.value === value)
    readonly property real cell: (width - 6) / choices.length

    implicitHeight: 38
    radius: height / 2
    color: Qt.rgba(1, 1, 1, 0.07)
    activeFocusOnTab: true
    Accessible.role: Accessible.PageTabList
    Keys.onLeftPressed: if (current > 0) chosen(choices[current - 1].value)
    Keys.onRightPressed: if (current < choices.length - 1) chosen(choices[current + 1].value)

    Rectangle {
        visible: root.current >= 0
        x: 3 + root.cell * Math.max(0, root.current)
        y: 3
        width: root.cell
        height: root.height - 6
        radius: height / 2
        color: "#f4f4f6"
        Behavior on x { Gel {} }
    }
    Row {
        x: 3; y: 3
        Repeater {
            model: root.choices
            Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool selected: index === root.current
                width: root.cell
                height: root.height - 6
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.text
                Yazi {
                    anchors.centerIn: parent
                    text: cell.modelData.text
                    font.weight: cell.selected ? Font.DemiBold : Font.Medium
                    color: cell.selected ? "#17181a" : hover.hovered ? Theme.text : Theme.dim
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { if (!cell.selected) root.chosen(cell.modelData.value) } }
            }
        }
    }
    Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border { width: 2; color: Theme.accent } visible: root.activeFocus }
}
