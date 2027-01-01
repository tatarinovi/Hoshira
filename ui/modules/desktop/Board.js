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
