#version 440
layout(location=0) in vec2 uv;
layout(location=1) in vec2 nextUV;
layout(location=2) in vec2 rest;
layout(location=3) in vec2 limb;
layout(location=4) in float pocket;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 sector;
    vec4 motion;
    vec4 idle;
    float blink;
    float depth;
    float overlap;
    vec4 support;
    vec4 anchor;
    vec4 stride;
    vec4 response;
    vec4 joints;
    vec4 gesture;
};
layout(binding=1) uniform sampler2D source;
vec4 lid(vec2 pos,float phase,float lod){
    if(phase==0.)return textureLod(source,pos,lod);
    return textureLod(source,pos+vec2(0.,(1040.-116.+40.*(phase-1.))/sector.y),lod);
}
vec4 pigment(vec2 pos,float lod){
    // При опоре зрачок следует за головой с малой амплитудой.
    // Уголки глаза и веки остаются на исходной проекции.
    if(support.x!=0. && sector.y==1624. && sector.x==0. && blink<1.){
        float x=(rest.x-210.)*support.x;
        float iris=1.-smoothstep(3.,8.,abs(x-46.));
        float lidMask=smoothstep(129.,135.,rest.y)*(1.-smoothstep(141.,146.,rest.y));
        pos.y-=clamp(16.*response.x,-1.6,1.6)*iris*lidMask*(1.-blink)*support.z/sector.y;
    }
    float y=pos.y*sector.y;
    if(blink>0. && sector.y==1624. && y>120. && y<152.){
        float phase=6.*blink;
        return mix(lid(pos,floor(phase),lod),lid(pos,ceil(phase),lod),fract(phase));
    }
    return textureLod(source,pos,lod);
}
// Each projected cup has two horizontal bounds. The far pair collapses
// towards the visible edge as it disappears behind the ribcage.
vec4 arcs(vec2 pos, out float valid){
    vec2 p=vec2((floor(pos.x*8.)*256.+13.5)/2048.,pos.y);
    vec3 a=textureLod(source,p,0.).rgb;
    valid=a.b;
    return vec4(a.rg,textureLod(source,p+vec2(1./2048.,0.),0.).rg)*255.;
}
float segment(float x,vec2 dst,vec2 src){
    return mix(src.x,src.y,clamp((x-dst.x)/max(.001,dst.y-dst.x),0.,1.));
}
float mapArc(float x, vec4 dst, vec4 src) {
    if(x<dst.x)return segment(x,vec2(0.,dst.x),vec2(0.,src.x));
    if(x<dst.y)return segment(x,dst.xy,src.xy);
    if(x<dst.z)return segment(x,dst.yz,src.yz);
    if(x<dst.w)return segment(x,dst.zw,src.zw);
    return segment(x,vec2(dst.w,224.),vec2(src.w,224.));
}
vec2 belt(vec2 pos){
    float bank=pos.y*2944.>=2432.?2432.:0.;
    return 420.+textureLod(source,vec2(pos.x,(bank+448.5)/2944.),0.).rg*255.;
}
float mapBelt(float y,vec2 dst,vec2 src) {
    if(y<dst.x)return segment(y,vec2(406.,dst.x),vec2(406.,src.x));
    if(y<dst.y)return segment(y,dst,src);
    return segment(y,vec2(dst.y,576.),vec2(src.y,576.));
}
void registerBase(inout vec2 a,inout vec2 b,float f){
    float x=mod(a.x*2048.,256.)-24.;
    float y=mod(a.y*2944.,2432.)+156.;
    if(y>250. && y<372.){
        float p,q;
        vec4 left=arcs(a,p), right=arcs(b,q);
        vec4 dst=mix(left,right,f);
        // The silhouette belongs to the mesh, including at the armpit.
        float weight=p*q*smoothstep(6.,25.,min(x,224.-x));
        a.x+=weight*(mapArc(x,dst,left)-x)/2048.;
        b.x+=weight*(mapArc(x,dst,right)-x)/2048.;
    }
    if(y>406. && y<576.){
        vec2 left=belt(a), right=belt(b);
        vec2 dst=mix(left,right,f);
        a.y+=(mapBelt(y,dst,left)-y)/2944.;
        b.y+=(mapBelt(y,dst,right)-y)/2944.;
    }
}
void main(){
    // Do not let a sharp turn of the outline select a mip level
    // spanning the next strip. Only screen scale changes the filter.
    float lod=clamp(log2(max(.001,abs(dFdy(uv.y))*sector.y)),0.,2.25);
    bool baseTorso=sector.y==2944. && sector.x==0.;
    if(baseTorso && rest.y>590.){fragColor=vec4(0.); return;}
    float f=fract(baseTorso?2.*motion.x:motion.x);
    vec2 u0=uv, u1=nextUV;
    if(baseTorso)registerBase(u0,u1,f);
    bool portrait=sector.y==1624. && sector.x==0.;
    if(portrait && abs(fract(uv.x*8.)-.53125)<.43){
        // The correspondence is indexed by the midpoint of the stroke.
        vec2 lookup=uv+vec2(0.,1400./sector.y);
        float delta=(textureLod(source,lookup,0.).r*255.-128.)/(12.*2048.);
        u0.x-=f*delta;
        u1.x+=(1.-f)*delta;
    }
    vec4 a=pigment(u0,lod);
    vec4 b=pigment(u1,lod);
    float center=.5;
    float radius=.39;
    float u=fract(uv.x*8.);
    float detail=smoothstep(.09,.34,length(a.rgb-b.rgb));
    if(baseTorso){
        // The new side of a creased edge becomes visible progressively
        // across the surface, while the low frequency shading stays soft.
        float crease=smoothstep(.085,.32,length(a.rgb-b.rgb));
        center+=crease*(u-.5)*.19;
        radius=mix(.47,.075,crease);
    }else if(sector.y>2000.){
        // Tangencies travel across the surface. Keep the changing
        // boundary of a fold narrower than its shading gradient.
        center+=.15*(u-.5)*2.;
        radius=mix(.34,.095,detail);
        if(sector.x==0. && rest.y>=410.){
            // A single seam travels along the mapped pocket, with a
            // softer transition across the adjacent plain fabric.
            float along=.5*(u+fract(nextUV.x*8.));
            center=.5+.21*(along-.5);
            radius=mix(.22,.065,smoothstep(.05,.24,length(a.rgb-b.rgb)));
        }
        if(sector.x==0. && rest.y<410.){
            center=.50+.14*(u-.5)+.042*sin(.018*rest.y);
            radius=mix(.25,.065,smoothstep(.06,.28,length(a.rgb-b.rgb)));
        }
    }
    float t=smoothstep(center-radius,center+radius,f);
    float back=min(motion.x,8.-motion.x);
    float side=motion.x<4.?1.:-1.;
    if(portrait){
        // The far eye is occluded at the temple first, then the cheek
        // disappears behind the bob. The mirrored chart winds backwards.
        float x=(rest.x-210.)*side;
        float arc=floor(back);
        float edge=arc==2.?.0085*(x-25.)+.025:
            arc==1.?.69-.001*x:.56+.001*x;
        float range=mix(.31,.085,detail);
        // Когда голова поворачивается отдельно от корпуса, видимый
        // глаз остаётся на сетке лица, дальний раньше уходит за чёлку.
        if(support.x!=0. && arc==1.){
            edge=.61-.0026*x;
            range=mix(.36,.17,detail);
        }
        if(arc==2.)range=mix(.18,.032,detail);
        edge=clamp(edge,range,1.-range);
        float hide=smoothstep(edge-range,edge+range,fract(back));
        t=f==0.?0.:(motion.x<4.?hide:1.-hide);
    }
    float fade=1.-smoothstep(-.7,.7,pocket);
    if(depth<1.){
        // The arm crosses the coat along a moving line of occlusion,
        // without fading the whole cuff through the torso.
        float facing=rest.x<210.?u:1.-u;
        fade=smoothstep(facing-.055,facing+.055,depth*1.16-.08);
    }
    if(sector.y==1624. && (sector.x==592. || sector.x==688.)){
        float distance=sin(motion.x*.785398)*(sector.x==592.?1.:-1.);
        fade=smoothstep(-.73,-.36,distance);
    }
    vec4 ink=mix(a,b,t);
    if(gesture.x>0.){
        float x=(u-.53125)*(48./.875);
        float y=rest.y;
        float shape=smoothstep(0.,.28,gesture.x);
        bool upper=gesture.y==1.;
        float along=clamp((y-368.)/128.,0.,1.);
        float radius=upper ? 18. : 18.+1.9*sin(along*4.4)-2.9*along;
        // При развороте ладони ребром сужаем запястье на той же
        // фазе, что и рисунок пальцев в TurnMesh.
        float roll=smoothstep(.28,.48,gesture.x)*(1.-smoothstep(.52,.74,gesture.x));
        if(!upper)radius-=3.5*roll*smoothstep(.72,1.,along);
        float extension=upper?max(0.,y-368.):min(0.,y-368.);
        float d=length(vec2(x,extension))-radius;
        float coverage=1.-smoothstep(-.7,.7,d);
        float zone=upper?smoothstep(309.,356.,y):1.;
        if(!upper){
            if(gesture.x<.5)zone*=1.-smoothstep(487.,498.,y);
            else {
                if(y>=496.)d=length(vec2(x,y-496.))-radius;
                coverage=1.-smoothstep(-.7,.7,d);
            }
        }
        float shade=smoothstep(.25,1.,abs(x)/radius);
        vec3 skin=mix(vec3(1.,.843,.768),vec3(.95,.739,.651),shade*.64);
        skin=mix(skin,ink.rgb,.63*smoothstep(.96,1.,ink.a)*(1.-shade));
        // Do not draw a circular outline where the two bones meet.
        vec2 shoulder=vec2(210.+79.*gesture.z*cos(motion.x*.785398),242.);
        vec2 adjacent=(upper?joints.zw:shoulder)-joints.xy;
        vec2 delta=limb-joints.xy;
        float seamInk=dot(delta,adjacent)/max(1.,length(adjacent));
        float outline=1.-smoothstep(0.,13.,seamInk)*(1.-smoothstep(18.,40.,length(delta)));
        if(!upper && gesture.x>=.5 && y>470.){
            // Стык запястья закрывается со стороны ладони. Сохраняем
            // контур выступающей части при повороте кисти поперёк руки.
            vec2 hand=vec2(-gesture.z*sin(gesture.w),cos(gesture.w));
            vec2 wrist=limb-joints.zw;
            float across=abs(dot(wrist,vec2(hand.y,-hand.x)));
            outline*=1.-smoothstep(-3.,2.,dot(wrist,hand))*(1.-smoothstep(9.,14.,across));
        }
        vec3 edge=mix(skin,vec3(.485,.248,.222),outline*.92*smoothstep(-1.65,-.35,d));
        float seam=upper?1.-smoothstep(368.,374.,y):smoothstep(362.,368.,y);
        ink=mix(ink*seam,vec4(edge,1.)*coverage,zone*shape);
    }
    // Keep the fine locks legible midway between projections. Only
    // enhance horizontal contrast within opaque violet hair, never
    // the eyelids, cheek or translucent outer edge.
    if(portrait && ink.a>.97 && ink.r<.69 && ink.b>ink.g){
        vec2 offset=vec2(2.1/2048.,0.);
        vec4 lo=mix(textureLod(source,u0-offset,lod),textureLod(source,u1-offset,lod),t);
        vec4 hi=mix(textureLod(source,u0+offset,lod),textureLod(source,u1+offset,lod),t);
        float gain=2.6*t*(1.-t)*smoothstep(.8,1.,min(lo.a,hi.a));
        ink.rgb+=gain*clamp(ink.rgb-.5*(lo.rgb+hi.rgb),vec3(-.09),vec3(.07));
    }
    if(support.x!=0.){
        if(sector.y>2000. && sector.x==(support.x>0.?1904.:1376.))
            ink.rgb*=1.-.11*support.y;
        if(sector.y==1624. && sector.x==0. && response.w>0.){
            vec2 cheek=vec2((rest.x-210.)*support.x-34.,rest.y-153.)/vec2(17.,8.);
            ink.rgb=mix(ink.rgb,vec3(1.,.36,.42)*ink.a,.36*response.w*exp(-dot(cheek,cheek)));
        }
    }
    float coverage=smoothstep(.29,.71,ink.a);
    float alpha=mix(ink.a,coverage,smoothstep(0.,.26,min(t,1.-t)));
    fragColor=ink*(qt_Opacity*fade*alpha/max(ink.a,.001));
}
