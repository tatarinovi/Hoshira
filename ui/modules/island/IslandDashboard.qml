// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Sorae on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../services"

Flickable {
    id: dashboard
    property var calendarService: null
    required property WeatherService weather
    required property LiveActivities activities
    required property bool reducedMotion
    required property var media
    required property date now
    signal activateActivity(string key)
    signal showWeather()
    signal showYandex()

    readonly property bool popupOpen: music.popupOpen
    readonly property bool narrow: width < 540
    readonly property bool hasMeeting: !!datePane.meeting
    readonly property bool hasActivities: activities.keys.length > 0
    property bool fullCalendar: false
    readonly property int resizeTime: reducedMotion ? 0 : Tokens.islandResize
    readonly property int fadeTime: reducedMotion ? 0 : Tokens.islandFade
    readonly property int extra: Math.max(0, Tokens.delta)
    // Match the viewport below the header. Only the target sizes drive the shell,
    // so a resize animation never feeds its intermediate height back to the window.
    readonly property int preferredWidth: fullCalendar ? 768 : 724 + (hasMeeting ? 32 : 0) + (hasActivities ? 12 : 0)
    readonly property int preferredHeight: Tokens.islandHeight + 24 + (fullCalendar
        ? calendarPage.height : mainHeight(hasMeeting, hasActivities) + (hasActivities ? 84 : 0))
    function mainHeight(meeting: real, jobs: real): real {
        return 284 + 35 * meeting - 12 * jobs + extra * 8 + (narrow ? 282 : 0);
    }
    property real meetingReveal: hasMeeting ? 1 : 0
    property real jobsReveal: hasActivities ? 1 : 0
    Behavior on meetingReveal { NumberAnimation { duration: dashboard.resizeTime; easing.type: Easing.OutCubic } }
    Behavior on jobsReveal { NumberAnimation { duration: dashboard.resizeTime; easing.type: Easing.OutCubic } }

    function showDate(day: date): void {
        fullCalendar = true;
        contentY = 0;
        datePane.selectDay(day);
    }
    function back(): bool {
        if (!fullCalendar) return false;
        if (!datePane.split && datePane.back()) return true;
        fullCalendar = false;
        contentY = 0;
        return true;
    }

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentHeight: fullCalendar ? calendarPage.height : home.height
    contentWidth: width
    Item {
        id: home
        readonly property real rowHeight: dashboard.mainHeight(dashboard.meetingReveal, dashboard.jobsReveal)
        width: dashboard.width
        height: rowHeight + dashboard.jobsReveal * 84
        enabled: !dashboard.fullCalendar
        opacity: dashboard.fullCalendar ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: dashboard.fadeTime } }

        MusicCard {
            id: music
            width: dashboard.narrow ? home.width : Math.round((home.width - 14) * (0.52 - 0.08 * dashboard.meetingReveal))
            height: dashboard.narrow ? 268 : home.rowHeight
            player: dashboard.media.player
            players: dashboard.media.players
            trackPosition: dashboard.media.position
            yandex: dashboard.media.yandex ?? null
            onShowYandex: {
                dashboard.media.pinned = dashboard.media.activeExternal ? dashboard.media.yandex.player : null;
                dashboard.showYandex();
            }
            onPlayerSelected: selected => dashboard.media.pinned = selected
        }
        Item {
            id: context
            x: dashboard.narrow ? 0 : music.width + 14
            y: dashboard.narrow ? music.height + 14 : 0
            width: home.width - x
            height: home.rowHeight - y
            AgendaWeek {
                id: week
                width: parent.width
                height: 105 + dashboard.extra * 3
                calendar: datePane
                onOpenDate: day => dashboard.showDate(day)
            }
            MeetingCard {
                id: appointment
                y: week.height + 12
                width: parent.width
                height: 86 + dashboard.extra * 3
                calendar: datePane
                opacity: dashboard.meetingReveal
                enabled: dashboard.hasMeeting
                visible: opacity > 0
                onOpenDate: day => dashboard.showDate(day)
            }
            WeatherCard {
                y: appointment.y + (appointment.height + 12) * dashboard.meetingReveal
                width: parent.width
                height: parent.height - y
                weather: dashboard.weather
                onClicked: dashboard.showWeather()
            }
        }
        ActivityDeck {
            y: home.rowHeight + 12
            width: home.width
            height: 72
            visible: opacity > 0
            opacity: dashboard.jobsReveal
            enabled: dashboard.hasActivities
            live: dashboard.activities
            reducedMotion: dashboard.reducedMotion
            onActivate: key => dashboard.activateActivity(key)
        }
    }

    Item {
        id: calendarPage
        objectName: "dashboardCalendar"
        width: dashboard.width
        height: 386 + dashboard.extra * 12
        enabled: dashboard.fullCalendar
        opacity: dashboard.fullCalendar ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: dashboard.fadeTime } }
        RowLayout {
            width: parent.width
            height: 34
            spacing: 10
            IslandAction {
                objectName: "calendarReturn"
                text: "Назад"
                implicitWidth: 34
                implicitHeight: 34
                contentItem: Glyph { kind: "back"; size: 18 }
                padding: 8
                onClicked: dashboard.back()
            }
            IslandLabel {
                Layout.fillWidth: true
                text: "Календарь"
                font.pixelSize: Tokens.subtitle
                font.weight: Font.DemiBold
                lineHeight: 1
            }
            IslandAction {
                objectName: "calendarToday"
                text: "Сегодня"
                implicitHeight: 32
                onClicked: datePane.selectDay(dashboard.now)
            }
        }
        CalendarPane {
            id: datePane
            y: 46
            width: parent.width
            height: parent.height - y
            split: !dashboard.narrow
            service: dashboard.calendarService
            now: dashboard.now
        }
    }
}
