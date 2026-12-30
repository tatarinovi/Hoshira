float lens_edge(vec2 offset, float radius) {
    if (!@SQUARE@)
        return length(offset) - radius;
    float corner = min(12.0, 0.12 * radius);
    vec2 d = abs(offset) - vec2(radius - corner);
    return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - corner;
}

vec4 cursor(vec2 uv) {
    // У края экрана композитор обрезает область, указатель смещается от центра.
    vec2 offset = (uv - umbriel_pointer) * umbriel_size;
    float radius = @HALF@.0;
    float edge = lens_edge(offset, radius);
    if (edge >= 5.0)
        return umbriel_sample(uv);

    vec2 sample_uv = mix(umbriel_pointer, uv, 1.0 / @ZOOM@);
    if (@CRISP@) {
        vec2 pixels = umbriel_size * umbriel_scale;
        sample_uv = (floor(sample_uv * pixels) + vec2(0.5)) / pixels;
    }
    vec4 lens = umbriel_sample(sample_uv);
    float aa = 0.65 / umbriel_scale;
    if (edge <= -1.0 - aa)
        return lens;

    float rim = smoothstep(-1.0 - aa, -1.0 + aa, edge);
    lens.rgb = mix(lens.rgb, vec3(lens.a), 0.84 * rim);
    vec4 outside = umbriel_sample(uv);
    float line = 1.0 - smoothstep(0.8 - aa, 0.8 + aa, edge);
    float shadow = 1.0 - smoothstep(0.0, 3.5, lens_edge(offset - vec2(0.0, 1.25), radius));
    outside.rgb *= 1.0 - 0.45 * line - 0.22 * shadow;
    return mix(lens, outside, smoothstep(-aa, aa, edge));
}
