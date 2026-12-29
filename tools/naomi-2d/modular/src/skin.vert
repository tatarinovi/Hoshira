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

vec2 spin(vec2 p, vec2 around, float angle) {
    float c=cos(angle), s=sin(angle);
    return around+mat2(c,s,-s,c)*(p-around);
}

// One rotation around the base of the skull for every facial layer.
// The top of the neck follows under the jaw. The collar stays at rest.
vec2 stroke(vec2 p,vec2 q){
    int part=int(region.z);
    if (part==0 || (part==10 && p.y>=218.)) return q;
    float w=part==10 ? 1.-smoothstep(182.,218.,p.y) : 1.;
    if (part==7 || part==8) {
        float side=part==7 ? -1. : 1.;
        vec2 root=vec2(part==7 ? 273. : 366.,76.);
        float u=(1.-smoothstep(52.,86.,p.y))*smoothstep(27.,57.,abs(p.x-320.));
        q+=spin(p,root,pose.z*side*u)-p;
        q.y+=u*max(0.,pose.z)*6.;
    }
    if (part>=3 && part<=6) {
        float strand=part==3 ? .27*smoothstep(77.,143.,p.y) : smoothstep(103.,218.,p.y);
        q.x+=68.*pose.w*strand;
        q.y+=pose.w*strand*(p.x-320.)*.65;
    }
    vec2 r=spin(q,vec2(320.,191.),pose.x*w);
    r.y+=pose.y*w;
    return r;
}
void main(){
    vec2 coord=floor(qt_MultiTexCoord0*grid.xy+.5);
    float id=grid.z+coord.y*(grid.x+1.)+coord.x;
    vec2 at=vec2(mod(id,sampling.w),floor(id/sampling.w));
    float a=floor(sampling.x);
    vec2 bind=offset(at,0.)/8.;
    vec2 delta=mix(offset(at,1.+a),offset(at,1.+mod(a+1.,sampling.y)),fract(sampling.x))/64.;
    uv=tile.xy+qt_MultiTexCoord0*tile.zw;
    rest=region.xy+qt_Vertex.xy;
    vec2 point=stroke(rest,rest+bind+delta);
    gl_Position=qt_Matrix*vec4(point-region.xy,qt_Vertex.zw);
}
