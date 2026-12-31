'use strict';
const assert=require('node:assert/strict');
const path=require('node:path'), fs=require('node:fs'), {pathToFileURL}=require('node:url');
const {chromium}=require(process.env.PLAYWRIGHT_PATH||'playwright');
const [html,output,movie]=process.argv.slice(2);
const frames=[112,61,98,87,85,69,82,90,55,51,335,76,125,81,74,226];
async function check() {
    const browser=await chromium.launch({headless:true,chromiumSandbox:true,
      executablePath:process.env.NAOMI_BROWSER||'/opt/helium-browser-bin/helium',
      args:['--disable-background-networking','--disable-component-update','--disable-sync','--no-default-browser-check',
            '--disable-crash-reporter','--enable-gpu','--ignore-gpu-blocklist','--use-gl=angle','--use-angle=gl',
            '--ozone-platform=x11','--disable-features=Translate,MediaRouter','--host-resolver-rules=MAP * ~NOTFOUND']});
    try {
        const page=await browser.newPage({viewport:{width:1320,height:900}});
        fs.mkdirSync(output,{recursive:true});
        const errors=[];
        page.on('pageerror',e=>{errors.push(e.message);console.error(e.stack.slice(0,600))});
        await page.route(/https?:\/\//,r=>{errors.push('Сетевой запрос');r.abort()});
        await page.goto(pathToFileURL(path.resolve(html)).href);
        async function shot(key) {
            // Захват после композиции WebGL и DOM, включая смену портрета на паузе.
            await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>r()))));
            await page.screenshot({path:path.join(output,key+'.png')});
        }
        const wait=(fn,timeout=5000)=>page.waitForFunction(fn,null,{timeout});
        const snapshot=()=>page.evaluate(()=>studio.snapshot());
        const seek=(name,frame,yaw=0,portrait=false)=>page.evaluate(
            a=>studio.seek(...a),[name,(frame-1)/30,yaw,portrait]);
        assert.deepEqual(errors,[]);
        assert.ok(await page.evaluate(()=>!!window.studio),await page.textContent('#status'));
        await wait(()=>studio.snapshot().mapsReady);
        const data=await snapshot();
        assert.equal(data.look.outfit,'eclipse');
        const keys=Object.keys(data.durationsMs);
        assert.equal(keys.length,frames.length);
        assert.equal(data.channels,198);
        for (const [i,key] of keys.entries()) {
            await seek(key,frames[i]);
            await shot(key);
            const sample=await snapshot();
            assert.equal(sample.name,key);
            assert.equal(sample.error,0);
        }
        for (const [key,frame,on] of [['Headset.On',1,false],['Headset.On',75,true],['Headset.On',157,true],
                  ['Music.Nod',27,true],['Headset.Off',1,true],['Headset.Off',157,false],['Standing.Idle',50,false]]) {
            await seek(key,frame);
            assert.equal((await snapshot()).look.headphones,on);
        }
        // В момент захвата кисть пересекает границу кадра. После переноса
        // гарнитуры в центр правый край кадра полностью свободен.
        const border=await page.evaluate(()=>[1,2.5].map(t=>{
            studio.seek('Headset.On',t);
            const pixels=new Uint8Array(4*canvas.height);
            gl.readPixels(canvas.width-1,0,1,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,pixels);
            let count=0;
            for (let i=3;i<pixels.length;i+=4) if (pixels[i]===255) count++;
            return count;
        }));
        assert.ok(border[0]>8 && border[1]===0,'Правый край кадра '+border.join(', '));
        // При выходе из библиотеки учитываем достигнутую позу до повторного пуска.
        for (const [key,worn] of [['Headset.On',true],['Headset.Off',false]]) {
            await seek(key,154);
            await page.click('#play');
            await wait(()=>!studio.snapshot().playing);
            await page.click('#modes [value=live]');
            assert.equal((await snapshot()).look.headphones,worn);
        }
        await seek('Standing.Idle',50);
        const png=new Set();
        for (const item of ['basic','afterglow','lunaria','nova','eclipse']) {
            await page.selectOption('#outfit',item);
            await shot(item);
            const current=await snapshot();
            assert.equal(current.look.outfit,item);
            assert.equal(current.t,49/30);
            png.add(await page.evaluate(()=>canvas.toDataURL().length));
        }
        assert.equal(png.size,5);
        // Пройма хаори при опущенных руках отличается от примерки в A-позе.
        await page.selectOption('#outfit','lunaria');
        for (const yaw of [-45,45,180]) {
            await seek('Standing.Idle',50,yaw);
            await shot('Lunaria-'+yaw);
            assert.equal((await snapshot()).error,0);
        }
        await seek('Dock.Rest',337);
        await shot('Lunaria-rest');
        await page.selectOption('#outfit','eclipse');
        await seek('Standing.Idle',50);
        await page.evaluate(()=>{for(const [id,v] of [['pitch',-26],['height',12]]){
            const el=document.getElementById(id);
            el.value=v; el.dispatchEvent(new Event('input'));
        }});
        assert.equal((await snapshot()).pitch,-26);
        assert.equal((await snapshot()).shift,12);
        await shot('Camera');
        await page.click('#reset');
        assert.equal((await snapshot()).pitch,0);
        assert.equal((await snapshot()).shift,0);
        console.log('WebGL',keys.length,'клипов,',data.channels,'ключей');
        for (const f of [20,70,120,205,226,248,268,285,300,322,356]) {
            await seek('Dock.Rest',f);
            await shot('dock'+f);
        }
        await seek('Dock.Rest',360);
        await page.click('#play');
        await wait(()=>studio.snapshot().name==='Dock.Breathe' && studio.snapshot().t>.1);
        await page.locator('canvas').hover({position:{x:86,y:184}});
        await wait(()=>studio.snapshot().tracking.weight>.7 && studio.snapshot().tracking.z>.12);
        await shot('RestGaze');
        await page.locator('canvas').hover({position:{x:580,y:260}});
        await wait(()=>studio.snapshot().tracking.z<-.1);
        await seek(keys[0],30);
        for (const b of ['ears','clips','headphones']) await page.click('#extras [value='+b+']');
        await page.click('#colors button:nth-child(3)');
        await page.click('#portrait');
        await wait(()=>studio.snapshot().name==='Headset.On' && !studio.snapshot().playing,15000);
        await wait(()=>studio.snapshot().look.accent==='#97ded1');
        const outfit=(await snapshot()).look;
        assert.ok(outfit.ears && outfit.clips && outfit.headphones);
        await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>requestAnimationFrame(()=>r())))));
        const covers=await page.evaluate(()=>{
            const samples=[],pixel=new Uint8Array(canvas.width*canvas.height*4);
            for (let j=0;j<50;j++) {
                if (j) studio.seek("Standing.Idle",29/30,0,true);
                gl.readPixels(0,0,canvas.width,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,pixel);
                let filled=0;
                for (let i=0;i<pixel.length;i+=64)
                    if (pixel[i+3]===255 && pixel[i+1]<120) ++filled;
                samples.push(Math.round(1000*filled*64/pixel.length));
            }
            return samples;
        });
        assert.ok(covers.every(v=>v>150),covers.join(','));
        fs.writeFileSync(path.join(output,'GPU.png'),Buffer.from(await page.evaluate(()=>canvas.toDataURL().split(',')[1]),'base64'));
        await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>r()))));
        await shot('Accessories');
        for (const b of ['ears','clips','headphones']) await page.click('#extras [value='+b+']');
        await wait(()=>studio.snapshot().name==='Headset.Off' && !studio.snapshot().playing,15000);
        await page.click('#colors button:first-child');
        await page.click('#modes [value=live]');
        await page.fill('#time','22:00');
        assert.equal((await snapshot()).look.outfit,'eclipse');
        await page.selectOption('#outfit','auto');
        assert.equal((await snapshot()).look.outfit,'afterglow');
        await page.selectOption('#outfit','eclipse');
        await page.selectOption('#idleTime','60');
        await wait(()=>studio.snapshot().name==='Yawn');
        await page.check('#music');
        await wait(()=>studio.snapshot().name==='Headset.On' && !studio.snapshot().look.headphones);
        await wait(()=>studio.snapshot().name==='Headset.On' && studio.snapshot().look.headphones);
        const nod=()=>wait(()=>studio.snapshot().name==='Music.Nod' && studio.snapshot().look.headphones,15000);
        await nod();
        await wait(()=>studio.snapshot().result.elapsedMs>4000 && studio.snapshot().t<1,15000);
        await page.click('#stroke');
        await wait(()=>studio.snapshot().name==='Petting' && studio.snapshot().look.headphones);
        await nod();
        await page.uncheck('#music');
        await wait(()=>studio.snapshot().name==='Headset.Off' && studio.snapshot().look.headphones);
        await wait(()=>studio.snapshot().name==='Standing.Idle' && !studio.snapshot().look.headphones,15000);
        assert.ok((await snapshot()).playing);
        const phones='#extras [value=headphones]';
        await page.click(phones);
        await page.check('#music');
        await nod();
        await page.uncheck('#music');
        await wait(()=>studio.snapshot().name==='Standing.Idle' && studio.snapshot().look.headphones);
        await page.click(phones);
        await wait(()=>studio.snapshot().name==='Headset.Off' && studio.snapshot().look.headphones);
        await wait(()=>studio.snapshot().name==='Standing.Idle' && !studio.snapshot().look.headphones,15000);
        assert.equal((await snapshot()).look.headphones,false);
        // Быстрый разворот, пока наушники в руках, затем ручное снятие.
        await page.check('#music');
        await wait(()=>studio.snapshot().name==='Headset.On' && studio.snapshot().t>2);
        await page.uncheck('#music');
        await wait(()=>studio.snapshot().name==='Headset.Off');
        assert.ok((await snapshot()).t>1);
        await page.check('#music');
        await wait(()=>studio.snapshot().name==='Headset.On' && studio.snapshot().look.headphones);
        await page.click(phones);
        await wait(()=>studio.snapshot().name==='Music.Nod' && !studio.snapshot().look.headphones);
        await page.uncheck('#music');
        await wait(()=>studio.snapshot().name==='Standing.Idle' && !studio.snapshot().look.headphones);
        await page.click('#speak');
        await wait(()=>studio.snapshot().result.state==='speaking' && studio.snapshot().expression.speaking);
        await shot('Speaking');
        await page.click('#cancel');
        await wait(()=>!studio.snapshot().expression.speaking);
        const blocked=await page.evaluate(()=>{
            const chat={masked:false,quickBlocked:false,canReact:true,persona:{reactions:true,enabled:true,integration:'system'}};
            studio.receive({event:'started',message:{id:2,role:'assistant',status:'pending'}},chat);
            studio.receive({event:'delta',text:'Привет!'},chat);
            const before=studio.snapshot().expression.speaking;
            studio.shell({link:{naomiChat:{...chat,masked:true}}});
            return [before,studio.snapshot().expression.speaking];
        });
        assert.deepEqual(blocked,[true,false]);
        await page.click('#modes [value=room]');
        await wait(()=>studio.snapshot().actor?.support==='window');
        await shot('Desktop');
        await page.click('#lean');
        await wait(()=>studio.snapshot().name==='Edge.Lean' && studio.snapshot().t>2.05);
        await shot('Lean');
        await page.click('#back');
        await wait(()=>studio.snapshot().name==='Edge.Back' && studio.snapshot().t>1);
        await page.click('#back');
        await page.click('#rest');
        await wait(()=>studio.snapshot().name==='Dock.Rest' && studio.snapshot().actor?.visible && studio.snapshot().t>1);
        await shot('Route');
        await page.check('#full');
        await wait(()=>!studio.snapshot().actor.visible);
        await page.uncheck('#full');
        await page.click('#rest');
        await wait(()=>studio.snapshot().name!=='Dock.Rest');
        await page.selectOption('#system','umbriel');
        await page.uncheck('#windows');
        await wait(()=>studio.snapshot().actor?.support==='dock' && studio.snapshot().actor.screen.x===0);
        await page.uncheck('#dock');
        await wait(()=>studio.snapshot().actor?.support==='floor');
        await page.check('#full');
        await wait(()=>studio.snapshot().actor?.visible===false);
        assert.equal(await page.evaluate(()=>{
            const px=new Uint8Array(canvas.width*canvas.height*4);
            gl.readPixels(0,0,canvas.width,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,px);
            return px.some(v=>v!==0);
        }),false);
        await page.click('#modes [value=library]');
        await page.setViewportSize({width:390,height:840});
        await seek('Standing.Idle',112);
        await shot('Mobile');
        assert.ok(await page.evaluate(()=>document.body.scrollWidth<=innerWidth));
        const accents=await page.evaluate(()=>{
            const link={preferences:{naomi_3d:{outfit:'eclipse',accent:'wallpaper'}}};
            return ['#E4B5CD','#abebcf',undefined].map(wallpaperAccent=>{
                studio.shell({link,wallpaperAccent});
                return studio.snapshot().look.accent;
            });
        });
        assert.deepEqual(accents,['#e4b5cd','#abebcf','#d592e2']);
        await page.click('#modes [value=library]');
        assert.deepEqual(errors,[]);
        console.log('Аксессуары, пауза речи, маска, переходы и скрытие прошли проверку');
        if (movie) await record(page,keys,data.durationsMs);
        assert.deepEqual(errors,[]);
    } finally {await browser.close()}
}
check().catch(e=>{console.error(e);process.exitCode=1});

// По одному кадру WebGL с двух камер. Отдельное время клипа, без ускорения.
async function record(page,keys,durations) {
    const dir=path.join(output,'frames');
    fs.mkdirSync(dir,{recursive:true});
    await page.setViewportSize({width:1540,height:960});
    await page.evaluate(()=>{
        const dst=document.createElement('canvas'),ctx=dst.getContext('2d',{alpha:false});
        dst.width=1280;dst.height=800;
        const copy=document.createElement('canvas'),r=copy.getContext('2d');
        const w=1050,h=1242;
        canvas.style.width='700px';canvas.style.height='828px';
        copy.width=w;copy.height=h;
        const img=r.createImageData(w,h),rgba=new Uint8Array(img.data.buffer);
        const labels=Array.from(document.querySelectorAll('#actions button'),b=>b.textContent);
        const title=(msg,x,y,size,color,align='left')=>{
            ctx.fillStyle=color;ctx.textAlign=align;ctx.font='600 '+size+'px "Noto Sans",sans-serif';
            ctx.fillText(msg,x,y);
        };
        ctx.imageSmoothingQuality='high';
        window.capture=([i,name,time,fraction])=>{
            ctx.fillStyle='#fcfbfe';ctx.fillRect(0,0,1280,800);
            title(String(i+1).padStart(2,'0')+'    '+labels[i],36,49,29,'#372347');
            title('NAOMI     /     ECLIPSE         •         '+name,1240,48,18,'#77538e','right');
            ctx.fillStyle='#e9e1f0';ctx.fillRect(36,70,1208,4);
            ctx.fillStyle='#8954a6';ctx.fillRect(36,70,1208*fraction,4);
            for(let col=0;col<2;col++) {
                const x=36+610*col,close=col===1 && [0,3,4,5].includes(i);
                const angle=col?(close?-19:i===10?32:-54):0;
                title(col?(close?'Портрет':'Три четверти'):'Анфас',x+300,110,17,'#795f92','center');
                const bg=ctx.createLinearGradient(x,120,x,780);
                bg.addColorStop(0,'#f6f3fa');bg.addColorStop(1,'#e8dff4');
                ctx.fillStyle=bg;ctx.fillRect(x,124,598,656);
                for (let pass=0;pass<4;pass++) {
                    studio.seek(name,time,angle,close);
                    gl.readPixels(0,0,w,h,gl.RGBA,gl.UNSIGNED_BYTE,rgba);
                    let count=0;
                    for (let k=0;k<rgba.length;k+=64)
                        if (rgba[k+3]===255 && rgba[k+1]<120) count++;
                    if (count*64/rgba.length>(close ? .115 : i===10 ? .012 : .029)) break;
                    if (pass===3) throw Error('Неполный кадр '+[name,col,time,count]);
                    gl.finish();
                }
                if (gl.getError() || gl.isContextLost()) throw Error('WebGL');
                r.putImageData(img,0,0);
                if (name==='Edge.Lean') {
                    ctx.fillStyle='#b6a3ce';ctx.fillRect(x+175,421,248,6);
                }
                if (name==='Dock.Rest') {
                    const dock=document.querySelector('#dockEdge');
                    const y=124+parseFloat(dock.style.top)*656/828;
                    const left=x+22+parseFloat(dock.style.left)*554/700;
                    const right=left+parseFloat(dock.style.width)*554/700;
                    ctx.fillStyle='#c3b4da';
                    if (right>x && left<x+598) ctx.fillRect(Math.max(x,left),y,Math.min(x+598,right)-Math.max(x,left),12);
                }
                ctx.save();ctx.translate(x+22,780);ctx.scale(1,-1);
                ctx.drawImage(copy,0,0,554,656);ctx.restore();
            }
            return dst.toDataURL('image/jpeg',.965).split(',')[1];
        };
    });
    let number=0;
    for (const [i,key] of keys.entries()) {
        const frames=Math.round(durations[key]*24/1000);
        if (movie==='dock' && key!=='Dock.Rest') {
            assert.ok(fs.existsSync(path.join(dir,String(number+frames).padStart(4,'0')+'.jpg')));
            number+=frames;
            continue;
        }
        for (let j=0;j<frames;j++) {
            const buf=await page.evaluate(a=>capture(a),[i,key,j/24,(j+1)/frames]);
            fs.writeFileSync(path.join(dir,String(++number).padStart(4,'0')+'.jpg'),Buffer.from(buf,'base64'));
        }
        console.log(number,key);
    }
}
