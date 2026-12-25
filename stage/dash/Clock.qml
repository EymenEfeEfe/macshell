import QtQuick
import qs.common

Item {
    id: root
    property bool live
    property real seconds
    function sample() {
        const now = new Date()
        seconds = now.getHours()*3600 + now.getMinutes()*60 + now.getSeconds() + now.getMilliseconds()/1000
    }
    onLiveChanged: if (live) sample()
    FrameAnimation { running: root.live; onTriggered: root.sample() }

    Repeater {
        model: 60
        Item {
            required property int index
            anchors.fill: parent
            rotation: index * 6
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 16
                width: parent.index % 5 === 0 ? 2 : 1
                height: parent.index % 5 === 0 ? 9 : 4
                radius: 1
                color: parent.index % 5 === 0 ? Theme.text : Theme.dim
            }
        }
    }
    component Hand: Rectangle {
        required property real angle
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - height
        transformOrigin: Item.Bottom
        rotation: angle
        radius: width/2
        color: "white"
    }
    Hand { angle: root.seconds/120; width: 5; height: 34 }
    Hand { angle: root.seconds/10; width: 3; height: 50 }
    Hand { angle: root.seconds*6; width: 1.5; height: 58; color: Theme.accent }
    Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 4; color: Theme.accent }
}
