import QtQuick
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import qs.common
import qs.glass
import qs.views
import "parts"

Item {
    id: root
    required property Backdrop backdrop
    property bool open
    readonly property bool active: open || glass.lens > 0
    visible: active
    enabled: open
    signal done()
    onOpenChanged: if (open) forceActiveFocus()
    Keys.onEscapePressed: done()
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi)
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired)
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0]
    readonly property var mic: Pipewire.defaultAudioSource?.audio
    readonly property var profiles: [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
    readonly property int panelLeft: width - 354
    readonly property int panelTop: Theme.barHeight + 10
    PwObjectTracker { objects: root.active ? [Pipewire.defaultAudioSink,Pipewire.defaultAudioSource].filter(Boolean) : [] }
    component Tile: Piece {
        sourcePoint: Qt.point(root.width - 174,Theme.barHeight/2)
        expanded: root.open
        last: 5
    }
    component Toggle: Row {
        id: toggle
        required property string glyph
        required property string label
        required property bool selected
        signal invoked()
        spacing: 7
        Rectangle {
            width: 34; height: width; radius: width/2
            color: toggle.selected ? "white" : Theme.hover
            Icon { anchors.centerIn: parent; size: 19; color: toggle.selected ? "#202124" : "white"; text: toggle.glyph }
        }
        Label { anchors.verticalCenter: parent.verticalCenter; text: toggle.label; font.pixelSize: 13 }
        TapHandler { onTapped: toggle.invoked() }
    }
    PieceGlass {
        id: glass
        anchors.fill: parent
        backdrop: root.backdrop
        frost: 1
        dim: 0.68
        pieces: [connections,media,sound,...Array.from({length:choices.count},(_,i)=>choices.itemAt(i))]
    }
    Tile {
        id: connections
        destination: Qt.rect(root.panelLeft,root.panelTop,164,160)
        Column {
            x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 10
            Toggle {
                visible: !!root.wifi || !!root.wired
                label: root.wifi ? "Wi-Fi" : "Ethernet"
                glyph: root.wifi ? "wifi" : "lan"
                selected: root.wifi ? Networking.wifiEnabled : !!root.wired?.connected
                onInvoked: {
                    if (root.wifi) Networking.wifiEnabled = !Networking.wifiEnabled
                    else if (root.wired.connected) root.wired.disconnect()
                    else root.wired.network?.connect()
                }
            }
            Toggle {
                visible: !!Bluetooth.defaultAdapter
                label: "Bluetooth"; glyph: "bluetooth"; selected: !!Bluetooth.defaultAdapter?.enabled
                onInvoked: Bluetooth.defaultAdapter.enabled = !selected
            }
            Toggle { label: "Rahatsız etme"; glyph: "do_not_disturb_on"; selected: Notifs.dnd; onInvoked: Notifs.dnd = !selected }
        }
    }
    Tile {
        id: media
        order: 1
        destination: Qt.rect(root.panelLeft+176,root.panelTop,164,160)
        Column {
            width: parent.width-26; anchors.centerIn: parent; spacing: 4
            Item {
                width: 48; height: 48
                anchors.horizontalCenter: root.player ? undefined : parent.horizontalCenter
                Icon { anchors.centerIn: parent; visible: art.status !== Image.Ready; text: "music_note"; size: 26 }
                Image { id: art; anchors.fill: parent; asynchronous: true; fillMode: Image.PreserveAspectCrop; source: root.player?.trackArtUrl ?? "" }
            }
            Label { width: parent.width; horizontalAlignment: root.player ? Text.AlignLeft : Text.AlignHCenter; font.weight: root.player ? Font.DemiBold : Font.Medium; opacity: root.player ? 1 : 0.7; text: root.player ? root.player.trackTitle || "Bilinmeyen parça" : "Çalan bir şey yok" }
            Label { width: parent.width; visible: !!text; text: root.player?.trackArtist ?? ""; font.pixelSize: 12; color: Theme.dim }
            Row {
                visible: !!root.player
                Repeater {
                    model: ["skip_previous",root.player?.isPlaying ? "pause" : "play_arrow","skip_next"]
                    Icon {
                        required property int index
                        required property string modelData
                        text: modelData; width: 40; height: 30
                        enabled: !![root.player?.canGoPrevious,root.player?.canTogglePlaying,root.player?.canGoNext][index]
                        opacity: enabled ? 1 : 0.4
                        TapHandler { onTapped: { if (index === 0) root.player.previous(); else if (index === 1) root.player.togglePlaying(); else root.player.next() } }
                    }
                }
            }
        }
    }
    Tile {
        id: sound
        order: 2
        destination: Qt.rect(root.panelLeft,root.panelTop+172,340,root.mic ? 130 : 92)
        lit: output.dragging || input.dragging || pressed
        Column {
            anchors.centerIn: parent; width: parent.width-28; spacing: 6
            Label { text: "Ses"; font.weight: Font.DemiBold }
            AudioSlider { id: output; width: parent.width; glyph: "volume_up"; audio: Pipewire.defaultAudioSink?.audio }
            AudioSlider { id: input; visible: !!root.mic; width: parent.width; glyph: "mic"; audio: root.mic }
        }
    }
    Repeater {
        id: choices
        model: 3
        Tile {
            id: choice
            required property int index
            order: 3+index; corner: 26
            destination: Qt.rect(root.panelLeft+80+index*64,sound.destination.y+sound.destination.height+12,52,52)
            Rectangle {
                anchors.fill: parent; radius: 26
                readonly property bool selected: PowerProfiles.profile === root.profiles[choice.index]
                color: selected ? "white" : "transparent"
                enabled: choice.index < 2 || PowerProfiles.hasPerformanceProfile
                Accessible.name: ["Güç tasarrufu","Dengeli","Performans"][choice.index]
                Icon { anchors.centerIn: parent; text: ["eco","balance","bolt"][choice.index]; color: parent.selected ? "#202124" : "white"; opacity: parent.enabled ? 1 : 0.4 }
                TapHandler { onTapped: PowerProfiles.profile = root.profiles[choice.index] }
            }
        }
    }
}
