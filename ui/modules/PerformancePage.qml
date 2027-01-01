pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var points: link.samples
    readonly property var last: points[points.length - 1]
    spacing: Tokens.gap

    Timer {
        running: page.visible && page.link.ready && page.link.performanceSupported
        triggeredOnStart: true
        repeat: true
        interval: 2000
        onTriggered: page.link.send({v: 1, op: "performance"})
    }

    component Label: Text {
        color: Tokens.muted
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.caption
        elide: Text.ElideRight
    }
    property string metric: "cpu"
    property bool showProcesses: false
    onGraphicsChanged: if (graphics) showProcesses = false
    readonly property bool graphics: metric === "gpu"
    readonly property var temperature: graphics ? last?.gpu_temp : last?.cpu_temp
    readonly property bool legacy: !!last && last.gpu === undefined
    function ratio(value: var): real {
        if (value == null) return -1;
        return typeof value === "number" ? value : value.used * 100 / value.total;
    }
    function percent(value: real): string {
        return value < 0 ? "—" : Math.round(value) + " %";
    }
    function gib(bytes: real): string {
        return (bytes / 1073741824).toLocaleString(Qt.locale(Tr.localeName), "f", 1);
    }
    Label {
        Layout.fillWidth: true
        visible: !!text
        wrapMode: Text.Wrap
        text: !page.link.ready ? Tr.t("common.noConnectionCore") : !page.link.performanceSupported || page.legacy
            ? Tr.t("performancePage.hoshiraRebuild") : !page.last ? Tr.t("performancePage.data") : ""
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.gap
        Repeater {
            id: selectors
            model: ["cpu","ram","gpu"]
            T.AbstractButton {
                id: tab
                required property string modelData
                readonly property real value: page.ratio(page.last?.[modelData])
                readonly property bool chosen: page.metric === modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 100
                implicitHeight: 103 + Tokens.delta * 3
                hoverEnabled: true
                Accessible.name: modelData.toUpperCase() + " " + page.percent(value)
                onClicked: page.metric = modelData
                background: Rectangle {
                    radius: Tokens.radius
                    color: tab.chosen ? Tokens.selected : tab.hovered ? Tokens.hover : Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.text,0.06)
                    border.width: tab.chosen || tab.visualFocus ? 1 : 0
                    border.color: Tokens.accent
                }
                contentItem: Column {
                    spacing: 5
                    topPadding: 8
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 64 + 2 * Tokens.delta
                        height: width
                        Canvas {
                            anchors.fill: parent
                            property real fraction: tab.value / 100
                            property color ink: Tokens.accent
                            onFractionChanged: requestPaint()
                            onInkChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const r = width / 2;
                                if (r <= 4) return;
                                ctx.lineWidth = 5;
                                ctx.lineCap = "round";
                                ctx.beginPath();
                                ctx.strokeStyle = Qt.alpha(Tokens.text,0.14);
                                ctx.arc(r,r,r-4,0,Math.PI*2);
                                ctx.stroke();
                                if (fraction <= 0) return;
                                ctx.beginPath();
                                ctx.strokeStyle = ink;
                                ctx.arc(r,r,r-4,-Math.PI/2,Math.PI*(2*fraction-0.5));
                                ctx.stroke();
                            }
                        }
                        Label {
                            anchors.centerIn: parent
                            font.family: Tokens.numberFont
                            font.pixelSize: Tokens.body
                            font.weight: Font.DemiBold
                            color: Tokens.text
                            text: page.percent(tab.value)
                        }
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tab.modelData.toUpperCase()
                        font.weight: Font.Medium
                        color: tab.chosen ? Tokens.accent : Tokens.text
                    }
                }
            }
        }
    }
    Label {
        Layout.fillWidth: true
        Layout.topMargin: 4
        font.family: Tokens.headingFont
        font.pixelSize: Tokens.subtitle
        font.weight: Font.DemiBold
        color: Tokens.text
        elide: Text.ElideLeft
        text: page.graphics ? page.last?.gpu_name || Tr.t("performancePage.gpu")
            : page.metric === "cpu" ? page.last?.cpu_name || Tr.t("performancePage.cpu") : Tr.t("performancePage.memory")
    }
    RowLayout {
        Glyph { kind: "performance"; ink: Tokens.accent; size: 18 }
        Label {
            Layout.fillWidth: true
            text: page.metric === "ram" ? Tr.t("performancePage.used") : Tr.t("performancePage.loading") + page.metric.toUpperCase()
            font.pixelSize: Tokens.label
        }
        Label {
            visible: page.metric === "ram" && !!page.last?.ram
            text: visible ? page.gib(page.last.ram.used) + " / " + page.gib(page.last.ram.total) + Tr.t("common.gib") : ""
            font.family: Tokens.numberFont
        }
        Label {
            color: Tokens.accent
            font.family: Tokens.numberFont
            font.pixelSize: Tokens.body
            text: page.last?.[page.metric] == null ? Tr.t("common.noData") : page.percent(page.ratio(page.last[page.metric]))
        }
    }
    RowLayout {
        id: thermal
        visible: page.metric !== "ram"
        Glyph { kind: "thermometer"; ink: Tokens.secondaryAccent; size: 18 }
        Label {
            Layout.fillWidth: true
            text: Tr.t("performancePage.temperature") + page.metric.toUpperCase()
            font.pixelSize: Tokens.label
        }
        Label {
            color: Tokens.secondaryAccent
            font.pixelSize: Tokens.body
            font.family: Tokens.numberFont
            text: page.temperature == null ? Tr.t("common.noData") : Math.round(page.temperature) + " °C"
        }
    }
    PerformancePlot {
        Layout.fillWidth: true
        implicitHeight: page.graphics ? 68 : 126
        samples: page.points
        field: page.metric
        thermalField: page.metric !== "ram" ? page.metric + "_temp" : ""
        ink: Tokens.accent
        objectName: "metricPlot"
        HoverHandler { enabled: details.enabled && details.visible; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: details.enabled && details.visible; onTapped: details.click() }
    }
    ActionButton {
        id: details
        objectName: "toggleTop"
        visible: !page.graphics
        enabled: page.link.ready && !!page.link.executable
        Layout.fillWidth: true
        text: page.metric === "cpu" ? Tr.t("performancePage.value5Cpu") : Tr.t("performancePage.value5Rss")
        trailingGlyph: page.showProcesses ? "up" : "down"
        selected: page.showProcesses
        onClicked: page.showProcesses = !page.showProcesses
    }
    Loader {
        id: top
        active: page.showProcesses && details.enabled && details.visible && !!page.Window.window?.visible
        visible: active
        Layout.fillWidth: true
        sourceComponent: ColumnLayout {
            id: section
            objectName: "processList"
            readonly property TopProcesses sampler: TopProcesses {
                executable: page.link.executable
                metric: page.metric
            }
            spacing: 6
            Label {
                Layout.fillWidth: true
                visible: !section.sampler.rows.length
                text: section.sampler.issue || (section.sampler.loaded ? Tr.t("performancePage.noProcesses") : Tr.t("performancePage.data"))
            }
            Repeater {
                model: section.sampler.rows
                RowLayout {
                    id: processRow
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                        objectName: "processName" + processRow.index
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        textFormat: Text.PlainText
                        text: processRow.modelData.name
                        color: Tokens.text
                        font.pixelSize: Tokens.label
                    }
                    Label {
                        visible: processRow.modelData.count > 1
                        text: "×" + processRow.modelData.count
                        font.family: Tokens.numberFont
                    }
                    Label {
                        objectName: "processValue" + processRow.index
                        Layout.minimumWidth: 94
                        horizontalAlignment: Text.AlignRight
                        text: Number(processRow.modelData.value).toLocaleString(Qt.locale(Tr.localeName),"f",1)
                            + (page.metric === "cpu" ? " %" : Tr.t("common.mib"))
                        color: Tokens.accent
                        font.family: Tokens.numberFont
                        font.pixelSize: Tokens.label
                    }
                }
            }
        }
    }
    ColumnLayout {
        visible: page.graphics
        Layout.fillWidth: true
        spacing: 2
        RowLayout {
            Glyph { kind: "panels"; ink: Tokens.secondaryAccent; size: 18 }
            Label { Layout.fillWidth: true; text: Tr.t("performancePage.videoMemory"); font.pixelSize: Tokens.label }
            Label {
                font.family: Tokens.numberFont
                text: page.last?.vram ? page.gib(page.last.vram.used) + " / " + page.gib(page.last.vram.total) + Tr.t("common.gib") : Tr.t("common.noData")
            }
            Label {
                visible: !!page.last?.vram
                color: Tokens.secondaryAccent
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.body
                text: page.percent(page.ratio(page.last?.vram))
            }
        }
        PerformancePlot {
            Layout.fillWidth: true
            implicitHeight: 44
            samples: page.points
            field: "vram"
            ink: Tokens.secondaryAccent
        }
    }
}
