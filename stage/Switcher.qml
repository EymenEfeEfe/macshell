import QtQuick
import qs.common
import qs.glass

Item {
    id: root
    required property Backdrop backdrop
    property bool open
    property bool session: false
    property bool elapsed: false
    readonly property bool active: open && session && elapsed
    visible: active
    signal done()
    property var order: []
    property int index: 0
    readonly property var windows: session ? sorted() : []
    readonly property var apps: order.filter(id => windows.some(w => w && Wins.appId(w) === id))
    readonly property var selected: windows.find(w => w && Wins.appId(w) === apps[index])
    function sorted() {
        return Wins.byUse(Wins.open).concat(Wins.byUse(Wins.minimized))
    }
    function move(delta) {
        if (apps.length) index = ((index+delta)%apps.length+apps.length)%apps.length
    }
    function commit() {
        if (!session) return
        const win = selected
        done()
        Wins.focusNext(win)
    }
    onAppsChanged: if (session) {
        if (!apps.length) Qt.callLater(() => { if (session && !apps.length) done() })
        else index = Math.min(index,apps.length-1)
    }
    Connections {
        target: Ui
        function onSwitchStep(delta) {
            if (root.session) { root.move(delta); return }
            root.order = [...new Set(root.sorted().map(w => Wins.appId(w)))]
            if (!root.order.length) return
            root.session = true
            root.index = delta < 0 ? root.apps.length-1 : Math.min(1,root.apps.length-1)
            delay.start()
            Ui.open("switcher")
        }
        function onSwitchCommit() { root.commit() }
        function onViewChanged() {
            if (Ui.view === "switcher") return
            root.session = false
            delay.stop()
            root.elapsed = false
            root.order = []
        }
    }
    Timer { id: delay; interval: 90; onTriggered: root.elapsed = true }
    onOpenChanged: if (open) forceActiveFocus()
    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Escape: done(); break
        case Qt.Key_Left: move(-1); break
        case Qt.Key_Right: move(1); break
        case Qt.Key_Q: if (selected) Wins.quit(selected); break
        case Qt.Key_H: if (selected) Wins.hide(selected); break
        default: return
        }
        event.accepted = true
    }
    onActiveChanged: if (active) forceActiveFocus()
    readonly property real tile: Math.min(96,(Math.min(width,1700)-40-gap*Math.max(0,apps.length-1))/Math.max(1,apps.length))
    readonly property real gap: Math.min(12,Math.min(width,1700)/Math.max(1,apps.length)/4)
    Item {
        id: panel
        anchors.centerIn: parent
        width: 40+root.apps.length*(root.tile+root.gap)-root.gap
        height: root.tile+62
        LiquidGlass {
            anchors.fill: parent
            anchors.margins: -30
            origin: Qt.point(panel.x-30,panel.y-30)
            backdrop: root.backdrop
            shape0: Qt.rect(30,30,panel.width,panel.height)
            radA: Qt.vector4d(34,0,0,0)
            frost: 1
            dim: 0.68
        }
        MouseArea { anchors.fill: parent }
        Rectangle {
            id: highlight
            x: 20+root.index*(root.tile+root.gap)
            y: 20
            width: root.tile
            height: width
            radius: 22
            color: Qt.rgba(1,1,1,0.16)
            Behavior on x { enabled: root.active; Gel {} }
        }
        Repeater {
            model: root.active ? root.apps : []
            Item {
                required property int index
                required property string modelData
                readonly property var win: root.windows.find(w => w && Wins.appId(w) === modelData)
                x: 20+index*(root.tile+root.gap)
                y: 20
                width: root.tile
                height: width
                Image {
                    anchors.fill: parent
                    source: parent.win ? Wins.icon(parent.win) : ""
                    fillMode: Image.PreserveAspectFit
                    opacity: Wins.open.some(w => w && Wins.appId(w) === parent.modelData) ? 1 : 0.55
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: root.index = parent.index
                    onClicked: { root.index = parent.index; root.commit() }
                }
            }
        }
        Text {
            x: Math.max(6,Math.min(panel.width-width-6,highlight.x+(root.tile-width)/2))
            y: 24+root.tile
            width: Math.min(implicitWidth,panel.width-12)
            elide: Text.ElideRight
            text: root.selected ? Wins.appName(root.selected) : ""
            textFormat: Text.PlainText
            color: "white"
            font { family: Theme.ui; pixelSize: 13; weight: Font.DemiBold }
        }
    }
}
