import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.glass
import "spotlight"

Item {
    id: root

    required property Backdrop backdrop
    property bool open: false
    property bool active: false
    property string mode: "launcher"
    signal done()

    readonly property int maxVisible: 7
    readonly property int rowHeight: 52
    readonly property int headerHeight: 60
    readonly property int fullWidth: 640
    readonly property int startWidth: Math.round(fullWidth * 0.85)
    readonly property int outerRadius: 30
    readonly property int hPad: 12
    readonly property int innerRadius: outerRadius - hPad
    readonly property int circleSize: 60
    readonly property int circleGap: 12
    readonly property int emptyHeight: 96
    readonly property int listPadTop: 8
    readonly property int listPadBottom: 10

    property string activeMode: "launcher"
    property bool _shown: false
    property bool _bud0: false
    property bool _bud1: false
    property bool _snapHighlight: false
    property var _pointerSeen: null
    property real contentAlpha: 0
    property real circleIconAlpha: 0
    property real glassGlow: 0
    property point glassPointer: Qt.point(-1000, -1000)

    property var launcherResults: []
    property int totalApps: 0
    property string inlineCompletion: ""
    property int currentIndex: -1

    readonly property bool isClipboard: root.activeMode === "clipboard"
    readonly property string queryText: searchInput.text
    readonly property var currentModel: root.isClipboard ? clipLogic.filteredEntries : root.launcherResults
    readonly property bool showResults: root._shown && (root.isClipboard || root.queryText.trim().length > 0)
    readonly property bool circlesWantOut: root._shown && root.queryText.length === 0

    readonly property real targetCapW: root._shown ? root.fullWidth : root.startWidth
    readonly property real targetRowsH: root.currentModel.length > 0
        ? Math.min(root.currentModel.length, root.maxVisible) * root.rowHeight
        : root.emptyHeight
    readonly property real targetPanelH: root.showResults
        ? (root.headerHeight + 1 + root.listPadTop + root.targetRowsH + root.listPadBottom)
        : root.headerHeight

    // Animated geometry driven by Gel springs.
    property real capW: root.targetCapW
    Behavior on capW { Gel {} }

    property real panelH: root.targetPanelH
    Behavior on panelH { Gel {} }

    property real glassLens: root._shown ? 1 : 0
    Behavior on glassLens { Gel { epsilon: 0.002 } }

    readonly property real capX: Math.round((root.width - root.capW) * 0.5)
    readonly property real capY: Math.round(root.height * 0.22)
    readonly property real capRight: root.capX + root.capW

    // Mode circles bud off the right edge of the capsule like drops.
    property real c0Size: (root.circlesWantOut && root._bud0) ? root.circleSize : 0
    Behavior on c0Size { Gel {} }

    property real c1Size: (root.circlesWantOut && root._bud1) ? root.circleSize : 0
    Behavior on c1Size { Gel {} }

    property real c0X: (root.circlesWantOut && root._bud0)
        ? (root.capRight + root.circleGap)
        : (root.capRight - 30)
    Behavior on c0X { Gel {} }

    property real c1X: (root.circlesWantOut && root._bud1)
        ? (root.capRight + root.circleGap + root.circleSize + root.circleGap)
        : (root.capRight - 30)
    Behavior on c1X { Gel {} }

    readonly property real c0Y: root.capY + (root.circleSize - root.c0Size) * 0.5
    readonly property real c1Y: root.capY + (root.circleSize - root.c1Size) * 0.5

    Behavior on glassGlow { Gel { epsilon: 0.002 } }

    visible: root.active

    onGlassLensChanged: {
        if (!root.open && root.active && root.glassLens <= 0.008)
            root._finishClose();
    }

    onModeChanged: {
        if (root.open && root.mode !== root.activeMode)
            root._switchMode(root.mode, false);
    }

    onOpenChanged: {
        if (root.open) {
            closeTimer.stop();
            const wasActive = root.active;
            root._pointerSeen = null;
            root.activeMode = root.mode === "clipboard" ? "clipboard" : "launcher";
            root.active = true;
            if (!wasActive) {
                root._snapHighlight = true;
                searchInput.text = "";
                root._refreshData();
                if (root.isClipboard)
                    clipLogic.loadClipboard();
                root._snapHighlight = false;
                root._shown = false;
                root._bud0 = false;
                root._bud1 = false;
                root.contentAlpha = 0;
                root.circleIconAlpha = 0;
                Qt.callLater(() => {
                    if (!root.open)
                        return;
                    root._shown = true;
                    contentRevealTimer.restart();
                    bud0Timer.restart();
                    bud1Timer.restart();
                    searchInput.forceActiveFocus();
                });
            } else {
                root._shown = true;
                if (root.isClipboard)
                    clipLogic.loadClipboard();
                contentRevealTimer.restart();
                if (root.queryText.length === 0) {
                    bud0Timer.restart();
                    bud1Timer.restart();
                }
                searchInput.forceActiveFocus();
            }
        } else {
            contentRevealTimer.stop();
            bud0Timer.stop();
            bud1Timer.stop();
            root._shown = false;
            root._bud0 = false;
            root._bud1 = false;
            root.contentAlpha = 0;
            root.circleIconAlpha = 0;
            root.glassGlow = 0;
            root.glassPointer = Qt.point(-1000, -1000);
            clipLogic.stopAll();
            if (root.active)
                closeTimer.restart();
        }
    }

    onQueryTextChanged: {
        if (!root.active)
            return;
        if (root.queryText.length === 0) {
            if (root._shown) {
                bud0Timer.restart();
                bud1Timer.restart();
            }
        } else {
            bud0Timer.stop();
            bud1Timer.stop();
            root._bud0 = false;
            root._bud1 = false;
            root.circleIconAlpha = 0;
        }
        root._refreshData();
    }

    function _finishClose(): void {
        closeTimer.stop();
        contentRevealTimer.stop();
        bud0Timer.stop();
        bud1Timer.stop();
        clipLogic.stopAll();
        root.active = false;
        root.launcherResults = [];
        root.inlineCompletion = "";
        root.currentIndex = -1;
        searchInput.text = "";
    }

    function _switchMode(nextMode: string, syncUi: bool): void {
        const normalized = nextMode === "clipboard" ? "clipboard" : "launcher";
        root.activeMode = normalized;
        if (syncUi && (Ui.view === "launcher" || Ui.view === "clipboard"))
            Ui.open(normalized);
        root._snapHighlight = true;
        if (searchInput.text.length > 0)
            searchInput.text = "";
        root._refreshData();
        if (normalized === "clipboard" && root.open)
            clipLogic.loadClipboard();
        resultsList.contentY = 0;
        Qt.callLater(() => {
            root._snapHighlight = false;
            if (root.open)
                searchInput.forceActiveFocus();
        });
    }

    function _refreshData(): void {
        if (root.isClipboard) {
            root.inlineCompletion = "";
            clipLogic.query = root.queryText;
            root.currentIndex = clipLogic.filteredEntries.length > 0 ? 0 : -1;
        } else {
            const res = launcherLogic.search(root.queryText);
            root.launcherResults = res.results;
            root.totalApps = res.totalApps;
            root.inlineCompletion = res.completion;
            root.currentIndex = res.results.length > 0 ? 0 : -1;
        }
        resultsList.contentY = 0;
    }

    function moveSelection(delta: int): void {
        const count = root.currentModel.length;
        if (count === 0)
            return;
        const base = root.currentIndex < 0 ? 0 : root.currentIndex;
        const next = (base + delta + count) % count;
        root.currentIndex = next;
        resultsList.positionViewAtIndex(next, ListView.Contain);
    }

    function activateCurrent(): void {
        if (root.currentIndex < 0 || root.currentIndex >= root.currentModel.length)
            return;
        const item = root.currentModel[root.currentIndex];
        if (root.isClipboard) {
            if (clipLogic.restoreEntry(item))
                root.done();
        } else {
            if (launcherLogic.launch(item))
                root.done();
        }
    }

    function deleteCurrent(): void {
        if (!root.isClipboard)
            return;
        if (root.currentIndex < 0 || root.currentIndex >= clipLogic.filteredEntries.length)
            return;
        const item = clipLogic.filteredEntries[root.currentIndex];
        clipLogic.deleteEntry(item);
        const len = clipLogic.filteredEntries.length;
        if (len === 0)
            root.currentIndex = -1;
        else if (root.currentIndex >= len)
            root.currentIndex = len - 1;
    }

    function _pulseGlow(px: real, py: real, on: bool): void {
        root.glassPointer = Qt.point(px, py);
        root.glassGlow = on ? 0.9 : 0;
    }

    LauncherLogic {
        id: launcherLogic
    }

    ClipboardLogic {
        id: clipLogic
        onFilteredEntriesChanged: {
            if (!root.active || !root.isClipboard)
                return;
            if (filteredEntries.length === 0)
                root.currentIndex = -1;
            else if (root.currentIndex < 0)
                root.currentIndex = 0;
            else if (root.currentIndex >= filteredEntries.length)
                root.currentIndex = filteredEntries.length - 1;
        }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged(): void {
            if (root.active && !root.isClipboard && root.queryText.trim().length > 0)
                root._refreshData();
        }
    }

    Timer {
        id: contentRevealTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.open)
                root.contentAlpha = 1;
        }
    }

    Timer {
        id: bud0Timer
        interval: 40
        repeat: false
        onTriggered: {
            if (root.open && root.queryText.length === 0) {
                root._bud0 = true;
                root.circleIconAlpha = 1;
            }
        }
    }

    Timer {
        id: bud1Timer
        interval: 90
        repeat: false
        onTriggered: {
            if (root.open && root.queryText.length === 0)
                root._bud1 = true;
        }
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
            duration: root.open ? 160 : 90
            easing.type: Easing.OutCubic
        }
    }

    Behavior on circleIconAlpha {
        NumberAnimation {
            duration: root.circlesWantOut ? 140 : 70
            easing.type: Easing.OutCubic
        }
    }

    // One LiquidGlass surface for the capsule/panel and the two budding mode circles.
    LiquidGlass {
        id: glass
        anchors.fill: parent
        backdrop: root.backdrop
        origin: Qt.point(0, 0)
        lens: root.glassLens
        // Larger glass gets thicker: more frost and shade behind the result text.
        readonly property real thick: Math.max(0, Math.min(1, (root.panelH - root.headerHeight) / 90))
        frost: 0.7 + 0.3 * thick
        dim: 0.58 + 0.10 * thick
        fuse: 22
        glow: root.glassGlow
        pointer: root.glassPointer
        shape0: Qt.rect(root.capX, root.capY, root.capW, root.panelH)
        shape1: root.c0Size >= 1 ? Qt.rect(root.c0X, root.c0Y, root.c0Size, root.c0Size) : Qt.rect(0, 0, 0, 0)
        shape2: root.c1Size >= 1 ? Qt.rect(root.c1X, root.c1Y, root.c1Size, root.c1Size) : Qt.rect(0, 0, 0, 0)
        radA: Qt.vector4d(root.outerRadius, 30, 30, 0)
    }

    // Blocks clicks on the glass panel from falling through to Stage.
    MouseArea {
        id: panelGuard
        x: root.capX
        y: root.capY
        width: root.capW
        height: root.panelH
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPositionChanged: mouse => {
            root.glassPointer = Qt.point(x + mouse.x, y + mouse.y);
        }
        onExited: {
            if (!pressed)
                root.glassPointer = Qt.point(-1000, -1000);
        }
        onPressed: mouse => {
            root._pulseGlow(x + mouse.x, y + mouse.y, true);
            searchInput.forceActiveFocus();
        }
        onReleased: mouse => root._pulseGlow(x + mouse.x, y + mouse.y, false)
        onCanceled: root.glassGlow = 0
    }

    // Capsule / panel contents.
    Item {
        id: panelContent
        x: root.capX
        y: root.capY
        width: root.capW
        height: root.panelH
        opacity: root.contentAlpha
        clip: true

        // Top search bar (60px).
        RowLayout {
            id: headerRow
            x: 18
            y: 0
            width: Math.max(0, panelContent.width - 36)
            height: root.headerHeight
            spacing: 12

            Icon {
                text: root.isClipboard ? "content_paste" : "search"
                size: 24
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.85)
                Layout.alignment: Qt.AlignVCenter
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                TextMetrics {
                    id: queryMetrics
                    font.family: Theme.display
                    font.pixelSize: 22
                    text: searchInput.text
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    visible: searchInput.text.length === 0
                    text: root.isClipboard ? "Panoda Ara" : "Spotlight'ta Ara"
                    font.family: Theme.display
                    font.pixelSize: 22
                    font.weight: Font.Normal
                    color: Theme.dim
                    elide: Text.ElideRight
                }

                // Inline dim completion after the cursor.
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: queryMetrics.advanceWidth
                    width: Math.max(0, parent.width - x)
                    visible: !root.isClipboard
                        && searchInput.text.length > 0
                        && searchInput.cursorPosition === searchInput.text.length
                        && root.inlineCompletion.length > 0
                    text: root.inlineCompletion
                    textFormat: Text.PlainText
                    font.family: Theme.display
                    font.pixelSize: 22
                    font.weight: Font.Normal
                    color: Qt.rgba(Theme.dim.r, Theme.dim.g, Theme.dim.b, 0.55)
                    elide: Text.ElideRight
                }

                TextInput {
                    id: searchInput
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    font.family: Theme.display
                    font.pixelSize: 22
                    font.weight: Font.Normal
                    color: Theme.text
                    selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                    selectedTextColor: Theme.text
                    cursorDelegate: Rectangle {
                        width: 2
                        color: Theme.text
                        radius: 1
                        visible: searchInput.activeFocus && root.open
                    }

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
                    Keys.onRightPressed: event => {
                        if (!root.isClipboard
                                && searchInput.cursorPosition === searchInput.text.length
                                && root.inlineCompletion.length > 0) {
                            searchInput.text = searchInput.text + root.inlineCompletion;
                            searchInput.cursorPosition = searchInput.text.length;
                            event.accepted = true;
                        }
                    }
                    Keys.onDeletePressed: event => {
                        if (root.isClipboard && root.currentIndex >= 0) {
                            root.deleteCurrent();
                            event.accepted = true;
                        }
                    }
                    Keys.onReturnPressed: root.activateCurrent()
                    Keys.onEnterPressed: root.activateCurrent()
                    Keys.onEscapePressed: root.done()
                }
            }

            // Clear button when query is non-empty.
            Item {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                visible: searchInput.text.length > 0

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: clearMouse.containsMouse
                        ? Qt.rgba(1, 1, 1, 0.20)
                        : Qt.rgba(1, 1, 1, 0.12)
                    Behavior on color {
                        ColorAnimation { duration: Theme.fast }
                    }
                }

                Icon {
                    anchors.centerIn: parent
                    text: "close"
                    size: 16
                    color: Theme.text
                }

                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        searchInput.text = "";
                        searchInput.forceActiveFocus();
                    }
                }
            }
        }

        // Hairline divider separating header and results.
        Rectangle {
            x: root.hPad
            y: root.headerHeight
            width: Math.max(0, panelContent.width - root.hPad * 2)
            height: 1
            color: Qt.rgba(1, 1, 1, 0.12)
            visible: root.panelH > root.headerHeight + 6
        }

        // Results region.
        Item {
            id: resultsArea
            x: root.hPad
            y: root.headerHeight + 1 + root.listPadTop
            width: Math.max(0, panelContent.width - root.hPad * 2)
            height: Math.max(0, panelContent.height - y - root.listPadBottom)
            visible: root.panelH > root.headerHeight + 16
            clip: true

            ListView {
                id: resultsList
                anchors.fill: parent
                visible: root.currentModel.length > 0
                clip: true
                model: root.currentModel
                boundsBehavior: Flickable.StopAtBounds
                highlightFollowsCurrentItem: false
                currentIndex: root.currentIndex

                // Gliding concentric selection highlight inside the contentItem so it scrolls with rows.
                Rectangle {
                    id: glidingHighlight
                    parent: resultsList.contentItem
                    z: -1
                    x: 0
                    width: resultsList.width
                    height: root.rowHeight
                    radius: root.innerRadius
                    color: Qt.rgba(1, 1, 1, 0.16)
                    visible: root.currentIndex >= 0 && root.currentModel.length > 0
                    y: Math.max(0, root.currentIndex) * root.rowHeight

                    Behavior on y {
                        enabled: !root._snapHighlight && root.open
                        Gel {}
                    }
                }

                delegate: Item {
                    id: rowItem
                    required property var modelData
                    required property int index

                    readonly property bool isCurrent: root.currentIndex === rowItem.index
                    readonly property string thumbUrl: (root.isClipboard && rowItem.modelData.isRaster)
                        ? (clipLogic.thumbPaths[rowItem.modelData.id] ?? "")
                        : ""

                    width: resultsList.width
                    height: root.rowHeight

                    Component.onCompleted: {
                        if (root.open && root.isClipboard && rowItem.modelData.isRaster)
                            clipLogic.requestThumb(rowItem.modelData);
                    }

                    // Hover wash (subtle, only when not already current).
                    Rectangle {
                        anchors.fill: parent
                        radius: root.innerRadius
                        color: Qt.rgba(1, 1, 1, 0.08)
                        opacity: (!rowItem.isCurrent && rowMouse.containsMouse) ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation { duration: Theme.fast }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // Only a pointer that really moves selects; rows appearing under a resting one do not.
                        onPositionChanged: mouse => {
                            const p = rowMouse.mapToItem(root, mouse.x, mouse.y);
                            const last = root._pointerSeen;
                            root._pointerSeen = p;
                            if (last && Math.abs(p.x - last.x) + Math.abs(p.y - last.y) > 1)
                                root.currentIndex = rowItem.index;
                        }
                        onClicked: {
                            root.currentIndex = rowItem.index;
                            root.activateCurrent();
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 12
                        spacing: 12

                        // 36px icon or clipboard image thumbnail.
                        Item {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: (!root.isClipboard && rowItem.modelData.isCalc)
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                    : Qt.rgba(1, 1, 1, 0.09)
                                visible: !appIconImg.visible && !clipThumbImg.visible
                            }

                            Image {
                                id: appIconImg
                                anchors.fill: parent
                                anchors.margins: 2
                                visible: !root.isClipboard
                                    && !rowItem.modelData.isCalc
                                    && source.toString().length > 0
                                    && status === Image.Ready
                                source: (!root.isClipboard && !rowItem.modelData.isCalc)
                                    ? rowItem.modelData.iconPath
                                    : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                asynchronous: true
                                sourceSize: Qt.size(36, 36)
                            }

                            Image {
                                id: clipThumbImg
                                anchors.fill: parent
                                visible: root.isClipboard
                                    && rowItem.thumbUrl.length > 0
                                    && status === Image.Ready
                                source: rowItem.thumbUrl
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                                asynchronous: true
                                sourceSize: Qt.size(72, 72)
                            }

                            Icon {
                                anchors.centerIn: parent
                                visible: !appIconImg.visible && !clipThumbImg.visible
                                text: {
                                    if (root.isClipboard) {
                                        if (rowItem.modelData.isImage)
                                            return "image";
                                        if (rowItem.modelData.isBinary)
                                            return "data_object";
                                        return "notes";
                                    }
                                    return rowItem.modelData.isCalc ? "calculate" : "apps";
                                }
                                size: 20
                                color: (!root.isClipboard && rowItem.modelData.isCalc)
                                    ? Theme.accent
                                    : Theme.text
                            }
                        }

                        // Name + dim secondary line.
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: (!root.isClipboard && rowItem.modelData.isCalc)
                                    ? ("= " + rowItem.modelData.name)
                                    : rowItem.modelData.name
                                textFormat: Text.PlainText
                                font.family: Theme.ui
                                font.pixelSize: Theme.body
                                font.weight: (!root.isClipboard && rowItem.modelData.isCalc)
                                    ? Font.DemiBold
                                    : Font.Medium
                                font.features: (!root.isClipboard && rowItem.modelData.isCalc)
                                    ? ({ "tnum": 1 })
                                    : ({})
                                color: (!root.isClipboard && rowItem.modelData.isCalc)
                                    ? Theme.accent
                                    : Theme.text
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: rowItem.modelData.subtitle ?? ""
                                textFormat: Text.PlainText
                                font.family: Theme.ui
                                font.pixelSize: Theme.small
                                color: Theme.dim
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        // Delete button on hovered/current clipboard row.
                        Item {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            visible: root.isClipboard && (rowItem.isCurrent || rowMouse.containsMouse || delMouse.containsMouse)

                            Rectangle {
                                anchors.fill: parent
                                radius: 13
                                color: delMouse.containsMouse
                                    ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.24)
                                    : Qt.rgba(1, 1, 1, 0.10)
                            }

                            Icon {
                                anchors.centerIn: parent
                                text: "delete"
                                size: 15
                                color: delMouse.containsMouse ? Theme.danger : Theme.dim
                            }

                            MouseArea {
                                id: delMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.currentIndex = rowItem.index;
                                    root.deleteCurrent();
                                }
                            }
                        }

                        // Right-side kind label.
                        Text {
                            text: rowItem.modelData.kind
                            textFormat: Text.PlainText
                            font.family: Theme.ui
                            font.pixelSize: Theme.small
                            color: Theme.dim
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }

            // Empty / loading / unavailable state.
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 32
                visible: root.currentModel.length === 0
                spacing: 6

                Icon {
                    Layout.alignment: Qt.AlignHCenter
                    text: {
                        if (root.isClipboard) {
                            if (clipLogic.loading)
                                return "hourglass_empty";
                            if (clipLogic.unavailable)
                                return "error_outline";
                            return clipLogic.allEntries.length === 0 ? "content_paste_off" : "search_off";
                        }
                        return "search_off";
                    }
                    size: 24
                    color: Theme.dim
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: {
                        if (root.isClipboard) {
                            if (clipLogic.loading)
                                return "Pano geçmişi yükleniyor...";
                            if (clipLogic.unavailable)
                                return "Pano geçmişi kullanılamıyor";
                            return clipLogic.allEntries.length === 0 ? "Pano geçmişi boş" : "Sonuç bulunamadı";
                        }
                        return root.totalApps === 0 ? "Kayıtlı uygulama yok" : "Sonuç bulunamadı";
                    }
                    font.family: Theme.ui
                    font.pixelSize: Theme.body
                    color: Theme.dim
                    elide: Text.ElideRight
                }
            }
        }
    }

    // Mode button 0: Uygulamalar (apps).
    Item {
        id: appsCircle
        x: root.c0X
        y: root.c0Y
        width: root.c0Size
        height: root.c0Size
        visible: root.c0Size > 8
        opacity: root.circleIconAlpha
        scale: appsMouse.pressed ? 0.96 : 1

        Behavior on scale { Gel { epsilon: 0.002 } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 6
            radius: width * 0.5
            color: !root.isClipboard
                ? Theme.text
                : (appsMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")
            Behavior on color {
                ColorAnimation { duration: Theme.fast }
            }
        }

        Icon {
            anchors.centerIn: parent
            text: "apps"
            size: 24
            color: !root.isClipboard ? "#14161a" : Theme.text
        }

        MouseArea {
            id: appsMouse
            anchors.fill: parent
            enabled: root.circlesWantOut
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: mouse => root.glassPointer = Qt.point(appsCircle.x + mouse.x, appsCircle.y + mouse.y)
            onExited: if (!pressed) root.glassPointer = Qt.point(-1000, -1000)
            onPressed: mouse => root._pulseGlow(appsCircle.x + mouse.x, appsCircle.y + mouse.y, true)
            onReleased: mouse => root._pulseGlow(appsCircle.x + mouse.x, appsCircle.y + mouse.y, false)
            onCanceled: root.glassGlow = 0
            onClicked: root._switchMode("launcher", true)
        }
    }

    // Mode button 1: Pano (content_paste).
    Item {
        id: clipCircle
        x: root.c1X
        y: root.c1Y
        width: root.c1Size
        height: root.c1Size
        visible: root.c1Size > 8
        opacity: root.circleIconAlpha
        scale: clipMouse.pressed ? 0.96 : 1

        Behavior on scale { Gel { epsilon: 0.002 } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 6
            radius: width * 0.5
            color: root.isClipboard
                ? Theme.text
                : (clipMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")
            Behavior on color {
                ColorAnimation { duration: Theme.fast }
            }
        }

        Icon {
            anchors.centerIn: parent
            text: "content_paste"
            size: 24
            color: root.isClipboard ? "#14161a" : Theme.text
        }

        MouseArea {
            id: clipMouse
            anchors.fill: parent
            enabled: root.circlesWantOut
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: mouse => root.glassPointer = Qt.point(clipCircle.x + mouse.x, clipCircle.y + mouse.y)
            onExited: if (!pressed) root.glassPointer = Qt.point(-1000, -1000)
            onPressed: mouse => root._pulseGlow(clipCircle.x + mouse.x, clipCircle.y + mouse.y, true)
            onReleased: mouse => root._pulseGlow(clipCircle.x + mouse.x, clipCircle.y + mouse.y, false)
            onCanceled: root.glassGlow = 0
            onClicked: root._switchMode("clipboard", true)
        }
    }

    // Plain dark translucent hover labels below the mode circles (not glass).
    Rectangle {
        readonly property bool showing: root.circlesWantOut && (appsMouse.containsMouse || clipMouse.containsMouse)
        readonly property real targetCx: appsMouse.containsMouse
            ? (root.c0X + root.c0Size * 0.5)
            : (root.c1X + root.c1Size * 0.5)

        x: Math.round(targetCx - width * 0.5)
        y: root.capY + root.circleSize + 10
        width: circleTipText.implicitWidth + 20
        height: 26
        radius: 13
        color: Qt.rgba(0.08, 0.08, 0.10, 0.84)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)
        opacity: showing ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        Text {
            id: circleTipText
            anchors.centerIn: parent
            text: appsMouse.containsMouse ? "Uygulamalar" : "Pano"
            font.family: Theme.ui
            font.pixelSize: Theme.small
            font.weight: Font.Medium
            color: Theme.text
        }
    }
}
