import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.common
import qs.glass
import "mission"
import "mission/Layout.js" as Layout

Item {
    id: root
    required property Backdrop backdrop
    property bool open
    readonly property bool active: open || flight.running || progress !== 0
    visible: active
    enabled: open
    signal done()
    property real progress: open ? 1 : 0
    Behavior on progress { Gel { id: flight; epsilon: 0.0001 } }
    property int workspace: 1
    property string selection: ""
    property bool dragging: false
    property int targetSpace: 0
    readonly property var windows: active ? Wins.open.filter(w => w?.workspace?.id === workspace) : []
    readonly property var layout: Layout.arrange(windows.map(w => ({id:w.address,g:Wins.frame(w)})),width,height)
    property bool atTop: false
    readonly property bool expanded: atTop || dragging
    onOpenChanged: if (open) {
        workspace = Hyprland.focusedWorkspace?.id ?? 1
        selection = ""
        atTop = false
        dragging = false
        targetSpace = 0
        Hyprland.refreshToplevels()
        Hyprland.refreshWorkspaces()
        forceActiveFocus()
    }
    function visit(id) { Wins.goTo(id); done() }
    function choose(win) { done(); if (win) Wins.focusNext(win) }
    function navigate(dx,dy) {
        const current = layout[selection]
        let best = "", cost = Infinity
        for (const id of Object.keys(layout)) {
            const r = layout[id]
            if (!current) { best = id; break }
            const x = r.x+r.w/2-current.x-current.w/2
            const y = r.y+r.h/2-current.y-current.h/2
            if (dx*x+dy*y <= 0) continue
            const d = x*x+y*y
            if (d<cost) { best=id; cost=d }
        }
        if (best) selection=best
    }
    Keys.onPressed: e => {
        switch(e.key) {
        case Qt.Key_Escape: done(); break
        case Qt.Key_Return: case Qt.Key_Enter:
            const win = windows.find(w => w?.address === selection)
            if (win) choose(win)
            break
        case Qt.Key_Left: navigate(-1,0); break
        case Qt.Key_Right: navigate(1,0); break
        case Qt.Key_Up: navigate(0,-1); break
        case Qt.Key_Down: navigate(0,1); break
        default:
            if (e.key<Qt.Key_1 || e.key>Qt.Key_9) return
            visit(e.key-Qt.Key_0)
        }
        e.accepted=true
    }
    Loader {
        anchors.fill: parent
        active: root.active
        sourceComponent: Item {
            FileView { id: path; path: Quickshell.env("HOME")+"/.local/state/caelestia/wallpaper/path.txt" }
            Rectangle { anchors.fill: parent; color: "black"; z: -2000000 }
            Image {
                id: wallpaper
                z: -1999999
                anchors.fill: parent
                source: path.text().trim() ? "file://"+path.text().trim() : ""
                sourceSize.width: 1920
                fillMode: Image.PreserveAspectCrop
            }
            Repeater {
                model: Hyprland.toplevels
                Item {
                    id: tile
                    required property var modelData
                    visible: modelData?.workspace?.id === root.workspace && root.workspace > 0
                    readonly property var geom: Wins.frame(modelData)
                    readonly property var dest: root.layout[modelData?.address] ?? {x:geom.x,y:geom.y,w:geom.width,h:geom.height}
                    property real tx: dest.x
                    property real ty: dest.y
                    property real tw: dest.w
                    property real th: dest.h
                    Behavior on tx { Gel {} }
                    Behavior on ty { Gel {} }
                    Behavior on tw { Gel {} }
                    Behavior on th { Gel {} }
                    readonly property real t: root.progress
                    x: geom.x+(tx-geom.x)*t
                    y: geom.y+(ty-geom.y)*t
                    width: geom.width+(tw-geom.width)*t
                    height: geom.height+(th-geom.height)*t
                    readonly property bool marked: mouse.containsMouse || root.selection === modelData?.address
                    z: drag.active ? 10000 : marked && t>0.95 ? 9999 : -Wins.depth(modelData)
                    Item {
                        id: card
                        width: tile.width
                        height: tile.height
                        property real offsetX: drag.active ? drag.activeTranslation.x : 0
                        property real offsetY: drag.active ? drag.activeTranslation.y : 0
                        Behavior on offsetX { enabled: !drag.active; Gel {} }
                        Behavior on offsetY { enabled: !drag.active; Gel {} }
                        x: offsetX
                        y: offsetY
                        readonly property real corner: 14*width/Math.max(1,tile.geom.width)
                        RectangularShadow { anchors.fill: parent; radius: card.corner; blur: 16; offset.y: 5; color: "#66000000" }
                        Picture { anchors.fill: parent; win: tile.visible ? tile.modelData : null; live: root.open; radius: card.corner }
                        Rectangle {
                            anchors.fill: parent
                            radius: card.corner
                            color: "transparent"
                            visible: tile.marked && tile.t>0.95
                            border.width: 4
                            border.color: "#e6ffffff"
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            onClicked: e => {
                                if (e.button === Qt.MiddleButton) Wins.close(tile.modelData)
                                else root.choose(tile.modelData)
                            }
                        }
                        DragHandler {
                            id: drag
                            target: null
                            onActiveChanged: {
                                root.dragging=active
                                if (!active) {
                                    if (root.targetSpace) Wins.moveTo(tile.modelData,String(root.targetSpace))
                                    root.targetSpace=0
                                }
                            }
                            onCentroidChanged: if (active) {
                                const p = strip.mapFromItem(card,centroid.position)
                                const dest = strip.childAt(p.x,p.y)
                                root.targetSpace = dest?.space ?? 0
                            }
                        }
                        Rectangle {
                            visible: tile.marked && tile.t>0.95 && !drag.active
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height-height/2
                            radius: 28
                            color: "transparent"
                            LiquidGlass {
                                anchors.fill: parent
                                anchors.margins: -24
                                backdrop: root.backdrop
                                origin: Qt.point(tile.x+card.x+parent.x-24,tile.y+card.y+parent.y-24)
                                shape0: Qt.rect(24,24,parent.width,parent.height)
                                radA: Qt.vector4d(27,0,0,0)
                                dim: 0.82
                            }
                            height: 54
                            width: title.width+72
                            Image { x: 4; y: 3; width: 48; height: 48; source: tile.modelData ? Wins.icon(tile.modelData) : "" }
                            Text {
                                id: title
                                x: 56
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth,320)
                                text: tile.modelData?.title ?? ""
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: "white"
                                font.family: Theme.ui
                            }
                        }
                    }
                }
            }
            Item {
                z: 11000
                width: parent.width
                height: 160
                HoverHandler { onHoveredChanged: root.atTop = hovered }
            }
            ShaderEffect {
                anchors.fill: parent
                z: 12000
                property var source: root.backdrop.sharp
                visible: root.backdrop.ready && opacity > 0
                opacity: Math.max(0,1-Math.abs(root.progress)*10)
            }
            Row {
                id: strip
                z: 11001
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                spacing: 8
                opacity: Math.min(1,root.progress*2)
                Repeater {
                    model: Math.max(5,...Hyprland.workspaces.values.map(w => w?.id ?? 0))
                    Item {
                        id: spaceItem
                        required property int index
                        readonly property int space: index+1
                        width: Math.min(160,(root.width-32)/Math.max(1,strip.children.length-1)-8)
                        height: root.expanded ? 134 : 34
                        Item {
                            id: mini
                            width: parent.width
                            height: width*9/16
                            visible: root.expanded
                            layer.enabled: visible
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: miniMask }
                            Rectangle { anchors.fill: parent; color: "black" }
                            Image { anchors.fill: parent; source: mini.visible ? wallpaper.source : ""; sourceSize.width: 1920; fillMode: Image.PreserveAspectCrop }
                            Repeater {
                                model: mini.visible ? Wins.open.filter(w => w?.workspace?.id === spaceItem.space) : []
                                Picture {
                                    required property var modelData
                                    win: modelData
                                    live: root.open && spaceItem.space === root.workspace
                                    readonly property var g: Wins.frame(win)
                                    x: g.x*mini.width/root.width
                                    y: g.y*mini.height/root.height
                                    width: g.width*mini.width/root.width
                                    height: g.height*mini.height/root.height
                                    radius: 1
                                    z: 1000-Wins.depth(win)
                                }
                            }
                        }
                        Rectangle { id: miniMask; width: mini.width; height: mini.height; radius: 10; visible: false; layer.enabled: true }
                        Rectangle {
                            width: parent.width
                            height: root.expanded ? mini.height : 34
                            radius: 10
                            color: root.targetSpace === spaceItem.space ? "#55ffffff" : "transparent"
                            border.width: spaceItem.space === root.workspace || root.targetSpace === spaceItem.space ? 2 : 0
                            border.color: "white"
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: root.expanded ? mini.height+8 : 8
                            text: "Masaüstü "+spaceItem.space
                            color: "white"
                            font { family: Theme.ui; pixelSize: 14; weight: Font.DemiBold }
                        }
                        MouseArea { anchors.fill: parent; onClicked: root.visit(spaceItem.space) }
                    }
                }
            }
        }
    }
}
