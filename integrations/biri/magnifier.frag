// Biri global shader. Keep the lens and shadow inside cursor-radius 148.
vec4 global_color(vec3 c) {
    if (any(lessThan(niri_cursor, vec2(0.0))) ||
        any(greaterThanEqual(niri_cursor, niri_output_size)))
        return tex2D_screen(c.xy);

    const float radius = 140.0;
    vec2 offset = (c.xy * niri_output_size - niri_cursor) / niri_scale;
    float edge = length(offset) - radius;
    if (edge >= 5.0)
        return tex2D_screen(c.xy);

    vec2 center = niri_cursor / niri_output_size;
    vec4 lens = tex2D_screen(mix(center, c.xy, 0.5));
    float aa = 0.65 / niri_scale;
    if (edge <= -1.0 - aa)
        return lens;

    // A light inner rim and dark outer edge stay visible on both themes.
    float rim = smoothstep(-1.0 - aa, -1.0 + aa, edge);
    lens.rgb = mix(lens.rgb, vec3(lens.a), 0.84 * rim);
    vec4 outside = tex2D_screen(c.xy);
    float line = 1.0 - smoothstep(0.8 - aa, 0.8 + aa, edge);
    float shadow = 1.0 - smoothstep(0.0, 3.5, length(offset - vec2(0.0, 1.25)) - radius);
    outside.rgb *= 1.0 - 0.45 * line - 0.22 * shadow;
    return mix(lens, outside, smoothstep(-aa, aa, edge));
}
