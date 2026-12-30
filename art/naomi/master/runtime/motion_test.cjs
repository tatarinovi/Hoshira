// node motion_test.cjs Naomi.html report.json
const assert=require('node:assert/strict');
const fs=require('node:fs'), path=require('node:path'), {pathToFileURL}=require('node:url');
const {createHash}=require('node:crypto');
const {chromium}=require(process.env.PLAYWRIGHT_PATH||'playwright');
const [input,output]=process.argv.slice(2);
const round=x=>+x.toFixed(2);

(async()=>{
 const browser=await chromium.launch({headless:true,chromiumSandbox:true,
   executablePath:process.env.NAOMI_BROWSER||'/opt/helium-browser-bin/helium',
   args:['--disable-background-networking','--disable-component-update','--disable-sync',
     '--disable-crash-reporter','--enable-gpu','--ignore-gpu-blocklist','--use-gl=angle',
     '--use-angle=gl','--ozone-platform=x11','--host-resolver-rules=MAP * ~NOTFOUND']});
 const report={browser:browser.version(),errors:[],external:[]};
 try {
   const page=await browser.newPage({viewport:{width:960,height:920},offline:true});
   page.on('pageerror',e=>report.errors.push(e.message));
   page.on('console',m=>{if(m.type()==='error')report.errors.push(m.text())});
   await page.route(/^https?:/,r=>{report.external.push(r.request().url());return r.abort()});
   await page.goto(pathToFileURL(path.resolve(input)).href);
   const canvas=page.locator('canvas');
   Object.assign(report,await canvas.evaluate(c=>{
     const gl=c.getContext('webgl2');
     if(!gl)throw Error('Нет WebGL2');
     const ext=gl.getExtension('WEBGL_debug_renderer_info');
     if(!ext)throw Error('Нельзя определить GPU');
     // В просмотрщике один clear на сцену и один drawElements на примитив за проход.
     const counters=window.counters={frames:0,draws:0,callbacks:0};
     for(const [method,key] of [['clear','frames'],['drawElements','draws']]){
       const call=gl[method].bind(gl);
       gl[method]=(...args)=>{counters[key]++;return call(...args)};
     }
     const raf=window.nextFrame=window.requestAnimationFrame.bind(window);
     window.requestAnimationFrame=fn=>raf(t=>{counters.callbacks++;fn(t)});
     return {renderer:gl.getParameter(ext.UNMASKED_RENDERER_WEBGL),canvas:[c.width,c.height]};
   }));
   assert.doesNotMatch(report.renderer,/swiftshader|llvmpipe|softpipe|software|lavapipe/i);
   await page.click('#portrait');
   await page.click('#extras button[value=headphones]');
   await page.waitForTimeout(1500);
   const digest=async()=>createHash('sha256').update(await canvas.screenshot()).digest('hex');
   report.before=await digest();
   const cdp=await browser.newBrowserCDPSession();
   const processes=async()=>(await cdp.send('SystemInfo.getProcessInfo')).processInfo;
   async function measure(action){
     await page.evaluate(()=>{for(const key in counters)counters[key]=0});
     const before=await processes(),start=performance.now();
     await action();
     const after=await processes(),elapsed=(performance.now()-start)/1000;
     const cpu=after.reduce((s,p)=>s+p.cpuTime-(before.find(q=>q.id===p.id)?.cpuTime||0),0);
     return {...await page.evaluate(()=>window.counters),seconds:round(elapsed),
       cpu_all_browser_processes_pct_of_core:round(cpu*100/elapsed)};
   }
   // Пять полных оборотов по 5° за кадр. Сам стенд не запрашивает кадров в покое.
   report.motion=await measure(()=>canvas.evaluate(c=>new Promise(resolve=>{
     let steps=0;
     function step(){
       if(steps===360){resolve();return}
       c.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowRight'}));
       steps++;
       window.nextFrame(step);
     }
     window.nextFrame(step);
   })));
   report.motion.render_fps=round(report.motion.frames/report.motion.seconds);
   report.motion.input_fps=round(360/report.motion.seconds);
   report.settle=await measure(()=>page.waitForTimeout(2000));
   report.idle=await measure(()=>page.waitForTimeout(1200));
   report.after=await digest();
   report.glError=await canvas.evaluate(c=>c.getContext('webgl2').getError());
   assert.equal(report.glError,0);
   assert.deepEqual(report.errors,[]);
   assert.deepEqual(report.external,[]);
   assert.ok(report.motion.frames>0 && report.motion.draws>0);
   assert.equal(report.idle.frames+report.idle.draws+report.idle.callbacks,0);
   assert.equal(report.after,report.before);
   report.ok=true;
 }finally{
   await browser.close();
   fs.writeFileSync(output,JSON.stringify(report,null,2)+'\n');
   console.log(JSON.stringify(report));
 }
})().catch(e=>{console.error(e);process.exitCode=1});
