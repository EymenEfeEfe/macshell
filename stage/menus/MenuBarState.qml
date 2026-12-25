pragma Singleton
import QtQuick
import qs.common
QtObject {
    readonly property var ids: ["apple","app","file","edit","view","window","help"]
    property var positions: ({})
    property var target
    function show(id, x, data) {
        if (Ui.view !== "menu") target = Wins.active
        Ui.openMenu(id, x, data)
    }
    function step(delta) {
        const id = ids[(ids.indexOf(Ui.menu) + ids.length + delta) % ids.length]
        show(id, positions[id] ?? 8, null)
    }
}
