import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The wallpaper. The file path.txt names the picture; bin/duvar writes it.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "kabuk-wall"
    mask: Region {}
    color: "black"

    property Image shown: a
    function show(path: string): void {
        const url = path ? "file://" + path : "";
        const next = shown === a ? b : a;
        if (!url || shown.source.toString() === encodeURI(url))
            return;
        next.source = "";
        next.source = url;
    }
    component Picture: Image {
        id: picture
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: win.width * (win.screen?.devicePixelRatio ?? 1)
        asynchronous: true
        z: win.shown === picture ? 1 : 0
        opacity: 0
        onStatusChanged: {
            if (status !== Image.Ready)
                return;
            opacity = 0;
            win.shown = picture;
            fade.restart();
        }
        NumberAnimation on opacity {
            id: fade
            running: false
            to: 1
            duration: 700
            easing.type: Easing.InOutQuad
        }
    }
    Picture { id: a }
    Picture { id: b }
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/caelestia/wallpaper/path.txt"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: win.show(text().trim())
    }
}
