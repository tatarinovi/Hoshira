// Adapted from Trendorin/yami v4.0.1 shell/src/widgets.rs calendar.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../island/CalendarDays.js" as CalendarDays

Item {
    id: month
    property color accent: Tokens.accent
    objectName: "monthDial"
    required property date now
    required property var calendarLocale
    readonly property color selectedInk: accent === Tokens.accent ? Tokens.accentInk
        : Tokens.brightness(accent) > 0.179 ? "#000000" : "#ffffff"
    readonly property int year: now.getFullYear()
    readonly property int number: now.getMonth()
    readonly property int today: now.getDate()
    readonly property int offset: (new Date(year, number, 1).getDay() + 6) % 7
    readonly property int days: new Date(year, number + 1, 0).getDate()
    readonly property int rows: Math.ceil((offset + days) / 7)
    readonly property real cellHeight: height / (rows + 2.25)
    readonly property real cellWidth: width / 7
    readonly property int labelSize: Math.max(9, Math.floor(Math.min(28, cellWidth * 0.55, cellHeight * 0.74)))

    component Label: Text {
        width: month.cellWidth; height: month.cellHeight
        font.family: Tokens.numberFont
        font.pixelSize: month.labelSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
    }
    Label {
        width: month.width; height: month.cellHeight * 1.25
        color: Tokens.text
        font.family: Tokens.headingFont
        font.weight: Font.DemiBold
        font.pixelSize: month.labelSize + 2
        horizontalAlignment: Text.AlignLeft
        leftPadding: month.cellWidth * 0.25
        text: CalendarDays.monthName(month.calendarLocale, new Date(month.year, month.number, 1)) + " " + month.year
    }
    Repeater {
        model: 7
        Label {
            required property int index
            x: index * month.cellWidth
            y: 1.25 * month.cellHeight
            color: index >= 5 ? Tokens.warning : Tokens.muted
            text: month.calendarLocale.dayName((index + 1) % 7, Locale.ShortFormat)
            font.family: Tokens.uiFont
        }
    }
    Repeater {
        model: month.days
        Rectangle {
            required property int index
            readonly property int cell: month.offset + index
            readonly property bool selected: index + 1 === month.today
            readonly property bool weekend: CalendarDays.isDayOff(new Date(month.year, month.number, index + 1))
            width: month.cellWidth - 2
            height: month.cellHeight - 1
            x: (cell % 7) * month.cellWidth + 1
            y: (2.25 + Math.floor(cell / 7)) * month.cellHeight
            color: selected ? month.accent : "transparent"
            radius: Math.min(Tokens.corner(6), height / 3)
            Label {
                anchors.centerIn: parent
                text: parent.index + 1
                color: parent.selected ? month.selectedInk : parent.weekend ? Tokens.warning : Tokens.text
            }
        }
    }
}
