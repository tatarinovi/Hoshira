// Milliseconds at 100%. Names are validated by the core.
var groups = [
    { title: "Общие элементы", icon: "effects", items: [
        { key: "fade", title: "Подсветка и смена цвета", ms: 120 },
        { key: "revealMotion", title: "Появление панелей", ms: 180 },
        { key: "hintMotion", title: "Подсказки", ms: 120 },
        { key: "settingsReveal", title: "Открытие настроек", ms: 180 },
        { key: "settingsFade", title: "Страницы и закрытие", ms: 120 },
        { key: "clipboardFade", title: "Буфер обмена", ms: 120 },
        { key: "launcherFade", title: "Список приложений", ms: 120 }
    ] },
    { title: "Панель и уведомления", icon: "bell", items: [
        { key: "menuReveal", title: "Открытие меню", ms: 180 },
        { key: "menuFade", title: "Закрытие меню", ms: 120 },
        { key: "keyboardReveal", title: "Появление раскладки", ms: 180 },
        { key: "keyboardFade", title: "Скрытие раскладки", ms: 120 },
        { key: "bannerFade", title: "Затухание уведомлений", ms: 120 },
        { key: "bannerShift", title: "Перестановка в стопке", ms: 180 },
        { key: "bannerSwipe", title: "Смахивание уведомления", ms: 240 }
    ] },
    { title: "Остров и музыка", icon: "music", items: [
        { key: "islandMotion", title: "Раскрытие острова", ms: 280 },
        { key: "islandResize", title: "Изменение размера", ms: 120 },
        { key: "islandFade", title: "Смена страниц острова", ms: 120 },
        { key: "captionMotion", title: "Часы и название трека", ms: 220 },
        { key: "captionFade", title: "Строка песни", ms: 120 },
        { key: "musicMotion", title: "Кнопки плеера", ms: 120 },
        { key: "musicReveal", title: "Страницы Яндекс Музыки", ms: 180 },
        { key: "lyricsMotion", title: "Прокрутка текста песни", ms: 280 },
        { key: "lyricsZoom", title: "Увеличение строки", ms: 220 },
        { key: "calendarMotion", title: "Листание календаря", ms: 180 }
    ] },
    { title: "Рабочий стол", icon: "wallpaper", items: [
        { key: "wallpaperMotion", title: "Смена обоев", ms: 360 },
        { key: "overviewMotion", title: "Размытие в обзоре", ms: 220 },
        { key: "wallpaperStrip", title: "Галерея обоев", ms: 120 },
        { key: "editorMotion", title: "Редактор виджетов", ms: 180 }
    ] }
]
var defaults = {}
for (const group of groups) for (const item of group.items) defaults[item.key] = item.ms
