#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 uv;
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
layout(binding=1) uniform sampler2D positions;

// RGB packs two signed twelve-bit offsets. Nearest fetches keep low bits
// exact. Interpolation is done after decoding, including across the loop.
vec2 offset(vec2 at, float frame) {
    vec2 pixel = at + vec2(0.5, frame * sampling.z + 0.5);
    vec3 code = floor(texture(positions, pixel / vec2(sampling.w, (sampling.y+1.)*sampling.z)).rgb*255.+.5);
    return code.rg*16. + vec2(floor(code.b/16.),mod(code.b,16.)) - 2048.;
}
layout(location=1) out vec2 rest;
layout(location=2) out float cuffDistance;

vec2 spin(vec2 p, vec2 around, float angle) {
    float c=cos(angle), s=sin(angle);
    return around+mat2(c,s,-s,c)*(p-around);
}

// All layers use the same posed coordinates. The weight shift is gone
// before the ankles, so shoes, bare feet and the soles remain planted.
vec2 stroke(vec2 p, vec2 q) {
    int part=int(region.z);
    if (part>=21 && part<=25) part=1;
    float reach=bodyPose.x, hug=bodyPose.y, lift=bodyPose.z, cloth=bodyPose.w;
    float shoulders=smoothstep(188.,243.,q.y)*(1.-smoothstep(258.,394.,q.y));
    float chest=1.-smoothstep(206.,459.,q.y);
    float waist=smoothstep(294.,478.,q.y)*(1.-smoothstep(495.,846.,q.y));
    float dx=q.x-320.;
    vec2 response=vec2(reach*(13.*chest-4.8*waist),-5.8*lift*chest-1.6*hug*waist);
    response.y-=shoulders*smoothstep(18.,94.,abs(dx))*(6.6*hug+3.9*reach*sign(dx));
    response.x-=shoulders*dx*.043*hug;
    if (part>=11 && part<=14) {
        float side=(part==11 || part==13) ? -1. : 1.;
        float arm=smoothstep(259.,528.,q.y);
        float follow=part<13 ? hug : mix(hug,cloth,.53)*.76;
        response-=arm*follow*vec2(side*22.,17.);
    }
    if (part==15 || part==16)
        response.x+=(cloth-hug)*smoothstep(386.,604.,q.y)*(part==16 ? 15. : 6.);
    if (part==0 || part>10 || (part==10 && p.y>=220.)) return q+response;

    // An ear pivots outwards and settles against the hair. Compress along
    // its own axis before rotating, never shear the triangular tip through
    // its root. The two ears settle at slightly different speeds.
    if (part==7 || part==8) {
        float side=part==7 ? -1. : 1.;
        vec2 root=vec2(part==7 ? 273. : 366.,76.);
        float fold=max(0.,pose.z);
        vec2 ear=(p-root)*mix(vec2(1.),vec2(.73,.99),fold);
        q+=spin(ear,vec2(0.),side*1.22*pose.z)-(p-root);
        q+=vec2(side*1.,16.+7.*(1.-fold))*fold;
    }
    if (part>=3 && part<=6) {
        float strand=part==3 ? .27*smoothstep(77.,143.,p.y) : smoothstep(103.,218.,p.y);
        q.x+=68.*pose.w*strand;
        q.y+=pose.w*strand*(p.x-320.)*.65;
    }
    float w=part==10 ? 1.-smoothstep(182.,220.,p.y) : 1.;
    vec2 r=spin(q,vec2(320.,191.),pose.x*w);
    r.y+=pose.y*w;
    return r+response;
}
#include "carry.glsl"
void main(){
    cuffDistance=0.;
    vec2 coord=floor(qt_MultiTexCoord0*grid.xy+.5);
    float id=grid.z+coord.y*(grid.x+1.)+coord.x;
    vec2 at=vec2(mod(id,sampling.w),floor(id/sampling.w));
    float a=floor(sampling.x);
    vec2 bind=offset(at,0.)/8.;
    vec2 delta=mix(offset(at,1.+a),offset(at,1.+mod(a+1.,sampling.y)),fract(sampling.x))/64.;
    uv=tile.xy+qt_MultiTexCoord0*tile.zw;
    rest=region.xy+qt_Vertex.xy;
    vec2 point=stroke(rest,rest+bind+delta);
    if(music.y>0. || region.z>=19.) point=dress(rest,point);
    if(carry.x>0. || carry.z!=0.) point=transport(rest,point);
    gl_Position=qt_Matrix*vec4(point-region.xy,qt_Vertex.zw);
}
