'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const out = process.argv[2];
assert(out, 'Укажите каталог готового сайта');
const base = new URL('https://example.org/Hoshira/');
const files = fs.readdirSync(out, { recursive: true });
const pages = files.filter(name => name.endsWith('.html'));
const dusk = process.argv[3] === '--dusk';
assert.deepEqual(pages.sort(), dusk ? ['index.html'] : ['index.html', 'naomi.html', 'workshop.html']);
for (const name of ['idle', 'react', 'walk']) assert(files.includes('assets/' + name + '.webp'));

for (const file of files) {
    const full = path.join(out, file);
    const stat = fs.lstatSync(full);
    if (stat.isDirectory()) continue;
    assert(stat.isFile(), file);
    assert.match(file, /\.(html|css|js|png|svg|webp|txt|ttf)$/);
    if (file.endsWith('.js')) new vm.Script(fs.readFileSync(full, 'utf8'), { filename: file });
    if (!/\.(html|css)$/.test(file)) continue;
    const source = fs.readFileSync(full, 'utf8');
    if (file.endsWith('.html')) {
        assert.match(source, /<section class="hero\b/);
        if (dusk) assert.doesNotMatch(source, /class="views"|workshop\.html|naomi\.html/);
        assert.match(source, /<h1[ >]/);
        assert.doesNotMatch(source, /@variant@|<!-- hero -->/);
    }
    const ids = Array.from(source.matchAll(/\bid="([^"]+)"/g), m => m[1]);
    assert.equal(new Set(ids).size, ids.length, file + ' содержит повторяющиеся id');
    const links = source.matchAll(/(?:\b(?:href|src)="|url\(["']?)([^"'\s)]+)/g);
    for (const [, ref] of links) {
        if (ref.startsWith('https://github.com/')) continue;
        const url = new URL(ref, new URL(file, base));
        assert(url.href.startsWith(base.href), file + ' → ' + ref);
        const target = url.pathname.slice(base.pathname.length);
        assert(files.includes(target), file + ' → ' + ref);
        if (ref.startsWith('#')) assert(ids.includes(ref.slice(1)), file + ' → ' + ref);
    }
}
console.log('PAGES_PASS', pages.join(' '));
