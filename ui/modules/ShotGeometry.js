// Logical coordinates, relative to the selected area. A stroke stores absolute
// sample positions and an immutable bounding box, so edits can share history.
function clamp(x, lo, hi) { return Math.min(Math.max(x, lo), Math.max(lo, hi)); }

function radius(mark) { return 10 + mark.weight; }

function box(m) {
    if (m.tool === "number") {
        const r = radius(m);
        return {x:m.x-r,y:m.y-r,w:2*r,h:2*r};
    }
    if (m.tool === "text") {
        const factor = (16 + 2*m.weight) / m.size;
        return {x:m.x,y:m.y,w:m.w*factor,h:m.h*factor};
    }
    return {x:Math.min(m.x,m.ex),y:Math.min(m.y,m.ey),w:Math.abs(m.ex-m.x),h:Math.abs(m.ey-m.y)};
}

function handles(mark) {
    if (mark.tool === "arrow") return [[mark.x,mark.y],[mark.ex,mark.ey]];
    if (mark.tool === "text" || mark.tool === "number") return [];
    const b = box(mark);
    return [[b.x,b.y],[b.x+b.w,b.y],[b.x+b.w,b.y+b.h],[b.x,b.y+b.h]];
}

function nearSegment(x,y,a,b,c,d,limit) {
    const dx = c-a, dy = d-b;
    const t = clamp(((x-a)*dx+(y-b)*dy)/(dx*dx+dy*dy || 1),0,1);
    return Math.hypot(x-a-dx*t,y-b-dy*t) <= limit;
}

function hit(m,x,y) {
    const b = box(m), pad = 5+m.weight/2;
    if (x<b.x-pad || y<b.y-pad || x>b.x+b.w+pad || y>b.y+b.h+pad) return false;
    if (m.tool === "arrow") return nearSegment(x,y,m.x,m.y,m.ex,m.ey,pad);
    if (m.tool === "pen") {
        const p = m.points;
        for (let i=2;i<p.length;i+=2)
            if (nearSegment(x,y,p[i-2],p[i-1],p[i],p[i+1],pad)) return true;
        return false;
    }
    return true;
}

function pick(marks,x,y) {
    for (let i=marks.length-1;i>=0;--i) if (hit(marks[i],x,y)) return i;
    return -1;
}

function move(mark,dx,dy,w,h) {
    const b = box(mark);
    dx=clamp(dx,-b.x,w-b.x-b.w);
    dy=clamp(dy,-b.y,h-b.y-b.h);
    const m=Object.assign({},mark,{x:mark.x+dx,y:mark.y+dy});
    if (mark.ex!==undefined) { m.ex+=dx; m.ey+=dy; }
    if (mark.points) m.points=mark.points.map((v,i)=>v+(i%2?dy:dx));
    return m;
}

function resize(mark,handle,x,y) {
    if (mark.tool==="arrow") {
        const m=Object.assign({},mark,handle===0?{x,y}:{ex:x,ey:y});
        return Math.hypot(m.ex-m.x,m.ey-m.y)>3 ? m : mark;
    }
    const opposite=handles(mark)[(handle+2)%4];
    const left=Math.min(x,opposite[0]), top=Math.min(y,opposite[1]);
    const right=Math.max(x,opposite[0]), bottom=Math.max(y,opposite[1]);
    if (mark.tool!=="pen" && (right-left<3 || bottom-top<3)) return mark;
    const m=Object.assign({},mark,{x:left,y:top,ex:right,ey:bottom});
    if (mark.points) {
        const b=box(mark);
        if (!b.w) m.x=m.ex=opposite[0];
        if (!b.h) m.y=m.ey=opposite[1];
        m.points=mark.points.map((v,i)=>i%2
            ? m.y+(v-b.y)*(m.ey-m.y)/(b.h||1)
            : m.x+(v-b.x)*(m.ex-m.x)/(b.w||1));
    }
    return m;
}
