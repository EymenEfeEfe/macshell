import QtQuick
import qs.glass
import "parts"
import Quickshell
import qs.common

Item {
    id: root

    signal done()

    readonly property var actions: [
        { label: "Kilitle", icon: "lock", command: [Quickshell.shellPath("bin/kilitle")], confirm: false },
        { label: "Uyku", icon: "bedtime", command: ["systemctl", "suspend"], confirm: false },
        { label: "Oturumu kapat", icon: "logout", command: ["hyprctl", "dispatch", "hl.dsp.exit()"], confirm: true },
        { label: "Yeniden başlat", icon: "restart_alt", command: ["systemctl", "reboot"], confirm: true },
        { label: "Kapat", icon: "power_settings_new", command: ["systemctl", "poweroff"], confirm: true }
    ]

    property int selectedIndex: 0
    property int armedIndex: -1

    required property Backdrop backdrop
    property bool open
    readonly property bool active: open || glass.lens > 0
    visible: active
    enabled: open
    onOpenChanged: if (open) activate()

    function activate(): void {
        root.selectedIndex = 0;
        root.armedIndex = -1;
        root.forceActiveFocus();
    }

    function moveSelection(delta: int): void {
        const count = root.actions.length;
        const next = (root.selectedIndex + delta + count) % count;
        if (next !== root.armedIndex)
            root.armedIndex = -1;
        root.selectedIndex = next;
    }

    function trigger(index: int): void {
        if (index < 0 || index >= root.actions.length)
            return;
        const item = root.actions[index];
        root.selectedIndex = index;
        if (item.confirm && root.armedIndex !== index) {
            root.armedIndex = index;
            return;
        }
        root.armedIndex = -1;
        Quickshell.execDetached(item.command);
        root.done();
    }

    Keys.onLeftPressed: root.moveSelection(-1)
    Keys.onRightPressed: root.moveSelection(1)
    Keys.onUpPressed: root.moveSelection(-1)
    Keys.onDownPressed: root.moveSelection(1)
    Keys.onTabPressed: event => {
        root.moveSelection(1);
        event.accepted = true;
    }
    Keys.onBacktabPressed: event => {
        root.moveSelection(-1);
        event.accepted = true;
    }
    Keys.onReturnPressed: root.trigger(root.selectedIndex)
    Keys.onEnterPressed: root.trigger(root.selectedIndex)
    Keys.onSpacePressed: root.trigger(root.selectedIndex)
    Keys.onEscapePressed: root.done()

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.38 * Math.max(0, Math.min(1, glass.lens))
    }
    PieceGlass {
        id: glass
        anchors.fill: parent
        backdrop: root.backdrop
        pieces: Array.from({length: circles.count}, (_,i) => circles.itemAt(i))
    }
    Repeater {
        id: circles
        model: root.actions
        Piece {
            id: circle
            required property var modelData
            required property int index
            corner: 38
            bloom: true
            expanded: root.open
            sourcePoint: Qt.point(root.width/2,root.height/2)
            destination: Qt.rect(root.width/2+(index-2)*126-38,root.height/2-38,76,76)
            Rectangle {
                anchors.fill: parent
                radius: width/2
                color: root.armedIndex === circle.index ? "#88db393f" : root.selectedIndex === circle.index || hover.hovered ? Theme.hover : "transparent"
                Icon { anchors.centerIn: parent; text: circle.modelData.icon; size: 29 }
                HoverHandler { id: hover }
                TapHandler { onTapped: root.trigger(circle.index) }
            }
            Label {
                anchors.top: parent.bottom
                anchors.topMargin: 10
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.armedIndex === circle.index ? "Emin misin?" : circle.modelData.label
                style: Text.Outline
                styleColor: "#b3000000"
            }
        }
    }
}
