'use strict';
// Кадры позы на спине из встроенного просмотрщика. Фиксируем выбор наряда,
// номер кадра, поворот и наклон камеры, включая переход от посадки к отдыху.
const {chromium}=require(process.env.PLAYWRIGHT_PATH||'playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs'), path=require('node:path');
const {pathToFileURL}=require('node:url');
const [html,dest,...selected]=process.argv.slice(2);
assert.ok(dest && ['before','after'].includes(path.basename(dest)),
    'Укажите подкаталог before или after для одной из сторон сравнения');
const outfits=selected.length ? selected : ['afterglow','lunaria','nova','eclipse','basic'];
const views=[
    ['Dock.Rest',234,0,0],['Dock.Rest',234,45,12],['Dock.Rest',234,-45,12],
    ['Dock.Rest',234,180,12],['Dock.Rest',234,-90,12],
    ['Dock.Rest',218,0,0],['Dock.Rest',224,0,0],['Dock.Rest',229,0,0],
    ['Dock.Rest',238,0,0],['Dock.Rest',242,0,0],['Dock.Rest',244,45,12],
    ['Dock.Rest',246,0,0],['Dock.Rest',250,0,0],['Dock.Rest',254,0,0],
    ['Dock.Rest',262,0,0],['Dock.Rest',272,0,0],
    ['Dock.Rest',337,0,0],['Dock.Rest',337,0,75],['Dock.Rest',337,0,-75],
    ['Dock.Rest',337,-45,32],['Dock.Rest',337,45,32],['Dock.Rest',337,180,0],
    ['Dock.Rest',281,0,0],['Dock.Rest',310,0,0],
    ['Dock.Breathe',32,0,0],['Dock.Breathe',80,0,0],['Dock.Breathe',226,0,0],
    ['Dock.Breathe',226,45,40],['Dock.Breathe',226,-45,40],['Dock.Breathe',226,180,0],
    ['Dock.Breathe',226,0,78],['Dock.Breathe',393,0,40]
];
async function capture() {
    const browser=await chromium.launch({headless:true,chromiumSandbox:true,
        executablePath:process.env.NAOMI_BROWSER||'/opt/helium-browser-bin/helium',
        args:['--disable-background-networking','--disable-component-update','--disable-sync',
        '--disable-crash-reporter','--enable-gpu','--ignore-gpu-blocklist','--use-gl=angle','--use-angle=gl',
        '--ozone-platform=x11','--disable-features=Translate,MediaRouter','--host-resolver-rules=MAP * ~NOTFOUND']});
    try {
        const page=await browser.newPage({viewport:{width:1640,height:940}});
        const errors=[];
        page.on('pageerror',e=>errors.push(e.message));
        await page.route(/https?:/,r=>{errors.push('Запрос сети');r.abort()});
        await page.goto(pathToFileURL(path.resolve(html)).href);
        await page.waitForFunction(()=>window.studio?.snapshot().mapsReady);
        for(const outfit of outfits){
            const folder=path.resolve(dest,outfit);
            fs.mkdirSync(folder,{recursive:true});
            await page.selectOption('#outfit',outfit);
            for (const view of views){
                const frame=await page.evaluate(async ([name,n,yaw,tilt])=>{
                    studio.seek(name,(n-1)/30,yaw);
                    const slider=document.getElementById('pitch');
                    slider.value=tilt;
                    slider.dispatchEvent(new Event('input'));
                    await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));
                    const s=studio.snapshot();
                    const src=document.querySelector('canvas');
                    const img=document.createElement('canvas');
                    img.width=1440;
                    img.height=Math.round(1440*src.height/src.width);
                    const ctx=img.getContext('2d');
                    ctx.fillStyle='#efedf1';ctx.fillRect(0,0,img.width,img.height);
                    ctx.drawImage(src,0,0,img.width,img.height);
                    return {error:s.error,checked:[s.name,Math.round(s.t*30)+1,s.pitch,s.look.outfit],
                            data:img.toDataURL().split(',')[1]};
                },view);
                assert.equal(frame.error,0);
                assert.deepEqual(frame.checked,[view[0],view[1],view[3],outfit]);
                fs.writeFileSync(path.join(folder,view.join('_')+'.png'),Buffer.from(frame.data,'base64'));
            }
            console.log(outfit,views.length);
        }
        assert.deepEqual(errors,[]);
        const template=fs.readFileSync(path.join(__dirname,'rest.html'),'utf8');
        const data=views.map(([key,...pose])=>[key.slice(5),...pose]);
        fs.writeFileSync(path.resolve(dest,'..','index.html'),template.replace('/*views*/[]',JSON.stringify(data)));
    } finally {await browser.close()}
}
capture().catch(e=>{console.error(e);process.exitCode=1});
