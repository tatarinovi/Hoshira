pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../modules"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    property ThemeWave themeWave: null
    readonly property var prefs: link.preferences
    spacing: 16
    property int part: 0
    StylePreview { id: preview; link: page.link; visible: !appearance.editing }
    SettingsGroup {
        visible: page.part === 0
        heading: Tr.t("stylePage.components")
        icon: "panels"
        SettingChoices {
            title: Tr.t("common.appearance")
            options: [["classic", "Hoshira"], ["expressive", Tr.t("stylePage.expressive")]]
            current: page.prefs.component_style ?? "classic"
            onChosen: value => page.link.setOption("component_style", value)
        }
        SettingChoices {
            title: Tr.t("zones.panelMode")
            options: [["dynamic", Tr.t("zones.dynamic")], ["line", Tr.t("zones.line")]]
            current: page.link.panelMode ?? "dynamic"
            onChosen: value => page.link.send({v:1, op:"set", key:"panel_mode", value})
        }
        SettingChoices {
            title: Tr.t("stylePage.placement")
            options: [[false, Tr.t("stylePage.inset")], [true, Tr.t("stylePage.edge")]]
            current: page.prefs.edge_attached ?? false
            onChosen: value => page.link.setOption("edge_attached", value)
        }
    }
    SettingsGroup {
        visible: page.part === 0
        heading: Tr.t("common.theme")
        icon: "brightness"
        SettingChoices {
            title: Tr.t("common.switchTheme")
            options: [["manual",Tr.t("stylePage.manual")],["schedule",Tr.t("stylePage.schedule")],["wallpaper",Tr.t("stylePage.wallpaper")]]
            current: page.prefs.theme_mode ?? "manual"
            onActivated: (mode, control) => {
                if (page.themeWave) page.themeWave.change(control, {theme_mode:mode});
                else page.link.setOption("theme_mode", mode);
            }
        }
        RowLayout {
            visible: page.prefs.theme_mode === "schedule"
            Repeater {
                model: [[Tr.t("common.light"),"light_start",480],[Tr.t("common.dark"),"dark_start",1170]]
                RowLayout {
                    id: timeRow
                    required property var modelData
                    readonly property int minutes: page.prefs[modelData[1]] ?? modelData[2]
                    readonly property int other: modelData[1] === "light_start"
                        ? page.prefs.dark_start ?? 1170 : page.prefs.light_start ?? 480
                    readonly property string formatted: String(Math.floor(minutes/60)).padStart(2,"0")+":"+String(minutes%60).padStart(2,"0")
                    PageText {text:timeRow.modelData[0]}
                    Field {
                        id: time
                        objectName: timeRow.modelData[1]
                        Layout.preferredWidth: 96
                        text: timeRow.formatted
                        Accessible.name: timeRow.modelData[0] + Tr.t("common.clockMinutes")
                        maximumLength:5
                        validator: RegularExpressionValidator {regularExpression: /([01][0-9]|2[0-3]):[0-5][0-9]/}
                        readonly property int candidate: acceptableInput ? Number(text.slice(0,2))*60 + Number(text.slice(3)) : -1
                        readonly property bool valid: acceptableInput && candidate !== timeRow.other
                        color: valid ? Tokens.text : Tokens.warning
                        Hint {
                            showing: time.activeFocus && time.acceptableInput && !time.valid
                            text: Tr.t("stylePage.selectTimeDark")
                        }
                        onActiveFocusChanged: if (!activeFocus && !valid) text = Qt.binding(() => timeRow.formatted)
                        onEditingFinished: {
                            if (valid && candidate !== timeRow.minutes)
                                page.link.setOption(timeRow.modelData[1], candidate);
                            text = Qt.binding(() => timeRow.formatted);
                        }
                    }
                    ResetButton {
                        field:time.Accessible.name
                        enabled:timeRow.minutes!==timeRow.modelData[2]
                        hint: timeRow.other === timeRow.modelData[2] ? Tr.t("common.resetTime") : Tr.t("common.defaultValue")
                        onClicked: {
                            if (timeRow.other === timeRow.modelData[2])
                                page.link.send({v:1,op:"set",key:"preferences",value:{light_start:480,dark_start:1170}});
                            else page.link.setOption(timeRow.modelData[1],timeRow.modelData[2]);
                        }
                    }
                }
            }
        }
        PageText {
            visible: page.prefs.theme_mode === "wallpaper"
            text: Tr.t("stylePage.brightnessWallpaperScreen")
        }
        SettingChoices {
            visible: (page.prefs.theme_mode ?? "manual") === "manual"
            title: Tr.t("common.theme")
            options: [["dark",Tr.t("common.dark")],["light",Tr.t("common.light")]]
            current: page.prefs.theme ?? "dark"
            onActivated: (choice, control) => {
                if (page.themeWave) page.themeWave.change(control, {theme:choice});
                else page.link.setOption("theme", choice);
            }
        }
    }
    SettingsGroup {
        id: theme
        Accessible.name: sourceTitle.text
        visible: page.part === 0
        heading: ""
        icon: "palette"
        readonly property bool autoAccent: !!page.prefs.auto_accent
        readonly property bool autoGlass: Tokens.expressive ? autoAccent : !!page.prefs.auto_tint
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Glyph { kind: "palette"; size: 18; ink: Tokens.muted }
            PageText {
                Layout.fillWidth: true
                id: sourceTitle
                text: Tr.t("common.colorSource")
                heading: true
                wrapMode: Text.Wrap
            }
            ActionButton {
                text: Tr.t("common.fromWallpaper")
                Accessible.role: Accessible.RadioButton
                selected: theme.autoAccent && theme.autoGlass
                onClicked: theme.choose(true)
            }
            ActionButton {
                text: Tr.t("common.manual")
                Accessible.role: Accessible.RadioButton
                selected: !theme.autoAccent && !theme.autoGlass
                onClicked: theme.choose(false)
            }
            ResetButton {
                field: sourceTitle.text
                enabled: theme.autoAccent || theme.autoGlass
                hint: Tr.t("common.manual")
                onClicked: theme.choose(false)
            }
        }
        WallpaperPalette {
            id: swatches
            source: theme.visible && theme.autoAccent && theme.autoGlass ? preview.wallpaperUrl : ""
        }
        function choose(automatic: bool): void {
            if (Tokens.expressive) page.link.setOption("auto_accent", automatic);
            else page.link.send({v:1, op:"set", key:"preferences", value:{auto_accent:automatic, auto_tint:automatic}});
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Tokens.text, 0.10); Layout.topMargin: 8; Layout.bottomMargin: 8 }
        RowLayout {
            visible: theme.autoAccent && theme.autoGlass
            Layout.fillWidth: true
            spacing: 8
            PageText {
                text: Tr.t("stylePage.paletteWallpaper")
                color: Tokens.text
                font.pixelSize: Tokens.body
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            Repeater {
                // Sample the full range, including lighter and less frequent colours.
                model: {
                    const colors = swatches.colors;
                    if (colors.length <= 6) return colors;
                    return [0,1,2,3,4,5].map(i => colors[Math.round(i * (colors.length - 1) / 5)]);
                }
                Rectangle {
                    id: swatch
                    required property color modelData
                    required property int index
                    implicitWidth: 30
                    implicitHeight: 30
                    radius: 15
                    color: modelData
                    border.color: Tokens.divider
                    Accessible.name: Tr.t("stylePage.color") + (index + 1) + " · " + modelData
                    HoverHandler {id: hover}
                    Hint {showing: hover.hovered; text: swatch.Accessible.name}
                }
            }
        }
        PaletteRow {
            objectName: "accent"
            visible: !theme.autoAccent
            title: Tr.t("common.accent")
            current: Tokens.sourceAccent.toString()
            colors: ["#a8e6d2","#8bd3ff","#c1b2ff","#f2accc","#ffbb95","#f5d686"]
            onChosen: hex => page.link.setOption("accent",hex)
        }
        PaletteRow {
            objectName: "tint"
            visible: !Tokens.expressive && !Tokens.liquidGlass && !theme.autoGlass
            title: Tr.t("common.tintGlass")
            current: Tokens.sourceTint.toString()
            colors: ["#242d3b","#172132","#162c29","#30283e","#3c2b31","#17191e"]
            onChosen: hex => page.link.setOption("tint",hex)
        }
        Rectangle { visible: !Tokens.expressive; Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Tokens.text, 0.10); Layout.topMargin: 8; Layout.bottomMargin: 8 }
        SettingRange {
            visible: !Tokens.expressive && !Tokens.liquidGlass
            title: Tr.t("common.opacityBackground")
            minimum: 0
            maximum: 100
            suffix: " %"
            current: page.link.surfaceOpacity
            resetValue: 62
            onEdited: value => page.link.send({v:1, op:"set", key:"surface_opacity", value:Math.round(value)})
        }
        GlassChoices {
            visible: !Tokens.expressive
            wallpaperUrl: preview.wallpaperUrl
            liquidAvailable: page.link.umbriel
            enabled: !page.link.liquidBusy
            current: page.prefs.glass_material === "liquid-glass" && !page.link.liquidReady
                ? "classic" : (page.prefs.glass_material ?? "classic")
            onChosen: material => {
                if (material === "liquid-glass") page.link.prepareLiquid(true);
                else {
                    page.link.liquidIssue = "";
                    page.link.setOption("glass_material", material);
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: !Tokens.expressive && page.link.umbriel && (!Tokens.liquidGlass || !!page.link.liquidIssue)
            wrapMode: Text.Wrap
            color: page.link.liquidIssue ? Tokens.warning : Tokens.muted
            text: page.link.liquidIssue || (page.link.liquidBusy ? Tr.t("common.check") : Tr.t("glassChoices.setup"))
        }
    }
    LiquidControls {
        link: page.link
        visible: theme.visible && Tokens.liquidGlass && !!page.link.liquidControls
    }
    RowLayout {
        visible: theme.visible && !Tokens.expressive && (theme.autoAccent || theme.autoGlass)
        Layout.fillWidth: true
        Layout.margins: 4
        spacing: 12
        Glyph { kind: "info"; ink: Tokens.muted; Layout.alignment: Qt.AlignTop }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: theme.autoAccent !== theme.autoGlass
                ? (theme.autoAccent ? Tr.t("stylePage.accentWallpaperBackgroundManual") : Tr.t("stylePage.backgroundWallpaperAccentManual"))
                : Tr.t("stylePage.colorsWallpaperScreen")
        }
    }
    SettingsGroup {
        visible: page.part === 1
        heading: ""
        icon: "settings"
        Appearance { id: appearance; link: page.link; Layout.fillWidth: true }
    }
    SettingsGroup {
        heading: Tr.t("stylePage.sizesSpacing")
        icon: "effects"
        visible: page.part === 1 && !appearance.editing
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    [Tr.t("common.sizeText"),"text_size",12,17,14," px"],
                    [Tr.t("common.radiusCorners"),"radius",0,20,12," px"],
                    [Tr.t("common.spacing"),"spacing",6,12,8," px"]
                ]
                SettingRange {
                    required property var modelData
                    title: modelData[0]; minimum: modelData[2]; maximum: modelData[3]; suffix: modelData[5]
                    current: page.prefs[modelData[1]] ?? modelData[4]
                    resetValue: modelData[4]
                    onEdited: number => page.link.setOption(modelData[1], Math.round(number))
                }
            }
        }
    }
    ActionButton {
        visible: !appearance.editing && (Tokens.light || (page.prefs.theme_mode ?? "manual") !== "manual" || (page.prefs.light_start ?? 480)!==480 || (page.prefs.dark_start ?? 1170)!==1170 || appearance.fontsChanged || page.link.surfaceOpacity !== 62 || !!page.prefs.auto_accent || !!page.prefs.auto_tint
            || page.prefs.accent !== "#a8e6d2" || page.prefs.tint !== "#242d3b" || page.prefs.text_size !== 14
            || Tokens.expressive || Tokens.edgeAttached || page.prefs.radius !== 12 || page.prefs.spacing !== 8 || (page.prefs.glass_material ?? "classic") !== "classic")
        text: Tr.t("stylePage.restoreAppearanceDefault")
        Layout.alignment: Qt.AlignRight
        onClicked: page.link.send({v:1, op:"set",key:"reset_appearance",value:true})
    }
}
