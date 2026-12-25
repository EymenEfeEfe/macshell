import QtQuick
import QtQuick.Effects
import qs.common
import ".."
import "../../stage/parts"
Item {
    id: root
    property bool windowActive
    signal closeAsked()
    signal minimizeAsked()
    signal zoomAsked()
    signal moveAsked()
    signal toggleAsked()
    signal selected()
    function search() { query.forceActiveFocus(); query.selectAll() }
    function fold(s) { return s.replace(/I/g,"ı").replace(/İ/g,"i").toLowerCase() }
    Item {
        width:parent.width; height:52
        DragHandler { target:null; onActiveChanged:if(active)root.moveAsked() }
        TapHandler { onDoubleTapped:root.zoomAsked() }
        Row {
            x:18; anchors.verticalCenter:parent.verticalCenter; spacing:8
            HoverHandler { id:lights }
            Repeater { model:["#ff5f57","#febc2e","#28c840"]
                Rectangle { required property int index; required property string modelData
                    width:13; height:13; radius:7; color:root.windowActive?modelData:"#777777"
                    Label { anchors.centerIn:parent; text:["×","−","+"][index]; visible:lights.hovered; color:"#66000000"; font.pixelSize:11 }
                    TapHandler { onTapped:{ if(index===0)root.closeAsked();else if(index===1)root.minimizeAsked();else root.zoomAsked() } }
                }
            }
        }
        Button { anchors.right:parent.right; anchors.rightMargin:12; y:10; symbol:"view_sidebar"; onClicked:root.toggleAsked() }
    }
    Column { id:tools; x:12; y:58; width:parent.width-24; spacing:8
        Button { width:parent.width; symbol:"edit_square"; caption:"Yeni Sohbet"; onClicked:{App.newChat();root.selected()} }
        Rectangle { width:parent.width; height:32; radius:16; color:"#16ffffff"
            Icon { x:10; anchors.verticalCenter:parent.verticalCenter; text:"search"; size:17 }
            Label { x:34; anchors.verticalCenter:parent.verticalCenter; visible:!query.text; text:"Sohbet ara"; opacity:0.55 }
            TextInput { id:query; x:34; width:parent.width-46; anchors.verticalCenter:parent.verticalCenter; clip:true; color:"white"; font.family:Theme.ui; font.pixelSize:14 }
        }
    }
    ListView { id:list; x:10; y:tools.y+tools.height+10; width:parent.width-20; height:footer.y-y-10; clip:true
        model:{
            const rows=App.open.filter(c=>!App.saved.some(e=>e.id===c.sessionId)).map(c=>({chat:c,title:c.title||"Yeni Sohbet",folder:c.folder,group:"Bugün"}))
            const today=new Date();today.setHours(0,0,0,0)
            const week=new Date(today);week.setDate(week.getDate()-(week.getDay()+6)%7)
            for(const e of App.saved)rows.push(Object.assign({group:e.time>=today?"Bugün":e.time>=today-86400000?"Dün":e.time>=week?"Bu hafta":"Daha eski"},e))
            return rows.filter(e=>root.fold(e.title).includes(root.fold(query.text)))
        }
        delegate:Column { required property int index; required property var modelData; width:list.width
            Label { x:10; topPadding:9; bottomPadding:5; font.pixelSize:11; font.weight:Font.DemiBold; opacity:0.58; visible:index===0 || list.model[index-1]?.group!==modelData.group; text:modelData.group }
            Rectangle { width:parent.width; height:48; radius:14
                property var liveChat:modelData.chat ?? App.open.find(c=>c.sessionId===modelData.id)
                color:liveChat && liveChat===App.current?"#24ffffff":hover.hovered?"#15ffffff":"transparent"
                HoverHandler { id:hover }
                Column { x:10; anchors.verticalCenter:parent.verticalCenter; width:parent.width-38
                    Label { width:parent.width; text:modelData.title }
                    Label { width:parent.width; text:App.shortPath(modelData.folder)+(modelData.time?" · "+Qt.formatDateTime(new Date(modelData.time),"HH:mm"):""); font.pixelSize:11; opacity:0.57 }
                }
                Icon { id:spinner; anchors.right:parent.right; anchors.rightMargin:8; anchors.verticalCenter:parent.verticalCenter; text:"progress_activity"; size:14; visible:!!parent.liveChat?.busy
                    RotationAnimator on rotation { running:spinner.visible; from:0; to:360; duration:950; loops:Animation.Infinite }
                }
                // Opening remakes the list and this row with it, so hold on to root first.
                TapHandler { onTapped:{ const r=root; if(modelData.chat)App.show(modelData.chat);else App.openSaved(modelData);r.selected() } }
            }
        }
        Rectangle { parent:list; anchors.right:parent.right; y:list.visibleArea.yPosition*list.height; width:3; height:list.visibleArea.heightRatio*list.height; radius:2; color:"#70ffffff"; visible:list.moving }
    }
    Column { id:footer; x:16; width:parent.width-32; anchors.bottom:parent.bottom; anchors.bottomMargin:16; spacing:8
        Label { visible:caption.running; text:App.painting.name+" · "+App.painting.artist; font.pixelSize:11; width:parent.width }
        Timer { id:caption; interval:2500 }
        Item { width:parent.width; height:40
            Image { id:photo; width:36; height:36; source:"file://"+App.home+"/.face"; fillMode:Image.PreserveAspectCrop; layer.enabled:true; layer.effect:MultiEffect { maskEnabled:true; maskSource:mask } }
            Rectangle { id:mask; width:36; height:36; radius:18; layer.enabled:true; visible:false }
            Column { x:46; Label { text:App.user; font.weight:Font.DemiBold } Label { text:"Claude "+App.plan; opacity:0.6; font.pixelSize:11 } }
            Button { anchors.right:parent.right; width:32; symbol:"image"; onClicked:{App.paintingIndex=(App.paintingIndex+1)%App.paintings.length;caption.restart()} }
        }
        Repeater { model:[{name:"5 saatlik",value:App.fiveHour,reset:App.fiveHourReset},{name:"Haftalık",value:App.sevenDay,reset:App.sevenDayReset}]
            Column { required property var modelData; required property int index; width:footer.width; visible:modelData.value>=0; spacing:4
                HoverHandler { id:usageHover }
                Label { font.pixelSize:11; opacity:0.7; text:modelData.name+"   %"+Math.round(modelData.value*100)+(usageHover.hovered && modelData.reset?"   ·   "+Qt.locale("tr_TR").toString(new Date(modelData.reset),index?"dddd":"HH:mm"):"") }
                Rectangle { width:parent.width; height:3; radius:2; color:"#20ffffff"
                    Rectangle { width:parent.width*Math.min(1,Math.max(0,modelData.value)); height:3; radius:2; color:modelData.value>0.95?"#ff453a":modelData.value>0.85?"#ff9f0a":"#bbbbbb" }
                }
            }
        }
    }
}
