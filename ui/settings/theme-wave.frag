#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 center;
    vec2 extent;
    float radius;
    vec4 accent;
};
layout(binding = 1) uniform sampler2D previous;

void main() {
    float edge = distance(qt_TexCoord0 * extent, center) - radius;
    vec4 color = texture(previous, qt_TexCoord0);
    color.rgb = mix(color.rgb, accent.rgb * color.a, 0.18 * (1.0 - smoothstep(0.0, 16.0, abs(edge))));
    fragColor = color * (qt_Opacity * smoothstep(-9.0, 9.0, edge));
}
