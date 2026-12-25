import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.glass
import qs.views

// The one full-screen surface for all floating glass. It takes the snapshot while no glass is
// showing, then lets views open. Views that overlap in time share the same snapshot.
PanelWindow {
    id: win
    screen: Screens.real.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "kabuk-stage"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Ui.modal ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    readonly property bool anyActive: spotlight.active || dashboard.active || control.active || power.active || menus.active || mission.active || switcher.active || notices.active || toasts.active || hud.active
    readonly property string wanted: [Ui.view, Notifs.current ? "toast" : "", hud.wanted ? "hud" : ""].join("|")
    // What views are allowed to show now. Lags behind `wanted` until the snapshot is ready.
    property string view: ""
    property bool toast: false
    property bool level: false
    readonly property bool floating: view === "" || view === "dashboard"

    function apply(): void {
        view = Ui.view;
        toast = !!Notifs.current;
        level = hud.wanted;
    }
    onWantedChanged: {
        if (wanted === "||" || anyActive)
            apply();
        else
            backdrop.capture();
    }
    onAnyActiveChanged: if (!anyActive && wanted === "||") backdrop.release()
    Component.onCompleted: if (wanted !== "||") backdrop.capture()
    // The monitor went away. Do not come back with a menu open.
    onVisibleChanged: if (!visible) Ui.close()
    KeepOpen { window: win }

    mask: Region {
        item: Ui.modal ? outside : null
        // The menu bar keeps the pointer while a menu is open, so sliding along it switches menus.
        Region { width: Ui.view === "menu" ? win.width : 0; height: Theme.barHeight; intersection: Intersection.Subtract }
        Region { item: Ui.modal ? null : toasts.hitItem }
        Region { item: Ui.modal ? null : dashboard.hitItem }
    }
    Backdrop {
        id: backdrop
        screen: win.screen
        onCaptured: win.apply()
    }
    MouseArea {
        id: outside
        anchors.fill: parent
        enabled: Ui.modal
        acceptedButtons: Qt.AllButtons
        onPressed: Ui.close()
    }
    Spotlight {
        id: spotlight
        anchors.fill: parent
        backdrop: backdrop
        mode: win.view === "clipboard" ? "clipboard" : "launcher"
        open: win.view === "launcher" || win.view === "clipboard"
        onDone: Ui.close()
    }
    Dashboard {
        id: dashboard
        anchors.fill: parent
        backdrop: backdrop
        open: win.view === "dashboard"
        onDone: if (Ui.view === "dashboard") Ui.close()
    }
    ControlCenter {
        id: control
        anchors.fill: parent
        backdrop: backdrop
        open: win.view === "control"
        onDone: Ui.close()
    }
    PowerMenu {
        id: power
        anchors.fill: parent
        backdrop: backdrop
        open: win.view === "power"
        onDone: Ui.close()
    }
    Menus {
        id: menus
        anchors.fill: parent
        backdrop: backdrop
        open: win.view === "menu"
        onDone: if (Ui.view === "menu") Ui.close()
    }
    NoticeCenter {
        id: notices
        anchors.fill: parent
        backdrop: backdrop
        open: win.view === "notices"
        onDone: Ui.close()
    }
    MissionControl {
        id: mission
        anchors.fill: parent
        backdrop: backdrop
        open: win.view === "mission"
        onDone: if (Ui.view === "mission") Ui.close()
    }
    Switcher {
        id: switcher
        anchors.fill: parent
        backdrop: backdrop
        open: win.view === "switcher"
        onDone: if (Ui.view === "switcher") Ui.close()
    }
    Genie {
        anchors.fill: parent
    }
    Toasts {
        id: toasts
        anchors.fill: parent
        backdrop: backdrop
        open: win.toast && win.floating
    }
    Hud {
        id: hud
        anchors.fill: parent
        backdrop: backdrop
        open: win.level && win.floating
    }
}
