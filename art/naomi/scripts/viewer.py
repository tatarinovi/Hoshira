"""Автономный просмотр статической модели Наоми из GLB, экспортированного Blender."""

import argparse
import base64
import struct
from pathlib import Path


PAGE = r"""<!doctype html>
<html lang="ru">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Наоми · 3D-примерка</title>
<style>
* {box-sizing:border-box}
body {
  margin:0; height:100vh; height:100dvh; display:flex; flex-direction:column;
  color:#35294c; background:radial-gradient(ellipse at 50% 38%,#fffdff,#eee9fa 70%,#e5def4);
  font:15px/1.4 system-ui,sans-serif; font-variant-numeric:tabular-nums;
}
header,footer,nav,section,h1 {display:flex; align-items:center; gap:8px; flex-wrap:wrap; justify-content:center}
header,footer {padding:16px clamp(8px,3vw,44px); justify-content:space-between}
h1 {font-size:24px; margin:0; letter-spacing:-.04em}
svg {width:30px; fill:#7452a3}
small {font-size:11px; letter-spacing:.14em; color:#735794; text-transform:uppercase}
nav,button {border-radius:24px}
nav {padding:4px; gap:2px; background:#ffffffb8; box-shadow:0 4px 18px #68558410}
button {
  background:transparent; border:none; font:inherit; font-weight:500; color:inherit;
  padding:8px 14px; cursor:pointer; transition:background .15s;
}
button:hover {background:#e9e1f6}
button[aria-pressed=true] {background:#664398; color:white}
button:focus-visible,canvas:focus-visible {outline:2px solid #805cb6; outline-offset:-2px}
#cat {background:#ffffffb8; box-shadow:inset 0 0 0 1px #876eb13b}
#cat[aria-pressed=true] {background:#664398}
#cat::before {content:'＋ '; font-weight:bold}
#cat[aria-pressed=true]::before {content:'✓ '}
main {position:relative; flex:1; min-height:0}
canvas {display:block; width:100%; height:100%; touch-action:none; cursor:grab}
canvas:active {cursor:grabbing}
aside {text-align:center; font-size:13px; color:#69587d}
output {display:inline-block; min-width:45px; text-align:center}
#status {position:absolute; inset:40% 10% auto; text-align:center; pointer-events:none}
@media(max-width:860px){
 header,footer {justify-content:center; padding:8px}
 h1 {font-size:20px}
 body {font-size:13px}
 button {padding:7px 10px}
 aside {display:none}
}
@media(max-width:490px){
 #angles {width:100%; flex-wrap:nowrap}
 #angles button {padding:8px 0; flex:1; font-size:12px}
 header {gap:5px}
}
</style>
<header>
  <h1><svg viewBox="0 0 32 32" aria-hidden="true"><path d="M13 2Q14 15 26 17Q14 18 13 31Q11 18 0 17Q11 15 13 2M26 0Q26 6 32 7Q26 8 26 14Q25 8 20 7Q25 6 26 0"/></svg>Наоми <small>Эскиз 3D</small></h1>
  <section>
    <nav aria-label="Материал">
      <button id="color" aria-pressed="true">Цвет</button>
      <button id="clay" aria-pressed="false">Белая модель</button>
    </nav>
    <button id="cat" aria-pressed="false">Кошачьи ушки</button>
  </section>
</header>
<main>
  <canvas tabindex="0" aria-label="Голова Наоми. Поворот мышью или стрелками, масштаб колесом или клавишами плюс и минус."></canvas>
  <div id="status" role="status">Загрузка модели…</div>
</main>
<aside>Тяните для поворота · Shift и перетаскивание для сдвига · Колесо для масштаба</aside>
<footer>
  <nav id="angles" aria-label="Поворот"></nav>
  <section>
    <nav aria-label="Масштаб">
      <button id="minus" aria-label="Уменьшить">−</button><output></output><button id="plus" aria-label="Увеличить">+</button>
    </nav>
    <button id="reset">Сбросить вид</button>
  </section>
</footer>
<script>
'use strict';
const $ = selector => document.querySelector(selector);
const canvas = $('canvas');
const gl = canvas.getContext('webgl2', {antialias:true});
const vertex = `#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec3 color;
uniform mat4 model, rotation;
uniform vec2 scale, pan;
uniform float outline, retreat;
out vec3 N, C;
void main() {
    vec3 p = (model * vec4(position,1.)).xyz + vec3(0.,.033,0.);
    p = mat3(rotation) * p;
    N = normalize(mat3(rotation) * transpose(inverse(mat3(model))) * normal);
    C = color;
    p += N * outline;
    gl_Position = vec4(p.xy * scale + pan, retreat - p.z, 1.);
}`;
const fragment = `#version 300 es
precision highp float;
in vec3 N, C;
uniform vec3 base;
uniform float outline;
uniform bool clay, skin, lit;
out vec4 pixel;
vec3 srgb(vec3 c) {
    return mix(12.92*c, 1.055*pow(c,vec3(1./2.4))-.055, greaterThan(c,vec3(.0031308)));
}
void main() {
    if (outline > 0.) {
        pixel = vec4(.19,.125,.25,1.);
        return;
    }
    vec3 n = normalize(gl_FrontFacing ? N : -N);
    float light = dot(n,normalize(vec3(-.33,.61,.76)));
    vec3 rgb = C * base;
    if (clay) {
        rgb = vec3(.9,.87,.97)*(.39 + .61*max(light,0.)) + .04*n.y;
    } else if (lit) {
        float edge = skin ? -.32 : .12;
        float shade = smoothstep(edge-.10,edge+.10,light);
        rgb *= mix(skin ? vec3(.94,.74,.78) : vec3(.66,.62,.82),vec3(1.),shade);
    }
    pixel = vec4(srgb(rgb),1.);
}`;

function program() {
    const p = gl.createProgram();
    for (const [type, source] of [[gl.VERTEX_SHADER,vertex],[gl.FRAGMENT_SHADER,fragment]]) {
        const s = gl.createShader(type);
        gl.shaderSource(s,source);
        gl.compileShader(s);
        if (!gl.getShaderParameter(s,gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(s));
        gl.attachShader(p,s);
    }
    gl.linkProgram(p);
    if (!gl.getProgramParameter(p,gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p));
    gl.useProgram(p);
    const uniforms = {};
    for (let i=0; i<gl.getProgramParameter(p,gl.ACTIVE_UNIFORMS); i++) {
        const {name} = gl.getActiveUniform(p,i);
        uniforms[name] = gl.getUniformLocation(p,name);
    }
    return uniforms;
}

function load(data) {
    const bytes = Uint8Array.from(atob(data), c => c.charCodeAt(0));
    const length = new DataView(bytes.buffer).getUint32(12,true);
    const file = JSON.parse(new TextDecoder().decode(bytes.subarray(20,20+length)));
    const draws = [];
    const buffers = new Map();
    function bind(id,target) {
        const a = file.accessors[id], v = file.bufferViews[a.bufferView];
        if (!buffers.has(a.bufferView)) {
            const start = 28+length+(v.byteOffset||0);
            const buffer = gl.createBuffer();
            gl.bindBuffer(target,buffer);
            gl.bufferData(target,bytes.subarray(start,start+v.byteLength),gl.STATIC_DRAW);
            buffers.set(a.bufferView,buffer);
        } else gl.bindBuffer(target,buffers.get(a.bufferView));
        return a;
    }
    function visit(id,parent,cat=false) {
        const node = file.nodes[id], name = node.name || '';
        cat ||= name.startsWith('Cat.');
        const m = new DOMMatrix(node.matrix);
        if (!node.matrix) {
            const [x,y,z,w] = node.rotation || [0,0,0,1];
            m.translateSelf(...(node.translation||[0,0,0]));
            m.rotateAxisAngleSelf(x,y,z,Math.atan2(Math.hypot(x,y,z),w)*360/Math.PI);
            m.scaleSelf(...(node.scale||[1,1,1]));
        }
        const world = parent.multiply(m);
        for (const child of node.children||[]) visit(child,world,cat);
        if (node.mesh == null) return;
        const mirrored = world.m11*(world.m22*world.m33-world.m23*world.m32)
            - world.m12*(world.m21*world.m33-world.m23*world.m31)
            + world.m13*(world.m21*world.m32-world.m22*world.m31) < 0;
        for (const p of file.meshes[node.mesh].primitives) {
            if ((p.mode??4)!==4 || p.attributes.NORMAL==null) throw Error('Ожидались треугольники с нормалями');
            const vao = gl.createVertexArray();
            gl.bindVertexArray(vao);
            ['POSITION','NORMAL','COLOR_0'].forEach((key,i) => {
                if (p.attributes[key]==null) return;
                const a = bind(p.attributes[key],gl.ARRAY_BUFFER);
                gl.enableVertexAttribArray(i);
                gl.vertexAttribPointer(i,Number(a.type.at(-1)),a.componentType,!!a.normalized,
                    file.bufferViews[a.bufferView].byteStride||0,a.byteOffset||0);
            });
            const indices = p.indices==null ? null : bind(p.indices,gl.ELEMENT_ARRAY_BUFFER);
            const material = file.materials?.[p.material];
            const base = material?.pbrMetallicRoughness?.baseColorFactor || [1,1,1];
            const skin = /^(Skin|Ear)/.test(name);
            const lit = (skin || /^(Hair|Cat)/.test(name)) && !/stroke|ink|line|highlight|lash|brow/i.test(name);
            draws.push({vao,indices,count:file.accessors[p.attributes.POSITION].count,
                model:world.toFloat32Array(),mirrored,cat,skin,lit,base:base.slice(0,3)});
        }
    }
    for (const id of file.scenes[file.scene||0].nodes) visit(id,new DOMMatrix());
    return draws;
}

function start(data) {
    if (!gl) throw Error('Для просмотра включите WebGL 2 в браузере.');
    const u = program(), draws = load(data);
    gl.enable(gl.DEPTH_TEST);
    gl.vertexAttrib3f(2,1,1,1);
    gl.cullFace(gl.FRONT);
    let yaw=0, pitch=0, zoom=1, dx=0, dy=0, cat=false, clay=false;
    function render() {
        const w=canvas.clientWidth, h=canvas.clientHeight;
        if (!w || !h) return;
        const dpr=Math.min(devicePixelRatio,2);
        if (canvas.width!==Math.round(w*dpr)) canvas.width=Math.round(w*dpr);
        if (canvas.height!==Math.round(h*dpr)) canvas.height=Math.round(h*dpr);
        gl.viewport(0,0,canvas.width,canvas.height);
        gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);
        const scale=2*zoom*Math.min(h,w*1.3)/.434;
        gl.uniform2f(u.scale,scale/w,scale/h);
        gl.uniform2f(u.pan,2*dx/w,-2*dy/h);
        const rotation=new DOMMatrix().rotateAxisAngle(1,0,0,pitch).rotateAxisAngle(0,1,0,-yaw);
        gl.uniformMatrix4fv(u.rotation,false,rotation.toFloat32Array());
        gl.uniform1i(u.clay,clay);
        for (const outline of clay ? [false] : [false,true]) {
            if (outline) gl.enable(gl.CULL_FACE);
            else gl.disable(gl.CULL_FACE);
            gl.uniform1f(u.outline,outline ? .00072 : 0);
            for (const d of draws) {
                if ((!cat && d.cat) || (outline && !d.lit)) continue;
                gl.frontFace(d.mirrored ? gl.CW : gl.CCW);
                gl.uniformMatrix4fv(u.model,false,d.model);
                gl.uniform3fv(u.base,d.base);
                gl.uniform1i(u.skin,d.skin);
                gl.uniform1i(u.lit,d.lit);
                gl.uniform1f(u.retreat,outline ? (d.skin ? .006 : .0006) : 0);
                gl.bindVertexArray(d.vao);
                if (d.indices) gl.drawElements(gl.TRIANGLES,d.indices.count,d.indices.componentType,d.indices.byteOffset||0);
                else gl.drawArrays(gl.TRIANGLES,0,d.count);
            }
        }
        $('output').value=Math.round(zoom*100)+'%';
        for (const b of $('#angles').children)
            b.setAttribute('aria-pressed',pitch===0 && (yaw-Number(b.value))%360===0);
        $('#color').setAttribute('aria-pressed',!clay);
        $('#clay').setAttribute('aria-pressed',clay);
        $('#cat').setAttribute('aria-pressed',cat);
    }

    function rotate(x,y) {
        yaw=(yaw+x)%360;
        pitch=Math.max(-90,Math.min(90,pitch+y));
        render();
    }
    function magnify(factor) {
        zoom=Math.max(.45,Math.min(5,zoom*factor));
        render();
    }
    for (const angle of [-135,-90,-45,0,45,90,135,180]) {
        const b=document.createElement('button');
        b.value=angle;
        b.textContent=(angle>0 && angle<180 ? '+' : '')+angle+'°';
        b.onclick=()=>{yaw=angle; pitch=0; render()};
        $('#angles').append(b);
    }
    $('#color').onclick=()=>{clay=false; render()};
    $('#clay').onclick=()=>{clay=true; render()};
    $('#cat').onclick=()=>{cat=!cat; render()};
    $('#minus').onclick=()=>magnify(1/1.2);
    $('#plus').onclick=()=>magnify(1.2);
    $('#reset').onclick=canvas.ondblclick=()=>{yaw=pitch=dx=dy=0; zoom=1; render()};
    canvas.onwheel=e=>{e.preventDefault(); magnify(Math.exp(-e.deltaY*(e.deltaMode ? .045 : .0015)))};
    canvas.onkeydown=e=>{
        const arrows={ArrowLeft:[-5,0],ArrowRight:[5,0],ArrowUp:[0,-5],ArrowDown:[0,5]};
        if (Object.hasOwn(arrows,e.key)) rotate(...arrows[e.key]);
        else if (e.key==='+' || e.key==='=') magnify(1.2);
        else if (e.key==='-') magnify(1/1.2);
        else return;
        e.preventDefault();
    };
    const pointers=new Map();
    canvas.onpointerdown=e=>{canvas.setPointerCapture(e.pointerId); pointers.set(e.pointerId,e)};
    canvas.onlostpointercapture=e=>pointers.delete(e.pointerId);
    canvas.onpointermove=e=>{
        const last=pointers.get(e.pointerId);
        if (!last) return;
        pointers.set(e.pointerId,e);
        const x=e.clientX-last.clientX, y=e.clientY-last.clientY;
        if (pointers.size===2) {
            const other=[...pointers.values()].find(p=>p!==e);
            const distance=p=>Math.max(1,Math.hypot(p.clientX-other.clientX,p.clientY-other.clientY));
            dx+=x/2; dy+=y/2;
            magnify(distance(e)/distance(last));
        } else if (e.shiftKey) {dx+=x; dy+=y; render()}
        else rotate(-x*.42,y*.42);
    };
    new ResizeObserver(render).observe(canvas);
    render();
    $('#status').hidden=true;
}

try {start('__GLB__')}
catch (e) {$('#status').textContent='Не удалось показать модель. '+e.message; console.error(e)}
</script>
</html>
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--body", action="store_true", help="Ростовой вид с центром на уровне таза")
    args = parser.parse_args()
    data = args.input.read_bytes()
    if len(data) < 28 or data[:12] != struct.pack("<4sII", b"glTF", 2, len(data)):
        parser.error("Нужен файл GLB 2.0")
    if args.input.resolve() == args.output.resolve():
        parser.error("Укажите отдельный файл для HTML")
    page = PAGE
    if args.body:
        page = (page.replace('Эскиз 3D', 'Тело 02').replace('Голова Наоми.', 'Наоми в полный рост.')
                .replace('vec3(0.,.033,0.)', 'vec3(0.,.68263,0.)')
                .replace('Math.min(h,w*1.3)/.434', 'Math.min(h,w*1.90)/1.8408')
                .replace('Math.min(5,zoom*factor)', 'Math.min(14,zoom*factor)')
                .replace('/^(Hair|Cat)/', '/^(Hair|Cat|Fit)/'))
    args.output.write_text(page.replace("__GLB__", base64.b64encode(data).decode("ascii")), encoding="utf-8")


if __name__ == "__main__":
    main()
