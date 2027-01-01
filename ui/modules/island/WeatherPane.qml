pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../services"

ColumnLayout {
    id: pane
    required property WeatherService weather
    signal back()
    signal chooseCity()
    property bool weekly: false
    property int offset: 0
    readonly property bool ready: weather.temperature !== null
    readonly property bool hourly: !weekly && weather.hours.length > 0
    readonly property int count: width < 450 ? 4 : 6
    readonly property var rows: weather.hours.slice(offset,offset+count)
    readonly property bool narrow: width < 485
    onCountChanged: offset = 0
    Connections {
        target: pane.weather
        function onForecastChanged() { pane.offset = 0; }
    }
    spacing: 6
    RowLayout {
        Layout.fillWidth: true
        ActionButton { leadingGlyph: "back"; text: Tr.t("common.back"); onClicked: pane.back() }
        IslandLabel {
            Layout.fillWidth: true
            text: pane.weather.place || Tr.t("common.weather")
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Tokens.body
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }
        ActionButton {
            text: pane.weather.loading ? Tr.t("common.loading") : Tr.t("common.refresh")
            visible: !!pane.weather.city
            enabled: !pane.weather.loading
            onClicked: pane.weather.refresh()
        }
    }
    IslandCard {
        color: Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.panel,.72)
        Layout.fillWidth: true
        Layout.fillHeight: true
        IslandLabel {
            anchors.centerIn: parent
            width: parent.width-32
            horizontalAlignment: Text.AlignHCenter
            visible: !pane.ready && !!pane.weather.city
            text: pane.weather.issue || Tr.t("weatherPane.loadingForecast")
        }
        ActionButton {
            anchors.centerIn: parent
            visible: !pane.weather.city
            text: Tr.t("common.chooseCity")
            onClicked: pane.chooseCity()
        }
        Flickable {
            anchors.fill: parent
            anchors.margins: 10
            visible: pane.ready
            contentHeight: Math.max(height, pane.hourly ? 244 : 60 + pane.weather.days.length * 27)
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            RowLayout {
                id: current
                width: parent.width
                height: 52
                spacing: 9
                WeatherMark {
                    Layout.preferredWidth: 40; Layout.preferredHeight: 40
                    code: pane.weather.code
                    night: pane.weather.phase === "night"
                }
                IslandLabel {
                    font.family: Tokens.numberFont
                    font.pixelSize: 32
                    text: (pane.weather.temperature ?? "")+"°"
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    IslandLabel {
                        Layout.fillWidth: true
                        text: pane.weather.summary
                        font.pixelSize: Tokens.body
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                    IslandLabel {
                        Layout.fillWidth: true
                        text: [pane.weather.forecast?.wind,pane.weather.forecast?.humidity].filter(Boolean).join("   ·   ")
                        color: Tokens.muted
                        font.pixelSize: Tokens.caption
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                }
                RowLayout {
                    visible: pane.weather.hours.length>0
                    spacing: 2
                    Repeater {
                        model: pane.narrow ? [Tr.t("common.clock"),Tr.t("weatherPane.days")] : [Tr.t("weatherPane.hourly"),Tr.t("common.week")]
                        IslandAction {
                            required property int index
                            required property string modelData
                            text: modelData
                            id: tabButton
                            readonly property bool highlighted: pane.weekly === (index===1)
                            background: Rectangle {
                                radius: Tokens.corner(Tokens.gap)
                                color: tabButton.highlighted ? Qt.alpha(Tokens.accent,.28) : tabButton.hovered ? Tokens.hover : "transparent"
                            }
                            onClicked: pane.weekly = index===1
                        }
                    }
                }
            }
            Item {
                id: detail
                y: 60
                width: parent.width
                height: parent.height-y
                WeatherChart {
                    visible: pane.hourly
                    anchors.fill: parent
                    anchors.leftMargin: 28
                    anchors.rightMargin: 28
                    rows: pane.hourly ? pane.rows : []
                }
                Repeater {
                    model: pane.hourly ? [-1,1] : []
                    IslandAction {
                        id: pageArrow
                        required property int modelData
                        x: modelData<0 ? 0 : detail.width-width
                        y: (detail.height-height)/2
                        text: modelData<0 ? "‹" : "›"
                        contentItem: Item { Glyph { anchors.centerIn: parent; kind: pageArrow.modelData<0 ? "back" : "next"; size: 17; ink: Tokens.accent } }
                        Accessible.name: modelData<0 ? Tr.t("weatherPane.previousHours") : Tr.t("weatherPane.nextHours")
                        enabled: modelData<0 ? pane.offset>0 : pane.offset+pane.count<pane.weather.hours.length
                        onClicked: pane.offset += modelData*pane.count
                    }
                }
                Column {
                    id: week
                    anchors.fill: parent
                    visible: !pane.hourly
                    readonly property var days: pane.weather.days
                    readonly property real low: Math.min(...days.map(d => d.min))
                    readonly property real high: Math.max(...days.map(d => d.max))
                    function fraction(t: real): real {
                        return high === low ? 0.5 : Math.max(0, Math.min(1, (t-low)/(high-low)));
                    }
                    Repeater {
                        model: pane.hourly ? [] : week.days
                        Rectangle {
                            id: day
                            required property var modelData
                            required property int index
                            width: week.width
                            height: week.height / week.days.length
                            radius: Tokens.corner(Tokens.gap)
                            color: index === 0 ? Qt.alpha(Tokens.accent,.11) : "transparent"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9
                                spacing: pane.narrow ? 5 : 12
                                IslandLabel {
                                    Layout.preferredWidth: pane.narrow ? 48 : 84
                                    text: day.index===0 ? Tr.t("common.today") : Qt.locale(Tr.localeName).toString(new Date(day.modelData.date+"T12:00:00"),pane.narrow ? "ddd d" : "ddd, d MMM")
                                    color: day.index===0 ? Tokens.accent : Tokens.text
                                    wrapMode: Text.NoWrap
                                    elide: Text.ElideRight
                                }
                                WeatherMark {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    code: day.modelData.code
                                }
                                IslandLabel {
                                    visible: !pane.narrow
                                    Layout.preferredWidth: week.width * .29
                                    text: day.modelData.summary
                                    wrapMode: Text.NoWrap
                                    elide: Text.ElideRight
                                }
                                IslandLabel {
                                    Layout.preferredWidth: 36
                                    horizontalAlignment: Text.AlignRight
                                    text: day.modelData.min+"°"
                                    font.family: Tokens.numberFont
                                    color: Tokens.muted
                                }
                                Rectangle {
                                    id: track
                                    Layout.fillWidth: true
                                    implicitHeight: 5
                                    radius: 3
                                    color: Qt.alpha(Tokens.text,.10)
                                    Rectangle {
                                        x: week.fraction(day.modelData.min)*(track.width-5)
                                        width: 5 + week.fraction(day.modelData.max)*(track.width-5) - x
                                        height: track.height
                                        radius: 3
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0; color: Tokens.secondaryAccent }
                                            GradientStop { position: 1; color: Tokens.accent }
                                        }
                                    }
                                    Rectangle {
                                        visible: day.index === 0 && pane.ready
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: week.fraction(pane.weather.temperature ?? 0)*(track.width-5)-2
                                        width: 9; height: 9; radius: 5
                                        color: Tokens.text
                                        border.color: Tokens.panel
                                    }
                                }
                                IslandLabel {
                                    Layout.preferredWidth: 36
                                    text: day.modelData.max+"°"
                                    font.family: Tokens.numberFont
                                    color: Tokens.accent
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        IslandLabel {
            Layout.fillWidth: true
            color: pane.weather.issue ? Tokens.warning : Tokens.muted
            text: pane.weather.issue && pane.ready ? pane.weather.issue+" · "+pane.weather.updated
                : pane.ready ? (pane.hourly ? Tr.t("weatherPane.millimeters") : Tr.t("weatherPane.minimumMaxC"))+Tr.t("weatherPane.updated")+pane.weather.updated : ""
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }
        IslandAction { text: Tr.t("display.openMeteo"); onClicked: Qt.openUrlExternally("https://open-meteo.com/") }
    }
}
