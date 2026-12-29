#version 440
layout(location=0) in vec2 uv;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 sampling;
    vec4 grid;
    vec4 tile;
    vec4 region;
    vec4 pose;
    vec4 mood;
    vec2 resolution;
    float lid;
};
layout(binding=2) uniform sampler2D source;

layout(location=1) in vec2 rest;
#include "expression.glsl"
void main(){
    int part=int(region.z);
    vec4 state=mood;
    if(part==2)state.x*=1.-smoothstep(0.,8.,lid);
    vec2 shift=expressionUV(rest,part,state)-rest;
    vec2 eye=vec2(0.,tile.w);
    vec2 p=uv+floor(lid)*eye+shift/resolution;
    vec4 color=texture(source,p);
    if(fract(lid)>0.)
        color=mix(color,texture(source,p+eye),fract(lid));
    if(part==1)color=cheeks(color,rest,mood.w);
    fragColor=color*qt_Opacity;
}
