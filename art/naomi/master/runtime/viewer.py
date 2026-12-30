"""Автономный HTML для локальной проверки GLB из master/portable.py."""

import argparse
import base64
import json
import struct
from pathlib import Path


PAGE = r"""<!doctype html>
<html lang="ru">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'">
<title>Наоми · Eclipse</title>
<style>
* {box-sizing:border-box}
:root {--ink:#362d4c; --accent:#6546a1; --muted:#706382; --line:#67529b23}
body {
  margin:0; height:100vh; height:100dvh; display:flex; flex-direction:column;
  color:var(--ink); background:radial-gradient(ellipse at 50% 40%,#fff 0%,#fbf8ff 34%,#eae6f9 97%);
  font:14px/1.35 system-ui,sans-serif; font-variant-numeric:tabular-nums;
}
header,footer,nav,section,h1 {display:flex; align-items:center; justify-content:center; gap:10px}
header {padding:18px clamp(12px,3vw,50px) 6px; justify-content:space-between; flex-wrap:wrap}
h1 {margin:0; font-size:24px; letter-spacing:-.04em}
small {font-size:11px; font-weight:650; letter-spacing:.16em; color:var(--muted); text-transform:uppercase}
svg {width:31px; fill:var(--accent)}
nav,button {border-radius:24px}
nav {padding:4px; gap:2px; background:#ffffffcc; box-shadow:0 3px 18px #4537660c,inset 0 0 0 1px var(--line)}
button {
  background:transparent; border:0; font:inherit; font-weight:550; color:inherit; white-space:nowrap;
  padding:8px 14px; cursor:pointer;
}
button:hover {background:#e9e1f6}
button[aria-pressed=true], #play {background:var(--accent); color:white}
#play:hover {background:#4c3084}
:focus-visible {outline:2px solid #7a59b9; outline-offset:-2px}
#extras button:before {content:'＋ '; font-weight:bold}
#extras [aria-pressed=true]:before {content:'✓ '}
main {position:relative; flex:1; min-height:0}
canvas {display:block; width:100%; height:100%; touch-action:none; cursor:grab}
canvas:active {cursor:grabbing}
#status {position:absolute; inset:40% 10% auto; text-align:center; pointer-events:none}
footer {flex-direction:column; padding:6px 12px 15px}
section {width:min(100%,830px); flex-wrap:wrap}
#view {justify-content:space-between}
#view button {padding-inline:11px}
#home {display:grid; place-items:center; width:42px; height:42px}
#home svg {width:20px; fill:none; stroke:currentColor; stroke-width:1.9; stroke-linecap:round; stroke-linejoin:round}
#zoom {min-width:42px; text-align:center}
#track {padding:6px; border-radius:25px; background:#ffffffcc; box-shadow:0 4px 20px #4537660e,inset 0 0 0 1px var(--line)}
#clips {background:none; box-shadow:none; padding:0}
#clips button[aria-pressed=true] {color:#553492; background:#e6dcfc}
#secondary {box-shadow:inset 0 0 0 1px var(--line); padding:7px 10px; font-size:12px}
#secondary:before {content:'○ '}
#secondary[aria-pressed=true]:before {content:'✓ '}
#timeline {display:flex; flex:1; align-items:center; gap:10px; padding-right:10px}
#frame {font-size:13px; color:var(--muted); min-width:67px; text-align:right}
#play {padding:0; height:36px; width:36px; display:grid; place-items:center}
#play svg {fill:currentColor; width:20px}
#play[aria-pressed=true] .play, #play[aria-pressed=false] .pause {display:none}
input {width:80px; flex:1; accent-color:var(--accent); cursor:pointer}
aside {color:var(--muted); font-size:12px; text-align:center}
[hidden] {display:none}
@media(max-width:850px),(max-height:650px){
 header {justify-content:center; padding:8px 8px 0}
 h1 {font-size:20px}
 body {font-size:13px}
 aside {display:none}
 footer {gap:6px; padding:3px 8px 8px}
 button,#view button {padding:6px 9px}
 #view #home {width:37px; height:37px; padding:0}
}
@media(max-width:700px){
 header,#view {gap:4px}
 h1 {margin-right:auto}
 #extras {order:3; min-width:54%}
 #view {justify-content:center}
 #angles, #clips {flex-basis:100%}
 #angles button,#clips button {padding:6px 0; flex:1; min-width:0}
 #timeline {padding-inline:4px}
 #clips {font-size:12px}
 input {min-width:36px; width:36px}
 #track {border-radius:20px; gap:6px}
}
@media(max-width:375px) {
 small {display:none}
 button,#view button {padding:6px}
 #angles {font-size:11px}
}
@media(max-height:510px) and (min-width:560px){
 header {gap:4px}
 h1,#zoom,#home {display:none}
 #view {flex-wrap:nowrap}
 #track {gap:3px}
 #timeline {gap:5px; padding-right:4px}
 #angles,#clips {flex-basis:auto; flex:1}
 #angles button,#clips button {padding:5px}
 footer {gap:2px}
 body {font-size:12px}
}
</style>
<header>
  <h1><svg viewBox="0 0 32 32" aria-hidden="true"><path d="M26 21A13 13 0 1 1 12 4A12 12 0 0 0 26 21M23 1Q23 9 31 10Q23 11 23 19Q22 11 15 10Q22 9 23 1"/></svg>Наоми <small>Eclipse</small></h1>
  <nav id="extras" aria-label="Аксессуары" hidden></nav>
  <nav id="style" aria-label="Отрисовка">
    <button id="flat" aria-pressed="false" title="Unlit">Цвет</button>
    <button id="toon" aria-pressed="true" title="Toon">Тени и контур</button>
  </nav>
</header>
<main>
  <canvas tabindex="0" aria-label="Наоми. Вращение стрелками, масштаб клавишами плюс и минус, воспроизведение пробелом."></canvas>
  <div id="status" role="status">Загрузка модели…</div>
</main>
<footer>
  <section id="view" aria-label="Камера">
    <nav id="angles" aria-label="Ракурс"></nav>
    <nav aria-label="План">
      <button id="body">В рост</button><button id="portrait">Портрет</button>
    </nav>
    <nav aria-label="Масштаб">
      <button id="minus" aria-label="Уменьшить">−</button><output id="zoom"></output>
      <button id="plus" aria-label="Увеличить">+</button>
    </nav>
    <button id="home" aria-label="Сбросить вид" title="Сбросить вид">
      <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 10a8.5 8.5 0 1 1 1 7M4 4v6h6"/></svg>
    </button>
  </section>
  <section id="track" aria-label="Анимация" hidden>
    <nav id="clips" aria-label="Клип"></nav>
    <div id="timeline">
      <button id="play" aria-pressed="false" aria-label="Воспроизведение">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path class="play" d="M6 3v18l15-9z"/><path class="pause" d="M5 4h5v16H5zM14 4h5v16h-5z"/></svg>
      </button>
      <input id="seek" type="range" min="1" max="181" value="1" aria-label="Кадр">
      <span id="frame"></span>
      <button id="secondary" hidden aria-pressed="true" title="Сравнить тот же кадр с инерцией и без неё">Инерция</button>
    </div>
  </section>
  <aside>Тяните для поворота · Shift и перетаскивание для сдвига · Колесо для масштаба · Пробел для паузы · Shift + ← → для шага на 30 кадров</aside>
</footer>
<script>
'use strict';
const $ = selector => document.querySelector(selector);
const canvas = $('canvas');
const gl = canvas.getContext('webgl2',{antialias:true,preserveDrawingBuffer:true});
const clamp = (x,min,max) => Math.max(min,Math.min(max,x));
const pressed = (button,value) => button.setAttribute('aria-pressed',value);
const vertex = `#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec4 color;
layout(location=3) in uvec4 joints;
layout(location=4) in vec4 weights;
layout(std140) uniform Rig { mat4 bones[JOINT_COUNT]; };
uniform mat4 rotation;
uniform vec2 scale, pan;
uniform float center, outline, retreat;
out vec3 N;
out vec4 C;
void main() {
    mat4 skin = weights.x * bones[joints.x] + weights.y * bones[joints.y]
              + weights.z * bones[joints.z] + weights.w * bones[joints.w];
    vec3 p = (skin * vec4(position,1.)).xyz;
    p.y -= center;
    p = mat3(rotation) * p;
    N = normalize(mat3(rotation) * mat3(skin) * normal);
    C = color;
    p += N * outline;
    gl_Position = vec4(p.xy * scale + pan, (retreat - p.z)*.5, 1.);
}`;
const fragment = `#version 300 es
precision highp float;
in vec3 N;
in vec4 C;
uniform bool lit, skin;
uniform float outline;
out vec4 pixel;
vec3 srgb(vec3 c) {
    return mix(12.92*c, 1.055*pow(c,vec3(1./2.4))-.055, greaterThan(c,vec3(.0031308)));
}
void main() {
    if (outline > 0.) {
        pixel = vec4(.165,.10,.235,1.);
        return;
    }
    vec3 rgb = C.rgb;
    if (lit) {
        vec3 n = normalize(gl_FrontFacing ? N : -N);
        float light = dot(n,normalize(vec3(-.33,.61,.76)));
        float edge = skin ? -.32 : .12;
        float shade = smoothstep(edge-.10,edge+.10,light);
        rgb *= mix(skin ? vec3(.94,.74,.78) : vec3(.66,.62,.82),vec3(1.),shade);
    }
    pixel = vec4(srgb(rgb),C.a);
}`;

function program(count) {
    const p = gl.createProgram();
    for (const [type, source] of [[gl.VERTEX_SHADER,vertex],[gl.FRAGMENT_SHADER,fragment]]) {
        const s = gl.createShader(type);
        gl.shaderSource(s,source.replace('JOINT_COUNT',count));
        gl.compileShader(s);
        if (!gl.getShaderParameter(s,gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(s));
        gl.attachShader(p,s);
    }
    gl.linkProgram(p);
    if (!gl.getProgramParameter(p,gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p));
    gl.useProgram(p);
    gl.uniformBlockBinding(p,gl.getUniformBlockIndex(p,'Rig'),0);
    const uniforms = {};
    for (const key of ['rotation','scale','pan','center','outline','retreat','lit','skin'])
        uniforms[key] = gl.getUniformLocation(p,key);
    return uniforms;
}

// Матрицы в порядке столбцов glTF. У мешей единичная трансформация.
function multiply(a,b,out) {
    for (let j=0;j<16;j+=4)
        for (let i=0;i<4;i++)
            out[j+i]=a[i]*b[j]+a[i+4]*b[j+1]+a[i+8]*b[j+2]+a[i+12]*b[j+3];
}

function compose({translation:t,rotation:[x,y,z,w],scale:[a,b,c],local:m}) {
    m[0]=(1-2*(y*y+z*z))*a; m[1]=2*(x*y+z*w)*a; m[2]=2*(x*z-y*w)*a;
    m[4]=2*(x*y-z*w)*b; m[5]=(1-2*(x*x+z*z))*b; m[6]=2*(y*z+x*w)*b;
    m[8]=2*(x*z+y*w)*c; m[9]=2*(y*z-x*w)*c; m[10]=(1-2*(x*x+y*y))*c;
    m.set(t,12); m[15]=1;
}

// Частота затухающих колебаний, отклик вокруг X и Z на поворот, отклик на наклон.
// У кончика родитель — прядь, поэтому его ось Z направлена обратно.
const sway={
    'Hair.Fringe':   [24,-.15, .48,.45],
    'Hair.Temple.L': [21, .55, .28,.58],
    'Hair.Temple.R': [21,-.55, .28,.58],
    'Hair.Nape.L':   [17, .62,-.32,.74],
    'Hair.Nape.R':   [17,-.62,-.32,.74],
    'Hair.Back':     [16,   0,-.85,.85],
    'Hair.Fall.R':   [15,-.58, .29,.65],
    'Hair.Tip.R':    [13,-.24,-.41,.40],
    'Hair.Wisp':     [23,-.14, .30,.26],
    'Hair.Sweep':    [20,-.32, .18,.34],
    'Hair.Part.L':   [25, .18, .16,.25],
    'Hair.TempleTip.L':[18,.29,.17,.37],
    'Hair.TempleTip.R':[20,-.28,.13,.27],
    'Hair.NapeTip.L':[15, .42,-.17,.47],
    'Hair.NapeTip.R':[16,-.37,-.16,.42],
    'Hair.BackTip':  [14, .12,-.39,.38],
    'Hair.Inner.R':  [17,-.29,-.27,.42],
    'Hair.Middle.R': [12,-.18,-.31,.36],
    'Hair.End.R':    [10,-.25,-.46,.44]
};

// Точное решение затухающей пружины за dt секунд, включая редкие кадры.
function spring() {
    let angle=0, speed=0;
    return (dt,frequency,delta)=>{
        const decay=10, scale=Math.exp(-decay*dt);
        const c=scale*Math.cos(frequency*dt), s=scale*Math.sin(frequency*dt)/frequency;
        const next=(c+decay*s)*angle+s*speed;
        speed=(c-decay*s)*speed-(frequency*frequency+decay*decay)*s*angle;
        angle=clamp(next+delta,-.065,.065);
        if (Math.abs(angle)<.00012 && Math.abs(speed)<.002) angle=speed=0;
        return angle;
    };
}

// Меняем только базис локальной матрицы. Позиция сустава и ключи клипа остаются исходными.
function swing(m,x,z) {
    const cx=Math.cos(x), sx=Math.sin(x), cz=Math.cos(z), sz=Math.sin(z);
    for (let i=0;i<12;i+=4) {
        const a=m[i], b=cx*m[i+1]-sx*m[i+2];
        m[i+2]=sx*m[i+1]+cx*m[i+2];
        m[i]=cz*a-sz*b;
        m[i+1]=sz*a+cz*b;
    }
}

function sample({times,values,out,rotation},time) {
    let lo=0, hi=times.length-1;
    while (hi-lo>1) {
        const mid=(lo+hi)>>1;
        if (times[mid]>time) hi=mid;
        else lo=mid;
    }
    const size=out.length, a=size*lo, b=size*hi;
    let v=hi===lo ? 0 : clamp((time-times[lo])/(times[hi]-times[lo]),0,1), u=1-v;
    if (rotation) {
        let dot=0;
        for (let i=0;i<4;i++) dot+=values[a+i]*values[b+i];
        if (Math.abs(dot)<.9995) {
            const theta=Math.acos(Math.abs(dot)), sin=Math.sin(theta);
            u=Math.sin(u*theta)/sin;
            v=Math.sin(v*theta)/sin;
        }
        if (dot<0) v=-v;
    }
    for (let i=0;i<size;i++) out[i]=u*values[a+i]+v*values[b+i];
    if (rotation) {
        const norm=Math.hypot(...out);
        for (let i=0;i<4;i++) out[i]/=norm;
    }
}

// Морфы смешиваются до скиннинга. Обновляем лишь изменённые буферы.
function morphBuffer(base,targets,weights,buffer) {
    const previous=weights.slice(), result=base.slice();
    return () => {
        if (weights.every((w,i)=>w===previous[i])) return;
        previous.set(weights);
        result.set(base);
        for (let i=0;i<weights.length;i++) {
            const w=weights[i], delta=targets[i];
            if (w===0) continue;
            for (let j=0;j<delta.length;j++) result[j]+=w*delta[j];
        }
        gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
        gl.bufferSubData(gl.ARRAY_BUFFER,0,result);
    };
}

function load(data) {
    let bytes;
    if (Uint8Array.fromBase64) bytes=Uint8Array.fromBase64(data);
    else {
        const raw=atob(data);
        bytes=new Uint8Array(raw.length);
        for (let i=0;i<raw.length;i++) bytes[i]=raw.charCodeAt(i);
    }
    const length=new DataView(bytes.buffer).getUint32(12,true);
    const file=JSON.parse(new TextDecoder().decode(bytes.subarray(20,20+length)));
    const types={5126:Float32Array,5121:Uint8Array,5123:Uint16Array,5125:Uint32Array};
    function read(id) {
        const a=file.accessors[id], view=file.bufferViews[a.bufferView];
        const Type=types[a.componentType];
        return new Type(bytes.buffer,28+length+(view.byteOffset||0),view.byteLength/Type.BYTES_PER_ELEMENT);
    }

    const skin=file.skins[0], inverse=read(skin.inverseBindMatrices);
    const palette=new Float32Array(16*skin.joints.length);
    if (palette.byteLength>gl.getParameter(gl.MAX_UNIFORM_BLOCK_SIZE)) throw Error('Слишком много костей для устройства');
    const uniforms=program(skin.joints.length);
    gl.bindBufferBase(gl.UNIFORM_BUFFER,0,gl.createBuffer());
    gl.bufferData(gl.UNIFORM_BUFFER,palette.byteLength,gl.DYNAMIC_DRAW);
    const states=file.nodes.map(n=>({
        translation:new Float32Array(n.translation||[0,0,0]),
        rotation:new Float32Array(n.rotation||[0,0,0,1]),
        scale:new Float32Array(n.scale||[1,1,1]),
        weights:new Float32Array(file.meshes[n.mesh]?.weights||[])
    }));
    const bones=[], hair=[];
    function visit(id,parent) {
        const joint=skin.joints.indexOf(id), bone=states[id];
        bone.parent=parent;
        bone.local=new Float32Array(16);
        bone.world=new Float32Array(16);
        bone.inverse=inverse.subarray(16*joint,16*joint+16);
        bone.final=palette.subarray(16*joint,16*joint+16);
        const name=file.nodes[id].name;
        if (sway[name]) {
            bone.sway={profile:sway[name],x:spring(),z:spring(),tip:/^Hair\.(Tip|Middle|End)\.R$/.test(name)};
            hair.push(bone.sway);
        }
        bones.push(bone);
        for (const child of file.nodes[id].children||[]) visit(child,bone);
    }
    visit(skin.skeleton,null);
    const clips=new Map();
    for (const anim of file.animations||[]) {
        const channels=anim.channels.map(({sampler,target})=>{
            const {input,output}=anim.samplers[sampler];
            const out=states[target.node][target.path];
            return {times:read(input),values:read(output),out,rest:out.slice(),rotation:target.path==='rotation'};
        });
        clips.set(anim.name,{channels,off:anim.name.endsWith('.Off'),duration:Math.max(...channels.map(c=>c.times.at(-1)))});
    }

    const draws=[], morphs=[], pressure=[];
    file.nodes.forEach((node,id)=>{
        if (node.mesh==null) return;
        const {group,kind}=node.extras;
        const mesh=file.meshes[node.mesh];
        const press=mesh.extras?.targetNames?.indexOf('Headset.Press') ?? -1;
        if (press>=0) pressure.push({weights:states[id].weights,press});
        for (const p of mesh.primitives) {
            const vao=gl.createVertexArray();
            gl.bindVertexArray(vao);
            ['POSITION','NORMAL','COLOR_0','JOINTS_0','WEIGHTS_0'].forEach((key,i)=>{
                const attr=p.attributes[key], a=file.accessors[attr], data=read(attr);
                const buffer=gl.createBuffer(), morph=i===0 && p.targets;
                gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
                gl.bufferData(gl.ARRAY_BUFFER,data,morph ? gl.DYNAMIC_DRAW : gl.STATIC_DRAW);
                if (morph) morphs.push(morphBuffer(data,p.targets.map(t=>read(t.POSITION)),states[id].weights,buffer));
                gl.enableVertexAttribArray(i);
                const size=Number(a.type.at(-1));
                if (key==='JOINTS_0') gl.vertexAttribIPointer(i,size,a.componentType,0,0);
                else gl.vertexAttribPointer(i,size,a.componentType,!!a.normalized,0,0);
            });
            gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,gl.createBuffer());
            gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,read(p.indices),gl.STATIC_DRAW);
            const blend=file.materials[p.material].alphaMode==='BLEND';
            const lit=!['Eye','Ink'].includes(kind) && !/Silk|Stroke|Highlight|Ink/i.test(node.name);
            draws.push({vao,group,name:node.name,skin:kind==='Skin',lit,blend,indices:file.accessors[p.indices]});
        }
    });
    let previous=null, sampled=-1, lastPress=false;
    function pose(clip,time,headphones,moving) {
        const changed=clip!==previous || sampled!==time;
        if (changed) {
            if (clip!==previous) {
                for (const c of previous?.channels||[]) c.out.set(c.rest);
                previous=clip;
            }
            for (const c of clip?.channels||[]) sample(c,time);
            sampled=time;
        }
        if (changed || headphones!==lastPress) {
            for (const {weights,press} of pressure) weights[press]=Number(headphones);
            for (const update of morphs) update();
            lastPress=headphones;
        }
        for (const bone of bones) {
            compose(bone);
            if (moving && bone.sway && !clip?.off) {
                const {rx,rz,tip}=bone.sway;
                const gain=headphones && !tip ? .32 : 1;
                swing(bone.local,rx*gain,rz*gain);
            }
            if (bone.parent) multiply(bone.parent.world,bone.local,bone.world);
            else bone.world.set(bone.local);
            multiply(bone.world,bone.inverse,bone.final);
        }
        gl.bufferSubData(gl.UNIFORM_BUFFER,0,palette);
    }
    return {draws,clips,pose,uniforms,hair};
}

function start(data) {
    if (!gl) throw Error('Для просмотра включите WebGL 2 в браузере.');
    const {draws,clips,pose,uniforms:u,hair}=load(data);
    const hidden=new Set(['ears','clips','headphones']);
    const opaque=draws.filter(d=>!d.blend), transparent=draws.filter(d=>d.blend);
    const contours=opaque.filter(d=>d.lit && !/Lid/.test(d.name));
    gl.enable(gl.DEPTH_TEST);
    gl.cullFace(gl.FRONT);
    gl.blendFuncSeparate(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ONE,gl.ONE_MINUS_SRC_ALPHA);
    let yaw=0, pitch=0, zoom=1, dx=0, dy=0, portrait=false, toon=true;
    function draw(list,outline) {
        for (const d of list) {
            if (hidden.has(d.group)) continue;
            gl.uniform1i(u.skin,d.skin);
            gl.uniform1i(u.lit,toon && d.lit);
            gl.uniform1f(u.retreat,outline ? (d.skin ? .006 : .001) : 0);
            gl.bindVertexArray(d.vao);
            gl.drawElements(gl.TRIANGLES,d.indices.count,d.indices.componentType,0);
        }
    }
    let scale;
    function render() {
        gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);
        gl.uniform1f(u.outline,0);
        draw(opaque,false);
        if (toon) {
            gl.enable(gl.CULL_FACE);
            gl.uniform1f(u.outline,clamp(2/scale,.00065,.0022));
            draw(contours,true);
            gl.disable(gl.CULL_FACE);
            gl.uniform1f(u.outline,0);
        }
        if (transparent.length) {
            gl.depthMask(false);
            gl.enable(gl.BLEND);
            draw(transparent,false);
            gl.disable(gl.BLEND);
            gl.depthMask(true);
        }
    }
    function camera() {
        const w=canvas.clientWidth, h=canvas.clientHeight;
        if (!w || !h) return;
        const dpr=Math.min(devicePixelRatio,2);
        if (canvas.width!==Math.round(w*dpr)) canvas.width=Math.round(w*dpr);
        if (canvas.height!==Math.round(h*dpr)) canvas.height=Math.round(h*dpr);
        gl.viewport(0,0,canvas.width,canvas.height);
        const rotation=new DOMMatrix().rotateAxisAngle(1,0,0,pitch).rotateAxisAngle(0,1,0,-yaw);
        gl.uniformMatrix4fv(u.rotation,false,rotation.toFloat32Array());
        scale=2*zoom*(portrait ? Math.min(h,w*1.25)/.475 : Math.min(h,w*1.9)/1.95);
        gl.uniform1f(u.center,portrait ? -.02 : -.635);
        gl.uniform2f(u.scale,scale/w,scale/h);
        gl.uniform2f(u.pan,2*dx/w,-2*dy/h);
        $('#zoom').value=Math.round(zoom*100)+'%';
        for (const b of $('#angles').children) pressed(b,pitch===0 && (yaw-Number(b.value))%360===0);
        pressed($('#body'),!portrait);
        pressed($('#portrait'),portrait);
        render();
    }
    function button(parent,label,value,click) {
        const b=document.createElement('button');
        b.value=value;
        b.textContent=label;
        b.onclick=()=>click(value,b);
        $(parent).append(b);
        return b;
    }
    for (const [group,label] of Object.entries({ears:'Ушки',clips:'Заколки',headphones:'Наушники'})) {
        if (!draws.some(d=>d.group===group)) continue;
        $('#extras').hidden=false;
        const b=button('#extras',label,group,()=>{
            if (!hidden.delete(group)) hidden.add(group);
            pressed(b,!hidden.has(group));
            if (group==='headphones') applyPose();
            render();
        });
        pressed(b,false);
    }
    function style(enabled) {
        toon=enabled;
        pressed($('#flat'),!toon);
        pressed($('#toon'),toon);
        render();
    }
    $('#flat').onclick=()=>style(false);
    $('#toon').onclick=()=>style(true);
    for (const angle of [-135,-90,-45,0,45,90,135,180]) {
        const label=(angle>0 && angle<180 ? '+' : '')+angle+'°';
        button('#angles',label,angle,()=>{settle(); yaw=angle; pitch=0; camera()});
    }
    function framing(close) {
        portrait=close;
        zoom=1;
        dx=dy=0;
        camera();
    }
    $('#body').onclick=()=>framing(false);
    $('#portrait').onclick=()=>framing(true);
    $('#home').onclick=canvas.ondblclick=()=>{settle(); yaw=pitch=0; framing(false)};
    function rotate(x,y) {
        yaw=(yaw+x)%360;
        const next=clamp(pitch+y,-90,90);
        turn+=x;
        tilt+=next-pitch;
        pitch=next;
        schedule();
    }
    function magnify(factor) {
        zoom=clamp(zoom*factor,.3,portrait ? 5 : 14);
        camera();
    }
    $('#minus').onclick=()=>magnify(1/1.2);
    $('#plus').onclick=()=>magnify(1.2);
    canvas.onwheel=e=>{e.preventDefault(); magnify(Math.exp(-e.deltaY*(e.deltaMode ? .045 : .0015)))};
    canvas.onkeydown=e=>{
        const arrows={ArrowLeft:[-5,0],ArrowRight:[5,0],ArrowUp:[0,-5],ArrowDown:[0,5]};
        if (e.shiftKey && ['ArrowLeft','ArrowRight'].includes(e.key)) return;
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
        } else if (e.shiftKey) {dx+=x; dy+=y; camera()}
        else rotate(-x*.42,y*.42);
    };

    const seek=$('#seek'), frame=$('#frame'), play=$('#play');
    let clip=null, seconds=0, startTime=0, request=null, playing=false;
    let turn=0, tilt=0, moving=false, last=0;
    function applyPose() {
        pose(clip,seconds,!hidden.has('headphones'),moving);
    }
    function settle() {
        turn=tilt=0;
        if (!playing && request!==null) {
            cancelAnimationFrame(request);
            request=null;
        }
        if (!moving) return;
        for (const h of hair) {
            h.x=spring();
            h.z=spring();
        }
        moving=false;
        applyPose();
    }
    function update(time) {
        seconds=time;
        applyPose();
        const index=1+Math.round(30*time);
        if (frame.textContent!==index+' / '+seek.max) {
            seek.value=index;
            frame.textContent=index+' / '+seek.max;
        }
    }
    function schedule() {
        if (request===null) request=requestAnimationFrame(tick);
    }
    function tick(now) {
        request=null;
        const rotated=turn!==0 || tilt!==0;
        if (moving || rotated) {
            const dt=Math.max(0,now-last)/1000, angle=yaw*Math.PI/180;
            last=now;
            moving=false;
            for (const h of hair) {
                const [frequency,x,z,p]=h.profile;
                h.rx=h.x(dt,frequency,.002*(x*turn-p*tilt*Math.cos(angle)));
                h.rz=h.z(dt,frequency,.002*(z*turn+(h.tip ? -p : p)*tilt*Math.sin(angle)));
                if (h.rx || h.rz) moving=true;
            }
            turn=tilt=0;
        }
        if (playing) update(Math.max(0,(now-startTime)/1000)%clip.duration);
        else applyPose();
        if (rotated) camera();
        else render();
        if (playing || moving) schedule();
    }
    function playback(active) {
        playing=active;
        startTime=performance.now()-seconds*1000;
        if (playing) schedule();
        else settle();
        pressed(play,active);
        play.title=active ? 'Пауза' : 'Воспроизвести';
    }
    const secondary=$('#secondary');
    let baseName, inertia=true;
    function select(name,time,active,keepView=false) {
        if (!clips.has(name)) throw Error('Нет клипа '+name);
        settle();
        clip=clips.get(name);
        seek.max=1+Math.round(30*clip.duration);
        baseName=name.replace(/\.Off$/,'');
        secondary.hidden=!clips.has(baseName+'.Off');
        if (!secondary.hidden) inertia=name===baseName;
        pressed(secondary,inertia);
        for (const b of $('#clips').children) pressed(b,b.value===baseName);
        update(clamp(time,0,clip.duration));
        if (keepView) camera();
        else framing(baseName!=='QC.Body' && baseName!=='QC.Step');
        playback(active);
    }
    const variant=name=>!inertia && clips.has(name+'.Off') ? name+'.Off' : name;
    secondary.onclick=()=>{
        inertia=!inertia;
        select(variant(baseName),seconds,playing,true);
    };
    for (const [key,label] of Object.entries({Body:'Тело',Face:'Мимика',Voice:'Речь',Hair:'Волосы',Snap:'Поворот',Step:'Шаг'})) {
        const name='QC.'+key;
        if (!clips.has(name)) continue;
        button('#clips',label,name,()=>select(variant(name),0,true));
    }
    if ($('#clips').childElementCount) {
        $('#track').hidden=false;
        window.naomiPlay=name=>select(name,0,true);
        window.naomiSeek=(name,time,view)=>{
            if (view) {
                yaw=view.angle; pitch=0;
                portrait=view.close;
                zoom=view.zoom;
                dx=view.x; dy=view.y;
            }
            select(name,time,false,Boolean(view));
        };
        play.onclick=()=>{playback(!playing); if (!playing) camera()};
        seek.oninput=()=>{playback(false); update((seek.valueAsNumber-1)/30); camera()};
        document.addEventListener('keydown',e=>{
            if (e.altKey || e.metaKey || e.ctrlKey) return;
            if (e.shiftKey && ['ArrowLeft','ArrowRight'].includes(e.key)) {
                e.preventDefault();
                seek.valueAsNumber+=e.key==='ArrowLeft' ? -30 : 30;
                seek.oninput();
                return;
            }
            if (e.code!=='Space' || e.target.tagName==='BUTTON') return;
            e.preventDefault();
            if (!e.repeat) play.click();
        });
        select($('#clips').firstChild.value,0,false);
    } else {
        applyPose();
        camera();
    }
    new ResizeObserver(camera).observe(canvas);
    $('#status').hidden=true;
}
function failed(message) {
    $('#status').hidden=false;
    $('#status').textContent=message;
}
canvas.addEventListener('webglcontextlost',()=>failed('Контекст WebGL потерян. Обновите страницу.'));
try {start('__GLB__')}
catch (e) {failed('Не удалось показать модель. '+e.message); console.error(e)}
</script>
</html>
"""


def build(source: Path, output: Path):
    if source.resolve() == output.resolve():
        raise ValueError("Укажите отдельный файл для HTML")
    data = source.read_bytes()
    if len(data) < 28 or data[:12] != struct.pack("<4sII", b"glTF", 2, len(data)):
        raise ValueError("Нужен файл GLB 2.0")
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + length])
    if len(doc.get("skins", [])) != 1 or any(
        n.get("skin") != 0 or "group" not in n.get("extras", {})
        for n in doc["nodes"] if "mesh" in n
    ):
        raise ValueError("Нужна модель с общей арматурой и группами из portable.py")
    if any("byteStride" in v for v in doc["bufferViews"]) or any(
        a.get("byteOffset") or "sparse" in a for a in doc["accessors"]
    ):
        raise ValueError("Поддерживаются только плотно упакованные данные portable.py")
    page = PAGE.replace("__GLB__", base64.b64encode(data).decode("ascii"))
    output.write_text(page, encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    try:
        build(args.input, args.output)
    except (ValueError, OSError, KeyError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
