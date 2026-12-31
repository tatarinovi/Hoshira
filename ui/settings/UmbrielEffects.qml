pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: page
    required property var source
    required property var link
    Layout.fillWidth: true
    enabled: source.ready && !source.busy
    spacing: 16

    SettingsGroup {
        heading: Tr.t("common.backgroundBlur")
        icon: "effects"
        description: Tr.t("umbrielEffects.windowsApps")
        UmbrielMotionToggle {
            id: blur
            source: page.source
            path: "appearance.blur.enabled"
            text: Tr.t("common.blurBackground")
            fallback: true
        }
        ColumnLayout {
            Layout.fillWidth: true
            visible: blur.current
            spacing: Math.max(6, Tokens.gap)
            UmbrielMotionToggle {
                source: page.source
                path: "appearance.blur.client_requests"
                text: Tr.t("umbrielEffects.allowAppsBlur")
                fallback: true
            }
            UmbrielMotionToggle {
                source: page.source
                path: "appearance.blur.optimized"
                text: Tr.t("umbrielEffects.blurOnlyWallpaper")
                fallback: true
            }
            UmbrielMotionNumber {
                source: page.source
                path: "appearance.blur.radius"
                title: Tr.t("umbrielEffects.radius")
                maximum: 100
                fallback: 5
            }
            UmbrielMotionNumber {
                source: page.source
                path: "appearance.blur.passes"
                title: Tr.t("common.passes")
                maximum: 8
                fallback: 2
            }
            Repeater {
                model: [
                    ["brightness", Tr.t("common.brightness"), 0.9, 200],
                    ["contrast", Tr.t("common.contrast"), 0.9, 200],
                    ["saturation", Tr.t("common.saturation"), 1.1, 200],
                    ["noise", Tr.t("umbrielEffects.noise"), 0.02, 100]
                ]
                UmbrielMotionNumber {
                    required property var modelData
                    source: page.source
                    path: "appearance.blur." + modelData[0]
                    title: modelData[1]
                    fallback: modelData[2]
                    maximum: modelData[3]
                    percent: true
                    decimals: 2
                }
            }
        }
    }

    SettingsGroup {
        heading: Tr.t("common.filters")
        icon: "palette"
        description: Tr.t("umbrielEffects.fileRules")
        UmbrielMotionPreset {
            id: borderEffect
            source: page.source
            path: "effects.border"
            kind: "border"
            title: Tr.t("common.bordersWindows")
            bundled: [["pulse", Tr.t("umbrielEffects.pulse")], ["audio", Tr.t("umbrielEffects.audio")]]
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: borderEffect.current === "audio"
            text: Tr.t("umbrielEffects.needSourceEffectAudioV2")
        }
        UmbrielMotionToggle {
            source: page.source
            path: "effects.border_unfocused"
            text: Tr.t("umbrielEffects.bordersWindows")
            fallback: false
        }
        UmbrielMotionPreset {
            source: page.source
            path: "effects.window"
            kind: "window"
            title: Tr.t("umbrielEffects.contentWindows")
            bundled: [["scanlines", Tr.t("umbrielEffects.scanlines")]]
        }
        UmbrielMotionPreset {
            source: page.source
            path: "effects.cursor"
            kind: "cursor"
            title: Tr.t("common.cursor")
            bundled: [["glow", Tr.t("common.glow")], ["trail", Tr.t("umbrielEffects.trail")], ["trail-path", Tr.t("umbrielEffects.trailPath")]]
        }
        UmbrielMotionPreset {
            source: page.source
            path: "effects.screen"
            kind: "screen"
            title: Tr.t("common.wholeScreen")
            bundled: [["vignette", Tr.t("umbrielEffects.vignette")]]
        }
        UmbrielMotionNumber {
            source: page.source
            path: "effects.max_fps"
            title: Tr.t("umbrielEffects.frequency")
            maximum: 240
            fallback: 0
            suffix: Tr.t("umbrielEffects.fps")
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("umbrielEffects.value0FrequencyMonitor")
        }
    }

    SettingsGroup {
        heading: Tr.t("common.captureScreen")
        icon: "capture"
        description: Tr.t("umbrielEffects.filterSelectedMonitor")
        UmbrielMotionPreset {
            source: page.source
            path: "effects.screen_cast"
            kind: "screen"
            title: Tr.t("umbrielEffects.filter")
            bundled: [["vignette", Tr.t("umbrielEffects.vignette")]]
        }
        UmbrielMotionToggle {
            source: page.source
            path: "effects.in_capture"
            text: Tr.t("umbrielEffects.enableFiltersScreenshots")
            fallback: false
        }
    }
}
