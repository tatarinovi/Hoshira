'use strict';
const {chromium} = require(process.env.PLAYWRIGHT_PATH || 'playwright');
const fs = require('node:fs');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const assert = require('node:assert/strict');
const root = path.resolve(process.argv[2]);
const views = ['Анфас', 'Три четверти', 'Профиль', 'Со спины']
    .map((label, i) => ({label, angle:[0,45,90,180][i]}));
const filename = a => 'view-' + String(a).padStart(3,'0') + '.png';

// Поля четырёх фигур на исходных листах 1536×1024. Для близких кистей
// задаём границы отдельно по высоте, чтобы не задеть пальцы соседнего вида.
// Центр, макушка, подошвы, затем полосы [нижняя граница, слева, справа].
const crops = {
    Nova: [
        [328,89,948,[444,193,482],[480,181,482],[526,170,482],[533,175,482],[545,181,482],[948,220,472]],
        [607,89,948,[948,483,740]],
        [824,92,948,[948,746,900]],
        [1050,91,948,[440,902,1177],[554,902,1193],[948,916,1148]]
    ],
    Lunaria: [
        [336,100,941,[417,209,495],[437,198,498],[447,192,499],[467,179,500],
            [483,169,506],[503,158,507],[528,167,505],[541,165,505],[941,205,489]],
        [623,100,941,[445,492,757],[477,501,757],[542,507,757],[941,497,757]],
        [836,101,941,[941,758,915]],
        [1056,102,941,[440,917,1169],[451,917,1171],[468,917,1180],
            [491,917,1185],[537,917,1188],[541,917,1172],[941,925,1150]]
    ],
    Afterglow: [
        [212,126,934,[485,18,382],[510,18,386],[934,18,394]],
        [515,130,934,[491,386,662],[514,392,662],[934,398,662]],
        [745,131,934,[934,664,838]],
        [1012,129,934,[518,840,1172],[535,840,1174],[934,840,1172]]
    ]
};
const names = Object.keys(crops);

function catalog() {
    const sections = names.map(name => `
<section id="${name}">
    <div class="row"><h2>${name}</h2>
        <nav aria-label="${name}">
            <a href="${name}/comparison.png">Сравнение</a>
            <a href="${name}/reference.png">Референс</a>
            <a href="${name}/${name}.mp4">Видео MP4</a>
            <a href="${name}/${name}.blend" download>Модель Blender</a>
        </nav>
    </div>
    <div class="views">${views.map(({label,angle}) => {
        const file = name+'/'+filename(angle);
        return `<a href="${file}"><img loading="lazy" src="${file}" alt="${name}, ${label.toLowerCase()}" width="780" height="1300">${label} · ${angle}°</a>`;
    }).join('\n')}</div>
</section>`).join('\n');
    return `<!doctype html>
<html lang="ru">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Гардероб Наоми</title>
<style>
*{box-sizing:border-box}
body{max-width:1300px;margin:auto;padding:0 clamp(16px,4vw,52px);color:#252423;
    background:#fcfbfa;font:16px/1.5 Inter,system-ui,sans-serif}
a{color:#70445f;text-decoration:none;text-underline-offset:4px}
a:hover{text-decoration:underline}
a:focus-visible{outline:2px solid #70445f;outline-offset:4px}
.row,nav{display:flex;align-items:center;flex-wrap:wrap;gap:12px 24px}
.row{justify-content:space-between;margin:26px 0 20px}
h1,h2{margin:0;font-weight:600;letter-spacing:-.035em;line-height:1.2}
h1{font-size:clamp(28px,3vw,40px)}
h2{font-size:30px}
.studio{background:#70445f;color:white;border-radius:8px;padding:10px 18px}
.cover{display:block;max-width:100%;width:min(100%,114vh);margin:auto}
img{display:block;width:100%;height:auto;border-radius:10px}
.links{justify-content:center;gap:12px 32px;margin:20px auto}
section{margin:40px 0 64px;scroll-margin-top:12px;border-top:1px solid #25242322}
.views{display:grid;grid-template-columns:repeat(4,1fr);gap:16px;text-align:center;font-size:14px}
.views img{margin-bottom:10px}
footer{padding:20px 0;border-top:1px solid #25242322}
@media(max-width:720px){.views{grid-template-columns:repeat(2,1fr);gap:16px 10px}
    nav,.links{font-size:14px;gap:10px 16px}section{margin:30px 0}.row{gap:18px}}
</style>
<header class="row" id="top">
    <h1>Гардероб Наоми</h1>
    <nav aria-label="Общие файлы">
        <a href="Naomi-Wardrobe.blend" download>Общая сцена Blender</a>
        <a class="studio" href="Naomi-Studio.html">Открыть студию</a>
    </nav>
</header>
<main>
<a class="cover" href="lineup.png"><img src="lineup.png" width="1872" height="1144" alt="Наоми в трёх костюмах, вид спереди"></a>
<nav class="links" aria-label="Костюмы">${names.map(n=>`<a href="#${n}">${n}</a>`).join('')}</nav>
${sections}
</main>
<footer><a href="#top">К началу ↑</a></footer>
</html>\n`;
}

async function compose({sources,views,crops}) {
    const canvas = (w,h) => {
        const node = document.createElement('canvas');
        node.width=w;
        node.height=h;
        const ctx=node.getContext('2d',{alpha:false});
        ctx.imageSmoothingQuality='high';
        return ctx;
    };
    const load = async url => {
        const img=new Image();
        img.src=url;
        await img.decode();
        return img;
    };
    const png = ctx => ctx.canvas.toDataURL('image/png').split(',')[1];
    function text(ctx, str, x, y, size, align='center', color='#302736') {
        ctx.fillStyle=color;
        ctx.font='600 '+size+'px Inter, system-ui, sans-serif';
        ctx.textAlign=align;
        ctx.fillText(str,x,y);
    }
    // У рендеров однородный фон. Находим границы по вертикали с учётом обуви.
    function bounds(img) {
        const {width:w,height:h}=img;
        const ctx=canvas(w,h);
        ctx.drawImage(img,0,0);
        const p=ctx.getImageData(0,0,w,h).data;
        let top=h, bottom=0;
        for(let i=0;i<p.length;i+=4) {
            if(Math.abs(p[i]-p[0])+Math.abs(p[i+1]-p[1])+Math.abs(p[i+2]-p[2])<32)continue;
            const row=Math.floor(i/(4*w));
            top=Math.min(top,row);
            bottom=Math.max(bottom,row+1);
        }
        if(bottom-top<.8*h)throw Error('Не удалось определить высоту модели');
        return [w/2,top,bottom];
    }
    const lineup=canvas(1872,1144);
    lineup.fillStyle='#fcfbfa';
    lineup.fillRect(0,0,1872,1144);
    const result={};
    for(const [column,[name,urls]] of Object.entries(sources).entries()) {
        const [ref,...renders]=await Promise.all(urls.map(load));
        if(ref.width!==1536 || ref.height!==1024)throw Error('Неизвестный лист '+name);
        lineup.drawImage(renders[0],column*624,0,624,1040);
        text(lineup,name,column*624+312,1104,40);
        const ctx=canvas(1920,2064);
        ctx.fillStyle='#fcfbfa';
        ctx.fillRect(0,0,1920,2064);
        text(ctx,name,40,62,46,'left');
        text(ctx,'Гардероб Наоми',1880,60,26,'right','#70445f');
        for (const [i,{angle,label}] of views.entries()) {
            const x=40+936*(i%2), y=96+976*Math.floor(i/2);
            text(ctx,label+' · '+angle+'°',x,y+31,29,'left');
            for(const [j,img] of [ref,renders[i]].entries()) {
                const [center,top,bottom,...strips] = j ? bounds(img) : crops[name][i];
                const scale=816/(bottom-top);
                const dx=x+452*j, dy=y+54;
                ctx.save();
                ctx.beginPath();
                ctx.rect(dx,dy,452,864);
                ctx.clip();
                ctx.translate(dx+226-center*scale,dy+24-top*scale);
                ctx.scale(scale,scale);
                if (!j) {
                    const paper=canvas(1,1);
                    paper.drawImage(ref,center-85,top+8,6,6,0,0,1,1);
                    ctx.drawImage(paper.canvas,-100,0,ref.width+200,ref.height);
                    let prev=top-6;
                    ctx.beginPath();
                    for(const [end,left,right] of strips) {
                        ctx.rect(left,prev,right-left,Math.min(end,bottom-2)-prev);
                        prev=end;
                    }
                    // Рамка палитры на листе Lunaria проходит под мизинцем.
                    if(name==='Lunaria' && i===0)ctx.rect(193,529,6,12);
                    ctx.clip('evenodd');
                }
                ctx.drawImage(img,0,0);
                ctx.restore();
                text(ctx,j?'Рендер':'Референс',dx+226,dy+900,24,'center','#594d5c');
            }
        }
        result[name+'/comparison.png']=png(ctx);
    }
    result['lineup.png']=png(lineup);
    return result;
}

async function build() {
    const browser=await chromium.launch({headless:true,chromiumSandbox:true,
        executablePath:process.env.NAOMI_BROWSER||'/opt/helium-browser-bin/helium',
        args:['--disable-background-networking','--disable-component-update','--disable-sync',
            '--disable-crash-reporter','--host-resolver-rules=MAP * ~NOTFOUND']});
    try {
        const page=await browser.newPage();
        await page.route(/https?:/,route=>route.abort());
        const sources={};
        for(const name of names) {
            sources[name]=['reference.png',...views.map(v=>filename(v.angle))].map(file =>
                'data:image/png;base64,'+fs.readFileSync(path.join(root,name,file),'base64'));
        }
        const sheets=await page.evaluate(compose,{sources,views,crops});
        for(const [file,data] of Object.entries(sheets))
            fs.writeFileSync(path.join(root,file),Buffer.from(data,'base64'));
        const index=path.join(root,'index.html');
        fs.writeFileSync(index,catalog());
        await page.goto(pathToFileURL(index).href);
        for(const width of [390,1280]) {
            await page.setViewportSize({width,height:900});
            assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
        }
        console.log('Готов каталог и листы сравнения',names.join(', '));
    } finally {await browser.close()}
}
build().catch(e=>{console.error(e);process.exitCode=1});
