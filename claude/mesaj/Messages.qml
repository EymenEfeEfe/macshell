import QtQuick
import QtQuick.Effects
import "../../common"

Item {
    id: root
    required property var chat
    property real topInset
    property real bottomInset
    readonly property bool atTop: list.atYBeginning
    property bool follow: true
    onChatChanged: { follow = true; settle.restart() }
    Timer { id: settle; interval: 0; onTriggered: if (root.follow) list.positionViewAtEnd() }
    Rectangle {
        id: edgeMask
        anchors.fill: parent
        layer.enabled: true
        visible: false
        gradient: Gradient {
            // Gone before it reaches the title above and the composer below.
            GradientStop { position: 0; color: root.topInset ? "transparent" : "white" }
            GradientStop { position: Math.min(.4, root.topInset * 0.86 / Math.max(1, root.height)); color: root.topInset ? "transparent" : "white" }
            GradientStop { position: Math.min(.45, root.topInset * 1.3 / Math.max(1, root.height)); color: "white" }
            GradientStop { position: Math.max(.5, 1 - (root.bottomInset + 6) / Math.max(1, root.height)); color: "white" }
            GradientStop { position: Math.max(.55, 1 - (root.bottomInset - 12) / Math.max(1, root.height)); color: root.bottomInset ? "transparent" : "white" }
        }
    }
    ListView {
        id: list
        anchors.fill: parent
        clip: true
        layer.enabled: root.topInset > 0 || root.bottomInset > 0
        layer.effect: MultiEffect { maskEnabled: true; maskSource: edgeMask; maskThresholdMin: 0.5; maskSpreadAtMin: 0.5 }
        model: root.chat?.items ?? null
        header: Item { height: root.topInset + 12 }
        footer: Item { height: root.bottomInset + 4 }
        visible: !root.chat?.loading
        onContentHeightChanged: if (root.follow) settle.restart()
        onMovementStarted: root.follow = false
        onMovementEnded: root.follow = atYEnd
        delegate: Item {
            id: row
            ListView.onAdd: if (root.chat && !root.chat.loading && !settle.running) arrival.start()
            ParallelAnimation { id: arrival; NumberAnimation { target: row; property: "opacity"; from: 0; to: 1; duration: 160 } NumberAnimation { target: lift; property: "y"; from: 5; to: 0; duration: 160 } }
            transform: Translate { id: lift }
            required property var model
            property bool expanded: false
            width: list.width
            height: stack.height + (model.kind === "tool" ? 4 : 18)
            Column {
                id: stack
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(860, parent.width-48)
                Loader {
                    width: parent.width
                    sourceComponent: ({user:userBlock,text:answer,tool:toolBlock})[row.model.kind] || notice
                }
            }
            Component {
                id: answer
                Column {
                    Markdown { width: parent.width; source: row.model.text }
                    EditText { visible: row.model.live; text: "●"; SequentialAnimation on opacity { running: row.model.live; loops: Animation.Infinite; NumberAnimation { to: .35; duration: 540 } NumberAnimation { to: .85; duration: 540 } } }
                    Action { opacity: hover.hovered && !row.model.live ? 1 : 0; enabled: opacity > 0; size: 26; symbol: copied.running ? "check" : "content_copy"; onClicked: { clipboard.selectAll(); clipboard.copy(); copied.restart() } }
                    Timer { id: copied; interval: 1500 }
                    EditText { id: clipboard; visible: false; text: row.model.text }
                    HoverHandler { id: hover }
                }
            }
            Component {
                id: userBlock
                Column {
                    Repeater {
                        model: JSON.parse(row.model.files || "[]")
                        delegate: Column {
                            id: attachment
                            required property string modelData
                            anchors.right: parent.right
                            readonly property bool picture: /\.(png|jpe?g|webp|gif|bmp)$/i.test(modelData) && modelData.startsWith("/")
                            Image {
                                visible: attachment.picture && status === Image.Ready
                                width: 220; height: Math.min(220,implicitHeight*220/Math.max(1,implicitWidth))
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                sourceSize.width: 440
                                source: attachment.picture ? "file://" + attachment.modelData.split("/").map(encodeURIComponent).join("/") : ""
                                layer.enabled: visible
                                layer.effect: MultiEffect { maskEnabled: true; maskSource: thumbMask }
                                Rectangle { id: thumbMask; anchors.fill: parent; radius: 14; layer.enabled: true; visible: false }
                            }
                            Rectangle {
                                anchors.right: parent.right; width: chip.implicitWidth+18; height: 25; radius: 12; color: "#19ffffff"
                                Text { id: chip; anchors.centerIn: parent; text: attachment.modelData.split("/").pop(); textFormat: Text.PlainText; font.family: Theme.ui; font.pixelSize: 12; color: "white" }
                            }
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right
                        width: Math.min(parent.width*.78, message.implicitWidth+30)
                        height: message.height+20
                        radius: 20
                        color: "#29ffffff"
                        EditText { id: message; x: 15; y: 10; width: parent.width-30; text: row.model.text }
                    }
                }
            }
            Component {
                id: toolBlock
                Column {
                    spacing: 4
                    Item {
                        width: parent.width; height: 28
                        Icon { text: row.model.icon; size: 17 }
                        Text { x: 26; width: parent.width-60; text: row.model.title; textFormat: Text.PlainText; color: "#bbffffff"; font.family: Theme.ui; font.pixelSize: 13; elide: Text.ElideRight }
                        Icon { id: mark; anchors.right: parent.right; text: row.model.state === "failed" ? "error" : row.model.state === "done" ? "check" : "progress_activity"; size: 16; color: row.model.state === "failed" ? "#ff665e" : "white"; RotationAnimation on rotation { running: row.model.state === "running"; onRunningChanged: if (!running) mark.rotation = 0; loops: Animation.Infinite; from: 0; to: 360; duration: 900 } }
                        MouseArea { anchors.fill: parent; onClicked: row.expanded = !row.expanded }
                    }
                    EditText { width: parent.width; visible: !!text; text: row.model.note; font.pixelSize: 12; opacity: .65 }
                    Flickable {
                        width: parent.width; height: row.expanded ? Math.min(260,details.height) : 0
                        Behavior on height { NumberAnimation { duration: 170 } }
                        contentHeight: details.height; clip: true
                        Column {
                            id: details
                            width: parent.width
                            Repeater {
                                model: row.expanded ? [row.model.detail,row.model.output].filter(Boolean).join("\n").split(row.model.name === "Edit" ? "\n" : undefined) : []
                                delegate: EditText {
                                    required property string modelData
                                    width: details.width; text: modelData; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12
                                    color: row.model.name === "Edit" && text.startsWith("+ ") ? "#9fd9ad" : row.model.name === "Edit" && text.startsWith("- ") ? "#ff9993" : "white"
                                }
                            }
                        }
                    }
                }
            }
            Component {
                id: notice
                Rectangle {
                    color: row.model.kind === "error" ? "#33ff453a" : "transparent"; radius: 16; height: note.height+16
                    EditText { id: note; x: 10; y: 8; width: parent.width-20; text: row.model.text; horizontalAlignment: TextEdit.AlignHCenter; font.pixelSize: 13 }
                }
            }
        }
        Rectangle { anchors.right: parent.right; width: 3; radius: 2; y: list.visibleArea.yPosition*list.height; height: list.visibleArea.heightRatio*list.height; visible: list.moving; color: "#66ffffff" }
    }
    Rectangle {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: root.bottomInset + 6 }
        visible: !root.follow && !list.atYEnd
        width: 36; height: 36; radius: 18; color: "#e63a3a3c"; border.color: "#24ffffff"
        Icon { anchors.centerIn: parent; text: "arrow_downward"; size: 20 }
        MouseArea { anchors.fill: parent; onClicked: { root.follow = true; list.positionViewAtEnd() } }
    }
    Icon { anchors.centerIn: parent; visible: !!root.chat?.loading; text: "progress_activity"; RotationAnimation on rotation { running: !!root.chat?.loading; loops: Animation.Infinite; from: 0; to: 360; duration: 900 } }
}
