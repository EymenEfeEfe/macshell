import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.common

QtObject {
    property var win: MenuBarState.target
    property string name: Wins.appName(win) || "Finder"
    property string appId: Wins.appId(win).toLowerCase()
    property bool terminal: ["kitty","alacritty","foot","org.wezfurlong.wezterm"].includes(appId)
    function row(text, run, shortcut = "", enabled = true) {
        return {text, run, shortcut, enabled}
    }
    function action(text, fn, shortcut = "", enabled = true, target = win) {
        return row(text, () => { if (target && Wins.all.includes(target)) fn(target) }, shortcut, !!target && enabled)
    }
    function key(text, k, shift = false, enabled = true) {
        const r = action(text, w => Wins.type(w,shift ? "CTRL SHIFT" : "CTRL",k),
                         (shift ? "⇧" : "") + "⌘" + ({plus:"+", minus:"−"}[k] || k), enabled)
        r.delayed = true
        return r
    }
    function view(text, id) { return row(text, () => Ui.open(id)) }
    function claude(text, name, shortcut = "") {
        return row(text, () => Quickshell.execDetached(["qs", "ipc", "-p", Quickshell.shellPath("claude.qml"), "call", "app", "act", name]), shortcut)
    }
    function rows(id) {
        const sep = {separator:true}
        if (appId === "kabuk-claude") {
            if (id === "file") return [claude("Yeni Sohbet","yeni","⌃N"),claude("Klasör Seç…","klasor"),sep,claude("Claude'u Durdur","durdur","esc"),sep,action("Pencereyi Kapat",Wins.close,"⌘W")]
            if (id === "view") return [claude("Kenar Çubuğu","kenar","⌃B"),claude("Değişiklikler","degisiklik","⌃I"),claude("Tablolar…","tablo","⌃G"),sep,claude("Ara…","ara","⌃K"),action("Tam Ekrana Geç",Wins.fullscreen)]
        }
        switch (id) {
        case "apple":
            const apps = Wins.all.filter((w,i,a) => a.findIndex(v => Wins.appId(v) === Wins.appId(w)) === i)
            return [view("Bu Bilgisayar Hakkında","about"),sep,view("Sistem Ayarları…","control"),row("Fare…",() => Quickshell.execDetached([Quickshell.shellPath("bin/fare-ac")])),view("Uygulamalar…","launcher"),sep,
                    {text:"Çıkmaya Zorla…",enabled:apps.length > 0,children:apps.map(w => action(Wins.appName(w),Wins.quit,"",true,w))},sep,
                    view("Uyut","power"),view("Yeniden Başlat…","power"),view("Sistemi Kapat…","power"),sep,
                    row("Ekranı Kilitle",() => Quickshell.execDetached([Quickshell.shellPath("bin/kilitle")]),"⌘L"),view("Oturumu Kapat…","power")]
        case "app": return [row(name+" Hakkında",null,"",false),sep,action(name+" Uygulamasını Gizle",Wins.hide,"⌘H"),action("Diğerlerini Gizle",Wins.hideOthers,"⌥⌘H"),sep,action(name+" Uygulamasından Çık",Wins.quit,"⌘Q")]
        case "file": return [action("Yeni Pencere",w => Wins.entry(w)?.execute(),"⌘N",!!Wins.entry(win)),key("Yeni Sekme","T",terminal),sep,action("Pencereyi Kapat",Wins.close,"⌘W"),key("Yazdır…","P")]
        case "edit": return [key("Geri Al","Z"),key("Yinele","Z",true),sep,key("Kes","X",false,!terminal),key("Kopyala","C",terminal),key("Yapıştır","V",terminal),key("Tümünü Seç","A"),sep,key("Bul…","F"),view("Pano Geçmişi","clipboard")]
        case "view": return [key("Yakınlaştır","plus"),key("Uzaklaştır","minus"),key("Gerçek Boyut","0"),sep,key("Yeniden Yükle","R",false,/firefox|chrom(e|ium)|brave|vivaldi|opera|msedge/.test(appId)),action("Tam Ekrana Geç",Wins.fullscreen)]
        case "window":
            const windows = Wins.open.filter(w => w.workspace?.id === Hyprland.focusedWorkspace?.id).concat(Wins.minimized)
            return [action("Küçült",Wins.minimize,"⌘M"),action("Büyüt",Wins.zoom),action("Ortala",Wins.center),sep,view("Mission Control","mission"),sep,...windows.map(w => {
                const t = w.title || Wins.appName(w)
                const r = action((Wins.minimized.includes(w) ? "◆ " : "") + (t.length > 40 ? t.slice(0,39)+"…" : t),Wins.focus,"",true,w)
                r.checked = w === win
                return r
            })]
        case "help": return [{text:"Kısayollar",children:[["Spotlight","⌘Q"],["Pano","⇧⌘V"],["Mission Control","⌃↑"],["Uygulama değiştir","⌘⇥"],["Terminal","⌘↩"],["Dosyalar","⌘E"],["Pencereyi kapat","⌘C"]].map(p => row(p[0],null,p[1],false))}]
        default: return []
        }
    }
}
