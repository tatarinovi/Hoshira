pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import "../../i18n/Tr.js" as Tr
import "CalendarDays.js" as CalendarDays

FocusScope {
    id: root
    required property date now
    required property var calendarService
    signal dismiss()
    signal calendarRequested()
    implicitWidth: 380 + Math.max(0, Tokens.delta) * 14
    implicitHeight: 390 + Math.max(0, Tokens.delta) * 9
    readonly property var locale: Qt.locale(Tr.localeName)
    readonly property date today: new Date(now.getFullYear(), now.getMonth(), now.getDate())
    property date selectedDate: today
    readonly property date month: new Date(selectedDate.getFullYear(), selectedDate.getMonth(), 1)
    readonly property bool todaySelected: selectedDate.getTime() === today.getTime()
    readonly property int offset: (month.getDay() + 6) % 7
    readonly property int weeks: Math.ceil((offset + new Date(month.getFullYear(), month.getMonth()+1, 0).getDate()) / 7)
    readonly property var periods: CalendarDays.periods(calendarService?.events ?? [])
    readonly property var selectedEvents: CalendarDays.eventsOn(periods, selectedDate)
    readonly property color holiday: Tokens.light ? "#a94450" : "#ffacb2"

    function prepare(): void {
        selectedDate = Qt.binding(() => root.today);
        agenda.positionViewAtBeginning();
        grid.forceActiveFocus(Qt.PopupFocusReason);
    }
    function select(day: date): void {
        selectedDate = day;
        agenda.positionViewAtBeginning();
    }
    function shift(delta: int): void {
        select(new Date(month.getFullYear(), month.getMonth(), selectedDate.getDate() + delta));
    }
    function changeMonth(delta: int): void {
        const first = new Date(month.getFullYear(), month.getMonth()+delta, 1);
        select(first.getFullYear() === today.getFullYear() && first.getMonth() === today.getMonth() ? today : first);
    }

    component IconAction: IslandAction {
        id: button
        required property string symbol
        implicitWidth: 36
        padding: 9
        contentItem: Glyph { kind: button.symbol }
        Hint { showing: button.hovered; text: button.Accessible.name }
        background: HoverFill {
            radius: Tokens.corner(Tokens.expressive ? 18 : 10)
            targetColor: button.hovered || button.visualFocus ? Tokens.hover : "transparent"
            border.width: button.visualFocus ? 1 : 0
            border.color: Tokens.focusRing
        }
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            IslandLabel {
                text: CalendarDays.monthName(root.locale, root.month)
                font.family: Tokens.headingFont
                font.pixelSize: Tokens.title
                font.weight: Font.DemiBold
                wrapMode: Text.NoWrap
            }
            IslandLabel {
                Layout.fillWidth: true
                color: Tokens.muted
                font.pixelSize: Tokens.subtitle
                text: root.month.getFullYear()
            }
            IconAction {
                visible: !root.todaySelected
                symbol: "calendar"
                Accessible.name: Tr.t("common.today")
                onClicked: root.prepare()
            }
            IconAction {
                objectName: "lineCalendarPrevious"
                symbol: "back"
                Accessible.name: Tr.t("calendarPane.previous")
                onClicked: root.changeMonth(-1)
            }
            IconAction {
                objectName: "lineCalendarNext"
                symbol: "next"
                Accessible.name: Tr.t("calendarPane.next")
                onClicked: root.changeMonth(1)
            }
        }
        Row {
            Layout.fillWidth: true
            Repeater {
                model: [Tr.t("common.monday"), Tr.t("common.tuesday"), Tr.t("common.wednesday"), Tr.t("common.thursday"), Tr.t("common.friday"), Tr.t("common.saturday"), Tr.t("common.sunday")]
                IslandLabel {
                    required property int index
                    required property string modelData
                    width: parent.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: index >= 5 ? root.holiday : Tokens.muted
                    font.pixelSize: Tokens.caption
                }
            }
        }
        Grid {
            id: grid
            columns: 7
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: root.weeks * 36
            Layout.minimumHeight: root.weeks * 25
            activeFocusOnTab: true
            Keys.onLeftPressed: root.shift(-1)
            Keys.onRightPressed: root.shift(1)
            Keys.onUpPressed: root.shift(-7)
            Keys.onDownPressed: root.shift(7)
            Keys.onPressed: event => {
                if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)
                    root.changeMonth(event.key === Qt.Key_PageUp ? -1 : 1);
                else if (event.key === Qt.Key_Home) root.prepare();
                else return;
                event.accepted = true;
            }
            Repeater {
                model: root.weeks * 7
                AbstractButton {
                    id: day
                    required property int index
                    objectName: "lineCalendarDay" + index
                    readonly property date date: new Date(root.month.getFullYear(), root.month.getMonth(), index - root.offset + 1)
                    readonly property bool selected: date.getTime() === root.selectedDate.getTime()
                    readonly property bool today: date.getTime() === root.today.getTime()
                    readonly property int count: CalendarDays.eventsOn(root.periods, date).length
                    width: grid.width / 7
                    height: grid.height / root.weeks
                    focusPolicy: Qt.NoFocus
                    hoverEnabled: true
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    Accessible.name: root.locale.toString(date, "dddd, d MMMM") + Tr.t("common.eventCountSuffix") + count
                    Accessible.selected: selected
                    onClicked: root.select(date)
                    background: Item {
                        HoverFill {
                            anchors.centerIn: parent
                            width: Math.min(day.width, day.height - 2, 32 + Tokens.delta)
                            height: width
                            radius: Tokens.corner(width / 2)
                            targetColor: day.selected ? Tokens.accent : day.hovered ? Tokens.hover : "transparent"
                            border.width: day.today && !day.selected ? 1 : 0
                            border.color: Tokens.accent
                        }
                    }
                    contentItem: Item {
                        IslandLabel {
                            anchors.centerIn: parent
                            font.family: Tokens.numberFont
                            font.pixelSize: Tokens.body
                            lineHeight: 1
                            text: day.date.getDate()
                            color: day.selected ? Tokens.accentInk
                                : day.date.getMonth() !== root.month.getMonth() ? Qt.alpha(Tokens.muted, .55)
                                : CalendarDays.isDayOff(day.date) ? root.holiday : Tokens.text
                        }
                        Rectangle {
                            visible: day.count > 0
                            width: 3; height: 3; radius: 1.5
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: Math.min(day.height / 2 - 4, 11 + Tokens.delta / 2)
                            color: day.selected ? Tokens.accentInk : Tokens.accent
                        }
                    }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Tokens.text, .14) }
        RowLayout {
            Layout.fillWidth: true
            IslandLabel {
                Layout.fillWidth: true
                text: root.todaySelected ? Tr.t("common.today") : root.locale.toString(root.selectedDate, "d MMMM")
                font.pixelSize: Tokens.subtitle
                font.weight: Font.DemiBold
            }
            IslandLabel {
                visible: !!text
                color: root.calendarService?.error ? Tokens.warning : Tokens.muted
                font.pixelSize: Tokens.caption
                text: root.calendarService?.busy ? Tr.t("common.updating") : root.calendarService?.error ? Tr.t("common.errorConnection") : ""
            }
            IconAction {
                visible: !!root.calendarService?.url
                enabled: !root.calendarService?.busy
                symbol: "reset"
                Accessible.name: Tr.t("calendarPane.refreshCalendar")
                onClicked: root.calendarService.refresh()
            }
        }
        ListView {
            id: agenda
            objectName: "lineCalendarAgenda"
            Layout.fillWidth: true
            Layout.preferredHeight: (54 + Tokens.delta) * Math.max(1, Math.min(2, count))
            Layout.fillHeight: true
            Layout.minimumHeight: 50
            clip: true
            spacing: 4
            model: root.selectedEvents
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            delegate: AbstractButton {
                id: entry
                required property var modelData
                readonly property bool current: CalendarDays.isCurrent(modelData, root.now)
                readonly property bool past: CalendarDays.isPast(modelData, root.now)
                readonly property bool actionable: !past && CalendarDays.canJoin(modelData.link)
                width: agenda.width - (agenda.contentHeight > agenda.height ? 10 : 0)
                height: Math.min(54 + Tokens.delta, agenda.height)
                opacity: past ? .56 : 1
                padding: 12
                hoverEnabled: true
                focusPolicy: actionable ? Qt.StrongFocus : Qt.NoFocus
                Accessible.name: time.text + ", " + modelData.title + (actionable ? Tr.t("calendarPane.openLink") : "")
                HoverHandler { enabled: entry.actionable; cursorShape: Qt.PointingHandCursor }
                Hint { showing: entry.hovered; text: entry.modelData.title }
                onClicked: if (actionable && Qt.openUrlExternally(modelData.link)) root.dismiss()
                background: HoverFill {
                    radius: Tokens.radius
                    targetColor: Qt.alpha(Tokens.accent, entry.current || entry.hovered && entry.actionable ? .2 : .10)
                    border.width: entry.visualFocus ? 1 : 0
                    border.color: Tokens.accent
                }
                contentItem: RowLayout {
                    spacing: 12
                    Rectangle { implicitWidth: 3; Layout.fillHeight: true; radius: 1.5; color: Tokens.accent }
                    IslandLabel {
                        id: time
                        color: Tokens.accent
                        font.family: Tokens.numberFont
                        text: entry.modelData.allDay ? Tr.t("calendarPane.day") : Qt.formatTime(new Date(entry.modelData.start), "HH:mm")
                    }
                    IslandLabel {
                        Layout.fillWidth: true
                        text: entry.modelData.title
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }
                    Glyph { visible: entry.actionable; kind: "shot_arrow"; size: 16; ink: Tokens.accent }
                }
            }
            IslandAction {
                visible: !!root.calendarService && !root.calendarService.url && !agenda.count
                anchors.centerIn: parent
                text: Tr.t("calendarPane.connectCaldav")
                onClicked: root.calendarRequested()
            }
            IslandLabel {
                anchors.centerIn: parent
                visible: !agenda.count && (!root.calendarService || !!root.calendarService.url)
                text: !root.calendarService ? Tr.t("calendarPane.events") : root.calendarService.busy ? Tr.t("calendarPane.refreshing")
                    : root.calendarService.error || Tr.t("calendarPane.dayNo")
                color: root.calendarService?.error ? Tokens.warning : Tokens.muted
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                maximumLineCount: 2
            }
        }
    }
}
