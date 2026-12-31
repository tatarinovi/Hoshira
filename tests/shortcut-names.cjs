const fs = require('node:fs')
const vm = require('node:vm')
const assert = require('node:assert/strict')
const api = {}
vm.runInNewContext(fs.readFileSync('ui/services/ShortcutInfo.js','utf8').replace(/^\.pragma library/,''),api)
for (const name of ['hoshira','/home/test/.local/bin/hoshira']) {
    assert.equal(api.title(`spawn "${name}" "desktop" "clipboard"`),'Буфер обмена')
    assert.equal(api.title(`spawn "${name}" "assistant" "toggle"`),'Показать или скрыть консоль OpenCode')
    const action = api.applicationCommand(name,'org.test',true,'Work')
    assert.deepEqual({...api.app(action)}, {id:'org.test', focus:true, workspace:'Work'})
}
assert.equal(api.app('spawn "other" "open-app" "org.test"'),null)
console.log('SHORTCUT_NAMES_PASS')
