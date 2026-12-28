float lens_edge(vec2 offset, float radius) {
    if (!@SQUARE@)
        return length(offset) - radius;
    float corner = min(12.0, 0.12 * radius);
    vec2 d = abs(offset) - vec2(radius - corner);
    return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - corner;
}

// Keep both the lens and its shadow inside the compositor's cursor region.
vec4 global_color(vec3 c) {
    float progress = smoothstep(0.0, 1.0, @TIME@);
    if (progress <= 0.0 || any(lessThan(niri_cursor, vec2(0.0))) ||
        any(greaterThanEqual(niri_cursor, niri_output_size)))
        return tex2D_screen(c.xy);

    float radius = @HALF@.0 * progress;
    vec2 offset = (c.xy * niri_output_size - niri_cursor) / niri_scale;
    float edge = lens_edge(offset, radius);
    if (edge >= 5.0)
        return tex2D_screen(c.xy);

    vec2 center = niri_cursor / niri_output_size;
    float zoom = mix(1.0, @ZOOM@, progress);
    vec2 uv = mix(center, c.xy, 1.0 / zoom);
    if (@CRISP@)
        uv = (floor(uv * niri_output_size) + vec2(0.5)) / niri_output_size;
    vec4 lens = tex2D_screen(uv);
    // Finish the crossfade early so magnified text has no ghost underneath.
    if (progress < 0.35)
        lens = mix(tex2D_screen(c.xy), lens, smoothstep(0.0, 0.35, progress));
    float aa = 0.65 / niri_scale;
    if (edge <= -1.0 - aa)
        return lens;

    // A light inner rim and dark outer edge stay visible on both themes.
    float rim = smoothstep(-1.0 - aa, -1.0 + aa, edge);
    lens.rgb = mix(lens.rgb, vec3(lens.a), 0.84 * progress * rim);
    vec4 outside = tex2D_screen(c.xy);
    float line = 1.0 - smoothstep(0.8 - aa, 0.8 + aa, edge);
    float shadow = 1.0 - smoothstep(0.0, 3.5, lens_edge(offset - vec2(0.0, 1.25), radius));
    outside.rgb *= 1.0 - 0.45 * progress * line - 0.22 * progress * shadow;
    return mix(lens, outside, smoothstep(-aa, aa, edge));
}
