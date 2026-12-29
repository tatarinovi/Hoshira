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
    vec4 bodyPose;
    vec4 carry;
    vec2 music;
    vec2 glance;
    vec2 resolution;
    float lid;
};
layout(binding=2) uniform sampler2D source;

layout(location=1) in vec2 rest;
layout(location=2) in float cuffDistance;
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
    if(region.w==1. || region.w==2.) {
        float side=part==11 ? -1. : 1.;
        vec2 rel=rest-vec2(side<0. ? 184. : 453.,361.);
        float elbow=dot(rel,vec2(side*.57,.82));
        // Under the kimono only the forearm exits the cuff. At a tight
        // elbow bend the forward depth pass takes over the lower arm.
        if(region.w==2.) color*=smoothstep(mix(53.,12.,carry.x),mix(55.,14.,carry.x),elbow);
        float capEnd=max(elbow-12.,min(elbow-1.,length(rel)-17.));
        color*=1.-smoothstep(.03,.15,music.y)*smoothstep(-1.,1.,capEnd);
        if (carry.x>0.) {
            vec2 d=rest-vec2(side<0.?241.:396.,255.);
            float edge=-side*d.x*.88+.474*d.y;
            float cut=max(edge-22.,-dot(d,vec2(side*.47,.88))-22.);
            color*=1.-smoothstep(.03,.24,carry.x)*smoothstep(-1.,1.,cut);
            float cap=length(d*vec2(.97,1.)) - 24.;
            color*=1.-smoothstep(.18,.8,carry.x)*smoothstep(-1.,1.,cap)*
                (1.-smoothstep(-2.,12.,dot(d,vec2(side*.47,.88))));
        }
    }
    // Only the forward pass of the forearm goes behind the embroidered edge.
    if(region.w==5.) {
        float aa=max(.65,.5*fwidth(cuffDistance));
        color*=smoothstep(-aa,aa,cuffDistance);
        color.rgb*=.76+.24*smoothstep(0.,18.,cuffDistance);
    }
    if(part==28) {
        float end=abs(rest.x-319.)-69.;
        color*=1.-smoothstep(0.,4.,(rest.y-285.)+1.06*end);
    }
    // The two views of one palm cannot composite as translucent skin.
    // Switch at the edge-on pose. Divide out only the local hand weight
    // from ModularFigure.contact, retaining the ancestor's opacity.
    float opacity=qt_Opacity;
    bool holding=part==24 || part==25;
    if ((holding || region.w==4.) && music.y>.46 && music.y<.54) {
        float contact=smoothstep(.46,.54,music.y);
        opacity=holding==(music.y>=.5) ? opacity/max(contact,1.-contact) : 0.;
    }
    fragColor=color*opacity;
}
