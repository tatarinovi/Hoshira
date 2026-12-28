// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Sorae on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import "CalendarDays.js" as CalendarDays

FocusScope {
    id: root
    property var service: null
    property date now: new Date()
    property date month: new Date(now.getFullYear(), now.getMonth(), 1)
    property date selectedDate: new Date(now.getFullYear(), now.getMonth(), now.getDate())
    readonly property color dayOffInk: Tokens.light ? "#a94450" : "#ffacb2"
    property bool details: false
    property real position: details ? 1 : 0
    readonly property var locale: Qt.locale("ru_RU")
    readonly property string monthTitle: {
        const name = locale.standaloneMonthName(month.getMonth())
        return name.charAt(0).toUpperCase() + name.slice(1)
    }
    // Parse the snapshot only once, not again for each cell on every tick.
    readonly property var periods: (service?.events ?? []).map(event => ({
        event,
        from: new Date(event.allDay ? event.start + "T00:00:00" : event.start).getTime(),
        until: new Date(event.allDay ? event.end + "T00:00:00" : event.end).getTime()
    }))
    readonly property var selectedEvents: eventsOn(selectedDate)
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
        backButton.forceActiveFocus(Qt.TabFocusReason)
    }
    function back() {
        if (!details) return false
        details = false
        const index = (month.getDay() + 6) % 7 + selectedDate.getDate() - 1
        const item = days.itemAt(index)
        if (item) item.forceActiveFocus(Qt.TabFocusReason)
        return true
    }
    function changeMonth(delta) { month = new Date(month.getFullYear(), month.getMonth() + delta, 1) }
    Behavior on position { NumberAnimation { duration: Tokens.reducedMotion ? 0 : Tokens.calendarMotion; easing.type: Easing.InOutCubic } }
    component Caption: IslandLabel { font.pixelSize: 12; color: Tokens.muted }
    component Heading: IslandLabel { font.family: Tokens.headingFont; font.pixelSize: 26 }
    component Action: IslandAction {}
    ColumnLayout {
        objectName: "calendarMonthPage"
        x: -root.position * root.width
        width: root.width; height: root.height
        enabled: !root.details
        visible: root.position < 1
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            Caption { text: "КАЛЕНДАРЬ"; font.letterSpacing: 2; Layout.fillWidth: true }
            Caption {
                visible: !!text
                text: root.service?.busy ? "Обновление…" : root.service?.error ? "Ошибка связи" : ""
                color: root.service?.error ? Tokens.warning : Tokens.muted
            }
            Caption { text: Qt.formatDate(root.month, "yyyy") }
        }
        RowLayout {
            Layout.fillWidth: true
            Heading { objectName: "calendarMonthTitle"; text: root.monthTitle; Layout.fillWidth: true }
            Action { contentItem: Glyph { kind:"back"; ink:Tokens.accent } Accessible.name: "Предыдущий месяц"; onClicked: root.changeMonth(-1) }
            Action { contentItem: Glyph { kind:"next"; ink:Tokens.accent } Accessible.name: "Следующий месяц"; onClicked: root.changeMonth(1) }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Tokens.muted, 0.4) }
        GridLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            columns: 7; rowSpacing: 3; columnSpacing: 2
            Repeater {
                model: ["пн", "вт", "ср", "чт", "пт", "сб", "вс"]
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
                    readonly property bool today: inMonth && date.toDateString() === root.now.toDateString()
                    readonly property bool past: date.getTime() < new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate()).getTime()
                    readonly property int eventCount: inMonth ? root.eventsOn(date).length : 0
                    Layout.fillWidth: true; Layout.fillHeight: true
                    implicitHeight: 30
                    enabled: inMonth
                    focusPolicy: Qt.StrongFocus
                    hoverEnabled: inMonth
                    Accessible.name: root.locale.toString(date, "d MMMM") + (dayOff ? ", выходной" : "") + ", событий: " + eventCount
                    onClicked: root.openDay(date)
                    background: Rectangle {
                        radius: Tokens.gap
                        color: day.today ? (day.dayOff ? root.dayOffInk : Tokens.accent) : day.inMonth && (day.hovered || day.visualFocus) ? Qt.alpha(Tokens.accent, 0.16) : "transparent"
                        border.width: day.inMonth && day.visualFocus ? 1 : 0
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
        x: (1 - root.position) * root.width
        width: root.width; height: root.height
        visible: root.position > 0
        enabled: root.details
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            Action {
                id: backButton
                objectName: "calendarBack"
                implicitWidth: 36
                Accessible.name: "Вернуться к месяцу"
                onClicked: root.back()
                contentItem: Glyph { kind: "back"; ink: Tokens.accent }
            }
            Heading { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: root.locale.toString(root.selectedDate, "d MMMM"); font.pixelSize: 20 }
        }
        Caption { text: root.locale.toString(root.selectedDate, "dddd") + " · событий: " + root.selectedEvents.length }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Tokens.muted, 0.4) }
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
                width: Math.max(0, agenda.width - 12)
                height: eventCard.implicitHeight + 8
                // Connected timeline spans the gaps between variable-height cards.
                Rectangle {
                    x: 3
                    y: entry.index === 0 ? 18 : 0
                    width: 1
                    height: Math.max(0, (entry.index === agenda.count - 1 ? 18 : entry.height) - y)
                    color: Qt.alpha(Tokens.accent, 0.3)
                }
                Rectangle { x: 0; y: 15; width: 7; height: 7; radius: 4; color: Tokens.accent }
                AbstractButton {
                    id: eventCard
                    objectName: "calendarEventSurface"
                    readonly property string link: entry.modelData.link || ""
                    readonly property bool actionable: !entry.past && /^https?:\/\//i.test(link)
                    x: 18
                    width: Math.max(0, entry.width - x)
                    implicitHeight: eventContent.implicitHeight + 16
                    height: implicitHeight
                    padding: 8
                    enabled: actionable
                    hoverEnabled: actionable
                    focusPolicy: actionable ? Qt.StrongFocus : Qt.NoFocus
                    Accessible.name: entry.modelData.title + (actionable ? ", открыть ссылку" : "")
                    onClicked: if (actionable) Qt.openUrlExternally(link)
                    background: IslandCard {
                        color: Qt.tint(Qt.alpha(Tokens.surface, eventCard.down && eventCard.actionable ? 0.65 : eventCard.hovered && eventCard.actionable ? 0.5 : 0.35), Qt.alpha(Tokens.accent, entry.current ? 0.08 : 0))
                        border.width: 1
                        border.color: eventCard.visualFocus ? Tokens.accent : entry.current ? Qt.alpha(Tokens.accent, 0.32) : Qt.alpha(Tokens.muted, eventCard.hovered && eventCard.actionable ? 0.4 : 0.16)
                        Behavior on color { ColorAnimation { duration: Tokens.reducedMotion ? 0 : Tokens.fade } }
                        Behavior on border.color { ColorAnimation { duration: Tokens.reducedMotion ? 0 : Tokens.fade } }
                    }
                    contentItem: ColumnLayout {
                        id: eventContent
                        spacing: 4
                        Caption {
                            Layout.fillWidth: true
                            text: entry.modelData.allDay ? "Весь день" : Qt.formatTime(new Date(entry.modelData.start), "HH:mm") + (entry.modelData.end !== entry.modelData.start ? " – " + Qt.formatTime(new Date(entry.modelData.end), "HH:mm") : "")
                        }
                        IslandLabel {
                            objectName: "calendarEventTitle"
                            Layout.fillWidth: true
                            text: entry.modelData.title
                            wrapMode: Text.Wrap
                            font.pixelSize: 13
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        hoverEnabled: true
                        cursorShape: eventCard.actionable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }
            }
            Caption { anchors.fill: parent; visible: !agenda.count; wrapMode: Text.Wrap; text: root.service && root.service.busy ? "Обновляем…" : root.service && root.service.error ? root.service.error : "На этот день событий нет" }
        }
        RowLayout {
            Layout.fillWidth: true
            Caption { objectName: "calendarSyncStatus"; Layout.fillWidth: true; text: root.service && root.service.error ? "Не удалось обновить" : root.service && root.service.busy ? "Обновляем…" : ""; elide: Text.ElideRight }
            Action { text: "↻"; Accessible.name: "Обновить календарь"; visible: !!root.service?.url; enabled: !root.service?.busy; onClicked: root.service.refresh() }
        }
    }
}
