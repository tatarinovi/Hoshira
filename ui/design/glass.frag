#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float variantId;
    vec2 extent;
    float rounding;
    float clipped;
    float lightMode;
    vec4 pigment;
    vec4 primary;
    vec4 secondary;
    vec4 mapping;
    vec2 glint;
    float joinSide;
    float shoulder;
    float composite;
    vec4 fallback;
    vec4 opening;
    vec4 spans;
    float orientation;
    vec2 walls;
};
layout(binding = 1) uniform sampler2D scene;

// Stable at rest. No time uniform or noise texture.
float grain(vec2 p) {
    vec3 v = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
    v += dot(v, v.yzx + 33.33);
    return fract((v.x + v.y) * v.z) - .5;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 halfSize = extent * .5;
    vec2 p = (uv - .5) * extent;
    halfSize.x -= shoulder;
    // The extra rows are paint only. Keep the original body coordinates.
    float pad = max(walls.x, walls.y);
    halfSize.y -= pad * .5;
    p.y += joinSide * pad * .5;
    bool leftWall = p.x < 0. && walls.x > 0.;
    bool rightWall = p.x >= 0. && walls.y > 0.;
    float r = min(rounding, min(halfSize.x, halfSize.y));
    bool attached = p.y * joinSide < 0.;
    // Extend past the attached side, retaining the two exposed corners.
    vec2 q = abs(p) - halfSize + r;
    if (attached) q.y = -halfSize.y;
    if (leftWall || rightWall) q.x = -halfSize.x;
    vec2 arc = max(q, 0.);
    float d = r - length(arc) - min(max(q.x, q.y), 0.);
    vec2 n = sign(p) * (length(arc) > .001 ? normalize(arc) :
                        (q.x > q.y ? vec2(1, 0) : vec2(0, 1)));
    // The upper (or lower) side turns outwards around a circular cutout.
    // At its tangent the signed distance and normal match the straight side.
    float side = joinSide > 1.5 ? (p.y < 0. ? 1. : -1.) : joinSide;
    float row = halfSize.y + p.y * side;
    if (leftWall || rightWall) {
        // Mirror the screen-edge arc around the side wall. Its normal
        // joins the exposed horizontal edge continuously at the tangent.
        float inset = halfSize.x - abs(p.x);
        float depthFromEdge = halfSize.y - p.y * joinSide;
        vec2 radial = vec2(max(0., pad - inset), max(0., pad + depthFromEdge));
        d = length(radial) - pad;
        n = vec2(-sign(p.x), joinSide) * radial / max(.001, length(radial));
    } else if (shoulder > 0. && row <= shoulder) {
        vec2 radial = vec2(halfSize.x + shoulder - abs(p.x), shoulder - row);
        d = length(radial) - shoulder;
        n = vec2(sign(p.x), side) * radial / max(.001, length(radial));
    }
    // At a popup contact, continue the edge normal around the neck instead
    // of drawing a horizontal rim through the connected surface.
    float depth = halfSize.y + p.y * sign(opening.z);
    float across = p.x + halfSize.x - opening.x;
    // Side-wall padding extends beyond the pill. Leave it transparent under
    // the popup bridge so the translucent pigment is composited only once.
    if (opening.w > 0. && across > 0. && across < opening.y && depth >= 0. && depth < halfSize.y) {
        vec2 away = vec2(min(across, opening.y - across), abs(opening.z) + depth);
        d = mix(d, length(away) - abs(opening.z), opening.w);
        n = mix(n, vec2(sign(across - opening.y * .5), -sign(opening.z)) * normalize(away), opening.w);
    }
    float cover = clipped > .5 ? 1. : smoothstep(-.5, .5, d);
    float line = 1. - smoothstep(.35, 1.55, d);
    float lip = 1. - smoothstep(0., joinSide > 1.5 ? 12. : min(13., halfSize.y * .55), d);
    float key = dot(n, vec2(-.53, -.848));
    float shine = max(0., key);
    float spot = 1. - smoothstep(0., 112., length(uv * extent - glint));
    vec2 samplePoint = uv * extent;
    if (pad > 0.) uv.y = clamp(.5 + .5 * p.y / max(.001, halfSize.y), 0., 1.);
    if (joinSide > 1.5) {
        float t = orientation > 0. ? uv.y : 1. - uv.y;
        uv = vec2(mix(spans.x + uv.x * spans.y, spans.z + uv.x * spans.w, t), 1. - uv.y);
    }
    vec3 white = vec3(1.);
    // Qt supplies premultiplied colours. Shade in straight RGB, preserving
    // the exact user opacity even at a bright highlight or during popup exit.
    vec3 base = pigment.rgb / max(.001, pigment.a);
    vec3 ink = base;
    if (variantId < .5) {
        ink = base;
    } else if (variantId < 1.5) {
        // Frost: diffuse top light, fine etched grain and a satin edge.
        float noise = grain(floor(samplePoint)) + .45 * grain(floor(samplePoint * .5));
        vec3 milk = mix(white, primary.rgb, .32);
        ink = mix(base, milk, (.08 + .15 * (1. - uv.y)) * (1. - lightMode));
        ink = mix(ink, secondary.rgb, lightMode * (.08 + .09 * uv.y));
        ink += noise * .080;
        ink = mix(ink, white, line * (.22 + .24 * shine));
    } else if (variantId < 2.5) {
        // Lens: bend the local wallpaper sample inwards along the normal.
        // The unmodified translucent centre retains the compositor's blur.
        float bend = lip * (1. - .48 * lip);
        if (mapping.z > 0. && lip > 0.) {
            vec2 st = (mapping.xy + samplePoint - n * bend * 48.) / mapping.zw;
            vec3 refracted = texture(scene, clamp(st, vec2(0.), vec2(1.))).rgb;
            ink = mix(ink, refracted, (.80 - .38 * lightMode) * lip);
        }
        float fresnel = pow(abs(key), 4.);
        float caustic = 1. - smoothstep(0., .28, abs(lip - .65));
        ink = mix(ink, primary.rgb, .18 * lip + .13 * caustic);
        ink = mix(ink, white, (.18 + .62 * fresnel) * line + .32 * caustic * fresnel);
    } else if (variantId > 3.5) {
        // Diffuse, cool glass with a grazing white rim and a warm lower reflection.
        float etched = grain(floor(samplePoint)) * .022;
        vec3 haze = mix(secondary.rgb, primary.rgb, uv.y);
        ink = mix(base, haze, .048 + .055 * lip) + etched;
        ink = mix(ink, white, (1. - lightMode) * .065 * (1. - uv.y));
        float rim = 1. - smoothstep(.15, 1.22, d);
        ink = mix(ink, mix(white, base * .55, lightMode), rim * (.28 + .5 * shine));
        ink = mix(ink, primary.rgb, .13 * uv.y * lip * lip);
    } else {
        // Prism: oblique spectral bands drift along the rounded perimeter.
        float phase = .74 * uv.x + .29 * uv.y + .08 * n.x * lip + .05 * lip + .12 * spot;
        vec3 spectrum = .5 + .5 * cos(6.283185 * (phase + vec3(.13, .46, .79)));
        vec3 accent = mix(primary.rgb, secondary.rgb, smoothstep(.1, .9, uv.x));
        vec3 iridescence = mix(spectrum, accent, .28);
        float band = 1. - smoothstep(.0, .33, abs(phase - .46));
        ink = mix(ink, iridescence, .08 + .09 * band + .32 * lip + .36 * line);
        ink = mix(ink, white, (.13 + .38 * shine) * line);
    }
    ink = mix(ink, white, spot * (.065 + .20 * lip + .25 * line));
    float opacity = pigment.a;
    if (composite > .5) {
        vec3 under = fallback.rgb;
        if (mapping.z > 0.)
            under = texture(scene, (mapping.xy + samplePoint) / mapping.zw).rgb;
        ink = mix(under, clamp(ink, 0., 1.), opacity);
        opacity = 1.;
    }
    float alpha = opacity * qt_Opacity * cover;
    fragColor = vec4(clamp(ink, 0., 1.) * alpha, alpha);
}
