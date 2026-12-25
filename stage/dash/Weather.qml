import QtQuick
import qs.common
import "../parts"

Item {
    id: root

    property bool live: false
    property bool showDaily: false

    implicitWidth: 332
    implicitHeight: 160

    WeatherData {
        id: weather
        live: root.live
    }

    TapHandler {
        enabled: root.live && weather.hasData
        onTapped: root.showDaily = !root.showDaily
    }

    // Quiet placeholder while loading or offline without cached data.
    Column {
        anchors.centerIn: parent
        spacing: 6
        visible: !weather.hasData

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: weather.failed ? "cloud_off" : "cloud"
            size: 22
            color: Theme.dim
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: weather.failed ? "Hava alınamadı" : "Hava yükleniyor"
            font.pixelSize: 13
            color: Theme.dim
        }
    }

    Item {
        id: content
        anchors.fill: parent
        anchors.margins: Theme.pad
        visible: weather.hasData

        // Top row: city + large temperature on left; icon + condition + high/low on right.
        Item {
            id: topSection
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 64

            Column {
                id: topLeft
                anchors.left: parent.left
                anchors.right: topRight.left
                anchors.rightMargin: 8
                anchors.top: parent.top
                spacing: 0

                Label {
                    width: parent.width
                    text: weather.city.length > 0 ? weather.city : "Konum"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    color: Theme.text
                }
                Text {
                    id: tempText
                    text: weather.currentTemp + "°"
                    textFormat: Text.PlainText
                    font.family: Theme.display
                    font.pixelSize: 46
                    font.weight: Font.Light
                    font.features: ({ "tnum": 1 })
                    color: Theme.text
                    lineHeight: 0.90
                    lineHeightMode: Text.ProportionalHeight
                }
            }

            Column {
                id: topRight
                anchors.right: parent.right
                anchors.top: parent.top
                width: Math.max(96, Math.min(168, topSection.width - tempText.implicitWidth - 16))
                spacing: 2

                Icon {
                    anchors.right: parent.right
                    text: weather.icon
                    size: 22
                    color: Theme.text
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: weather.condition
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Theme.text
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: "Y:" + weather.todayHigh + "° D:" + weather.todayLow + "°"
                    textFormat: Text.PlainText
                    font.family: Theme.ui
                    font.pixelSize: 12
                    font.features: ({ "tnum": 1 })
                    color: Theme.dim
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            y: 67
            height: 1
            color: Qt.rgba(1, 1, 1, 0.1)
        }

        // Bottom strip: crossfade between next 5 hours and next 5 days on click.
        Item {
            id: forecastArea
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 54

            Row {
                id: hourlyStrip
                anchors.fill: parent
                opacity: root.showDaily ? 0 : 1
                visible: opacity > 0.001

                Behavior on opacity {
                    enabled: root.live
                    NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                }

                Repeater {
                    model: weather.hourly

                    Column {
                        id: hourItem
                        required property var modelData
                        width: forecastArea.width / 5
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: hourItem.modelData.label
                            textFormat: Text.PlainText
                            font.family: Theme.ui
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            font.features: ({ "tnum": 1 })
                            color: Theme.dim
                        }
                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: hourItem.modelData.icon
                            size: 19
                            color: Theme.text
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: hourItem.modelData.temp + "°"
                            textFormat: Text.PlainText
                            font.family: Theme.ui
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            font.features: ({ "tnum": 1 })
                            color: Theme.text
                        }
                    }
                }
            }

            Row {
                id: dailyStrip
                anchors.fill: parent
                opacity: root.showDaily ? 1 : 0
                visible: opacity > 0.001

                Behavior on opacity {
                    enabled: root.live
                    NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                }

                Repeater {
                    model: weather.daily

                    Column {
                        id: dayItem
                        required property var modelData
                        width: forecastArea.width / 5
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: dayItem.modelData.label
                            textFormat: Text.PlainText
                            font.family: Theme.ui
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: Theme.dim
                        }
                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: dayItem.modelData.icon
                            size: 19
                            color: Theme.text
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 4

                            Text {
                                text: dayItem.modelData.high + "°"
                                textFormat: Text.PlainText
                                font.family: Theme.ui
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                font.features: ({ "tnum": 1 })
                                color: Theme.text
                            }
                            Text {
                                text: dayItem.modelData.low + "°"
                                textFormat: Text.PlainText
                                font.family: Theme.ui
                                font.pixelSize: 12
                                font.features: ({ "tnum": 1 })
                                color: Theme.dim
                            }
                        }
                    }
                }
            }
        }
    }
}
