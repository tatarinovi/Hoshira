// Adapted from Yami 4.0.1 shell/src/widgets.rs draw_widget (graph).
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../i18n/Tr.js" as Tr

ColumnLayout {
    id: graph
    property var spec: ({})
    property color accent: Tokens.accent
    required property var samples
    required property string metric
    readonly property bool thermal: metric === "temp"
    readonly property bool memory: metric === "ram" || metric === "swap"
    readonly property string field: thermal ? "cpu_temp" : metric
    readonly property string title: thermal ? "CPU °C" : metric.toUpperCase()
    readonly property var history: visible ? samples : []
    readonly property var latest: history[history.length - 1]
    readonly property var readings: history.map(point => {
        const raw = point[field];
        if (memory) return raw?.total > 0 && Number.isFinite(raw.used) ? raw.used * 100 / raw.total : null;
        return Number.isFinite(raw) ? raw : null;
    })
    readonly property var current: readings[readings.length - 1]
    readonly property real ceiling: thermal ? Math.max(100, Math.ceil(Math.max(...readings) / 10) * 10) : 100
    readonly property string reading: current == null ? "—" : Math.round(current) + (thermal ? " °C" : " %")
    readonly property string detail: {
        if (memory && current != null) {
            const usage = latest?.[field];
            if (!(usage?.total > 0) || !Number.isFinite(usage.used)) return "";
            return gib(usage.used) + " / " + gib(usage.total) + Tr.t("common.gib");
        }
        const temperature = metric === "gpu" ? latest?.gpu_temp : metric === "cpu" ? latest?.cpu_temp : null;
        return Number.isFinite(temperature) ? Math.round(temperature) + " °C" : "";
    }
    function gib(bytes: real): string {
        return (bytes / 1073741824).toLocaleString(Qt.locale(Tr.localeName), "f", 1);
    }
    spacing: Math.min(10, Math.max(4, height * .07))
    Accessible.role: Accessible.StaticText
    Accessible.name: [title, current == null ? Tr.t("common.noData") : reading, detail].filter(Boolean).join(" · ")

    component Label: Text {
        color: Tokens.text
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    RowLayout {
        id: header
        Layout.fillWidth: true
        spacing: 7
        Glyph {
            visible: graph.width >= 180
            kind: graph.metric === "gpu" ? "monitor" : "performance"
            size: 17
            ink: graph.accent
        }
        Label {
            id: caption
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: graph.title
            font.weight: Font.DemiBold
        }
        Label {
            visible: !!text && graph.width > implicitWidth + caption.implicitWidth + number.implicitWidth + 56
            text: graph.detail
            font.pixelSize: Tokens.label
            color: Tokens.muted
        }
        Label {
            id: number
            text: graph.reading
            font.family: Tokens.numberFont
            font.weight: Font.DemiBold
            font.pixelSize: Tokens.subtitle
        }
    }
    WidgetPlot {
        spec: graph.spec
        ink: graph.accent
        Layout.fillWidth: true
        Layout.fillHeight: true
        values: graph.readings.map(v => v == null ? null : v / graph.ceiling)
        times: graph.history.map(point => point.time_ms)
    }
}
