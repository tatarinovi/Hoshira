function runStudio() {
    if (!gl) throw Error('Для просмотра нужен WebGL 2.');
    const {draws,clips,pose,uniforms:u,states,file}=load('__STUDIO__');
    const names={'Standing.Idle':'Спокойная стойка','Weight.Shift':'Перенос веса',Stretch:'Потягивание',
        Yawn:'Зевок',Bored:'Скука','Cursor.Look':'Взгляд на курсор','Turn.90':'Поворот на 90°',
        'Edge.Lean':'Опора на край',Petting:'Поглаживание','Music.Nod':'В ритме музыки','Dock.Rest':'К доку и отдых'};
    const labels={idle:'Покой',curious:'Интерес',sleepy:'Сонливость',listening:'Слушает',
        thinking:'Думает',speaking:'Говорит',pleased:'Довольна',music:'Музыка'};
    const rest='Dock.Rest';
    const hips=states[file.nodes.findIndex(n=>n.name==='Hips')];
    const durationsMs=Object.fromEntries([...clips].map(([k,c])=>[k,c.duration*1000]));
    const face=NaomiDialogue.create();
    let behavior=NaomiBehavior.create({durationsMs});
    const space=NaomiSpace.create({width:160,height:300});
    const options={accent:NaomiWardrobe.defaultAccent};
    const opaque=draws.filter(d=>!d.blend), transparent=draws.filter(d=>d.blend);
    const contours=opaque.filter(d=>d.lit && !/Lid/.test(d.name));
    gl.enable(gl.DEPTH_TEST);
    gl.cullFace(gl.FRONT);
    gl.blendFuncSeparate(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ONE,gl.ONE_MINUS_SRC_ALPHA);
    let mode='library', name='Standing.Idle', playing=true, now=0, t=0;
    let yaw=0, portrait=false, zoom=1, drag=null, near=false, gazeX=0, gazeZ=0;
    let start=0, fade=0, dirty=true, strokeEnd=0, away=0, actor=null, result=null, expression=null;
    let chat, external=null, geometry=null, look={}, demoLean=false;
    function resetTime(seconds) {
        away=now-seconds*1000;
        behavior=NaomiBehavior.create({durationsMs});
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
        if (name===rest && next!==rest) ms=0;
        if (next===rest && name!==rest) zoom=1;
        if (!clips.has(next)) throw Error('Нет клипа '+next);
        for (const c of channels.values()) c.source.set(c.out);
        name=next;
        $('#portrait').disabled=mode==='room'||name===rest;
        start=now;
        fade=ms;
        t=seconds;
        dirty=true;
        $('#seek').max=Math.round(durationsMs[name]*.03)+1;
        for (const b of $('#actions').children) pressed(b,b.value===name);
    }
    function overlay() {
        for (const c of channels.values()) c.raw.set(c.out);
        if (expression) {
            // У фоновых жестов сохраняем собственные зевок, веки и артикуляцию.
            const baked=['Yawn','Bored','Petting','Stretch','Turn.90'].includes(name) && !expression.speaking;
            if (!baked) for (const {out,k,mesh,key} of targets)
                out[k]=NaomiDialogue.weight(mesh,key,expression.controls);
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
    function draw(list,outline) {
        for (const d of list) {
            if (d.group in NaomiWardrobe.accessories && !look[d.group]) continue;
            if (d.group in NaomiWardrobe.outfits && d.group!==look.outfit) continue;
            gl.uniform3fv(u.accent,d.group==='eclipse'?tint:white);
            gl.uniform1i(u.skin,d.skin);
            gl.uniform1i(u.lit,d.lit);
            gl.uniform1f(u.retreat,outline?(d.skin ? .006 : .001):0);
            gl.bindVertexArray(d.vao);
            gl.drawElements(gl.TRIANGLES,d.indices.count,d.indices.componentType,0);
        }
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
        const resting=name===rest;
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
            screen.name+'  ·  '+(t<6.5?'Путь к доку':t<10.7?'Укладывается':'Отдых'):'Путь перекрыт';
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
        return {px,cx:x+k*(actor.x-screen.x),cy,center:0,clip};
    }
    function render(dt=0) {
        const w=canvas.clientWidth,h=canvas.clientHeight,dpr=clamp(devicePixelRatio,1.5,2);
        if (!w || !h) return;
        if (canvas.width!==Math.round(w*dpr)) canvas.width=Math.round(w*dpr);
        if (canvas.height!==Math.round(h*dpr)) canvas.height=Math.round(h*dpr);
        gl.viewport(0,0,canvas.width,canvas.height);
        gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);
        const room=mode==='room', route=name===rest;
        // Сначала получаем положение таза из фактической матрицы скелета.
        for (const c of channels.values()) c.out.set(c.raw);
        pose(clips.get(name),t,look.headphones,false,overlay);
        gl.uniform2f(u.anchor,0,0);
        const cam=room?desktop(w,h,dt):{cx:w/2,cy:h/2,center:portrait?-.044:-.61,
            px:zoom*(portrait?Math.min(h,w*1.16)/.52:Math.min(h/2.05,w/1.42))};
        $('#dockEdge').hidden=room || !route;
        if (route && !room) {
            const f=clamp((t-6.4)/4.2,0,1), a=f*f*(3-2*f);
            cam.px=zoom*Math.min(h/(2.09-a*.71),w/(1.48+.68*a));
            cam.center=-.635-.636*a;
            const x=hips.world[12]+.09*a;
            gl.uniform2f(u.anchor,x,hips.world[14]);
            box($('#dockEdge'),cam.cx+(2.21-x)*cam.px*Math.cos(yaw*Math.PI/180)-1.6*cam.px,
                cam.cy+(1.555+cam.center)*cam.px,3.2*cam.px,.13*cam.px);
        }
        $('#shadow').hidden=room || portrait || route;
        $('#ledge').hidden=!cam || name!=='Edge.Lean' || portrait || room;
        $('#desk').hidden=!room;
        $('#caption').hidden=room || !expression?.speaking || !$('#caption').textContent;
        $('#readout').textContent=route?names[name]:mode==='library'?name:labels[expression?.state]+'  ·  '+names[name];
        $('#seek').value=1+Math.round(t*30);
        $('#count').textContent=$('#seek').value+' / '+$('#seek').max;
        if (!cam) return;
        const {px,cx,cy,center}=cam;
        if (!room) {
            box($('#shadow'),cx-.28*px,cy+px*(1.54+center),.56*px,.042*px);
            box($('#ledge'),cx-.39*px,cy+px*(.51+center),.78*px,7);
        }
        const matrix=new DOMMatrix().rotateAxisAngle(0,1,0,-yaw);
        gl.uniformMatrix4fv(u.rotation,false,matrix.toFloat32Array());
        gl.uniform1f(u.center,center);
        gl.uniform2f(u.scale,2*px/w,2*px/h);
        gl.uniform2f(u.pan,2*cx/w-1,1-2*cy/h);
        if (cam.clip!=null) {
            const bottom=Math.round((h-cam.clip)*dpr);
            gl.enable(gl.SCISSOR_TEST);
            gl.scissor(0,bottom,canvas.width,canvas.height-bottom);
        }
        gl.uniform1f(u.outline,0);
        draw(opaque,false);
        gl.enable(gl.CULL_FACE);
        gl.uniform1f(u.outline,clamp(1/px,.00065,.0022));
        draw(contours,true);
        gl.disable(gl.CULL_FACE);
        gl.uniform1f(u.outline,0);
        gl.depthMask(false);
        gl.enable(gl.BLEND);
        draw(transparent,false);
        gl.disable(gl.BLEND);
        gl.depthMask(true);
        if (cam.clip!=null) gl.disable(gl.SCISSOR_TEST);
    }
    function wardrobe() {
        options.outfit=$('#outfit').value;
        options.hour=external?.hour??Number($('#time').value.split(':')[0]);
        look=NaomiWardrobe.resolve(options);
        tint=NaomiWardrobe.accentScale(look.accent);
        $('#dress').textContent=NaomiWardrobe.requestedOutfit(options)==='home'?
            'Пока идёт выбор домашнего комплекта, остаётся Eclipse.':'Eclipse';
        for (const b of $('#extras').children) pressed(b,look[b.value]);
        for (const b of $('#colors').children) pressed(b,b.value===look.accent);
        dirty=true;
    }
    function tick(ms) {
        now+=ms;
        if (name===rest) {
            t=Math.min(t+ms/1000,clips.get(name).duration);
            if (t===clips.get(name).duration) play(false);
        } else if (mode==='library') t=(t+ms/1000)%clips.get(name).duration;
        else {
            const inputs=external || {hour:demoLean?12:options.hour,music:mode==='live' && $('#music').checked,cursorNear:near && !demoLean,
                emptyDesktop:mode==='room'?!$('#windows').checked:$('#empty').checked,
                busy:!!drag,petting:now<strokeEnd,inactiveMs:demoLean?55000:now-away,
                atEdge:mode==='room' && actor?.support==='window' && !actor.moving,forceState:mode==='live'?$('#state').value:''};
            const masked=!!chat && !NaomiDialogue.allowed(chat);
            const reaction=masked?'Idle':expression?.speaking?'Responding':chat?.reaction||inputs.reaction;
            result=behavior.update({...inputs,reaction},now);
            expression=face.update({state:result.state,gazeX:near?gazeX:0,gazeZ:near?gazeZ:0,
                ...(chat?{chat}:{}),masked},now);
            if (demoLean && result.clip!=='Edge.Lean') {demoLean=false;away=now}
            if (name!==result.clip) change(result.clip,result.blendMs);
            t=result.elapsedMs%durationsMs[name]/1000;
        }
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
        if (v && name===rest && t===clips.get(name).duration) t=0;
        playing=v;
        $('#play').textContent=v?'Пауза':'Пуск';
        last=undefined;
    }
    function camera(angle,close) {
        yaw=angle; portrait=close && mode!=='room';
        for (const b of $('#angles').children) pressed(b,(angle-Number(b.value))%360===0);
        pressed($('#portrait'),portrait);
        dirty=true;
    }
    function switchMode(next) {
        if (mode!==next) {
            face.cancel();
            chat=external=geometry=null;
            $('#caption').textContent='';
            result=expression=actor=null;
            demoLean=false;
            resetTime(next==='live'?Number($('#idleTime').value):0);
            change('Standing.Idle',360);
        }
        mode=next;
        for (const b of $('#modes').children) {
            pressed(b,mode===b.value);
            $('#'+b.value).hidden=mode!==b.value;
        }
        $('#seek').disabled=mode!=='library';
        $('#portrait').disabled=mode==='room';
        if (mode==='room' || name===rest) camera(0,false);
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
        const b=button('#actions',key,label,()=>{if(key===rest)camera(0,false);change(key,playing?380:0);play(true)});
        b.dataset.no=String($('#actions').children.length).padStart(2,'0');
    }
    for (const [key,label] of Object.entries(labels)) $('#state').add(new Option(label,key));
    for (const [key,label] of Object.entries({ears:'Ушки',clips:'Заколки',headphones:'Наушники'}))
        button('#extras',key,label,()=>{options[key]=!options[key];wardrobe()});
    for (const [v,label] of Object.entries({'#d592e2':'Сирень','#ffa6b9':'Роза','#97ded1':'Мята','#92bfff':'Небо','#ffd68d':'Мёд'})) {
        const b=button('#colors',v,'',()=>{options.accent=v;wardrobe()});
        b.setAttribute('aria-label',label); b.title=label; b.style.setProperty('--swatch',v);
    }
    for (const b of $('#modes').children) b.onclick=()=>switchMode(b.value);
    for (const b of $('#angles').children) b.onclick=()=>camera(Number(b.value),portrait);
    $('#portrait').onclick=()=>{zoom=1;camera(yaw,!portrait)};
    $('#reset').onclick=()=>{zoom=1;camera(0,false)};
    $('#outfit').onchange=$('#time').oninput=wardrobe;
    $('#play').onclick=()=>play(!playing);
    $('#seek').oninput=()=>{play(false);change(name,0,(Number($('#seek').value)-1)/30)};
    $('#rest').onclick=()=>{
        if (name===rest) {resetTime(0);change('Standing.Idle',0);return}
        if (!geometry) {
            $('#windows').checked=false;
            $('#dock').checked=true;
            $('#full').checked=false;
        }
        expression=result=null;
        camera(0,false);change(rest,320);play(true);
    };
    $('#lean').onclick=()=>{resetTime(55);demoLean=true};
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
        el.addEventListener('input',()=>{dirty=true;if (name!==rest) play(true)});
    canvas.onpointerdown=e=>{drag={x:e.clientX,yaw};canvas.setPointerCapture(e.pointerId)};
    canvas.onpointerup=canvas.onpointercancel=()=>{drag=null};
    canvas.onpointerleave=()=>{near=false};
    canvas.onpointermove=e=>{
        away=now;
        if (mode==='live') $('#idleTime').value='0';
        near=true;
        gazeX=clamp(2*e.offsetX/canvas.clientWidth-1,-1,1);
        gazeZ=clamp((portrait ? .4 : .17)-e.offsetY/canvas.clientHeight,-1,1);
        if (drag && mode!=='room') camera(drag.yaw+(e.clientX-drag.x)*.55,portrait);
    };
    canvas.onwheel=e=>{
        if (mode==='room') return;
        e.preventDefault();zoom=clamp(zoom*Math.exp(-e.deltaY*.001),.65,2.7);dirty=true;
    };
    new ResizeObserver(()=>{dirty=true}).observe(canvas);
    change(name,0);camera(0,false);wardrobe();
    window.studio={
        seek(key,seconds,angle=0,close=false) {
            if (mode!=='library') switchMode('library');
            play(false);zoom=1;camera(angle,close);
            change(key,0,clamp(seconds,0,clips.get(key).duration));render();
        },
        snapshot:()=>({mode,name,t,now,look,actor,result,expression,channels:targets.length,
            durationsMs,playing,error:gl.getError()}),
        shell(signals,snapshot=null) {
            const next=snapshot?'room':'live';
            if (mode!==next) switchMode(next);
            geometry=snapshot;external=NaomiBehavior.fromShell(signals);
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
