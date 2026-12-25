import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.common
import "../parts"

Item {
    id: root
    property bool live
    property int minutes: -1
    FileView {
        id: uptime
        path: root.live ? "/proc/uptime" : ""
        onLoaded: root.minutes = Math.floor(parseFloat(text()) / 60)
    }
    Timer { running: root.live; repeat: true; interval: 60000; onTriggered: uptime.reload() }
    Column {
        anchors.centerIn: parent
        width: parent.width - 32
        spacing: 4
        ClippingRectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 72; height: 72; radius: 36; color: Theme.hover
            Icon { anchors.centerIn: parent; visible: avatar.status !== Image.Ready; text: "person"; size: 40 }
            Image {
                id: avatar
                anchors.fill: parent
                source: "file://" + Quickshell.env("HOME") + "/.face"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            font.family: Theme.display; font.pixelSize: 20; font.weight: Font.DemiBold
            text: Quickshell.env("USER") || Quickshell.env("LOGNAME")
        }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 12; color: Theme.dim; font.features: ({ "tnum": 1 })
            text: root.minutes >= 0 ? "Açık: " + Math.floor(root.minutes/60) + " sa " + root.minutes%60 + " dk" : "Açık: —"
        }
    }
}
