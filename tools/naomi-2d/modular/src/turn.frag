#version 440
layout(location=0) in vec2 uv;
layout(location=1) in vec2 nextUV;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 sector;
    vec4 motion;
};
layout(binding=1) uniform sampler2D source;
void main(){
    vec4 a=texture(source,uv);
    vec4 b=texture(source,nextUV);
    // Only the pigment changes between neighbouring UV charts. The
    // silhouette follows the projected cross-sections in the vertex stage.
    float t=smoothstep(.18,.82,fract(motion.x));
    vec4 ink=mix(a,b,t);
    float alpha=smoothstep(.25,.75,ink.a);
    float opacity=mix(ink.a,alpha,4.*t*(1.-t));
    fragColor=ink*(qt_Opacity*opacity/max(ink.a,.001));
}
