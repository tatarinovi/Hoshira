pragma ComponentBehavior: Bound
import QtQuick
import "Board.js" as Board
import QtQuick.Layouts
import QtQuick.Controls
import "../../design"
import "../../services"
import "../../i18n/Tr.js" as Tr

Glass {
    id: panel
    required property LayerPlan plan
    required property real maxHeight
    property bool details: false
    property bool folded: false
    readonly property bool activeLayer: !!plan.layers.front.toString()
    readonly property bool running: plan.layers.busy && plan.layers.generating
    readonly property bool models: details || plan.downloading
    readonly property bool hasWidgets: !!plan.link.preferences.widgets?.[plan.output]?.some(w => !w.hidden && Board.behind(w))
    readonly property int missing: (plan.ready[0] ? 0 : 115) + (plan.ready[1] ? 0 : 27)
    readonly property string failure: {
        switch (plan.problem) {
        case "network": return Tr.t("layerPanel.network");
        case "storage": return Tr.t("layerPanel.storage");
        case "integrity": return Tr.t("layerPanel.integrity");
        case "busy": return Tr.t("layerPanel.busy");
        case "": return "";
        default: return Tr.t("layerPanel.failure");
        }
    }
    radius: Tokens.corner(22)
    height: Math.min(maxHeight, content.implicitHeight + 32)
    MouseArea { anchors.fill: parent }
    component Line: Text {
        Layout.fillWidth: true
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        color: Tokens.text
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }
    component Entry: Rectangle {
        id: entry
        required property string title
        property string caption: ""
        property url picture
        property bool done: false
        Layout.fillWidth: true
        implicitHeight: Math.max(52, labels.implicitHeight + 16)
        radius: Tokens.corner(12)
        color: Qt.alpha(Tokens.text, .07)
        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 12
            Rectangle {
                visible: !!entry.picture.toString()
                Layout.preferredWidth: 60
                Layout.preferredHeight: 34
                color: Qt.alpha(Tokens.text, .09)
                clip: true
                Image { anchors.fill: parent; source: entry.picture; asynchronous: true; sourceSize: Qt.size(144,80); fillMode: Image.PreserveAspectCrop }
            }
            ColumnLayout {
                id: labels
                spacing: 2
                Line { text: entry.title; font.weight: Font.DemiBold }
                Line { text: entry.caption; visible: !!text; color: Tokens.muted; font.pixelSize: Tokens.body - 2 }
            }
            Glyph { visible: entry.done; kind: "check"; ink: Tokens.accent; size: 18 }
        }
    }
    Flickable {
        anchors.fill: parent
        anchors.margins: 16
        clip: true
        contentWidth: width
        contentHeight: content.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar {}
        ColumnLayout {
            id: content
            width: parent.width
            spacing: 9
            RowLayout {
                spacing: 10
                Glyph { kind: "wallpaper"; ink: Tokens.accent; size: 22 }
                Line { text: Tr.t("layerPanel.title"); font.pixelSize: Tokens.subtitle; font.weight: Font.DemiBold }
                ActionButton {
                    text: panel.folded ? "+" : "−"
                    Accessible.name: panel.folded ? Tr.t("layerPanel.expand") : Tr.t("layerPanel.fold")
                    onClicked: panel.folded = !panel.folded
                }
            }
            ColumnLayout {
                visible: !panel.folded
                Layout.fillWidth: true
                spacing: 9
                RowLayout {
                    Line {
                        font.pixelSize: Tokens.body - 1
                        color: Tokens.muted
                        text: panel.plan.checking ? Tr.t("layerPanel.check")
                            : panel.plan.downloading ? Tr.t("layerPanel.fetch") + (panel.plan.index + 1) + "/2   " + Math.floor(panel.plan.progress * 100) + "%"
                            : panel.plan.installed ? Tr.t("layerPanel.installed") : Tr.t("layerPanel.balanced")
                    }
                    ActionButton {
                        visible: !panel.plan.downloading
                        text: panel.details ? Tr.t("layerPanel.layers") : Tr.t("layerPanel.models")
                        onClicked: panel.details = !panel.details
                    }
                }
                Rectangle {
                    visible: panel.plan.downloading
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: 3
                    color: Qt.alpha(Tokens.accent,.2)
                    Rectangle { height: parent.height; radius: 3; width: parent.width * panel.plan.progress; color: Tokens.accent }
                }
                Repeater {
                    model: panel.models ? ["BiRefNet Lite", "Depth Anything V2 Small"] : []
                    Entry {
                        required property string modelData
                        required property int index
                        title: modelData
                        done: panel.plan.ready[index]
                        caption: (index ? Tr.t("layerPanel.depth") : Tr.t("layerPanel.object")) + " · " + (index ? 27 : 115) + Tr.t("layerPanel.mb")
                    }
                }
                Entry {
                    visible: !panel.models && !panel.plan.checking && !panel.plan.installed
                    title: Tr.t("layerPanel.need") + panel.missing + Tr.t("layerPanel.mb")
                    caption: Tr.t("layerPanel.about")
                }
                Entry {
                    visible: !panel.models && panel.activeLayer
                    title: Tr.t("layerPanel.front")
                    picture: visible ? panel.plan.layers.front : ""
                }
                Entry {
                    visible: !panel.models && panel.activeLayer
                    title: Tr.t("desktopTools.widgets")
                    done: panel.hasWidgets
                    caption: panel.hasWidgets ? "" : Tr.t("layerPanel.addWidget")
                }
                Entry {
                    visible: !panel.models && panel.activeLayer
                    title: Tr.t("layerPanel.back")
                    picture: !visible ? "" : panel.plan.current ? "file://" + panel.plan.current.split("/").map(s => encodeURIComponent(s)).join("/") : Qt.resolvedUrl("../../assets/dusk.png")
                }
                Entry {
                    visible: !panel.models && panel.activeLayer
                    title: Tr.t("layerPanel.depth")
                    picture: visible ? Qt.resolvedUrl(panel.plan.layers.front.toString().replace(/front\.png$/, "depth.png")) : ""
                }
                Line {
                    color: Tokens.warning
                    text: panel.failure || (!panel.plan.checking && !panel.plan.runtime && !panel.plan.downloading
                        ? Tr.t("layerPanel.runtime") : panel.plan.layers.failed ? Tr.t("wallpapers.layerFailure") : "")
                    visible: !!text
                }
                Line {
                    visible: !panel.activeLayer && !panel.plan.downloading && !panel.plan.checking && panel.plan.runtime
                    text: panel.running ? Tr.t("layerPanel.processing") : Tr.t("layerPanel.memory")
                    font.pixelSize: Tokens.body - 1
                    color: Tokens.muted
                }
                RowLayout {
                    visible: panel.plan.downloading && panel.plan.runtime && !!panel.plan.request
                    Line { text: Tr.t("layerPanel.auto") }
                    QuickSwitch {
                        text: Tr.t("layerPanel.auto")
                        checkedState: panel.plan.activate
                        onClicked: panel.plan.activate = !panel.plan.activate
                    }
                }
                ActionButton {
                    objectName: "layerPrimary"
                    Layout.fillWidth: true
                    selected: true
                    connected: true
                    visible: !panel.plan.checking
                    enabled: panel.plan.downloading || panel.running || (panel.plan.link.ready && !panel.plan.layers.busy
                        && (panel.activeLayer || panel.plan.runtime || !panel.plan.installed || !!panel.failure))
                    text: panel.plan.downloading ? Tr.t("layerPanel.cancel")
                        : panel.running ? Tr.t("wallpapers.cancelJob")
                        : panel.activeLayer ? Tr.t("wallpapers.disableLayers")
                        : panel.failure ? Tr.t("common.retry")
                        : panel.plan.installed ? Tr.t("layerPanel.enable")
                        : panel.plan.runtime ? Tr.t("layerPanel.both") : Tr.t("layerPanel.download")
                    onClicked: {
                        if (panel.plan.downloading) panel.plan.cancel();
                        else if (panel.running) panel.plan.layers.cancel();
                        else if (panel.activeLayer) panel.plan.layers.save("");
                        else if (panel.failure) panel.plan.run("status");
                        else if (panel.plan.installed) panel.plan.layers.start(true);
                        else panel.plan.download(panel.plan.runtime);
                    }
                }
                ActionButton {
                    visible: !panel.plan.operation && !panel.plan.installed && (panel.plan.runtime || panel.activeLayer) && !panel.running
                    Layout.fillWidth: true
                    text: Tr.t("layerPanel.only")
                    onClicked: panel.plan.download(false)
                }
                ActionButton {
                    visible: !panel.plan.operation && !panel.activeLayer && !!panel.plan.layers.token && !panel.plan.layers.busy
                    Layout.fillWidth: true
                    text: Tr.t("wallpapers.disableLayers")
                    onClicked: panel.plan.layers.save("")
                }
            }
        }
    }
}
