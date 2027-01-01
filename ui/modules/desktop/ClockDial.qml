// Adapted from Trendorin/yami v4.0.1 shell/src/widgets.rs draw_clock.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

Item {
    id: dial
    required property var spec
    required property var clock
    required property var calendarLocale
    required property color ink
    required property color accent
    required property color muted
    required property color secondInk
    readonly property bool seconds: spec.show_seconds ?? clock.showSeconds
    readonly property bool alignLeft: spec.content_align === "left"
    readonly property bool alignRight: spec.content_align === "right"
    readonly property int align: alignLeft ? Text.AlignLeft : alignRight ? Text.AlignRight : Text.AlignHCenter
    readonly property bool digital: spec.face === "day" || spec.face === "digits" || spec.face === "outline"
    readonly property bool stacked: spec.face === "stack"
    readonly property bool analog: spec.face === "analog"
    readonly property date now: clock.date
    readonly property int hour: now.getHours()
    readonly property int minute: now.getMinutes()
    readonly property int second: seconds ? now.getSeconds() : 0
    readonly property string day: (spec.show_weekday ?? true) ? calendarLocale.toString(now, "dddd") : ""
    readonly property string dateLabel: (spec.show_date ?? true) ? calendarLocale.toString(now, "d MMMM") : ""
    readonly property bool caption: !digital && (!!day || !!dateLabel)
    readonly property int captionSize: Math.round(Math.min(26, Math.max(11, height / 10), width / 12))
    readonly property bool sideBySide: analog && caption && width > height + captionSize * 7
    readonly property real bodyWidth: sideBySide ? height
        : (alignLeft || alignRight) && (stacked || analog) ? Math.min(width, availableHeight * (stacked ? 1.24 : 1)) : width
    readonly property real availableHeight: height - (caption && !sideBySide ? captionSize * 1.6 : 0)
    readonly property bool dayHeadline: spec.face === "day"
    readonly property string digitalSubtitle: [dayHeadline ? "" : day, dateLabel].filter(Boolean).join(" · ")
    readonly property real lineHeight: captionSize * 1.45
    readonly property real digitalExtras: (dayHeadline && day ? lineHeight : 0)
        + (digitalSubtitle ? lineHeight : 0) + (seconds ? 10 : 0)
    readonly property real bodyHeight: stacked || analog ? availableHeight
        : Math.min(width * 0.45 + (digital ? digitalExtras : 14), availableHeight)
    readonly property real inset: (availableHeight - bodyHeight) / 2
    Accessible.role: Accessible.StaticText
    Accessible.name: [day, dateLabel, clock.formatTime(seconds)].filter(Boolean).join(" ")

    component Label: Text {
        color: dial.ink
        font.family: Tokens.numberFont
        font.weight: Font.DemiBold
        font.pixelSize: Math.max(10, height * 0.8)
        minimumPixelSize: 9
        fontSizeMode: Text.Fit
        horizontalAlignment: dial.stacked ? Text.AlignHCenter : dial.align
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
    }

    Label {
        visible: dial.caption
        x: dial.sideBySide && !dial.alignRight ? dial.bodyWidth + 6 : 0
        horizontalAlignment: dial.align
        y: dial.sideBySide ? 0 : dial.bodyHeight + dial.inset
        width: dial.sideBySide ? dial.width - dial.bodyWidth - 6 : dial.width
        height: dial.height - y - dial.inset
        font.pixelSize: dial.captionSize
        font.family: Tokens.uiFont
        color: dial.muted
        text: [dial.day, dial.dateLabel].filter(Boolean).join(dial.sideBySide ? "\n" : " · ")
    }
    Loader {
        x: dial.alignRight ? dial.width - width : 0
        y: dial.inset
        width: dial.bodyWidth
        height: dial.bodyHeight
        sourceComponent: dial.digital ? digitalFace : dial.analog ? hands : dial.stacked ? stack : scaleDial
    }
    Component {
        id: digitalFace
        Item {
            id: numbers
            objectName: dial.spec.face + "Dial"
            readonly property bool outlined: dial.spec.face === "outline"
            Label {
                id: heading
                objectName: "clockDayHeading"
                width: parent.width
                height: text ? dial.lineHeight : 0
                font.family: Tokens.uiFont
                font.pixelSize: dial.captionSize
                font.letterSpacing: dial.captionSize * 0.12
                text: dial.dayHeadline ? dial.day.toUpperCase() : ""
            }
            Label {
                objectName: "clockDigits"
                anchors.top: heading.bottom
                anchors.bottom: dateLine.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(1, parent.width - 4)
                text: dial.clock.formatTime(false)
                style: numbers.outlined ? Text.Outline : Text.Normal
                styleColor: dial.ink
                color: numbers.outlined ? Qt.alpha(dial.ink.hslLightness > 0.5 ? "black" : "white", 0.75) : dial.ink
            }
            Label {
                id: dateLine
                objectName: "clockDateLine"
                anchors.bottom: ticks.top
                width: parent.width
                height: text ? dial.lineHeight : 0
                font.family: Tokens.uiFont
                font.pixelSize: dial.captionSize
                color: dial.muted
                text: dial.digitalSubtitle
            }
            Row {
                id: ticks
                objectName: "clockSecondTicks"
                visible: dial.seconds
                height: visible ? 10 : 0
                x: dial.alignLeft ? 0 : (parent.width - width) * (dial.alignRight ? 1 : .5)
                anchors.bottom: parent.bottom
                spacing: 2
                Repeater {
                    model: dial.seconds ? 12 : 0
                    Rectangle {
                        required property int index
                        width: Math.max(1, Math.min(24, Math.floor((numbers.width - 22) / 12)))
                        y: 4
                        height: 4
                        radius: 2
                        color: index <= Math.floor(dial.second / 5) ? dial.accent : Qt.alpha(dial.muted, 0.3)
                    }
                }
            }
        }
    }
    Component {
        id: hands
        Item {
            id: circle
            objectName: "analogDial"
            readonly property real radius: Math.max(1, Math.min(width, height) / 2 - 2)
            Repeater {
                model: 12
                Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 30
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: circle.height / 2 - circle.radius
                        width: parent.index % 3 ? 2 : 3
                        height: parent.index % 3 ? 4 : 7
                        radius: width / 2
                        color: parent.index % 3 ? dial.muted : dial.accent
                    }
                }
            }
            component Hand: Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height / 2 - height
                transformOrigin: Item.Bottom
                radius: width / 2
                antialiasing: true
            }
            Hand {
                height: circle.radius * 0.52; width: 4; color: dial.ink
                rotation: (dial.hour % 12 + dial.minute / 60) * 30
            }
            Hand {
                height: circle.radius * 0.78; width: 3; color: dial.ink
                rotation: (dial.minute + dial.second / 60) * 6
            }
            Hand {
                objectName: "secondHand"
                visible: dial.seconds
                height: circle.radius * 0.85; width: 2; color: dial.secondInk
                rotation: dial.second * 6
            }
            Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 4; color: dial.accent }
        }
    }
    Component {
        id: stack
        Item {
            id: rows
            objectName: "stackDial"
            readonly property real rowHeight: height / 2
            readonly property int fontSize: Math.max(10, Math.min(rowHeight * 0.86, width * 0.48))
            Label {
                width: rows.width; height: rows.rowHeight
                font.pixelSize: rows.fontSize
                text: dial.clock.twelveHour ? String(dial.hour % 12 || 12) : Qt.formatTime(dial.now, "HH")
            }
            Label {
                y: rows.rowHeight
                width: rows.width; height: rows.rowHeight
                color: dial.accent
                font.pixelSize: rows.fontSize
                text: Qt.formatTime(dial.now, "mm")
            }
            Label {
                visible: !!dial.clock.twelveHour
                width: Math.min(rows.fontSize * 0.6, Math.max(0, (rows.width - rows.fontSize * 1.35) / 2))
                x: rows.width / 2 + rows.fontSize * 0.675
                height: rows.rowHeight
                font.pixelSize: rows.fontSize / 3
                text: Qt.formatTime(dial.now, "AP")
            }
            Label {
                visible: dial.seconds
                width: Math.min(rows.fontSize * 0.6, Math.max(0, (rows.width - rows.fontSize * 1.35) / 2))
                x: rows.width / 2 + rows.fontSize * 0.675; y: rows.rowHeight
                height: rows.rowHeight
                font.pixelSize: rows.fontSize / 3
                color: dial.muted
                text: Qt.formatTime(dial.now, "ss")
            }
        }
    }
    Component {
        id: scaleDial
        Item {
            id: scaleBody
            objectName: "arcDial"
            readonly property int current: Math.floor((dial.seconds ? dial.second : dial.minute) * 24 / 60)
            Label {
                width: parent.width; height: parent.height - 14
                text: dial.clock.formatTime(false)
            }
            Row {
                x: dial.alignLeft ? 0 : (parent.width - width) * (dial.alignRight ? 1 : .5)
                y: height < parent.height ? parent.height - 12 : 0
                spacing: 2
                Repeater {
                    model: 24
                    Rectangle {
                        required property int index
                        width: Math.max(1, Math.min(18, Math.floor((scaleBody.width - 46) / 24)))
                        height: index % 6 ? 4 : 6
                        y: index % 6 ? 1 : 0
                        color: index <= scaleBody.current ? dial.accent : Qt.alpha(dial.muted, 0.32)
                    }
                }
            }
        }
    }
}
