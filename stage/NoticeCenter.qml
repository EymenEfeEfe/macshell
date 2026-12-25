import QtQuick
import QtQuick.Effects
import Quickshell
import qs.common
import qs.glass
import qs.views
import "parts"
import "notices"
import "dash" as Dash

Item {
    id: root
    required property Backdrop backdrop
    property bool open
    property real slide: open ? 1 : 0
    Behavior on slide { Gel { epsilon: 0.002 } }
    readonly property bool active: open || slide !== 0
    visible: active
    enabled: open
    signal done()
    Keys.onEscapePressed: done()
    property var expanded: []
    property var stamps: new Map()
    function remember() {
        const next = new Map()
        for (const n of Notifs.list) next.set(n, stamps.get(n) ?? Date.now())
        stamps = next
    }
    Connections { target: Notifs; function onListChanged() { root.remember() } }
    Component.onCompleted: remember()
    property date now: new Date()
    Timer { running: root.open; repeat: true; interval: 30000; onTriggered: root.now = new Date() }
    onOpenChanged: if (open) { expanded = []; scroll.contentY = 0; now = new Date(); forceActiveFocus() }
    readonly property var rows: {
        const groups = new Map()
        for (const n of active ? Notifs.list : []) {
            if (!groups.has(n.appName)) groups.set(n.appName, [])
            groups.get(n.appName).push(n)
        }
        return [].concat(...Array.from(groups.values()))
    }
    Rectangle {
        id: edgeMask
        width: viewport.width; height: viewport.height
        visible: false
        layer.enabled: viewport.layer.enabled
        gradient: Gradient {
            GradientStop { position: 0; color: scroll.atYBeginning ? "white" : "transparent" }
            GradientStop { position: 0.018; color: "white" }
            GradientStop { position: 0.982; color: "white" }
            GradientStop { position: 1; color: scroll.atYEnd ? "white" : "transparent" }
        }
    }
    Item {
        id: viewport
        x: root.width + 32 - 392 * root.slide
        y: Theme.barHeight + 10
        width: 348; height: parent.height-y-10
        clip: true
        layer.enabled: root.active && (!scroll.atYBeginning || !scroll.atYEnd)
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: edgeMask
        }
        readonly property var rects: {
            const out = []
            for (let i=0; i<cards.count; ++i) {
                const c = cards.itemAt(i)
                if (c && c.height > 8 && c.y+c.height > scroll.contentY && c.y < scroll.contentY+height)
                    out.push(Qt.rect(0,c.y-scroll.contentY,width,c.height-7))
            }
            return out
        }
        Repeater {
            model: root.active ? 2 : 0
            LiquidGlass {
                required property int index
                anchors.fill: parent
                origin: Qt.point(viewport.x,viewport.y)
                backdrop: root.backdrop; frost: 1; dim: 0.68; lens: Math.max(0,root.slide)
                function slot(i) { return viewport.rects[index*6+i] ?? Qt.rect(0,0,0,0) }
                shape0: slot(0); shape1: slot(1); shape2: slot(2)
                shape3: slot(3); shape4: slot(4); shape5: slot(5)
            }
        }
        Flickable {
            id: scroll
            anchors.fill: parent; contentHeight: column.height
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: column
                width: 348
                Item {
                    width: parent.width; height: 36
                    Label { text: "Bildirim Merkezi"; font.pixelSize: 15; font.weight: Font.DemiBold }
                    Capsule { anchors.right: parent.right; visible: cards.count>0; text: "Tümünü Temizle"; onInvoked: Notifs.clear() }
                }
                Label { visible: cards.count===0; text: "Yeni bildirim yok"; color: Theme.dim; height: 36 }
                Repeater {
                    id: cards
                    model: root.rows
                    Item {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property var n: modelData
                        readonly property bool first: index===0 || root.rows[index-1]?.appName !== n.appName
                        readonly property bool grouped: first && root.rows[index+1]?.appName === n.appName
                        readonly property bool unfolded: root.expanded.includes(n.appName)
                        readonly property int edges: grouped && !unfolded ? (root.rows[index+2]?.appName===n.appName ? 2 : 1) : 0
                        width: 348; height: first || unfolded ? Math.max(88,details.height+30)+7+edges*7 : 0
                        Behavior on height { Gel {} }
                        clip: true
                        Repeater {
                            model: card.edges
                            Rectangle { required property int index; x: 8+index*6; width: parent.width-2*x; y: parent.height-7-(index+1)*7; height: 2; radius: 1; color: Theme.hover }
                        }
                        MouseArea {
                            anchors.fill: parent; anchors.bottomMargin: 7
                            onClicked: {
                                if (card.grouped && !card.unfolded) root.expanded = [...root.expanded,card.n.appName]
                                else { card.n.actions.find(a=>a.identifier==="default")?.invoke(); root.done() }
                            }
                        }
                        HoverHandler { id: hover }
                        Image { x: 12; y: 14; width: 34; height: 34; source: card.n.image || Quickshell.iconPath(card.n.appIcon || card.n.desktopEntry, true) || Quickshell.iconPath(DesktopEntries.heuristicLookup(card.n.appName || "-")?.icon ?? "", "dialog-information"); fillMode: Image.PreserveAspectFit }
                        Column {
                            id: details
                            x: 56; y: 12; width: 278; spacing: 3
                            Item {
                                width: parent.width; height: 18
                                Label { width: parent.width-80; text: card.n.appName; color: Theme.dim; font.pixelSize: 12 }
                                Label {
                                    anchors.right: parent.right; visible: !hover.hovered; color: Theme.dim; font.pixelSize: 12
                                    text: {
                                        const t = root.stamps.get(card.n) ?? root.now.getTime()
                                        const m = Math.floor((root.now.getTime()-t)/60000)
                                        return m<1 ? "şimdi" : m<60 ? m+" dk önce" : Qt.formatTime(new Date(t),"HH:mm")
                                    }
                                }
                                Capsule { anchors.right: parent.right; visible: hover.hovered; text: "×"; onInvoked: card.n.dismiss() }
                            }
                            Label { width: parent.width; text: card.n.summary; font.weight: Font.DemiBold }
                            Label { width: parent.width; text: card.n.body; wrapMode: Text.Wrap; maximumLineCount: 4 }
                            Flow {
                                visible: hover.hovered; width: parent.width; spacing: 4
                                Repeater { model: card.n.actions.filter(a=>a.identifier!=="default"); Capsule { required property var modelData; text: modelData.text; onInvoked: modelData.invoke() } }
                            }
                            Capsule { visible: card.grouped && card.unfolded; text: "Daha az göster"; onInvoked: root.expanded=root.expanded.filter(k=>k!==card.n.appName) }
                        }
                    }
                }
                Item { height: 12; width: 1 }
                Item {
                    id: widgets
                    width: 348; height: 348
                    LiquidGlass {
                        anchors.fill: parent; backdrop: root.backdrop; origin: Qt.point(viewport.x,viewport.y+widgets.y-scroll.contentY)
                        shape0: Qt.rect(0,0,168,168); shape1: Qt.rect(180,0,168,168); shape2: Qt.rect(0,180,348,168)
                        radA: Qt.vector4d(28,28,28,28); lens: Math.max(0,root.slide); frost: 1; dim: 0.68
                    }
                    MouseArea { width: 168; height: 168 }
                    Column {
                        x: 16; y: 20
                        Label { text: root.now.toLocaleDateString(Qt.locale("tr_TR"),"dddd"); color: "#ff5f57"; font.pixelSize: 21; font.family: Theme.display }
                        Label { text: root.now.getDate(); font.pixelSize: 58; font.family: Theme.display }
                        Label { text: "Bugün etkinlik yok"; color: Theme.dim }
                    }
                    MouseArea { x: 180; width: 168; height: 168 }
                    Dash.Clock { x: 180; width: 168; height: 168; live: root.open }
                    MouseArea { y: 180; width: 348; height: 168 }
                    Dash.Weather { y: 180; width: 348; height: 168; live: root.open }
                }
            }
        }
    }
}
