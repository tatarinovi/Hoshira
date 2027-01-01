pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"
import "../services"

// One click-through surface for all OSDs. Only the visible card is part of the native lens.
GlassWindow {
    id: overlay
    required property StatusService service
    required property string displayName
    required property bool blocked
    readonly property CoreLink link: service.notices.link
    readonly property var options: link.preferences.osd ?? ({})
    readonly property int slot: options.position ?? 4
    property string output: ""
    property string kind: "keyboard"
    property int level: 0
    property bool muted: false
    readonly property bool language: kind === "keyboard"
    function present(type: string, value: int, silent: bool, target: string, preview: bool): void {
        if (blocked || (!preview && options[type] === false)) return;
        const names = Quickshell.screens.map(s => s.name);
        finish.stop();
        kind = type;
        level = value;
        muted = silent;
        output = [options.output, target, displayName].find(n => n && names.includes(n)) ?? names[0] ?? "";
        lifetime.restart();
    }
    onBlockedChanged: if (blocked) output = ""
    screen: Quickshell.screens.find(s => s.name === output) ?? Quickshell.screens[0] ?? null
    requestedVisible: !!output && !blocked
    liquidRegion: Region {
        x: Math.round((overlay.width - width) / 2)
        y: Math.round((overlay.height - height) / 2)
        width: osd.opacity > 0 ? Math.round(osd.width * osd.scale) : 0
        height: Math.round(osd.height * osd.scale)
        radius: Math.round(osd.radius * osd.scale)
    }
    WlrLayershell.layer: WlrLayer.Overlay
    normalNamespace: "hoshira-keyboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    color: "transparent"
    anchors.left: slot % 3 === 0
    anchors.right: slot % 3 === 2
    anchors.top: slot < 3
    anchors.bottom: slot >= 6
    // qmllint disable missing-property
    margins.left: anchors.left ? 18 : 0
    margins.right: anchors.right ? 18 : 0
    margins.top: anchors.top ? 60 : 0
    margins.bottom: anchors.bottom ? 60 : 0
    // qmllint enable missing-property
    implicitWidth: 192
    implicitHeight: implicitWidth
    OsdEvents {
        media: overlay.service.media
        keyboard: overlay.service.keyboard
        onChanged: (kind, level, muted) => overlay.present(kind, level, muted, "", false)
    }
    Connections {
        target: overlay.service.backlight
        function onLevelConfirmed(output: string, level: int): void {
            overlay.present("brightness", level, false, output, false);
        }
    }
    Connections {
        target: overlay.link
        function onPreviewOsd(kind: string): void {
            overlay.present(kind, 64, false, "", true);
        }
    }
    Timer { id: lifetime; interval: overlay.options.duration_ms ?? 950; onTriggered: finish.restart() }
    Timer { id: finish; interval: Math.max(1, Tokens.keyboardFade); onTriggered: overlay.output = "" }
    Rectangle {
        id: osd
        anchors.fill: parent
        anchors.margins: 6
        radius: Tokens.corner(32)
        antialiasing: true
        color: Tokens.liquidGlass ? "transparent" : Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.tint, 0.90)
        scale: Tokens.reducedMotion ? 1 : 0.93 + 0.07 * opacity
        opacity: lifetime.running ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: lifetime.running ? Tokens.keyboardReveal : Tokens.keyboardFade
                easing.type: lifetime.running ? Easing.OutCubic : Easing.InQuad
            }
        }
        Text {
            visible: overlay.language
            anchors.horizontalCenter: parent.horizontalCenter
            y: 22
            height: 94
            verticalAlignment: Text.AlignVCenter
            color: Tokens.text
            text: overlay.service.layoutLabel(overlay.service.keyboard || "English (US)")
            textFormat: Text.PlainText
            font.family: Tokens.headingFont
            font.pixelSize: 72
            font.weight: Font.DemiBold
        }
        Glyph {
            visible: !overlay.language
            anchors.horizontalCenter: parent.horizontalCenter
            y: 22
            size: 78
            stroke: 1.55
            kind: overlay.language ? "sound" : overlay.kind
            muted: overlay.muted
            ink: Tokens.text
        }
        Row {
            visible: !overlay.language
            anchors.horizontalCenter: parent.horizontalCenter
            y: 116
            spacing: 2
            Repeater {
                model: 18
                Rectangle {
                    required property int index
                    width: 6
                    height: 14
                    radius: 2
                    color: !overlay.muted && index < Math.round(overlay.level * 0.18)
                         ? Tokens.accent : Qt.alpha(Tokens.text, 0.23)
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: overlay.language ? 118 : 139
            width: parent.width - 14
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            text: overlay.language
                ? (({"Russian":Tr.t("common.russian"), "English (US)":"English (US)", "German":"Deutsch", "French":"Français", "Ukrainian":Tr.t("common.ukrainian")})[overlay.service.keyboard] ?? (overlay.service.keyboard || "English (US)"))
                : overlay.muted ? Tr.t("common.offShort") : overlay.level + "%"
            textFormat: Text.PlainText
            color: overlay.language ? Tokens.muted : Tokens.text
            font.family: overlay.language ? Tokens.uiFont : Tokens.numberFont
            font.pixelSize: 20
            font.weight: Font.Medium
        }
    }
}
