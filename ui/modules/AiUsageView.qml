pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../design"
import "../services"

ColumnLayout {
    id: view
    required property AiUsageService service
    signal settings()
    readonly property var router: service.openrouter
    readonly property bool hasBalance: Number.isFinite(router?.balance)
    readonly property bool limited: Number.isFinite(router?.remaining) && Number.isFinite(router?.limit)
    readonly property var windows: [service.codex?.primary, service.codex?.secondary]
        .filter(entry => Number.isFinite(entry?.remaining))
    spacing: 10

    function cost(amount: var): string {
        return Number.isFinite(amount) ? amount.toLocaleString(Qt.locale(), "f", 2) + " $" : "—";
    }
    function resetTime(seconds: var): string {
        if (!seconds) return Tr.t("aiUsageView.time");
        const date = new Date(seconds * 1000);
        if (date.getTime() <= Date.now()) return Tr.t("aiUsageView.update");
        const day = date.toDateString() === new Date().toDateString() ? Tr.t("aiUsageView.at") : Qt.formatDate(date, "dd.MM");
        return Tr.t("aiUsageView.reset") + day + " " + Qt.formatTime(date, "HH:mm");
    }
    function period(minutes: var): string {
        if (!minutes) return Tr.t("aiUsageView.limit");
        if (minutes === 10080) return Tr.t("common.week");
        if (minutes === 300) return Tr.t("aiUsageView.fiveHours");
        return minutes % 60 === 0 ? minutes / 60 + Tr.t("common.hours") : minutes + Tr.t("common.minutes");
    }
    component Label: Text {
        textFormat: Text.PlainText
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.label
        color: Tokens.muted
        elide: Text.ElideRight
    }
    component Heading: RowLayout {
        required property string glyph
        required property string title
        property string note: ""
        spacing: Tokens.gap
        Layout.fillWidth: true
        Glyph { kind: parent.glyph; ink: Tokens.accent; size: 18 }
        Label {
            Layout.fillWidth: true
            text: parent.title
            color: Tokens.text
            font.pixelSize: Tokens.body + 1
            font.weight: Font.Medium
        }
        Label { text: parent.note }
    }
    component Notice: Label {
        Layout.fillWidth: true
        Layout.fillHeight: true
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 2
        Glyph { kind: "ai_usage"; ink: Tokens.accent }
        Label {
            Layout.leftMargin: Tokens.gap
            Layout.fillWidth: true
            text: Tr.t("common.limits")
            font.family: Tokens.headingFont
            font.pixelSize: Tokens.subtitle + 1
            font.weight: Font.DemiBold
            color: Tokens.text
        }
        PanelIcon {
            glyph: "reset"
            text: view.service.busy ? Tr.t("common.updating") : Tr.t("common.refresh")
            enabled: !view.service.busy
            onClicked: view.service.refresh(true)
        }
        PanelIcon {
            glyph: "settings"
            text: Tr.t("aiUsageView.configureLimits")
            onClicked: view.settings()
        }
    }
    QuickCard {
        Layout.fillHeight: true
        visible: view.service.enabled && view.service.chatgptEnabled
        implicitHeight: 194 + 4 * Tokens.delta
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12
            Heading { glyph: "code"; title: Tr.t("display.chatGpt"); note: view.windows.length ? Tr.t("aiUsageView.remaining") : "" }
            Notice {
                visible: !view.windows.length
                text: view.service.codex?.error || (view.service.busy ? Tr.t("aiUsageView.limits") : view.service.minutes ? Tr.t("aiUsageView.limitsUnavailable") : Tr.t("aiUsageView.refresh"))
            }
            RowLayout {
                visible: view.windows.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                uniformCellSizes: true
                Repeater {
                    model: view.windows
                    ColumnLayout {
                        id: gauge
                        required property var modelData
                        required property int index
                        Layout.maximumWidth: Number.POSITIVE_INFINITY
                        Layout.fillWidth: true
                        spacing: 6
                        Item {
                            id: disk
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillHeight: true
                            Layout.maximumHeight: 104 + 3 * Tokens.delta
                            implicitWidth: height
                            Rectangle {
                                anchors.fill: parent
                                radius: height / 2
                                color: "transparent"
                                border.color: Qt.alpha(Tokens.text, 0.11)
                                border.width: 6
                            }
                            Shape {
                                anchors.fill: parent
                                visible: gauge.modelData.remaining > 0
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    strokeWidth: 6
                                    capStyle: ShapePath.RoundCap
                                    strokeColor: gauge.index === 0 ? Tokens.accent : Tokens.secondaryAccent
                                    fillColor: "transparent"
                                    PathAngleArc {
                                        centerX: disk.height / 2
                                        centerY: centerX
                                        radiusX: Math.max(0, centerX - 3)
                                        radiusY: radiusX
                                        startAngle: -90
                                        sweepAngle: gauge.modelData.remaining * 3.6
                                    }
                                }
                            }
                            Column {
                                anchors.centerIn: parent
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: Math.round(gauge.modelData.remaining) + "%"
                                    font.family: Tokens.numberFont
                                    font.pixelSize: 24 + Tokens.delta
                                    font.weight: Font.Medium
                                    color: Tokens.text
                                }
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: view.period(gauge.modelData.minutes)
                                }
                            }
                        }
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: view.resetTime(gauge.modelData.reset)
                        }
                    }
                }
            }
        }
    }
    QuickCard {
        Layout.fillHeight: true
        visible: view.service.enabled && view.service.openrouterEnabled
        implicitHeight: 140 + 5 * Tokens.delta
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10
            Heading {
                glyph: "openrouter"
                title: Tr.t("display.openRouter")
                note: view.router?.balance_error ?? (view.hasBalance && view.limited ? Tr.t("aiUsageView.balancePrefix") + view.cost(view.router.balance) : view.limited ? Tr.t("aiUsageView.limitKey") : "")
            }
            Notice {
                visible: !view.router || !!view.router.error
                text: view.router?.error || (view.service.busy ? Tr.t("aiUsageView.fetchingSpend") : view.service.minutes ? Tr.t("common.noData") : Tr.t("aiUsageView.refresh"))
            }
            RowLayout {
                visible: !!view.router && !view.router.error
                spacing: Tokens.gap
                Label {
                    text: view.cost(view.limited ? view.router.remaining : view.hasBalance ? view.router.balance : view.router?.monthly)
                    color: Tokens.text
                    font.family: Tokens.numberFont
                    font.pixelSize: 24 + Tokens.delta
                    font.weight: Font.Medium
                    Layout.maximumWidth: view.width / 2
                }
                Label {
                    Layout.fillWidth: true
                    text: view.limited ? Tr.t("aiUsageView.ofPrefix") + view.cost(view.router?.limit) : ""
                }
                Label {
                    objectName: "routerAmountLabel"
                    Layout.maximumWidth: view.width * 0.42
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.Wrap
                    text: view.limited ? Tr.t("aiUsageView.keyRemaining") : view.hasBalance ? Tr.t("aiUsageView.accountBalance") : Tr.t("aiUsageView.spent")
                }
            }
            Rectangle {
                visible: view.limited && view.router.limit > 0
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Qt.alpha(Tokens.text, 0.13)
                Rectangle {
                    width: parent.width * (parent.visible ? Math.max(0, Math.min(1, view.router.remaining / view.router.limit)) : 0)
                    height: parent.height
                    radius: parent.radius
                    color: Tokens.accent
                }
            }
            RowLayout {
                visible: !!view.router && !view.router.error
                Label {
                    Layout.fillWidth: true
                    text: Tr.t("aiUsageView.todayPrefix") + view.cost(view.router?.daily)
                }
                Label {
                    text: view.limited || view.hasBalance ? Tr.t("aiUsageView.monthlyPrefix") + view.cost(view.router?.monthly)
                        : Tr.t("aiUsageView.weeklyPrefix") + view.cost(view.router?.weekly)
                }
            }
        }
    }
}
