// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import "../../services"

AbstractButton {
    id: forecast
    objectName: "dashboardWeather"
    required property WeatherService weather
    readonly property bool ready: weather.temperature !== null
    readonly property real room: Math.min(1, Math.max(0, (height - 112) / 40))
    readonly property real panoramaStart: 520 + Tokens.delta * 16
    readonly property real panoramaRange: Math.max(1, Math.min(90, (parent?.width ?? width) - panoramaStart + 1))
    readonly property real panorama: Math.min(1, Math.max(0, (width - panoramaStart + 1) / panoramaRange))
    readonly property bool wide: panorama > 0 && height < 140
    readonly property color ink: ready ? "white" : Tokens.text
    text: weather.city ? Tr.t("common.weather") : Tr.t("common.chooseCity")
    Accessible.name: ready ? weather.place + ", " + weather.temperature + "°, " + weather.summary : text
    hoverEnabled: true
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    background: CardBackdrop {
        id: backdrop
        radius: Tokens.expressive ? Tokens.corner(20) : Tokens.radius
        fill: forecast.ready ? "#17273c" : Tokens.surface
        WeatherScene {
            anchors.fill: parent
            visible: forecast.ready
            corner: backdrop.software ? backdrop.radius : 0
            phase: forecast.weather.phase
            code: forecast.weather.code
        }
        Rectangle {
            anchors.fill: parent
            radius: backdrop.software ? backdrop.radius : 0
            color: Tokens.hover
            opacity: forecast.hovered || forecast.visualFocus ? 0.55 : 0
            Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
        }
    }

    padding: 14
    contentItem: Item {
        clip: true
        opacity: Math.min(1, Math.max(0, (forecast.width - 144) / 80), Math.max(0, (forecast.height - 46) / 28))
        RowLayout {
            width: forecast.wide && hours.visible ? parent.width - (hours.width + 24) * forecast.panorama : parent.width
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: forecast.wide ? 0 : -Math.round(22 * hours.opacity)
            spacing: 12
            IslandLabel {
                visible: forecast.ready
                text: (forecast.weather.temperature ?? "") + "°"
                font.family: Tokens.numberFont
                font.pixelSize: 27 + Math.round(forecast.wide ? 7 * forecast.panorama : 10 * forecast.room)
                font.weight: Font.DemiBold
                color: forecast.ink
                lineHeight: 1
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                IslandLabel {
                    id: city
                    objectName: "weatherCity"
                    Layout.fillWidth: true
                    text: forecast.weather.place.split(", ")[0] || Tr.t("common.weather")
                    font.pixelSize: Tokens.body
                    font.weight: Font.DemiBold
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 11
                    lineHeight: 1
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    color: forecast.ink
                    Hint { showing: forecast.hovered && city.truncated; text: city.text }
                }
                IslandLabel {
                    Layout.fillWidth: true
                    text: forecast.weather.issue || (forecast.ready ? forecast.weather.summary :
                        !forecast.weather.city ? Tr.t("common.chooseCity") : Tr.t("common.updating"))
                    color: Qt.alpha(forecast.ink, 0.9)
                    font.pixelSize: Tokens.caption
                    maximumLineCount: 2
                    lineHeight: 1.05
                    elide: Text.ElideRight
                }
            }
            WeatherMark {
                visible: forecast.ready && forecast.width >= 315
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                code: forecast.weather.code
                night: forecast.weather.phase === "night"
                ink: "white"
                accent: "white"
            }
        }
        RowLayout {
            id: hours
            objectName: "dashboardHours"
            anchors.right: parent.right
            anchors.rightMargin: forecast.wide ? -(1 - forecast.panorama) * width : 0
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: forecast.wide ? 0 : (parent.height - height) / 2
            width: forecast.wide ? Math.round(parent.width * 0.48) : parent.width
            spacing: 0
            opacity: forecast.ready && forecast.weather.hours.length ? (forecast.wide ? forecast.panorama : forecast.room) : 0
            visible: opacity > 0
            Repeater {
                model: forecast.weather.hours.slice(0, forecast.width >= 305 + Tokens.delta * 10 ? 3 : 2)
                delegate: RowLayout {
                    id: hour
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    spacing: 4
                    Item { Layout.fillWidth: true; visible: hour.index > 0 }
                    IslandLabel {
                        text: hour.modelData.time
                        font.pixelSize: Tokens.caption
                        color: "#daffffff"
                        lineHeight: 1
                    }
                    WeatherMark {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        code: hour.modelData.code
                        night: hour.modelData.night
                        ink: "white"
                        accent: "white"
                    }
                    IslandLabel {
                        text: hour.modelData.temperature + "°"
                        font.family: Tokens.numberFont
                        font.pixelSize: Tokens.label
                        color: "white"
                        lineHeight: 1
                    }
                }
            }
        }
    }
}
