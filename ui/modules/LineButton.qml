pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../design"
import "../settings"
import "../i18n/Tr.js" as Tr

AbstractButton {
    id: button
    property bool start: false
    required property bool active
    property string timeText: ""
    property date now
    readonly property string dateText: start ? "" : Qt.locale(Tr.localeName).toString(now,
        ({"short":"ddd, d MMMM", "weekday":"ddd, d MMM", "numeric":"dd.MM", "iso":"yyyy-MM-dd"})[Tokens.prefs.date_format] ?? "ddd, d MMMM")
    implicitWidth: start ? 44 : Math.ceil(label.implicitWidth) + 32
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: start ? Tr.t("zones.start") : Tr.t("common.calendar") + " " + timeText + " " + dateText
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Hint { showing: button.hovered; text: button.start ? Tr.t("zones.start") : Tr.t("common.calendar") }
    background: PanelState {
        anchors.fill: parent
        anchors.margins: 4
        control: button
        active: button.active
        classicColor: button.active ? Tokens.selected : button.hovered ? Tokens.hover : "transparent"
        classicFocus: 2
    }
    contentItem: Item {
        Loader {
            active: button.start
            anchors.centerIn: parent
            sourceComponent: HoshiraMark { width: 28; height: 23; background: Tokens.panel }
        }
        Text {
            id: label
            visible: !button.start
            anchors.centerIn: parent
            text: button.timeText + "   ·   " + button.dateText
            font.family: Tokens.uiFont
            font.pixelSize: 15 + Tokens.delta
            font.weight: Font.DemiBold
            font.features: ({"tnum":1})
            color: Tokens.expressive && button.active ? Tokens.primaryContainerInk : Tokens.text
            elide: Text.ElideRight
            width: Math.max(0, button.width - 16)
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
        }
    }
}
