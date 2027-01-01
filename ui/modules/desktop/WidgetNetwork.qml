// Adapted from Trendorin/yami 4.0.1 shell/src/widgets.rs net, sys.rs rate.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../../i18n/Tr.js" as Tr

Item {
    id: net
    objectName: "networkDial"
    property var spec: ({})
    property color accent: Tokens.accent
    required property var samples
    readonly property var latest: samples[samples.length - 1]?.network ?? null
    readonly property bool measured: Number.isFinite(latest?.rx) && Number.isFinite(latest?.tx)
    readonly property string iface: latest?.iface ?? ""
    readonly property string download: "↓ " + rate(latest?.rx)
    readonly property string upload: "↑ " + rate(latest?.tx)
    readonly property string status: measured ? iface : latest || !samples.length
        ? Tr.t("common.updating") : Tr.t("common.noData")
    readonly property bool large: width >= 300 && height >= 125
    readonly property bool stacked: width < 210 && height >= 76
    readonly property real rowHeight: Math.min(height / 3, Tokens.body + (large ? 10 : 6))
    readonly property real labelWidth: stacked ? width : (width - 8) / 2
    readonly property var series: {
        let ceiling = 64 * 1024;
        const rx = [], tx = [], times = [];
        // Do not label another interface's traffic with the current route.
        for (let i = samples.length - 1; i >= 0 && iface; --i) {
            const row = samples[i];
            if (row.network?.iface !== iface) break;
            const link = row.network;
            ceiling = Math.max(ceiling, link.rx ?? 0, link.tx ?? 0);
            rx.push(link.rx);
            tx.push(link.tx);
            times.push(row.time_ms);
        }
        const scaled = values => values.reverse().map(n => Number.isFinite(n) ? n / ceiling : null);
        return {rx:scaled(rx), tx:scaled(tx), times:times.reverse()};
    }
    Accessible.role: Accessible.StaticText
    Accessible.name: Tr.t("common.network") + " · " + status + (measured ? " · " + download + " · " + upload : "")

    function rate(value): string {
        if (!Number.isFinite(value)) return "—";
        const units = [Tr.t("widgetNetwork.bytes"), Tr.t("widgetNetwork.kib"),
                       Tr.t("widgetNetwork.mib"), Tr.t("widgetNetwork.gib")];
        let n = value, i = 0;
        while (n >= 1024 && i < units.length - 1) { n /= 1024; ++i; }
        return n.toLocaleString(Qt.locale(Tr.localeName), "f", i && n < 100 && n % 1 ? 1 : 0) + " " + units[i];
    }
    component Label: Text {
        textFormat: Text.PlainText
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body + (net.large ? 2 : 0)
        font.weight: Font.Medium
        height: net.rowHeight
        verticalAlignment: Text.AlignVCenter
        fontSizeMode: Text.Fit
        minimumPixelSize: 9
        elide: Text.ElideRight
    }
    Label {
        id: down
        text: net.download
        visible: net.measured
        width: Math.min(implicitWidth, net.labelWidth)
        color: net.accent
    }
    Label {
        id: up
        text: net.upload
        visible: net.measured
        x: net.stacked ? 0 : down.width + 8
        y: net.stacked ? net.rowHeight : 0
        width: Math.min(implicitWidth, net.labelWidth)
        color: Tokens.secondaryAccent
    }
    Label {
        x: net.measured ? (net.stacked ? Math.max(down.width, up.width) : up.x + up.width) + 8 : 0
        width: Math.max(0, net.width - x)
        visible: !net.measured || width >= 48
        text: net.status
        horizontalAlignment: net.measured ? Text.AlignRight : Text.AlignLeft
        color: Tokens.muted
        font.pixelSize: Tokens.label
    }
    WidgetPlot {
        spec: net.spec
        ink: net.accent
        anchors.fill: parent
        anchors.topMargin: net.rowHeight * (net.stacked && net.measured ? 2 : 1) + 4
        values: net.series.rx
        mirrored: net.series.tx
        times: net.series.times
    }
}
