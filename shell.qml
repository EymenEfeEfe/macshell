//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.common
import qs.bar
import qs.stage
import qs.dock
import qs.about
import qs.wall

ShellRoot {
    Variants {
        model: Screens.real
        Wall {}
    }
    Variants {
        model: Screens.real
        Bar {}
    }
    Stage {}
    About {}
    LazyLoader {
        active: Theme.dock
        Dock {}
    }

    // Bound in hyprland.lua as hl.dsp.global("kabuk:NAME"): no process start, so no delay.
    component Key: GlobalShortcut { appid: "kabuk" }
    Key { name: "launcher"; onPressed: Ui.toggle("launcher") }
    Key { name: "clipboard"; onPressed: Ui.toggle("clipboard") }
    Key { name: "mission"; onPressed: Ui.toggle("mission") }
    Key { name: "notices"; onPressed: Ui.toggle("notices") }
    Key { name: "switch-next"; onPressed: Ui.switchStep(1) }
    Key { name: "switch-previous"; onPressed: Ui.switchStep(-1) }
    Key { name: "switch-commit"; onReleased: Ui.switchCommit() } // bound to letting go of Super: only the release arrives
    Key { name: "minimize"; onPressed: Wins.minimize(Wins.active) }

    // The yellow button of the title bars.
    IpcHandler {
        target: "window"
        function minimize(): void { Wins.minimize(Wins.active) }
    }

    // qs -p ~/src/kabuk ipc call ui toggle launcher
    IpcHandler {
        target: "ui"
        function toggle(name: string): void { Ui.toggle(name) }
        function close(): void { Ui.close() }
    }
}
