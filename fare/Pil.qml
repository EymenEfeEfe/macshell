import QtQuick
import qs.common

// Battery, or what is wrong with the connection.
Row {
    id: root
    spacing: 9
    readonly property bool ready: Durum.link === "hazir"
    Item {
        visible: root.ready
        width: 34; height: 16
        anchors.verticalCenter: parent.verticalCenter
        Rectangle {
            width: 30; height: 16; radius: 5
            color: "transparent"
            border { width: 1.4; color: Qt.rgba(1, 1, 1, 0.5) }
            Rectangle {
                x: 2.6; y: 2.6; height: 10.8; radius: 2.8
                width: Math.max(3, 24.8 * Durum.battery / 100)
                color: Durum.charging ? "#4cd964" : Durum.battery <= 15 ? Theme.danger : "#f4f4f6"
                Behavior on width { Gel {} }
            }
        }
        Rectangle { x: 31.5; y: 5; width: 2.4; height: 6; radius: 1.2; color: Qt.rgba(1, 1, 1, 0.5) }
    }
    Icon {
        visible: !root.ready
        anchors.verticalCenter: parent.verticalCenter
        size: 19
        color: ["izin", "arac"].includes(Durum.link) ? Theme.danger : Theme.dim
        text: ({ uyuyor: "bedtime", yok: "usb_off", izin: "lock", arac: "error" })[Durum.link] ?? "search"
    }
    Yazi {
        anchors.verticalCenter: parent.verticalCenter
        font { pixelSize: 14; weight: Font.Medium; features: ({ "tnum": 1 }) }
        text: root.ready ? "%" + Durum.battery + (Durum.charging ? " · Şarj oluyor" : Durum.cable ? " · Kabloyla bağlı" : "")
            : ({ uyuyor: "Fare uyuyor, biraz oynat", yok: "Alıcı takılı değil", izin: "Fareye erişim izni yok", arac: "rivalcfg kurulu değil" })[Durum.link] ?? "Fare aranıyor"
    }
}
