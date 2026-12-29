#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 uv;
layout(location=1) out vec2 nextUV;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 sector;
    vec4 motion;
};
layout(binding=1) uniform sampler2D source;

// A section is described by five meridians. Interpolate corresponding
// points along a closed cubic curve, then project the mesh orthographically.
float pointAt(float slice, float column, float row) {
    vec2 coord=vec2(256.*mod(slice,8.)+column+.5, row);
    vec2 data=textureLod(source,coord/vec2(2048.,sector.y),0.).rg;
    return dot(data,vec2(256.,1.))*(255./128.);
}
float meridian(float slice, float column, float row) {
    float u=floor(column);
    return mix(pointAt(slice,u,row),pointAt(slice,min(u+1.,4.),row),fract(column));
}
void main() {
    float k=floor(motion.x), t=fract(motion.x);
    float row=sector.x+clamp(qt_Vertex.y,.5,sector.z-.5);
    float u=qt_MultiTexCoord0.x*4.;
    float a=meridian(k-1.,u,row), b=meridian(k,u,row);
    float c=meridian(k+1.,u,row), d=meridian(k+2.,u,row);
    float x=mix(b,c,t)+.5*t*(1.-t)*((b-a-c+b)*(1.-t)-(d-c-c+b)*t);
    float y=qt_Vertex.y+sector.w;
    float rib=(1.-smoothstep(229.,434.,y));
    x+=motion.z*(1.-smoothstep(502.,874.,y))+motion.w*(1.-smoothstep(187.,236.,y));
    x+=motion.y*(x-210.)*.017*smoothstep(219.,286.,y)*(1.-smoothstep(302.,391.,y));
    y-=3.45*motion.y*rib;
    gl_Position=qt_Matrix*vec4(x,y-sector.w,qt_Vertex.zw);
    uv=vec2(k*256.+10.+u*60.,sector.x+qt_Vertex.y)/vec2(2048.,sector.y);
    nextUV=vec2(mod(k+1.,8.)*256.+10.+u*60.,sector.x+qt_Vertex.y)/vec2(2048.,sector.y);
}
