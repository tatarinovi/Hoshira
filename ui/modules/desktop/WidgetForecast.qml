// Adapted from Trendorin/yami v4.0.1 shell/src/widgets.rs weather.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../../i18n/Tr.js" as Tr
import "../island" as Island

Item {
    id: forecast
    property color accent: Tokens.accent
    objectName: "forecastDial"
    required property var weather
    readonly property bool ready: Number.isFinite(weather.temperature)
    readonly property bool large: width >= 340 && height >= 148
    readonly property int dayCount: !ready || width < 220 || height < 108
        ? 0 : Math.min(weather.days.length, large ? 5 : 4)
    readonly property int labelSize: Math.max(11, Math.min(Tokens.body, Math.floor(width / 18)))
    readonly property int gap: Math.min(12, Math.round(width / 24))

    component Label: Text {
        font.family: Tokens.uiFont
        font.pixelSize: forecast.labelSize
        color: Tokens.muted
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    Item {
        width: forecast.width
        height: forecast.height - week.height
        Island.WeatherMark {
            id: mark
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(parent.height * 0.8, forecast.width * 0.15,
                            !forecast.ready ? 22 : forecast.large ? 49 : forecast.dayCount ? 35 : 28)
            height: width
            code: forecast.ready ? forecast.weather.code : 3
            night: forecast.weather.phase === "night"
            ink: forecast.ready ? forecast.accent : Tokens.muted
        }
        Label {
            id: degrees
            anchors.left: mark.right
            anchors.leftMargin: forecast.gap
            height: parent.height
            width: forecast.ready ? Math.min(implicitWidth, forecast.width * 0.38) : 0
            text: forecast.ready ? forecast.weather.temperature + "°" : ""
            color: Tokens.text
            font.family: Tokens.numberFont
            font.pixelSize: forecast.large ? 64 : forecast.dayCount ? 48 : 32
            fontSizeMode: Text.Fit
            minimumPixelSize: 14
        }
        Column {
            anchors.left: degrees.right
            anchors.leftMargin: forecast.ready ? forecast.gap : 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Label {
                width: parent.width
                color: Tokens.text
                text: forecast.weather.issue || (forecast.ready ? forecast.weather.summary
                    : forecast.weather.city ? Tr.t("common.updating") : Tr.t("widgetFace.specifyCitySettings"))
                wrapMode: Text.Wrap
                maximumLineCount: forecast.ready ? 1 : 3
            }
            Label {
                visible: forecast.ready
                width: parent.width
                text: forecast.weather.place
            }
        }
    }
    Row {
        id: week
        anchors.bottom: parent.bottom
        width: forecast.width
        height: forecast.dayCount ? Math.min(forecast.height / 2, forecast.large ? 68 : 54) : 0
        Repeater {
            model: forecast.weather.days.slice(0, forecast.dayCount)
            Item {
                id: day
                required property int index
                required property var modelData
                width: week.width / forecast.dayCount
                height: week.height
                Label {
                    width: parent.width
                    height: parent.height * 0.32
                    horizontalAlignment: Text.AlignHCenter
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 9
                    text: day.index === 0 ? Tr.t("common.today")
                        : Qt.locale(Tr.localeName).toString(new Date(day.modelData.date + "T12:00:00"), "ddd")
                }
                Island.WeatherMark {
                    anchors.centerIn: parent
                    width: parent.height * 0.34
                    height: width
                    code: day.modelData.code
                    ink: forecast.accent
                    Accessible.name: day.modelData.summary
                }
                Label {
                    anchors.bottom: parent.bottom
                    width: parent.width - 2
                    height: parent.height * 0.32
                    horizontalAlignment: Text.AlignHCenter
                    font.family: Tokens.numberFont
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 9
                    text: day.modelData.max + "° " + day.modelData.min + "°"
                }
            }
        }
    }
}
