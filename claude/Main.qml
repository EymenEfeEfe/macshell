import QtQuick
import QtQuick.Window
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.common
import qs.glass
import "../stage/parts"
import "cerceve"
import "mesaj"
FloatingWindow {
    id: win
    title:"Claude"; implicitWidth:1240; implicitHeight:820; minimumSize:Qt.size(720,520); color:"black"
    // Work goes on without the window and the app quits when it is done. Whatever waits for an
    // answer is stopped, nobody could answer it.
    function closeAsked() {
        App.open.forEach(c => { if (c.waiting.length) c.stop() });
        if (App.anyBusy) visible = false;
        else Qt.quit();
    }
    function showWindow() { visible=true; composer.focusEditor() }
    onClosed:closeAsked()
    IpcHandler { target:"app"; function front():void { win.showWindow() } }
    Connections { target:App
        function onAnyBusyChanged(){if(!win.visible && !App.anyBusy)Qt.quit()}
        function onAttention(title,text){if(!scene.Window.active)Quickshell.execDetached(["notify-send","-a","Claude","-i","claude",title,text]);if(!win.visible && App.open.some(c=>c.waiting.length))win.showWindow()}
    }
    Instantiator { model:App.open
        delegate:Connections { required property var modelData; target:modelData; function onWaitingChanged(){if(!win.visible && modelData.waiting.length)win.showWindow()} }
    }
    Process { id:mini; command:["hyprctl","dispatch","hl.dsp.global(\"kabuk:minimize\")"] }
    Process { id:zoom; command:["hyprctl","dispatch","hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\" })"] }
    Process { id:dialog; command:["zenity","--file-selection","--multiple","--separator=\n","--title=Dosya ekle"]
        stdout:StdioCollector { onStreamFinished:composer.attach(text.split("\n").filter(Boolean)) }
    }
    Process { id:types; command:["wl-paste","--list-types"]
        stdout:StdioCollector { onStreamFinished:{ if(text.split("\n").includes("image/png")){picture.path=App.home+"/.cache/kabuk-claude/"+Date.now()+".png";picture.running=true}else composer.paste() } }
    }
    Process { id:picture; property string path
        command:["sh","-c","mkdir -p \"$(dirname \"$1\")\" && wl-paste -t image/png > \"$1\"","sh",path]
        onExited:code=>{if(!code)composer.attach([path])}
    }
    Item {
        id:scene; anchors.fill:parent
        Window.onActiveChanged:if(Window.active)composer.focusEditor()
        property bool narrow:width<900
        property bool sidebar:!narrow
        onNarrowChanged:sidebar=!narrow
        property real side:sidebar?1:0
        Behavior on side { Gel { epsilon:0.002 } }
        property real paneX:12+(narrow?0:284*side)
        property real span:width-paneX-12
        property real phase:App.current?.count || App.current?.loading ? 1:0
        Behavior on phase { NumberAnimation { duration:250; easing.type:Easing.InOutCubic } }
        StillBackdrop { id:art; anchors.fill:parent; path:App.paintingPath; decodeWidth:2560; background:true; softness:64 }
        Rectangle { anchors.fill:parent; gradient:Gradient { GradientStop { position:0.65; color:"transparent" } GradientStop { position:1; color:"#28000000" } } }
        LiquidGlass { anchors.fill:parent; backdrop:art; frost:1; dim:0.44; veil:0.46
            shape0:Qt.rect(sidebarPane.x,12,272,height-24)
            property real drawerCut:scene.narrow ? 284*scene.side : 0
            property real fieldStart:Math.max(composer.x,scene.paneX+drawerCut)
            property real fieldWidth:Math.max(0,composer.width+composer.x-fieldStart)
            property real progress:scene.phase
            shape1:progress>0 ? Qt.rect(fieldStart*(1-progress)+(scene.paneX+drawerCut)*progress,
                composer.y*(1-progress)+12*progress,fieldWidth*(1-progress)+(scene.span-drawerCut)*progress,
                composer.height*(1-progress)+(height-24)*progress) : Qt.rect(0,0,0,0)
            shape2:progress===0 ? Qt.rect(fieldStart,composer.y,fieldWidth,composer.height) : Qt.rect(0,0,0,0)
            radA:Qt.vector4d(26,26,28,0); lens:1-0.34*Math.sin(scene.phase*Math.PI)
        }
        Rectangle { anchors.fill:parent; color:"black"; opacity:0
            Connections { target:App; function onPaintingPathChanged(){dip.restart()} }
            SequentialAnimation on opacity { id:dip; running:false; NumberAnimation { to:0.7; duration:180 } NumberAnimation { to:0; duration:300 } }
        }
        Item {
            x:scene.narrow ? Math.max(0,sidebarPane.x+sidebarPane.width+12) : 0
            width:scene.width-x; height:scene.height; clip:true
            Item {
                x:-parent.x; width:scene.width; height:scene.height
        Item { x:scene.paneX; y:12; width:scene.span; height:parent.height-24; opacity:scene.phase; visible:opacity>0; clip:true
            Messages { id:messages; anchors.fill:parent; chat:App.current; topInset:52; bottomInset:scene.height-composer.y+cards.height }
        }
        Item { x:scene.paneX; y:12; width:scene.span; height:52
            DragHandler { target:null; onActiveChanged:if(active)win.startSystemMove() }
            TapHandler { onDoubleTapped:zoom.running=true }
            Button { x:10; y:10; visible:!scene.sidebar; symbol:"view_sidebar"; onClicked:scene.sidebar=true }
            // On the bare painting the title needs something dark behind it.
            Rectangle { anchors.centerIn:parent; width:Math.max(150,where.width+36); height:42; radius:21; color:"#73000000"; opacity:1-scene.phase; visible:opacity>0 }
            Column { anchors.centerIn:parent; width:parent.width-120
                Label { width:parent.width; horizontalAlignment:Text.AlignHCenter; font.weight:Font.DemiBold; text:App.current?.title || "Yeni Sohbet" }
                Label { id:where; anchors.horizontalCenter:parent.horizontalCenter; width:Math.min(implicitWidth,parent.width); text:App.shortPath(App.current?.folder ?? ""); font.pixelSize:11; opacity:0.72; TapHandler { onTapped:App.pickFolder() } }
            }
            Rectangle { anchors.bottom:parent.bottom; width:parent.width; height:1; color:"#1affffff"; visible:scene.phase>0 && !messages.atTop }
        }
        Text { id:letters
            property int hour:(scene.Window.active,scene.phase,new Date().getHours())
            text:(hour<5?"İyi geceler":hour<12?"Günaydın":hour<18?"İyi günler":hour<23?"İyi akşamlar":"İyi geceler")+", "+App.user
            font.family:Theme.display; font.pixelSize:Math.min(64,scene.span/11); font.weight:Font.Bold; padding:5; color:"white"; textFormat:Text.PlainText
        }
        ShaderEffectSource { id:letterMask; sourceItem:letters; hideSource:true; visible:false }
        ShaderEffect {
            x:scene.paneX+(scene.span-width)/2; y:composer.y-height-20; width:letters.width; height:letters.height; opacity:1-scene.phase; visible:opacity>0
            property real lens:1
            property size extent:Qt.size(width,height)
            property point origin:Qt.point(x,y)
            property size frame:art.frame
            property var sharp:art.sharp
            property var soft:art.soft
            property var mask:letterMask
            fragmentShader:Qt.resolvedUrl("../kilit/yuz/clock.frag.qsb")
            layer.enabled:true; layer.effect:MultiEffect { shadowEnabled:true; shadowOpacity:0.9; shadowBlur:0.65; shadowVerticalOffset:3 }
        }
        Cards { id:cards; chat:App.current; width:composer.width; height:implicitHeight; x:composer.x; y:composer.y-height-6 }
        Rectangle { x:composer.x; y:composer.y; width:composer.width; height:composer.height; radius:24; color:"#17ffffff"; opacity:scene.phase }
        Composer { id:composer
            width:Math.min(scene.span-40,720+140*scene.phase); x:scene.paneX+(scene.span-width)/2
            y:(1-scene.phase)*Math.min(scene.height-height-20,(scene.height-height)/2+44)+scene.phase*(scene.height-height-43)
            onAttachAsked:dialog.running=true
            onPasteAsked:if(!picture.running)types.running=true
        }
        Label { id:statusLabel; x:composer.x+12; y:composer.y+composer.height+4; width:composer.width-24; text:App.current?.activity ?? ""; visible:scene.phase>0 && !!App.current?.busy; font.pixelSize:11
            SequentialAnimation on opacity { running:statusLabel.visible && win.visible; loops:Animation.Infinite; NumberAnimation { to:0.45; duration:850 } NumberAnimation { to:0.85; duration:850 } }
        }
            }
        }
        Sidebar { id:sidebarPane; x:-284+296*scene.side; y:12; width:272; height:parent.height-24; visible:scene.side>0; enabled:scene.sidebar
            windowActive:scene.Window.active; onCloseAsked:win.closeAsked(); onToggleAsked:scene.sidebar=false; onMoveAsked:win.startSystemMove(); onZoomAsked:zoom.running=true; onMinimizeAsked:mini.running=true
            onSelected:{if(scene.narrow)scene.sidebar=false;composer.focusEditor()}
        }
        DropArea { anchors.fill:parent; onDropped:d=>{const urls=d.urls.filter(u=>String(u).startsWith("file:///"));if(urls.length){composer.attach(urls.map(u=>decodeURIComponent(String(u).slice(7))));d.acceptProposedAction()}} }
        Shortcut { sequence:"Ctrl+B"; onActivated:scene.sidebar=!scene.sidebar }
        Shortcut { sequence:"Ctrl+K"; onActivated:{scene.sidebar=true;sidebarPane.search()} }
        Shortcut { sequence:"Ctrl+N"; onActivated:{App.newChat();composer.focusEditor()} }
        Shortcut { sequence:"Escape"; onActivated:{if(composer.menu)composer.menu="";else if(App.current?.busy)App.current.stop()} }
    }
}
