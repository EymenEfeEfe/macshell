import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import qs.common

// The window: the mouse on the left, its settings on the right, one below the other when it is narrow.
FloatingWindow {
    id: win
    title: "Fare"
    implicitWidth: 1040
    implicitHeight: 760
    minimumSize: Qt.size(460, 480)
    color: "#121214"
    onClosed: Qt.quit()
    IpcHandler {
        target: "app"
        function front(): void { win.visible = true }
    }

    Item {
        id: scene
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: sheet.open = false
        readonly property bool wide: width >= 860
        readonly property real band: Math.min(width - 48, 1160)
        readonly property bool rainbow: Durum.light === "gokkusagi"

        // Runs only while somebody can see it.
        property real hue: 0
        NumberAnimation on hue { from: 0; to: 1; duration: 7000; loops: Animation.Infinite; running: scene.rainbow && scene.Window.active }

        Flickable {
            id: flick
            anchors.fill: parent
            enabled: !sheet.open // a tap on the question would also reach what lies under it
            contentWidth: width
            contentHeight: Math.max(height, page.height + 48)
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Item {
                id: page
                x: (flick.width - width) / 2
                // The cards grow downwards: what was just clicked stays under the pointer.
                readonly property int tallest: 930
                y: scene.wide ? Math.max(24, (flick.height - tallest) / 2) : 24
                width: scene.band
                readonly property int narrowStage: 420
                height: scene.wide ? Math.max(cards.height, Math.min(flick.height - 48, tallest)) : narrowStage + 20 + cards.height

                Item {
                    id: stage
                    width: scene.wide ? page.width - cards.width - 32 : page.width
                    height: scene.wide ? page.height : page.narrowStage
                    Cizim {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -34
                        height: Math.min(500, stage.height - 140, stage.width * 1.25)
                        light: Durum.light === "kapali" ? 0 : 1
                        Behavior on light { NumberAnimation { duration: 260 } }
                        colors: scene.rainbow ? [0, 1, 2].map(i => Qt.hsva((scene.hue + i * 0.16) % 1, 1, 1, 1)) : lamp.draft
                    }
                    Column {
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                        spacing: 6
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Aerox 3 Wireless"
                            color: Theme.text
                            font { family: Theme.display; pixelSize: 24; weight: Font.DemiBold; letterSpacing: -0.3 }
                        }
                        Yazi {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: !!Durum.edition
                            text: "CS2 " + Durum.edition
                            color: Theme.dim
                        }
                        Item { width: 1; height: 2 }
                        Pil { anchors.horizontalCenter: parent.horizontalCenter }
                    }
                }

                Column {
                    id: cards
                    x: page.width - width
                    y: scene.wide ? 0 : page.narrowStage + 20
                    width: scene.wide ? Math.min(540, page.width * 0.54) : page.width
                    spacing: 12

                    DpiKarti { width: parent.width }
                    Kart {
                        width: parent.width
                        glyph: "bolt"
                        title: "Yenileme hızı"
                        side: Yazi {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: "Oyun için 1000 Hz"
                            color: Theme.dim
                            font.pixelSize: 12
                        }
                        Secici {
                            width: parent.width
                            choices: [125, 250, 500, 1000].map(v => ({ text: v + " Hz", value: v }))
                            value: Durum.rate
                            onChosen: v => Durum.setRate(v)
                        }
                    }
                    DuzKarti { width: parent.width }
                    IsikKarti { id: lamp; width: parent.width }
                    Kart {
                        id: nap
                        width: parent.width
                        glyph: "bedtime"
                        title: "Uykuya geçme"
                        property int draft: Durum.sleep
                        Connections { target: Durum; function onSleepChanged() { nap.draft = Durum.sleep } }
                        side: Yazi {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: nap.draft ? nap.draft + " dk kullanılmayınca" : "Hiç uyumasın"
                            color: Theme.dim
                            font.features: ({ "tnum": 1 })
                        }
                        Kaydirici {
                            width: parent.width
                            step: 0.05
                            value: nap.draft / 20
                            onMoved: v => nap.draft = Math.round(v * 20)
                            onCommitted: if (nap.draft !== Durum.sleep) Durum.setSleep(nap.draft)
                        }
                    }
                    Item {
                        width: parent.width
                        height: 34
                        Row {
                            id: state
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7
                            readonly property bool waits: Durum.waiting.length > 0 && Durum.link !== "hazir"
                            opacity: waits || Durum.failed || fresh.running ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 220 } }
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                size: 18
                                text: Durum.failed ? "error" : state.waits ? "schedule" : "check_circle"
                                color: Durum.failed ? Theme.danger : state.waits ? Theme.dim : "#4cd964"
                            }
                            Yazi {
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.dim
                                text: Durum.failed ? "Bu ayar yazılamadı" : state.waits ? "Fare uyanınca yazılacak" : "Fareye yazıldı"
                            }
                        }
                        Timer { id: fresh; interval: 1800 }
                        Connections { target: Durum; function onWritten() { fresh.restart() } }
                        Rectangle {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: resetLabel.implicitWidth + 28; height: 32; radius: 16
                            color: resetHover.hovered ? Theme.hover : "transparent"
                            Accessible.role: Accessible.Button
                            Accessible.name: resetLabel.text
                            Yazi { id: resetLabel; anchors.centerIn: parent; text: "Fabrika ayarlarına dön"; color: Theme.dim; font.weight: Font.Medium }
                            HoverHandler { id: resetHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: sheet.open = true }
                        }
                    }
                }
            }
        }

        // Asks before everything is set back.
        Item {
            id: sheet
            property bool open: false
            property real p: open ? 1 : 0
            Behavior on p { Gel { epsilon: 0.002 } }
            anchors.fill: parent
            visible: p > 0.01
            Rectangle { anchors.fill: parent; color: "black"; opacity: 0.55 * Math.min(1, sheet.p) }
            MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: sheet.open = false; onWheel: e => e.accepted = true }
            Rectangle {
                anchors.centerIn: parent
                width: 340; height: ask.height + 44
                radius: 24
                color: "#26262a"
                border { width: 1; color: Theme.line }
                scale: 0.92 + 0.08 * sheet.p
                opacity: Math.min(1, sheet.p)
                MouseArea { anchors.fill: parent }
                Column {
                    id: ask
                    x: 22; y: 22
                    width: parent.width - 44
                    spacing: 10
                    Yazi { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Fabrika ayarlarına dönülsün mü?"; font { pixelSize: 16; weight: Font.DemiBold } }
                    Yazi {
                        width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: Theme.dim
                        text: "Hassasiyet, hız, ışık, uyku ve daha önce yapılmış tuş atamaları sıfırlanır, açı düzeltme kapanır."
                    }
                    Item { width: 1; height: 4 }
                    Row {
                        width: parent.width
                        spacing: 10
                        Repeater {
                            model: ["Vazgeç", "Sıfırla"]
                            Rectangle {
                                id: answer
                                required property string modelData
                                required property int index
                                width: (ask.width - 10) / 2; height: 38; radius: 19
                                color: index ? Theme.danger : answerHover.hovered ? Qt.rgba(1, 1, 1, 0.2) : Theme.hover
                                opacity: index && answerHover.hovered ? 0.88 : 1
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData
                                Yazi { anchors.centerIn: parent; text: answer.modelData; color: answer.index ? "#2a0606" : Theme.text; font.weight: Font.DemiBold }
                                HoverHandler { id: answerHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: { if (answer.index) Durum.reset(); sheet.open = false } }
                            }
                        }
                    }
                }
            }
        }
    }
}
