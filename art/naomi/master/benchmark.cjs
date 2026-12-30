// Локальный стенд. Вне файла предпросмотра и профиля тестового браузера не пишет.
const path=require('node:path'), fs=require('node:fs'), os=require('node:os');
const {pathToFileURL}=require('node:url');
const {execFile}=require('node:child_process');
const {promisify}=require('node:util');
const {chromium}=require(process.env.PLAYWRIGHT_PATH||'playwright');
const [html,out,mode='static',seconds='6']=process.argv.slice(2);
const run=promisify(execFile);
const samples=[];
const mean=a=>a.length?+(a.reduce((x,y)=>x+y,0)/a.length).toFixed(2):null;
const options={headless:true,chromiumSandbox:true,executablePath:process.env.NAOMI_BROWSER||'/opt/helium-browser-bin/helium',
 args:['--disable-background-networking','--disable-component-update','--disable-sync','--no-default-browser-check',
       '--disable-crash-reporter','--enable-gpu','--ignore-gpu-blocklist','--use-gl=angle','--use-angle=gl',
       '--ozone-platform=x11','--disable-features=Translate,MediaRouter','--host-resolver-rules=MAP * ~NOTFOUND']};
async function gpu(pid){
 try{
   let {stdout}=await run('nvidia-smi',['--query-gpu=utilization.gpu,memory.used','--format=csv,noheader,nounits'],{timeout:1800});
   const data=stdout.trim().split(',').map(Number);
   const list=(await run('nvidia-smi',[],{timeout:1800})).stdout.split('\n').find(l=>l.includes(' '+pid+' '));
   samples.push({gpu_total_pct:data[0],vram_total_mib:data[1],browser_gpu_mib:Number(list?.match(/(\d+)MiB/)?.[1])||null});
 }catch{}
}
(async()=>{
 const browser=await chromium.launch(options);
 try {
 const cdp=await browser.newBrowserCDPSession();
 const processes=async()=>(await cdp.send('SystemInfo.getProcessInfo')).processInfo;
 const view={width:960,height:920};
 const page=await browser.newPage({viewport:view});
 await page.route(/^https?:/,r=>r.abort());
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.goto(pathToFileURL(path.resolve(html)).href);
 await page.waitForTimeout(1200);
 const context=await page.evaluate(()=>{
    const c=document.querySelector('canvas'), gl=c.getContext('webgl2');
    if(!gl)throw Error('Нет WebGL2');
    const ext=gl.getExtension('WEBGL_debug_renderer_info');
    return {renderer:ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER),
            canvas:[c.width,c.height],webglError:gl.getError(),text:document.body.innerText.slice(0,600)};
 });
 console.log(context);
 await page.screenshot({path:out+'.png'});
 if(mode!=='static')await page.evaluate(mode=>window.naomiPlay(mode),mode);
 const p0=await processes(), pid=p0.find(p=>p.type==='GPU')?.id;
 const t=performance.now(), timer=setInterval(()=>gpu(pid),850);
 const results=await page.evaluate(({mode,duration})=>new Promise(resolve=>{
   const c=document.querySelector('canvas'), gl=c.getContext('webgl2');
   let a=[],start,last,submitted=0;
   // У просмотрщика один gl.clear на один проход отрисовки всей сцены.
   const clear=gl.clear.bind(gl);
   gl.clear=(...args)=>{submitted++;return clear(...args)};
   function frame(t){
      if(start==null){start=t;submitted=0}
      if(last!=null) a.push(t-last);
      last=t;
      if(mode==='static') c.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowRight'}));
      if(t-start<duration)requestAnimationFrame(frame);
      else resolve({times:a,submitted,error:gl.getError()});
   }
   requestAnimationFrame(frame);
 }),{mode,duration:1000*Number(seconds)});
 clearInterval(timer);
 const p1=await processes(),elapsed=(performance.now()-t)/1000;
 const cpu=p1.reduce((v,p)=>v+p.cpuTime-(p0.find(q=>q.id===p.id)?.cpuTime||0),0);
 await page.screenshot({path:out+'-motion.png'});
 const ms=results.times.sort((a,b)=>a-b);
 const data={mode,browser:browser.version(),...context,wall_s:+elapsed.toFixed(3),frames:ms.length,
 submitted:results.submitted,render_fps:+(results.submitted*1000/ms.reduce((a,b)=>a+b,0)).toFixed(2),
 fps:+(ms.length*1000/ms.reduce((a,b)=>a+b,0)).toFixed(2),p95_ms:+ms[Math.floor(ms.length*.95)].toFixed(2),
 cpu_all_browser_processes_pct_of_core:+(cpu/elapsed*100).toFixed(2),logical_cores:os.cpus().length,
 gpu_device_pct:mean(samples.map(s=>s.gpu_total_pct)),vram_device_mib:mean(samples.map(s=>s.vram_total_mib)),
 vram_gpu_process_mib:mean(samples.map(s=>s.browser_gpu_mib).filter(Number.isFinite)),samples,errors,gl_error:results.error};
 fs.writeFileSync(out+'.json',JSON.stringify(data,null,2)+'\n');
 console.log(JSON.stringify(data));
 if(errors.length||results.error||context.webglError)throw Error('Ошибка просмотра');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
