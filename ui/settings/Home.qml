pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    required property StatusService indicators
    signal navigate(int index, string label, int tab)
    readonly property string wallpaper: link.wallpapers[Screen.name] ?? link.wallpapers["*"] ?? ""
    readonly property var network: indicators.rows.find(r => ["wifi", "wired", "offline"].includes(r.icon))
    readonly property var keyboards: link.desktop?.keyboard_layouts ?? []
    readonly property bool automatic: !!link.preferences.auto_accent
    spacing: 10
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
        implicitHeight: Math.round(Math.max(152, Math.min(232, page.width * 0.30)))
        radius: Tokens.radius + 5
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
            objectName: "profileInfo"
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 17
            width: Math.min(parent.width - 34, implicitWidth)
            spacing: 14
            Rectangle {
                implicitWidth: Math.round(Math.min(104, page.width * 0.15))
                implicitHeight: implicitWidth
                radius: width / 2
                color: "white"
                Rounded {
                    anchors.fill: parent
                    anchors.margins: 3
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
                            font.pixelSize: 32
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
                        onVisibleChanged: if (visible) loadImage(avatar.source)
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
                Layout.minimumWidth: 0
                Layout.fillWidth: true
                spacing: 3
                PageText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    heading: true
                    text: page.link.account.username
                    color: "white"
                    font.pixelSize: 25 + Tokens.delta
                }
                PageText {
                    Layout.fillWidth: true
                    text: page.link.account.hostname
                    color: "white"
                    font.pixelSize: Tokens.subtitle
                    visible: !!text
                }
            }
        }
    }

    component Section: PageText {
        Layout.topMargin: 8
        heading: true
        font.pixelSize: 21 + Tokens.delta
    }
    Section { text: "Быстрые настройки" }
    ShortcutRow {
        visible: page.link.umbriel
        text: "Приватность"
        glyph: "shield"
        detail: page.link.privacyActive ? "Постоянное скрытие на всех экранах" : "Скрытие выключено"
        onClicked: page.navigate(26, "Приватность", -1)
    }
    GridLayout {
        Layout.fillWidth: true
        columns: page.width < 510 + 12 * Tokens.delta ? 1 : 2
        columnSpacing: 12
        uniformCellWidths: true
        SettingsGroup {
            heading: "Тема"
            icon: "monitor"
            RowLayout {
                spacing: 4
                Repeater {
                    model: [["light", "Светлая"], ["dark", "Тёмная"]]
                    ActionButton {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        text: modelData[1]
                        selected: Tokens.light === (modelData[0] === "light")
                        onClicked: page.link.send({v:1,op:"set",key:"preferences",value:{theme:modelData[0],theme_mode:"manual"}})
                    }
                }
            }
        }
        SettingsGroup {
            heading: "Акцент"
            icon: "palette"
            ActionButton {
                Layout.fillWidth: true
                visible: page.automatic
                text: "Из обоев"
                trailingGlyph: "next"
                leadingGlyph: "wallpaper"
                onClicked: page.navigate(0, "Источник цветов", -1)
            }
            RowLayout {
                visible: !page.automatic
                spacing: 6
                Repeater {
                    model: ["#a8e6d2", "#8bd3ff", "#c1b2ff", "#f2accc", "#ffbb95", "#f5d686"]
                    ActionButton {
                        id: swatch
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        text: "Акцент " + modelData
                        contentItem: Item {}
                        selected: Tokens.sourceAccent.toString() === modelData
                        onClicked: if (!page.automatic) page.link.setOption("accent", modelData)
                        background: Rectangle {
                            color: "transparent"
                            radius: 11
                            border.width: swatch.selected || swatch.visualFocus || swatch.hovered ? 2 : 0
                            border.color: swatch.selected || swatch.visualFocus ? Tokens.text : Tokens.divider
                            Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 8; color: swatch.modelData }
                        }
                    }
                }
            }
        }
    }
    Section { text: "Рабочее место" }
    component ShortcutRow: ActionButton {
        id: shortcut
        required property string glyph
        required property string detail
        implicitHeight: 50 + Tokens.delta
        Layout.fillWidth: true
        leftPadding: 17
        rightPadding: 17
        Accessible.name: text + " · " + detail
        contentItem: RowLayout {
            spacing: 13
            Glyph { kind: shortcut.glyph }
            PageText { heading: true; text: shortcut.text }
            PageText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                horizontalAlignment: Text.AlignRight
                font.pixelSize: Tokens.body
                text: shortcut.detail
            }
            Glyph { kind: "next"; size: 16 }
        }
    }
    ShortcutRow {
        text: "Мониторы"
        glyph: "monitor"
        readonly property int count: Quickshell.screens.length
        detail: count + (count === 1 ? " экран" : count >= 2 && count <= 4 ? " экрана" : " экранов")
        onClicked: page.navigate(4, "", -1)
    }
    ShortcutRow {
        text: "Сеть"
        glyph: page.network?.icon ?? "wifi"
        detail: page.network?.icon === "wired" ? page.network.title : page.network?.value ?? "Недоступно"
        onClicked: page.navigate(16, "", -1)
    }
    ShortcutRow {
        text: "Раскладки"
        glyph: "keyboard"
        detail: page.keyboards.map(name => page.indicators.layoutLabel(name)).join(" · ") || page.indicators.layoutLabel(page.indicators.keyboard) || "Недоступно"
        onClicked: page.navigate(11, page.link.umbriel ? "Настройки Umbriel" : "Раскладки XKB", 0)
    }
}
