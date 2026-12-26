import QtQuick
import qs.common
import ".."

// What was asked of Codex and what it answers, as a small chat of its own.
GlassCard {
    id: card
    property string data_: ""
    property bool running: false
    property bool open: true
    property bool full: false
    readonly property var talk: { try { return JSON.parse(data_) } catch (e) { return {} } }
    height: open ? 48 + box.height + 14 : 48
    Behavior on height { Gel {} }

    Icon { x: 18; y: 14; text: "smart_toy"; size: 20; color: "#8ce99a" }
    Text { x: 46; y: 15; text: "Codex"; color: "white"; font.family: Theme.ui; font.pixelSize: 14; font.weight: Font.DemiBold }
    Text { x: 100; y: 17; text: card.running ? (card.talk.id ? "çalışıyor · " + card.talk.steps + " adım" : "başlıyor") : "bitti · " + (card.talk.steps ?? 0) + " adım"; color: Look.dim; font.family: Theme.ui; font.pixelSize: 12 }
    Icon { anchors { right: parent.right; rightMargin: 18 } y: 14; text: card.open ? "expand_less" : "expand_more"; size: 20; color: Look.dim }
    MouseArea { width: parent.width; height: 46; onClicked: card.open = !card.open }

    Flickable {
        id: box
        x: 16; y: 48
        width: parent.width - 32
        height: Math.min(360, talkColumn.height)
        contentHeight: talkColumn.height
        visible: card.open
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Stays on the newest answer while it works.
        onContentHeightChanged: if (card.running) contentY = Math.max(0, contentHeight - height)
        Column {
            id: talkColumn
            width: box.width
            spacing: 8
            Rectangle {
                visible: !!card.talk.prompt
                anchors.right: parent.right
                width: parent.width * 0.86
                height: ask.height + (more.visible ? 36 : 20)
                radius: 16
                color: "#800a84ff"
                EditText {
                    id: ask
                    x: 12; y: 10
                    width: parent.width - 24
                    height: card.full ? implicitHeight : Math.min(implicitHeight, 76)
                    clip: true
                    text: card.talk.prompt ?? ""
                    font.pixelSize: 13
                }
                Text {
                    id: more
                    visible: ask.implicitHeight > 76
                    anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 7 }
                    text: card.full ? "Kısalt" : "Tamamını göster"
                    color: "white"; font.family: Theme.ui; font.pixelSize: 11; font.weight: Font.DemiBold
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: card.full = !card.full }
                }
            }
            Repeater {
                model: card.talk.replies ?? []
                Rectangle {
                    required property string modelData
                    width: talkColumn.width * 0.92
                    height: reply.height + 20
                    radius: 16
                    color: "#26ffffff"
                    EditText { id: reply; x: 12; y: 10; width: parent.width - 24; text: parent.modelData; font.pixelSize: 13 }
                }
            }
        }
    }
}
