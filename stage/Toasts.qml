import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import qs.common
import qs.glass
import qs.views

Item {
    id: root

    required property Backdrop backdrop
    property bool open: false
    property bool active: false
    readonly property Item hitItem: root.active ? hitBox : null

    readonly property int cardWidth: 380
    readonly property int cardRadius: 24
    readonly property int edgeMargin: 12
    readonly property int topOffset: Theme.barHeight + root.edgeMargin
    readonly property int padH: 14
    readonly property int padV: 13
    readonly property int dismissThreshold: 96

    readonly property Notification liveNotif: Notifs.current

    // Cached snapshot so the exit animation keeps the last content after Notifs.current turns null.
    property Notification _cachedNotif: null
    property int _cachedId: -1
    property string _cachedAppName: ""
    property string _cachedSummary: ""
    property string _cachedBody: ""
    property string _cachedVisualSource: ""
    property bool _cachedIsCritical: false
    property var _cachedActions: []

    property bool _shown: false
    property bool _pulsing: false
    property real contentAlpha: 0
    property real glassGlow: 0
    property point glassPointer: Qt.point(-1000, -1000)

    property bool _dragging: false
    property real dragOffset: 0
    Behavior on dragOffset {
        enabled: !root._dragging
        Gel {}
    }

    readonly property real baseH: Math.max(68, contentCol.implicitHeight + root.padV * 2)
    readonly property real settledX: root.width - root.edgeMargin - root.cardWidth
    readonly property real entryX: root.width + 20

    readonly property real targetBaseX: root._shown
        ? (root.settledX - (root._pulsing ? 8 : 0))
        : root.entryX
    readonly property real targetBaseY: root.topOffset - (root._pulsing ? 4 : 0)
    readonly property real targetBaseW: root._shown
        ? (root.cardWidth + (root._pulsing ? 16 : 0))
        : Math.round(root.cardWidth * 1.18)
    readonly property real targetBaseH: root.baseH + (root._pulsing ? 8 : 0)

    property real baseX: root.targetBaseX
    Behavior on baseX { Gel {} }

    property real baseY: root.targetBaseY
    Behavior on baseY { Gel {} }

    property real baseW: root.targetBaseW
    Behavior on baseW { Gel {} }

    property real animH: root.targetBaseH
    Behavior on animH { Gel {} }

    property real glassLens: root._shown ? 1 : 0
    Behavior on glassLens { Gel { epsilon: 0.002 } }

    Behavior on glassGlow { Gel { epsilon: 0.002 } }

    readonly property real dragStretch: root.dragOffset > 0 ? Math.min(18, root.dragOffset * 0.1) : 0
    readonly property real cardX: root.baseX + root.dragOffset
    readonly property real cardY: root.baseY
    readonly property real cardW: root.baseW + root.dragStretch
    readonly property real cardH: root.animH

    visible: root.active

    function _resolveSource(value: string): string {
        if (!value)
            return "";
        if (value.startsWith("image://") || value.startsWith("file://") || value.startsWith("qrc://"))
            return value;
        if (value.startsWith("/"))
            return "file://" + value;
        return Quickshell.iconPath(value, true);
    }

    function _cacheFrom(n: Notification): void {
        if (!n)
            return;
        const img = root._resolveSource(n.image);
        const ico = root._resolveSource(n.appIcon);
        const acts = [];
        const rawActs = n.actions ?? [];
        for (let i = 0; i < rawActs.length; ++i) {
            const a = rawActs[i];
            if (!a)
                continue;
            acts.push({
                label: (a.text && a.text.length > 0) ? a.text : a.identifier,
                action: a
            });
        }
        root._cachedNotif = n;
        root._cachedId = n.id;
        root._cachedAppName = n.appName && n.appName.length > 0 ? n.appName : "Bildirim";
        root._cachedSummary = n.summary ?? "";
        root._cachedBody = n.body ?? "";
        root._cachedVisualSource = img.length > 0 ? img : ico;
        root._cachedIsCritical = n.urgency === NotificationUrgency.Critical;
        root._cachedActions = acts;
    }

    function _clearCache(): void {
        root._cachedNotif = null;
        root._cachedId = -1;
        root._cachedAppName = "";
        root._cachedSummary = "";
        root._cachedBody = "";
        root._cachedVisualSource = "";
        root._cachedIsCritical = false;
        root._cachedActions = [];
    }

    function _finishClose(): void {
        closeTimer.stop();
        contentRevealTimer.stop();
        pulseTimer.stop();
        root._pulsing = false;
        root._dragging = false;
        root.dragOffset = 0;
        root.active = false;
        root.glassGlow = 0;
        root.glassPointer = Qt.point(-1000, -1000);
        Notifs.paused = false;
        root._clearCache();
    }

    function _syncPaused(): void {
        Notifs.paused = root.open && root._shown && toastHover.hovered;
    }

    onLiveNotifChanged: {
        const n = root.liveNotif;
        if (!n) {
            Notifs.paused = false;
            return;
        }
        const replaced = root.active && root._cachedId !== -1 && root._cachedId !== n.id;
        root._cacheFrom(n);
        if (replaced && root.open) {
            root._dragging = false;
            root.dragOffset = 0;
            root._pulsing = true;
            pulseTimer.restart();
        }
        root._syncPaused();
    }

    onOpenChanged: {
        if (root.open) {
            closeTimer.stop();
            if (root.liveNotif)
                root._cacheFrom(root.liveNotif);
            const wasActive = root.active;
            root.active = true;
            if (!wasActive) {
                root._dragging = false;
                root.dragOffset = 0;
                root._pulsing = false;
                root._shown = false;
                root.contentAlpha = 0;
                Qt.callLater(() => {
                    if (!root.open)
                        return;
                    root._shown = true;
                    contentRevealTimer.restart();
                    root._syncPaused();
                });
            } else {
                root._shown = true;
                contentRevealTimer.restart();
                root._syncPaused();
            }
        } else {
            contentRevealTimer.stop();
            pulseTimer.stop();
            root._pulsing = false;
            root._dragging = false;
            root._shown = false;
            root.contentAlpha = 0;
            root.glassGlow = 0;
            root.glassPointer = Qt.point(-1000, -1000);
            Notifs.paused = false;
            if (root.active)
                closeTimer.restart();
        }
    }

    onGlassLensChanged: {
        if (!root.open && root.active && root.glassLens <= 0.008)
            root._finishClose();
    }

    Component.onDestruction: Notifs.paused = false

    Timer {
        id: contentRevealTimer
        interval: 55
        repeat: false
        onTriggered: {
            if (root.open)
                root.contentAlpha = 1;
        }
    }

    Timer {
        id: pulseTimer
        interval: 90
        repeat: false
        onTriggered: root._pulsing = false
    }

    Timer {
        id: closeTimer
        interval: 520
        repeat: false
        onTriggered: {
            if (!root.open && root.active)
                root._finishClose();
        }
    }

    Behavior on contentAlpha {
        NumberAnimation {
            duration: root.open ? 160 : 95
            easing.type: Easing.OutCubic
        }
    }

    // Bounded glass box covering the toast card + margins for shadows, stretch and entry slide.
    Item {
        id: glassBox
        x: Math.max(0, root.width - root.edgeMargin - root.cardWidth - 70)
        y: Math.max(0, root.topOffset - 44)
        width: root.cardWidth + 70 + 96
        height: Math.max(140, root.cardH + 104)

        LiquidGlass {
            id: glass
            anchors.fill: parent
            backdrop: root.backdrop
            origin: Qt.point(glassBox.x, glassBox.y)
            lens: root.glassLens
            glow: root.glassGlow
            pointer: root.glassPointer
            shape0: Qt.rect(root.cardX - glassBox.x, root.cardY - glassBox.y, root.cardW, root.cardH)
            radA: Qt.vector4d(root.cardRadius, 0, 0, 0)
        }
    }

    // Interactive card surface (also exposed as Stage's mask hitItem).
    Item {
        id: hitBox
        x: root.cardX
        y: root.cardY
        width: root.cardW
        height: root.cardH
        opacity: root.contentAlpha
        scale: dragArea.pressed && !root._dragging ? 0.975 : 1

        Behavior on scale { Gel { epsilon: 0.002 } }

        HoverHandler {
            id: toastHover
            onHoveredChanged: root._syncPaused()
        }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: root._dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

            property real pressScreenX: 0

            onPositionChanged: mouse => {
                const screenPt = dragArea.mapToItem(root, mouse.x, mouse.y);
                root.glassPointer = Qt.point(screenPt.x - glassBox.x, screenPt.y - glassBox.y);
                if (!pressed)
                    return;
                const dx = screenPt.x - pressScreenX;
                if (!root._dragging && Math.abs(dx) > 6)
                    root._dragging = true;
                if (root._dragging) {
                    if (dx >= 0) {
                        root.dragOffset = dx;
                    } else {
                        // Apple-style rubber-band resistance when pulling left.
                        const pull = -dx;
                        root.dragOffset = -(pull / (1 + pull / 56)) * 0.9;
                    }
                }
            }

            onExited: {
                if (!pressed)
                    root.glassPointer = Qt.point(-1000, -1000);
            }

            onPressed: mouse => {
                const screenPt = dragArea.mapToItem(root, mouse.x, mouse.y);
                pressScreenX = screenPt.x;
                root._dragging = false;
                root.glassPointer = Qt.point(screenPt.x - glassBox.x, screenPt.y - glassBox.y);
                root.glassGlow = 0.75;
            }

            onReleased: {
                root.glassGlow = 0;
                if (root._dragging) {
                    const shouldDismiss = root.dragOffset > root.dismissThreshold;
                    root._dragging = false;
                    if (shouldDismiss) {
                        Notifs.dismissCurrent();
                    } else {
                        root.dragOffset = 0;
                    }
                } else {
                    Notifs.dismissCurrent();
                }
            }

            onCanceled: {
                root._dragging = false;
                root.dragOffset = 0;
                root.glassGlow = 0;
            }
        }

        // Card content keeps a fixed measure so text never re-wraps while the glass stretches.
        RowLayout {
            id: contentCol
            x: root.padH
            y: root.padV
            width: root.cardWidth - root.padH * 2
            spacing: 12

            // App icon / notification image, or critical warning icon.
            Item {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 1

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: root._cachedIsCritical && !visualImg.visible
                        ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.20)
                        : Qt.rgba(1, 1, 1, 0.10)
                }

                Image {
                    id: visualImg
                    anchors.fill: parent
                    anchors.margins: 4
                    source: root._cachedVisualSource
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                    sourceSize: Qt.size(64, 64)
                    visible: source.toString().length > 0 && status === Image.Ready
                }

                Icon {
                    anchors.centerIn: parent
                    visible: !visualImg.visible
                    text: root._cachedIsCritical ? "warning" : "notifications"
                    size: 22
                    color: root._cachedIsCritical ? Theme.danger : Theme.text
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Icon {
                        visible: root._cachedIsCritical && visualImg.visible
                        text: "error"
                        size: 14
                        color: Theme.danger
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root._cachedAppName
                        textFormat: Text.PlainText
                        font.family: Theme.ui
                        font.pixelSize: Theme.small
                        font.weight: Font.Medium
                        color: root._cachedIsCritical ? Theme.danger : Theme.dim
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    // Spacer reserving room for the hover close circle.
                    Item {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 1
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root._cachedSummary
                    textFormat: Text.PlainText
                    font.family: Theme.ui
                    font.pixelSize: Theme.body
                    font.weight: Font.DemiBold
                    color: Theme.text
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root._cachedBody
                    textFormat: Text.PlainText
                    font.family: Theme.ui
                    font.pixelSize: Theme.small
                    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.78)
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }

                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    spacing: 6
                    visible: root._cachedActions.length > 0

                    Repeater {
                        model: root._cachedActions

                        Rectangle {
                            id: actionBtn
                            required property var modelData

                            implicitWidth: Math.min(actionLabel.implicitWidth, 220) + 24
                            implicitHeight: 28
                            radius: 14
                            color: actionMouse.containsMouse
                                ? Qt.rgba(1, 1, 1, 0.22)
                                : Qt.rgba(1, 1, 1, 0.14)
                            scale: actionMouse.pressed ? 0.96 : 1

                            Behavior on color {
                                ColorAnimation { duration: Theme.fast }
                            }
                            Behavior on scale { Gel { epsilon: 0.002 } }

                            Text {
                                id: actionLabel
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, 220)
                                text: actionBtn.modelData.label
                                textFormat: Text.PlainText
                                font.family: Theme.ui
                                font.pixelSize: Theme.small
                                font.weight: Font.Medium
                                color: Theme.text
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                            }

                            MouseArea {
                                id: actionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const n = root._cachedNotif;
                                    const live = root.liveNotif;
                                    if (!root._shown || !n || live !== n)
                                        return;
                                    actionBtn.modelData.action.invoke();
                                    if (!n.resident)
                                        Notifs.dismissCurrent();
                                }
                            }
                        }
                    }
                }
            }
        }

        // Small close circle shown on hover.
        Item {
            id: closeBtn
            x: contentCol.x + contentCol.width - 22
            y: root.padV - 3
            width: 24
            height: 24
            opacity: toastHover.hovered || closeMouse.containsMouse ? 1 : 0
            visible: opacity > 0.01
            scale: closeMouse.pressed ? 0.92 : 1

            Behavior on opacity {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }
            Behavior on scale { Gel { epsilon: 0.002 } }

            Rectangle {
                anchors.fill: parent
                radius: 12
                color: closeMouse.containsMouse
                    ? Qt.rgba(1, 1, 1, 0.24)
                    : Qt.rgba(1, 1, 1, 0.14)
                Behavior on color {
                    ColorAnimation { duration: Theme.fast }
                }
            }

            Icon {
                anchors.centerIn: parent
                text: "close"
                size: 14
                color: Theme.text
            }

            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifs.dismissCurrent()
            }
        }
    }
}
