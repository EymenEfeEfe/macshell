import QtQuick
import QtQuick.Effects
import Quickshell
import qs.common
import qs.glass
import ".."
import "../yazi"
import "../../stage/parts"

// Start screen: the greeting in glass letters, ideas under the composer and a row of widgets.
Item {
    id: root
    required property Item backdrop
    property rect area
    property bool compact
    property bool open: false
    property rect composerRect
    signal suggested(string text)
    signal folderAsked()
    readonly property bool active: open || glass.lens > 0 || greeting.opacity > 0
    visible: active
    enabled: open

    // The backdrop has to be there before anything blooms out of it.
    property bool bloom: open && backdrop.ready
    readonly property real mid: area.x + area.width / 2
    readonly property point origin: Qt.point(composerRect.x + composerRect.width / 2, composerRect.y + composerRect.height / 2)
    readonly property date now: clock.date
    SystemClock { id: clock; precision: SystemClock.Minutes }

    function ago(ms: real): string {
        const m = Math.max(0, Math.round((now.getTime() - ms) / 60000));
        return m < 1 ? "az önce" : m < 60 ? m + " dk önce" : m < 1440 ? Math.floor(m / 60) + " sa önce" : m < 2880 ? "dün" : Math.floor(m / 1440) + " gün önce";
    }

    // ---- greeting
    Item {
        id: greeting
        x: root.area.x
        y: root.composerRect.y - height - 26 - 30 * (1 - rise)
        width: root.area.width
        height: words.height + 24
        opacity: root.bloom ? 1 : 0
        property real rise: root.bloom ? 1 : 0
        Behavior on rise { Gel { epsilon: 0.002 } }
        Behavior on opacity { NumberAnimation { duration: root.bloom ? 500 : 180 } }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.locale("tr_TR").toString(root.now, "d MMMM dddd")
            font.pixelSize: 17
            font.weight: Font.DemiBold
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowOpacity: 0.95; shadowBlur: 0.5; shadowVerticalOffset: 1 }
        }
        Text {
            id: words
            readonly property int hour: root.now.getHours()
            y: 22
            text: (hour < 5 ? "İyi geceler" : hour < 12 ? "Günaydın" : hour < 18 ? "İyi günler" : hour < 23 ? "İyi akşamlar" : "İyi geceler") + ", " + App.user
            font.family: Theme.display
            readonly property real size: Math.min(82, root.area.width / 10.5)
            font.pixelSize: size
            font.weight: Font.Bold
            font.letterSpacing: -size * 0.025
            padding: 6
            color: "white"
            textFormat: Text.PlainText
        }
        ShaderEffectSource { id: mask; sourceItem: words; hideSource: true; visible: false; textureSize: Qt.size(Math.ceil(words.width * 2), Math.ceil(words.height * 2)) }
        ShaderEffect {
            x: (parent.width - width) / 2
            y: words.y
            width: words.width
            height: words.height
            property real lens: Math.min(1, greeting.rise)
            property size extent: Qt.size(width, height)
            property point origin: Qt.point(greeting.x + x, greeting.y + y)
            property size frame: root.backdrop.frame
            property var sharp: root.backdrop.sharp
            property var soft: root.backdrop.soft
            property var mask: mask
            fragmentShader: Qt.resolvedUrl("../../kilit/yuz/clock.frag.qsb")
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowOpacity: 0.9; shadowBlur: 0.8; shadowVerticalOffset: 4 }
        }
    }

    // ---- ideas
    readonly property var allIdeas: [
        { icon: "folder_open", text: "Bu klasörü bana anlat" }, { icon: "history", text: "Son değişiklikleri özetle" },
        { icon: "bug_report", text: "Bir hata var, birlikte bulalım" }, { icon: "sports_esports", text: "Küçük bir oyun yapalım" },
        { icon: "school", text: "Bir konuyu bana öğret" }, { icon: "palette", text: "Masaüstümü güzelleştirelim" },
        { icon: "travel_explore", text: "Bir şey araştır" }, { icon: "cleaning_services", text: "İndirilenleri düzenleyelim" },
        { icon: "language", text: "Bana bir site yap" }, { icon: "edit_note", text: "Bir yazıyı düzeltelim" }]
    property int turn: 0
    onOpenChanged: if (open) turn = Math.floor(Math.random() * allIdeas.length)
    readonly property var ideas: Array.from({ length: compact ? 2 : 3 }, (_, i) => allIdeas[(turn + i * 3) % allIdeas.length])
    readonly property real ideasY: composerRect.y + composerRect.height + 16
    FontMetrics { id: ruler; font.family: Theme.ui; font.pixelSize: 13; font.weight: Font.Medium }
    readonly property var ideaWidths: ideas.map(i => Math.ceil(ruler.advanceWidth(i.text)) + 60)
    readonly property real ideasWidth: ideaWidths.reduce((a, b) => a + b + 10, -10)

    PieceGlass {
        x: Math.max(0, root.mid - root.ideasWidth / 2 - 40)
        y: root.composerRect.y - 20
        width: root.ideasWidth + 80
        height: root.composerRect.height + 110
        backdrop: root.backdrop
        frost: Look.panelFrost
        dim: Look.panelDim
        veil: 0.3
        pieces: Array.from({ length: ideaPieces.count }, (_, i) => ideaPieces.itemAt(i))
        // PieceGlass takes window coordinates; this one is only as large as its pieces.
        function rectAt(i) { const r = member(i)?.shape ?? Qt.rect(0, 0, 0, 0); return r.width ? Qt.rect(r.x - x, r.y - y, r.width, r.height) : r }
    }
    Repeater {
        id: ideaPieces
        model: root.ideas
        Piece {
            id: idea
            required property var modelData
            required property int index
            expanded: root.bloom
            sourcePoint: root.origin
            order: index
            last: 2
            corner: 21
            destination: Qt.rect(root.mid - root.ideasWidth / 2 + root.ideaWidths.slice(0, index).reduce((a, b) => a + b + 10, 0), root.ideasY, root.ideaWidths[index], 42)
            Row {
                anchors.centerIn: parent
                spacing: 8
                Icon { text: idea.modelData.icon; size: 18; anchors.verticalCenter: parent.verticalCenter }
                Label { text: idea.modelData.text; font.pixelSize: 13; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
            }
            HoverHandler { id: ideaHover; cursorShape: Qt.PointingHandCursor }
            Rectangle { anchors.fill: parent; radius: 21; color: "white"; opacity: ideaHover.hovered ? 0.12 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
            TapHandler { onTapped: root.suggested(idea.modelData.text) }
        }
    }

    // ---- widgets
    readonly property real widgetsY: ideasY + 42 + 22
    readonly property real room: area.y + area.height - widgetsY
    readonly property bool tall: room >= 176
    readonly property real gap: 14
    readonly property var kinds: !tall ? [] : area.width >= 1180 ? ["usage", "recent", "folder", "art"] : area.width >= 940 ? ["usage", "recent", "folder"] : area.width >= 640 ? ["usage", "recent"] : ["usage"]
    readonly property var widths: ({ usage: 260, recent: 400, folder: 236, art: 236 })
    readonly property real row: kinds.reduce((a, k) => a + widths[k] + gap, -gap)
    PieceGlass {
        id: glass
        anchors.fill: parent
        backdrop: root.backdrop
        frost: Look.panelFrost
        dim: Look.panelDim
        veil: Look.panelVeil
        pieces: Array.from({ length: widgets.count }, (_, i) => widgets.itemAt(i))
    }
    Repeater {
        id: widgets
        model: root.kinds
        Piece {
            id: widget
            required property string modelData
            required property int index
            expanded: root.bloom
            sourcePoint: root.origin
            order: index + 2
            last: 5
            bloom: true
            corner: 28
            destination: Qt.rect(root.mid - root.row / 2 + root.kinds.slice(0, index).reduce((a, k) => a + root.widths[k] + root.gap, 0), root.widgetsY + Math.min(40, (root.room - 176) / 3), root.widths[modelData], 176)
            Loader {
                anchors.fill: parent
                sourceComponent: ({ usage: usage, recent: recent, folder: folder, art: painting })[widget.modelData]
            }
        }
    }
    Component {
        id: usage
        Item {
            Row {
                anchors.centerIn: parent
                spacing: 18
                Gauge {
                    shown: root.bloom
                    value: App.fiveHour
                    caption: "5 saatlik"
                    hint: App.fiveHour < 0 ? "ilk mesajdan sonra" : App.fiveHourReset < Date.now() ? "sıfırlandı" : Qt.formatTime(new Date(App.fiveHourReset), "HH:mm") + " yenilenir"
                }
                Gauge {
                    shown: root.bloom
                    value: App.sevenDay
                    caption: "Haftalık"
                    hint: App.sevenDay < 0 ? "görünür" : Qt.locale("tr_TR").toString(new Date(App.sevenDayReset), "dddd") + " yenilenir"
                }
            }
        }
    }
    Component {
        id: recent
        Item {
            id: box
            property int over: -1
            Label { x: 18; y: 14; text: "Devam et"; font.pixelSize: 13; font.weight: Font.DemiBold; color: Look.dim }
            Rectangle {
                x: 8
                width: parent.width - 16
                height: 42
                radius: 14
                y: 38 + Math.max(0, box.over) * 43
                color: "#26ffffff"
                opacity: box.over >= 0 ? 1 : 0
                Behavior on y { Gel {} }
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
            Label { visible: !App.saved.length; anchors.centerIn: parent; text: "Henüz sohbet yok"; color: Look.faint }
            Repeater {
                model: App.saved.slice(0, 3)
                Item {
                    id: line
                    required property var modelData
                    required property int index
                    x: 8
                    y: 38 + index * 43
                    width: box.width - 16
                    height: 42
                    Rectangle {
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        width: 28; height: 28; radius: 9
                        color: [Look.blue, Look.purple, Look.orange][line.index]
                        Icon { anchors.centerIn: parent; text: "forum"; size: 16 }
                    }
                    Label { x: 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 140; text: line.modelData.title; font.pixelSize: 14; font.weight: Font.Medium }
                    Label { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } text: root.ago(line.modelData.time); font.pixelSize: 12; color: Look.dim }
                    HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: box.over = hovered ? line.index : box.over === line.index ? -1 : box.over }
                    TapHandler { onTapped: App.openSaved(line.modelData) }
                }
            }
        }
    }
    Component {
        id: folder
        Item {
            Image { x: 16; y: 14; width: 60; height: 60; sourceSize: Qt.size(120, 120); source: Quickshell.iconPath("folder") }
            Label { x: 20; y: 82; width: parent.width - 40; text: App.shortPath(App.folder) === "Ev" ? "Ev klasörü" : App.folder.split("/").pop(); font.pixelSize: 16; font.weight: Font.DemiBold }
            Label { x: 20; y: 104; width: parent.width - 40; text: "Claude burada çalışır"; font.pixelSize: 12; color: Look.dim }
            Pill { anchors { left: parent.left; leftMargin: 16; bottom: parent.bottom; bottomMargin: 14 } size: 30; symbol: "folder_open"; caption: "Değiştir"; onClicked: root.folderAsked() }
        }
    }
    Component {
        id: painting
        Item {
            Image {
                id: picture
                anchors.fill: parent
                anchors.margins: 6
                source: "file://" + App.paintingPath
                sourceSize.width: 480
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: cut }
            }
            Rectangle { id: cut; anchors.fill: picture; radius: 22; visible: false; layer.enabled: true }
            Rectangle {
                anchors { left: picture.left; right: picture.right; bottom: picture.bottom }
                height: 72
                radius: 22
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: "#d9000000" }
                }
            }
            Label { anchors { left: parent.left; leftMargin: 20; bottom: parent.bottom; bottomMargin: 34 } text: App.painting.name; font.pixelSize: 15; font.weight: Font.DemiBold }
            Label { anchors { left: parent.left; leftMargin: 20; bottom: parent.bottom; bottomMargin: 17 } text: App.painting.artist; font.pixelSize: 12; color: Look.dim }
            Pill { anchors { right: parent.right; rightMargin: 16; bottom: parent.bottom; bottomMargin: 17 } size: 32; symbol: "skip_next"; onClicked: App.paintingIndex = (App.paintingIndex + 1) % App.paintings.length }
        }
    }
}
