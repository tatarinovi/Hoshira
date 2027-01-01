pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../../design"
import "CalendarDays.js" as CalendarDays

Item {
    id: card
    required property CalendarPane calendar
    signal openDate(date day)
    // Keep the outgoing title and time until the dashboard's fade has finished.
    readonly property var current: calendar.meeting
    property var meeting: null
    onCurrentChanged: if (current || !visible) meeting = current
    onVisibleChanged: meeting = current
    readonly property string link: meeting?.event.link ?? ""
    readonly property int minutes: meeting ? Math.ceil((meeting.from - calendar.now.getTime()) / 60000) : 0
    readonly property string countdownText: minutes <= 0 ? Tr.t("meetingCard.now") : Tr.count("meetingCard.startsIn", minutes)
    implicitHeight: 86
    visible: !!current
    enabled: !!current

    IslandAction {
        id: details
        objectName: "calendarMeeting"
        anchors.fill: parent
        leftPadding: 16
        rightPadding: join.visible ? join.width + 24 : 16
        text: card.meeting?.event.title || Tr.t("common.withoutNames")
        Accessible.name: countdown.text + ", " + text + ", " + time.text
        onClicked: if (card.meeting) card.openDate(new Date(card.meeting.from))
        background: HoverFill {
            radius: Tokens.expressive ? Tokens.corner(14) : Tokens.radius
            targetColor: Tokens.expressive ? (details.hovered || details.visualFocus ? Tokens.surfaceHighest : Tokens.primaryContainer)
                : Qt.alpha(Tokens.accent, details.hovered || details.visualFocus ? 0.22 : 0.14)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 3; height: Math.max(0, parent.height - 30)
                color: Tokens.accent; radius: 2
            }
        }
        contentItem: ColumnLayout {
            spacing: 3
            Item { Layout.fillHeight: true }
            IslandLabel {
                id: countdown
                lineHeight: 1
                color: Tokens.accent
                font.pixelSize: Tokens.caption
                text: card.countdownText
            }
            IslandLabel {
                Layout.fillWidth: true
                lineHeight: 1
                font.pixelSize: Tokens.subtitle
                font.weight: Font.DemiBold
                text: details.text
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
            }
            IslandLabel {
                id: time
                lineHeight: 1
                font.pixelSize: Tokens.caption
                color: Tokens.muted
                text: card.meeting ? Qt.formatTime(new Date(card.meeting.from), "HH:mm")
                    + " – " + Qt.formatTime(new Date(card.meeting.until), "HH:mm") : ""
            }
            Item { Layout.fillHeight: true }
        }
    }
    IslandAction {
        id: join
        objectName: "calendarJoin"
        visible: CalendarDays.canJoin(card.link)
        anchors.right: parent.right
        anchors.rightMargin: 13
        anchors.verticalCenter: parent.verticalCenter
        text: Tr.t("common.signIn")
        onClicked: if (CalendarDays.canJoin(card.link)) Qt.openUrlExternally(card.link)
        contentItem: RowLayout {
            spacing: 5
            Glyph { kind: "shot_arrow"; size: 15; ink: Tokens.accentInk }
            IslandLabel { text: join.text; font.pixelSize: Tokens.label; color: Tokens.accentInk; lineHeight: 1 }
        }
        horizontalPadding: 12
        implicitWidth: contentItem.implicitWidth + 2 * horizontalPadding
        background: HoverFill {
            radius: Tokens.corner(Tokens.gap)
            targetColor: join.hovered || join.visualFocus ? Qt.tint(Tokens.accent, Qt.alpha(Tokens.accentInk, 0.12)) : Tokens.accent
        }
    }
}
