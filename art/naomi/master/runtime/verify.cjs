// Проверка распакованной сборки в изолированном браузере без сети.
const assert=require('node:assert/strict');
const path=require('node:path'), fs=require('node:fs'), {pathToFileURL}=require('node:url');
const {chromium}=require(process.env.PLAYWRIGHT_PATH||'playwright');
const [input,output]=process.argv.slice(2);
const report={glErrors:[],errors:[],external:[],layers:[],clips:[],steps:[],sizes:[]};
(async()=>{
 fs.mkdirSync(output,{recursive:true});
 const browser=await chromium.launch({headless:true,chromiumSandbox:true,executablePath:process.env.NAOMI_BROWSER||'/opt/helium-browser-bin/helium',
 args:['--disable-background-networking','--disable-component-update','--disable-sync','--no-default-browser-check','--disable-crash-reporter','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--host-resolver-rules=MAP * ~NOTFOUND']});
 try {
 report.browser=browser.version();
 const page=await browser.newPage({viewport:{width:960,height:920}});
 page.on('pageerror',e=>report.errors.push(e.message));
 page.on('console',m=>{if(m.type()==='error')report.errors.push(m.text())});
 await page.route(/^https?:/,r=>{report.external.push(r.request().url());return r.abort()});
 await page.goto(pathToFileURL(path.resolve(input)).href);
 const selected=()=>page.locator('#extras [aria-pressed=true]').evaluateAll(buttons=>buttons.map(b=>b.value));
 const frame=()=>page.locator('#seek').evaluate(b=>b.valueAsNumber);
 const shot=async(file)=>{
   const image=await page.screenshot({path:path.join(output,file+'.png')});
   const e=await page.evaluate(()=>document.querySelector('canvas').getContext('webgl2').getError());
   if(e)report.glErrors.push({file,e});
   return image;
 };
 assert.equal(await page.locator('#status').isVisible(),false);
 const layers=['ears','clips','headphones'];
 assert.deepEqual(await page.locator('#extras button').evaluateAll(nodes=>nodes.map(n=>n.value)),layers);
 assert.deepEqual(await selected(),[]);
 await shot('start');
 await page.focus('canvas');
 for(const [key,f] of [['Left',1],['Right',31],['Right',61],['Left',31],['Left',1]]){
   await page.keyboard.press('Shift+Arrow'+key);
   assert.equal(await frame(),f);
   report.steps.push(f);
   if(f===61)await shot('hands');
 }
 await page.click('#portrait');
 await shot('portrait');
 for(const layer of layers){
   const b=page.locator('#extras button[value="'+layer+'"]');
   await b.click();
   assert.deepEqual(await selected(),[layer]);
   await shot(layer);
   await b.click();
   assert.deepEqual(await selected(),[]);
   report.layers.push(layer);
 }
 for (const b of await page.locator('#extras button').all()) await b.click();
 assert.deepEqual(await selected(),layers);
 await shot('all');
 await page.click('#angles > button:nth-child(5)');
 await shot('threequarters');
 await page.click('#angles > button:nth-child(6)');
 await shot('side');
 await page.click('#angles > button:nth-child(8)');
 await shot('back');
 await page.click('#angles > button:nth-child(4)');
 await page.click('#flat');
 await shot('flat');
 await page.click('#toon');
 for (const b of await page.locator('#extras button').all()) await b.click();
 for(const [name,time] of [['Body',2],['Face',1],['Voice',1.6],['Hair',3],['Snap',.8],['Step',1.67]]) {
    const clip='QC.'+name;
    await page.evaluate(n=>window.naomiPlay(n),clip);
    await page.waitForFunction(()=>document.querySelector('#seek').valueAsNumber>1);
    await page.click('#play');
    const paused=await frame();
    await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))));
    assert.equal(await frame(),paused);
    await page.evaluate(([n,t])=>window.naomiSeek(n,t),[clip,time]);
    assert.equal(await frame(),1+Math.round(time*30));
    await shot(name);
    if (['Snap','Step'].includes(name)) {
      for (const on of [false,true]) {
        await page.click('#secondary');
        assert.equal(await page.getAttribute('#secondary','aria-pressed'),String(on));
        assert.equal(await frame(),1+Math.round(time*30));
        await shot(name+(on?'Return':'Off'));
      }
    }
    report.clips.push({clip,paused,seek:await frame()});
 }
 await page.evaluate(()=>window.naomiSeek('QC.Body',0));
 await page.click('#portrait');
 await shot('restored');
 for(const w of [320,390,700,850,960,1280]) {
    await page.setViewportSize({width:w,height:w===850?390:740});
    const [width,height]=await page.evaluate(()=>[document.body.scrollWidth,document.querySelector('canvas').clientHeight]);
    report.sizes.push({w,width,height});
    if(w===390||w===850||w===320)await shot('size'+w);
    assert.equal(width,w);
    assert(height>0);
 }
 for(const list of [report.glErrors,report.errors,report.external])assert.deepEqual(list,[]);
 report.ok=true;
 }finally{
    fs.writeFileSync(path.join(output,'check.json'),JSON.stringify(report,null,2)+'\n');
    console.log(JSON.stringify(report)); await browser.close();
 }
})().catch(e=>{console.error(e);process.exitCode=1});
