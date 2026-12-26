import QtQuick
import Quickshell
import Quickshell.Io

// Keeps one Codex card up to date while its command runs.
Scope {
    id: watch
    property var chat
    property string toolId: ""
    property real since: Date.now()
    property Timer tick: Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            // Gives up when nothing was recorded, or after three hours.
            const age = Date.now() - watch.since;
            if (++watch.tries > 3 && !watch.seen && age > 150000)
                watch.drop();
            else if (watch.tries > 3 && age > 10800000)
                watch.end();
            else
                watch.read.running = true;
        }
    }
    property bool seen: false
    property int tries: 0
    function drop(): void {
        const i = chat.toolRow(toolId);
        if (i >= 0)
            chat.items.remove(i);
        watch.destroy();
    }
    function end(): void {
        const i = chat.toolRow(toolId);
        if (i >= 0)
            chat.items.setProperty(i, "state", "done");
        watch.destroy();
    }
    property Process read: Process {
        command: ["python3", "-I", App.here + "/codex.py", String(watch.since)]
        stdout: StdioCollector {
            onStreamFinished: {
                let r = {};
                try { r = JSON.parse(text) } catch (e) {}
                if (!r.id)
                    return;
                watch.seen = true;
                const i = watch.chat.toolRow(watch.toolId);
                if (i >= 0)
                    watch.chat.items.setProperty(i, "output", text);
                if (r.done)
                    watch.end();
            }
        }
    }
}
