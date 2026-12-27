pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What the app knows about the mouse. kopru.py does the talking.
Singleton {
    id: root

    // araniyor, hazir, uyuyor, yok (no receiver), izin (may not open it), arac (rivalcfg is missing)
    property string link: "araniyor"
    property int battery: -1
    property bool charging
    property bool cable
    property string edition

    property var steps: [400, 800, 1200, 2400, 3200]
    property int step: 0
    property int rate: 1000
    property string light: "gokkusagi" // kapali, renk, gokkusagi
    property var colors: ["#ff0000", "#00ff00", "#0000ff"]
    property int sleep: 5
    property string straight: "kapali" // hafif, orta, guclu
    property string straightState: "kapali" // acik, izin (may not read the mouse yet), hata
    // Settings chosen here at least once. The mouse cannot tell the others.
    property var known: []

    property var waiting: []
    property bool failed: false
    signal written()

    function setSteps(list: var, index: int): void {
        steps = list;
        step = Math.max(0, Math.min(list.length - 1, index));
        send("dpi", { liste: steps, secili: step });
    }
    function setRate(value: int): void {
        rate = value;
        send("hiz", value);
    }
    function setLight(mode: string, list: var): void {
        light = mode;
        colors = list;
        send("isik", { mod: mode, renkler: list });
    }
    function setSleep(value: int): void {
        sleep = value;
        send("uyku", value);
    }
    // Not a setting of the mouse: nothing to wait for.
    function setStraight(value: string): void {
        straight = value;
        bridge.write(JSON.stringify({ duz: value }) + "\n");
    }
    function reset(): void { send("sifirla", true) }

    function send(name: string, value: var): void {
        failed = false;
        if (name !== "sifirla" && !known.includes(name))
            known = [...known, name];
        waiting = [...waiting.filter(n => n !== name), name];
        bridge.write(JSON.stringify({ [name]: value }) + "\n");
    }

    function hear(line: string): void {
        let m;
        try { m = JSON.parse(line) } catch (e) { return }
        if (m.ayar) {
            steps = m.ayar.dpi.liste;
            step = m.ayar.dpi.secili;
            rate = m.ayar.hiz;
            light = m.ayar.isik.mod;
            colors = m.ayar.isik.renkler;
            sleep = m.ayar.uyku;
            straight = m.ayar.duz;
            known = m.bilinen;
        }
        if (m.duz)
            straightState = m.duz;
        if (m.durum) {
            link = m.durum;
            battery = m.pil;
            charging = m.sarj;
            cable = m.kablo;
            edition = m.model;
        }
        if (m.yazildi) {
            waiting = waiting.filter(n => n !== m.yazildi);
            if (!waiting.length)
                written();
        }
        if (m.hata) {
            waiting = [];
            failed = true;
        }
    }

    Process {
        id: bridge
        running: true
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellPath("fare/kopru.py")]
        stdout: SplitParser { onRead: line => root.hear(line) }
        onExited: code => {
            root.waiting = [];
            root.link = code === 3 ? "arac" : "araniyor";
            again.start();
        }
    }
    Timer { id: again; interval: 3000; onTriggered: bridge.running = true }
}
