#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 uv;
layout(location=1) out vec2 nextUV;
layout(location=2) out vec2 rest;
layout(location=3) out vec2 limb;
layout(location=4) out float pocket;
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

bool baseTorso(){return sector.y==2944. && sector.x==0.;}
// Interleave the original anchors with the intermediate material strips.
vec2 origin(float slice){
    if(baseTorso())return vec2(256.*mod(floor(slice*.5),8.),2432.*mod(slice,2.));
    return vec2(256.*mod(slice,8.),0.);
}
// The first thirteen texels of a section encode mesh coordinates.
// Linear sampling between rows preserves both bytes of the abscissa.
vec2 pointAt(float slice, float column, float row) {
    vec2 coord=origin(slice)+vec2(column+.5,row);
    vec3 data=textureLod(source,coord/vec2(2048.,sector.y),0.).rgb*255.;
    return vec2(dot(data.rg,vec2(256.,1.))/128., (data.b-128.)*.25);
}
#include "edge-lean.glsl"
// Register a material interval independently of its silhouette.
float sectionUV(float u, vec2 span, vec2 target) {
    if (u<span.x) return target.x*u/span.x;
    if (u<span.y) return mix(target.x,target.y,(u-span.x)/(span.y-span.x));
    return 1.-(1.-target.y)*(1.-u)/(1.-span.y);
}
vec2 spline(float k,float t,float u,float row) {
    vec2 a=pointAt(k-1.,u,row), b=pointAt(k,u,row);
    vec2 c=pointAt(k+1.,u,row), d=pointAt(k+2.,u,row);
    return mix(b,c,t)+.5*t*(1.-t)*((2.*b-a-c)*(1.-t)-(d-2.*c+b)*t);
}
// The elbow and wrist belong to both adjacent patches. Keep their
// centres coincident even when the forearm points towards the camera.
vec2 reach(vec2 p, float k, float t, float shift) {
    float bend=gesture.x;
    vec2 e=vec2(spline(k,t,6.,sector.x+176.5).x+shift,368.);
    vec2 w=vec2(spline(k,t,6.,sector.x+304.5).x+shift,496.);
    float weight=smoothstep(0.,.28,bend);
    vec2 elbow=mix(e,joints.xy,weight);
    vec2 wrist=mix(w,joints.zw,weight);
    float across=(qt_MultiTexCoord0.x-.5)*48.;
    if(gesture.y==1.){
        vec2 q=p+(elbow-e)*smoothstep(248.,369.,p.y);
        q.x=mix(q.x,elbow.x+across,weight*smoothstep(300.,368.,p.y));
        return q;
    }
    vec2 axis=wrist-elbow;
    vec2 dir=axis/max(.01,length(axis));
    vec2 tangent=vec2(dir.y,-dir.x);
    float r=(p.y-368.)/128.;
    float along=clamp(r,0.,1.);
    float extra=p.y-mix(368.,496.,along);
    float arc=sin(bend*3.14159);
    float roll=smoothstep(.28,.48,bend);
    vec2 palm=vec2(-gesture.z*sin(gesture.w),cos(gesture.w));
    float scale=1.-(.26+.4*abs(sin(motion.x*.785398)))*arc;
    vec2 hand=wrist+palm*(p.y-496.)*scale
        +vec2(palm.y,-palm.x)*(p.x-w.x)*(1.-.42*roll);
    float fraction=smoothstep(451.,500.,p.y)*.42;
    vec2 acrossWrist=normalize(mix(tangent,vec2(palm.y,-palm.x),fraction));
    vec2 q=mix(elbow,wrist,along)+dir*extra+acrossWrist*across;
    if(bend<.5)q=mix(q,hand,smoothstep(487.,501.,p.y));
    // Rotate about the actual joint rather than swinging out from the
    // original chart origin. The forearm retains its transverse width.
    return mix(p,q,weight);
}
void main() {
    float phase=baseTorso()?2.*motion.x:motion.x;
    float k=floor(phase), t=fract(phase);
    float row=sector.x+min(floor(qt_Vertex.y+.5)+.5,sector.z-.5);
    float u=floor(qt_MultiTexCoord0.x*12.+.5);
    // Cyclic Catmull-Rom. The derivatives at 0 and 360 are identical.
    vec2 p=spline(k,t,u,row);
    float shift=0.;
    p.y+=qt_Vertex.y+sector.w;
    if(sector.y>2000.){
        // At a profile the two thighs trade sides. Remove the extra
        // half-stride in their tangents at the hip, where the pelvis
        // has just one outline. This translation keeps cell widths.
        float side=motion.x<4.?1.:-1.;
        float profile=2.-mod(motion.x,4.);
        if(sector.x>=1376.){
            float h=max(0.,1.-abs(profile));
            float leg=sector.x==1376.?1.:-1.;
            p.x+=leg*side*39.*profile*h*h*(1.-smoothstep(610.,703.,p.y));
        }
        // Keep the joint under the hem while the two edges slide
        // independently. Leave the knee and the ground plane fixed.
        p.y-=overlap*(1.-smoothstep(604.,680.,p.y));
        // The far elbow follows the ribcage behind the shoulder.
        if(sector.x==(side>0.?944.:512.)){
            float rear=2.-side*profile;
            float cover=smoothstep(1.72,2.23,rear)*(1.-smoothstep(2.57,3.02,rear));
            shift=side*19.*cover;
            p.x+=shift*smoothstep(202.,249.,p.y);
        }
    }
    rest=p;
    float y=p.y, dx=p.x-210.;
    float rib=1.-smoothstep(261.,424.,y);
    float volume=smoothstep(206.,280.,y)*(1.-smoothstep(301.,410.,y));
    float step=motion.z;
    vec2 pelvis=vec2(5.6*step,-1.1*step*step-.24*motion.y);
    vec2 chest=vec2(motion.w,pelvis.y-3.45*motion.y);
    vec2 move=mix(pelvis,chest,rib)*(1.-smoothstep(498.,873.,y));
    move.x+=dx*motion.y*(.021*volume-.009*smoothstep(331.,395.,y)*(1.-smoothstep(395.,465.,y)));
    if(sector.y==1624. && (sector.x<784. || sector.x>=1280.)){
        float s=sin(idle.z), c0=cos(idle.z);
        vec2 pivot=vec2(210.,185.);
        p=pivot+mat2(c0,s,-s,c0)*(p-pivot);
        move=chest+idle.xy;
        move.x+=idle.w*smoothstep(115.,205.,y)*smoothstep(20.,63.,abs(dx));
    }
    if(sector.y>2000. && (sector.x==512. || sector.x==944.))
        move=mix(move,chest,smoothstep(243.,325.,y));
    if(gesture.x>0.)p=reach(p,k,t,shift);
    limb=p;
    pocket=-1.;
    p+=move;
    if(support.x!=0.) p=leanPose(p,rest,k,t);
    gl_Position=qt_Matrix*vec4(p-vec2(0.,sector.w),qt_Vertex.zw);
    vec2 chart=vec2(qt_MultiTexCoord0.x);
    if(sector.y==2432. && sector.x==0. && row>=60. && row<455.){
        vec2 at=vec2(256.*k+13.5,row)/vec2(2048.,sector.y);
        vec3 left=textureLod(source,at,0.).rgb;
        vec2 right=textureLod(source,at+vec2(1./2048.,0.),0.).rg;
        if(left.b>0.){
            vec2 edges=mix(left.rg,right,smoothstep(0.,1.,t));
            chart=mix(chart,vec2(sectionUV(chart.x,edges,left.rg),
                                 sectionUV(chart.y,edges,right)),left.b);
        }
    }
    vec2 texel=vec2(24.+chart.x*224.,sector.x+clamp(qt_Vertex.y,4.,sector.z-4.));
    uv=(texel+origin(k))/vec2(2048.,sector.y);
    nextUV=(texel+origin(k+1.)+vec2((chart.y-chart.x)*224.,0.))/vec2(2048.,sector.y);
}
