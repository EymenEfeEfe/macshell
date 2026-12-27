import QtQuick
import qs.common

Kart {
    id: root
    glyph: "lightbulb"
    title: "Işık"
    note: Durum.light === "renk" ? "Fare kapanınca renkleri unutur, bu uygulama açıkken geri gelirler." : ""

    property int zone: -1 // -1 all three
    property var draft: Durum.colors
    Connections { target: Durum; function onColorsChanged() { root.draft = Durum.colors } }
    readonly property color shown: draft[Math.max(0, zone)]
    readonly property var swatches: ["#ff0000", "#ff5a00", "#ffc800", "#00ff00", "#00ffc8", "#0050ff", "#8c00ff", "#ff0078", "#ffffff"]
    function hex(c: color): string { return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") }
    function paint(c: color): void { draft = draft.map((old, i) => zone < 0 || zone === i ? hex(c) : old) }

    Secici {
        width: parent.width
        choices: [{ text: "Kapalı", value: "kapali" }, { text: "Renk", value: "renk" }, { text: "Gökkuşağı", value: "gokkusagi" }]
        value: Durum.light
        onChosen: v => Durum.setLight(v, Durum.colors)
    }
    Column {
        visible: Durum.light === "renk"
        width: parent.width
        spacing: 14
        Row {
            spacing: 8
            Repeater {
                model: ["Hepsi", "Üst", "Orta", "Alt"]
                Rectangle {
                    id: part
                    required property string modelData
                    required property int index
                    readonly property bool selected: root.zone === index - 1
                    width: row.width + 24; height: 32; radius: 16
                    color: selected ? Qt.rgba(1, 1, 1, 0.2) : hover.hovered ? Theme.hover : "transparent"
                    border { width: 1; color: selected ? "transparent" : Theme.line }
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData
                    Row {
                        id: row
                        anchors.centerIn: parent
                        spacing: 7
                        Rectangle { visible: part.index > 0; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: root.draft[Math.max(0, part.index - 1)] }
                        Yazi { text: part.modelData; font.weight: Font.Medium }
                    }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.zone = part.index - 1 }
                }
            }
        }
        Row {
            id: palette
            width: parent.width
            spacing: (width - 9 * 28) / 8
            Repeater {
                model: root.swatches
                Rectangle {
                    id: swatch
                    required property string modelData
                    width: 28; height: 28; radius: 14
                    color: modelData
                    border { width: 1; color: Qt.rgba(1, 1, 1, 0.25) }
                    scale: tap.pressed ? 0.9 : 1
                    Behavior on scale { Gel { epsilon: 0.002 } }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 36; height: 36; radius: 18
                        color: "transparent"
                        border { width: 2; color: "#f4f4f6" }
                        visible: root.draft.every((c, i) => root.zone >= 0 && root.zone !== i || c === swatch.modelData)
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { id: tap; onTapped: { root.paint(swatch.modelData); Durum.setLight("renk", root.draft) } }
                }
            }
        }
        Kaydirici {
            width: parent.width
            ramp: ["hue"]
            value: Math.max(0, root.shown.hsvHue)
            knobColor: root.shown
            onMoved: v => root.paint(Qt.hsva(Math.min(v, 0.999), 1, 1, 1))
            onCommitted: Durum.setLight("renk", root.draft)
        }
    }
}
