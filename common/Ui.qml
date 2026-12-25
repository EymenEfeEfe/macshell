pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root
    // "" | "launcher" | "clipboard" | "control" | "power" | "dashboard" | "menu" | "mission" | "switcher" | "notices" | "about"
    property string view: ""
    // The dashboard floats without taking the keyboard or the rest of the screen.
    readonly property bool modal: view !== "" && view !== "dashboard"
    // True when the pointer at the top edge opened it, so it closes if the pointer never arrives.
    property bool byHover: false
    // The pointer rests on the top edge. The bar owns that strip until the dashboard is up.
    property bool atEdge: false
    function peek(): void { if (view === "") { byHover = true; view = "dashboard" } }
    onViewChanged: if (view !== "dashboard") byHover = false
    // Menu bar menus. `menu` names the open one, `menuX` is the screen x of its title's left edge,
    // `menuData` carries the tray item of a tray menu.
    property string menu: ""
    property real menuX: 0
    property var menuData: null
    function openMenu(id: string, x: real, data: var): void { menu = id; menuX = x; menuData = data ?? null; view = "menu" }
    // Super+Tab. The switcher keeps the selection, also before its glass is up.
    signal switchStep(int delta)
    signal switchCommit()
    function open(name: string): void { view = name }
    function toggle(name: string): void { view = view === name ? "" : name }
    function close(): void { view = "" }
}
