pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../design"
import "../../services"
import "../../i18n/Tr.js" as Tr
import ".." as Panels

AbstractButton {
    id: button
    required property WeatherService weather
    required property bool active
    readonly property bool ready: Number.isFinite(weather.temperature)
    readonly property color ink: active && Tokens.expressive ? Tokens.primaryContainerInk : Tokens.text
    implicitWidth: 76
    implicitHeight: Tokens.lineHeight
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: !weather.city ? Tr.t("common.chooseCity")
        : [weather.place, ready ? weather.temperature + "°" : "", ready ? weather.summary
            : weather.issue || Tr.t("weatherPane.loadingForecast")].filter(Boolean).join(" · ")
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Hint { showing: button.hovered; text: button.Accessible.name }
    background: Panels.PanelState {
        anchors.fill: parent
        anchors.margins: 4
        control: button
        active: button.active
        classicColor: button.active ? Tokens.selected : button.hovered ? Tokens.hover : "transparent"
        classicFocus: 2
    }
    contentItem: Item {
        Row {
            anchors.centerIn: parent
            spacing: 5
            WeatherMark {
                width: 20
                height: 20
                anchors.verticalCenter: parent.verticalCenter
                code: button.ready ? button.weather.code : 3
                night: button.weather.phase === "night"
                ink: button.ink
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: button.ready ? button.weather.temperature + "°" : "—"
                visible: button.width >= implicitWidth + 38
                font.family: Tokens.numberFont
                font.pixelSize: 15 + Tokens.delta
                font.weight: Font.DemiBold
                font.features: ({"tnum":1})
                color: button.ink
            }
        }
    }
}
