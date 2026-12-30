pragma ComponentBehavior: Bound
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
            return (Tokens.light ? "Светлая" : "Тёмная") + (mode === "schedule" ? " · по времени" : mode === "wallpaper" ? " · по обоям" : "");
        case 1:
            return !!prefs.auto_accent !== !!prefs.auto_tint ? "Смешанная" : prefs.auto_accent ? "Из обоев" : "Вручную";
        case 2:
            return Tokens.uiFont === Tokens.numberFont ? Tokens.uiFont : Tokens.uiFont + " и " + Tokens.numberFont;
        case 3:
            return (prefs.text_size ?? 14) + " px · Радиус " + Tokens.radius + " px";
        }
        return "";
    }
    function describe(index: int, part: int): string {
        if (!link.ready) return "";
        switch (index) {
        case 0: return style(part);
        case Nav.activity: return link.activityTracking ? "Учёт включён" : "Учёт выключен";
        case Nav.nightLight: return link.nightStatus;
        case 1: return link.panelStyle === "capsules" ? "Капсулы" : "Сплошной фон";
        case 2: return Object.keys(link.wallpapers).some(key => key !== "*") ? "По мониторам" : "На всех экранах";
        case 3: return "Часы и погода";
        case 31: return "Смена карточек · " + (prefs.island?.cycle_seconds ?? 5) + " с";
        case 4: return Quickshell.screens.map(screen => screen.name).filter(Boolean).join(" · ") || "Разрешение и частота";
        case 5: return link.umbriel ? "Раскладка и рамки" : "Рамки и интервалы";
        case 6: return "Сочетания и действия";
        case 7: return link.umbriel ? "Размытие и шейдеры" : "Размытие фона";
        case 8: return "Физика и фильтры";
        case 9: return link.quiet ? "Не беспокоить" : "Баннеры и звуки";
        case 10: return "Трей и история";
        case 11: return (link.desktop?.keyboard_layouts ?? []).map(name => indicators.layoutLabel(name)).join(" · ") || "Клавиатура и мышь";
        case 12: return "Условия и размещение";
        case 13: return "Имена и экраны";
        case 14: return "При входе в сеанс";
        case 16: return indicators.rows?.find(r => ["wifi", "wired", "offline"].includes(r.icon))?.title || "VPN и профили";
        case 18: return "Темы приложений";
        case 19: return "Службы Hoshira";
        case 20: return ({0:"Без движения",65:"Быстро",100:"Обычно",145:"Плавно"})[prefs.motion] ?? (prefs.motion ?? 100) + " %";
        case 21: return "OCR и перевод";
        case 22: return prefs.idle_lock_minutes ? "Блокировка · " + prefs.idle_lock_minutes + " мин" : "Экран, блокировка и сон";
        case 24: return link.calendar.url ? "CalDAV подключён" : "Подключить CalDAV";
        case 25: return "Лаунчер, трей и задачи";
        case 26: return link.umbriel ? Nav.pageInfo(26, true)[1] : "Захват и буфер обмена";
        case 27: return link.gameActive ? "Игровой режим активен" : "Игровой режим";
        case 28: return prefs.ai_usage_enabled === false ? "Выключены" : "ChatGPT и OpenRouter";
        case 29: return prefs.opencode_model || "Модель по умолчанию";
        case 23: return prefs.update_interval_hours ? "Проверка · " + prefs.update_interval_hours + " ч" : "Проверка вручную";
        case Nav.umbrielOverview: return "Обзор и горячие углы";
        case Nav.umbrielAdvanced: return "Поиск по config.toml";
        }
        return "";
    }
}
