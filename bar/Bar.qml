import QtQuick
import Quickshell
import QtQuick.Effects
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import qs.common
import "../stage/menus"
import qs.views

PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    exclusiveZone: implicitHeight
    color: "transparent"
    WlrLayershell.namespace: "kabuk-bar"
    mask: Region {
        Region {
            x: leftBox.x
            y: leftBox.y + leftRow.y
            width: leftBox.width
            height: leftRow.height
        }
        Region {
            item: status
        }
        Region { item: topEdge }
    }
    // Resting the pointer on the middle of the top edge drops the dashboard.
    Item {
        id: topEdge
        anchors.horizontalCenter: parent.horizontalCenter
        width: 560
        height: 5
        HoverHandler { id: topHover; onHoveredChanged: Ui.atEdge = hovered }
        Timer { running: topHover.hovered; interval: 110; onTriggered: Ui.peek() }
    }
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker {
        objects: [bar.sink].filter(Boolean)
    }
    readonly property int current: Hyprland.monitorFor(screen)?.activeWorkspace?.id ?? 1
    readonly property var spaces: Hyprland.workspaces.values
    readonly property var workspaceIds: [...new Set([1, 2, 3, 4, 5, ...spaces.map(w => w.id).filter(id => id > 0)])].sort((a, b) => a - b)
    function select(n) {
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + n + " })");
    }
    component Capsule: Rectangle {
        anchors.bottom: parent.bottom
        height: Theme.barHeight
        radius: height / 2
        color: Theme.glass
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#e6000000"; shadowBlur: 0.35; shadowVerticalOffset: 1 }
    }
    Capsule {
        id: leftBox
        x: Theme.margin
        width: Math.min(leftRow.width, Math.max(0, topEdge.x-x))
        clip: true
        Row {
            id: leftRow
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: MenuBarState.ids
                Rectangle {
                    id: title
                    required property int index
                    required property string modelData
                    readonly property real screenX: leftBox.x + x
                    function record() { MenuBarState.positions[modelData] = screenX }
                    Component.onCompleted: record()
                    onScreenXChanged: record()
                    width: label.width + 20
                    height: 28
                    radius: 14
                    color: Ui.view === "menu" && (Ui.menu === modelData || hover.hovered) ? "#29ffffff" : "transparent"
                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: ["\uf179", Wins.appName(Ui.view === "menu" ? MenuBarState.target : Wins.active) || "Finder", "Dosya", "Düzen", "Görünüm", "Pencere", "Yardım"][title.index]
                        width: Math.min(implicitWidth, title.index === 1 ? Math.max(20, topEdge.x - leftBox.x - 450) : implicitWidth)
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: title.index === 0 ? Theme.font : Theme.ui
                        font.pixelSize: title.index === 0 ? 17 : 14
                        font.weight: title.index === 1 ? Font.Bold : Font.Medium
                        color: "white"
                    }
                    HoverHandler {
                        id: hover
                        onHoveredChanged: if (hovered && Ui.view === "menu") MenuBarState.show(title.modelData,title.screenX,null)
                    }
                    TapHandler { onTapped: Ui.view === "menu" && Ui.menu === title.modelData ? Ui.close() : MenuBarState.show(title.modelData,title.screenX,null) }
                }
            }
        }
    }
    component StatusIcon: Rectangle {
        property alias text: glyph.text
        property alias size: glyph.size
        property alias family: glyph.font.family
        property bool menuOpen: false
        width: Theme.body * 2
        height: width
        radius: width / 2
        Behavior on color { ColorAnimation { duration: 120 } }
        color: hover.hovered || menuOpen ? Theme.hover : "transparent"
        HoverHandler {
            id: hover
        }
        Icon {
            id: glyph
            anchors.centerIn: parent
        }
    }
    Capsule {
        id: rightBox
        anchors.right: parent.right
        anchors.rightMargin: Theme.margin
        width: status.width
        Row {
            id: status
            anchors.centerIn: parent
            spacing: 0
            Repeater {
                model: SystemTray.items
                Image {
                    id: tray
                    required property var modelData
                    width: Theme.body * 2
                    height: width
                    Rectangle {
                        anchors.fill: parent
                        z: -1
                        radius: width / 2
                        Behavior on color { ColorAnimation { duration: 120 } }
                        color: trayHover.hovered ? Theme.hover : "transparent"
                    }
                    HoverHandler {
                        id: trayHover
                    }
                    fillMode: Image.Pad
                    sourceSize: Qt.size(Theme.title, Theme.title)
                    source: modelData.icon
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: e => {
                            if (e.button === Qt.RightButton || tray.modelData.onlyMenu) {
                                const p = tray.mapToItem(bar.contentItem, 0, tray.height);
                                MenuBarState.show("tray", p.x, tray.modelData);
                            } else
                                tray.modelData.activate();
                        }
                    }
                }
            }
            Item {
                width: bar.workspaceIds.length * 14
                height: 28
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    anchors.fill: parent; radius: height/2
                    color: workspaceHover.hovered ? Theme.hover : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
                HoverHandler { id: workspaceHover }
                WheelHandler {
                    onWheel: e => bar.select(bar.workspaceIds[(bar.workspaceIds.indexOf(bar.current) + bar.workspaceIds.length + (e.angleDelta.y > 0 ? -1 : 1)) % bar.workspaceIds.length])
                }
                Row {
                    Repeater {
                        model: bar.workspaceIds
                        Item {
                            required property int modelData
                            width: 14; height: 28
                            Rectangle { anchors.centerIn: parent; width: 5; height: 5; radius: 3; color: "#99ffffff" }
                            TapHandler { onTapped: bar.select(parent.modelData) }
                        }
                    }
                }
                Rectangle {
                    readonly property real targetX: bar.workspaceIds.indexOf(bar.current)*14 + 2
                    x: targetX
                    Behavior on x { Gel {} }
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10 + Math.min(9,Math.abs(targetX-x)*0.3)
                    height: 6; radius: 3; color: "white"
                }
            }
            StatusIcon {
                readonly property var device: Networking.devices.values.find(d => d.connected)
                text: device ? (device.type === DeviceType.Wifi ? "wifi" : "lan") : "link_off"
                size: Theme.title
                TapHandler {
                    onTapped: Ui.toggle("control")
                }
            }
            StatusIcon {
                text: bar.sink?.audio?.muted ? "volume_off" : "volume_up"
                size: Theme.title
                TapHandler {
                    onTapped: Ui.toggle("control")
                }
                WheelHandler {
                    onWheel: e => {
                        const audio = bar.sink?.audio;
                        if (audio)
                            audio.volume = Math.max(0, Math.min(1, audio.volume + Math.sign(e.angleDelta.y) * 0.05));
                    }
                }
            }
            StatusIcon {
                text: "tune"
                menuOpen: Ui.view === "control"
                TapHandler { onTapped: Ui.toggle("control") }
            }
            Text {
                height: 28
                verticalAlignment: Text.AlignVCenter
                width: 130
                horizontalAlignment: Text.AlignHCenter
                anchors.verticalCenter: parent.verticalCenter
                text: clock.date.toLocaleString(Qt.locale("tr_TR"), "d MMM ddd HH:mm")
                font.family: Theme.ui
                font.features: ({ "tnum": 1 })
                font.pixelSize: 14
                color: "white"
                Rectangle {
                    z: -1
                    anchors.centerIn: parent
                    width: parent.width; height: 28; radius: 14
                    color: dateHover.hovered ? Theme.hover : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
                Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 4; radius: 2; color: "white"; visible: Notifs.list.length > 0 }
                HoverHandler { id: dateHover }
                TapHandler { onTapped: Ui.toggle("notices") }
            }
        }
    }
}
