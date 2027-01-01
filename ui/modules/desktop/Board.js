// Coordinates are fractions of the travel left after subtracting the card.
function clamp(value,low,high) { return Math.max(low,Math.min(high,value)); }
function position(ratio,space) { return Math.round(ratio*space/1000); }
function snap(value,space,free) {
    if(space<=0) return 0;
    if(!free && Math.abs(value-space/2)<10) return 500;
    const px=free ? value : Math.abs(value-space)<10 ? space : Math.round(value/12)*12;
    return clamp(Math.round(px*1000/space),0,1000);
}
function make(kind,count,opacity) {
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
            card.x=snap(x,w,true);card.y=snap(y,h,true);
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
