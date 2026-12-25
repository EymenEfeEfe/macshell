import Quickshell.Io
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.glass

Scope {
    id: scope

    // Pinned app IDs in order; entries without a matching DesktopEntry are skipped.
    property var pinnedIds: ["kitty", "firefox", "org.kde.dolphin", "kabuk-claude", "discord", "spotify", "code"]

    readonly property int iconSize: 48
    readonly property int iconGap: 6
    readonly property int dividerWidth: 1
    readonly property int dockPadX: 12
    readonly property int dockHeight: 68
    readonly property int dockRadius: 24
    readonly property int dockBottomGap: 8
    readonly property int magRadius: 128

    property var _structure: []
    property var _stateByKey: ({})
    property string _signature: ""
    property real _restingDockW: 380

    property bool active: false
    property bool _shown: false
    property bool _capturing: false
    property real contentAlpha: 0
    property real glassGlow: 0
    property point glassPointer: Qt.point(-1000, -1000)

    property real hoverRelX: 0
    // Icons swallow hover from the area behind them, so either one counts.
    readonly property bool hoveringDock: dockHover.hovered || scope.hoveredItem !== null
    onHoveringDockChanged: if (!hoveringDock) glassPointer = Qt.point(-1000, -1000)
    property Item hoveredItem: null
    property string hoveredLabel: ""

    readonly property bool workspaceEmpty: (Hyprland.focusedWorkspace?.toplevels?.values?.length ?? 1) === 0
    readonly property bool pointerInside: stripHover.hovered || scope.hoveringDock
    readonly property bool wantVisible: scope.pointerInside || scope.workspaceEmpty || minimizeHold.running || menuData !== null

    readonly property real settledGlassY: win.height - scope.dockBottomGap - scope.dockHeight
    readonly property real hiddenGlassY: win.height + 14

    property real glassY: scope._shown ? scope.settledGlassY : scope.hiddenGlassY
    Behavior on glassY { Gel {} }

    property real glassLens: scope._shown ? 1 : 0
    Behavior on glassLens { Gel { epsilon: 0.002 } }

    Behavior on glassGlow { Gel { epsilon: 0.002 } }

    Behavior on contentAlpha {
        NumberAnimation {
            duration: scope._shown ? 150 : 90
            easing.type: Easing.OutCubic
        }
    }

    readonly property real glassW: Math.max(84, dockRow.implicitWidth + scope.dockPadX * 2)
    readonly property real glassX: (win.width - scope.glassW) * 0.5
    readonly property real winScreenX: Math.round(((win.screen ? win.screen.width : 1920) - win.width) * 0.5)
    readonly property real winScreenY: (win.screen ? win.screen.height : 1080) - win.height

    property var menuData: null
    property bool confirmEmpty: false
    property bool fullTrash: false
    property var menuAnchor: null
    readonly property string homeDir: Quickshell.env("HOME")
    function tileRect(address: string): rect {
        for (let i = 0; i < itemRepeater.count; ++i) {
            const tile = itemRepeater.itemAt(i)
            if (tile?.modelData?.key === "min:" + address) {
                const bounds = Wins.geometry(tile.modelData.win)
                const aspect = bounds.height > 0 ? bounds.width / bounds.height : 1
                const w = tile.displaySize * Math.min(1, aspect)
                const h = tile.displaySize / Math.max(1, aspect)
                return Qt.rect(winScreenX + dockRow.x + tile.x + (tile.width-w)/2,
                               winScreenY + settledGlassY + 9 + iconSize - (tile.displaySize+h)/2, w, h)
            }
        }
        return Qt.rect(winScreenX + win.width / 2 - 12, winScreenY + settledGlassY + dockHeight - 4, 24, 4)
    }
    function savePins(ids: var): void {
        pinnedIds = ids
        pins.setText(JSON.stringify(ids))
    }
    FileView {
        id: pins
        path: Quickshell.statePath("dock.json")
        onLoaded: {
            try {
                const ids = JSON.parse(text())
                if (Array.isArray(ids) && ids.every(id => typeof id === "string")) scope.pinnedIds = ids
            } catch (e) {}
        }
    }
    onPinnedIdsChanged: Qt.callLater(_rebuildModel)
    Process {
        id: probe
        command: ["find", scope.homeDir + "/.local/share/Trash/files", "-maxdepth", "1", "-mindepth", "1", "-print", "-quit"]
        stdout: StdioCollector { onStreamFinished: scope.fullTrash = text.length > 0 }
    }
    on_ShownChanged: if (_shown) probe.running = true
    Timer { id: minimizeHold; interval: 1320 }
    Connections {
        target: Wins
        function onMinimizing(win) { minimizeHold.restart() }
        function onMinimizedChanged() { scope._rebuildModel() }
        function onAllChanged() { scope._rebuildModel() }
        function onActiveChanged() { scope._rebuildModel() }
    }
    ListModel { id: keys }
    function _rebuildModel(): void {
        const res = logic.buildModel(
            scope.pinnedIds,
            scope.iconSize,
            scope.iconGap,
            scope.dividerWidth,
            scope.dockPadX
        );
        scope._stateByKey = res.stateByKey;
        scope._restingDockW = res.restingWidth;
        if (res.signature !== scope._signature) {
            scope._signature = res.signature;
            scope.hoveredItem = null;
            scope.hoveredLabel = "";
            scope._structure = res.structure
            for (let i = 0; i < res.structure.length; i++) {
                const key = res.structure[i].key
                let j = i
                while (j < keys.count && keys.get(j).tileKey !== key) j++
                if (j === keys.count) keys.insert(i, {tileKey: key})
                else if (j !== i) keys.move(j, i, 1)
            }
            if (keys.count > res.structure.length) keys.remove(res.structure.length, keys.count - res.structure.length);
        }
    }

    function _beginShow(): void {
        hideTimer.stop();
        closeTimer.stop();
        if (scope.active) {
            scope._shown = true;
            contentRevealTimer.restart();
            return;
        }
        if (scope._capturing)
            return;
        scope._capturing = true;
        backdrop.capture();
    }

    function _onBackdropCaptured(): void {
        scope._capturing = false;
        if (!scope.wantVisible) {
            backdrop.release();
            return;
        }
        scope.active = true;
        scope._shown = false;
        scope.contentAlpha = 0;
        Qt.callLater(() => {
            if (!scope.active)
                return;
            if (scope.wantVisible) {
                scope._shown = true;
                contentRevealTimer.restart();
            } else {
                scope._finishHide();
            }
        });
    }

    function _beginHide(): void {
        contentRevealTimer.stop();
        scope._shown = false;
        scope.contentAlpha = 0;
        scope.hoveredItem = null;
        scope.hoveredLabel = "";
        scope.glassGlow = 0;
        scope.glassPointer = Qt.point(-1000, -1000);
        if (scope.active)
            closeTimer.restart();
    }

    function _finishHide(): void {
        closeTimer.stop();
        contentRevealTimer.stop();
        scope.active = false;
        scope._shown = false;
        scope.contentAlpha = 0;
        scope.hoveredItem = null;
        scope.hoveredLabel = "";
        scope.glassGlow = 0;
        scope.glassPointer = Qt.point(-1000, -1000);
        backdrop.release();
    }

    function _activateApp(itemData: var, delegateItem: Item): void {
        if (itemData.kind === "spotlight") {
            Ui.toggle("launcher");
            return;
        }
        if (itemData.kind === "min") { Wins.restore(itemData.win); return }
        if (["downloads","trash"].includes(itemData.kind)) {
            Quickshell.execDetached(["xdg-open", itemData.kind === "trash" ? "trash:/" : homeDir + "/Downloads"])
            return
        }
        const st = scope._stateByKey[itemData.key];
        const wins = st ? st.windows : [];
        if (wins.length > 0) {
            let activeIdx = -1;
            for (let i = 0; i < wins.length; ++i) {
                if (wins[i] && wins[i] === Wins.active) {
                    activeIdx = i;
                    break;
                }
            }
            const nextIdx = activeIdx >= 0 ? (activeIdx + 1) % wins.length : 0;
            Wins.focus(wins[nextIdx]);
            return;
        }
        if (itemData.entry && logic.launchEntry(itemData.entry)) {
            if (delegateItem)
                delegateItem.triggerBounce();
        }
    }

    function _newWindow(itemData: var, delegateItem: Item): void {
        if (itemData.kind === "spotlight") {
            Ui.toggle("launcher");
            return;
        }
        if (itemData.entry && logic.launchEntry(itemData.entry)) {
            if (delegateItem)
                delegateItem.triggerBounce();
        }
    }

    onWantVisibleChanged: {
        if (scope.wantVisible) {
            hideTimer.stop();
            if (scope.pointerInside || scope.active)
                scope._beginShow();
            else
                showTimer.restart();
        } else {
            showTimer.stop();
            hideTimer.restart();
        }
    }

    onGlassLensChanged: {
        if (!scope._shown && scope.active && scope.glassLens <= 0.008)
            scope._finishHide();
    }

    DockLogic {
        id: logic
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged(): void {
            scope._rebuildModel();
        }
    }

    Connections {
        target: ToplevelManager.toplevels
        function onValuesChanged(): void {
            scope._rebuildModel();
        }
    }

    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged(): void {
            scope._rebuildModel();
        }
    }

    // A desktop that just became empty may be a monitor going away, see Backdrop.capture().
    Timer {
        id: showTimer
        interval: 200
        onTriggered: {
            if (scope.wantVisible)
                scope._beginShow();
        }
    }

    Timer {
        id: hideTimer
        interval: 400
        repeat: false
        onTriggered: {
            if (!scope.wantVisible)
                scope._beginHide();
        }
    }

    Timer {
        id: contentRevealTimer
        interval: 55
        repeat: false
        onTriggered: {
            if (scope._shown)
                scope.contentAlpha = 1;
        }
    }

    Timer {
        id: closeTimer
        interval: 520
        repeat: false
        onTriggered: {
            if (!scope._shown && scope.active)
                scope._finishHide();
        }
    }

    Component.onCompleted: {
        DockPlace.dock = scope
        scope._rebuildModel();
        if (scope.wantVisible)
            showTimer.restart();
    }

    PanelWindow {
        id: win
        screen: Screens.real.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        // Closed when the monitor goes away. Start over with a fresh snapshot when it is back.
        onVisibleChanged: {
            if (!visible) {
                scope.menuData = null
                scope._finishHide();
            }
            else if (scope.wantVisible)
                showTimer.restart();
        }
        KeepOpen { window: win }
        anchors { bottom: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "kabuk-dock"
        WlrLayershell.layer: WlrLayer.Top
        color: "transparent"

        implicitWidth: scope.menuData ? (win.screen?.width ?? 1920) : Math.min(
            win.screen ? win.screen.width : 1920,
            Math.max(620, Math.ceil(scope._restingDockW + 170))
        )
        implicitHeight: scope.menuData ? win.screen?.height ?? 1080 : 172
        WlrLayershell.keyboardFocus: scope.menuData ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        mask: Region {
            item: scope.menuData ? dismissal : revealStrip
            Region {
                item: scope.active ? dockHitMask : null
            }
        }

        MouseArea {
            id: dismissal
            anchors.fill: parent
            visible: !!scope.menuData
            acceptedButtons: Qt.AllButtons
            onPressed: scope.menuData = null
        }
        // Positioned negatively so its screen-space origin aligns with the monitor.
        Backdrop {
            id: backdrop
            screen: win.screen
            x: -scope.winScreenX
            y: -scope.winScreenY
            onCaptured: scope._onBackdropCaptured()
        }

        // 4px x 600px bottom-edge strip to reveal the auto-hidden dock.
        Item {
            id: revealStrip
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(win.width, 600)
            height: 4

            HoverHandler {
                id: stripHover
            }
        }

        // Input mask region matching the visible dock pill and upward magnified zone.
        Item {
            id: dockHitMask
            x: scope.glassX
            y: Math.max(0, scope.glassY - 26)
            width: scope.glassW
            height: scope.dockHeight + 34
        }

        // Bounded LiquidGlass container around the dock pill (+60px margin for shadows & growth).
        Item {
            id: glassBox
            x: Math.max(0, Math.floor(scope.glassX - 60))
            y: Math.max(0, Math.floor(scope.menuData ? menu.y - 36 : scope.glassY - 46))
            width: Math.max(0, Math.min(win.width - x, Math.ceil(scope.glassW + 120)))
            height: Math.max(0, win.height - y)

            visible: scope.active

            LiquidGlass {
                id: glass
                anchors.fill: parent
                backdrop: backdrop
                origin: Qt.point(scope.winScreenX + glassBox.x, scope.winScreenY + glassBox.y)
                lens: scope.glassLens
                frost: Theme.clearFrost
                dim: Theme.clearDim
                glow: scope.glassGlow
                pointer: scope.glassPointer
                shape0: Qt.rect(
                    scope.glassX - glassBox.x,
                    scope.glassY - glassBox.y,
                    scope.glassW,
                    scope.dockHeight
                )
                shape1: scope.menuData ? Qt.rect(menu.x-glassBox.x, menu.y-glassBox.y, menu.width, menu.height) : Qt.rect(0,0,0,0)
                radA: Qt.vector4d(scope.dockRadius, 14, 0, 0)
            }
        }

        // Interactive hover tracker over the dock area for smooth magnification.
        Item {
            id: dockArea
            visible: scope.active
            x: scope.glassX - 10
            y: Math.max(0, scope.glassY - 30)
            width: scope.glassW + 20
            height: scope.dockHeight + 42

            HoverHandler {
                id: dockHover
                onPointChanged: {
                    if (!dockHover.hovered)
                        return;
                    const winX = dockArea.x + dockHover.point.position.x;
                    const winY = dockArea.y + dockHover.point.position.y;
                    scope.hoverRelX = winX - win.width * 0.5;
                    scope.glassPointer = Qt.point(winX - glassBox.x, winY - glassBox.y);
                }
            }
        }

        // Dock icon row anchored to the glass baseline so magnification grows upward.
        Row {
            id: dockRow
            visible: scope.active
            opacity: scope.contentAlpha
            anchors.horizontalCenter: parent.horizontalCenter
            y: scope.glassY + (scope.dockHeight - scope.iconSize) * 0.5 - 1
            spacing: scope.iconGap
            move: Transition { Gel { properties: "x" } }

            Repeater {
                id: itemRepeater
                model: keys

                DockItem {
                    id: dockDelegate
                    required property string tileKey
                    modelData: scope._structure.find(it => it.key === tileKey) ?? ({})
                    capture: scope.active
                    trashFull: scope.fullTrash
                    onMenuRequested: {
                        if (!["app","min","trash"].includes(modelData.kind)) return
                        scope.menuAnchor = dockDelegate
                        scope.confirmEmpty = false
                        scope.menuData = modelData
                        menu.forceActiveFocus()
                    }
                    onReordered: dx => {
                        const ids = scope.pinnedIds.slice()
                        const at = ids.findIndex(id => logic.lookupEntry(id)?.id === modelData.entry?.id)
                        if (at < 0) return
                        const dest = Math.max(0, Math.min(ids.length-1,at + Math.round(dx / (scope.iconSize+scope.iconGap))))
                        if (dest === at) return
                        ids.splice(dest,0,ids.splice(at,1)[0])
                        scope.savePins(ids)
                    }
                    iconSize: scope.iconSize
                    magRadius: scope.magRadius
                    hoverRelX: scope.hoverRelX
                    hoveringDock: scope.hoveringDock
                    windowCount: (scope._stateByKey[modelData.key]?.windows.length) ?? 0
                    isActive: (scope._stateByKey[modelData.key]?.active) ?? false

                    onHovered: (item, label) => {
                        scope.hoveredItem = item;
                        scope.hoveredLabel = label;
                    }
                    onUnhovered: item => {
                        if (scope.hoveredItem === item) {
                            scope.hoveredItem = null;
                            scope.hoveredLabel = "";
                        }
                    }
                    onLeftClicked: itemData => { if (scope.menuData) scope.menuData=null; else scope._activateApp(itemData, dockDelegate) }
                    onMiddleClicked: itemData => scope._newWindow(itemData, dockDelegate)
                    onPointerMoved: (ix, iy) => {
                        const pt = dockDelegate.mapToItem(glassBox, ix, iy);
                        scope.glassPointer = pt;
                        const wpt = dockDelegate.mapToItem(win.contentItem, ix, iy);
                        scope.hoverRelX = wpt.x - win.width * 0.5;
                    }
                    onPointerPressed: (ix, iy, down) => {
                        if (down) {
                            const pt = dockDelegate.mapToItem(glassBox, ix, iy);
                            scope.glassPointer = pt;
                            scope.glassGlow = 0.78;
                        } else {
                            scope.glassGlow = 0;
                        }
                    }
                }
            }
        }

        Item {
            id: menu
            visible: !!scope.menuData
            width: Math.min(216, scope.glassW)
            height: rows.height + 12
            x: Math.max(scope.glassX, Math.min(scope.glassX + scope.glassW-width,
                        dockRow.x + (scope.menuAnchor?.x ?? 0) + 24-width/2))
            y: scope.glassY-height-30
            Keys.onEscapePressed: scope.menuData = null
            HoverHandler { id: menuHover }
            Timer {
                interval: 1200
                running: menu.visible && !menuHover.hovered && !scope.hoveringDock
                onTriggered: scope.menuData = null
            }
            readonly property var actions: {
                const d = scope.menuData
                if (!d) return []
                if (d.kind === "min") return [["Geri Getir",()=>Wins.restore(d.win)],["Kapat",()=>Wins.close(d.win)]]
                if (d.kind === "trash") return [["Aç",()=>scope._activateApp(d,null)],
                    [scope.confirmEmpty ? "Emin misin? Boşalt" : "Çöp Sepetini Boşalt",()=>{
                        if (!scope.confirmEmpty) { scope.confirmEmpty=true; return false }
                        emptyTrash.running=true
                    }]]
                const windows = scope._stateByKey[d.key]?.windows ?? []
                return windows.filter(w=>w).map(w=>[w.title,()=>Wins.focus(w)]).concat([
                    [],["Yeni Pencere",()=>scope._newWindow(d,null)],
                    [d.pinned ? "Dock'tan Çıkar" : "Dock'ta Tut",()=>{
                        if (d.entry) scope.savePins(d.pinned ? scope.pinnedIds.filter(i=>logic.lookupEntry(i)?.id !== d.entry.id) : [...scope.pinnedIds,d.entry.id])
                    }],[],["Gizle",()=>windows.forEach(w=>Wins.minimize(w))],["Çık",()=>windows.forEach(w=>Wins.close(w))]])
            }
            Process { id: emptyTrash; command: ["gio","trash","--empty"]; onExited: probe.running=true }
            Column {
                id: rows
                x: 6; y: 6; width: parent.width-12
                Repeater {
                    model: menu.actions
                    Rectangle {
                        required property var modelData
                        width: rows.width
                        height: modelData.length ? 24 : 1
                        radius: 8
                        color: !modelData.length ? Theme.line : rowMouse.containsMouse ? Theme.accent : "transparent"
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            verticalAlignment: Text.AlignVCenter
                            text: parent.modelData[0] ?? ""
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.family: Theme.ui
                            font.pixelSize: 13
                            color: Theme.text
                        }
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: if (parent.modelData[1] && parent.modelData[1]() !== false) scope.menuData=null
                        }
                    }
                }
            }
        }

        // Plain dark translucent hover label above the hovered icon (not glass).
        Rectangle {
            id: hoverTooltip
            readonly property bool showing: scope.active
                && scope._shown
                && !scope.menuData && scope.hoveredItem !== null
                && scope.hoveredLabel.length > 0
            readonly property real anchorCx: scope.hoveredItem
                ? (dockRow.x + scope.hoveredItem.x + scope.hoveredItem.width * 0.5)
                : 0
            readonly property real anchorTop: scope.hoveredItem
                ? (dockRow.y + scope.hoveredItem.height - scope.hoveredItem.displaySize)
                : 0

            x: Math.round(Math.max(8, Math.min(win.width - width - 8, anchorCx - width * 0.5)))
            y: Math.round(Math.max(4, anchorTop - height - 10))
            width: tipText.implicitWidth + 20
            height: 26
            radius: 13
            color: Qt.rgba(0.08, 0.08, 0.10, 0.86)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)
            opacity: showing ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }

            Text {
                id: tipText
                anchors.centerIn: parent
                text: scope.hoveredLabel
                textFormat: Text.PlainText
                font.family: Theme.ui
                font.pixelSize: Theme.small
                font.weight: Font.Medium
                color: Theme.text
            }
        }
    }
}
