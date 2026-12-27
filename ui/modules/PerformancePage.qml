pragma ComponentBehavior: Bound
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
        return (bytes / 1073741824).toLocaleString(Qt.locale("ru_RU"), "f", 1);
    }
    Label {
        Layout.fillWidth: true
        visible: !!text
        wrapMode: Text.Wrap
        text: !page.link.ready ? "Нет связи с ядром" : !page.link.performanceSupported || page.legacy
            ? "Для новых датчиков выполните sorae rebuild" : !page.last ? "Сбор данных…" : ""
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
                    color: tab.chosen ? Tokens.selected : tab.hovered ? Tokens.hover : Qt.alpha(Tokens.text,0.06)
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
        text: page.graphics ? page.last?.gpu_name || "Видеокарта"
            : page.metric === "cpu" ? page.last?.cpu_name || "Процессор" : "Оперативная память"
    }
    RowLayout {
        Glyph { kind: "performance"; ink: Tokens.accent; size: 18 }
        Label {
            Layout.fillWidth: true
            text: page.metric === "ram" ? "Занято" : "Загрузка " + page.metric.toUpperCase()
            font.pixelSize: Tokens.label
        }
        Label {
            visible: page.metric === "ram" && !!page.last?.ram
            text: visible ? page.gib(page.last.ram.used) + " / " + page.gib(page.last.ram.total) + " ГиБ" : ""
            font.family: Tokens.numberFont
        }
        Label {
            color: Tokens.accent
            font.family: Tokens.numberFont
            font.pixelSize: Tokens.body
            text: page.last?.[page.metric] == null ? "Нет данных" : page.percent(page.ratio(page.last[page.metric]))
        }
    }
    RowLayout {
        id: thermal
        visible: page.metric !== "ram"
        Glyph { kind: "thermometer"; ink: Tokens.secondaryAccent; size: 18 }
        Label {
            Layout.fillWidth: true
            text: "Температура " + page.metric.toUpperCase()
            font.pixelSize: Tokens.label
        }
        Label {
            color: Tokens.secondaryAccent
            font.pixelSize: Tokens.body
            font.family: Tokens.numberFont
            text: page.temperature == null ? "Нет данных" : Math.round(page.temperature) + " °C"
        }
    }
    PerformancePlot {
        Layout.fillWidth: true
        implicitHeight: page.graphics ? 68 : 126
        samples: page.points
        field: page.metric
        thermalField: page.metric !== "ram" ? page.metric + "_temp" : ""
        ink: Tokens.accent
    }
    ColumnLayout {
        visible: page.graphics
        Layout.fillWidth: true
        spacing: 2
        RowLayout {
            Glyph { kind: "panels"; ink: Tokens.secondaryAccent; size: 18 }
            Label { Layout.fillWidth: true; text: "Видеопамять"; font.pixelSize: Tokens.label }
            Label {
                font.family: Tokens.numberFont
                text: page.last?.vram ? page.gib(page.last.vram.used) + " / " + page.gib(page.last.vram.total) + " ГиБ" : "Нет данных"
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
