import QtQuick
import QtQuick.Shapes
import qs.common
import "../parts"

Item {
    id: root

    property bool live: false
    property bool _readyToAnimate: false

    implicitWidth: 332
    implicitHeight: 160

    StatsData {
        id: stats
        live: root.live
    }

    function formatGb(gb: real): string {
        if (gb >= 100)
            return Math.round(gb) + " GB";
        return gb.toFixed(1).replace(".", ",") + " GB";
    }

    onLiveChanged: {
        root._readyToAnimate = false;
        if (root.live) {
            Qt.callLater(() => {
                if (root.live)
                    root._readyToAnimate = true;
            });
        }
    }

    Component.onCompleted: {
        if (root.live) {
            Qt.callLater(() => {
                if (root.live)
                    root._readyToAnimate = true;
            });
        }
    }

    component StatRing: Column {
        id: ring

        required property string label
        required property string iconName
        required property bool ready
        required property real value
        required property string detail

        readonly property bool animate: root.live && root._readyToAnimate
        readonly property real targetValue: ring.animate && ring.ready
            ? Math.max(0, Math.min(100, ring.value))
            : 0
        readonly property bool danger: ring.shownValue > 90

        property real shownValue: ring.targetValue
        Behavior on shownValue {
            enabled: ring.animate
            NumberAnimation {
                duration: Theme.morph
                easing.type: Easing.OutCubic
            }
        }

        width: 72
        spacing: 0

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: ring.label
            font.pixelSize: 11
            font.weight: Font.Medium
            color: Theme.dim
        }

        Item {
            width: parent.width
            height: 6
        }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 58
            height: 58

            // A stroked translucent path shows its seams, a border does not.
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 6
                border.color: Qt.rgba(1, 1, 1, 0.16)
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: ring.shownValue <= 0.2
                        ? "transparent"
                        : (ring.danger ? Theme.danger : Theme.text)
                    strokeWidth: 6
                    capStyle: ShapePath.RoundCap

                    PathAngleArc {
                        centerX: 29
                        centerY: 29
                        radiusX: 26
                        radiusY: 26
                        startAngle: -90
                        sweepAngle: Math.max(0.01, Math.min(359.99, ring.shownValue * 3.6))
                    }
                }
            }

            Icon {
                anchors.centerIn: parent
                text: ring.iconName
                size: 22
                color: ring.danger ? Theme.danger : Theme.text
            }
        }

        Item {
            width: parent.width
            height: 7
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: ring.ready ? ("%" + Math.round(ring.value)) : "—"
            textFormat: Text.PlainText
            font.family: Theme.ui
            font.pixelSize: 15
            font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
            color: ring.ready && ring.value > 90 ? Theme.danger : Theme.text
        }

        Item {
            width: parent.width
            height: 1
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: ring.detail
            textFormat: Text.PlainText
            font.family: Theme.ui
            font.pixelSize: 11
            font.features: ({ "tnum": 1 })
            color: Theme.dim
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: stats.gpuAvailable ? 4 : 16

        StatRing {
            label: "İşlemci"
            iconName: "memory"
            ready: stats.cpuReady
            value: stats.cpuUsage
            detail: stats.cpuTempAvailable ? (stats.cpuTemp + "°") : "—"
        }

        StatRing {
            visible: stats.gpuAvailable
            label: "Ekran kartı"
            iconName: "developer_board"
            ready: stats.gpuAvailable
            value: stats.gpuUsage
            detail: stats.gpuTempAvailable ? (stats.gpuTemp + "°") : "—"
        }

        StatRing {
            label: "Bellek"
            iconName: "memory_alt"
            ready: stats.memReady
            value: stats.memUsage
            detail: stats.memReady ? root.formatGb(stats.memUsedGb) : "—"
        }

        StatRing {
            label: "Disk"
            iconName: "hard_drive"
            ready: stats.diskReady
            value: stats.diskUsage
            detail: stats.diskReady ? root.formatGb(stats.diskUsedGb) : "—"
        }
    }
}
