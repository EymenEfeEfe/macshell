import QtQuick
import qs.common

Kart {
    id: root
    glyph: "speed"
    title: "Hassasiyet"
    note: Durum.known.includes("dpi") ? "Tekerin arkasındaki düğme bu adımlar arasında geçer."
        : "Fare şu anki ayarını söylemiyor. Bir adım seçtiğinde bu liste fareye yazılır."

    readonly property int current: Durum.steps[Durum.step] ?? 800
    // While dragging only the number here changes, the mouse is written to when the knob is let go.
    property int draft: current
    onCurrentChanged: draft = current
    // Every doubling takes the same distance, as the hand feels it.
    function toValue(p: real): int { return Math.max(100, Math.min(18000, Math.round(100 * Math.pow(180, p) / 100) * 100)) }
    function toPlace(d: int): real { return Math.log(d / 100) / Math.log(180) }
    function put(d: int): void {
        const v = Math.max(100, Math.min(18000, d));
        draft = v;
        if (v !== current)
            Durum.setSteps(Durum.steps.map((s, i) => i === Durum.step ? v : s), Durum.step);
    }

    side: Yazi {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        text: Durum.steps.length + " / 5 adım"
        color: Theme.dim
        font.pixelSize: 12
    }

    Item {
        width: parent.width
        height: 50
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Text {
                id: number
                text: root.draft.toLocaleString(Qt.locale("tr_TR"), "f", 0)
                color: Theme.text
                font { family: Theme.display; pixelSize: 46; weight: Font.DemiBold; letterSpacing: -1; features: ({ "tnum": 1 }) }
            }
            Yazi { anchors.baseline: number.baseline; text: "DPI"; color: Theme.dim; font { pixelSize: 15; weight: Font.Medium } }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 8
            Dugme { glyph: "remove"; label: "100 azalt"; enabled: root.draft > 100; onClicked: root.put(root.draft - 100) }
            Dugme { glyph: "add"; label: "100 artır"; enabled: root.draft < 18000; onClicked: root.put(root.draft + 100) }
        }
    }
    Kaydirici {
        id: slider
        width: parent.width
        value: root.toPlace(root.draft)
        onMoved: v => root.draft = root.toValue(v)
        onCommitted: root.put(root.draft)
        Keys.onLeftPressed: root.put(root.draft - 100)
        Keys.onRightPressed: root.put(root.draft + 100)
    }
    Flow {
        width: parent.width
        spacing: 8
        Repeater {
            model: Durum.steps.length
            Rectangle {
                id: chip
                required property int index
                readonly property bool selected: index === Durum.step
                readonly property bool removable: selected && Durum.steps.length > 1
                width: label.implicitWidth + 28 + (removable ? 20 : 0)
                height: 34
                radius: 17
                color: selected ? "#f4f4f6" : area.containsMouse ? Theme.hover : Theme.raised
                Behavior on width { Gel {} }
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                Accessible.role: Accessible.RadioButton
                Accessible.name: label.text + " DPI"
                // One area for both: the cross is the right end of the selected step.
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    readonly property bool onCross: chip.removable && containsMouse && mouseX > width - 30
                    onClicked: {
                        if (onCross)
                            Durum.setSteps(Durum.steps.filter((s, i) => i !== chip.index), Math.max(0, chip.index - 1));
                        else if (!chip.selected || !Durum.known.includes("dpi"))
                            Durum.setSteps(Durum.steps, chip.index);
                    }
                }
                Yazi {
                    id: label
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: chip.selected ? root.draft : Durum.steps[chip.index] ?? ""
                    color: chip.selected ? "#17181a" : Theme.text
                    font { weight: chip.selected ? Font.DemiBold : Font.Medium; features: ({ "tnum": 1 }) }
                }
                Icon {
                    visible: chip.removable
                    anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                    text: "close"; size: 16
                    color: area.onCross ? "#000000" : "#77797d"
                }
            }
        }
        Dugme {
            visible: Durum.steps.length < 5
            glyph: "add"; label: "Adım ekle"
            onClicked: Durum.setSteps([...Durum.steps, Math.min(18000, Math.max(...Durum.steps) + 400)], Durum.steps.length)
        }
    }
}
