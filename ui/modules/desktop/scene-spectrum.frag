#version 440
// Adapted from Trendorin/yami 4.0.1 shell/src/viz.rs.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
// Rebuild with qsb --qt6 -o scene-spectrum.frag.qsb scene-spectrum.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 low;
    vec4 mid;
    vec4 high;
    vec4 backdrop;
    vec2 res;
    float look;
    float phase;
    float energy;
    float rows;
    float head;
    float albumAspect;
    float thumbnail;
    float activity;
};
layout(binding = 1) uniform sampler2D spectrum;
layout(binding = 2) uniform sampler2D album;

const float TAU = 6.2831853;

float hash(vec2 p) {
    vec3 p3 = fract(p.xyx * vec3(.1031,.1030,.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
    vec2 cell = floor(p);
    vec2 w = smoothstep(vec2(0.), vec2(1.), fract(p));
    return mix(mix(hash(cell), hash(cell+vec2(1,0)), w.x),
               mix(hash(cell+vec2(0,1)), hash(cell+vec2(1,1)), w.x), w.y);
}

vec4 tone(float heat) {
    float v = clamp(heat, 0., 1.) * 2.;
    return mix(mix(low, mid, min(v,1.)), high, max(v-1.,0.));
}

float at(float u) {
    return texture(spectrum, vec2(clamp(u,0.,1.), .5)).a;
}

vec4 flame(vec2 p) {
    float y = 1. - p.y;
    float v = .12 + at(p.x) * .95;
    if (y > v * 1.35) return vec4(0.);
    float sway = noise(vec2(p.x * 22., y * 6. - phase * 5.));
    float heat = (v-y) / v + (sway-.5) * (.5 + y*1.4);
    return tone(heat*1.05-.12) * smoothstep(0.,.24,heat);
}

vec4 fall(vec2 p) {
    float ago = floor(p.y * rows);
    float age = 1. - p.y;
    float v = thumbnail > .5
        ? texture(spectrum, vec2(fract(p.x + .09*sin(ago*.4)), .5 / rows)).a
        : texture(spectrum, vec2(p.x, (mod(head-ago, rows) + .5)/rows)).a;
    float k = min(1., v*1.5*(.35+age*.75));
    return tone(v*v*1.15) * ((.4+age*.6) * k * step(.1,v));
}

vec4 ring(vec2 px) {
    float top = min(res.x, res.y)*.5;
    float r = length(px) / top;
    if (r > 1.) return vec4(0.);
    if (r < .5) {
        if (albumAspect <= 0.) return vec4(0.);
        vec2 crop = vec2(min(1.,1./albumAspect), min(1.,albumAspect));
        return texture(album, .5+px/top*crop) * (1.-smoothstep(.49,.5,r));
    }
    float n = clamp(floor(top*.32)*2., 24., 128.);
    float a = fract((atan(px.y,px.x) - phase*.12) / TAU - .25) * n;
    float u = (floor(a) + .5) / n;
    float v = at(1.-abs(u*2.-1.));
    float t = (r-.52)/.48;
    float mask = smoothstep(0.,.04,t) * (1.-smoothstep(v,v+.04,t));
    return tone(.25 + .75*t) * (mask*(1.-smoothstep(.28,.4,abs(fract(a)-.5))));
}

// Inverse polar projection: at most two nearby streaks per fragment.
vec4 stars(vec2 px) {
    float radius = max(1., length(px));
    float scale = min(res.x,res.y);
    float lane = (atan(px.y, px.x+.0001)/TAU+.5)*128.;
    vec4 light = vec4(0.);
    for (int i=0; i<2; i++) {
        vec2 seed = vec2(floor(lane),float(i));
        float z = 1.-fract(hash(seed) + phase*.16*(.6+hash(seed+5.)));
        float v = at(hash(seed+4.));
        float depth = scale * (.04+.18*hash(seed+3.)) / radius;
        float dist = (depth-z)/(.025+energy*.08+v*.12);
        float x = (fract(lane)-.5)*TAU*radius/128.;
        float alpha = (1.-smoothstep(.25,1.8,abs(x))) * smoothstep(-.08,0.,dist)
                      * (1.-smoothstep(0.,1.,dist)) * min(1.,1.2-z+v*.3);
        light = max(light, tone((1.-z)*.8+v*.45) * alpha);
    }
    return light;
}

vec4 city(vec2 px) {
    float unit = clamp(floor(res.y/26.),2.,8.);
    vec2 p = px/unit;
    float u = px.x/res.x;
    for (int i=1; i>=0; --i) {
        float layer = float(i);
        float span = 7.+layer*2.;
        float x = p.x + layer * 3.;
        vec2 seed = vec2(floor(x/span), layer);
        float v = at((seed.x+.5)*span*unit/res.x);
        float tall = .2+hash(seed+30.)*.26 + (.2*(1.-layer)) + v*(.42-layer*.06);
        float y = p.y - ceil((1.-min(tall,1.))*res.y/unit);
        float local = mod(x,span);
        vec4 wall = mix(low, vec4(backdrop.rgb,1.), mix(.8,.62,layer));
        if (hash(seed+40.)>.6 && abs(local-span*.5) < .8/unit && y>=-2. && y<0.)
            return y < -1.6 ? high*(.35+energy*.65) : wall;
        if (y<0. || local >= span-1./unit) continue;
        if (y < 1./unit) return mid*mix(.4,.9,layer);
        if (i==1 && mod(local,2.)>=1. && mod(y,2.)>=1.) {
            vec2 windowId = vec2(seed.x*8.+floor(local*.5), floor(y*.5));
            float lit = at(fract(u+y*unit/res.y*.4));
            if (hash(windowId+50.) < .18+lit*.8)
                return tone(.45+hash(windowId)*.55);
            return mix(wall,mid,.12);
        }
        return wall;
    }
    vec2 cell = floor(px/2.);
    return high * (step(.999,hash(cell)) * (.6+.25*sin(phase*1.4+cell.x)));
}

vec4 rain(vec2 px) {
    float q = max(2.,floor(res.y/48.));
    vec2 p = floor(px/q);
    if (mod(p.x,2.) > .5) return vec4(0.);
    float height = res.y/q;
    float v = at(px.x/res.x);
    vec4 light = vec4(0.);
    for (int i=0; i<2; i++) {
        vec2 seed = vec2(p.x+float(i), 0.);
        float len = 5.+hash(seed+7.)*height*.45;
        float y = fract(hash(seed+6.)+phase*(.3+hash(seed+8.)*.5))*(height+len);
        float j = floor(y)-p.y;
        if (j<0. || j>=len) continue;
        float k = (1.-j/len)*(.3+v*.9);
        if (j>0. && hash(p) > k+.12) continue;
        light = max(light, j<.5 ? high*(.45+v*.55) : tone(k)*min(1.,.35+k*.65));
    }
    return light;
}

void main() {
    vec2 p = qt_TexCoord0;
    vec2 px = p*res;
    vec2 center = px - res*.5;
    vec4 c;
    if (look < .5) c = flame(p);
    else if (look < 1.5) c = fall(p);
    else if (look < 2.5) c = ring(center);
    else if (look < 3.5) c = stars(center);
    else if (look < 4.5) c = city(px);
    else c = rain(px);
    // Keep the city, stars and album when idle. Other looks settle
    // into the dotted baseline used by Yami, unless idle_wave is off.
    if (look < 1.5 || look > 4.5) {
        float dotMask = step(res.y - 2., px.y) * step(mod(px.x,6.),3.);
        c = mix(mid * (.45 * dotMask), c, smoothstep(.03,.6,activity));
    }
    fragColor = c * qt_Opacity;
}
