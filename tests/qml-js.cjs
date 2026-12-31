// Load the same relative .import graph as the QML engine in Node-only tests.
const fs = require('node:fs')
const path = require('node:path')
const vm = require('node:vm')

function load(file) {
    const scope = {}
    const code = fs.readFileSync(file, 'utf8')
        .replace(/^\.pragma library$/gm, '')
        .replace(/^\.import "([^"]+)" as (\w+)$/gm, (_, relative, alias) => {
            scope[alias] = load(path.resolve(path.dirname(file), relative))
            return ''
        })
    vm.runInNewContext(code, scope, {filename: file})
    return scope
}

module.exports = load
