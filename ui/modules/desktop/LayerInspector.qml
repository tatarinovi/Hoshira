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
    signal editMask()
    property string confirmed: ""
    readonly property string confirmKey: plan.target + ":" + plan.profile
    readonly property bool replacingManual: plan.changing && plan.layers.manual
    readonly property bool disabling: activeLayer && !plan.changing
    onConfirmKeyChanged: confirmed = ""
    readonly property var profiles: [["light", Tr.t("layerPanel.light")],
                                     ["balanced", Tr.t("layerPanel.normal")],
                                     ["high", Tr.t("layerPanel.high")]]
    readonly property var filenames: plan.profile === "high"
        ? ["BiRefNet Lite FP32", "Depth Anything V3 Small", "Depth Anything V3 Small"]
        : [plan.profile === "light" ? "U²-NetP" : "BiRefNet Lite FP16", "Depth Anything V2 Small"]
    property bool details: false
    property bool folded: false
    readonly property bool activeLayer: !!plan.layers.front.toString()
    readonly property bool running: plan.layers.busy && plan.layers.generating
    readonly property bool models: details || plan.downloading
    readonly property bool hasWidgets: !!plan.link.preferences.widgets?.[plan.output]?.some(w => !w.hidden && Board.behind(w))
    function megabytes(bytes: real): string {
        return (Math.ceil(bytes / 100000) / 10).toLocaleString(Qt.locale(Tr.localeName), "f", 1) + Tr.t("layerPanel.mb");
    }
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
                Flow {
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: panel.profiles
                        ActionButton {
                            required property var modelData
                            objectName: "layerProfile-" + modelData[0]
                            text: modelData[1]
                            selected: panel.plan.profile === modelData[0]
                            enabled: !panel.plan.operation && !panel.plan.layers.busy
                            Accessible.role: Accessible.RadioButton
                            Accessible.checked: selected
                            onClicked: panel.plan.selectProfile(modelData[0])
                        }
                    }
                }
                RowLayout {
                    Line {
                        font.pixelSize: Tokens.body - 1
                        color: Tokens.muted
                        text: panel.plan.checking ? Tr.t("layerPanel.check")
                            : panel.plan.downloading ? Tr.t("layerPanel.fetch") + (panel.plan.index + 1) + "/" + panel.filenames.length + "   " + Math.floor(panel.plan.progress * 100) + "%"
                            : panel.plan.installed ? Tr.t("layerPanel.installed")
                            : Tr.t("layerPanel.files") + panel.plan.ready.filter(ok => ok).length + "/" + panel.filenames.length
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
                    model: panel.models ? panel.filenames : []
                    Entry {
                        required property string modelData
                        required property int index
                        title: modelData
                        done: !!panel.plan.ready[index]
                        caption: (index === 2 ? Tr.t("layerPanel.weights") : index ? Tr.t("layerPanel.depth")
                                    : Tr.t("layerPanel.object")) + " · " + panel.megabytes(panel.plan.sizes[index] ?? 0)
                    }
                }
                Entry {
                    visible: !panel.models && !panel.plan.checking && panel.plan.missingBytes > 0
                    title: Tr.t("layerPanel.need") + panel.megabytes(panel.plan.missingBytes)
                    caption: Tr.t("layerPanel.about")
                }
                Entry {
                    visible: !panel.models && panel.activeLayer
                    title: Tr.t("layerPanel.front")
                    caption: (panel.profiles.find(p => p[0] === panel.plan.layers.activeProfile)?.[1] ?? "")
                        + (panel.plan.layers.manual ? Tr.t("layerPanel.manual") : "")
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
                    visible: !panel.disabling && !panel.plan.downloading && !panel.plan.checking && panel.plan.runtime
                    text: panel.running ? Tr.t("layerPanel.processing")
                        : panel.plan.profile === "balanced" ? Tr.t("layerPanel.memory")
                        : panel.plan.profile === "light" ? Tr.t("layerPanel.lightInfo") : Tr.t("layerPanel.highInfo")
                    font.pixelSize: Tokens.body - 1
                    color: Tokens.muted
                }
                RowLayout {
                    visible: panel.plan.downloading && panel.plan.runtime && !!panel.plan.request && !panel.replacingManual
                    Line { text: Tr.t("layerPanel.auto") }
                    QuickSwitch {
                        text: Tr.t("layerPanel.auto")
                        checkedState: panel.plan.activate
                        onClicked: panel.plan.activate = !panel.plan.activate
                    }
                }
                ActionButton {
                    objectName: "editLayerMask"
                    visible: panel.disabling && !panel.plan.operation && !panel.plan.layers.busy
                    enabled: panel.plan.link.ready
                    Layout.fillWidth: true
                    text: Tr.t("layerPanel.edit")
                    onClicked: panel.editMask()
                }
                Line {
                    color: Tokens.warning
                    visible: panel.replacingManual && !panel.plan.operation && !panel.running
                    text: Tr.t("layerPanel.replaceWarning")
                }
                ActionButton {
                    objectName: "layerPrimary"
                    Layout.fillWidth: true
                    selected: true
                    connected: true
                    visible: !panel.plan.checking
                    enabled: panel.plan.downloading || panel.running || (panel.plan.link.ready && !panel.plan.layers.busy
                        && (panel.disabling || panel.plan.runtime || !panel.plan.installed || !!panel.failure))
                    text: panel.plan.downloading ? Tr.t("layerPanel.cancel")
                        : panel.running ? Tr.t("wallpapers.cancelJob")
                        : panel.disabling ? Tr.t("wallpapers.disableLayers")
                        : panel.failure ? Tr.t("common.retry")
                        : panel.replacingManual && panel.plan.runtime && panel.confirmed !== panel.confirmKey ? Tr.t("layerPanel.change")
                        : panel.plan.installed ? (panel.plan.changing ? Tr.t("layerPanel.apply") : Tr.t("layerPanel.enable"))
                        : panel.plan.runtime ? Tr.t("layerPanel.both") : Tr.t("layerPanel.download")
                    onClicked: {
                        if (panel.plan.downloading) panel.plan.cancel();
                        else if (panel.running) panel.plan.layers.cancel();
                        else if (panel.disabling) panel.plan.layers.save("");
                        else if (panel.failure) panel.plan.run("status");
                        else if (panel.replacingManual && panel.plan.runtime && panel.confirmed !== panel.confirmKey)
                            panel.confirmed = panel.confirmKey;
                        else {
                            panel.confirmed = "";
                            if (panel.plan.installed) panel.plan.layers.start(true, panel.plan.profile);
                            else panel.plan.download(panel.plan.runtime);
                        }
                    }
                }
                ActionButton {
                    visible: !panel.plan.operation && !panel.plan.installed && (panel.plan.runtime || panel.disabling) && !panel.running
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
