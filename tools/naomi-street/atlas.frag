#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 frames;  // from, to, blend, columns
    vec2 tile;
    vec2 atlasSize;
};
layout(binding = 1) uniform sampler2D sheet;

vec4 sprite(float index) {
    vec2 cell = vec2(mod(index, frames.w), floor(index / frames.w));
    vec2 px = clamp(qt_TexCoord0 * tile, vec2(0.5), tile - 0.5);
    return texture(sheet, (cell * tile + px) / atlasSize);
}

void main() {
    vec4 color = sprite(frames.x);
    if (frames.z > 0.0)
        color = mix(color, sprite(frames.y), frames.z);
    fragColor = color * qt_Opacity;
}
