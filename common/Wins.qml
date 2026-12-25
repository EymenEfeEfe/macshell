pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Everything that acts on windows. `win` is always a HyprlandToplevel.
Singleton {
    id: root
    readonly property string shelf: "special:minimized"
    // Hyprland only reports focus changes, so right after startup ask the windows themselves.
    readonly property var active: Hyprland.activeToplevel ?? all.find(w => w.wayland?.activated) ?? null
    readonly property var all: Hyprland.toplevels.values
    readonly property var minimized: all.filter(w => w.workspace?.name === shelf)
    readonly property var open: all.filter(w => w.workspace && !w.workspace.name.startsWith("special"))

    // Addresses, last used first. Hyprland's own focus order is only refreshed now and then.
    property var recent: []
    onActiveChanged: if (active) recent = [active.address, ...recent.filter(a => a !== active.address)].slice(0, 60)
    function byUse(list: var): var {
        const rank = w => { const i = recent.indexOf(w.address); return i < 0 ? 100 + (w.lastIpcObject?.focusHistoryID ?? 99) : i };
        return list.filter(Boolean).sort((a, b) => rank(a) - rank(b));
    }

    function depth(win: var): int { const i = recent.indexOf(win?.address); return i < 0 ? 100 : i }

    // Emitted before the window leaves or comes back, so an animation can start from its picture.
    signal minimizing(var win)
    signal restoring(var win)

    function appId(win: var): string { return win?.wayland?.appId || win?.lastIpcObject?.class || "" }
    function entry(win: var): var { const id = appId(win); return id ? DesktopEntries.heuristicLookup(id) : null }
    readonly property var macNames: ({ "org.kde.dolphin": "Finder", "kitty": "Terminal", "org.quickshell": "Finder", "kabuk-claude": "Claude" })
    function appName(win: var): string { return macNames[appId(win)] || entry(win)?.name || appId(win) || win?.title || "" }
    // Icon name to show instead of an app's own, in the Dock, Cmd+Tab and Mission Control.
    readonly property var macIcons: ({ "firefox": "safari" })
    function icon(win: var): string { const name = entry(win)?.icon || appId(win); return Quickshell.iconPath(macIcons[name] || name, "application-x-executable") }
    // On screen, in monitor coordinates. Call Hyprland.refreshToplevels() first when it may be stale.
    function geometry(win: var): rect {
        const o = win?.lastIpcObject;
        return o?.at ? Qt.rect(o.at[0], o.at[1], o.size[0], o.size[1]) : Qt.rect(0, 0, 0, 0);
    }
    // The same with the title bar Hyprland draws above it (hypr/mac.lua).
    readonly property int barHeight: 28
    function hasBar(win: var): bool { return !/^(firefox|org\.gnome\..*|hyprland-run|kabuk-claude)$/.test(appId(win)) && !(win?.lastIpcObject?.fullscreen > 1) }
    function frame(win: var): rect {
        const g = geometry(win), b = hasBar(win) && g.height > 0 ? barHeight : 0;
        return Qt.rect(g.x, g.y - b, g.width, g.height + b);
    }
    function target(win: var): string { return '"address:0x' + win.address + '"' }

    function focus(win: var): void {
        if (!win) return;
        if (win.workspace?.name === shelf) { restore(win); return }
        Hyprland.dispatch("hl.dsp.focus({ window = " + target(win) + " })");
        Hyprland.dispatch('hl.dsp.window.alter_zorder({ mode = "top", window = ' + target(win) + " })");
    }
    // For a panel that is closing: when it lets go of the keyboard Hyprland gives the focus back
    // to the window that had it before, so ask after that.
    property var next: null
    function focusNext(win: var): void { next = win; nextTimer.restart() }
    Timer { id: nextTimer; interval: 60; onTriggered: { const w = root.next; root.next = null; if (w && root.all.includes(w)) root.focus(w) } }
    function close(win: var): void { if (win) Hyprland.dispatch("hl.dsp.window.close({ window = " + target(win) + " })") }
    function moveTo(win: var, workspace: string): void {
        if (win) Hyprland.dispatch("hl.dsp.window.move({ workspace = " + JSON.stringify(workspace) + ", follow = false, window = " + target(win) + " })");
    }
    function goTo(id: int): void { Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })") }
    function minimize(win: var): void {
        if (!win || win.workspace?.name === shelf) return;
        minimizing(win);
        moveTo(win, shelf);
    }
    function restore(win: var): void {
        if (!win) return;
        if (landing.includes(win)) return;
        landing = [...landing, win];
        landTimer.restart();
        restoring(win);
    }
    // The animation calls this when its picture has arrived; the timer does if nothing animated.
    property var landing: []
    function land(win: var): void {
        if (!landing.includes(win)) return;
        landing = landing.filter(w => w !== win);
        if (!win) return;
        moveTo(win, String(Hyprland.focusedWorkspace?.id ?? 1));
        Hyprland.dispatch("hl.dsp.focus({ window = " + target(win) + " })");
    }
    Timer { id: landTimer; interval: 900; onTriggered: root.landing.slice().forEach(w => root.land(w)) }
    function fullscreen(win: var): void { if (win) { focus(win); Hyprland.dispatch('hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })') } }
    function zoom(win: var): void { if (win) { focus(win); Hyprland.dispatch('hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })') } }
    function center(win: var): void { if (win) { focus(win); Hyprland.dispatch("hl.dsp.window.center()") } }
    function sameApp(win: var): var { const id = appId(win); return open.filter(w => appId(w) === id) }
    function quit(win: var): void { const id = appId(win); all.filter(w => appId(w) === id).forEach(close) }
    function hide(win: var): void { sameApp(win).forEach(minimize) }
    function hideOthers(win: var): void { const id = appId(win), ws = win?.workspace?.id; open.filter(w => appId(w) !== id && w.workspace?.id === ws).forEach(minimize) }
    // mods "CTRL SHIFT", key "C": goes to the window as if typed.
    function type(win: var, mods: string, key: string): void {
        if (win) Hyprland.dispatch("hl.dsp.send_shortcut({ mods = " + JSON.stringify(mods) + ", key = " + JSON.stringify(key) + ", window = " + target(win) + " })");
    }
}
