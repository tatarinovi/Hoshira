const fs = require('node:fs')
const vm = require('node:vm')
const assert = require('node:assert/strict')

const nav = {}
vm.runInNewContext(fs.readFileSync('ui/settings/Navigation.js', 'utf8').replace(/^\.pragma library/, ''), nav)
const {pages, order, account, umbrielOverview, umbrielAdvanced} =
    vm.runInNewContext('({pages, order, account, umbrielOverview, umbrielAdvanced})', nav)
assert.equal(umbrielOverview, 34)
assert.equal(umbrielAdvanced, 35)
assert.equal(pages[umbrielOverview][3], 'UmbrielOverview')
assert.equal(pages[umbrielAdvanced][3], 'UmbrielAdvanced')
assert.equal(pages[36][3], 'NightLight')
assert.equal(nav.category(36), nav.category(4))
assert.deepEqual([...order, account].sort((a,b) => a-b), Array.from(pages.keys()))
for (const fork of [false, true]) {
    const search = query => nav.find(query, fork, true)
    const previous = query => nav.find(query, fork)
    const group = nav.category(5)
    const windows = umbriel => Array.from(nav.entries(group, fork, umbriel), row => row[0])
    assert.deepEqual(windows(true), [5,6,12,13,14,7,umbrielOverview,umbrielAdvanced])
    assert.deepEqual(windows(false), fork ? [5,6,12,13,14,7,8] : [5,6,12,13,14,7])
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
    for (const field of ['Системная тема', 'Размер курсора', 'Тема курсора', 'Тема значков',
        'Лупа', 'Профили']) {
        assert.equal(search(field).some(row => row[1] === field), false, field)
        if (field !== 'Лупа' || fork)
            assert.ok(previous(field).some(row => row[1] === field), field)
    }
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
        ['Рамки окон', 5], ['скругление окон', 5], ['столбцы', 5], ['сочетания клавиш', 6], ['хоткеи', 6],
        ['blur', 7], ['шейдеры', 7], ['анимации окон', 20], ['Движение Hoshira', 20],
        ['XKB', 11, 0], ['NumLock', 11, 0], ['ввод без запроса', 11, 0], ['переключение языка', 11, 0], ['Alt+Tab', 11, 0], ['скорость мыши', 11, 1],
        ['Шлейф курсора', 11, 1], ['Размер курсора', 11, 1], ['Тема курсора', 11, 1],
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
