// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import "CalendarDays.js" as CalendarDays

FocusScope {
    id: root
    property var service: null
    signal requestConnection()
    readonly property bool disconnected: !!service && !service.url && !service.busy && !service.error && !periods.length
    readonly property string syncStatus: service?.busy ? Tr.t("calendarPane.refreshing") : service?.error || ""
    readonly property string emptyMessage: !service ? Tr.t("calendarPane.events")
        : disconnected ? Tr.t("calendarPane.calendarConnected") : syncStatus || Tr.t("calendarPane.dayNo")
    property date now: new Date()
    property date month: new Date(now.getFullYear(), now.getMonth(), 1)
    readonly property date today: new Date(now.getFullYear(), now.getMonth(), now.getDate())
    property date selectedDate: today
    property bool split: false
    readonly property real inset: split ? 14 : 0
    readonly property real pageWidth: split ? Math.max(0, (width - 14) / 2) : width
    readonly property color dayOffInk: Tokens.light ? "#a94450" : "#ffacb2"
    property bool details: false
    property real position: details ? 1 : 0
    readonly property var locale: Qt.locale(Tr.localeName)
    readonly property string monthTitle: CalendarDays.monthName(locale, month)
    // Parse the snapshot only once, not again for each cell on every tick.
    readonly property var periods: (service?.events ?? []).map(event => ({
        event,
        from: new Date(event.allDay ? event.start + "T00:00:00" : event.start).getTime(),
        until: new Date(event.allDay ? event.end + "T00:00:00" : event.end).getTime()
    }))
    readonly property var selectedEvents: eventsOn(selectedDate)
    readonly property var meeting: CalendarDays.meetingAt(periods, now.getTime(), Tokens.prefs.island?.meeting_minutes ?? 10)
    clip: true
    function eventsOn(date) {
        const start = new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime()
        const end = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 1).getTime()
        return periods.filter(p => p.from < end && (p.until > start || (p.from === p.until && p.from >= start))).map(p => p.event)
    }
    function isPast(event) {
        const end = new Date(event.allDay ? event.end + "T00:00:00" : event.end).getTime()
        return Number.isFinite(end) && end <= now.getTime()
    }
    function isCurrent(event) {
        if (event.allDay) return false
        const start = new Date(event.start).getTime()
        const end = new Date(event.end).getTime()
        return start <= now.getTime() && now.getTime() < end
    }
    function openDay(date) {
        selectedDate = date
        details = true
        if (!split) backButton.forceActiveFocus(Qt.TabFocusReason)
    }
    function selectDay(day: date): void {
        month = new Date(day.getFullYear(), day.getMonth(), 1)
        openDay(day)
    }
    function back() {
        if (!details) return false
        details = false
        const index = (month.getDay() + 6) % 7 + selectedDate.getDate() - 1
        const item = days.itemAt(index)
        if (item) item.forceActiveFocus(Qt.TabFocusReason)
        return true
    }
    function changeMonth(delta) {
        month = new Date(month.getFullYear(), month.getMonth() + delta, 1)
        if (split)
            selectedDate = month.getMonth() === today.getMonth() && month.getFullYear() === today.getFullYear() ? today : month
    }
    Behavior on position { NumberAnimation { duration: Tokens.reducedMotion ? 0 : Tokens.calendarMotion; easing.type: Easing.InOutCubic } }
    component Caption: IslandLabel { font.pixelSize: 12; color: Tokens.muted }
    component Heading: IslandLabel {
        font.family: Tokens.headingFont; font.pixelSize: 26
        font.weight: root.split ? Font.DemiBold : Font.Medium
        lineHeight: 1
    }
    component Action: IslandAction {}
    IslandCard { visible: root.split; width: root.pageWidth; height: root.height; color: Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.text, 0.055) }
    IslandCard { visible: root.split; x: root.width - width; width: root.pageWidth; height: root.height; color: Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.text, 0.055) }
    ColumnLayout {
        objectName: "calendarMonthPage"
        x: root.split ? root.inset : -root.position * root.width
        y: root.inset
        width: Math.max(0, root.pageWidth - 2 * root.inset)
        height: Math.max(0, root.height - 2 * root.inset)
        enabled: root.split || !root.details
        visible: root.split || root.position < 1
        spacing: root.split ? 6 : 10
        RowLayout {
            Layout.fillWidth: true
            visible: !root.split
            Caption { text: Tr.t("calendarPane.calendar"); font.letterSpacing: 2; Layout.fillWidth: true }
            Caption {
                visible: !!text
                text: root.service?.busy ? Tr.t("common.updating") : root.service?.error ? Tr.t("common.errorConnection") : ""
                color: root.service?.error ? Tokens.warning : Tokens.muted
            }
            Caption { text: Qt.formatDate(root.month, "yyyy") }
        }
        RowLayout {
            Layout.fillWidth: true
            Heading {
                objectName: "calendarMonthTitle"
                text: root.monthTitle + (root.split ? Qt.formatDate(root.month, " yyyy") : "")
                font.pixelSize: root.split ? Tokens.title : 26
                Layout.fillWidth: true
            }
            Action { padding: 9; implicitWidth: 36; contentItem: Glyph { kind:"back" } Accessible.name: Tr.t("calendarPane.previous"); onClicked: root.changeMonth(-1) }
            Action { padding: 9; implicitWidth: 36; contentItem: Glyph { kind:"next" } Accessible.name: Tr.t("calendarPane.next"); onClicked: root.changeMonth(1) }
        }
        Rectangle { visible: !root.split; Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Tokens.muted, 0.4) }
        GridLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            columns: 7; rowSpacing: 3; columnSpacing: 2
            Repeater {
                model: [Tr.t("common.monday"), Tr.t("common.tuesday"), Tr.t("common.wednesday"), Tr.t("common.thursday"), Tr.t("common.friday"), Tr.t("common.saturday"), Tr.t("common.sunday")]
                Caption {
                    required property int index
                    required property string modelData
                    text: modelData
                    color: index >= 5 ? root.dayOffInk : Tokens.muted
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                }
            }
            Repeater {
                id: days
                readonly property int offset: (root.month.getDay() + 6) % 7
                readonly property int length: new Date(root.month.getFullYear(), root.month.getMonth() + 1, 0).getDate()
                model: 7 * Math.ceil((offset + length) / 7)
                delegate: AbstractButton {
                    id: day
                    HoverHandler { enabled: day.enabled; cursorShape: Qt.PointingHandCursor }
                    required property int index
                    readonly property int number: index - days.offset + 1
                    readonly property bool inMonth: number > 0 && number <= days.length
                    readonly property date date: new Date(root.month.getFullYear(), root.month.getMonth(), number)
                    readonly property bool dayOff: inMonth && CalendarDays.isDayOff(date)
                    readonly property bool today: inMonth && date.getTime() === root.today.getTime()
                    readonly property bool selected: inMonth && root.split && date.toDateString() === root.selectedDate.toDateString()
                    readonly property bool past: date.getTime() < root.today.getTime()
                    readonly property int eventCount: inMonth ? root.eventsOn(date).length : 0
                    Layout.fillWidth: true; Layout.fillHeight: true
                    implicitHeight: 30
                    enabled: inMonth
                    focusPolicy: Qt.StrongFocus
                    hoverEnabled: inMonth
                    Accessible.name: root.locale.toString(date, "d MMMM") + (dayOff ? Tr.t("calendarPane.accessibleName") : "") + Tr.t("common.eventCountSuffix") + eventCount
                    onClicked: root.openDay(date)
                    background: Rectangle {
                        radius: Tokens.corner(Tokens.gap)
                        color: day.today ? (day.dayOff ? root.dayOffInk : Tokens.accent) : day.selected || day.inMonth && (day.hovered || day.visualFocus) ? Qt.alpha(Tokens.accent, 0.16) : "transparent"
                        border.width: day.selected && !day.today || day.inMonth && day.visualFocus ? 1 : 0
                        border.color: Tokens.accent
                    }
                    contentItem: Item {
                        IslandLabel {
                            anchors.centerIn: parent
                            text: day.inMonth ? day.number : ""
                            font.pixelSize: 14
                            color: day.today ? (day.dayOff ? (Tokens.light ? "white" : "#281016") : Tokens.accentInk) : day.dayOff ? root.dayOffInk : Tokens.text
                        }
                        Flow {
                            objectName: "calendarEventDots" + day.index
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            width: Math.max(0, Math.min(parent.width, day.eventCount * 6 - 2))
                            height: childrenRect.height
                            spacing: 2
                            visible: day.eventCount > 0
                            opacity: day.past ? 0.45 : 1
                            Repeater {
                                model: Math.min(day.eventCount, Math.max(1, Math.floor(day.width / 6)))
                                Rectangle {
                                    width: 4; height: 4; radius: 2
                                    color: day.today ? Tokens.accentInk : Tokens.accent
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    ColumnLayout {
        objectName: "calendarAgendaPage"
        x: root.split ? root.width - root.pageWidth + root.inset : (1 - root.position) * root.width
        y: root.inset
        width: Math.max(0, root.pageWidth - 2 * root.inset)
        height: Math.max(0, root.height - 2 * root.inset)
        visible: root.split || root.position > 0
        enabled: root.split || root.details
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            Action {
                id: backButton
                objectName: "calendarBack"
                visible: !root.split
                implicitWidth: 36
                Accessible.name: Tr.t("calendarPane.return")
                onClicked: root.back()
                contentItem: Glyph { kind: "back"; ink: Tokens.accent }
            }
            Heading {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: root.split ? Text.AlignLeft : Text.AlignRight
                text: root.split && root.selectedDate.toDateString() === root.today.toDateString()
                    ? Tr.t("common.today") : root.locale.toString(root.selectedDate, "d MMMM")
                font.pixelSize: root.split ? Tokens.title : 20
            }
        }
        Caption {
            text: root.split ? root.locale.toString(root.selectedDate, "dddd, d MMMM")
                : root.locale.toString(root.selectedDate, "dddd") + (root.selectedEvents.length ? Tr.t("calendarPane.eventsSuffix") + root.selectedEvents.length : "")
        }
        Rectangle { visible: !root.split; Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Tokens.muted, 0.4) }
        ListView {
            id: agenda
            objectName: "calendarAgenda"
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 0
            model: root.selectedEvents
            ScrollBar.vertical: ScrollBar {}
            delegate: Item {
                id: entry
                required property var modelData
                required property int index
                readonly property bool past: root.isPast(modelData)
                readonly property bool current: root.isCurrent(modelData)
                opacity: past ? 0.45 : 1
                objectName: "calendarEventCard" + index
                width: Math.max(0, agenda.width - (root.split ? 0 : 12))
                height: eventCard.implicitHeight + 4
                // Connected timeline spans the gaps between variable-height cards.
                Rectangle {
                    visible: !root.split
                    x: 3
                    y: entry.index === 0 ? 18 : 0
                    width: 1
                    height: Math.max(0, (entry.index === agenda.count - 1 ? 18 : entry.height) - y)
                    color: Qt.alpha(Tokens.accent, 0.3)
                }
                Rectangle { visible: !root.split; x: 0; y: 15; width: 7; height: 7; radius: 4; color: Tokens.accent }
                AbstractButton {
                    id: eventCard
                    objectName: "calendarEventSurface"
                    readonly property string link: entry.modelData.link || ""
                    readonly property bool actionable: !entry.past && CalendarDays.canJoin(link)
                    x: root.split ? 0 : 18
                    width: Math.max(0, entry.width - x)
                    implicitHeight: Math.max(34, eventContent.implicitHeight + 2 * verticalPadding)
                    height: implicitHeight
                    verticalPadding: 6
                    horizontalPadding: 10
                    enabled: actionable
                    hoverEnabled: actionable
                    focusPolicy: actionable ? Qt.StrongFocus : Qt.NoFocus
                    Accessible.name: timeLabel.text + ", " + entry.modelData.title + (actionable ? Tr.t("calendarPane.openLink") : "")
                    onClicked: if (actionable) Qt.openUrlExternally(link)
                    Hint { showing: eventCard.hovered && eventCard.actionable; text: Tr.t("calendarPane.login") }
                    background: IslandCard {
                        radius: Tokens.corner(Tokens.gap)
                        color: Qt.alpha(entry.current || eventCard.hovered ? Tokens.accent : Tokens.text,
                            entry.current || eventCard.hovered ? 0.15 : 0.065)
                        border.width: root.split && !eventCard.visualFocus ? 0 : 1
                        border.color: eventCard.visualFocus ? Tokens.accent : entry.current ? Qt.alpha(Tokens.accent, 0.32) : Qt.alpha(Tokens.muted, eventCard.hovered && eventCard.actionable ? 0.4 : 0.16)
                        Behavior on color { ColorAnimation { duration: Tokens.reducedMotion ? 0 : Tokens.fade } }
                        Behavior on border.color { ColorAnimation { duration: Tokens.reducedMotion ? 0 : Tokens.fade } }
                    }
                    contentItem: RowLayout {
                        id: eventContent
                        spacing: 10
                        Caption {
                            id: timeLabel
                            Layout.minimumWidth: Math.ceil(timeWidth.advanceWidth)
                            font.family: Tokens.numberFont
                            font.pixelSize: Tokens.caption
                            font.features: { "tnum": 1 }
                            lineHeight: 1
                            wrapMode: Text.NoWrap
                            text: entry.modelData.allDay ? Tr.t("calendarPane.day") : Qt.formatTime(new Date(entry.modelData.start), "HH:mm") + (entry.modelData.end !== entry.modelData.start ? " – " + Qt.formatTime(new Date(entry.modelData.end), "HH:mm") : "")
                            color: entry.current || eventCard.actionable ? Tokens.accent : Tokens.muted
                            TextMetrics { id: timeWidth; font: timeLabel.font; text: "00:00 – 00:00" }
                        }
                        IslandLabel {
                            objectName: "calendarEventTitle"
                            Layout.fillWidth: true
                            text: entry.modelData.title
                            wrapMode: Text.Wrap
                            lineHeight: 1.05
                            font.pixelSize: Tokens.label
                            font.weight: entry.current ? Font.DemiBold : Font.Medium
                        }
                        Glyph { visible: eventCard.actionable; kind: "shot_arrow"; size: 15; ink: Tokens.accent }
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        hoverEnabled: true
                        cursorShape: eventCard.actionable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }
            }
            Caption {
                anchors.fill: parent
                visible: !agenda.count
                wrapMode: Text.Wrap
                text: root.emptyMessage
                color: root.service?.error ? Tokens.warning : Tokens.muted
            }
        }
        Action {
            objectName: "calendarConnect"
            visible: root.disconnected
            text: Tr.t("calendarPane.connectCaldav")
            onClicked: root.requestConnection()
        }
        RowLayout {
            Layout.fillWidth: true
            visible: !!root.service?.url
            Caption {
                objectName: "calendarSyncStatus"
                Layout.fillWidth: true
                text: agenda.count && root.syncStatus ? root.syncStatus
                    : root.service?.updated && !root.syncStatus ? Tr.t("calendarPane.updated") + root.service.updated : ""
                color: root.service?.error ? Tokens.warning : Tokens.muted
                maximumLineCount: 2
                wrapMode: Text.Wrap
                elide: Text.ElideRight
            }
            Action {
                visible: !root.service?.error
                implicitWidth: 36
                padding: 9
                contentItem: Glyph { kind: "reset"; muted: true }
                Accessible.name: Tr.t("calendarPane.refreshCalendar")
                enabled: !root.service?.busy
                onClicked: root.service.refresh()
            }
            Action {
                objectName: "calendarRetry"
                visible: !!root.service?.error && !root.service?.busy
                text: Tr.t("common.retry")
                onClicked: root.service.refresh()
            }
        }
    }
}
