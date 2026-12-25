import QtQuick
import QtQuick.Effects
import qs.common
import ".."
import "../../stage/parts"
Item {
    id: root
    signal attachAsked()
    signal pasteAsked()
    property var files: []
    property var drafts: new WeakMap()
    property string menu: ""
    property bool restoring
    function remember() {
        if (App.current && !restoring) drafts.set(App.current,{text:edit.text,files:files})
    }
    function restore() {
        restoring=true
        const draft=drafts.get(App.current)
        edit.text=draft?.text ?? ""
        files=draft?.files ?? []
        restoring=false
        menu=""
        focusEditor()
    }
    function focusEditor() { edit.forceActiveFocus() }
    function paste() { edit.paste() }
    function attach(paths) { files=[...new Set([...files,...paths])]; focusEditor() }
    function send() {
        if (!edit.text.trim() && !files.length) { if(App.current.busy) App.current.stop(); return }
        App.current.send(edit.text,files)
        edit.clear(); files=[]; focusEditor()
    }
    onFilesChanged: remember()
    Connections { target: App; function onCurrentChanged() { root.restore() } }
    height: body.height+24
    Column {
        id: body
        x:14; y:12; width:parent.width-28; spacing:8
        Flickable {
            width:parent.width; height:root.files.length ? 28 : 0; visible:height>0
            clip:true; contentWidth:chips.width
            Row { id:chips; spacing:5
                Repeater { model:root.files
                    Rectangle {
                        required property string modelData
                        required property int index
                        width:chip.width+16; height:28; radius:14; color:"#20ffffff"
                        Row { id:chip; anchors.centerIn:parent; spacing:5
                            Image { visible:/\.(png|jpe?g|webp|gif)$/i.test(modelData); source:visible?"file://"+modelData.split("/").map(encodeURIComponent).join("/"):""; width:visible?20:0; height:20; sourceSize.width:40; fillMode:Image.PreserveAspectCrop }
                            Label { text:modelData.split("/").pop(); width:Math.min(implicitWidth,150); font.pixelSize:12 }
                            Label { text:"×"; TapHandler { onTapped:root.files=root.files.filter((_,i)=>i!==index) } }
                        }
                    }
                }
            }
        }
        Flickable {
            id: scroll
            width:parent.width-8; x:4; height:Math.min(171,Math.max(27,edit.contentHeight)); contentHeight:edit.height; clip:true
            Label { text:"Claude'a yaz"; opacity:0.55; visible:!edit.length; font.pixelSize:15 }
            TextEdit {
                id:edit; width:scroll.width; height:Math.max(27,contentHeight)
                textFormat:TextEdit.PlainText; wrapMode:TextEdit.Wrap; color:"white"; font.family:Theme.ui; font.pixelSize:15; selectByMouse:true
                onCursorRectangleChanged:scroll.contentY=Math.max(0,Math.min(cursorRectangle.y,Math.max(scroll.contentY,cursorRectangle.y+cursorRectangle.height-scroll.height)))
                onTextChanged:{ if(!root.restoring && length && !root.drafts.get(App.current)?.text) App.current?.warm(); root.remember() }
                Keys.onPressed:e=>{
                    if(e.matches(StandardKey.Paste)){e.accepted=true;root.pasteAsked()}
                    else if((e.key===Qt.Key_Return || e.key===Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)){e.accepted=true;root.send()}
                }
            }
        }
        Item { width:parent.width; height:32
            Button { symbol:"add"; width:32; onClicked:root.attachAsked() }
            Row { anchors.right:parent.right; spacing:6
                Button { caption:App.models.find(m=>m.value===App.model)?.name ?? App.model; onClicked:root.menu=root.menu==="model"?"":"model" }
                Button { property var mode:App.modes.find(m=>m.value===App.mode); caption:mode?.name ?? ""; symbol:mode?.icon ?? ""; onClicked:root.menu=root.menu==="mode"?"":"mode" }
                Button { width:32; color:"white"; ink:"black"; opacity:edit.text.trim() || root.files.length || App.current?.busy ? 1:0.4; symbol:App.current?.busy && !edit.text.trim() && !root.files.length?"stop":"arrow_upward"; onClicked:root.send() }
            }
        }
    }
    Rectangle {
        anchors.right:parent.right; anchors.bottom:parent.bottom; anchors.bottomMargin:49
        visible:!!root.menu; width:320; height:Math.min(338,options.height+12); radius:16; color:"#f01c1c1e"
        layer.enabled:visible; layer.effect:MultiEffect { shadowEnabled:true; shadowOpacity:0.6 }
        Flickable { anchors.fill:parent; anchors.margins:6; contentHeight:options.height; clip:true; boundsBehavior:Flickable.StopAtBounds
        Column { id:options; width:parent.width
            Repeater { model:root.menu==="model"?App.models:App.modes
                Rectangle { required property var modelData; width:options.width; height:46; radius:9; color:hover.hovered?"#20ffffff":"transparent"
                    HoverHandler { id:hover }
                    Column { x:10; anchors.verticalCenter:parent.verticalCenter
                        Label { text:modelData.name+((root.menu==="model"?App.model:App.mode)===modelData.value?"   ✓":""); font.weight:Font.DemiBold }
                        Label { width:options.width-20; text:modelData.description; font.pixelSize:11; opacity:0.65 }
                    }
                    TapHandler { onTapped:{ if(root.menu==="model")App.current.setModel(modelData.value);else App.current.setMode(modelData.value);root.menu="";root.focusEditor() } }
                }
            }
        }
        }
    }
}
