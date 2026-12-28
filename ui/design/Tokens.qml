pragma Singleton
import QtQuick
import "Tone.js" as Tone

QtObject {
    property var prefs: ({})
    property int minuteOfDay: 0
    property real wallpaperLuma: -1
    readonly property bool light: Tone.isLight(prefs, minuteOfDay, wallpaperLuma)
    // Test relative luminance, since even at equal HSL lightness yellow and blue
    // have very different contrast on a pale selection. Only recompute on changes.
    function readableAccent(pigment: color): color {
        if (!light || brightness(pigment) <= 0.083) return pigment;
        const hue = Math.max(0, pigment.hslHue);
        let low = 0, high = pigment.hslLightness;
        for (let i = 0; i < 9; i++) {
            const mid = (low + high) / 2;
            if (brightness(Qt.hsla(hue, pigment.hslSaturation, mid, 1)) <= 0.083)
                low = mid;
            else high = mid;
        }
        return Qt.hsla(hue, pigment.hslSaturation, low, 1);
    }
    property color wallpaperAccent: "#a8e6d2"
    property color wallpaperSecondary: "transparent"
    // A cool/warm contrast for monochrome wallpapers and manual palettes.
    readonly property color secondaryAccent: {
        if (prefs.auto_accent && wallpaperSecondary.a > 0) return readableAccent(wallpaperSecondary);
        const hue = accent.hslHue < 0 ? 0.53 : accent.hslHue;
        const tintHue = tint.hslHue;
        const distance = Math.abs(hue - tintHue);
        const distinct = tintHue >= 0 && Math.min(distance, 1 - distance) > 0.19;
        return readableAccent(Qt.hsla(distinct ? tintHue : (hue + 0.37) % 1, 0.73, 0.74, 1));
    }
    property color wallpaperTint: "#242d3b"
    readonly property color tint: light ? Qt.hsla(Math.max(0, sourceTint.hslHue),
        Math.min(0.65, sourceTint.hslSaturation * 1.4), 0.935, 1) : sourceTint
    readonly property color sourceTint: prefs.auto_tint ? wallpaperTint : (prefs.tint ?? "#242d3b")
    readonly property int delta: (prefs.text_size ?? 14) - 14
    property bool gamePauseMotion: false
    readonly property real timing: gamePauseMotion ? 0 : (prefs.motion ?? 100) / 100
    property var fonts: ({})
    readonly property FontLoader onest: FontLoader { source: Qt.resolvedUrl("../assets/fonts/Onest.ttf") }
    readonly property FontLoader inter: FontLoader { source: Qt.resolvedUrl("../assets/fonts/Inter.ttf") }
    readonly property var families: {
        if (onest.status === FontLoader.Loading || inter.status === FontLoader.Loading)
            return [];
        return Qt.fontFamilies();
    }
    function resolveFont(family: string, fallback: string): string {
        return families.includes(family) ? family : fallback;
    }
    readonly property string uiFont: resolveFont(fonts.ui ?? "Onest", onest.name || "sans-serif")
    readonly property string headingFont: resolveFont(fonts.heading ?? "", uiFont)
    readonly property string numberFont: resolveFont(fonts.ui ? fonts.numbers ?? "" : "Inter", uiFont)
    readonly property string monoFont: resolveFont(fonts.mono ?? "", "monospace")
    readonly property int title: 18 + delta
    readonly property int subtitle: 16 + delta
    readonly property int label: 13 + delta
    readonly property int small: 11 + delta
    property int surfaceOpacity: 62
    readonly property color glass: Qt.alpha(tint, surfaceOpacity / 100)
    readonly property color divider: Qt.alpha(text, 0.32)
    readonly property int glyph: 20
    readonly property color surface: Qt.alpha(Qt.tint(panel, Qt.alpha(text, 0.09)), 0.60)
    readonly property color hover: Qt.alpha(accent, light ? 0.10 : 0.18)
    readonly property color text: Qt.tint(light ? "#101821" : "#f7f8fb", Qt.alpha(accent, 0.08))
    readonly property color muted: Qt.tint(text, Qt.alpha(panel, 0.17))
    readonly property color accent: readableAccent(sourceAccent)
    readonly property color sourceAccent: prefs.auto_accent ? wallpaperAccent : (prefs.accent ?? "#a8e6d2")
    readonly property color warning: light ? "#992e1d" : "#ffb59f"
    readonly property color recording: light ? "#c22037" : "#ff5966"
    readonly property int gap: prefs.spacing ?? 8
    readonly property int radius: prefs.radius ?? 12
    readonly property int body: 14 + delta
    readonly property int caption: 12 + delta
    readonly property int panelHeight: 38
    readonly property int itemHeight: 32
    readonly property int taskWidth: prefs.task_width ?? 174
    readonly property int motion: Math.round(120 * timing)
    readonly property int fade: reducedMotion ? 0 : motion
    readonly property int revealMotion: reducedMotion ? 0 : Math.round(180 * timing)
    readonly property int overviewMotion: reducedMotion ? 0 : Math.round(220 * timing)
    readonly property int wallpaperMotion: reducedMotion ? 0 : Math.round(360 * timing)
    readonly property color badge: accent
    function linear(channel: real): real {
        return channel <= 0.04045 ? channel / 12.92 : Math.pow((channel + 0.055) / 1.055, 2.4);
    }
    function brightness(value: color): real {
        return 0.2126 * linear(value.r) + 0.7152 * linear(value.g) + 0.0722 * linear(value.b);
    }
    readonly property real luminance: brightness(accent)
    readonly property color accentInk: luminance > 0.179 ? "#000000" : "#ffffff"
    readonly property color track: Qt.tint(panel, Qt.alpha(muted, 0.32))
    readonly property color sidebar: Qt.tint(panel, Qt.alpha(accent, 0.09))
    readonly property color scrim: Qt.alpha(Qt.darker(panel, 2.4), 0.45)
    readonly property color selected: light ? Qt.tint(tint, Qt.alpha(accent, 0.14)) : Qt.alpha(Qt.darker(accent, 2.4), 0.68)
    readonly property color panelSelection: light ? Qt.tint(panel, Qt.alpha(accent, 0.18)) : Qt.alpha(Qt.darker(accent, 2), 0.76)
    readonly property color panel: light ? Qt.tint(tint, Qt.rgba(1,1,1,0.54)) : Qt.tint(Qt.darker(tint, 1.6), Qt.alpha(accent, 0.055))
    readonly property var style: Qt.styleHints
    readonly property bool userReducedMotion: (prefs.motion ?? 100) === 0 || style.accessibility?.motionPreference === Qt.ReducedMotion
    readonly property bool reducedMotion: gamePauseMotion || userReducedMotion
    readonly property int islandHeight: 42
    readonly property int islandMotion: reducedMotion ? 0 : Math.round(280 * timing)
    readonly property color islandBorder: Qt.alpha(text, 0.22)
    // Copper coat and cream chest. The tail tip follows the shell accent.
    readonly property var fox: QtObject {
        readonly property color body: "#FF9746"
        readonly property color light: "#FFF0CB"
        readonly property color shade: "#C75229"
        readonly property color dark: "#94472E"
        readonly property color eye: "#2A1927"
    }
}
