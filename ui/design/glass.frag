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
    float halo;
};
layout(binding = 1) uniform sampler2D scene;

// Stable at rest. No time uniform or noise texture.
float grain(vec2 p) {
    vec3 v = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
    v += dot(v, v.yzx + 33.33);
    return fract((v.x + v.y) * v.z) - .5;
}

float rounded(vec2 p, vec2 half_, float r) {
    vec2 q = abs(p) - half_ + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
float hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// Ported from snowarch/inir-hub 1bdf51f, families/nihil/style/glass.frag.
// MIT, Copyright (c) 2026 snowarch and the iNiR Hub contributors.
// See LICENSES/iNiR-Hub-MIT.txt. Smoke defaults; the outer contour comes
// from Hoshira so attached corners and popup bridges share a single edge.
vec4 smoke(vec2 p, vec2 box, float r, float d, vec2 uv) {
    const float edgeLight = 1., edgeGlow = 1.;
    vec2 c = box * .5;
    vec2 lightPosition = glint - vec2(halo);
    vec4 tint = pigment;
    vec4 highlight = primary;
    float inside = clipped > .5 ? 1. : smoothstep(-.75, .75, -d);
    // Qt hands a colour to a shader premultiplied: the tint's own colour is its rgb over its alpha. Taken as it came,
    // the alpha counted twice, and a thin light pane went dark and read as smoke.
    vec3 tintInk = tint.a > 0.0 ? tint.rgb / tint.a : vec3(0.0);
    // Is the tint light (paper) or dark (smoke)?
    float paper = step(0.5, dot(tintInk, vec3(0.2126, 0.7152, 0.0722)));
    vec3 white = vec3(1.0);

    vec3 body = tintInk;
    float bodyAlpha = tint.a;
    // A pane under a lamp: a little brighter along its top.
    body += white * 0.045 * pow(1.0 - uv.y, 1.6) * (1.0 - paper * 0.6);
    body -= white * 0.025 * pow(uv.y, 2.0) * (1.0 - paper);

    // The glass's thickness: light gathered just inside the edge, strongest along the top.
    float depth = -d;
    float thick = exp(-max(depth, 0.0) / 7.0) * (0.55 + 0.45 * (1.0 - uv.y));
    body += white * thick * 0.07 * edgeLight;

    // A broad sheen across the pane, falling from the upper left.
    vec2 diag = normalize(vec2(1.0, 0.62));
    float across = dot(p / max(box.x, 1.0), diag);
    float sheen = exp(-pow((across - 0.18) / 0.22, 2.0)) * (1.0 - uv.y * 0.7);
    body += white * sheen * 0.035 * edgeGlow * (1.0 - paper * 0.5);

    // The pointer's light, when the pane follows it.
    vec2 toLight = p - lightPosition;
    float reach = max(min(box.x, box.y) * 0.9, 60.0);
    float near = exp(-dot(toLight, toLight) / (reach * reach));
    body += mix(white, highlight.rgb, 0.25) * near * 0.06 * edgeGlow;

    body += (hash(floor(gl_FragCoord.xy) + 0.5) - 0.5) * 0.25 * 0.035;

    // The specular edgeLight: where the edge faces the light it is bright, opposite it a faint echo, between them a hairline.
    vec2 outward = normalize(p - c + 0.0001);
    vec2 sun = normalize(vec2(-0.55, -0.83));
    float facing = max(0.0, dot(outward, sun));
    float echo = max(0.0, dot(outward, -sun));
    float edgeBand = 1. - smoothstep(0., 1.25, abs(d + .6));
    float catchLight = edgeLight * (0.09 + 0.62 * pow(facing, 3.0) + 0.2 * pow(echo, 4.0) + 0.25 * near * edgeGlow);
    vec3 rimInk = mix(white, highlight.rgb, 0.18) * catchLight;
    float rimAlpha = edgeBand * clamp(catchLight * (paper > 0.5 ? 0.8 : 1.0), 0.0, 1.0);
    if (paper > 0.5) rimInk = mix(rimInk, white, 0.6);

    float drop = 0.;
    if (halo > 0.) {
        float pad = halo;
        float spread = pad * 0.08;
        float keyD = rounded(p - c - vec2(0.0, pad * 0.22), c - spread, max(r - spread, 0.0));
        float key = 1.0 - smoothstep(-pad * 0.35, pad * 0.7, keyD);
        float footD = rounded(p - c - vec2(0.0, 1.0), c, r);
        float foot = 1.0 - smoothstep(-1.0, 2.5, footD);
        drop = (1.0 - inside) * (key * key * 0.2 + foot * 0.07);
    }
    vec3 rgb = body * inside * bodyAlpha;
    float alpha = bodyAlpha * inside;
    rgb = rgb * (1.0 - rimAlpha) + rimInk * rimAlpha;
    alpha = max(alpha, rimAlpha);
    alpha = alpha + drop * (1.0 - alpha);
    if (composite > .5) {
        vec3 under = fallback.rgb;
        if (mapping.z > 0.)
            under = texture(scene, (mapping.xy + qt_TexCoord0 * extent) / mapping.zw).rgb;
        rgb += under * max(0., inside - alpha);
        alpha = max(inside, alpha);
    }
    return vec4(rgb, alpha) * qt_Opacity;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 halfSize = extent * .5 - halo;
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
    if (variantId > 3.5) {
        vec2 box = 2. * halfSize;
        vec2 local = p + halfSize;
        if (halo > 0.) {
            local = qt_TexCoord0 * extent - halo;
            d = -rounded(local - halfSize, halfSize, r);
        }
        vec2 coords = clamp(local / max(box, vec2(1.)), 0., 1.);
        if (joinSide > 1.5) coords = uv;
        fragColor = smoke(local, box, r, -d, coords);
        return;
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
