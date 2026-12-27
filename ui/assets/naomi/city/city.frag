#version 440
layout(location=0) in vec2 p;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 box, stateData, face, rootBone, chest, skull, upper, lower, tip;
};
layout(binding=1) uniform sampler2D source;
const vec2 atlas=vec2(1536.,1024.);
vec3 sampleArt(vec2 pt){return texture(source,pt/atlas).rgb;}
vec3 eye(vec3 c, vec2 d, float w, vec2 axis){
    vec2 v=vec2(dot(d,axis),dot(d,vec2(-axis.y,axis.x)));
    float x=v.x/w;
    float inside=1.-smoothstep(.82,1.06,length(vec2(x,v.y/11.5)));
    float iris=1.-smoothstep(4.,8.5,length(d));
    float shut=max(face.z,max(face.w*0.54,smoothstep(.1,.7,stateData.w)));
    float lash=mix(-7.,3.,shut)+x*x*mix(3.,-4.,shut);
    vec3 skin=vec3(1.,.817,.764);
    c=mix(c,sampleArt(p-face.xy*vec2(2.1,1.2)),iris*inside);
    float lid=1.-smoothstep(lash-1.,lash+1.,v.y);
    c=mix(c,skin,inside*max(lid,smoothstep(.5,.9,shut))*smoothstep(0.,.25,shut));
    return mix(c,vec3(.1,.065,.1),(1.-smoothstep(.9,2.,abs(v.y-lash)))*(1.-smoothstep(.72,.92,abs(x)))*shut);
}
// Treat the page as a sprite atlas. Sample coverage before filtering:
// pale laces, the silver zipper and skin must remain opaque.
vec4 coverage(vec2 q){
    vec3 ink=sampleArt(q);
    // Atlas-local bounds of the bright inlays, inside their black outlines.
    float x=q.x,y=q.y;
    if (stateData.y<.5){
        float sneaker = abs(x-(x<240.?145.:344.));
        if (y>862. && y<990. && sneaker<21.+smoothstep(930.,966.,y)*10.)return vec4(ink,1.);
        float stripe=y<289.?172.-(y-242.)*.71:
                        y<364.?154.-(y-293.)*.54:
                        y<389.?119.-(y-364.)*1.07:92.+.38*(y-389.);
        if (y>239. && y<411. && abs(x-stripe)<(y<289.?9.:12.))return vec4(ink,1.);
        if (y>82. && y<130. && abs(x-264.)<37.)return vec4(ink,1.);
    }else{
        if (y>664. && y<724. && x>572. && x<628.-abs(y-702.)*.50)return vec4(ink,1.);
        if (y>793. && y<903. && abs(x-(699.-.29*(y-809.)))<20.)return vec4(ink,1.);
        if (y>621. && y<766. && abs(x-(592.-.285*(y-621.)))<23.)return vec4(ink,1.);
        if (y>823. && y<953. && abs(x-(706.-.32*(y-823.)))<25.)return vec4(ink,1.);
        if (y>232. && y<281. && abs(x-(753.-1.25*(y-232.)))<8.)return vec4(ink,1.);
        if (y>433. && y<481. && abs(x-989.)<20.)return vec4(ink,1.);
        if (y>99. && y<155. && abs(x-818.)<34.)return vec4(ink,1.);
    }
    vec3 rgb=ink*255.;
    float paint=max(smoothstep(18.,24.,rgb.r-rgb.g),smoothstep(1.,6.,rgb.b-rgb.g));
    float a=max(paint,1.-smoothstep(112.,223.,rgb.g));
    return vec4(max(vec3(0.),ink-(1.-a)*vec3(.996,.945,.910)),a);
}
void main(){
    float x=p.x,y=p.y;
    bool seated=stateData.y>0.5;
    int part=int(stateData.x);
    float seam=100.;
    if(y<12.)discard;
    if(!seated){
        // Seam paths run through the ink between the sleeves and jacket.
        float l=y<390.?179.+6.*(1.-smoothstep(220.,318.,y))+4.*smoothstep(360.,383.,y)
                      :max(144.,182.-.45*(y-390.));
        float r=y<390.?353.-9.*smoothstep(360.,390.,y):min(377.,342.+.43*(y-390.));
        if(part==1 || part==5){
            // Both sleeve pieces include the rounded elbow, in bind coordinates.
            vec2 elbow=(p-vec2(133.,362.))/vec2(43.,38.);
            float cuff=y<398.?177.-7.*smoothstep(378.,398.,y):clamp(170.-.68*(y-417.),143.,170.);
            if(part==1){
                if(y<220.) discard;
                seam=181.-x;
            }else{
                // The palm turns towards the viewer behind the ribbed cuff.
                if(stateData.w>.28 && y>467.+.18*(x-105.)) discard;
                seam=cuff-x;
            }
            if((part==1 && y>362.) || (part==5 && y<362.))
                seam=min(seam,38.*(1.-length(elbow)));
            if(seam<0.) discard;
        }
        if(part==2 && (x<352.+25.*smoothstep(387.,451.,y) || y<228. || (x<381. && y>470.))) discard;
        if(part==0 && ((y>230. && (x<l || x>r)) || (y>490. && x>166. && x<258.)
            || (y>495. && x>266. && (x<317. || x>344.)) || y>531.)) discard;
        if(part==3 || part==4){
            if(y<481. || (part==3 && (x>259. || (y<555. && x<142.)))
                || (part==4 && y<562. && x>376.)) discard;
        }

    } else {
        bool band=y>553. && y<583.;
        bool ribbon=x>888. && x<924. && y<628.;
        if(part==0 && (y>555. && !ribbon && !(x>966. && y<558.))) discard;
        if(part==3 && (x>645. || (x>608. && y<555.) || (band && (x<567. || x>614.-.29*(y-554.))) || (y<627. && x>621.) || (x>632. && y>737.))) discard;
        if(part==4 && (y<510. || (y<630. && x<693.) || (band && (x<709. || x>781.-.35*(y-554.))) || (y>554. && x>793.) || (y<777. && x<656.))) discard;
    }
    vec2 stepX=dFdx(p)*.33333, stepY=dFdy(p)*.33333;
    vec4 ink=vec4(0.);
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++)ink+=coverage(p+float(i)*stepX+float(j)*stepY);
    ink/=9.;
    float a=ink.a;
    if(a<0.012)discard;
    vec3 c=ink.rgb/a;
    if(part==1 || part==5){
        float lifted=stateData.w;
        float strength=part==1 && y<362.?1.:smoothstep(.05,.6,lifted);
        float hem=1.-smoothstep(.75,2.35,seam);
        float shadow=1.-smoothstep(0.,11.,seam);
        c=mix(c,vec3(.078,.042,.086),strength*max(hem,.42*shadow));
    }
    if(part==0 && y<190.){
        vec2 first=seated?vec2(796.,145.):vec2(244.,116.);
        vec2 second=seated?vec2(839.,112.):vec2(286.,100.);
        if(distance(first,p)<21.) c=eye(c,p-first,14.2,seated?vec2(.91,-.41):vec2(.99,-.14));
        if(distance(second,p)<21.) c=eye(c,p-second,16.,seated?vec2(.76,-.65):vec2(.89,-.455));
        vec2 lips = p - (seated ? vec2(828.,155.) : vec2(273.,134.));
        vec2 axis = seated ? vec2(.78,-.63) : vec2(.906,-.423);
        float mouthX = dot(lips,axis)/10.;
        float mouthY = dot(lips,vec2(-axis.y,axis.x));
        float smile = 1.-smoothstep(.0,1.4,max(1.4-mouthY,mouthY-1.5-4.*(1.-mouthX*mouthX)));
        c=mix(c,vec3(.67,.24,.30),smile*stateData.w);
        float cheek=min(distance(p,first+vec2(4.,11.)),distance(p,second+vec2(6.,11.)));
        c=mix(c,vec3(.98,.395,.48),.53*stateData.w*(1.-smoothstep(0.,12.,cheek)));
    }
    fragColor=vec4(c,1.)*a*qt_Opacity;
}
