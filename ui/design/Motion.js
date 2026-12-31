.import "../i18n/Tr.js" as Tr
// Milliseconds at 100%. Names are validated by the core.
var groups = [
    { title: Tr.t("common.generalItems"), icon: "effects", items: [
        { key: "fade", title: Tr.t("motion.fade"), ms: 120 },
        { key: "revealMotion", title: Tr.t("motion.revealMotion"), ms: 180 },
        { key: "hintMotion", title: Tr.t("motion.hintMotion"), ms: 120 },
        { key: "settingsReveal", title: Tr.t("motion.settingsReveal"), ms: 180 },
        { key: "settingsFade", title: Tr.t("motion.settingsFade"), ms: 120 },
        { key: "clipboardFade", title: Tr.t("common.clipboard"), ms: 120 },
        { key: "launcherFade", title: Tr.t("motion.launcherFade"), ms: 120 }
    ] },
    { title: Tr.t("common.panelNotifications"), icon: "bell", items: [
        { key: "menuReveal", title: Tr.t("motion.menuReveal"), ms: 180 },
        { key: "menuFade", title: Tr.t("motion.menuFade"), ms: 120 },
        { key: "keyboardReveal", title: Tr.t("motion.keyboardReveal"), ms: 180 },
        { key: "keyboardFade", title: Tr.t("motion.keyboardFade"), ms: 120 },
        { key: "bannerFade", title: Tr.t("motion.bannerFade"), ms: 120 },
        { key: "bannerShift", title: Tr.t("motion.bannerShift"), ms: 180 },
        { key: "bannerSwipe", title: Tr.t("motion.bannerSwipe"), ms: 240 }
    ] },
    { title: Tr.t("common.islandMusic"), icon: "music", items: [
        { key: "islandMotion", title: Tr.t("motion.islandMotion"), ms: 280 },
        { key: "islandResize", title: Tr.t("common.resize"), ms: 120 },
        { key: "islandFade", title: Tr.t("motion.islandFade"), ms: 120 },
        { key: "captionMotion", title: Tr.t("motion.captionMotion"), ms: 220 },
        { key: "captionFade", title: Tr.t("motion.captionFade"), ms: 120 },
        { key: "musicMotion", title: Tr.t("motion.musicMotion"), ms: 120 },
        { key: "musicReveal", title: Tr.t("motion.musicReveal"), ms: 180 },
        { key: "lyricsMotion", title: Tr.t("motion.lyricsMotion"), ms: 280 },
        { key: "lyricsZoom", title: Tr.t("motion.lyricsZoom"), ms: 220 },
        { key: "calendarMotion", title: Tr.t("motion.calendarMotion"), ms: 180 }
    ] },
    { title: Tr.t("common.desktop"), icon: "wallpaper", items: [
        { key: "wallpaperMotion", title: Tr.t("motion.wallpaperMotion"), ms: 360 },
        { key: "overviewMotion", title: Tr.t("motion.overviewMotion"), ms: 220 },
        { key: "wallpaperStrip", title: Tr.t("motion.wallpaperStrip"), ms: 120 },
        { key: "editorMotion", title: Tr.t("motion.editorMotion"), ms: 180 }
    ] }
]
var defaults = {}
for (const group of groups) for (const item of group.items) defaults[item.key] = item.ms
