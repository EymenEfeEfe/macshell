import QtQuick
import qs.common
import qs.dock
import "mission"

Item {
    id: root
    function start(win: var, reverse: bool): void {
        const bounds = Wins.frame(win)
        if (win && bounds.width > 0 && bounds.height > 0)
            shot.createObject(root, {win, reverse, bounds, address: win.address,
                                      destination: DockPlace.rectFor(win.address)})
    }
    Connections {
        target: Wins
        function onMinimizing(win) { root.start(win, false) }
        function onRestoring(win) { root.start(win, true) }
    }
    Component {
        id: shot
        Item {
            id: effect
            anchors.fill: parent
            required property var win
            required property string address
            required property bool reverse
            required property rect bounds
            required property rect destination
            Timer { id: timeout; interval: 250; running: true; onTriggered: effect.finish() }
            function finish() { if (reverse) Wins.land(win); motion.running = false; leave.start() }
            // The real window needs a moment to be back under the picture.
            Timer { id: leave; interval: effect.reverse ? 90 : 1; onTriggered: effect.destroy() }
            Picture {
                id: view
                x: effect.bounds.x
                y: effect.bounds.y
                width: effect.bounds.width
                height: effect.bounds.height
                win: effect.win
                radius: 14
                live: false
                onReadyChanged: if (ready) {
                    timeout.stop()
                    motion.start()
                }
            }
            ShaderEffect {
                id: shader
                anchors.fill: parent
                visible: view.ready
                property real progress: effect.reverse ? 1 : 0
                property var source: ShaderEffectSource { sourceItem: view; hideSource: true }
                property vector4d windowRect: Qt.vector4d(effect.bounds.x,effect.bounds.y,effect.bounds.width,effect.bounds.height)
                property vector4d targetRect: {
                    const r = effect.reverse ? effect.destination : DockPlace.rectFor(effect.address)
                    return Qt.vector4d(r.x,r.y,r.width,r.height)
                }
                mesh: GridMesh { resolution: Qt.size(1,96) }
                vertexShader: Qt.resolvedUrl("genie/genie.vert.qsb")
                fragmentShader: Qt.resolvedUrl("genie/genie.frag.qsb")
                NumberAnimation on progress {
                    id: motion
                    running: false
                    from: effect.reverse ? 1 : 0
                    to: effect.reverse ? 0 : 1
                    duration: 420
                    easing.type: Easing.InOutQuad
                    onFinished: effect.finish()
                }
            }
        }
    }
}
