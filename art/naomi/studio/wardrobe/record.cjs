'use strict';
const {chromium}=require(process.env.PLAYWRIGHT_PATH||'playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs'), path=require('node:path');
const {pathToFileURL}=require('node:url');
const [dir,task='sheets',...filter]=process.argv.slice(2);
const root=path.resolve(dir);
function write(name,data) {
    const dest=path.join(root,name);
    fs.mkdirSync(path.dirname(dest),{recursive:true});
    fs.writeFileSync(dest,Buffer.from(data,'base64'));
}
async function record() {
    const browser=await chromium.launch({headless:true,chromiumSandbox:true,
        executablePath:process.env.NAOMI_BROWSER||'/opt/helium-browser-bin/helium',
        args:['--disable-background-networking','--disable-component-update','--disable-sync',
        '--disable-crash-reporter','--enable-gpu','--ignore-gpu-blocklist','--use-gl=angle','--use-angle=gl',
        '--ozone-platform=x11','--disable-features=Translate,MediaRouter','--host-resolver-rules=MAP * ~NOTFOUND']});
    try {
        const p=await browser.newPage({viewport:{width:1376,height:960}});
        const errors=[];
        p.on('pageerror',e=>errors.push(e.message));
        await p.route(/https?:/,r=>{errors.push('Запрос сети');r.abort()});
        if (task==='rise') {
            // Весь переход играет через обработчики студии, включая подъём и поворот.
            await p.addInitScript(()=>{
                let next,stamp=0;
                window.requestAnimationFrame=cb=>{next=cb};
                window.advance=()=>next(stamp+=1000/30);
            });
        }
        await p.goto(pathToFileURL(path.join(root,'Naomi-Studio.html')).href);
        await p.waitForFunction(()=>window.studio?.snapshot().mapsReady,null,{timeout:12000,polling:50});
        const clips=await p.evaluate(task=>{
            const sheets=task==='sheets';
            const w=sheets?200:800, h=sheets?246:900;
            canvas.style.width=(sheets?200:640)+'px';
            canvas.style.height=(sheets?246:720)+'px';
            const layer=document.createElement('canvas'),ctx=layer.getContext('2d',{alpha:false});
            ctx.imageSmoothingQuality='high';
            const jpg=()=>layer.toDataURL('image/jpeg',.948).split(',')[1];
            const pad=n=>String(n).padStart(3,'0');
            const button=id=>document.querySelector('#extras [value='+id+']');
            const snap=()=>studio.snapshot();
            const text=(value,x,y,font,color='#4c345e')=>{
                ctx.fillStyle=color;ctx.font='600 '+font+'px "Noto Sans", sans-serif';
                ctx.fillText(value,x,y);
            };
            function poseFrame(key,f,yaw,x,y) {
                if (task!=='rise') studio.seek(key,f/30,yaw,false);
                if(gl.getError() || gl.isContextLost()) throw Error('WebGL '+key+' '+f);
                ctx.save(); ctx.translate(x,y);
                ctx.beginPath();ctx.rect(0,0,w,h);ctx.clip();
                const fill=ctx.createLinearGradient(0,0,0,h);
                fill.addColorStop(0,'#faf8fc'); fill.addColorStop(1,'#e6def4');
                ctx.fillStyle=fill;ctx.fillRect(0,0,w,h);
                for(const id of ['dockEdge','wall','ledge','shadow']){
                    const item=document.getElementById(id);
                    if(item.hidden) continue;
                    const k=w/canvas.clientWidth;
                    const [left,top,width,height]=['left','top','width','height'].map(n=>k*parseFloat(item.style[n]));
                    ctx.save();
                    ctx.globalAlpha=Number(item.style.opacity || 1);
                    if (id==='ledge' && item.style.transform) {
                        const angle=new DOMMatrix(item.style.transform);
                        ctx.translate(left+width/2,top+height/2);
                        ctx.rotate(Math.atan2(angle.b,angle.a));
                        ctx.translate(-left-width/2,-top-height/2);
                    }
                    if(id==='shadow') {
                        ctx.fillStyle='#75668344';ctx.beginPath();
                        ctx.ellipse(left+width/2,top,width/2,height*.7,0,0,Math.PI*2);ctx.fill();
                    } else {
                        ctx.fillStyle='#c6b4de';ctx.fillRect(left,top,width,height);
                        if(id==='dockEdge') {
                            ctx.fillStyle='#e4dbf1';
                            for(let i=0;i<9;i++)ctx.fillRect(left+(.03+i*.106)*width,top+height*.16,width*.09,height*.68);
                        }
                    }
                    ctx.restore();
                }
                ctx.drawImage(canvas,0,0,w,h);
                ctx.restore();
            }
            window.costume=(id,key)=>{
                const box=document.querySelector('#outfit');
                box.value=id.toLowerCase(); box.dispatchEvent(new Event('change'));
                if(snap().look.outfit!==box.value) throw Error('Костюм '+id);
                if(key!=='Headset.On' && snap().look.headphones)button('headphones').click();
            };
            window.sheet=([key,indices,cols,angle])=>{
                const rows=Math.ceil(indices.length/cols);
                layer.width=w*cols; layer.height=42+rows*(h+23);
                ctx.fillStyle='#fffdff';ctx.fillRect(0,0,layer.width,layer.height);
                text('NAOMI   /   '+key+'      '+pad(indices[0]+1)+' — '+pad(indices.at(-1)+1)+'     •     30 FPS    /    '+angle+'°',14,28,18);
                for (const [i,f] of indices.entries()) {
                    const x=i%cols*w,y=42+Math.floor(i/cols)*(h+23);
                    poseFrame(key,f,angle,x,y);
                    text(pad(f+1),x+10,y+h+17,13);
                }
                return jpg();
            };
            const captions=Object.fromEntries(Array.from(document.querySelectorAll('#actions button'),b=>[b.value,b.textContent]));
            window.video=([id,key,f,total])=>{
                if(layer.height!==h+72){layer.width=w;layer.height=h+72}
                ctx.fillStyle='#fff';ctx.fillRect(0,0,w,72);
                text(id.toUpperCase()+'    /    '+captions[key],22,43,25);
                text(pad(f+1)+'   /   '+total,w-139,42,17,'#725487');
                ctx.fillStyle='#8956b3';ctx.fillRect(0,67,w*(f+1)/total,5);
                poseFrame(key,f,0,0,72);
                return jpg();
            };
            return Object.entries(snap().durationsMs).map(([key,ms])=>[key,Math.round(ms*.03)+1]);
        },task);
        if (task==='rise') {
            const id=filter[0]||'Eclipse';
            await p.evaluate(id=>{
                costume(id,'Dock.Rest');
                studio.seek('Dock.Rest',193/30);
                document.querySelector('#play').click();
            },id);
            const trace=[];
            for (let i=1;i<=900;i++) {
                const {name,done,image}=await p.evaluate(id=>{
                    const before=studio.snapshot();
                    if ((before.name==='Dock.Breathe' && before.t>=1) ||
                        (before.name==='Headset.On' && !before.playing))
                        document.querySelector('#extras [value=headphones]').click();
                    advance();
                    const {name,t,playing,look,durationsMs}=studio.snapshot();
                    const done=name==='Headset.Off' && !playing && !look.headphones;
                    return {name,done,image:video([id,name,Math.round(t*30),Math.round(durationsMs[name]*.03)+1])};
                },id);
                if (name!==trace.at(-1)) trace.push(name);
                write('rise/'+id+'/'+String(i).padStart(4,'0')+'.jpg',image);
                if (done) break;
                assert.ok(i<900,'Переход не завершён');
            }
            assert.deepEqual(trace,['Dock.Rest','Dock.Breathe','Dock.Rest','Turn.90','Headset.On','Headset.Off']);
            console.log(id,trace);
        } else if(task==='sheets'){
            for(const [key,count] of clips.reverse()){
                if(filter.length && !filter.includes(key))continue;
                await p.evaluate(key=>costume('Eclipse',key),key);
                for (const angle of [0,-55]){
                    const idx=Array.from({length:18},(_,i)=>Math.round((count-1)*i/17));
                    write('review/'+key+'_'+angle+'.jpg',await p.evaluate(a=>sheet(a),[key,idx,6,angle]));
                }
                for(let start=0;start<count;start+=80) {
                    const idx=Array.from({length:Math.min(80,count-start)},(_,i)=>i+start);
                    write('review/frames/'+key+'-'+String(start+1).padStart(3,'0')+'.jpg',
                          await p.evaluate(a=>sheet(a),[key,idx,10,0]));
                }
                console.log(key,count);
            }
        } else {
            for(const id of filter.length?filter:['Eclipse','Nova','Lunaria','Afterglow']){
                let index=0;
                for(const [key,count] of clips){
                    if(task==='rest'){
                        if(key!=='Dock.Rest' && key!=='Dock.Breathe')continue;
                    }else if(id!=='Eclipse' && key!=='Dock.Rest')continue;
                    await p.evaluate(a=>costume(...a),[id,key]);
                    for(let f=0;f<count-1;f++){
                        const image=await p.evaluate(a=>video(a),[id,key,f,count-1]);
                        const directory=task==='rest'?'rest':'video';
                        write(directory+'/'+id+'/'+String(++index).padStart(4,'0')+'.jpg',image);
                    }
                    console.log(id,key,index);
                }
            }
        }
        assert.deepEqual(errors,[]);
    } finally {await browser.close()}
}
record().catch(e=>{console.error(e);process.exitCode=1});
