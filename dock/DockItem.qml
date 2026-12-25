import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import qs.common

Item {
    id: root

    property var modelData: ({})
    required property bool capture
    required property bool trashFull
    signal menuRequested()
    signal reordered(real dx)
    required property int index
    required property int iconSize
    required property real magRadius
    required property real hoverRelX
    required property bool hoveringDock
    required property int windowCount
    required property bool isActive

    signal hovered(Item item, string label)
    signal unhovered(Item item)
    signal leftClicked(var itemData)
    signal middleClicked(var itemData)
    signal pointerMoved(real itemX, real itemY)
    signal pointerPressed(real itemX, real itemY, bool down)

    readonly property bool isDivider: root.modelData.kind === "divider"
    readonly property bool isSpotlight: root.modelData.kind === "spotlight"

    readonly property real dist: Math.abs(root.hoverRelX - (root.modelData.restRelCenterX ?? 0))
    readonly property real norm: dist < root.magRadius ? dist / root.magRadius : 1
    readonly property real targetScale: (root.hoveringDock && !root.isDivider)
        ? 1 + 0.45 * 0.5 * (1 + Math.cos(Math.PI * norm))
        : 1

    property real animScale: root.targetScale
    Behavior on animScale {
        SpringAnimation {
            spring: 6.4
            damping: 0.48
            mass: 0.72
            epsilon: 0.002
        }
    }

    property real bounceY: 0
    readonly property real displaySize: root.isDivider ? 1 : (root.iconSize * root.animScale)

    property real arrival: 0
    Component.onCompleted: arrival = 1
    Behavior on arrival { Gel { epsilon: 0.002 } }
    width: root.isDivider ? 1 : Math.max(1, Math.round(root.iconSize * root.animScale * arrival))
    height: root.iconSize

    function triggerBounce(): void {
        if (root.isDivider)
            return;
        bounceAnim.restart();
    }

    SequentialAnimation {
        id: bounceAnim
        NumberAnimation {
            target: root
            property: "bounceY"
            from: 0
            to: -22
            duration: 130
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "bounceY"
            to: 0
            duration: 140
            easing.type: Easing.InQuad
        }
        NumberAnimation {
            target: root
            property: "bounceY"
            to: -11
            duration: 100
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "bounceY"
            to: 0
            duration: 110
            easing.type: Easing.InQuad
        }
    }

    // Thin vertical divider between dock sections.
    Rectangle {
        visible: root.isDivider
        anchors.centerIn: parent
        width: 1
        height: 36
        radius: 0.5
        color: Qt.rgba(1, 1, 1, 0.22)
    }

    // Magnifying icon container growing upward from the dock baseline.
    Item {
        id: visual
        visible: !root.isDivider
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -root.bounceY
        width: root.displaySize
        height: root.displaySize
        scale: mouseArea.pressed ? 0.94 : 1

        Behavior on scale { Gel { epsilon: 0.002 } }

        // Spotlight button surface.
        Rectangle {
            visible: root.isSpotlight
            anchors.fill: parent
            anchors.margins: 2
            radius: Math.round(width * 0.28)
            color: mouseArea.containsMouse
                ? Qt.rgba(1, 1, 1, 0.22)
                : Qt.rgba(1, 1, 1, 0.13)
            Behavior on color {
                ColorAnimation { duration: Theme.fast }
            }
        }

        Icon {
            visible: root.isSpotlight
            anchors.centerIn: parent
            text: "search"
            size: Math.round(visual.width * 0.52)
            color: Theme.text
        }

        // App icon fallback tile when desktop icon is missing.
        Rectangle {
            visible: !root.isSpotlight && !appImg.visible
            anchors.fill: parent
            anchors.margins: 2
            radius: Math.round(width * 0.26)
            color: Qt.rgba(1, 1, 1, 0.12)
        }

        ClippingRectangle {
            id: picture
            visible: root.modelData.kind === "min"
            anchors.centerIn: parent
            readonly property rect bounds: Wins.geometry(root.modelData.win)
            readonly property real aspect: bounds.height > 0 ? bounds.width/bounds.height : 1
            width: visual.width * Math.min(1,aspect)
            height: visual.height / Math.max(1,aspect)
            radius: 6
            color: Theme.raised
            ScreencopyView {
                anchors.fill: parent
                live: false
                paintCursor: false
                captureSource: picture.visible && root.capture ? root.modelData.win?.wayland ?? null : null
            }
        }
        Image {
            id: appImg
            visible: !root.isSpotlight && source.toString().length > 0 && status === Image.Ready
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: picture.visible ? parent.width * 0.4 : parent.width
            height: width
            source: root.modelData.kind === "trash" ? Quickshell.iconPath(root.trashFull ? "user-trash-full" : "user-trash") : root.isSpotlight ? "" : (root.modelData.iconPath ?? "")
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            asynchronous: true
            sourceSize: Qt.size(96, 96)
        }

        Icon {
            visible: !root.isSpotlight && !appImg.visible
            anchors.centerIn: parent
            text: "apps"
            size: Math.round(visual.width * 0.52)
            color: Theme.text
        }
    }

    // Running indicator dot pinned beneath the icon.
    Rectangle {
        visible: !root.isDivider && !root.isSpotlight && root.windowCount > 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.iconSize + 3
        width: 4
        height: 4
        radius: 2
        color: root.isActive ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.65)
    }

    MouseArea {
        id: mouseArea
        visible: !root.isDivider
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -8
        width: Math.max(root.iconSize, root.displaySize) + 4
        height: Math.max(root.iconSize, root.displaySize) + 18
        hoverEnabled: true
        property real pressX
        property bool moved
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        onEntered: root.hovered(root, root.modelData.win?.title || root.modelData.name || "")
        onExited: root.unhovered(root)
        onPositionChanged: mouse => {
            const p = mouseArea.mapToItem(root, mouse.x, mouse.y);
            root.pointerMoved(p.x, p.y);
            if ((pressedButtons & Qt.LeftButton) && root.modelData.pinned) {
                const px = mapToItem(null, mouse.x, mouse.y).x
                const dx = px - pressX
                if (Math.abs(dx) >= root.iconSize + 6) {
                    moved = true
                    pressX = px
                    root.reordered(dx)
                }
            }
        }
        onPressed: mouse => {
            pressX = mapToItem(null,mouse.x,mouse.y).x
            moved = false
            const p = mouseArea.mapToItem(root, mouse.x, mouse.y);
            root.pointerPressed(p.x, p.y, true);
        }
        onReleased: mouse => {
            const dx = mapToItem(null,mouse.x,mouse.y).x - pressX
            if (mouse.button === Qt.LeftButton && root.modelData.pinned && !moved && Math.abs(dx)>16) { moved=true; root.reordered(dx) }
            const p = mouseArea.mapToItem(root, mouse.x, mouse.y);
            root.pointerPressed(p.x, p.y, false);
        }
        onCanceled: root.pointerPressed(-1000, -1000, false)
        onClicked: mouse => {
            if (moved) return
            if (mouse.button === Qt.RightButton) { root.menuRequested(); return }
            if (mouse.button === Qt.MiddleButton) {
                root.middleClicked(root.modelData);
            } else {
                root.leftClicked(root.modelData);
            }
        }
    }
}
