import QtQuick
import QtQuick.Effects
import Quickshell
import qs.common
import qs.glass

Item {
    id: face
    required property var auth
    required property string wallpaper
    property bool leaving
    signal gone()
    property bool finished: false
    readonly property real unit: height / 1080
    property real reveal: 0
    property real identity: 0
    property real departure: 0
    property bool caps: false
    readonly property string userName: Quickshell.env("USER") || "Eymen"

    function begin(): void {
        if (!leaving && !arrival.running && reveal === 0) {
            deadline.stop()
            arrival.start()
        }
    }
    function leave(): void {
        if (leaving && !finished && !exitMotion.running) {
            arrival.stop()
            field.clear()
            exitMotion.start()
        }
    }
    function submit(): void {
        if (!field.length || auth.busy || leaving) return
        try { auth.submit(field.text) } finally { field.clear() }
    }
    Component.onCompleted: {
        field.forceActiveFocus()
        if (leaving) leave()
        else if (scene.ready) begin()
        else deadline.start()
    }
    onLeavingChanged: if (leaving) leave()
    Timer { id: deadline; interval: 400; onTriggered: face.begin() }
    ParallelAnimation {
        id: arrival
        Gel { target: face; property: "reveal"; to: 1; epsilon: 0.002 }
        SequentialAnimation {
            PauseAnimation { duration: 65 }
            Gel { target: face; property: "identity"; to: 1; epsilon: 0.002 }
        }
    }
    NumberAnimation {
        id: exitMotion
        target: face; property: "departure"; to: 1; duration: 390
        easing.type: Easing.InOutCubic
        onFinished: { face.finished = true; face.gone() }
    }
    StillBackdrop {
        id: scene
        anchors.fill: parent
        path: face.wallpaper
        onReadyChanged: if (ready) face.begin()
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#30000000" }
            GradientStop { position: 0.36; color: "transparent" }
            GradientStop { position: 0.65; color: "transparent" }
            GradientStop { position: 1; color: "#38000000" }
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    component Label: Text {
        color: Theme.text
        font.family: Theme.ui
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
    }
    Label {
        id: dateLabel
        y: face.height*.096 - (1-face.reveal+face.departure)*24*face.unit
        opacity: face.reveal*(1-face.departure)
        font.family: Theme.display
        font.weight: Font.DemiBold
        font.pixelSize: 26*face.unit
        text: Qt.locale("tr_TR").toString(clock.date, "d MMMM dddd")
    }
    Text {
        id: digits
        text: Qt.formatTime(clock.date,"HH:mm")
        font.family: Theme.display
        font.weight: Font.Bold
        font.pixelSize: 190*face.unit
        font.letterSpacing: -9*face.unit
        font.features: ({ "tnum": 1 })
        color: "white"
        padding: 5*face.unit
    }
    ShaderEffectSource {
        id: silhouette
        sourceItem: digits
        hideSource: true
        visible: false
        textureSize: Qt.size(Math.ceil(digits.width*2), Math.ceil(digits.height*2))
    }
    ShaderEffect {
        anchors.horizontalCenter: parent.horizontalCenter
        y: dateLabel.y + dateLabel.height - 15*face.unit
        width: digits.width; height: digits.height
        opacity: 1-face.departure
        property real lens: face.reveal
        property size extent: Qt.size(width,height)
        property point origin: Qt.point(x,y)
        property size frame: scene.frame
        property var mask: silhouette
        property var sharp: scene.sharp
        property var soft: scene.soft
        fragmentShader: Qt.resolvedUrl("yuz/clock.frag.qsb")
    }
    Item {
        id: group
        width: 230*face.unit
        anchors.horizontalCenter: parent.horizontalCenter
        y: face.height*.74 + (1-face.identity+face.departure)*24*face.unit
        opacity: face.identity*(1-face.departure)
        Rectangle {
            id: avatar
            anchors.horizontalCenter: parent.horizontalCenter
            width: 72*face.unit; height: width; radius: width/2
            color: "#48494b"
            Icon { anchors.centerIn: parent; size: avatar.width*.63; text: "person"; visible: photo.status !== Image.Ready }
            Image {
                id: photo
                anchors.fill: parent
                source: "file://" + Quickshell.env("HOME") + "/.face"
                fillMode: Image.PreserveAspectCrop
                layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: circle }
            }
            Rectangle { id: circle; anchors.fill: parent; radius: width/2; layer.enabled: true; visible: false }
            Rectangle { anchors.fill: parent; radius: width/2; color: "transparent"; border.color: "#55ffffff" }
        }
        Label {
            id: name
            y: avatar.height+8*face.unit
            text: face.userName.charAt(0).toUpperCase()+face.userName.slice(1)
            font.pixelSize: 20*face.unit; font.family: Theme.display; font.weight: Font.DemiBold
        }
        Item {
            id: capsule
            property real phase: 0
            x: 11*face.unit*Math.sin(phase*12*Math.PI)*(1-phase)
            y: name.y+name.height+12*face.unit
            width: group.width; height: 38*face.unit
            NumberAnimation { id: shake; target: capsule; property: "phase"; from: 0; to: 1; duration: 380 }
            LiquidGlass {
                anchors.fill: parent; anchors.margins: -30
                backdrop: scene
                origin: Qt.point(group.x+capsule.x+x,group.y+capsule.y+y)
                shape0: Qt.rect(30,30,capsule.width,capsule.height)
                radA: Qt.vector4d(capsule.height/2,0,0,0)
                lens: Math.min(1,face.identity)
            }
            TextInput {
                id: field
                anchors.fill: parent; anchors.leftMargin: capsule.height; anchors.rightMargin: capsule.height
                focus: true; readOnly: face.auth.busy || face.leaving
                echoMode: TextInput.Password; passwordCharacter: "•"; passwordMaskDelay: 0
                maximumLength: 256; selectByMouse: false; clip: true
                horizontalAlignment: TextInput.AlignHCenter; verticalAlignment: TextInput.AlignVCenter
                color: "white"; font.family: Theme.ui; font.pixelSize: 15*face.unit
                // Without text the bar would stand in the middle of the placeholder.
                cursorDelegate: Rectangle {
                    id: bar
                    width: Math.max(1, 1.5*face.unit); color: "white"
                    visible: field.length > 0 && !field.readOnly
                    SequentialAnimation on opacity {
                        running: bar.visible; loops: Animation.Infinite
                        PropertyAction { value: 1 } PauseAnimation { duration: 530 }
                        PropertyAction { value: 0 } PauseAnimation { duration: 530 }
                    }
                }
                onActiveFocusChanged: if (!activeFocus && !face.leaving) Qt.callLater(function() { if (!face.leaving) field.forceActiveFocus() })
                onAccepted: face.submit()
                Keys.onPressed: event => {
                    if (readOnly || event.matches(StandardKey.Copy) || event.matches(StandardKey.Cut)) event.accepted = true
                    else if (event.key === Qt.Key_Escape || (event.key === Qt.Key_U && event.modifiers & Qt.ControlModifier)) {
                        clear()
                        event.accepted = true
                    } else if (event.text.length === 1 && event.text.toUpperCase() !== event.text.toLowerCase()) {
                        face.caps = (event.text === event.text.toUpperCase()) !== Boolean(event.modifiers & Qt.ShiftModifier)
                    }
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: !field.length && !field.inputMethodComposing
                color: Theme.dim; text: "Parolayı Gir"; font.pixelSize: 14*face.unit
            }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 5*face.unit
                anchors.verticalCenter: parent.verticalCenter
                height: 28*face.unit; width: height; radius: height/2
                color: Theme.hover
                visible: field.length > 0 || face.auth.busy
                Icon {
                    anchors.centerIn: parent
                    size: 20*face.unit
                    text: face.auth.busy ? "progress_activity" : "arrow_forward"
                    RotationAnimator on rotation { running: face.auth.busy; from: 0; to: 360; duration: 850; loops: Animation.Infinite }
                }
                TapHandler { onTapped: face.submit() }
            }
        }
        Label {
            id: message
            y: capsule.y+capsule.height+8*face.unit
            text: face.auth.message; font.pixelSize: 13*face.unit; color: Theme.dim
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: message.y+(message.text ? message.height+4*face.unit : 0)
            visible: face.caps; spacing: 4*face.unit
            Icon { text: "keyboard_capslock"; size: 16*face.unit }
            Text { text: "Caps Lock açık"; color: Theme.dim; font.family: Theme.ui; font.pixelSize: 13*face.unit }
        }
    }
    Connections {
        target: face.auth
        function onFailed() { field.clear(); field.forceActiveFocus(); shake.restart() }
    }
}
