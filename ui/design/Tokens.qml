pragma Singleton
import QtQuick
import "MaterialColors.js" as MaterialColors
import "Tone.js" as Tone
import "Motion.js" as Motion

QtObject {
    property var prefs: ({})
    property int minuteOfDay: 0
    property real wallpaperLuma: -1
    readonly property bool light: Tone.isLight(prefs, minuteOfDay, wallpaperLuma)
    // Bound relative luminance without changing hue or the saved source colour.
    function boundedColor(pigment: color, limit: real, brighter: bool): color {
        if (brighter ? brightness(pigment) >= limit : brightness(pigment) <= limit) return pigment;
        const hue = Math.max(0, pigment.hslHue);
        let low = brighter ? pigment.hslLightness : 0;
        let high = brighter ? 1 : pigment.hslLightness;
        for (let i = 0; i < 10; i++) {
            const mid = (low + high) / 2;
            if (brightness(Qt.hsla(hue, pigment.hslSaturation, mid, 1)) < limit)
                low = mid;
            else high = mid;
        }
        return Qt.hsla(hue, pigment.hslSaturation, brighter ? high : low, 1);
    }
    function readableAccent(pigment: color): color {
        // In dark mode even the brightest allowed tint needs a legible accent.
        return boundedColor(pigment, light ? 0.083 : 0.42, !light);
    }
    property color wallpaperAccent: "#a8e6d2"
    property color wallpaperSecondary: "transparent"
    // A cool/warm contrast for monochrome wallpapers and manual palettes.
    readonly property color secondaryAccent: {
        if (expressive) return scheme.tertiary;
        if (prefs.auto_accent && wallpaperSecondary.a > 0) return readableAccent(wallpaperSecondary);
        const hue = accent.hslHue < 0 ? 0.53 : accent.hslHue;
        const tintHue = tint.hslHue;
        const distance = Math.abs(hue - tintHue);
        const distinct = tintHue >= 0 && Math.min(distance, 1 - distance) > 0.19;
        return readableAccent(Qt.hsla(distinct ? tintHue : (hue + 0.37) % 1, 0.73, 0.74, 1));
    }
    property color wallpaperTint: "#242d3b"
    readonly property color tint: expressive ? surface : light ? Qt.hsla(Math.max(0, sourceTint.hslHue),
        Math.min(0.65, sourceTint.hslSaturation * 1.4), 0.935, 1) : boundedColor(sourceTint, 0.05, false)
    readonly property color sourceTint: prefs.auto_tint ? wallpaperTint : (prefs.tint ?? "#242d3b")
    readonly property int delta: (prefs.text_size ?? 14) - 14
    property bool gamePauseMotion: false
    readonly property real timing: gamePauseMotion ? 0 : (prefs.motion ?? 100) / 100
    property var fonts: ({})
    readonly property FontLoader onest: FontLoader { source: Qt.resolvedUrl("../assets/fonts/Onest.ttf") }
    readonly property FontLoader inter: FontLoader { source: Qt.resolvedUrl("../assets/fonts/Inter.ttf") }
    readonly property FontLoader roboto: FontLoader { source: Qt.resolvedUrl("../assets/fonts/Roboto.ttf") }
    readonly property FontLoader robotoMono: FontLoader { source: Qt.resolvedUrl("../assets/fonts/RobotoMono.ttf") }
    readonly property var families: {
        if (onest.status === FontLoader.Loading || inter.status === FontLoader.Loading
            || roboto.status === FontLoader.Loading || robotoMono.status === FontLoader.Loading)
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
    readonly property bool expressive: prefs.component_style === "expressive"
    readonly property bool edgeAttached: prefs.edge_attached ?? false
    readonly property real edgeReach: Math.min(corner(12), gap * 1.5)
    readonly property int edgeGap: edgeAttached ? 0 : gap
    // Preserve the shape hierarchy at 12, including pill and sheet radii.
    function corner(base: real): real { return Math.max(0, base * radius / 12); }
    readonly property var scheme: MaterialColors.roles(linear(sourceAccent.r), linear(sourceAccent.g),
                                                       linear(sourceAccent.b), light)
    readonly property color surfaceLow: expressive ? scheme.surfaceContainerLow : panel
    readonly property color surfaceHigh: expressive ? scheme.surfaceContainerHigh : panel
    readonly property color surfaceHighest: expressive ? scheme.surfaceContainerHighest : panel
    readonly property color primaryContainer: expressive ? scheme.primaryContainer : selected
    readonly property color primaryContainerInk: expressive ? scheme.onPrimaryContainer : text
    readonly property color secondaryContainer: expressive ? scheme.secondaryContainer : selected
    readonly property color secondaryContainerInk: expressive ? scheme.onSecondaryContainer : text
    readonly property color outline: expressive ? scheme.outline : divider
    readonly property color outlineVariant: expressive ? scheme.outlineVariant : Qt.alpha(text, .32)
    readonly property color secondary: expressive ? scheme.secondary : secondaryAccent
    readonly property color secondaryInk: expressive ? scheme.onSecondary : accentInk
    readonly property color tertiary: expressive ? scheme.tertiary : secondaryAccent
    readonly property color tertiaryInk: expressive ? scheme.onTertiary : accentInk
    readonly property color tertiaryContainer: expressive ? scheme.tertiaryContainer : selected
    readonly property color tertiaryContainerInk: expressive ? scheme.onTertiaryContainer : text
    readonly property color errorContainer: expressive ? scheme.errorContainer : selected
    readonly property color errorContainerInk: expressive ? scheme.onErrorContainer : warning
    readonly property color inverseSurface: expressive ? scheme.inverseSurface : text
    readonly property color inverseInk: expressive ? scheme.inverseOnSurface : panel
    readonly property color container: expressive ? primaryContainer : Qt.tint(panel, Qt.alpha(accent, light ? .11 : .14))
    readonly property int title: (expressive ? 22 : 18) + delta
    readonly property int subtitle: 16 + delta
    readonly property int label: (expressive ? 14 : 13) + delta
    readonly property int small: 11 + delta
    property bool overviewActive: false
    property int surfaceOpacity: 62
    // The compositor draws the lens. QML supplies only the regular surface tint.
    property bool nativeGlass: false
    readonly property bool liquidGlass: nativeGlass && !expressive && prefs.glass_material === "liquid-glass"
    readonly property string glassMaterial: expressive || prefs.glass_material === "liquid-glass"
        ? "classic" : (prefs.glass_material ?? "classic")
    readonly property color glass: liquidGlass ? "transparent" : expressive ? surface : Qt.alpha(tint, surfaceOpacity / 100)
    readonly property color divider: expressive ? outlineVariant : Qt.alpha(text, 0.32)
    readonly property int glyph: 20
    readonly property color surface: expressive ? scheme.surfaceContainer : Qt.alpha(Qt.tint(panel, Qt.alpha(text, 0.09)), 0.60)
    readonly property color hover: Qt.alpha(accent, expressive ? .08 : light ? 0.10 : 0.18)
    readonly property color text: expressive ? scheme.onSurface : Qt.tint(light ? "#101821" : "#f7f8fb", Qt.alpha(accent, 0.08))
    readonly property color muted: expressive ? scheme.onSurfaceVariant : Qt.tint(text, Qt.alpha(panel, 0.17))
    readonly property color accent: expressive ? scheme.primary : readableAccent(sourceAccent)
    readonly property color sourceAccent: prefs.auto_accent ? wallpaperAccent : (prefs.accent ?? "#a8e6d2")
    readonly property color warning: expressive ? scheme.error : light ? "#992e1d" : "#ffb59f"
    readonly property color recording: light ? "#c22037" : "#ff5966"
    readonly property int gap: prefs.spacing ?? 8
    readonly property int radius: prefs.radius ?? 12
    readonly property int body: 14 + delta
    readonly property int caption: 12 + delta
    readonly property int lineHeight: 36
    readonly property int panelHeight: 38
    readonly property int itemHeight: 32
    readonly property int fieldPaddingX: 12
    readonly property int taskWidth: prefs.task_width ?? 174
    function duration(key: string): int {
        return reducedMotion ? 0 : Math.round((prefs.motion_durations?.[key] ?? Motion.defaults[key]) * timing);
    }
    // Expressive motion. Effects remain bounded, spatial changes may overshoot.
    readonly property var curveFast: [.31,.94,.34,1,1,1]
    readonly property var curveDefault: [.34,.80,.34,1,1,1]
    readonly property var curveSlow: [.34,.88,.34,1,1,1]
    readonly property var spatialFastCurve: [.42,1.67,.21,.90,1,1]
    readonly property var spatialDefaultCurve: [.38,1.21,.22,1,1,1]
    readonly property var spatialSlowCurve: [.39,1.29,.35,.98,1,1]
    readonly property int effectFast: Math.round(fade * 150 / Motion.defaults.fade)
    readonly property int effectDefault: Math.round(fade * 200 / Motion.defaults.fade)
    readonly property int effectSlow: Math.round(fade * 300 / Motion.defaults.fade)
    readonly property int spatialFast: Math.round(revealMotion * 350 / Motion.defaults.revealMotion)
    readonly property int spatialDefault: Math.round(revealMotion * 500 / Motion.defaults.revealMotion)
    readonly property int spatialSlow: Math.round(revealMotion * 650 / Motion.defaults.revealMotion)
    // Qt spring units differ from Android stiffness and damping ratios.
    function springStiffness(speed: string): real {
        const scale = Math.max(.5, spatialFast / 350);
        return Math.min(5, (speed === "fast" ? 4.5 : speed === "slow" ? 1.4 : 2.5) / (scale * scale));
    }
    function springDamping(speed: string): real {
        return Math.min(.95, (speed === "fast" ? .42 : speed === "slow" ? .30 : .38) / Math.max(.5, spatialFast / 350));
    }
    readonly property int fade: duration("fade")
    readonly property int revealMotion: duration("revealMotion")
    readonly property int hintMotion: duration("hintMotion")
    readonly property int settingsReveal: duration("settingsReveal")
    readonly property int settingsFade: duration("settingsFade")
    readonly property int clipboardFade: duration("clipboardFade")
    readonly property int launcherFade: duration("launcherFade")
    readonly property int menuReveal: duration("menuReveal")
    readonly property int menuFade: duration("menuFade")
    readonly property int keyboardReveal: duration("keyboardReveal")
    readonly property int keyboardFade: duration("keyboardFade")
    readonly property int bannerFade: duration("bannerFade")
    readonly property int bannerShift: duration("bannerShift")
    readonly property int bannerSwipe: duration("bannerSwipe")
    readonly property int islandMotion: duration("islandMotion")
    readonly property int islandResize: duration("islandResize")
    readonly property int islandFade: duration("islandFade")
    readonly property int captionMotion: duration("captionMotion")
    readonly property int captionFade: duration("captionFade")
    readonly property int musicMotion: duration("musicMotion")
    readonly property int musicReveal: duration("musicReveal")
    readonly property int lyricsMotion: duration("lyricsMotion")
    readonly property int lyricsZoom: duration("lyricsZoom")
    readonly property int calendarMotion: duration("calendarMotion")
    readonly property int wallpaperMotion: duration("wallpaperMotion")
    readonly property int overviewMotion: duration("overviewMotion")
    readonly property int wallpaperStrip: duration("wallpaperStrip")
    readonly property int editorMotion: duration("editorMotion")
    readonly property int motion: musicMotion
    readonly property color badge: accent
    function linear(channel: real): real {
        return channel <= 0.04045 ? channel / 12.92 : Math.pow((channel + 0.055) / 1.055, 2.4);
    }
    function brightness(value: color): real {
        return 0.2126 * linear(value.r) + 0.7152 * linear(value.g) + 0.0722 * linear(value.b);
    }
    readonly property real luminance: brightness(accent)
    readonly property color accentInk: expressive ? scheme.onPrimary : luminance > 0.179 ? "#000000" : "#ffffff"
    readonly property color track: expressive ? surfaceHighest : Qt.tint(panel, Qt.alpha(muted, 0.32))
    readonly property color sidebar: expressive ? surfaceLow : Qt.tint(panel, Qt.alpha(accent, 0.09))
    readonly property color scrim: Qt.alpha(Qt.darker(panel, 2.4), 0.45)
    readonly property color selected: expressive ? secondaryContainer : light ? Qt.tint(tint, Qt.alpha(accent, 0.14)) : Qt.alpha(Qt.darker(accent, 2.4), 0.68)
    readonly property color panelSelection: expressive ? primaryContainer : light ? Qt.tint(panel, Qt.alpha(accent, 0.18))
        : Qt.alpha(boundedColor(Qt.darker(accent, 2), 0.145, false), 0.76)
    readonly property color onSelectionSecondary: text
    // A selection overlays the sidebar. Its ink needs more contrast than a solid accent fill.
    readonly property color fgAccent: expressive ? primaryContainerInk : light ? accent
        : boundedColor(accent, (brightness(Qt.tint(sidebar, panelSelection)) + 0.05) * 4.55 - 0.05, true)
    readonly property color focusRing: fgAccent
    readonly property color overlayScrim: Qt.alpha("black", 0.60)
    readonly property color panel: expressive ? scheme.surface : light ? Qt.tint(tint, Qt.rgba(1,1,1,0.54)) : Qt.tint(Qt.darker(tint, 1.6), Qt.alpha(accent, 0.055))
    readonly property var style: Qt.styleHints
    readonly property bool userReducedMotion: (prefs.motion ?? 100) === 0 || style.accessibility?.motionPreference === Qt.ReducedMotion
    readonly property bool reducedMotion: gamePauseMotion || userReducedMotion
    readonly property int islandHeight: 42
    readonly property color islandBorder: expressive ? outlineVariant : Qt.alpha(text, 0.22)
    // Copper coat and cream chest. The tail tip follows the shell accent.
    readonly property var fox: QtObject {
        readonly property color body: "#FF9746"
        readonly property color light: "#FFF0CB"
        readonly property color shade: "#C75229"
        readonly property color dark: "#94472E"
        readonly property color eye: "#2A1927"
    }
}
