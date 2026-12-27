# kabuk: a macOS Tahoe style "Liquid Glass" desktop shell (Quickshell QML, Hyprland 0.57)

Quality bar: it must feel like Apple shipped it. UI text is Turkish. Dark, monochrome, white content on glass.
Machine: desktop, one 1920x1080 180Hz monitor, NVIDIA, NO battery, NO backlight. Arch, quickshell-git, Qt 6.12.

## What Liquid Glass is (from Apple's WWDC25 sessions)
- Lensing, not blur: glass bends what is behind it, mostly at the edges.
- It does not fade in. It MATERIALIZES: animate `lens` 0..1 together with shape size. Content fades in slightly later.
- Gel motion: shapes stretch, overshoot once, settle. Menus pop out of the control that opened them.
- Pressing lights the glass from within at the pointer (`pointer`, `glow`) and scales it a little (about 0.96).
- Neighbouring pieces fuse like liquid when close (`fuse`), and split apart as they separate.
- NEVER glass on glass. On top of glass use white fills at 8-20% opacity, text and icons.
- Concentric corners: inner radius = outer radius - padding. Small controls are capsules or circles.
- Tint only primary/active state. Active toggles: solid white circle with a dark icon.

## Fixed files (do not edit)
`shell.qml`, `common/*`, `glass/*`, `stage/Stage.qml`, this file. READ glass/LiquidGlass.qml, glass/Backdrop.qml,
stage/Stage.qml, common/Gel.qml and common/Theme.qml before writing anything.
- `LiquidGlass`: one item draws up to 6 rounded shapes. Shape rects are in the item's own coordinates. Simplest use:
  a LiquidGlass with `anchors.fill: parent` in the full-screen view, shapes in screen coordinates, content as siblings above it.
  Animate shapes through plain real properties with `Behavior on x { Gel {} }` and build the rects from them.
  Keep the item no larger than its shapes need plus 60px when it is drawn for long periods (toasts, HUD, dock); set
  `origin` to its position on screen.
- Defaults suit panels with text. For small or text-free glass use `frost: Theme.clearFrost; dim: Theme.clearDim`.
- `Gel {}` is the spring for pixel values; use `Gel { epsilon: 0.002 }` for 0..1 values.

## View contract (everything in stage/ except Stage.qml)
An Item filling the screen with `required property Backdrop backdrop`, `property bool open` (set by Stage only when the
snapshot is ready), `property bool active` (true while anything is still visible, including the exit animation; must
become false afterwards), `signal done()`. When opened it takes keyboard focus itself; Esc emits done().
While closed it renders nothing, takes no input and runs no timers or processes.
Clicks on empty areas must fall through to Stage (it closes the view); clicks on glass must not.
- `Spotlight.qml` also has `property string mode` ("launcher" | "clipboard").
- `Toasts.qml` also has `readonly property Item hitItem` (item covering the visible toast, or null).
- `Hud.qml` also has `readonly property bool wanted` (true about 1.5s after a volume/mute change, never at startup).
- `Dashboard.qml` is the exception on focus: it never takes keyboard focus and has `readonly property Item hitItem`
  (item covering all its glass, or null when closed). See stage/dash/.

- `common/Wins.qml` (fixed) is the only place that acts on windows: focus, close, minimize, restore, fullscreen, zoom, quit,
  hide, moveTo, type (send a key combination), appName, icon, geometry. Read it first. Minimized windows live on the
  hidden workspace `special:minimized`; `Wins.minimized` lists them.
- `common/Ui.qml` (fixed) holds which view is open. Windows float freely and overlap, like on macOS.
- `ScreencopyView { captureSource: win.wayland; live: false }` (Quickshell.Wayland) shows a picture of a window, also of one
  on another workspace. `win.wayland` can be null for a moment. Capture only while the view is open.

- The lock screen is a separate program: `kilit.qml`, `kilit/`, kept alive by `bin/kilit-nobet`. Everything locks through
  `bin/kilitle`. Only `PamResult.Success` in kilit/Auth.qml may unlock. No screen capture, no network, no logging of input there.
  Never test it with the real password file: a few wrong tries block the account. Use a copy with its own kilit/pam/parola.
- `wall/Wall.qml` draws the wallpaper; `bin/duvar RESIM` changes it.

- `claude.qml` and `claude/`: the Claude Code app, its own program (window class kabuk-claude). `claude/Chat.qml` runs
  `claude -p` in stream-json mode; `claude/App.qml` holds the state; `claude/cerceve/` is the window, `claude/mesaj/` the
  conversation. Nothing may be allowed without a click in claude/mesaj/Cards.qml. IPC functions must not be called `show`:
  `qs ipc call X show` only lists them.

- `fare.qml` and `fare/`: settings for the SteelSeries mouse, its own program (window class kabuk-fare). `fare/kopru.py` talks to
  the mouse through rivalcfg. The mouse cannot be asked for its settings: test only with `KABUK_FARE_SAHTE=1`, never by writing to
  the real one. New components must be listed in `fare/qmldir`.
  Angle snapping is not in the mouse: `fare/duz/duz.c` grabs it and passes it on through a virtual one (user service
  kabuk-fare-duz, `bin/fare-duz`; read permission once through `sudo bin/fare-izin`). Test it with `fare/duz/dene.c` and
  `fare/duz/dene_aygit.py PROGRAM`, which make up a mouse that the desktop ignores.

## Rules
- Layout: menu bar height is Theme.barHeight (40) at the top. The top centre stays empty; hovering
  the top edge there opens our own stage/Dashboard.qml.
- Hyprland uses its Lua config: `Hyprland.dispatch("hl.dsp.focus({ workspace = 2 })")`. Old syntax fails.
- Commands as argument arrays, never app or user text inside a shell string. Notification, window and media text:
  `textFormat: Text.PlainText`.
- No QtQuick.Controls. Icons: `Icon { text: "search" }` (Material Symbols Rounded). Fonts: Theme.ui (Inter) for UI text,
  Theme.display (Inter Display) at 20px and above, tabular figures via `font.features: ({ "tnum": 1 })` for changing numbers.
- Event driven, nothing animates while idle.
- Monitors vanish (cable, sleep). A window that is not made by `Variants` over `Screens.real` needs
  `KeepOpen { window: win }`, or it never comes back. Never call `backdrop.capture()` straight from a workspace or
  monitor event: capturing an output Hyprland just removed kills the whole shell. Wait 200ms first, as dock/Dock.qml does.
- API reference: .ref/*.qmltypes. Never read or write any path outside this folder. Do not launch qs, use sudo, install packages, or
  touch files outside this folder. Finish when /usr/lib/qt6/bin/qmllint shows no syntax errors.
