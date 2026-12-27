import QtQuick
import qs.common

// Slider from 0 to 1. `moved` while dragging, `committed` when let go: only then the mouse is written to.
Item {
    id: root
    property real value: 0
    property real step: 0.02 // for the arrow keys
    // Colors along the track, or empty for the plain one that fills up to the knob.
    property var ramp: []
    property color knobColor: "white"
    readonly property bool dragging: area.pressed
    signal moved(value: real)
    signal committed()

    implicitHeight: 28
    opacity: enabled ? 1 : 0.4
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    function nudge(d: real): void { moved(Math.max(0, Math.min(1, value + d))); committed() }
    Keys.onLeftPressed: nudge(-step)
    Keys.onRightPressed: nudge(step)

    readonly property real usable: width - 24
    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.ramp.length ? 12 : 6
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.13)
        Rectangle {
            visible: !root.ramp.length
            width: 12 + root.value * root.usable
            height: parent.height
            radius: parent.radius
            color: "#f4f4f6"
        }
        Rectangle {
            visible: root.ramp.length > 0
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.000; color: "#ff0000" }
                GradientStop { position: 0.167; color: "#ffff00" }
                GradientStop { position: 0.333; color: "#00ff00" }
                GradientStop { position: 0.500; color: "#00ffff" }
                GradientStop { position: 0.667; color: "#0000ff" }
                GradientStop { position: 0.833; color: "#ff00ff" }
                GradientStop { position: 1.000; color: "#ff0000" }
            }
        }
    }
    Rectangle {
        x: root.value * root.usable
        anchors.verticalCenter: parent.verticalCenter
        width: 24; height: 24; radius: 12
        color: "white"
        border { width: 1; color: Qt.rgba(0, 0, 0, 0.25) }
        scale: area.pressed ? 1.14 : 1
        Behavior on scale { Gel { epsilon: 0.002 } }
        Rectangle { anchors.centerIn: parent; width: 14; height: 14; radius: 7; visible: root.ramp.length > 0; color: root.knobColor }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function put(x: real): void { root.moved(Math.max(0, Math.min(1, (x - 12) / root.usable))) }
        onPressed: e => put(e.x)
        onPositionChanged: e => put(e.x)
        onReleased: root.committed()
        onCanceled: root.committed()
    }
}
