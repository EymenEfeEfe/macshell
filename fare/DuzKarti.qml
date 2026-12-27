import QtQuick
import Quickshell
import qs.common

// Angle snapping. The mouse cannot do it, the program in fare/duz does, so it works while the mouse sleeps too.
Kart {
    id: root
    glyph: "straighten"
    title: "Açı düzeltme (Angle Snapping)"
    readonly property bool on: Durum.straight !== "kapali"
    readonly property bool asks: on && Durum.straightState === "izin"
    note: asks ? "" : on && Durum.straightState === "hata" ? "Başlatılamadı. Kapatıp yeniden açmayı dene."
        : "Düze yakın oynattığında çizgi dümdüz gider. Oyunda ince çapraz nişanı zorlaştırabilir."

    side: Yazi {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        text: ({ hafif: "4 dereceye kadar", orta: "8 dereceye kadar", guclu: "14 dereceye kadar" })[Durum.straight] ?? ""
        color: Theme.dim
        font.pixelSize: 12
    }
    Secici {
        width: parent.width
        choices: [{ text: "Kapalı", value: "kapali" }, { text: "Hafif", value: "hafif" }, { text: "Orta", value: "orta" }, { text: "Güçlü", value: "guclu" }]
        value: Durum.straight
        onChosen: v => Durum.setStraight(v)
    }
    Item {
        visible: root.asks
        width: parent.width
        height: 34
        Yazi {
            anchors { left: parent.left; right: allow.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: "Çalışması için bir kez izin vermen gerekiyor."
            font.pixelSize: 12
            color: Theme.dim
            wrapMode: Text.WordWrap
        }
        Rectangle {
            id: allow
            anchors.right: parent.right
            width: allowLabel.implicitWidth + 32; height: parent.height; radius: height / 2
            color: "#f4f4f6"
            opacity: allowHover.hovered ? 0.88 : 1
            Accessible.role: Accessible.Button
            Accessible.name: allowLabel.text
            Yazi { id: allowLabel; anchors.centerIn: parent; text: "İzin ver"; color: "#17181a"; font.weight: Font.DemiBold }
            HoverHandler { id: allowHover; cursorShape: Qt.PointingHandCursor }
            // Asks for the password in a terminal: there is no polkit agent on this desktop.
            TapHandler { onTapped: Quickshell.execDetached(["kitty", "--class", "kabuk-fare-izin", "--title", "Fare", Quickshell.shellPath("bin/fare-izin")]) }
        }
    }
}
