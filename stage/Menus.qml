import QtQuick
import Quickshell
import qs.common
import qs.glass
import "menus"

Item {
    id: root
    required property Backdrop backdrop
    property bool open
    readonly property bool active: open || travel > 0.001 || closeMotion.running
    signal done()
    visible: active
    enabled: open
    property real travel: open ? 1 : 0
    Behavior on travel { Gel { id: closeMotion; epsilon: 0.002 } }
    AppMenus { id: dataSource }
    QsMenuOpener { id: tray; menu: root.open && Ui.menu === "tray" ? Ui.menuData?.menu ?? null : null }
    property var path: []
    property var branch: path[path.length-1]
    QsMenuOpener { id: childTray; menu: root.branch?.branch ?? null }
    function entries(opener) {
        return opener.children.values.map(e => ({
            text:e.text, separator:e.isSeparator, enabled:e.enabled, checked:e.checkState === Qt.Checked,
            branch:e.hasChildren ? e : null, run:() => { if (e) e.triggered() }
        }))
    }
    Connections {
        target: root.open && Ui.menu === "tray" ? Ui.menuData : null
        function onDestroyed() { if (root.open && Ui.menu === "tray") root.done() }
    }
    property bool flashing: false
    property var chosen
    property var pendingKey
    SequentialAnimation {
        id: blink
        ScriptAction { script: root.flashing = true }
        PauseAnimation { duration: 45 }
        ScriptAction { script: root.flashing = false }
        PauseAnimation { duration: 45 }
        ScriptAction { script: {
            const r = root.chosen
            if (!r.delayed && Ui.menu === "tray") { r.run(); root.done(); return }
            root.done()
            if (r.delayed) { root.pendingKey = r.run; Qt.callLater(() => sendKey.restart()) }
            else r.run()
        } }
    }
    SequentialAnimation {
        id: sendKey
        PauseAnimation { duration: 120 }
        ScriptAction { script: { if (!Ui.modal) root.pendingKey?.(); root.pendingKey = null } }
    }
    function reset() {
        blink.stop()
        dwell.stop()
        flashing = false
        path = []
        main.current = -1
        sub.current = -1
    }
    Connections { target: Ui; function onMenuChanged() { root.reset() } function onMenuDataChanged() { root.reset() } }
    onOpenChanged: { reset(); if (open) forceActiveFocus() }
    function valid(r) { return !!r && !r.separator && r.enabled !== false }
    function expand(panel,i) {
        const r = panel.rows[i]
        if (!valid(r) || !(r.children || r.branch)) return
        path = panel === main ? [r] : path.concat([r])
        sub.current = -1
    }
    Timer {
        id: dwell
        property var panel
        property int index
        interval: 120
        onTriggered: root.expand(panel,index)
    }
    function hover(panel,i) {
        if (blink.running) return
        dwell.stop()
        const r = panel.rows[i]
        panel.current = valid(r) ? i : -1
        if (panel === main && path[0] !== r) path = []
        if (valid(r) && (r.children || r.branch) && path[0] !== r) {
            dwell.panel = panel; dwell.index = i; dwell.restart()
        }
    }
    function choose(panel,i) {
        const r = panel.rows[i]
        if (!valid(r) || blink.running) return
        dwell.stop()
        panel.current = i
        if (r.children || r.branch) expand(panel,i)
        else { chosen = r; blink.start() }
    }
    Keys.onPressed: e => {
        const p = path.length ? sub : main
        if (e.key === Qt.Key_Escape) done()
        else if (blink.running) {}
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) choose(p,p.current)
        else if (e.key === Qt.Key_Left && path.length) path = path.slice(0,-1)
        else if (e.key === Qt.Key_Right && (p.rows[p.current]?.children || p.rows[p.current]?.branch)) expand(p,p.current)
        else if (e.key === Qt.Key_Right || e.key === Qt.Key_Left) MenuBarState.step(e.key === Qt.Key_Left ? -1 : 1)
        else {
            const dir = e.key === Qt.Key_Up ? -1 : 1
            const letter = e.text.toLocaleLowerCase("tr")
            if (e.key !== Qt.Key_Up && e.key !== Qt.Key_Down && !letter) return
            for (let n=1;n<=p.rows.length;n++) {
                const start = p.current < 0 && dir < 0 ? 0 : p.current
                const i = (start+dir*n+p.rows.length)%p.rows.length
                if (valid(p.rows[i]) && (!letter || p.rows[i].text.toLocaleLowerCase("tr").startsWith(letter))) {
                    p.current=i; break
                }
            }
        }
        e.accepted = true
    }
    LiquidGlass {
        anchors.fill: parent
        backdrop: root.backdrop
        frost: 1
        dim: 0.68
        lens: Math.min(1,Math.max(0,root.travel))
        radA: Qt.vector4d(14,14,14,14)
        shape0: Qt.rect(main.x,main.y,main.width*main.scale,main.height*main.scale)
        shape1: sub.visible ? Qt.rect(sub.x,sub.y,sub.width,sub.height) : Qt.rect(0,0,0,0)
    }
    MenuPanel {
        id: main
        rows: !root.active ? [] : Ui.menu === "tray" ? root.entries(tray) : dataSource.rows(Ui.menu)
        x: Math.max(8,Math.min(root.width-width-8,Ui.menuX-6))
        y: Theme.barHeight+2
        maxHeight: root.height-y-8
        scale: Math.max(0.01,root.travel)
        transformOrigin: Item.TopLeft
        opacity: Math.max(0,(root.travel-0.3)/0.7)
        Behavior on x { enabled: root.open && root.travel > 0.9; Gel {} }
        Behavior on width { enabled: root.open && root.travel > 0.9; Gel {} }
        Behavior on height { enabled: root.open && root.travel > 0.9; Gel {} }
        blink: root.flashing && !sub.visible
        onHoverRow: i => root.hover(main,i)
        onChoose: i => root.choose(main,i)
    }
    MenuPanel {
        id: sub
        visible: root.open && root.path.length > 0
        rows: root.branch?.children ?? (root.branch?.branch ? root.entries(childTray) : [])
        x: main.x+main.width+width+10 < root.width ? main.x+main.width+2 : Math.max(8,main.x-width-2)
        y: Math.max(8,Math.min(root.height-height-8,main.y+main.offset(main.current)-6))
        maxHeight: root.height-16
        blink: root.flashing
        onHoverRow: i => root.hover(sub,i)
        onChoose: i => root.choose(sub,i)
    }
}
