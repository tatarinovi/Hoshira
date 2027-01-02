// Coordinates are fractions of the travel left after subtracting the card.
function clamp(value,low,high) { return Math.max(low,Math.min(high,value)); }
function position(ratio,space) { return Math.round(ratio*space/1000); }
// Adapted from Trendorin/yami v4.0.1 shell/src/widgets.rs snap_axis / snap.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
// Work in logical coordinates until the final conversion to Hoshira's per-mille positions.
function alignAxis(pos, size, extent, guides, free, resize) {
    if (free) return {pos, guide:-1};
    let best = 13, target = pos, guide = -1;
    function offer(candidate, line) {
        const distance = Math.abs(candidate - pos);
        if (distance > 12 || distance >= best || candidate < 0 || candidate + size > extent) return;
        best = distance;
        target = candidate;
        guide = line;
    }
    // Resize passes the moving edge as a point. Its opposite edge stays fixed.
    const center = extent / 2;
    offer(0,0);
    offer(extent-size,extent);
    offer(center-size/2,center);
    offer(center,center);
    offer(center-size,center);
    for (const line of guides) {
        offer(line,line);
        offer(line-size,line);
    }
    if (guide < 0 && !resize) target = Math.round(pos/12)*12;
    return {pos:target,guide};
}
function snap(value,space) {
    return space <= 0 ? 0 : clamp(Math.round(value*1000/space),0,1000);
}
function make(kind,count,opacity) {
    if (kind==="scene") return {kind:kind,x:500,y:500,width:680,height:220,opacity:opacity,text:""};
    if (kind==="visualizer") return {kind:kind,visualizer_style:"curtain",x:500,y:1000,width:640,height:360,
        opacity:0,text:"",full_width:true};
    return {kind:kind,x:clamp(100+(count%4)*245,0,1000),y:clamp(120+(Math.floor(count/4)%4)*230,0,1000),
            width:kind==="music"?310:260,height:kind==="note"?206:158,opacity:opacity,text:""};
}
// Occupied edges are better insertion candidates than a fixed grid on narrow screens.
function place(card,items,width,height) {
    const w=width-card.width,h=height-card.height;
    const rects=items.filter(v=>!v.hidden && v.kind!=="visualizer").map(v=>{
        const left=position(v.x,width-v.width),top=position(v.y,height-v.height);
        return {left,top,right:left+v.width,bottom:top+v.height};
    });
    const xs=[0,w],ys=[0,h];
    for(const r of rects) {
        xs.push(r.right+16,r.left-card.width-16);
        ys.push(r.bottom+16,r.top-card.height-16);
    }
    for(const y of ys.sort((a,b)=>a-b)) for(const x of xs.sort((a,b)=>a-b)) {
        if(x<0 || y<0 || x>w || y>h)continue;
        if(rects.every(r=>x>r.right+8 || x+card.width<r.left-8 || y>r.bottom+8 || y+card.height<r.top-8)) {
            card.x=snap(x,w);card.y=snap(y,h);
            return card;
        }
    }
    return card;
}
function replaceOutput(layouts,output,items) {
    const next=Object.assign({},layouts ?? {});
    if(items.length) next[output]=items;
    else delete next[output];
    return next;
}

// Front to back. The sentinel is never serialized. Unplaced spectra keep
// their historical background position until the user orders the stack.
function behind(item) {
    return item.behind_object ?? (item.kind === "clock");
}
function layerOrder(items, layered) {
    const front = [], back = [], effects = [];
    for (let i=items.length-1; i>=0; --i) {
        const item = items[i];
        if (item.kind === "visualizer" && item.behind_object === undefined) effects.push(i);
        else if (layered && behind(item)) back.push(i);
        else front.push(i);
    }
    return layered ? front.concat(effects,[-1],back) : front.concat(effects);
}
function moveLayer(items, order, first, second) {
    const from = order.indexOf(first), to = order.indexOf(second);
    if (first < 0 || from < 0 || to < 0 || from === to) return null;
    const stack = order.slice();
    stack.splice(from,1);
    stack.splice(to,0,first);
    const divider = stack.indexOf(-1);
    const next = [];
    let selected = -1;
    for (let row=stack.length-1; row>=0; --row) {
        const index = stack[row];
        if (index === -1) continue;
        if (index === first) selected = next.length;
        const item = items[index];
        const back = divider < 0 ? behind(item) : row > divider;
        next.push(item.kind === "visualizer" || back !== behind(item)
            ? Object.assign({},item,{behind_object:back}) : item);
    }
    return {items:next,selected};
}

// Size families adapted from Trendorin/yami widgets.rs preset_size (MIT, see above).
// Apply once, using the same dimensions as a drag. Never store a second size mode.
function preset(card, size, width, height) {
    if (!card || card.locked) return null;
    const viz = card.kind === "visualizer";
    if (viz && ["frame","aura"].includes(card.visualizer_style)) return null;
    const family = card.kind === "music" && ["strip","poster"].includes(card.face) ? card.face : card.kind;
    const sets = {
        clock: [[260,112],[360,128],[540,190]],
        graph: [[220,112],[300,124],[440,180]],
        network: [[220,112],[300,124],[440,180]],
        poster: [[200,264],[260,324],[340,404]],
        strip: [[420,112],[560,112],[720,128]],
        music: [[340,124],[440,152],[560,196]],
        scene: [[460,148],[680,220],[920,300]],
        visualizer: [[280,112],[460,140],[760,220]],
        calendar: [[236,220],[280,252],[350,316]],
        weather: [[230,112],[300,150],[390,176]],
        bluetooth: [[230,112],[300,120],[380,164]],
        phone: [[230,112],[300,124],[380,150]]
    };
    const sizes = sets[family] ?? [[200,112],[300,140],[400,200]];
    const automatic = size === "auto";
    const [w,h] = sizes[automatic ? 1 : size];
    const scale = automatic ? clamp(Math.min(width/1888,height/936),0.8,1.45) : 1;
    const fit = Math.min(scale, width/w, height/h, viz || family === "scene" ? 16384 : 720/w);
    const patch = {height:Math.max(112,Math.round(h*fit))};
    if (!(viz && card.full_width)) patch.width=Math.max(family === "scene" ? 320 : 180,Math.round(w*fit));
    return patch;
}

// Adapted from Yami 4.0.1 wallobj.rs place and cutout.rs occlusion (MIT).
// Map a centre-cropped wallpaper thumbnail to the logical output. A summed
// area table keeps the search independent of source resolution and display DPI.
function coverage(data, cols, rows) {
    const stride = cols + 1;
    const sums = new Float32Array(stride * (rows+1));
    for (let y=0; y<rows; ++y) {
        let run=0;
        for (let x=0; x<cols; ++x) {
            run += data[(y*cols+x)*4+3]/255;
            sums[(y+1)*stride+x+1]=sums[y*stride+x+1]+run;
        }
    }
    return {cols,rows,stride,sums};
}

function suggest(card, items, width, height, map, marginX, marginY) {
    if (!map || !card || card.hidden || card.locked || card.kind === "visualizer") return null;
    const w=Math.min(card.width,width), h=Math.min(card.height,height);
    if (w<=0 || h<=0) return null;
    const {cols,rows,stride,sums}=map;
    const sx=cols/(width+2*marginX), sy=rows/(height+2*marginY);
    function area(x,y,r,b) {
        const l=clamp(Math.round((x+marginX)*sx),0,cols-1);
        const t=clamp(Math.round((y+marginY)*sy),0,rows-1);
        const right=clamp(Math.round((r+marginX)*sx),l+1,cols);
        const bottom=clamp(Math.round((b+marginY)*sy),t+1,rows);
        return (sums[bottom*stride+right]+sums[t*stride+l]
            -sums[t*stride+right]-sums[bottom*stride+l])/((right-l)*(bottom-t));
    }
    const blocked=items.filter(v=>v!==card && !v.hidden && v.kind!=="visualizer").map(v=>{
        const x=position(v.x,Math.max(0,width-v.width)), y=position(v.y,Math.max(0,height-v.height));
        return {x:x-w-10, y:y-h-10, right:x+v.width+10, bottom:y+v.height+10};
    });
    const depthClock=behind(card) && card.kind==="clock";
    let best=null, cost=Infinity;
    const nx=Math.max(1,Math.ceil((width-w)*sx)), ny=Math.max(1,Math.ceil((height-h)*sy));
    for (let j=0; j<=ny; ++j) for (let i=0; i<=nx; ++i) {
        const x=Math.round((width-w)*i/nx), y=Math.round((height-h)*j/ny);
        if (blocked.some(r=>x>r.x && x<r.right && y>r.y && y<r.bottom)) continue;
        const top=area(x,y,x+w,y+h*.65), base=area(x,y+h*.65,x+w,y+h);
        let score=top*5 + (depthClock ? Math.abs(base-.24) : base) + j/ny*.09 + Math.abs(i/nx-.5)*(depthClock ? .32 : .06);
        if (score>=cost) continue;
        if (behind(card)) {
            // Avoid hiding one digit or an entire control even with low total coverage.
            let worst=0;
            for (let k=0;k<6;++k) worst=Math.max(worst,area(x+w*k/6,y,x+w*(k+1)/6,y+h));
            if (worst>(depthClock ? .40 : .15)) continue;
            score+=Math.max(0,worst-.20)*3;
        }
        if (score<cost) {
            best={x:snap(x,width-w),y:snap(y,height-h)};
            cost=score;
        }
    }
    return best;
}

function liquidPlate(w) {
    return !!w && !w.hidden && w.plate_tone !== "clear" && w.plate_tone !== "solid"
        && (w.material_background ?? (w.opacity > 0 || w.plate_tone === "tint"));
}
