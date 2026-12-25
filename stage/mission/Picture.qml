import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import qs.common

// A window as it looks on screen: its picture under its title bar.
Item {
    id: root
    property var win
    property bool live
    property real radius: 10
    readonly property alias ready: view.hasContent
    readonly property real unit: height / Math.max(1, Wins.frame(win).height)
    readonly property real bar: Wins.hasBar(win) ? Wins.barHeight * unit : 0
    Rectangle {
        id: mask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }
    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mask
        }
        Rectangle { anchors.fill: parent; color: "#c8121214"; visible: view.hasContent }
        Rectangle {
            width: parent.width
            height: root.bar
            color: "#29292b"
            visible: root.bar > 0
            Item {
                width: 80; height: Wins.barHeight
                scale: root.unit
                transformOrigin: Item.TopLeft
                Repeater {
                    model: ["#ff5f57", "#febc2e", "#28c840"]
                    Rectangle {
                        required property int index
                        required property string modelData
                        x: 11 + index * 21; y: 7.5; width: 13; height: 13; radius: 7
                        color: modelData
                    }
                }
            }
        }
        ScreencopyView {
            id: view
            y: root.bar
            width: parent.width
            height: parent.height - root.bar
            captureSource: root.win?.wayland ?? null
            live: root.live
            paintCursor: false
        }
    }
    Rectangle { anchors.fill: parent; radius: root.radius; color: "transparent"; border.color: "#2effffff"; visible: view.hasContent }
}
