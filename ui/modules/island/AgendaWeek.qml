pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import "CalendarDays.js" as CalendarDays

Item {
    id: week
    required property CalendarPane calendar
    signal openDate(date day)
    property int offset: 0
    readonly property date anchorDay: {
        const today = calendar.today;
        return new Date(today.getFullYear(), today.getMonth(), today.getDate() + 7 * offset);
    }
    implicitHeight: 105

    Rectangle {
        anchors.fill: parent
        visible: Tokens.expressive
        color: Tokens.secondaryContainer
        radius: Tokens.corner(22)
        topLeftRadius: Tokens.corner(9)
        bottomLeftRadius: topLeftRadius
        bottomRightRadius: topLeftRadius
    }
    RowLayout {
        width: parent.width
        spacing: 6
        IslandAction {
            id: title
            objectName: "calendarWeekTitle"
            text: CalendarDays.monthName(week.calendar.locale, week.anchorDay)
            Accessible.name: Tr.t("agendaWeek.openCalendar") + text
            onClicked: week.openDate(week.anchorDay)
            contentItem: Row {
                leftPadding: 8
                spacing: 8
                IslandLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Tokens.expressive ? Tokens.secondaryContainerInk : Tokens.text
                    font.family: Tokens.headingFont
                    font.pixelSize: Tokens.title
                    font.weight: Font.DemiBold
                    lineHeight: 1
                    text: title.text
                }
                Glyph { anchors.verticalCenter: parent.verticalCenter; kind: "shot_arrow"; size: 15; muted: true }
            }
            background: HoverFill {
                radius: Tokens.expressive ? Tokens.corner(16) : Tokens.corner(Tokens.gap)
                targetColor: title.hovered || title.visualFocus ? Tokens.hover : "transparent"
            }
        }
        IslandLabel {
            Layout.fillWidth: true
            color: Tokens.warning
            font.pixelSize: Tokens.caption
            text: week.calendar.service?.error ? Tr.t("common.errorConnection") : ""
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }
        Repeater {
            model: 2
            IslandAction {
                id: arrow
                required property int index
                objectName: index ? "calendarWeekNext" : "calendarWeekBack"
                Accessible.name: index ? Tr.t("agendaWeek.nextWeek") : Tr.t("agendaWeek.previousWeek")
                onClicked: week.offset += index ? 1 : -1
                implicitWidth: 36
                padding: 9
                contentItem: Glyph { kind: arrow.index ? "next" : "back" }
                background: HoverFill {
                    radius: Tokens.expressive ? Tokens.corner(16) : Tokens.corner(Tokens.gap)
                    targetColor: arrow.hovered || arrow.visualFocus ? Tokens.hover : "transparent"
                }
            }
        }
    }

    Row {
        anchors.bottom: parent.bottom
        width: parent.width
        Repeater {
            model: [Tr.t("common.monday"), Tr.t("common.tuesday"), Tr.t("common.wednesday"), Tr.t("common.thursday"), Tr.t("common.friday"), Tr.t("common.saturday"), Tr.t("common.sunday")]
            AbstractButton {
                id: day
                required property int index
                required property string modelData
                readonly property date date: {
                    const d = week.anchorDay;
                    return new Date(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7 + index);
                }
                readonly property bool dayOff: CalendarDays.isDayOff(date)
                readonly property bool today: date.getTime() === week.calendar.today.getTime()
                readonly property int events: week.calendar.eventsOn(date).length
                objectName: "calendarWeekDay" + index
                width: week.width / 7
                height: 60
                hoverEnabled: true
                focusPolicy: Qt.StrongFocus
                Accessible.name: week.calendar.locale.toString(date, "dddd, d MMMM") + Tr.t("common.eventCountSuffix") + events
                onClicked: week.openDate(date)
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                contentItem: Item {
                    IslandLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: day.modelData
                        font.pixelSize: Tokens.caption
                        color: day.index >= 5 ? week.calendar.dayOffInk : Tokens.muted
                    }
                    HoverFill {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        width: Math.min(day.width - 2, 32)
                        height: 31
                        radius: Tokens.expressive ? Tokens.corner(16) : Tokens.corner(Tokens.gap)
                        targetColor: day.today ? (day.dayOff ? week.calendar.dayOffInk : Tokens.accent)
                            : day.hovered || day.visualFocus ? Tokens.hover : "transparent"
                        border.width: day.visualFocus ? 1 : 0
                        border.color: Tokens.accent
                        IslandLabel {
                            anchors.centerIn: parent
                            lineHeight: 1
                            font.family: Tokens.numberFont
                            font.pixelSize: Tokens.body
                            text: day.date.getDate()
                            color: day.today ? (day.dayOff ? (Tokens.light ? "white" : "#281016") : Tokens.accentInk)
                                : day.dayOff ? week.calendar.dayOffInk : Tokens.expressive ? Tokens.secondaryContainerInk : Tokens.text
                        }
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: 4; height: 4; radius: 2
                        visible: day.events > 0
                        color: Tokens.accent
                    }
                }
            }
        }
    }
}
