pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"

ColumnLayout {
    id: preview
    required property var values
    required property string appName
    required property string appIcon
    required property string wallpaper
    required property var spaces
    signal edited(var patch)
    Layout.fillWidth: true
    spacing: 10

    property var screens: Quickshell.screens
    readonly property string workspace: values.workspace || ""
    readonly property string output: values.output || ""
    readonly property string requested: spaces.find(s => s.name === workspace)?.output || output
    readonly property var display: screens.find(s => s.name === requested)
        ?? screens.find(s => s.name === Screen.name) ?? screens[0]
    readonly property string displayName: display?.name ?? ""
    readonly property int wide: display?.width || 1920
    readonly property int tall: display?.height || 1080
    readonly property bool floating: !!values.floating && !values.maximized && !values.fullscreen
    readonly property bool fromRight: (values.anchor || "").endsWith("right")
    readonly property bool fromBottom: (values.anchor || "").startsWith("bottom")
    readonly property int w: values.fullscreen || values.maximized ? wide : (values.width ?? Math.round(wide * 0.53))
    readonly property int h: floating ? (values.height ?? Math.round(tall * 0.56)) : tall
    readonly property real posX: floating && values.x != null ? (fromRight ? wide-w-values.x : values.x) : (wide-w)/2
    readonly property real posY: floating && values.y != null ? (fromBottom ? tall-h-values.y : values.y) : (tall-h)/2
    readonly property rect box: dragging ? draft : Qt.rect(posX,posY,w,h)
    property bool dragging: false
    property rect draft

    function clamp(v: real, min: real, max: real): int {
        return Math.round(Math.max(min, Math.min(v,max)));
    }
    function distances(bounds: rect): var {
        return { x:Math.round(fromRight ? wide-bounds.x-bounds.width : bounds.x),
                 y:Math.round(fromBottom ? tall-bounds.y-bounds.height : bounds.y) };
    }
    component Selector: Flow {
        id: selector
        required property string title
        required property string icon
        required property var names
        required property string chosen
        signal pick(string name)
        Layout.fillWidth: true
        spacing: 6
        Row {
            height: Tokens.itemHeight + 4
            spacing: 6
            Glyph { kind: selector.icon; ink: Tokens.muted; size: 16; anchors.verticalCenter: parent.verticalCenter }
            PageText { text: selector.title; anchors.verticalCenter: parent.verticalCenter; rightPadding: 6 }
        }
        Repeater {
            model: [...new Set(["", ...selector.names,selector.chosen])]
            ActionButton {
                required property string modelData
                text: modelData || Tr.t("common.auto")
                selected: selector.chosen === modelData
                width: Math.min(implicitWidth,selector.width)
                Accessible.name: selector.title + " · " + text
                onClicked: selector.pick(modelData)
            }
        }
    }
    Selector {
        title: Tr.t("common.monitor")
        icon: "monitor"
        names: preview.screens.map(s => s.name).filter(Boolean)
        chosen: preview.output
        onPick: name => preview.edited(name ? {output:name,workspace:""} : {output:""})
    }
    Selector {
        title: Tr.t("common.desktop")
        icon: "workspace"
        names: preview.spaces.map(s => s.name).filter(Boolean)
        chosen: preview.workspace
        visible: !!chosen || names.length > 0
        onPick: name => preview.edited(name ? {workspace:name,output:""} : {workspace:""})
    }
    PageText {
        Layout.fillWidth: true
        text: (preview.requested && preview.displayName !== preview.requested ? Tr.t("rulePreview.monitor") : "")
            + (preview.displayName || Tr.t("common.screen")) + "   ·   " + preview.wide + " × " + preview.tall
            + (preview.dragging ? "    /    " + preview.box.width + " × " + preview.box.height : "")
    }
    Item {
        Layout.fillWidth: true
        implicitHeight: Math.min(318,width * preview.tall / preview.wide)
        Rectangle {
            id: canvas
            anchors.centerIn: parent
            readonly property real factor: Math.min(parent.width / preview.wide,parent.height / preview.tall)
            width: preview.wide * factor
            height: preview.tall * factor
            color: Tokens.surface
            clip: true
            Image {
                anchors.fill: parent
                source: preview.wallpaper || Qt.resolvedUrl("../assets/dusk.png")
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(1200,740)
            }
            Rectangle {
                visible: preview.dragging
                anchors.centerIn: parent
                width: 1; height: parent.height
                color: Qt.alpha(Tokens.accent,0.65)
            }
            Rectangle {
                visible: preview.dragging
                anchors.centerIn: parent
                width: parent.width; height: 1
                color: Qt.alpha(Tokens.accent,0.65)
            }
            Item {
                id: frame
                x: preview.box.x * canvas.factor
                y: preview.box.y * canvas.factor
                width: preview.box.width * canvas.factor
                height: preview.box.height * canvas.factor
                Rectangle {
                    anchors.fill: parent
                    radius: (preview.values.radius ?? 12) * canvas.factor
                    color: Tokens.panel
                    opacity: preview.values.opacity ?? 1
                    clip: true
                    Row {
                        anchors.centerIn: parent
                        spacing: 9
                        visible: frame.width > 84 && frame.height > 32
                        Image {
                            id: logo
                            visible: status === Image.Ready
                            source: preview.appIcon ? Quickshell.iconPath(preview.appIcon,true) : ""
                            sourceSize: Qt.size(24,24)
                        }
                        Glyph { visible: !logo.visible; size: 24; kind: "window"; ink: Tokens.accent }
                        PageText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth,Math.max(0,frame.width-60))
                            text: preview.appName || Tr.t("common.window")
                            color: Tokens.text
                            font.weight: Font.DemiBold
                        }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: (preview.values.radius ?? 12) * canvas.factor
                    color: "transparent"
                    border.color: Tokens.accent
                    border.width: 1
                }
                Handle {
                    objectName: "ruleMove"
                    anchors.fill: parent
                    corner: -1
                }
                Repeater {
                    model: preview.floating ? 4 : 0
                    Handle {
                        required property int index
                        objectName: "ruleCorner"+index
                        corner: index
                        width: 20; height: 20
                        x: (west ? 0 : frame.width) - width/2
                        y: (north ? 0 : frame.height) - height/2
                        Rectangle {
                            anchors.centerIn: parent
                            width: 9; height: 9
                            color: Tokens.accent
                            border.color: Tokens.panel
                            radius: 3
                        }
                    }
                }
            }
        }
    }
    component Handle: MouseArea {
        id: grip
        required property int corner
        readonly property bool west: corner % 2 === 0
        readonly property bool north: corner < 2
        property point start
        property rect original
        enabled: preview.floating
        preventStealing: true
        cursorShape: corner < 0 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                    : west === north ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
        onPressed: mouse => {
            start = mapToItem(canvas,mouse.x,mouse.y);
            original = preview.box;
        }
        onPositionChanged: mouse => {
            if (!pressed || canvas.factor <= 0) return;
            const p = mapToItem(canvas,mouse.x,mouse.y);
            const dx = (p.x-start.x)/canvas.factor;
            const dy = (p.y-start.y)/canvas.factor;
            const o = original;
            if (corner < 0) {
                preview.draft = Qt.rect(preview.clamp(o.x+dx,0,preview.wide-o.width),
                                        preview.clamp(o.y+dy,0,preview.tall-o.height),o.width,o.height);
            } else {
                const minW = Math.min(120,o.width);
                const minH = Math.min(80,o.height);
                const l = west ? preview.clamp(o.x+dx,0,o.x+o.width-minW) : o.x;
                const t = north ? preview.clamp(o.y+dy,0,o.y+o.height-minH) : o.y;
                const r = west ? o.x+o.width : preview.clamp(o.x+o.width+dx,l+minW,preview.wide);
                const b = north ? o.y+o.height : preview.clamp(o.y+o.height+dy,t+minH,preview.tall);
                preview.draft = Qt.rect(l,t,Math.round(r-l),Math.round(b-t));
            }
            preview.dragging = true;
        }
        onCanceled: preview.dragging = false
        onReleased: {
            if (!preview.dragging) return;
            const patch = preview.distances(preview.draft);
            if (corner >= 0) {
                patch.width = preview.draft.width;
                patch.height = preview.draft.height;
            }
            preview.edited(patch);
            preview.dragging = false;
        }
    }
    component Dimension: ColumnLayout {
        id: dim
        required property string key
        required property string label
        Layout.fillWidth: true
        Layout.preferredWidth: 100
        PageText { text: dim.label }
        Field {
            objectName: "ruleDimension_"+dim.key
            Layout.fillWidth: true
            Accessible.name: dim.label
            placeholderText: Tr.t("common.auto")
            validator: IntValidator { bottom: 1; top: 65535 }
            text: preview.values[dim.key]?.toString() ?? ""
            onTextEdited: {
                if (!text || acceptableInput) preview.edited({[dim.key]:text ? Number.fromLocaleString(Qt.locale(),text) : null});
            }
            onActiveFocusChanged: if (!activeFocus && text && !acceptableInput)
                text = Qt.binding(() => preview.values[dim.key]?.toString() ?? "");
        }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: preview.floating
        Dimension { key: "width"; label: Tr.t("rulePreview.widthPx") }
        Dimension { key: "height"; label: Tr.t("rulePreview.heightPx") }
        ActionButton {
            Layout.alignment: Qt.AlignBottom
            text: Tr.t("rulePreview.reset")
            enabled: preview.values.x != null || preview.values.y != null
            onClicked: preview.edited({x:null,y:null})
        }
    }
    RowLayout {
        Layout.fillWidth: true
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: preview.floating ? Tr.t("rulePreview.dragWindowPositionScreenShown")
                                 : Tr.t("rulePreview.sizeMode")
        }
        ActionButton {
            visible: !preview.floating
            text: Tr.t("rulePreview.floatWindow")
            onClicked: preview.edited({floating:true,fullscreen:null,maximized:null})
        }
    }
}
