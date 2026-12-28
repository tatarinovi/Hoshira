// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Sorae on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import "../../services"

Flickable {
    id: dashboard
    property var calendarService: null
    function back(): bool { return calendar.back(); }
    required property WeatherService weather
    required property LiveActivities activities
    required property bool reducedMotion
    signal activateActivity()
    signal showWeather()
    signal showYandex()
    required property var media
    required property date now
    readonly property bool popupOpen: music.popupOpen
    readonly property bool narrow: width < 540
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentHeight: grid.height
    contentWidth: width
    GridLayout {
        id: grid
        width: parent.width
        height: Math.max(implicitHeight, dashboard.height)
        columns: dashboard.narrow ? 1 : 2
        columnSpacing: 16
        rowSpacing: columnSpacing
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 310
            Layout.fillHeight: true
            spacing: grid.columnSpacing
            MusicCard {
                id: music
                Layout.fillWidth: true
                Layout.preferredHeight: 205
                Layout.fillHeight: true
                player: dashboard.media.player
                players: dashboard.media.players
                trackPosition: dashboard.media.position
                yandex: dashboard.media.yandex ?? null
                onShowYandex: {
                    dashboard.media.pinned = dashboard.media.activeExternal ? dashboard.media.yandex.player : null;
                    dashboard.showYandex();
                }
                onPlayerSelected: selected => {
                    dashboard.media.pinned = selected;
                }
            }
            ActivityDeck {
                Layout.fillWidth: true
                Layout.fillHeight: true
                live: dashboard.activities
                reducedMotion: dashboard.reducedMotion
                onActivate: dashboard.activateActivity()
                weatherCard: AbstractButton {
                    id: forecast
                    anchors.fill: parent
                    HoverHandler { enabled: forecast.enabled; cursorShape: Qt.PointingHandCursor }
                    text:"Погода"
                    hoverEnabled:true
                    readonly property var dataSource:dashboard.weather
                    readonly property bool ready:dataSource.temperature!==null
                    readonly property var day:dataSource.days[0]
                    Accessible.name:ready ? dataSource.place+", "+dataSource.temperature+"°, "+dataSource.summary : "Погода"
                    onClicked:dashboard.showWeather()
                    background: CardBackdrop {
                        id: backdrop
                        fill: forecast.ready ? "transparent" : Tokens.surface
                        WeatherScene {
                            anchors.fill: parent
                            visible: forecast.ready
                            corner: backdrop.software ? backdrop.radius : 0
                            phase: dashboard.weather.phase
                            code: dashboard.weather.code
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: backdrop.software ? backdrop.radius : 0
                            color: Tokens.hover
                            opacity: forecast.hovered || forecast.visualFocus ? 0.55 : 0
                            Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
                        }
                    }
                    topPadding: dashboard.activities.count > 1 ? 6 : 14
                    bottomPadding: dashboard.activities.count > 1 ? 22 : 14
                    leftPadding: 20
                    rightPadding: 20
                    contentItem: ColumnLayout {
                        spacing: 0
                        IslandLabel {
                            id: cityName
                            objectName: "weatherCity"
                            Layout.fillWidth: true
                            color: forecast.ready ? "white" : Tokens.text
                            font.pixelSize: Tokens.body
                            font.weight: Font.DemiBold
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 11
                            text: forecast.dataSource.location?.name?.split(", ")[0] || forecast.dataSource.city || "Погода"
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            style: forecast.ready ? Text.Raised : Text.Normal
                            styleColor: "#80000000"
                            Hint { showing: forecast.hovered && cityName.truncated; text: cityName.text }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 18
                            IslandLabel {
                                visible: forecast.ready
                                color: "white"
                                font.family: Tokens.numberFont
                                Layout.preferredWidth: Math.max(implicitWidth, forecast.availableWidth * 0.28)
                                font.pixelSize: 34
                                font.weight: Font.DemiBold
                                text: (forecast.dataSource.temperature ?? "") + "°"
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.rightMargin: forecast.ready ? forecast.availableWidth * 0.12 : 0
                                spacing: 3
                                IslandLabel {
                                    Layout.fillWidth: true
                                    lineHeight: 1.05
                                    font.pixelSize: Tokens.label
                                    color: forecast.ready ? "white" : Tokens.muted
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    text: !forecast.dataSource.city ? "Укажите город в настройках" :
                                        forecast.dataSource.issue || (forecast.ready ? forecast.dataSource.summary : "Обновление…")
                                }
                                IslandLabel {
                                    lineHeight: 1.05
                                    visible: !!forecast.day
                                    font.family: Tokens.numberFont
                                    font.pixelSize: Tokens.caption
                                    color: "#ddffffff"
                                    text: forecast.day ? forecast.day.min+"° / "+forecast.day.max+"°" : ""
                                }
                            }
                        }
                    }
                }
            }
        }
        CalendarPane {
            id: calendar
            service: dashboard.calendarService
            Layout.fillWidth: true
            Layout.preferredWidth: 290
            Layout.fillHeight: true
            Layout.preferredHeight: 325
            now: dashboard.now
        }
    }
}
