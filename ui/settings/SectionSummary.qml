pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import "../design"
import "../services"
import "Navigation.js" as Nav

QtObject {
    id: summary
    required property CoreLink link
    required property StatusService indicators
    readonly property var prefs: link.preferences

    function style(part: int): string {
        switch (part) {
        case 0:
            const mode = prefs.theme_mode;
            return (Tokens.light ? Tr.t("common.light") : Tr.t("common.dark")) + (mode === "schedule" ? Tr.t("sectionSummary.time") : mode === "wallpaper" ? Tr.t("sectionSummary.wallpaper") : "");
        case 1:
            return Tokens.uiFont + " · " + (prefs.text_size ?? 14) + " px";
        }
        return "";
    }
    function describe(index: int, part: int): string {
        if (!link.ready) return "";
        switch (index) {
        case 0: return style(part);
        case Nav.activity: return link.activityTracking ? Tr.t("sectionSummary.trackingEnabled") : Tr.t("sectionSummary.off");
        case Nav.nightLight: return link.nightStatus;
        case 1: return link.panelMode === "line" ? Tr.t("zones.line") : link.panelStyle === "capsules" ? Tr.t("common.capsules") : Tr.t("sectionSummary.solidBackground");
        case 2: return Object.keys(link.wallpapers).some(key => key !== "*") ? Tr.t("sectionSummary.byMonitor") : Tr.t("sectionSummary.allScreens");
        case 3: return (prefs.clock_12h ? Tr.t("sectionSummary.hours12") : Tr.t("sectionSummary.hours24")) + (prefs.weather_city ? " · " + prefs.weather_city : Tr.t("sectionSummary.weather"));
        case 30: return Tr.t("settings.outfitWardrobe3d");
        case Nav.naomiChat: return Tr.t("settings.naomiChatDescription");
        case 31: return Tr.t("sectionSummary.switch") + (prefs.island?.cycle_seconds ?? 5) + Tr.t("common.seconds");
        case 4: return Quickshell.screens.map(screen => screen.name).filter(Boolean).join(" · ") || Tr.t("common.resolutionFrequency");
        case 5: return link.umbriel ? Tr.t("sectionSummary.layoutBorders") : Tr.t("sectionSummary.bordersSpacing");
        case 6: return Tr.t("sectionSummary.shortcutsActions");
        case 7: return link.umbriel ? Tr.t("sectionSummary.blur") : Tr.t("common.backgroundBlur");
        case 8: return Tr.t("sectionSummary.filters");
        case 9: return link.quiet || indicators.rows?.some(r => r.icon === "quiet") ? Tr.t("common.doNotDisturb") : Tr.t("common.bannersSounds");
        case 11: return (link.desktop?.keyboard_layouts ?? []).map(name => indicators.layoutLabel(name)).join(" · ") || Tr.t("sectionSummary.keyboardMouse");
        case 12: return Tr.t("sectionSummary.conditions");
        case 13: return Tr.t("sectionSummary.namesAndScreens");
        case 14: return Tr.t("sectionSummary.session");
        case 16: return indicators.rows?.find(r => ["wifi", "wired", "offline"].includes(r.icon))?.title || Tr.t("sectionSummary.vpnProfiles");
        case 18: return Tr.t("sectionSummary.appearanceApps");
        case 19: return Tr.t("sectionSummary.servicesHoshira");
        case 20: return ({0:Tr.t("common.withoutMotion"),65:Tr.t("common.fast"),100:Tr.t("common.normal"),145:Tr.t("common.smooth")})[prefs.motion] ?? (prefs.motion ?? 100) + " %";
        case 21: return Tr.t("sectionSummary.models");
        case 22: return prefs.idle_lock_minutes ? Tr.t("sectionSummary.lock") + prefs.idle_lock_minutes + Tr.t("common.minutes") : Tr.t("sectionSummary.screenLockSleep");
        case 25: return Tr.t("sectionSummary.tasksHistory");
        case 26: return Tr.t("sectionSummary.captureClipboardClipboard");
        case Nav.audio: return indicators.rows?.find(r => r.icon === "sound")?.value || Tr.t("common.outputsAndMics");
        case 27: return link.gameActive ? Tr.t("sectionSummary.gameMode") : Tr.t("common.gameMode");
        case 28: return Tr.t("sectionSummary.limitsModelsApi");
        case 23: return prefs.update_interval_hours ? Tr.t("sectionSummary.check") + prefs.update_interval_hours + Tr.t("common.hours") : Tr.t("sectionSummary.checkManual");
        case Nav.umbrielOverview: return Tr.t("sectionSummary.overviewHotCorners");
        case Nav.umbrielAdvanced: return Tr.t("common.searchConfigToml");
        }
        return "";
    }
}
