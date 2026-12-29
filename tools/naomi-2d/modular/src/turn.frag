#version 440
layout(location=0) in vec2 uv;
layout(location=1) in vec2 nextUV;
layout(location=2) in vec2 rest;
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
};
layout(binding=1) uniform sampler2D source;
vec4 lid(vec2 pos,float phase,float lod){
    if(phase==0.)return textureLod(source,pos,lod);
    return textureLod(source,pos+vec2(0.,(1040.-116.+40.*(phase-1.))/1400.),lod);
}
vec4 pigment(vec2 pos,float lod){
    float y=pos.y*sector.y;
    if(blink>0. && sector.y==1400. && y>120. && y<152.){
        float phase=6.*blink;
        return mix(lid(pos,floor(phase),lod),lid(pos,ceil(phase),lod),fract(phase));
    }
    return textureLod(source,pos,lod);
}
void main(){
    // Do not let a sharp turn of the outline select a mip level
    // spanning the next strip. Only screen scale changes the filter.
    float lod=clamp(log2(max(.001,abs(dFdy(uv.y))*sector.y)),0.,2.25);
    vec4 a=pigment(uv,lod);
    vec4 b=pigment(nextUV,lod);
    float f=fract(motion.x);
    float center=.5;
    float radius=.39;
    float u=fract(uv.x*8.);
    float detail=smoothstep(.09,.34,length(a.rgb-b.rgb));
    if(sector.y>2000.){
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
    if(sector.y==1400. && sector.x==0.){
        // The far eye is occluded at the temple first, then the cheek
        // disappears behind the bob. The mirrored chart winds backwards.
        float x=(rest.x-210.)*side;
        float arc=floor(back);
        float edge=arc==2.?.0085*(x-25.)+.025:
            arc==1.?.69-.001*x:.56+.001*x;
        float range=mix(.36,.12,detail);
        if(arc==2.)range=mix(.18,.032,detail);
        edge=clamp(edge,range,1.-range);
        float hide=smoothstep(edge-range,edge+range,fract(back));
        t=f==0.?0.:(motion.x<4.?hide:1.-hide);
    }
    float fade=1.;
    if(depth<1.){
        // The arm crosses the coat along a moving line of occlusion,
        // without fading the whole cuff through the torso.
        float facing=rest.x<210.?u:1.-u;
        fade=smoothstep(facing-.055,facing+.055,depth*1.16-.08);
    }
    if(sector.y==1400. && (sector.x==592. || sector.x==688.)){
        float distance=sin(motion.x*.785398)*(sector.x==592.?1.:-1.);
        fade=smoothstep(-.73,-.36,distance);
    }
    vec4 ink=mix(a,b,t);
    // Keep the fine locks legible midway between projections. Only
    // enhance horizontal contrast within opaque violet hair, never
    // the eyelids, cheek or translucent outer edge.
    if(sector.y==1400. && sector.x==0. && ink.a>.97 && ink.r<.69 && ink.b>ink.g){
        vec2 offset=vec2(2.1/2048.,0.);
        vec4 lo=mix(textureLod(source,uv-offset,lod),textureLod(source,nextUV-offset,lod),t);
        vec4 hi=mix(textureLod(source,uv+offset,lod),textureLod(source,nextUV+offset,lod),t);
        float gain=2.6*t*(1.-t)*smoothstep(.8,1.,min(lo.a,hi.a));
        ink.rgb+=gain*clamp(ink.rgb-.5*(lo.rgb+hi.rgb),vec3(-.09),vec3(.07));
    }
    float coverage=smoothstep(.29,.71,ink.a);
    float alpha=mix(ink.a,coverage,smoothstep(0.,.26,min(t,1.-t)));
    fragColor=ink*(qt_Opacity*fade*alpha/max(ink.a,.001));
}
