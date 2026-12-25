import QtQuick
import Quickshell.Services.Pipewire
import qs.glass
import qs.common
import "parts"
Item {
    id: root
    required property Backdrop backdrop
    property bool open
    readonly property bool active: open || progress > 0.001
    readonly property bool wanted: hold.running
    property real progress: open ? 1 : 0
    Behavior on progress { Gel { epsilon: 0.002 } }
    visible: active
    onOpenChanged: if (open) forceActiveFocus()
    Keys.onEscapePressed: done()
    signal done()
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.audio ?? null
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }
    Timer { id: hold; interval: 1500 }
    property var observedAudio: null
    property real previousVolume: 0
    property bool previousMute: false
    function observe() {
        if (!sink?.ready || !audio) {
            observedAudio = null
            return
        }
        if (observedAudio === audio && (previousVolume !== audio.volume || previousMute !== audio.muted))
            hold.restart()
        observedAudio = audio
        previousVolume = audio.volume
        previousMute = audio.muted
    }
    onAudioChanged: Qt.callLater(observe)
    Connections {
        target: root.sink
        function onReadyChanged() { Qt.callLater(root.observe) }
    }
    Connections {
        target: root.audio
        function onVolumesChanged() { Qt.callLater(root.observe) }
        function onMutedChanged() { Qt.callLater(root.observe) }
    }
    property real level: audio?.muted ? 0 : audio?.volume ?? 0
    Behavior on level { NumberAnimation { duration: 120 } }
    LiquidGlass {
        id: glass
        x: root.width-324; y: 0; width: 324; height: 136
        backdrop: root.backdrop
        lens: Math.min(1,Math.max(0,root.progress))
        shape0: Qt.rect(80-50*lens,20+30*lens,280*lens,56*lens)
        radA: Qt.vector4d(28,0,0,0)
        frost: Theme.clearFrost
        dim: Theme.clearDim
    }
    Row {
        x: glass.x + glass.shape0.x + 18; y: glass.shape0.y + 15
        opacity: Math.max(0,(glass.lens-0.6)/0.4)
        spacing: 12
        Icon { text: root.level <= 0 ? "volume_off" : root.level < 0.5 ? "volume_down" : "volume_up"; size: 24 }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 150; height: 5; radius: 3; color: Theme.line
            Rectangle { width: parent.width*Math.min(1,root.level); height: 5; radius: 3; color: "white" }
        }
        Label { anchors.verticalCenter: parent.verticalCenter; text: "%" + Math.round(root.level*100); font.features: ({"tnum":1}) }
    }
}
