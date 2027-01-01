// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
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
    signal connectCalendar()
    signal showYandex()

    readonly property bool popupOpen: music.popupOpen
    readonly property bool narrow: width < 540
    readonly property int columnGap: Tokens.expressive ? 6 : 14
    readonly property int rowGap: Tokens.expressive ? 6 : 12
    readonly property bool hasMeeting: !!datePane.meeting
    readonly property bool hasActivities: activities.keys.length > 0
    readonly property bool resting: (media.dashboardIdle ?? !music.playing) && !music.interacting
    property bool fullCalendar: false
    readonly property int resizeTime: reducedMotion ? 0 : Math.round(Tokens.islandResize * 2.5)
    readonly property int fadeTime: reducedMotion ? 0 : Tokens.islandFade
    readonly property int extra: Math.max(0, Tokens.delta)
    // Match the viewport below the header. Only the target sizes drive the shell,
    // so a resize animation never feeds its intermediate height back to the window.
    readonly property int preferredWidth: fullCalendar ? 768 : 724 + (hasMeeting ? 32 : 0) + (hasActivities ? 12 : 0)
    readonly property int preferredHeight: Tokens.islandHeight + 24 + (fullCalendar
        ? calendarPage.height : mainHeight(hasMeeting, hasActivities, resting) + (hasActivities ? 84 : 0))
    function mainHeight(meeting: real, jobs: real, idle: real): real {
        const tall = 284 + 35 * meeting - 12 * jobs + extra * 8 + (narrow ? 268 + columnGap : 0);
        const small = week.height + dashboard.rowGap + appointment.height + (narrow ? week.height + dashboard.columnGap + meeting * (appointment.height + dashboard.rowGap) : 0);
        return tall + (small - tall) * idle;
    }
    property real meetingReveal: hasMeeting ? 1 : 0
    property real jobsReveal: hasActivities ? 1 : 0
    property real idleReveal: resting ? 1 : 0
    Behavior on idleReveal { NumberAnimation { duration: dashboard.resizeTime; easing.type: Easing.InOutSine } }
    Behavior on meetingReveal { NumberAnimation { duration: dashboard.resizeTime; easing.type: Easing.InOutSine } }
    Behavior on jobsReveal { NumberAnimation { duration: dashboard.resizeTime; easing.type: Easing.InOutSine } }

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
        readonly property real rowHeight: dashboard.mainHeight(dashboard.meetingReveal, dashboard.jobsReveal, dashboard.idleReveal)
        readonly property real expansion: 1 - dashboard.idleReveal
        width: dashboard.width
        height: rowHeight + dashboard.jobsReveal * 84
        enabled: !dashboard.fullCalendar
        opacity: dashboard.fullCalendar ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: dashboard.fadeTime } }

        MusicCard {
            id: music
            width: dashboard.narrow ? home.width : Math.round((home.width - dashboard.columnGap) * (0.52 - 0.08 * dashboard.meetingReveal))
            readonly property real fullHeight: dashboard.narrow ? 268 : dashboard.mainHeight(dashboard.meetingReveal, dashboard.jobsReveal, 0)
            // Leave room for the forecast to move across before filling the left column.
            expansion: dashboard.narrow ? home.expansion
                : home.expansion * (home.expansion + dashboard.idleReveal * dashboard.meetingReveal)
            height: week.height + (fullHeight - week.height) * expansion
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
            x: dashboard.narrow ? 0 : music.width + dashboard.columnGap
            y: dashboard.narrow ? music.height + dashboard.columnGap : 0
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
                y: week.height + dashboard.rowGap
                width: parent.width
                height: 86 + dashboard.extra * 3
                calendar: datePane
                opacity: dashboard.meetingReveal
                enabled: dashboard.hasMeeting
                // Do not fade the last meeting title through screen sharing.
                visible: !!dashboard.calendarService && opacity > 0
                onOpenDate: day => dashboard.showDate(day)
            }
        }
        WeatherCard {
            // The forecast retracts from the left as music grows. When the meeting
            // occupies the right column, reveal the new strip below it instead.
            readonly property real progress: dashboard.narrow ? 1 : home.expansion
            readonly property real meeting: dashboard.meetingReveal
            readonly property real slide: Math.min(1, progress * 2)
            readonly property real strip: Math.max(0, music.width - x) + context.width * Math.max(0, progress * 2 - 1)
            x: context.x * slide * slide * (3 - 2 * slide)
            y: context.y + appointment.y
                + (1 - meeting) * (music.fullHeight - week.height) * progress * (1 - progress)
                + meeting * (appointment.height + dashboard.rowGap) * slide
            width: dashboard.narrow ? home.width : (home.width - x) * (1 - meeting) + strip * meeting
            height: Math.max(0, home.rowHeight - y)
            opacity: Math.min(1, width / 100)
            enabled: width >= 100
            weather: dashboard.weather
            onClicked: dashboard.showWeather()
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
                text: Tr.t("common.back")
                implicitWidth: 34
                implicitHeight: 34
                contentItem: Glyph { kind: "back"; size: 18 }
                padding: 8
                onClicked: dashboard.back()
            }
            IslandLabel {
                Layout.fillWidth: true
                text: Tr.t("common.calendar")
                font.pixelSize: Tokens.subtitle
                font.weight: Font.DemiBold
                lineHeight: 1
            }
            IslandAction {
                objectName: "calendarToday"
                text: Tr.t("common.today")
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
            onRequestConnection: dashboard.connectCalendar()
            now: dashboard.now
        }
    }
}
