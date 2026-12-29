const fs = require('node:fs')
const vm = require('node:vm')
const assert = require('node:assert/strict')

const nav = {}
vm.runInNewContext(fs.readFileSync('ui/settings/Navigation.js', 'utf8').replace(/^\.pragma library/, ''), nav)
const pages = vm.runInNewContext('pages', nav)
const hidden = [5, 6, 7, 8, 12, 13, 14]
for (const fork of [false, true]) {
    const search = query => nav.find(query, fork, true)
    const all = search('').map(row => row[0])
    for (const index of hidden) {
        assert.equal(nav.supportsPage(index, fork, true), false)
        assert.equal(all.includes(index), false)
        assert.equal(search(pages[index][0]).some(row => row[0] === index), false)
        assert.equal(nav.entries(nav.category(index), fork, true).length, 0)
    }
    for (const [index, page] of pages.entries()) {
        assert.equal(nav.pageInfo(index, true)[3], page[3])
        assert.equal(nav.supportsPage(index, fork), index !== 8 || fork)
    }
    for (const field of ['Рамки окон', 'Системная тема', 'Размер курсора', 'Тема курсора',
        'Тема значков', 'Движение окон', 'Лупа', 'Раскладки XKB', 'Скриншотер', 'Формат видео',
        'Профили', 'Запись экрана', 'Частота кадров (FPS)']) {
        assert.equal(search(field).some(row => row[1] === field), false, field)
        if (field !== 'Лупа' || fork)
            assert.ok(nav.find(field, fork).some(row => row[1] === field), field)
    }
    for (const [query, page] of [['Основной для Hoshira', 4], ['Разрешение', 4], ['VRR', 4], ['config.toml', 11],
        ['Шлейф курсора', 11], ['Alt+Tab', 11], ['Kitty', 18], ['Движение Hoshira', 20],
        ['Приватность', 26], ['Буфер обмена', 26], ['Скрывать Наоми', 30]]) {
        assert.equal(search(query)[0][0], page, query)
    }
}
console.log('UMBRIEL_NAVIGATION_PASS')
