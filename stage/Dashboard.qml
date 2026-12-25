import QtQuick
import qs.common
import qs.glass
import "parts"
import "dash" as Dash

Item {
    id: root
    required property Backdrop backdrop
    property bool open
    readonly property bool active: open || glass.lens > 0
    readonly property Item hitItem: open ? region : null
    signal done()
    visible: active
    enabled: open
    readonly property real gridLeft: (width - 1020) / 2
    readonly property real gridTop: Theme.barHeight + 10
    property bool visited
    // A pointer that opened this and never moved is still on the bar's strip, not on this surface.
    readonly property bool inside: hover.hovered || Ui.atEdge
    onOpenChanged: visited = open && inside
    onInsideChanged: if (inside && open) visited = true

    Item {
        id: region
        z: 1
        x: root.gridLeft - 16
        width: 1052
        height: root.gridTop + 348
        HoverHandler {
            id: hover
            blocking: false
        }
    }
    Timer {
        interval: 350
        running: root.open && root.visited && !root.inside
        onTriggered: root.done()
    }
    Timer {
        interval: 900
        running: root.open && Ui.byHover && !root.visited
        onTriggered: root.done()
    }
    component Tile: Piece {
        corner: 28
        bloom: true
        last: 3
        expanded: root.open
        sourcePoint: Qt.point(root.width / 2, 0)
    }
    PieceGlass {
        id: glass
        // The clock redraws every frame, so the shader covers no more than the grid needs.
        width: parent.width
        height: root.gridTop + 332 + 64
        // Small text everywhere: thick glass, so windows behind never read through it.
        frost: 1
        dim: 0.68
        backdrop: root.backdrop
        pieces: [calendar, clock, weather, stats, media, profile]
    }
    Tile {
        id: calendar
        order: 0
        destination: Qt.rect(root.gridLeft + 344, root.gridTop + 0, 332, 332)
        Dash.Calendar { anchors.fill: parent; live: root.open }
    }
    Tile {
        id: clock
        order: 1
        destination: Qt.rect(root.gridLeft + 688, root.gridTop + 0, 160, 160)
        Dash.Clock { anchors.fill: parent; live: root.open }
    }
    Tile {
        id: weather
        order: 2
        destination: Qt.rect(root.gridLeft + 0, root.gridTop + 0, 332, 160)
        Dash.Weather { anchors.fill: parent; live: root.open }
    }
    Tile {
        id: stats
        order: 3
        destination: Qt.rect(root.gridLeft + 0, root.gridTop + 172, 332, 160)
        Dash.Stats { anchors.fill: parent; live: root.open }
    }
    Tile {
        id: media
        order: 2
        destination: Qt.rect(root.gridLeft + 688, root.gridTop + 172, 332, 160)
        Dash.Media { anchors.fill: parent; live: root.open }
    }
    Tile {
        id: profile
        order: 3
        destination: Qt.rect(root.gridLeft + 860, root.gridTop + 0, 160, 160)
        Dash.Profile { anchors.fill: parent; live: root.open }
    }
}
