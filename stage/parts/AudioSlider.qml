import QtQuick
import qs.common
Rectangle {
    id: slider
    required property var audio
    required property string glyph
    readonly property bool dragging: drag.pressed
    height: dragging ? 36 : 32
    Behavior on height { Gel {} }
    radius: height/2
    color: Theme.hover
    Rectangle {
        width: parent.height + (parent.width-parent.height)*Math.min(1,slider.audio?.volume ?? 0)
        height: parent.height; radius: height/2; color: "white"
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.leftMargin: slider.height
        function adjust(px) { if (slider.audio) slider.audio.volume = Math.max(0,Math.min(1,px/width)) }
        onPressed: e => adjust(e.x)
        onPositionChanged: e => { if (pressed) adjust(e.x) }
        onWheel: e => { if (slider.audio) adjust(width*(slider.audio.volume+Math.sign(e.angleDelta.y)*0.05)) }
    }
    Icon {
        width: parent.height; height: width
        color: "#202124"; size: 18
        text: slider.audio?.muted ? (slider.glyph === "mic" ? "mic_off" : "volume_off") : slider.glyph
        TapHandler { onTapped: if (slider.audio) slider.audio.muted = !slider.audio.muted }
    }
}
