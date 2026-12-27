import QtQuick
import qs.common

// Round button with an icon.
Rectangle {
    id: root
    required property string glyph
    required property string label
    property int size: 34
    signal clicked()
    width: size; height: size; radius: size / 2
    color: hover.hovered && enabled ? Theme.hover : Theme.raised
    opacity: enabled ? 1 : 0.35
    scale: tap.pressed ? 0.93 : 1
    Behavior on scale { Gel { epsilon: 0.002 } }
    Accessible.role: Accessible.Button
    Accessible.name: label
    Icon { anchors.centerIn: parent; size: root.size * 0.56; text: root.glyph }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: root.clicked() }
}
