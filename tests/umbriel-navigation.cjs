const vm = require('node:vm')
const assert = require('node:assert/strict')
const nav = require('./qml-js.cjs')('ui/settings/Navigation.js')
const {pages, order, account, umbrielOverview, umbrielAdvanced, phone} =
    vm.runInNewContext('({pages, order, account, umbrielOverview, umbrielAdvanced, phone})', nav)
assert.equal(umbrielOverview, 34)
assert.equal(pages[phone][3], "PhonePage")
assert.equal(nav.category(phone), nav.category(4))
assert.equal(umbrielAdvanced, 35)
assert.equal(pages[umbrielOverview][3], 'UmbrielOverview')
assert.equal(pages[umbrielAdvanced][3], 'UmbrielAdvanced')
assert.equal(pages[36][3], 'NightLight')
assert.equal(pages[30][3], 'NaomiSettings')
assert.equal(pages[37][3], 'NaomiCommunication')
assert.equal(nav.category(37), nav.category(30))
for (const umbriel of [true, false]) {
    for (const label of ['Общение с ИИ', 'Персонаж и диалог', 'История диалогов']) {
        assert.deepEqual([...nav.redirect(30, umbriel, label)], [37, label])
    }
    assert.equal(nav.redirect(30, umbriel, 'Скрывать Наоми'), undefined)
}
assert.equal(nav.category(36), nav.category(4))
assert.deepEqual([...order, account].sort((a,b) => a-b), Array.from(pages.keys()))
for (const fork of [false, true]) {
    const search = query => nav.find(query, fork, true)
    const previous = query => nav.find(query, fork)
    const group = nav.category(5)
    const windows = umbriel => Array.from(nav.entries(group, fork, umbriel), row => row[0])
    assert.deepEqual(windows(true), [5,6,12,13,7,umbrielOverview,umbrielAdvanced])
    assert.deepEqual(windows(false), fork ? [5,6,12,13,8] : [5,6,12,13])
    assert.equal(previous('Сила размытия')[0][0], 5)
    assert.equal(previous('Эффекты')[0][0], 5)
    for (const umbriel of [true, false]) {
        for (const i of order.filter(id => nav.supportsPage(id, fork, umbriel))) {
            const rows = nav.entries(nav.category(i), fork, umbriel)
            const redirect = nav.redirect(i, umbriel)
            assert.equal(rows.some(row => row[0] === i), !redirect)
            if (redirect) assert.ok(rows.some(row => row[0] === redirect[0]))
        }
    }
    for (const searchMode of [search, previous]) {
        for (const [query, expected] of [
            ["KDE Connect", phone], ["Телефон", phone],
            ['Сеть', 16], ['Приложения', 25], ['Запуск и задачи', 25],
            ['Часы и погода', 3], ['Модули', 3], ['Панель задач', 25], ['Системный трей', 25],
            ['Всегда показывать пассивные значки трея', 25], ['Максимальная ширина кнопки приложения', 25],
            ['Приложения только с текущего рабочего стола', 25], ['Напоминание о встрече', 3],
            ['История лаунчера', 25], ['Запоминать запуски приложений', 25], ['NGate', 16],
            ['Облик Наоми', 30], ['AI и общение', 37], ['Общение с ИИ', 37], ['История диалогов', 37],
            ['Лимиты ИИ', 28], ['OpenCode', 28], ['Искусственный интеллект', 28], ['Параметры ответа', 28],
            ['Календарь', 3], ['Проверять AUR', 23], ['Языковые модели', 21], ['Перевод без сети', 21],
        ]) assert.equal(searchMode(query)[0]?.[0], expected, query)
    }
    for (const [index, page] of pages.entries()) {
        assert.equal(nav.pageInfo(index, true)[3], page[3])
        assert.equal(nav.supportsPage(index, fork), ![umbrielOverview, umbrielAdvanced].includes(index) && (index !== 8 || fork))
        assert.equal(nav.supportsPage(index, fork, true), index !== 8)
    }
    for (const query of ['Ночной свет', 'Night light', 'температура белого', 'серый', 'желтый', 'плавный переход']) {
        assert.equal(search(query)[0]?.[0], 36, query)
        assert.equal(previous(query)[0]?.[0], 36, query)
    }
    for (const row of search('')) {
        const page = pages[row[0]]
        assert.equal(search(page[0])[0][0], row[0], page[0])
    }
    for (const field of ['Системная тема', 'Размер курсора', 'Тема курсора', 'Тема значков', 'Профили']) {
        assert.equal(search(field).some(row => row[1] === field), false, field)
        assert.ok(previous(field).some(row => row[1] === field), field)
    }
    assert.equal(previous('Лупа').some(row => row[1] === 'Лупа'), fork)
    for (const query of ['Biri', 'Niri', 'Лупа', 'Физика окон', 'Фильтр экрана']) {
        assert.equal(search(query).some(row => row[0] === 8), false)
    }
    assert.equal(search('Рамки окон').some(row => row[0] === 18), false)
    assert.equal(previous('Рамки окон')[0][0], 18)
    for (const query of ['Umbriel', 'config.toml', 'Горячие углы', 'XWayland', 'input.mouse.sensitivity']) {
        assert.equal(previous(query).length, 0, query)
    }
    for (const [query, page, tab] of [
        ['Основной для Hoshira', 4], ['Разрешение', 4], ['VRR', 4], ['герцовка', 4], ['Поворот', 4],
        ['Рамки окон', 5, 1], ['скругление окон', 5, 1], ['столбцы', 5, 0],
        ['Тени', 5, 1], ['Кнопки заголовка', 5, 2], ['Панель вкладок', 5, 3], ['сочетания клавиш', 6], ['хоткеи', 6],
        ['blur', 7], ['шейдеры', 7], ['анимации окон', 20], ['Движение Hoshira', 20],
        ['XKB', 11, 0], ['NumLock', 11, 0], ['ввод без запроса', 11, 0], ['переключение языка', 11, 0], ['Alt+Tab', 11, 0], ['скорость мыши', 11, 1],
        ['Шлейф курсора', 11, 1], ['Размер курсора', 11, 1], ['Тема курсора', 11, 1],
        ['Лупа', 11, 1], ['magnifier', 11, 1],
        ['Касание', 11, 2], ['Стилус', 11, 2], ['Тачскрин', 11, 2], ['Жесты', 11, 3], ['Свайпы', 11, 3],
        ['плавающее окно', 12], ['воркспейсы', 13], ['автозагрузка', 14], ['Kitty', 18],
        ['Скриншотер', 26], ['Формат видео', 26], ['Запись экрана', 26], ['Частота кадров (FPS)', 26], ['Приватность', 26], ['Буфер обмена', 26], ['Скрывать Наоми', 30],
        ['Демонстрация экрана', umbrielOverview], ['Обзор окон', umbrielOverview], ['Обзор рабочих столов', umbrielOverview],
        ['Горячий угол', umbrielOverview], ['Spread', umbrielOverview], ['XWayland', umbrielOverview],
        ['config.toml', umbrielAdvanced], ['переменные окружения', umbrielAdvanced],
    ]) {
        const result = search(query)[0]
        assert.equal(result?.[0], page, query)
        if (tab !== undefined) assert.equal(result[3], tab, query)
    }
    for (const path of ['output.DP-3.mode', 'window_rule[]', 'window_rule[].match.app_id', 'input.mouse.sensitivity',
        'effects.preset.<name>.shader', 'keybinds.Mod+Shift+Return']) {
        const result = search(' ' + path + ' ')
        assert.equal(result.length, 1)
        assert.equal(result[0][0], umbrielAdvanced)
        assert.equal(result[0][1], path)
    }
    assert.equal(search('config.toml')[0][1], '')
}
console.log('UMBRIEL_NAVIGATION_PASS')
