function runStudio() {
    if (!gl) throw Error('Для просмотра нужен WebGL 2.');
    const {draws,clips,pose,uniforms:u,states,file,bytes,length}=load('__STUDIO__');
    const names={'Standing.Idle':'Спокойная стойка','Weight.Shift':'Перенос веса',Stretch:'Потягивание',
        Yawn:'Зевок',Bored:'Скука','Cursor.Look':'Взгляд на курсор','Turn.90':'Поворот на 90°',
        'Edge.Lean':'Опора на край',Petting:'Поглаживание','Music.Nod':'В ритме музыки','Dock.Rest':'К доку и отдых','Headset.On':'Надеть наушники','Edge.Back':'Спиной к краю',
        'Headset.Off':'Снять наушники','Idle.Lock':'Поправить прядь','Dock.Breathe':'Отдых на спине'};
    const labels={idle:'Покой',curious:'Интерес',sleepy:'Сонливость',listening:'Слушает',
        thinking:'Думает',speaking:'Говорит',pleased:'Довольна',music:'Музыка'};
    const rest='Dock.Rest', breathe='Dock.Breathe';
    const atDock=key=>key===rest || key===breathe;
    const tracking={x:0,z:0,weight:0};
    const hips=states[file.nodes.findIndex(n=>n.name==='Hips')];
    const barefoot=barefootSupport(states,file,compose,multiply);
    const durationsMs=Object.fromEntries([...clips].map(([k,c])=>[k,c.duration*1000]));
    const face=NaomiDialogue.create();
    let behavior=NaomiBehavior.create({durationsMs});
    const space=NaomiSpace.create({width:160,height:300});
    const options={accent:NaomiWardrobe.defaultAccent,ornaments:true};
    const available=[...new Set(draws.map(d=>d.group))];
    const back='Edge.Back', handlesPhones=NaomiHeadset.handles;
    const headset=NaomiHeadset.create(durationsMs);
    const phoneTime=()=>NaomiHeadset.position(name,t*1000,durationsMs);
    const music=()=>external?.music ?? (mode==='live' && $('#music').checked);
    const headphones=()=>handlesPhones(name) ? NaomiHeadset.visible(phoneTime()) :
        options.headphones===true || headset?.visible===true;
    let manual=null, exit=null, roomOrigin=null, dockOrigin=null;
    function smooth(x) {
        const a=clamp(x,0,1);
        return a*a*(3-2*a);
    }
    function wallDistance() {
        // Оставляем место для кисти и рукава в стойке. Во время контакта
        // граница неподвижна. Индексы совпадают с motion/library.py.
        const frame=t*30;
        return .30-.027*(smooth((frame-15)/33)-smooth((frame-206)/24));
    }
    // Край не следует за руками во время подхода. Снимаем точки контакта
    // запястий и пальцев один раз в середине опоры и возвращаем исходную позу.
    const contact=[];
    if (clips.has('Edge.Lean')) {
        pose(clips.get('Edge.Lean'),clips.get('Edge.Lean').duration/2,0,false);
        for (const side of ['L','R']) for (const joint of ['Hand','Middle.03']) {
            const m=states[file.nodes.findIndex(n=>n.name===joint+'.'+side)].world;
            contact.push({x:m[12],z:m[14]});
        }
        pose(null,0,0,false);
    }
    function ledge(cam,matrix,ground) {
        const {px,cx,cy,center}=cam;
        const points=contact.map(({x,z})=>matrix.transformPoint({x,y:-.51-center-ground,z}));
        const x=points.reduce((sum,p)=>sum+p.x,0)/points.length;
        const y=points.reduce((sum,p)=>sum+p.y,0)/points.length;
        const half=px*(.165+Math.max(...points.map(p=>Math.hypot(p.x-x,p.y-y))));
        const edge=$('#ledge');
        box(edge,cx+px*x-half,cy-px*y,2*half,7);
        edge.style.transform='rotate('+Math.atan2(-matrix.m12,matrix.m11)+'rad)';
    }
    function updatePhones() {
        if (headphones()!==look.headphones) wardrobe();
    }
    let pitch=0, shift=0, holdWall=false, mapsReady=false;
    for (const entry of $('#outfit').options) entry.disabled=entry.value!=='auto' && !available.includes(entry.value);
    function framing(tilt,offset) {
        pitch=Math.round(clamp(tilt,-89,89));
        shift=Math.round(clamp(offset,-100,100));
        $('#pitch').value=pitch;$('#height').value=shift;
        $('#degrees').textContent=pitch+'°';$('#level').textContent=shift+'%';
        dirty=true;
    }
    async function textures() {
        for (const [index,key] of ['fabric','relief'].entries()) {
            const image=file.images?.[index];
            const tex=gl.createTexture();
            gl.uniform1i(u[key],index);
            gl.activeTexture(gl.TEXTURE0+index);
            gl.bindTexture(gl.TEXTURE_2D,tex);
            gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,1,1,0,gl.RGBA,gl.UNSIGNED_BYTE,new Uint8Array([255,255,255,255]));
            if (!image) continue;
            const v=file.bufferViews[image.bufferView], off=28+length+v.byteOffset;
            const map=await createImageBitmap(new Blob([bytes.subarray(off,off+v.byteLength)],{type:'image/png'}),
                {colorSpaceConversion:'none'});
            gl.texImage2D(gl.TEXTURE_2D,0,index?gl.RGBA8:gl.SRGB8_ALPHA8,gl.RGBA,gl.UNSIGNED_BYTE,map);
            gl.generateMipmap(gl.TEXTURE_2D);
            map.close();
        }
        mapsReady=true; dirty=true;
    }
    const opaque=draws.filter(d=>!d.blend), transparent=draws.filter(d=>d.blend);
    const contours=opaque.filter(d=>d.lit && !/Lid/.test(d.name));
    gl.enable(gl.DEPTH_TEST);
    gl.cullFace(gl.FRONT);
    gl.blendFuncSeparate(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ONE,gl.ONE_MINUS_SRC_ALPHA);
    let mode='library', name='Standing.Idle', playing=true, now=0, t=0;
    let yaw=0, portrait=false, zoom=1, drag=null, near=false, gazeX=0, gazeZ=0;
    let start=0, fade=0, dirty=true, strokeEnd=0, away=0, actor=null, result=null, expression=null;
    let chat, external=null, geometry=null, look={}, demoLean=false;
    function resetTime(seconds,next=mode) {
        away=now-seconds*1000;
        behavior=NaomiBehavior.create({durationsMs,headset:next==='library'?null:headset});
        strokeEnd=0;
        near=false;
        play(true);
    }
    const targets=[], channels=new Map();
    function track(out,rotation=false) {
        if (!channels.has(out)) channels.set(out,{out,rotation,raw:out.slice(),source:out.slice()});
    }
    for (const clip of clips.values()) for (const c of clip.channels) track(c.out,c.rotation);
    file.nodes.forEach((node,i)=>{
        const mesh=file.meshes[node.mesh];
        mesh?.extras?.targetNames?.forEach((key,k)=>{
            if (NaomiDialogue.weight(node.name,key,{})===null) return;
            const out=states[i].weights;
            track(out);
            targets.push({out,k,mesh:node.name,key});
        });
    });
    function change(next,ms,seconds=0) {
        if (mode==='library' && handlesPhones(name) && !handlesPhones(next))
            options.headphones=NaomiHeadset.seated(phoneTime());
        if (atDock(next) && !atDock(name)) zoom=1;
        if (!clips.has(next)) throw Error('Нет клипа '+next);
        for (const c of channels.values()) c.source.set(c.out);
        name=next;
        $('#portrait').disabled=mode==='room'||atDock(name);
        start=now;
        fade=ms;
        t=seconds;
        dirty=true;
        $('#seek').max=Math.round(durationsMs[name]*.03)+1;
        for (const b of $('#actions').children) pressed(b,b.value===name);
    }
    // В конце подхода стойка развёрнута на 90°. Выходим через вторую половину
    // Turn.90 с поправкой на пройденный путь (motion/dock.py, STOP и DISTANCE).
    const dockStop=193/30, dockDistance=2.56;
    function leaveSupport() {
        if (exit) return;
        if (name===breathe) change(rest,380,clips.get(rest).duration);
        if (name===rest) {
            exit={end:t<1?0:dockStop, rate:1.45};
        } else if (name===back || name==='Edge.Lean' || name==='Turn.90') {
            const end=clips.get(name).duration;
            exit={end:t<end/2?0:end, rate:1.65};
        }
        if (exit) {
            demoLean=false;
            away=now;
            play(true);
        }
    }
    function advanceExit(ms) {
        const {end,rate}=exit;
        const step=rate*ms/1000;
        if (t!==end) {
            t=t<end?Math.min(t+step,end):Math.max(t-step,end);
            return;
        }
        if (mode==='room' && actor?.visible && (name===rest || holdWall))
            roomOrigin={time:now,wall:holdWall?wallDistance():0,actor,offset:end===dockStop?dockDistance:0};
        if (mode!=='room' && name===rest)
            dockOrigin={time:now,anchor:hips.world[12],x:hips.world[12]-(end===dockStop?dockDistance:0),z:hips.world[14]};
        holdWall=false;
        if (name===rest && end===dockStop) {
            change('Turn.90',360,3);
            const root=states[file.skins[0].skeleton].translation;
            channels.get(root).source[0]-=dockDistance;
            exit={end:clips.get(name).duration,rate:1.5};
            return;
        }
        exit=null;
        if (manual!==null) startManual();
        else change('Standing.Idle',180);
    }
    function startManual() {
        const next=manual?'Headset.On':'Headset.Off';
        const reverse=handlesPhones(name) && next!==name;
        const at=reverse?phoneTime():0;
        const elapsed=reverse && !manual?NaomiHeadset.reverseTime(at,durationsMs):at;
        change(next,reverse?100:460,elapsed/1000);
    }
    function requestPhones(enable) {
        if (!headset) {
            options.headphones=enable;
            wardrobe();
            return;
        }
        if (manual===null && !handlesPhones(name)) options.headphones=headphones();
        headset.reset(music());
        // Повторный щелчок до подъёма отменяет жест. Наушники пока на месте.
        manual=exit && enable===options.headphones ? null : enable;
        leaveSupport();
        if (!exit) startManual();
        play(true);
    }
    function cancelRequest() {
        if (manual!==null && handlesPhones(name))
            options.headphones=NaomiHeadset.seated(phoneTime());
        manual=exit=roomOrigin=dockOrigin=null;
    }
    function overlay() {
        for (const c of channels.values()) c.raw.set(c.out);
        if (expression) {
            // У фоновых жестов сохраняем собственные зевок, веки и артикуляцию.
            const baked=(handlesPhones(name) || ['Yawn','Bored','Petting','Stretch','Turn.90'].includes(name)) && !expression.speaking;
            if (!baked) for (const {out,k,mesh,key} of targets)
                out[k]=NaomiDialogue.weight(mesh,key,expression.controls);
        }
        // В положении лёжа продольная ось головы направлена влево.
        // Двигаем только зрачки и сохраняем авторское моргание.
        if (name===breathe && tracking.weight>0) {
            const gaze={'Gaze.X':tracking.x,'Gaze.Z':tracking.z};
            for (const {out,k,mesh,key} of targets) {
                if (!key.startsWith('Look')) continue;
                const value=NaomiDialogue.weight(mesh,key,gaze);
                out[k]+=tracking.weight*(value-out[k]);
            }
        }
        if (now-start>=fade) return;
        const p=(now-start)/fade, f=p*p*(3-2*p);
        for (const {out,source,rotation} of channels.values()) {
            let flip=1, len=0;
            if (rotation && out.reduce((v,q,i)=>v+q*source[i],0)<0) flip=-1;
            for (let i=0;i<out.length;++i) {
                out[i]=(1-f)*source[i]+flip*f*out[i];
                if (rotation) len+=out[i]*out[i];
            }
            if (rotation) for (let i=0;i<out.length;++i) out[i]/=Math.sqrt(len);
        }
    }
    function draw(list,outline,pan,panY,offset) {
        for (const d of list) {
            if (d.group in NaomiWardrobe.accessories && !look[d.group]) continue;
            if (d.group in NaomiWardrobe.outfits && d.group!==look.outfit) continue;
            if (d.meta.accessory && !options.ornaments) continue;
            const base=d.group==='eclipse', mixed=d.group==='nova';
            gl.uniform3fv(u.accent,(base||d.meta.accent)?tint:white);
            gl.uniform1i(u.recolor,!mixed && !!d.meta.accent);
            gl.uniform1i(u.knit,!!d.meta.knit && mapsReady);
            gl.uniform1i(u.skin,d.skin);
            gl.uniform1i(u.lit,d.lit);
            gl.uniform1f(u.retreat,outline?(d.skin ? .006 : .001):0);
            gl.bindVertexArray(d.vao);
            const outside=offset && d.group==='headphones';
            if (outside) gl.uniform2f(u.pan,pan+offset,panY);
            gl.drawElements(gl.TRIANGLES,d.indices.count,d.indices.componentType,0);
            if (outside) gl.uniform2f(u.pan,pan,panY);
        }
    }
    let pickupSide=0;
    // Кисть уходит за обрез к 29-му интервалу, затем тянет дужку в кадр.
    // Пользовательские ракурс и масштаб сохраняются. Обратный ход и перемотка
    // используют ту же точку траектории, независимо от частоты отрисовки.
    function headsetCamera(cam,w,h,room) {
        const frame=phoneTime()*.03;
        if (frame<=0 || frame>=66) {pickupSide=0;return 0}
        const ease=x=>{x=clamp(x,0,1);return x*x*(3-2*x)};
        const reach=ease(frame/27)-ease((frame-30)/36);
        const angle=yaw*Math.PI/180;
        // Проекция центра дужки в точке захвата из motion/headset.py.
        // При вращении мышью держим выбранный край до конца прохода.
        const x=.29*Math.cos(angle)-.10*Math.sin(angle);
        if (!pickupSide) pickupSide=x>=0?1:-1;
        const side=pickupSide;
        if (!room) {
            cam.px+=reach*(Math.min(h/1.24,w/.84)-cam.px);
            cam.center+=reach*(-.36-cam.center);
            cam.cy+=reach*(h/2-cam.cy);
        }
        const edge=side>0?w:0;
        const dx=reach*(edge-side*.18*cam.px-cam.cx);
        cam.cx+=dx;
        if (room) $('#desk').style.transform='translateX('+dx+'px)';
        // В профиль проекция вытянутой руки короче. Уводим чашки за обрез
        // до захвата и возвращаем их в исходную позу к началу переноса.
        const margin=side*x-.095*Math.abs(Math.cos(angle))-.100*Math.abs(Math.sin(angle));
        return side*2*cam.px/w*Math.max(0,.184-margin)*(1-ease((frame-27)/9));
    }
    const white=[1,1,1];
    let tint=white;
    function box(el,x,y,w,h) {
        el.style.cssText='left:'+x+'px;top:'+y+'px;width:'+w+'px;height:'+h+'px';
    }
    function desktop(w,h,dt) {
        const s=geometry || NaomiSpace.demo($('#system').value);
        if (!geometry) {
            const output=s.screens.find(a=>a.name===s.output);
            s.window.x=output.x+(output.width-s.window.width)*Number($('#position').value)/100;
            if (!$('#windows').checked) s.window=null;
            if (!$('#dock').checked) s.dock=null;
            s.fullscreen=$('#full').checked;
        }
        const resting=atDock(name);
        $('#back').disabled=!!geometry;
        $('#back').textContent=holdWall?'Отойти от края':'Опереться спиной';
        actor=resting?NaomiSpace.dockRoute(s):space.update(s,dt);
        $('#rest').disabled=!resting && !!geometry && !NaomiSpace.dockRoute(s).visible;
        $('#rest').textContent=resting?'Вернуть в стойку':'Дойти до дока и лечь';
        $('#lean').disabled=!!geometry || actor.support!=='window' || actor.moving;
        if ($('#lean').disabled) demoLean=false;
        const screen=actor.screen;
        $('#blocked').hidden=actor.visible;
        $('#blocked').textContent=s.fullscreen?'Полноэкранный режим':'Наоми скрыта';
        $('#positionInfo').textContent=actor.visible?screen.name+'  ·  '+({window:'окно',dock:'док',floor:'рабочая область'})[actor.support]:'Скрыта';
        if (resting) $('#positionInfo').textContent=actor.visible?
            screen.name+'  ·  '+(name===breathe?'Отдых':t<6.5?'Путь к доку':t<10.7?'Укладывается':'Отдых'):'Путь перекрыт';
        if (!screen) return null;
        const k=.94*Math.min(w/screen.width,h/screen.height);
        const x=(w-k*screen.width)/2, y=(h-k*screen.height)/2;
        box($('#desk'),x,y,k*screen.width,k*screen.height);
        for (const [id,b] of [['pane',s.window],['tasks',s.dock],['island',s.island]]) {
            const el=$('#'+id);
            el.hidden=!b;
            if (b) box(el,(b.x-screen.x)*k,(b.y-screen.y)*k,k*b.width,k*b.height);
        }
        if (!actor.visible) return null;
        if (holdWall && !geometry) {
            const px=150*k;
            $('#positionInfo').textContent=screen.name+'  ·  Правый край';
            return {px,cx:x+k*screen.width-wallDistance()*px,cy:y+k*(screen.height-70)-1.555*px,center:0};
        }
        if (resting) return {px:k*actor.px,cx:x+k*(actor.originX-screen.x),
            cy:y+k*(actor.floorY-screen.y-1.555*actor.px),center:0};
        const px=260*k/1.74;
        // Кисти выходят на верх окна. Остальная фигура плавно уходит за окно.
        const edge=y+k*(actor.y-screen.y);
        let cy=edge-1.555*px, clip=null;
        if (name==='Edge.Lean' && actor.support==='window' && !actor.moving) {
            const a=clamp(Math.min(t/.98,(clips.get(name).duration-t)/.98),0,1);
            cy+=a*a*(3-2*a)*(1.555-.51)*px;
            clip=edge;
        }
        let cx=x+k*(actor.x-screen.x);
        if (roomOrigin) {
            // После подъёма переносим начало координат в обычную точку опоры.
            const {time,wall,actor:from,offset}=roomOrigin;
            const f=1-smooth((now-time)/820);
            const ox=wall?screen.width-wall*150:from.originX-screen.x+offset*from.px;
            const oy=wall?screen.height-70:from.floorY-screen.y;
            cx+=f*(x+k*ox-cx);
            cy+=f*(y+k*oy-1.555*px-cy);
            if (!f) roomOrigin=null;
        }
        return {px,cx,cy,center:0,clip};
    }
    function render(dt=0) {
        const w=canvas.clientWidth,h=canvas.clientHeight,dpr=clamp(devicePixelRatio,1.5,2);
        if (!w || !h) return;
        if (canvas.width!==Math.round(w*dpr)) canvas.width=Math.round(w*dpr);
        if (canvas.height!==Math.round(h*dpr)) canvas.height=Math.round(h*dpr);
        gl.viewport(0,0,canvas.width,canvas.height);
        gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);
        const room=mode==='room', route=atDock(name);
        // Сначала получаем положение таза из фактической матрицы скелета.
        for (const c of channels.values()) c.out.set(c.raw);
        updatePhones();
        const press=handlesPhones(name)?clamp((phoneTime()-2900)/600,0,1):Number(look.headphones);
        const approach=1-Math.exp(-12*dt);
        tracking.weight+=approach*((name===breathe && near && !drag ? .86:0)-tracking.weight);
        tracking.x+=approach*(clamp(-.22+.56*gazeZ,-.7,.26)-tracking.x);
        tracking.z+=approach*(clamp(-.72*gazeX,-.72,.72)-tracking.z);
        const unshod=look.outfit==='basic' || look.outfit==='afterglow';
        const landing=unshod && name===rest;
        pose(clips.get(name),t,press,false,overlay,landing?barefoot.adjust:null);
        gl.uniform2f(u.anchor,0,0);
        const cam=room?desktop(w,h,dt):{cx:w/2,cy:h/2,center:portrait?-.044:-.61,
            px:zoom*(portrait?Math.min(h,w*1.16)/.52:Math.min(h/2.05,w/1.42))};
        let dockFade=0, dockX=0;
        if (cam && !room) {
            cam.cy-=h*shift/100;
            if (name==='Stretch' && !portrait) {cam.center=-.575;cam.px*=.95}
            if (dockOrigin) {
                const f=1-smooth((now-dockOrigin.time)/360);
                dockFade=f;
                cam.px+=f*(zoom*Math.min(h/2.09,w/1.60)-cam.px);
                cam.center+=f*(-.635-cam.center);
                gl.uniform2f(u.anchor,f*dockOrigin.x,f*dockOrigin.z);
                if (!f) dockOrigin=null;
            }
        }
        $('#wall').hidden=room || name!==back || portrait || Math.abs(pitch)>2 || yaw%360!==0;
        if (!$('#wall').hidden) box($('#wall'),cam.cx+wallDistance()*cam.px,h*.035,8,h*.93);
        const dockEdge=$('#dockEdge');
        dockEdge.hidden=room || (!route && !dockFade) || Math.abs(pitch)>2;
        if (route && !room) {
            const f=name===breathe?1:clamp((t-6.4)/4.2,0,1), a=f*f*(3-2*f);
            cam.px=zoom*Math.min(h/(2.09-a*.71),w/(1.60+.62*a));
            cam.center=-.635-.636*a;
            dockX=hips.world[12]+.09*a;
            gl.uniform2f(u.anchor,dockX,hips.world[14]);
        }
        if (!dockEdge.hidden) {
            // На стыке подъёма и поворота док остаётся на месте, пока меняется камера.
            const x=route?dockX:dockOrigin.anchor;
            box(dockEdge,cam.cx+(2.21-x)*cam.px*Math.cos(yaw*Math.PI/180)-1.6*cam.px,
                cam.cy+(1.555+cam.center)*cam.px,3.2*cam.px,.13*cam.px);
            if (!route) dockEdge.style.opacity=dockFade;
        }
        $('#shadow').hidden=room || portrait || route || Math.abs(pitch)>2;
        $('#ledge').hidden=!cam || name!=='Edge.Lean' || portrait || room;
        $('#desk').hidden=!room;
        $('#caption').hidden=room || !expression?.speaking || !$('#caption').textContent;
        const readout=$('#readout');
        const title=mode==='library' || !expression ? names[name] : labels[expression.state]+' · '+names[name];
        if (readout.textContent!==title) {
            readout.textContent=title;
            readout.dataset.no=mode==='library'?$('#actions [aria-pressed=true]')?.dataset.no||'':'';
        }
        $('#seek').value=1+Math.round(t*30);
        $('#count').textContent=$('#seek').value+' / '+$('#seek').max;
        if (!cam) return;
        if (!handlesPhones(name)) pickupSide=0;
        const offset=handlesPhones(name)?headsetCamera(cam,w,h,room):0;
        const {px,cx,cy,center}=cam;
        if (!room) {
            const shadow=$('#shadow');
            box(shadow,cx-.28*px,cy+px*(1.54+center),.56*px,.042*px);
            if (dockFade) shadow.style.opacity=1-dockFade;
        }
        const matrix=new DOMMatrix().rotateAxisAngle(1,0,0,room?0:pitch).rotateAxisAngle(0,1,0,-yaw);
        const sole=unshod?.031:look.outfit==='lunaria'?.009:0;
        const ground=sole*(landing?barefoot.landing(t*30):name===breathe?0:route?clamp((8.5-t)/1.2,0,1):1);
        if (!$('#ledge').hidden) ledge(cam,matrix,ground);
        gl.uniformMatrix4fv(u.rotation,false,matrix.toFloat32Array());
        gl.uniform1f(u.center,center+ground);
        gl.uniform2f(u.scale,2*px/w,2*px/h);
        const pan=2*cx/w-1, panY=1-2*cy/h;
        gl.uniform2f(u.pan,pan,panY);
        if (cam.clip!=null) {
            const bottom=Math.round((h-cam.clip)*dpr);
            gl.enable(gl.SCISSOR_TEST);
            gl.scissor(0,bottom,canvas.width,canvas.height-bottom);
        }
        gl.uniform1f(u.outline,0);
        draw(opaque,false,pan,panY,offset);
        gl.enable(gl.CULL_FACE);
        gl.uniform1f(u.outline,clamp(1/px,.00065,.0022));
        draw(contours,true,pan,panY,offset);
        gl.disable(gl.CULL_FACE);
        gl.uniform1f(u.outline,0);
        gl.depthMask(false);
        gl.enable(gl.BLEND);
        draw(transparent,false,pan,panY,offset);
        gl.disable(gl.BLEND);
        gl.depthMask(true);
        if (cam.clip!=null) gl.disable(gl.SCISSOR_TEST);
    }
    function wardrobe() {
        options.outfit=$('#outfit').value;
        options.hour=external?.hour??Number($('#time').value.split(':')[0]);
        look={...NaomiWardrobe.resolve({...options,headphones:headphones()},available),ornaments:options.ornaments};
        tint=NaomiWardrobe.accentScale(look.accent);
        const title={nova:'Nova v2',lunaria:'Lunaria v2',eclipse:'Eclipse',afterglow:'Afterglow'};
        $('#dress').textContent=options.outfit==='auto'?title[look.outfit]+' · ночь с 22:00 до 07:00':
            ({eclipse:'Асимметричная юбка',nova:'Топ и подвеска со звездой',lunaria:'Хаори с созвездиями',afterglow:'Домашний трикотаж',basic:'Базовый комплект · босиком'})[look.outfit];
        for (const b of $('#extras').children) pressed(b,look[b.value]);
        for (const b of $('#colors').children) pressed(b,b.value===look.accent);
        dirty=true;
    }
    function tick(ms) {
        now+=ms;
        if (!exit && mode!=='library' && manual===null && !handlesPhones(name)
                && headset?.needsMotion(music(),options.headphones))
            leaveSupport();
        const masked=!!chat && !NaomiDialogue.allowed(chat);
        if (exit) {
            advanceExit(ms);
        } else if (manual!==null) {
            const end=clips.get(name).duration;
            t=Math.min(end,t+ms/1000);
            if (t===end) {
                options.headphones=manual;
                manual=null;
                if (mode==='library') play(false);
                else change('Standing.Idle',320);
            }
        } else if (holdWall) {
            t=Math.min(t+ms/1000,4.2);
            if(t===4.2) play(false);
        } else if (name===rest || (mode==='library' && handlesPhones(name))) {
            t+=ms/1000;
            const end=clips.get(name).duration;
            if (t>=end) {
                if (name===rest && clips.has(breathe)) change(breathe,0,t-end);
                else {t=end;play(false)}
            }
        } else if (name===breathe) {
            t=(t+ms/1000)%clips.get(name).duration;
        } else if (mode==='library') t=(t+ms/1000)%clips.get(name).duration;
        else {
            const inputs=external || {hour:demoLean?12:options.hour,music:music(),cursorNear:near && !demoLean,
                emptyDesktop:mode==='room'?!$('#windows').checked:$('#empty').checked,
                busy:!!drag,petting:now<strokeEnd,inactiveMs:demoLean?55000:now-away,
                atEdge:mode==='room' && actor?.support==='window' && !actor.moving,forceState:mode==='live'?$('#state').value:''};
            const reaction=masked?'Idle':expression?.speaking?'Responding':chat?.reaction||inputs.reaction;
            result=behavior.update({...inputs,reaction,headphones:options.headphones},now);
            if (demoLean && result.clip!=='Edge.Lean') {demoLean=false;away=now}
            if (name!==result.clip) change(result.clip,result.blendMs);
            t=result.elapsedMs%durationsMs[name]/1000;
        }
        // Голос и маска диалога продолжают обновляться во время ручного жеста.
        if (mode!=='library' && (result || chat || mode==='live' && handlesPhones(name)))
            expression=face.update({state:result?.state??'idle',gazeX:near?gazeX:0,gazeZ:near?gazeZ:0,
                ...(chat?{chat}:{}),masked},now);
        render(ms/1000);
        dirty=false;
    }
    let last, redraws=0;
    function frame(stamp) {
        const dt=Math.min(100,stamp-(last??stamp));
        // При остановке на новом ракурсе даём браузеру завершить композицию.
        // Статичная сцена после этого не держит непрерывную отрисовку.
        if (dirty && !playing) redraws=2;
        if ((playing && (dt>=1000/60-.8 || !last)) || dirty || redraws>0) {
            last=stamp;
            if (playing) {redraws=0;tick(dt)}
            else {render();dirty=false;redraws--}
        }
        requestAnimationFrame(frame);
    }
    function play(v) {
        if (v && manual===null && handlesPhones(name) && t===clips.get(name).duration) t=0;
        playing=v;
        $('#play').textContent=v?'Пауза':'Пуск';
        last=undefined;
    }
    function camera(angle,close) {
        if (!drag) pickupSide=0;
        yaw=angle; portrait=close && mode!=='room';
        for (const b of $('#angles').children) pressed(b,(angle-Number(b.value))%360===0);
        pressed($('#portrait'),portrait);
        dirty=true;
    }
    function switchMode(next,keepSupport=false) {
        if (mode!==next) {
            cancelRequest();
            face.cancel();
            chat=external=geometry=null;
            $('#caption').textContent='';
            result=expression=actor=null;
            demoLean=false;
            if (!keepSupport) holdWall=false;
            headset?.reset();
            // Сначала фиксируем последний кадр библиотеки, до перемотки в play().
            if (!keepSupport) change('Standing.Idle',atDock(name)?0:360);
            resetTime(next==='live'?Number($('#idleTime').value):0,next);
        }
        mode=next;
        for (const b of $('#modes').children) {
            pressed(b,mode===b.value);
            $('#'+b.value).hidden=mode!==b.value;
        }
        $('#seek').disabled=mode!=='library';
        $('#pitch').disabled=$('#height').disabled=mode==='room';
        $('#portrait').disabled=mode==='room' || atDock(name);
        if (mode==='room' || atDock(name)) camera(0,false);
        for (const b of $('#angles').children) b.disabled=mode==='room';
        wardrobe(); play(true);
    }
    function button(id,value,title,action) {
        const b=document.createElement('button');
        b.value=value; b.textContent=title; b.onclick=action;
        $(id).append(b);
        return b;
    }
    for (const [key,label] of Object.entries(names)) {
        if (!clips.has(key)) continue;
        const b=button('#actions',key,label,()=>{
            if (handlesPhones(key)) return requestPhones(key==='Headset.On');
            cancelRequest();
            if (atDock(key)) camera(0,false);
            change(key,playing && !atDock(name) && key!==breathe?380:0);
            play(true);
        });
        b.dataset.no=String($('#actions').children.length).padStart(2,'0');
    }
    for (const [key,label] of Object.entries(labels)) $('#state').add(new Option(label,key));
    for (const [key,label] of Object.entries({ears:'Ушки',clips:'Заколки',headphones:'Наушники',ornaments:'Украшения костюма'}))
        button('#extras',key,label,()=>{
            if (key==='headphones')
                return requestPhones(!(manual ?? (handlesPhones(name)?name==='Headset.On':look.headphones)));
            options[key]=!options[key];
            wardrobe();
        });
    for (const [v,label] of Object.entries({'#d592e2':'Сирень','#ffa6b9':'Роза','#97ded1':'Мята','#92bfff':'Небо','#ffd68d':'Мёд'})) {
        const b=button('#colors',v,'',()=>{options.accent=v;wardrobe()});
        b.setAttribute('aria-label',label); b.title=label; b.style.setProperty('--swatch',v);
    }
    for (const b of $('#modes').children) b.onclick=()=>{
        const rise=mode!==b.value && b.value==='live' && (atDock(name) || name===back || name==='Edge.Lean');
        switchMode(b.value,rise);
        if (rise) leaveSupport();
    };
    for (const b of $('#angles').children) b.onclick=()=>camera(Number(b.value),portrait);
    $('#portrait').onclick=()=>{zoom=1;camera(yaw,!portrait)};
    $('#reset').onclick=()=>{zoom=1;framing(0,0);camera(0,false)};
    $('#pitch').oninput=()=>framing(Number($('#pitch').value),shift);
    $('#height').oninput=()=>framing(pitch,Number($('#height').value));
    $('#outfit').onchange=$('#time').oninput=wardrobe;
    $('#play').onclick=()=>play(!playing);
    $('#seek').oninput=()=>{cancelRequest();play(false);change(name,0,(Number($('#seek').value)-1)/30)};
    $('#back').onclick=()=>{
        cancelRequest();
        if (holdWall) return leaveSupport();
        holdWall=true;
        $('#windows').checked=false;
        $('#full').checked=false;
        expression=result=null;
        change(back,atDock(name)?0:320);
        play(true);
    };
    $('#rest').onclick=()=>{
        cancelRequest();
        holdWall=false;
        if (atDock(name)) return leaveSupport();
        if (!geometry) {
            $('#windows').checked=false;
            $('#dock').checked=true;
            $('#full').checked=false;
        }
        expression=result=null;
        camera(0,false);change(rest,320);play(true);
    };
    $('#lean').onclick=()=>{cancelRequest();holdWall=false;resetTime(55);demoLean=true};
    $('#idleTime').onchange=()=>{resetTime(Number($('#idleTime').value))};
    $('#stroke').onclick=()=>{strokeEnd=now+durationsMs.Petting;$('#state').value='';play(true)};
    $('#speak').onclick=()=>{
        chat=null;$('#state').value='';
        const text=$('#text').value.trim();
        $('#caption').textContent=text.slice(0,150)+(text.length>150?'…':'');
        face.say(text,now); play(true);
    };
    $('#cancel').onclick=()=>{face.cancel();$('#caption').textContent='';tick(0)};
    for (const el of document.querySelectorAll('#controls input:not(#seek), #controls select'))
        el.addEventListener('input',()=>{dirty=true;if (!atDock(name)) play(true)});
    canvas.onpointerdown=e=>{drag={x:e.clientX,y:e.clientY,yaw,pitch,shift,pan:e.shiftKey||e.button===2};canvas.setPointerCapture(e.pointerId)};
    canvas.onpointerup=canvas.onpointercancel=()=>{drag=null};
    canvas.onpointerleave=()=>{near=false};
    canvas.onpointermove=e=>{
        away=now;
        if (mode==='live') $('#idleTime').value='0';
        near=true;
        gazeX=clamp(2*e.offsetX/canvas.clientWidth-1,-1,1);
        gazeZ=clamp((portrait ? .4 : .17)-e.offsetY/canvas.clientHeight,-1,1);
        if (drag && mode!=='room') {
            const dy=e.clientY-drag.y;
            if(drag.pan) framing(pitch,drag.shift-100*dy/canvas.clientHeight);
            else {camera(drag.yaw+(e.clientX-drag.x)*.55,portrait);framing(drag.pitch+dy*.4,shift)}
        }
    };
    canvas.onwheel=e=>{
        if (mode==='room') return;
        e.preventDefault();zoom=clamp(zoom*Math.exp(-e.deltaY*.001),.65,2.7);dirty=true;
    };
    canvas.oncontextmenu=e=>e.preventDefault();
    canvas.onlostpointercapture=()=>{drag=null};
    textures().catch(err=>{ $('#status').hidden=false;$('#status').textContent='Ошибка карты вязки';console.error(err) });
    new ResizeObserver(()=>{dirty=true}).observe(canvas);
    change(name,0);camera(0,false);wardrobe();
    window.studio={
        seek(key,seconds,angle=0,close=false) {
            if (mode!=='library') switchMode('library');
            cancelRequest();
            play(false);zoom=1;framing(0,0);camera(angle,close);
            change(key,0,clamp(seconds,0,clips.get(key).duration));render();
        },
        snapshot:()=>({mode,name,t,now,look,actor,result,expression,channels:targets.length,
            durationsMs,playing,pitch,shift,tracking:{...tracking},mapsReady,error:gl.getError()}),
        shell(signals,snapshot=null) {
            const next=snapshot?'room':'live';
            if (mode!==next) switchMode(next,atDock(name) || name===back || name==='Edge.Lean');
            const profile=signals?.link?.preferences?.naomi_3d;
            const previous=external?.headphones;
            if (profile) {
                $('#outfit').value=profile.outfit;
                options.wallpaperAccent=signals.wallpaperAccent;
                for (const k of ['accent','ears','clips','ornaments']) options[k]=profile[k];
            }
            geometry=snapshot;external=NaomiBehavior.fromShell(signals);
            external.headphones=profile?.headphones;
            if (typeof external.headphones==='boolean' && previous!==external.headphones
                    && (manual ?? !!options.headphones)!==external.headphones)
                requestPhones(external.headphones);
            if (headset?.needsMotion(music(),options.headphones) && !playing) play(true);
            chat=signals.link?.naomiChat;
            wardrobe();tick(0);
        },
        receive(item,source) {
            if (mode==='library') switchMode('live');
            chat=source;$('#caption').textContent='';
            face.receive(item,chat,now);tick(0);
        }
    };
    $('#status').hidden=true;
    tick(0);requestAnimationFrame(frame);
}
try {runStudio()} catch (error) {$('#status').textContent=error.message;throw error}
