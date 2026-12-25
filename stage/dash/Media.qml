import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs.common
import "../parts"

Item {
    id: root
    property bool live
    readonly property var player: Mpris.players.values.find(p => p.isPlaying)
        ?? Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Paused)
    readonly property real duration: Math.max(0, player?.length ?? 0)
    property real elapsed: 0
    function sample() { elapsed = Math.max(0, player?.position ?? 0) }
    function stamp(value) {
        const seconds = Math.floor(value)
        return Math.floor(seconds/60) + ":" + String(seconds%60).padStart(2,"0")
    }
    onLiveChanged: if (live) sample()
    onPlayerChanged: if (live) sample()
    Connections {
        target: root.live ? root.player ?? null : null
        function onPositionChanged() { root.sample() }
    }
    Timer { running: root.live && !!root.player?.isPlaying; interval: 1000; repeat: true; onTriggered: root.sample() }

    Column {
        visible: !root.player; anchors.centerIn: parent; spacing: 6
        AnimatedImage {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 88; height: 78; fillMode: Image.PreserveAspectFit
            source: "bongocat.gif"; playing: false
        }
        Label { text: "Çalan bir şey yok"; color: Theme.dim }
    }
    Item {
        anchors.fill: parent; anchors.margins: 16; visible: !!root.player
        ClippingRectangle {
            width: 128; height: 128; radius: 12; color: Theme.raised
            Icon { anchors.centerIn: parent; text: "music_note"; size: 42; visible: art.status !== Image.Ready }
            Image { id: art; anchors.fill: parent; source: root.player?.trackArtUrl ?? ""; asynchronous: true; fillMode: Image.PreserveAspectCrop }
        }
        Item {
            x: 142; width: parent.width-x; height: parent.height
            Label { width: parent.width; text: root.player?.trackTitle || "Bilinmeyen parça"; font.weight: Font.DemiBold; font.pixelSize: 17 }
            Label { y: 24; width: parent.width; text: root.player?.trackArtist ?? ""; color: Theme.dim }
            Item {
                y: 48; width: parent.width; height: 22
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Theme.line
                    Rectangle { width: parent.width * (root.duration ? Math.min(1,root.elapsed/root.duration) : 0); height: 4; radius: 2; color: Theme.text }
                }
                TapHandler {
                    enabled: !!root.player?.canSeek && root.duration > 0
                    onTapped: point => { root.player.position = root.duration * Math.max(0,Math.min(1,point.position.x/parent.width)); root.sample() }
                }
            }
            component TimeLabel: Label { y: 68; font.pixelSize: 11; font.features: ({ "tnum": 1 }); color: Theme.dim }
            TimeLabel { text: root.stamp(root.elapsed) }
            TimeLabel { anchors.right: parent.right; text: root.stamp(root.duration) }
            Row {
                anchors.bottom: parent.bottom
                Repeater {
                    model: ["skip_previous", root.player?.isPlaying ? "pause" : "play_arrow", "skip_next"]
                    Icon {
                        required property string modelData
                        required property int index
                        width: 34; height: 36; text: modelData
                        enabled: !![root.player?.canGoPrevious, root.player?.canTogglePlaying, root.player?.canGoNext][index]
                        opacity: enabled ? 1 : 0.35
                        TapHandler { onTapped: { if (index === 0) root.player.previous(); else if (index === 1) root.player.togglePlaying(); else root.player.next() } }
                    }
                }
            }
            AnimatedImage {
                anchors.right: parent.right; anchors.bottom: parent.bottom
                visible: !!root.player?.isPlaying; playing: root.live && visible
                source: "bongocat.gif"; width: 42; height: 34; fillMode: Image.PreserveAspectFit
            }
        }
    }
}
