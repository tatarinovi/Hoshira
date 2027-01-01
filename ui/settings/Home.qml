pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import "../design"
import "../services"
import "Navigation.js" as Nav

ColumnLayout {
    id: page
    required property CoreLink link
    property ThemeWave themeWave: null
    required property StatusService indicators
    required property var recent
    signal navigate(int index, string label, int tab)
    readonly property string wallpaper: link.wallpapers[Screen.name] ?? link.wallpapers["*"] ?? ""
    readonly property var network: indicators.rows.find(r => ["wifi", "wired", "offline"].includes(r.icon))
    readonly property var keyboards: link.desktop?.keyboard_layouts ?? []
    readonly property bool automatic: !!link.preferences.auto_accent
    spacing: 12
    Component.onCompleted: link.account.refresh()

    // Clip the photo and the contrast gradient together, including on bright wallpapers.
    component Rounded: Item {
        id: frame
        required property int radius
        clip: true
        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software && radius > 0
        layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; autoPaddingEnabled: false }
        Rectangle {
            id: mask
            anchors.fill: parent
            visible: false
            radius: frame.radius
            layer.enabled: frame.layer.enabled
        }
    }

    Rounded {
        id: banner
        Layout.fillWidth: true
        implicitHeight: Math.max(120, Math.min(184, Math.round(page.width / 20) * 4))
        radius: Tokens.corner(Tokens.expressive ? 28 : 16)
        Image {
            id: picture
            objectName: "homeWallpaper"
            anchors.fill: parent
            asynchronous: true
            retainWhileLoading: true
            sourceSize: Qt.size(1440, 720)
            readonly property url builtin: Qt.resolvedUrl("../assets/dusk.png")
            property string failedPath: ""
            source: page.wallpaper && failedPath !== page.wallpaper
                ? "file://" + page.wallpaper.split("/").map(encodeURIComponent).join("/") : builtin
            onStatusChanged: if (status === Image.Error && source !== builtin) failedPath = page.wallpaper
            fillMode: Image.PreserveAspectCrop
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop {
                    position: Math.max(0, (profile.y + identity.y - 6) / Math.max(1, banner.height))
                    color: Tokens.overlayScrim
                }
                GradientStop { position: 1; color: Qt.alpha("black", 0.62) }
            }
        }
        Rectangle {
            // Software renderer has no shader masks. Cover the four corners only.
            visible: !banner.layer.enabled
            anchors.fill: parent
            anchors.margins: -banner.radius
            color: "transparent"
            radius: banner.radius * 2
            border.width: banner.radius
            border.color: Tokens.panel
        }
        RowLayout {
            id: profile
            objectName: "profileInfo"
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 16
            width: Math.min(parent.width - 144, implicitWidth)
            spacing: 12
            Rectangle {
                implicitWidth: page.width < 640 ? 64 : 80
                implicitHeight: implicitWidth
                radius: width / 2
                color: "white"
                Rounded {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: width / 2
                    Rectangle {
                        anchors.fill: parent
                        visible: avatar.status !== Image.Ready
                        color: Tokens.panelSelection
                        radius: width / 2
                        PageText {
                            anchors.centerIn: parent
                            heading: true
                            text: page.link.account.username.charAt(0).toUpperCase()
                            typeStyle: MaterialType.headlineLarge
                            font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : 32
                        }
                    }
                    Image {
                        id: avatar
                        readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
                        visible: !software
                        anchors.fill: parent
                        asynchronous: true
                        cache: false
                        source: page.link.account.avatar
                        sourceSize: Qt.size(224, 224)
                        fillMode: Image.PreserveAspectCrop
                    }
                    Canvas {
                        anchors.fill: parent
                        visible: avatar.software && avatar.status === Image.Ready
                        onVisibleChanged: if (visible) {
                            if (isImageLoaded(avatar.source)) requestPaint();
                            else loadImage(avatar.source);
                        }
                        onImageLoaded: requestPaint()
                        onPaint: {
                            if (!visible || !isImageLoaded(avatar.source)) return;
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.beginPath();
                            ctx.arc(width / 2, height / 2, width / 2, 0, Math.PI * 2);
                            ctx.clip();
                            const size = avatar.sourceSize;
                            const scale = width / Math.max(1, Math.min(size.width, size.height));
                            const w = size.width * scale, h = size.height * scale;
                            ctx.drawImage(avatar.source, (width-w)/2, (height-h)/2, w, h);
                        }
                    }
                }
            }
            ColumnLayout {
                id: identity
                Layout.minimumWidth: 0
                Layout.fillWidth: true
                spacing: 4
                PageText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    heading: true
                    text: page.link.account.username
                    color: "white"
                    typeStyle: MaterialType.headlineSmallEmphasized
                    font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : 24 + Tokens.delta
                }
                PageText {
                    Layout.fillWidth: true
                    text: page.link.account.hostname
                    color: "white"
                    typeStyle: MaterialType.bodyLarge
                    font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : Tokens.subtitle
                    visible: !!text
                }
            }
        }
        ActionButton {
            id: wallpaperButton
            anchors { right: parent.right; bottom: parent.bottom; margins: 16 }
            text: Tr.t("common.wallpapers")
            readonly property color ink: Tokens.expressive ? Tokens.primaryContainerInk : "white"
            onClicked: page.navigate(2, "", -1)
            contentItem: RowLayout {
                spacing: 8
                Glyph { kind: "wallpaper"; size: 16; ink: wallpaperButton.ink }
                PageText { typeStyle: MaterialType.labelLarge; text: wallpaperButton.text; color: wallpaperButton.ink }
            }
            background: Rectangle {
                radius: Tokens.expressive ? Tokens.corner(18) : Tokens.radius
                color: Tokens.expressive ? Tokens.primaryContainer : Qt.alpha("black", wallpaperButton.hovered ? 0.75 : 0.55)
                border.color: Tokens.expressive ? Tokens.primaryContainerInk
                    : wallpaperButton.visualFocus ? "white" : Qt.alpha("white", 0.24)
                border.width: Tokens.expressive ? (wallpaperButton.visualFocus ? 2 : wallpaperButton.hovered ? 1 : 0) : 1
            }
        }
    }

    component Section: PageText {
        Layout.topMargin: 4
        heading: true
        typeStyle: MaterialType.titleLarge
        font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : Tokens.title
    }

    GridLayout {
        Layout.fillWidth: true
        columns: page.width < 488 + 12 * Tokens.delta ? 1 : 2
        columnSpacing: 12
        rowSpacing: 12
        uniformCellWidths: true
        SettingsGroup {
            heading: Tr.t("common.theme")
            icon: "brightness"
            RowLayout {
                spacing: 4
                Repeater {
                    model: [["light", Tr.t("common.light")], ["dark", Tr.t("common.dark")]]
                    ActionButton {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        text: modelData[1]
                        Accessible.role: Accessible.RadioButton
                        selected: Tokens.light === (modelData[0] === "light")
                        onClicked: {
                            const patch = {theme:modelData[0], theme_mode:"manual"};
                            if (page.themeWave) page.themeWave.change(this, patch);
                            else page.link.send({v:1, op:"set", key:"preferences", value:patch});
                        }
                    }
                }
            }
        }
        SettingsGroup {
            heading: Tr.t("common.accent")
            icon: "palette"
            ActionButton {
                Layout.fillWidth: true
                visible: page.automatic
                text: Tr.t("common.fromWallpaper")
                trailingGlyph: "next"
                leadingGlyph: "wallpaper"
                onClicked: page.navigate(0, Tr.t("common.colorSource"), -1)
            }
            RowLayout {
                visible: !page.automatic
                spacing: 4
                Repeater {
                    model: ["#a8e6d2", "#8bd3ff", "#c1b2ff", "#f2accc", "#ffbb95", "#f5d686"]
                    ActionButton {
                        id: swatch
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        text: Tr.t("common.accentPrefix") + modelData
                        contentItem: Item {}
                        Accessible.role: Accessible.RadioButton
                        selected: Tokens.sourceAccent.toString() === modelData
                        onClicked: if (!page.automatic) page.link.setOption("accent", modelData)
                        background: Rectangle {
                            color: "transparent"
                            radius: Tokens.radius
                            border.width: swatch.selected || swatch.visualFocus || swatch.hovered ? 2 : 0
                            border.color: swatch.selected || swatch.visualFocus ? Tokens.text : Tokens.divider
                            Rectangle { anchors.fill: parent; anchors.margins: 4; radius: Math.max(0, Tokens.radius - 4); color: swatch.modelData }
                        }
                    }
                }
            }
        }
    }

    Section { visible: page.recent.length > 0; text: Tr.t("common.recent") }
    RowLayout {
        visible: page.recent.length > 0
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: page.recent
            ActionButton {
                id: destination
                required property int index
                required property var modelData
                readonly property int pageId: modelData.index
                readonly property var info: pageId === 0 ? Nav.styleViews[modelData.tab] : Nav.pages[pageId]
                objectName: "recent-" + index
                text: info[0]
                leadingGlyph: page.width < 640 ? "" : info[pageId === 0 ? 1 : 2]
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                Layout.maximumWidth: 280
                Hint { showing: destination.hovered || destination.visualFocus; text: destination.text }
                onClicked: page.navigate(pageId, "", modelData.tab)
            }
        }
    }

    Section { text: Tr.t("home.quickAccess") }
    component ShortcutRow: ActionButton {
        id: shortcut
        required property string glyph
        required property string detail
        implicitHeight: Math.max(60 + 2 * Tokens.delta, contentItem.implicitHeight + 12)
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        leftPadding: 16
        rightPadding: 16
        Accessible.description: detail
        Hint { showing: (shortcut.hovered || shortcut.visualFocus) && value.truncated; text: shortcut.detail }
        contentItem: RowLayout {
            spacing: 12
            Glyph { kind: shortcut.glyph; size: 20; ink: Tokens.muted }
            ColumnLayout {
                spacing: 2
                Layout.fillWidth: true
                PageText {
                    Layout.fillWidth: true
                    heading: true
                    typeStyle: MaterialType.titleSmall
                    font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : Tokens.body
                    text: shortcut.text
                }
                PageText {
                    id: value
                    Layout.fillWidth: true
                    color: Tokens.expressive ? Tokens.muted : Qt.alpha(Tokens.text, 0.74)
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    text: shortcut.detail
                }
            }
            Glyph { kind: "next"; size: 16; ink: Tokens.muted }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        uniformCellWidths: true
        columnSpacing: 12
        rowSpacing: 8
        ShortcutRow {
            text: Tr.t("common.monitors")
            glyph: "monitor"
            readonly property int count: Quickshell.screens.length
            detail: Tr.count("home.screenCount", count)
            onClicked: page.navigate(4, "", -1)
        }
        ShortcutRow {
            text: Tr.t("common.sound")
            glyph: "sound"
            detail: page.indicators.rows.find(r => r.icon === "sound")?.value || Tr.t("common.outputsAndMics")
            onClicked: page.navigate(Nav.audio, "", -1)
        }
        ShortcutRow {
            text: Tr.t("common.network")
            glyph: page.network?.icon ?? "wifi"
            detail: page.network?.icon === "wired" ? page.network.title : page.network?.value ?? Tr.t("home.profilesVpn")
            onClicked: page.navigate(16, "", -1)
        }
        ShortcutRow {
            text: Tr.t("common.layouts")
            glyph: "keyboard"
            detail: page.keyboards.map(name => page.indicators.layoutLabel(name)).join(" · ") || page.indicators.layoutLabel(page.indicators.keyboard) || Tr.t("common.keyboard")
            onClicked: page.navigate(11, Tr.t("common.layoutsXkb"), 0)
        }
        ShortcutRow {
            text: Tr.t("common.notifications")
            readonly property bool quiet: page.link.quiet || page.indicators.rows.some(r => r.icon === "quiet")
            glyph: quiet ? "quiet" : "bell"
            detail: quiet ? Tr.t("common.doNotDisturb") : Tr.t("common.bannersSounds")
            onClicked: page.navigate(9, "", -1)
        }
        ShortcutRow {
            text: Tr.t("common.privacy")
            glyph: "shield"
            detail: page.link.privacySummary
            onClicked: page.navigate(26, page.link.umbriel ? Tr.t("common.privacy") : Tr.t("common.sharingPrivacy"), -1)
        }
    }
}
