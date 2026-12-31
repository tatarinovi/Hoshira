'use strict';
// Проверяем настоящий цикл студии. Подменяем только время кадров, чтобы
// сравнивать переходы в одних и тех же точках при разной нагрузке на GPU.
const {chromium}=require(process.env.PLAYWRIGHT_PATH||'playwright');
const {pathToFileURL}=require('node:url');
const path=require('node:path');
const assert=require('node:assert/strict');

async function check() {
    const browser=await chromium.launch({headless:true,chromiumSandbox:true,
        executablePath:process.env.NAOMI_BROWSER||'/opt/helium-browser-bin/helium',
        args:['--disable-background-networking','--disable-component-update','--disable-sync',
            '--enable-gpu','--ignore-gpu-blocklist','--use-gl=angle','--use-angle=gl',
            '--ozone-platform=x11','--host-resolver-rules=MAP * ~NOTFOUND']});
    try {
        const page=await browser.newPage({viewport:{width:1080,height:800}});
        const errors=[];
        page.on('pageerror',e=>errors.push(e.message));
        await page.route(/https?:/,r=>{errors.push('Запрос сети');r.abort()});
        await page.addInitScript(()=>{
            let next,stamp=0;
            window.requestAnimationFrame=callback=>{next=callback};
            window.step=()=>{next(stamp+=100);return studio.snapshot()};
        });
        await page.goto(pathToFileURL(path.resolve(process.argv[2])).href);
        await page.waitForFunction(()=>window.studio?.snapshot().mapsReady,null,{polling:50});
        const trace=await page.evaluate(()=>{
            const on='Headset.On',off='Headset.Off',rest='Dock.Rest',breath='Dock.Breathe';
            const click=id=>document.querySelector(id).click();
            const phones=()=>click('#extras [value=headphones]');
            const record=[];
            function expect(ok,why) {
                const {name,t}=studio.snapshot();
                if (!ok) throw Error(why+' ('+name+', '+t+')');
            }
            function until(condition,limit=80) {
                for(let i=0;i<limit;i++) {
                    const frame=step();
                    if (record.at(-1)!==frame.name) record.push(frame.name);
                    expect(!frame.error && Number.isFinite(frame.t),'Ошибка WebGL или времени');
                    if (condition(frame)) return frame;
                }
                expect(false,'Тайм-аут '+condition);
            }
            const end=(key,worn)=>until(s=>s.name===key && !s.playing && s.look.headphones===worn);
            // В любой фазе остальных клипов доступны оба направления. Стартуем
            // с паузы, чтобы команда не зависела от текущего состояния плеера.
            for (const [key,duration] of Object.entries(studio.snapshot().durationsMs)) {
                if ([on,off,rest,breath].includes(key)) continue;
                for (const wear of [true,false]) {
                    studio.seek(wear?off:on,10);
                    studio.seek(key,duration/2000);
                    phones();
                    const first=until(s=>s.name===(wear?on:off));
                    expect(first.playing && first.look.headphones!==wear,'Неверное начало жеста из '+key);
                }
            }
            // Положение плоскости следует за корпусом в начале и конце поворота.
            const wall=[0,15,31,48,126,206,218,230,240].map(frame=>{
                studio.seek('Edge.Back',frame/30);
                const canvas=document.querySelector('canvas');
                const px=Math.min(canvas.clientHeight/2.05,canvas.clientWidth/1.42);
                return (parseFloat(document.querySelector('#wall').style.left)-canvas.clientWidth/2)/px;
            });
            const near=(a,b)=>Math.abs(a-b)<1e-4;
            expect([0,1,7,8].every(i=>near(wall[i],.30)) && [3,4,5].every(i=>near(wall[i],.273))
                && [2,6].every(i=>wall[i]>.273 && wall[i]<.30),'Некорректное положение стены');
            studio.seek(off,10);
            // Сидя. До подъёма аксессуар скрыт, после него следует поворот к зрителю.
            studio.seek(rest,233/30);
            phones();
            const seat=until(s=>s.t<7.3);
            expect(seat.name===rest && !seat.look.headphones,'Пропущен подъём с дока');
            until(s=>s.name==='Turn.90');
            until(s=>s.name===on && s.t>2);
            phones();
            const reverse=step();
            expect(reverse.name===off && reverse.t>2 && reverse.look.headphones,'Сброс жеста при развороте');
            phones();
            end(on,true);
            // Лёжа с наушниками. Снятие вызывается кнопкой клипа.
            studio.seek(breath,7.5);
            click('#actions [value="Headset.Off"]');
            const lie=until(s=>s.name===rest && s.t<10.5);
            expect(lie.look.headphones,'Исчезли наушники при подъёме');
            until(s=>s.name===off);
            end(off,false);
            // Повторная команда в опоре отменяет захват, не запуская снятие.
            studio.seek('Edge.Lean',3);
            phones();step();phones();
            until(s=>s.name==='Standing.Idle');
            expect(!studio.snapshot().look.headphones,'Ложное надевание');
            click('#modes [value=room]');
            step();click('#back');
            until(s=>s.name==='Edge.Back' && !s.playing);
            phones();
            until(s=>s.name===on);
            until(s=>s.name==='Standing.Idle' && s.look.headphones);
            // Меняем подтверждённый выбор в гардеробе через адаптер.
            const signals=(listening,headphones)=>studio.shell({music:{listening},
                link:{preferences:{naomi_3d:{headphones,outfit:'eclipse'}}}});
            signals(false,false);
            until(s=>s.name===off);
            until(s=>s.name==='Standing.Idle' && !s.look.headphones);
            // Сигнал меняется на полпути, пока Наоми встаёт из опоры.
            studio.seek('Edge.Back',4);
            signals(true,false);
            step();
            signals(false,false);
            const canceled=until(s=>s.name!=='Edge.Back');
            expect(canceled.name==='Standing.Idle' && !canceled.look.headphones,'Лишний захват после остановки музыки');
            // Автоматика получает сигнал, пока актёр лежит. Повтор сигнала не
            // сбрасывает время жеста, остановка музыки запускает снятие.
            studio.seek(breath,4);
            signals(true,false);
            until(s=>s.name===rest && s.t<10);
            until(s=>s.name===on && s.t>2);
            signals(true,false);
            until(s=>s.name==='Music.Nod' && s.look.headphones);
            signals(false,false);
            until(s=>s.name===off);
            until(s=>s.name==='Standing.Idle' && !s.look.headphones);
            return record;
        });
        assert.deepEqual(errors,[]);
        console.log(trace.join(' → '));
    } finally {await browser.close()}
}
check().catch(error=>{console.error(error);process.exitCode=1});
