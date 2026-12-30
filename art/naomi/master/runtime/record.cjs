// Выборка кадров из штатного автономного просмотрщика с его GLB и шейдером.
const path=require('node:path'), fs=require('node:fs'), {pathToFileURL}=require('node:url');
const {chromium}=require(process.env.PLAYWRIGHT_PATH||'playwright');
const [html,output,list='Snap,Step,Hem',frames='all']=process.argv.slice(2);
const numbers=frames==='all' ? Array.from({length:180},(_,i)=>i+1) : frames.split(',').map(Number);
async function record() {
    const browser=await chromium.launch({headless:true,chromiumSandbox:true,
      executablePath:process.env.NAOMI_BROWSER||'/opt/helium-browser-bin/helium',
      args:['--disable-background-networking','--disable-component-update','--disable-sync','--no-default-browser-check',
            '--disable-crash-reporter','--enable-gpu','--ignore-gpu-blocklist','--use-gl=angle','--use-angle=gl',
            '--ozone-platform=x11','--disable-features=Translate,MediaRouter','--host-resolver-rules=MAP * ~NOTFOUND']});
    try {
        const page=await browser.newPage({viewport:{width:960,height:920},deviceScaleFactor:1.5});
        const errors=[];
        page.on('pageerror',e=>errors.push(e.message));
        page.on('console',m=>{if(m.text().startsWith('Повтор выдачи'))console.warn(m.text())});
        await page.route(/^https?:/,r=>r.abort());
        await page.goto(pathToFileURL(path.resolve(html)).href);
        await page.waitForFunction(()=>window.naomiSeek!==undefined);
        console.log(await page.evaluate(()=>{
            const gl=document.querySelector('canvas').getContext('webgl2');
            const ext=gl.getExtension('WEBGL_debug_renderer_info');
            return gl.getParameter(ext?.UNMASKED_RENDERER_WEBGL||gl.RENDERER);
        }));
        for(const name of list.split(',')){
            const dir=path.join(output,name);
            fs.mkdirSync(dir,{recursive:true});
            await page.evaluate(name=>{
                const close=name==='Snap', hem=name==='Hem', gear=name==='Gear';
                const w=close||gear ? 472 : hem ? 462 : 432, h=close||gear ? 472 : hem ? 428 : 608;
                const canvas=document.querySelector('canvas'), gl=canvas.getContext('webgl2');
                canvas.style.width=w+'px';
                canvas.style.height=h+'px';
                for(const b of document.querySelectorAll('#extras button')){
                    if ((b.getAttribute('aria-pressed')==='true') !== (gear && b.value!=='clips')) b.click();
                }
                const strip=document.createElement('canvas'), ctx=strip.getContext('2d',{alpha:false});
                const pad=16, gap=8, top=64, bar=38;
                const copy=document.createElement('canvas');
                copy.width=Math.round(w*devicePixelRatio);
                copy.height=Math.round(h*devicePixelRatio);
                const r=copy.getContext('2d',{willReadFrequently:true});
                const pixels=r.createImageData(copy.width,copy.height);
                const bytes=new Uint8Array(pixels.data.buffer);
                strip.width=w*3+pad*2+gap*2;
                strip.height=top+2*(h+bar)+pad;
                ctx.imageSmoothingQuality='high';
                const angles=[0,-45,-90], title=close ? 'Поворот головы' : gear ? 'Ушки и наушники' : hem ? 'Движение подола' : 'Поворот, шаг и посадка';
                const clip=close||gear ? 'QC.Snap' : 'QC.Step';
                const label=(text,x,y,size,color,bold=500,align='left')=>{
                    ctx.textAlign=align;ctx.fillStyle=color;ctx.font=bold+' '+size+'px "Noto Sans", sans-serif';ctx.fillText(text,x,y);
                };
                window.recordFrame=f=>{
                    ctx.fillStyle='#faf9fd';ctx.fillRect(0,0,strip.width,strip.height);
                    label(title,pad,40,29,'#342244',650);
                    label('NAOMI    /    ECLIPSE     •     WEBGL 2',strip.width/2,37,16,'#806495',600,'center');
                    label('Кадр '+String(f).padStart(3,'0')+'  /  180',strip.width-pad,38,19,'#503965',550,'right');
                    ctx.fillStyle='#e3ddee';ctx.fillRect(pad,54,strip.width-2*pad,3);
                    ctx.fillStyle='#895fb2';ctx.fillRect(pad,54,(strip.width-2*pad)*f/180,3);
                    for (let row=0; row<2;row++) {
                        const y=top+row*(bar+h);
                        for(let i=0;i<3;i++){
                            const x=pad+i*(w+gap), angle=angles[i];
                            label(row?'С инерцией':'Без инерции',x+6,y+25,18,row?'#74429f':'#675e70',600);
                            label(['Анфас','Три четверти','Профиль'][i],x+w-6,y+25,16,'#675e70',500,'right');
                            const gradient=ctx.createLinearGradient(x,y+bar,x,y+h+bar);
                            gradient.addColorStop(0,'#e9e3f5');gradient.addColorStop(1,'#f4f1fa');
                            ctx.fillStyle=gradient;ctx.fillRect(x,y+bar,w,h);
                            // Следящая камера крупного плана смотрит на таз. Обе строки
                            // получают строго одну и ту же траекторию и момент времени.
                            const u=Math.max(0,Math.min(1,(f-97)/30,(174-f)/28)), seated=u*u*(3-2*u);
                            const focus=hem ? -.65-.325*seated : close||gear ? -.039 : -.675;
                            const scale=h/(hem ? .81 : close||gear ? .482 : 1.88);
                            const side=Math.sin(angle*Math.PI/180);
                            const view={angle,close:close||gear,zoom:scale*((close||gear) ? .475 : 1.95)/h,
                                x:(close||gear) ? 0 : -side*seated*(hem ? .30 : .19)*scale,y:(focus-((close||gear) ? -.02 : -.635))*scale};
                            for(let attempt=0;attempt<3;attempt++) {
                                window.naomiSeek(clip+(row?'':'.Off'),(f-1)/30,view);
                                // Читаем до следующей камеры. При неполной выдаче GPU
                                // повторяем именно этот ракурс на том же кадре.
                                gl.readPixels(0,0,copy.width,copy.height,gl.RGBA,gl.UNSIGNED_BYTE,bytes);
                                let filled=0;
                                for(let k=0;k<bytes.length;k+=64)
                                    if (bytes[k+3]===255 && bytes[k+1]<120) filled++;
                                if(filled*64/bytes.length>(close||gear ? .105 : hem ? .045 : .036)) break;
                                if(attempt===2) throw Error('Не заполнен кадр '+[name,f,row,i,filled]);
                                console.warn('Повтор выдачи GPU',name,f,row,i);
                                gl.finish();
                            }
                            r.putImageData(pixels,0,0);
                            ctx.save();
                            ctx.translate(x,y+bar+h);
                            ctx.scale(1,-1);
                            ctx.drawImage(copy,0,0,w,h);
                            ctx.restore();
                        }
                    }
                    if (gl.getError()!==gl.NO_ERROR || gl.isContextLost()) throw Error('Ошибка WebGL');
                    return strip.toDataURL('image/jpeg',.97).split(',')[1];
                };
            },name);
            for (const f of numbers) {
                const jpeg=await page.evaluate(f=>window.recordFrame(f),f);
                fs.writeFileSync(path.join(dir,String(f).padStart(4,'0')+'.jpg'),Buffer.from(jpeg,'base64'));
                if(f%30===0)console.log(name,f);
            }
            if(errors.length)throw Error(errors.join('\n'));
        }
    } finally {await browser.close();}
}
record().catch(e=>{console.error(e);process.exitCode=1;});
