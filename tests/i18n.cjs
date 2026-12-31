const assert = require('node:assert/strict')
const tr = require('./qml-js.cjs')('ui/i18n/Tr.js')

assert.equal(tr.t('common.save'), 'Сохранить')
assert.equal(tr.t('missing.key'), 'missing.key')
for (const [n, word] of [
    [0, 'экранов'], [1, 'экран'], [2, 'экрана'], [5, 'экранов'],
    [11, 'экранов'], [14, 'экранов'], [21, 'экран'], [22, 'экрана'],
    [111, 'экранов'], [114, 'экранов'], [121, 'экран']
]) {
    assert.equal(tr.count('home.screenCount', n), n + ' ' + word)
}
assert.equal(tr.count('meetingCard.startsIn', 21), 'Через 21 минуту')
// Missing translations need the fallback language’s plural rule.
tr.catalog = { messages: {}, plural: () => 'other' }
assert.equal(tr.count('home.screenCount', 2), '2 экрана')
assert.equal(tr.t('common.save'), 'Сохранить')
