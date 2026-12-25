import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.common

// One still frame of the screen, taken while this window shows no glass, so glass never refracts
// itself. Put one per window, behind everything, at the window's top left.
Item {
    id: root
    required property ShellScreen screen
    property bool ready: false
    readonly property alias sharp: sharpTexture
    readonly property alias soft: softTexture
    readonly property size frame: Qt.size(screen.width, screen.height)
    signal captured()

    // Hyprland closes the connection, and with it the whole shell, when a capture names an output
    // it has just removed. So nothing is captured until the monitors have held still. Glass drawn
    // meanwhile is plain dark.
    readonly property bool settled: Screens.settled
    onSettledChanged: {
        if (settled)
            return;
        ready = false;
        view.captureSource = null;
    }

    // Calls captured() once a fresh frame is available, or after 120ms without one.
    // Never call this straight from a workspace or monitor event: that news can arrive before the
    // removal of the output itself. Wait 200ms first, as the dock does.
    function capture(): void {
        ready = false;
        view.captureSource = null;
        if (settled)
            view.captureSource = screen;
        limit.restart();
    }
    function release(): void {
        limit.stop();
        ready = false;
        view.captureSource = null;
    }

    width: screen.width
    height: screen.height

    Timer {
        id: limit
        interval: 120
        onTriggered: root.captured()
    }
    Item {
        anchors.fill: parent
        visible: false
        ScreencopyView {
            id: view
            anchors.fill: parent
            paintCursor: false
            onHasContentChanged: {
                if (!hasContent)
                    return;
                const late = !limit.running;
                limit.stop();
                root.ready = true;
                if (!late)
                    root.captured();
            }
        }
        MultiEffect {
            id: blurred
            anchors.fill: parent
            source: view
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 40
        }
    }
    ShaderEffectSource {
        id: sharpTexture
        anchors.fill: parent
        sourceItem: view
        visible: false
        smooth: true
    }
    ShaderEffectSource {
        id: softTexture
        anchors.fill: parent
        sourceItem: blurred
        textureSize: Qt.size(root.width / 2, root.height / 2)
        visible: false
        smooth: true
    }
}
