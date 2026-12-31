const assert = require('node:assert/strict');
const wardrobe = require('./wardrobe.js');
const {requestedOutfit, resolve, isAccent, accentScale} = wardrobe;
const both = new Set(['home', 'eclipse']);

for (const [hour, expected] of [[0, 'home'], [6.99, 'home'], [7, 'eclipse'],
                                [21.99, 'eclipse'], [22, 'home'], [23.99, 'home'],
                                [-1, 'eclipse'], [24, 'eclipse'], [NaN, 'eclipse']]) {
    assert.equal(requestedOutfit({hour}), expected);
    assert.equal(resolve({hour, outfit: 'auto'}, both).outfit, expected);
    assert.equal(resolve({hour}).outfit, 'eclipse');
}
assert.equal(resolve({hour: 23, outfit: 'eclipse'}, both).outfit, 'eclipse');
assert.equal(resolve({hour: 10, outfit: 'home'}, both).outfit, 'home');
assert.equal(resolve({hour: 0, outfit: 'constructor'}, both).outfit, 'eclipse');
assert.equal(resolve({outfit: 'home'}, ['eclipse']).outfit, 'eclipse');

const choices = Object.freeze({outfit: 'home', ears: true, clips: true,
                               headphones: false, accent: '#AAdEff'});
assert.deepEqual(resolve(choices), {...choices, outfit: 'eclipse', accent: '#aadeff'});
assert.deepEqual(resolve(choices, both), {...choices, accent: '#aadeff'});
assert.equal(resolve({...choices, wallpaperAccent: '#eeeeee'}).accent, '#aadeff');
for (const wallpaperAccent of ['#E4B5CD', '#abebcf', undefined, 'not-a-color']) {
    const actual = resolve({accent: 'wallpaper', wallpaperAccent}).accent;
    assert.equal(actual, wallpaperAccent?.startsWith('#') ? wallpaperAccent.toLowerCase() : wardrobe.defaultAccent);
}
assert.deepEqual(resolve({hour: 9, ears: 'false', accent: '#f00'}), {
    outfit: 'eclipse', ears: false, clips: false, headphones: false, accent: '#d592e2',
});
assert.equal(wardrobe.outfits.eclipse, '10 Eclipse');
assert.equal(wardrobe.outfits.home, '13 Home');
assert.equal(wardrobe.accessories.headphones, '12 Headphones');

assert.deepEqual(accentScale('#d592e2'), [1, 1, 1]);
assert.deepEqual(accentScale('invalid'), [1, 1, 1]);
assert.deepEqual(accentScale('#000000'), [0, 0, 0]);
assert.ok(Math.abs(accentScale('#ff0000')[0] - 1.503) < 0.001);
assert.ok(isAccent('Eclipse.Cuff.R', [0.665, 0.287, 0.761]));
assert.ok(isAccent('Eclipse.Pendant', [0.393, 0.225, 0.504]));
assert.ok(!isAccent('Eclipse.Cuff.R', [0.09, 0.04, 0.11]));
assert.ok(!isAccent('Eclipse.Eyelets.R', [0.809, 0.539, 0.809]));
assert.ok(!isAccent('Skin.CrownToFeet', [0.665, 0.287, 0.761]));
console.log('Гардероб, аксессуары и акцент проверены.');

const catalogue = ['eclipse', 'nova', 'lunaria', 'afterglow', 'basic'];
for (const id of catalogue) {
    assert.equal(resolve({outfit:id, hour:23}, catalogue).outfit,id);
}
for (const [hour,id] of [[6.99,'afterglow'],[7,'eclipse'],[21.99,'eclipse'],[22,'afterglow']]) {
    assert.equal(resolve({outfit:'auto',hour},catalogue).outfit,id);
}
assert.equal(resolve({outfit:'home'},catalogue).outfit,'afterglow');
