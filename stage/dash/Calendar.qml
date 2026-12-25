import QtQuick
import qs.common
import "../parts"

Item {
    id: root
    property bool live
    readonly property var turkish: Qt.locale("tr_TR")
    property date today: new Date()
    property date month: new Date(today.getFullYear(), today.getMonth(), 1)
    function reset() {
        today = new Date()
        month = new Date(today.getFullYear(), today.getMonth(), 1)
    }
    function turn(step) {
        month = new Date(month.getFullYear(), month.getMonth() + step, 1)
        slide.from = step * 22
        slide.restart()
    }
    onLiveChanged: {
        if (live) reset()
        else { slide.stop(); days.x = 0 }
    }
    Timer {
        running: root.live
        interval: new Date(root.today.getFullYear(), root.today.getMonth(), root.today.getDate()+1) - root.today + 10
        onTriggered: {
            const following = root.today.getMonth() === root.month.getMonth() && root.today.getFullYear() === root.month.getFullYear()
            if (following) root.reset()
            else root.today = new Date()
            restart()
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        // Fine-grained wheels send many small steps; one month per full notch.
        property real rest: 0
        onWheel: e => {
            rest += e.angleDelta.y
            if (Math.abs(rest) < 120) return
            root.turn(rest > 0 ? -1 : 1)
            rest = 0
        }
    }
    Label {
        x: 16; y: 16; height: 36; width: parent.width-108
        verticalAlignment: Text.AlignVCenter
        font.family: Theme.display; font.pixelSize: 23; font.weight: Font.DemiBold
        text: root.month.toLocaleDateString(root.turkish, "MMMM yyyy")
        TapHandler { onTapped: root.reset() }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 16; y: 16
        Repeater {
            model: ["chevron_left", "chevron_right"]
            Icon {
                required property string modelData
                required property int index
                width: 32; height: 36; text: modelData
                TapHandler { onTapped: root.turn(parent.index ? 1 : -1) }
            }
        }
    }
    Item {
        x: 16; y: 62; width: parent.width-32; height: parent.height-y-16
        clip: true
        Row {
            Repeater {
                model: 7
                Label {
                    required property int index
                    width: root.width/7 - 32/7; horizontalAlignment: Text.AlignHCenter
                    text: new Date(2024,0,1+index).toLocaleDateString(root.turkish,"ddd").charAt(0)
                    font.pixelSize: 12; color: Theme.dim
                }
            }
        }
        Grid {
            id: days
            y: 20; columns: 7
            Repeater {
                model: 42
                Item {
                    required property int index
                    readonly property date day: new Date(root.month.getFullYear(), root.month.getMonth(),
                        index + 1 - (root.month.getDay()+6)%7)
                    readonly property bool current: day.toDateString() === root.today.toDateString()
                    width: (root.width-32)/7; height: (root.height-98)/6
                    Rectangle { anchors.centerIn: parent; width: 32; height: 32; radius: 16; color: "white"; visible: parent.current }
                    Label {
                        anchors.centerIn: parent; text: parent.day.getDate()
                        color: parent.current ? "#202124" : Theme.text
                        opacity: parent.day.getMonth() === root.month.getMonth() ? 1 : 0.35
                        font.features: ({ "tnum": 1 })
                    }
                }
            }
        }
        NumberAnimation { id: slide; target: days; property: "x"; to: 0; duration: 150; easing.type: Easing.OutCubic }
    }
}
