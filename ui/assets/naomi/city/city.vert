#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 p;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 box, stateData, face, rootBone, chest, skull, upper, lower, tip;
};
vec2 bone(vec4 b) { return mat2(b.x,b.y,-b.y,b.x)*p+b.zw; }
void main(){
    p=box.xy+box.zw*qt_MultiTexCoord0;
    bool sitting=stateData.y>0.5;
    int part=int(stateData.x);
    float t=stateData.z;
    vec2 at;
    if(part==0) {
        at=mix(bone(chest),bone(rootBone),smoothstep(sitting?310.:249.,sitting?464.:382.,p.y));
        if(sitting){
            // Supporting wrist remains planted. The other hand rests on the knee.
            float palm=smoothstep(892.,951.,p.x)*smoothstep(308.,490.,p.y);
            // Residual elbow movement decays to zero at the supporting palm.
            float elbow=exp(-dot(p-vec2(983.,441.),p-vec2(983.,441.))/4600.);
            at=mix(at,p,palm)+vec2(5.*sin(1.77*t-.35),-3.*sin(t*1.77))*elbow;
            float sash=smoothstep(852.,906.,p.x)*(1.-smoothstep(917.,946.,p.x))*smoothstep(427.,608.,p.y);
            at.x+=sash*(6.*sin(t*1.71-0.9)+4.*stateData.w);
            vec2 sleeve=mix(bone(upper),bone(lower),smoothstep(255.,327.,p.y));
            sleeve=mix(sleeve,bone(tip),smoothstep(336.,378.,p.y));
            float arm=(1.-smoothstep(662.,749.,p.x))*smoothstep(197.,278.,p.y)*(1.-smoothstep(352.,395.,p.y));
            at=mix(at,sleeve,arm);
        }
        float collar=sitting?178.:156.;
        vec2 hair=bone(skull);
        float fringe=smoothstep(47.,81.,abs(p.x-(sitting?818.:264.)))*smoothstep(49.,collar,p.y);
        hair.x+=fringe*(4.*sin(t*2.45-.7)+3.*stateData.w*sin(4.8*t-.5));
        at=mix(hair,at,smoothstep(collar-13.,collar+30.,p.y));
    } else if(part==1){
        at=bone(upper);
        // The inner panel of the jacket is normally tucked behind the lapel.
        float lining=smoothstep(163.,181.,p.x)*(1.-smoothstep(269.,358.,p.y));
        at+=vec2(upper.x,upper.y)*lining*(13.+16.*stateData.w);
    } else if(part==5){
        at=mix(bone(lower),bone(tip),smoothstep(461.,482.,p.y));
    } else if(part==2){
        at=mix(bone(upper),bone(lower),smoothstep(338.,414.,p.y));
        at=mix(at,bone(tip),smoothstep(455.,480.,p.y));
        at=mix(bone(chest),at,smoothstep(213.,290.,p.y));
    } else {
        float knee=sitting?(part==3?460.:556.):641.;
        float ankle=sitting?(part==3?617.:812.):868.;
        at=mix(bone(upper),bone(lower),smoothstep(knee-37.,knee+44.,p.y));
        at=mix(at,bone(tip),smoothstep(ankle-36.,ankle+28.,p.y));
    }
    gl_Position=qt_Matrix*vec4(at-box.xy,qt_Vertex.zw);
}
