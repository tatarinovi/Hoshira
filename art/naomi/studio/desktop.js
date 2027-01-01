// Сигналы приходят из QML. На странице нет доступа к настройкам или IPC.
// Общая шкала надевания и снятия для выбора гардероба и музыки.
// Ручное снятие во время песни действует до следующего запуска музыки.
function desktopHeadset(durationsMs) {
    const motion = NaomiHeadset.create(durationsMs);
    let selected, dismissed = false;
    function update({headphones, music, animate = true}, now, interrupted) {
        const initial = selected === undefined && headphones === true;
        if (!music) dismissed = false;
        else if (selected === true && headphones === false) dismissed = true;
        selected = headphones;
        const wear = !!(selected || (music && !dismissed));
        if (initial || !animate) {
            // Первое состояние из QML и режим без анимации сразу показывают
            // конечную позу. У автомата нет незавершённого жеста при возврате.
            motion.reset();
            if (wear) motion.update({music: true}, now - durationsMs["Headset.On"]);
        }
        return motion.update({music: wear}, now, interrupted);
    }
    return {update, get visible() { return motion.visible; }};
}

// Фильтруем цвет вместе с альфа-каналом до передачи прозрачного слоя Qt.
// Каждое уменьшение вдвое усредняет ровно четыре соседних пикселя.
function desktopAA(gl) {
    let width, height, passes = [];
    const limit = gl.getParameter(gl.MAX_RENDERBUFFER_SIZE);
    function resize(w, h) {
        for (const p of passes) {
            gl.deleteFramebuffer(p.buffer);
            for (const layer of p.layers) gl.deleteRenderbuffer(layer);
        }
        passes = [];
        width = w;
        height = h;
        let scale = w*h <= 160000 ? 4 : 2;
        while (scale*Math.max(w,h) > limit || scale*scale*w*h > 3000000) scale /= 2;
        for (; scale >= 2; scale /= 2) {
            const p = {buffer: gl.createFramebuffer(), layers: [], w:w*scale, h:h*scale};
            gl.bindFramebuffer(gl.FRAMEBUFFER, p.buffer);
            function attach(slot, format) {
                const layer = gl.createRenderbuffer();
                p.layers.push(layer);
                gl.bindRenderbuffer(gl.RENDERBUFFER, layer);
                gl.renderbufferStorage(gl.RENDERBUFFER, format, p.w, p.h);
                gl.framebufferRenderbuffer(gl.FRAMEBUFFER, slot, gl.RENDERBUFFER, layer);
            }
            attach(gl.COLOR_ATTACHMENT0, gl.RGBA8);
            if (!passes.length) attach(gl.DEPTH_ATTACHMENT, gl.DEPTH_COMPONENT24);
            passes.push(p);
        }
        gl.bindRenderbuffer(gl.RENDERBUFFER, null);
    }
    return {
        begin(w,h) {
            if (width !== w || height !== h) resize(w,h);
            const first = passes[0];
            gl.bindFramebuffer(gl.FRAMEBUFFER, first?.buffer ?? null);
            gl.viewport(0,0,first?.w ?? w,first?.h ?? h);
            return first ?? {w,h};
        },
        finish() {
            passes.forEach(({buffer,w,h}, i) => {
                gl.bindFramebuffer(gl.READ_FRAMEBUFFER, buffer);
                gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, passes[i+1]?.buffer ?? null);
                gl.blitFramebuffer(0,0,w,h,0,0,w/2,h/2,gl.COLOR_BUFFER_BIT,gl.LINEAR);
            });
            gl.bindFramebuffer(gl.FRAMEBUFFER,null);
        }
    };
}

// Поворот вокруг общей точки кистей в проекции. Высота захвата
// относительно центра модели совпадает с .23 - (-.59) для всех подошв.
function desktopPose(gl, u, inputs, sx, sy) {
    const yaw = Number.isFinite(inputs.turn) ? inputs.turn * Math.PI / 180 : 0;
    const roll = inputs.animate && Number.isFinite(inputs.swing)
        ? Math.max(-1, Math.min(1, inputs.swing)) * .11 : 0;
    const c = Math.cos(yaw), s = Math.sin(yaw), a = Math.cos(roll), b = Math.sin(roll);
    gl.uniformMatrix4fv(u.rotation, false, [a*c,b*c,s,0, -b,a,0,0, -a*s,-b*s,c,0, 0,0,0,1]);
    const wall = inputs.trip?.wall;
    const travel = wall ? wall.distance * wall.progress : 0;
    gl.uniform2f(u.pan, sx*(.82*b + travel), sy*(.82*(1-a) + .024*(inputs.touch || 0)));
}

async function startDesktop() {
    if (!gl) throw Error("Для Наоми нужен WebGL 2");
    const {draws, clips, pose, uniforms: u, states, file, bytes, length} = load("__WARDROBE__");
    const aa = desktopAA(gl);
    const barefoot = barefootSupport(states, file, compose, multiply);
    const root = states[file.nodes.findIndex(n => n.name === "Root")];
    const grip = naomiGrip(states, file, compose, multiply);
    const durationsMs = Object.fromEntries([...clips].map(([key, clip]) => [key, clip.duration * 1000]));
    const headset = desktopHeadset(durationsMs);
    const behavior = NaomiBehavior.create({durationsMs, headset});
    const face = NaomiDialogue.create();
    const available = [...new Set(draws.map(d => d.group))];
    const inputs = {profile: {outfit: "eclipse"}, visible: true, animate: true};
    const white = [1, 1, 1];
    const opaque = draws.filter(d => !d.blend), translucent = draws.filter(d => d.blend);
    const contours = opaque.filter(d => d.lit && !/Lid/.test(d.name));
    const channels = new Map(), targets = [];
    let loaded = false, wasAway = false, heading = 0, releaseYaw = 0, releasedAt = 0;
    let now = 0, last, request, start = 0, name, look, tint, hour, active = 0;

    function track(out, rotation = false) {
        if (!channels.has(out)) channels.set(out, {out, rotation, raw: out.slice(), source: out.slice()});
    }
    for (const clip of clips.values()) for (const c of clip.channels) track(c.out, c.rotation);
    file.nodes.forEach((node, i) => {
        file.meshes[node.mesh]?.extras?.targetNames?.forEach((key, k) => {
            if (NaomiDialogue.weight(node.name, key, {}) === null) return;
            const out = states[i].weights;
            track(out);
            targets.push({out, k, mesh: node.name, key});
        });
    });

    function dress() {
        hour = inputs.hour ?? new Date().getHours();
        look = NaomiWardrobe.resolve({...inputs.profile, hour, wallpaperAccent: inputs.wallpaperAccent}, available);
        tint = NaomiWardrobe.accentScale(look.accent);
    }

    function animate(dt, sole) {
        const trip = inputs.animate && inputs.trip;
        // Во время маршрута не запускаем второй жест и не тратим время
        // анимации наушников, пока руки заняты опорой.
        if (trip && !wasAway)
            behavior.update({busy:true, headphones: inputs.profile.headphones, music:inputs.music}, now);
        if (wasAway && !trip) {
            releaseYaw = heading;
            releasedAt = active = now;
        }
        wasAway = !!trip;
        heading = trip?.yaw ?? (inputs.animate ? releaseYaw * (1 - clamp((now-releasedAt)/450,0,1)) : 0);
        const touch = inputs.animate && !inputs.busy && !inputs.speaking && !inputs.thinking ? inputs.touch : 0;
        const result = trip || behavior.update({
            forceState: touch ? "listening" : undefined,
            hour, reaction: inputs.speaking ? "Responding" : inputs.thinking ? "Thinking" : inputs.reaction,
            music: !!inputs.music, petting: !!inputs.pet, animate: inputs.animate,
            headphones: inputs.profile.headphones,
            busy: !!inputs.busy || (!!inputs.interaction && !inputs.speaking && !inputs.thinking),
            cursorNear: !!inputs.cursorNear, hairGesture: clips.has("Idle.Lock"),
            inactiveMs: inputs.inactiveMs ?? now - active, emptyDesktop: !!inputs.emptyDesktop
        }, now);
        if (name !== result.clip) {
            for (const c of channels.values()) c.source.set(c.out);
            name = result.clip;
            start = now;
        }
        const expression = face.update({state: result.state, gazeX: inputs.gazeX, gazeZ: -inputs.gazeY}, now);
        if (touch) {
            expression.controls["Face.Content"] = .6 * touch;
            expression.controls["Face.SoftSmile"] = .26 + .34 * touch;
        }
        // Оболочка передаёт только признак речи, без текста переписки.
        if (inputs.speaking) expression.controls["Jaw.Open"] = .24 + .16*Math.sin(now*.028) + .08*Math.sin(now*.051);
        const phone = NaomiHeadset.handles(name);
        const elapsed = trip ? Math.min(result.elapsedMs, durationsMs[name]) : result.elapsedMs % durationsMs[name];
        const press = phone ? clamp((NaomiHeadset.position(name, elapsed, durationsMs) - 2900)/600, 0, 1)
            : Number(headset.visible);
        for (const c of channels.values()) c.out.set(c.raw);
        let drop = 0;
        pose(clips.get(name), elapsed/1000, press, false, () => {
            // Смешиваем с последним показанным кадром, не изменяя ключи клипа.
            for (const c of channels.values()) c.raw.set(c.out);
            // Перенос слоя уже учёл перемещение корня по дорожке.
            if (trip) root.translation[0] -= trip.anchor ?? 0;
            if (!trip && !phone && !["Idle.Lock", "Petting", "Yawn", "Bored", "Stretch", "Turn.90"].includes(name)) {
                for (const {out, k, mesh, key} of targets)
                    out[k] = NaomiDialogue.weight(mesh, key, expression.controls);
            }
            const blend = !trip && now - releasedAt < 650 && releasedAt > 0
                ? Math.max(320, result.blendMs) : result.blendMs;
            if (inputs.animate && now - start < blend) {
                const t = (now - start)/blend, f = t*t*(3-2*t);
                for (const {out, source, rotation} of channels.values()) {
                    const flip = rotation && out.reduce((v, q, i) => v + q*source[i], 0) < 0 ? -1 : 1;
                    for (let i = 0; i < out.length; ++i) out[i] = (1-f)*source[i] + flip*f*out[i];
                    if (rotation) {
                        const n = Math.hypot(...out);
                        for (let i = 0; i < 4; ++i) out[i] /= n;
                    }
                }
            }
            grip.overlay();
        }, () => {
            if (name === "Edge.Back") drop = barefoot.wallStep(elapsed * .03, trip.wall, heading);
            if (name === "Dock.Rest" && look.outfit === "afterglow") barefoot.adjust(elapsed * .03);
            const hold = inputs.grip && inputs.animate;
            // Та же точка в проекции, что gripHeight у CarryGesture.
            grip.adjust(hold ? 0 : null, hold ? .23 + sole : null, dt);
        });
        return name === "Dock.Breathe" ? 0 : name === "Dock.Rest" ? sole * barefoot.landing(elapsed * .03) : sole + drop;
    }

    function draw(list, outline = false) {
        for (const d of list) {
            if (d.group in NaomiWardrobe.outfits && d.group !== look.outfit) continue;
            if (d.group === "headphones" ? !headset.visible
                : d.group in NaomiWardrobe.accessories && !look[d.group]) continue;
            if (d.meta.accessory && inputs.profile.ornaments === false) continue;
            gl.uniform3fv(u.accent, d.group === "eclipse" || d.meta.accent ? tint : white);
            gl.uniform1i(u.recolor, d.group !== "nova" && !!d.meta.accent);
            gl.uniform1i(u.knit, !!d.meta.knit);
            gl.uniform1i(u.skin, d.skin);
            gl.uniform1i(u.lit, d.lit);
            gl.uniform1f(u.retreat, outline ? (d.skin ? .006 : .001) : 0);
            gl.bindVertexArray(d.vao);
            gl.drawElements(gl.TRIANGLES, d.indices.count, d.indices.componentType, 0);
        }
    }

    function frame(stamp) {
        request = undefined;
        if (!inputs.visible || gl.isContextLost()) return;
        if (inputs.animate) request = requestAnimationFrame(frame);
        if (inputs.animate && last !== undefined && stamp-last < 1000/30 - 1) return;
        const w = canvas.clientWidth, h = canvas.clientHeight;
        if (!w || !h) return;
        const dt = Math.max(0, Math.min(100, stamp - (last ?? stamp)));
        if (inputs.animate) now += dt;
        last = inputs.animate ? stamp : undefined;
        if (hour !== (inputs.hour ?? new Date().getHours())) dress();
        const ratio = clamp(devicePixelRatio, 1, 2);
        if (canvas.width !== Math.round(w*ratio)) canvas.width = Math.round(w*ratio);
        if (canvas.height !== Math.round(h*ratio)) canvas.height = Math.round(h*ratio);
        const viewport = aa.begin(canvas.width, canvas.height);
        gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
        const px = Math.min(h/2.01, w/.98);
        const sole = look.outfit === "afterglow" ? .031 : look.outfit === "lunaria" ? .009 : 0;
        const ground = animate(dt/1000, sole);
        gl.uniform2f(u.anchor, 0, inputs.trip?.wall ? -.059 : 0);
        gl.uniform1f(u.center, -.59 + ground);
        gl.uniform2f(u.scale, 2*px/w, 2*px/h);
        desktopPose(gl, u, {...inputs, turn: (inputs.turn ?? 0) + heading}, 2*px/w, 2*px/h);
        gl.uniform1f(u.outline, 0);
        const cut = Math.round((inputs.trip?.cut ?? 0)*viewport.h);
        if (cut > 0) {
            gl.enable(gl.SCISSOR_TEST);
            gl.scissor(0,cut,viewport.w,viewport.h-cut);
        }
        draw(opaque);
        gl.enable(gl.CULL_FACE);
        gl.uniform1f(u.outline, clamp(1/px, .00065, .0022));
        draw(contours, true);
        gl.disable(gl.CULL_FACE);
        gl.uniform1f(u.outline, 0);
        gl.depthMask(false);
        gl.enable(gl.BLEND);
        draw(translucent);
        gl.disable(gl.BLEND);
        gl.depthMask(true);
        if (cut > 0) gl.disable(gl.SCISSOR_TEST);
        aa.finish();
        if (!window.naomiReady) {
            if (gl.getError() !== gl.NO_ERROR) throw Error("Ошибка первого кадра WebGL");
            window.naomiReady = true;
        }
    }

    function redraw() {
        if (loaded && inputs.visible && request === undefined) request = requestAnimationFrame(frame);
    }
    new ResizeObserver(redraw).observe(canvas);
    window.naomiUpdate = signals => {
        Object.assign(inputs, signals);
        inputs.profile ??= {outfit: "eclipse"};
        dress();
        if (inputs.trip || inputs.interaction || inputs.pet || inputs.speaking || inputs.cursorNear || inputs.busy) active = now;
        if (!inputs.visible) {
            cancelAnimationFrame(request);
            last = request = undefined;
            gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
        } else redraw();
    };
    canvas.addEventListener("webglcontextlost", event => {
        event.preventDefault();
        window.naomiReady = false;
    });
    canvas.addEventListener("webglcontextrestored", () => location.reload());
    gl.enable(gl.DEPTH_TEST);
    gl.cullFace(gl.FRONT);
    gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.uniformMatrix4fv(u.rotation, false, new DOMMatrix().toFloat32Array());
    for (const [i, key] of ["fabric", "relief"].entries()) {
        const view = file.bufferViews[file.images[i].bufferView];
        const off = 28 + length + view.byteOffset;
        const map = await createImageBitmap(new Blob([bytes.subarray(off, off+view.byteLength)], {type:"image/png"}),
            {colorSpaceConversion:"none"});
        gl.uniform1i(u[key], i);
        gl.activeTexture(gl.TEXTURE0 + i);
        gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
        gl.texImage2D(gl.TEXTURE_2D, 0, i ? gl.RGBA8 : gl.SRGB8_ALPHA8, gl.RGBA, gl.UNSIGNED_BYTE, map);
        gl.generateMipmap(gl.TEXTURE_2D);
        map.close();
    }
    dress();
    loaded = true;
    frame(performance.now());
}
if (typeof window !== "undefined") {
    window.naomiReady = false;
    startDesktop().catch(error => console.error(error));
}
