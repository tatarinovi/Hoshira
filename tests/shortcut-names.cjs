const assert = require('node:assert/strict')
const api = require('./qml-js.cjs')('ui/services/ShortcutInfo.js')
for (const name of ['hoshira','/home/test/.local/bin/hoshira']) {
    assert.equal(api.title(`spawn "${name}" "desktop" "clipboard"`),'Буфер обмена')
    assert.equal(api.title(`spawn "${name}" "assistant" "toggle"`),'Показать или скрыть консоль OpenCode')
    const action = api.applicationCommand(name,'org.test',true,'Work')
    assert.deepEqual({...api.app(action)}, {id:'org.test', focus:true, workspace:'Work'})
}
assert.equal(api.app('spawn "other" "open-app" "org.test"'),null)
console.log('SHORTCUT_NAMES_PASS')
