import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import "../stage/parts"
import "../stage/notices"

Scope {
    id: root
    property bool shown: false
    function checkView() {
        if (Ui.view === "about") { shown = true; Ui.close() }
    }
    Component.onCompleted: checkView()
    Connections { target: Ui; function onViewChanged() { root.checkView() } }
    LazyLoader {
        active: root.shown
        FloatingWindow {
            id: win
            title: "Bu Bilgisayar Hakkında"
            visible: true
            color: "#1e1e20"
            implicitWidth: 300; implicitHeight: 500
            minimumSize: Qt.size(300,500); maximumSize: minimumSize
            onClosed: root.shown = false
            KeepOpen { window: win }
            property string host: ""
            property string cpu: "—"
            property string gpu: "—"
            property string memory: "—"
            property string disk: "—"
            property string systemName: "—"
            property string desktop: "Hyprland"
            property string wallpaper: ""
            FileView { path: "/etc/hostname"; onLoaded: win.host = text().trim() }
            FileView {
                path: "/proc/cpuinfo"
                onLoaded: {
                    const model = text().match(/^model name\s*:\s*(.+)$/m)?.[1]
                    if (model) win.cpu = model.replace(/\((?:R|TM)\)|\s+CPU\b|\s+@.*|\s+\d+-Core Processor.*/gi,"").trim()
                }
            }
            FileView {
                path: "/proc/meminfo"
                onLoaded: {
                    const kb = Number(text().match(/^MemTotal:\s*(\d+)/m)?.[1])
                    if (kb) win.memory = Math.ceil(kb/1048576/2)*2+" GB"
                }
            }
            FileView { path: "/etc/os-release"; onLoaded: win.systemName = text().match(/^PRETTY_NAME=(.+)$/m)?.[1]?.replace(/^"|"$/g,"") ?? "—" }
            FileView {
                path: Quickshell.env("HOME")+"/.local/state/caelestia/wallpaper/path.txt"
                onLoaded: win.wallpaper = text().trim()
            }
            Process {
                running: true; command: ["nvidia-smi","--query-gpu=name","--format=csv,noheader"]
                stdout: StdioCollector { onStreamFinished: win.gpu = text.trim().split("\n")[0] || "—" }
            }
            Process {
                running: true; command: ["df","-h","--output=size,used","/"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const parts = text.trim().split("\n")[1]?.trim().split(/\s+/)
                        if (parts?.length===2) win.disk = parts[1]+" / "+parts[0]
                    }
                }
            }
            Process {
                running: true; command: ["hyprctl","version"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const version = text.split("\n")[0].match(/\bv?\d+\.\d+[\w.-]*/)?.[0]
                        if (version) win.desktop = "Hyprland "+version
                    }
                }
            }
            Column {
                anchors.centerIn: parent; width: 284; spacing: 9
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter; width: 150; height: 118
                    Rectangle { x: 62; y: 85; width: 26; height: 22; gradient: Gradient { GradientStop { position: 0; color: "#59595b" } GradientStop { position: 1; color: "#b5b5b7" } } }
                    Rectangle { x: 49; y: 106; width: 52; height: 4; radius: 2; color: "#aaa" }
                    Rectangle {
                        width: 150; height: 91; radius: 6; color: "#131315"; border.color: "#999"
                        Rectangle { anchors.fill: parent; anchors.margins: 4; gradient: Gradient { GradientStop { position: 0; color: "#4d6685" } GradientStop { position: 1; color: "#223047" } }
                            Image { anchors.fill: parent; source: win.wallpaper ? "file://"+win.wallpaper : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 300 }
                        }
                    }
                }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: win.host; font.family: Theme.display; font.pixelSize: 22; font.weight: Font.DemiBold }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Masaüstü, 2026"; color: Theme.dim; font.pixelSize: 12 }
                Item { width: 1; height: 5 }
                Repeater {
                    model: [["Çip",win.cpu],["Grafik",win.gpu],["Bellek",win.memory],["Disk",win.disk],["Sistem",win.systemName],["Masaüstü",win.desktop]]
                    Row {
                        required property var modelData
                        spacing: 10
                        Label { width: 72; horizontalAlignment: Text.AlignRight; color: Theme.dim; text: parent.modelData[0]; font.pixelSize: 13 }
                        Label { width: 200; text: parent.modelData[1]; wrapMode: Text.Wrap; font.pixelSize: 13 }
                    }
                }
                Item { width: 1; height: 6 }
                Capsule { anchors.horizontalCenter: parent.horizontalCenter; text: "Daha Fazla Bilgi…"; onInvoked: Quickshell.execDetached(["kitty","--hold","fastfetch"]) }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "kabuk, ev yapımı"; color: Theme.dim; font.pixelSize: 10 }
            }
        }
    }
}
