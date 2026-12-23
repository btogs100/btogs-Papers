#version 440
// Rainy Window: city lights (bokeh) seen through fogged glass with sliding raindrops.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float time; float aspect; vec2 res; float palette; float amount; float detail; float scrim; float clockY;
    vec2 wsize;
    float wk;
};
layout(binding = 1) uniform sampler2D water;
layout(binding = 2) uniform sampler2D wipeTex;      // where a finger wiped the glass
//#include common

vec3 lightColor(float h) {
    if (palette < 0.5) { // warm city
        if (h < 0.45) return vec3(1.0, 0.62, 0.25);
        if (h < 0.7) return vec3(1.0, 0.86, 0.62);
        if (h < 0.85) return vec3(1.0, 0.28, 0.18);
        return vec3(0.6, 0.8, 1.0);
    } else if (palette < 1.5) { // neon
        if (h < 0.35) return vec3(1.0, 0.2, 0.75);
        if (h < 0.65) return vec3(0.1, 0.85, 1.0);
        if (h < 0.85) return vec3(0.6, 0.3, 1.0);
        return vec3(1.0, 0.75, 0.3);
    }
    if (h < 0.5) return vec3(0.4, 0.65, 1.0);   // cool blue
    if (h < 0.8) return vec3(0.85, 0.92, 1.0);
    return vec3(0.2, 0.95, 0.85);
}

// city lights, blur 0 = sharp points .. 1 = big soft discs
vec3 city(vec2 uv, float blur) {
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec3 top = vec3(0.010, 0.014, 0.028), bottom = vec3(0.06, 0.045, 0.045);
    if (palette > 0.5 && palette < 1.5) { top = vec3(0.015, 0.008, 0.03); bottom = vec3(0.07, 0.025, 0.08); }
    if (palette > 1.5) { top = vec3(0.008, 0.016, 0.03); bottom = vec3(0.03, 0.05, 0.08); }
    vec3 col = mix(bottom, top, smoothstep(0.05, 0.85, uv.y));
    // city glow band
    col += lightColor(0.1) * 0.05 * exp(-pow((uv.y - 0.32) / 0.18, 2.0));
    for (int L = 0; L < 3; L++) {
        float fl = float(L);
        float sz = 0.075 + fl * 0.045;
        vec2 g = p / sz + vec2(fl * 7.3, fl * 3.1);
        vec2 id = floor(g);
        vec2 f = fract(g) - 0.5;
        float h = hash12(id + fl * 17.0);
        float cy = (id.y + 0.5 - fl * 3.1) * sz;   // per-light, not per-pixel
        float band = exp(-pow((cy - 0.33) / 0.22, 2.0));
        float dens = 0.08 + 0.55 * band;
        if (h < dens) {
            vec2 o = (hash22(id + 3.0 + fl) - 0.5) * 0.3;
            float d = length(f - o);
            float r = mix(0.06, 0.40, blur) * (0.55 + 0.45 * fract(h * 7.7));
            r = min(r, 0.47 - max(abs(o.x), abs(o.y)));
            float edge = 1.0 - smoothstep(r * mix(0.55, 0.88, 1.0 - blur), r, d);
            float cellFade = 1.0 - smoothstep(0.3, 0.5, max(abs(f.x), abs(f.y)));
            float glow = exp(-d * d / (r * r * 0.5)) * 0.35 * cellFade;
            float flick = 0.9 + 0.1 * sin(time * (0.5 + h * 3.0) + h * 40.0);
            float bright = pow(fract(h * 13.1), 2.0) * 0.9 + 0.12;
            bright *= mix(2.2, 0.55, blur) * flick;
            col += lightColor(fract(h * 31.7)) * (edge * 0.8 + glow) * bright * (0.45 + 0.25 * fl);
        }
    }
    return col;
}

// the street outside, only seen through glass that's been wiped clear: two rows of buildings with lit windows
vec3 skyline(vec2 uv, vec3 col) {
    for (int L = 0; L < 2; L++) {
        float fl = float(L);
        float x = uv.x * aspect * (7.0 - 2.6 * fl) + fl * 5.3;
        float id = floor(x), fx = fract(x);
        float h = hash12(vec2(id, 3.0 + fl));
        float topY = mix(0.40, 0.70, h) - 0.17 * fl + 0.02 * step(0.55, hash12(vec2(id, 9.0))) * step(abs(fx - 0.5), 0.16);
        if (uv.y > topY || fx < 0.03) continue;
        vec3 wall = mix(vec3(0.020, 0.024, 0.040), lightColor(0.1) * 0.055, smoothstep(topY, topY - 0.5, uv.y)) * (1.0 - 0.45 * fl);
        vec2 g = vec2(fx * (8.0 + floor(h * 5.0)), uv.y * (62.0 - 20.0 * fl));
        vec2 w = abs(fract(g) - 0.5);
        float lit = hash12(floor(g) + vec2(id * 13.0, fl * 31.0));
        float win = step(w.x, 0.27) * step(w.y, 0.30) * step(0.07, fx) * step(fx, 0.96) * step(uv.y, topY - 0.02);
        vec3 wc = mix(lightColor(fract(lit * 37.0)), vec3(1.0, 0.80, 0.50), 0.55);
        wall += win * (lit > 0.62 ? wc * (0.35 + 0.9 * fract(lit * 91.0)) : vec3(0.018, 0.024, 0.036));
        col = wall;
    }
    return col;
}

void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    float t = time;
    vec4 dr = waterAt(water, qt_TexCoord0, wsize, wk);
    // water wipes the fog off the glass around itself
    float wet = smoothstep(0.04, 0.3, texture(water, qt_TexCoord0).a);
    float wiped = smoothstep(0.08, 0.75, texture(wipeTex, qt_TexCoord0).a);
    float fog = clamp(detail, 0.0, 1.0) * (1.0 - wet * 0.85) * (1.0 - wiped);
    // fogged glass: blurry, slightly milky
    vec3 blurry = city(uv, 1.0);
    vec3 col = blurry;
    if (fog < 0.999) {
        vec3 clear = city(uv, 0.35);
        if (wiped > 0.01) clear = mix(clear, skyline(uv, city(uv, 0.06)), wiped);
        col = mix(clear, blurry, fog);
    }
    col = mix(col, col * 0.80 + vec3(0.046, 0.052, 0.066), fog * 0.75);
    // drops act as tiny lenses: a sharp, flipped view of the lights
    if (dr.z > 0.001) {
        vec3 lt = dropLight(dr, 0.3);
        vec2 ruv = uv + vec2(dr.x / aspect, dr.y) * 0.03 * (0.6 + dr.w);
        vec3 lens = city(ruv, 0.3) * 1.2 + vec3(0.02, 0.022, 0.028);
        lens *= 1.0 - 0.6 * lt.z;
        lens += vec3(0.9, 0.93, 1.0) * lt.x * 0.8 + lens * lt.y * 0.35;
        col = mix(col, lens, dr.z * 0.94);
    }
    col = 1.0 - exp(-col * 1.5);
    col = pow(col, vec3(1.0 / 1.3));
    vec2 q = vec2((qt_TexCoord0.x - 0.5) * aspect / 0.55, (qt_TexCoord0.y - clockY) / 0.22);
    col *= 1.0 - scrim * 0.12 * exp(-dot(q, q)) * smoothstep(0.3, 0.7, dot(col, vec3(0.3, 0.59, 0.11)));
    vec2 vc = qt_TexCoord0 - 0.5;
    col *= 1.0 - 0.25 * dot(vc, vc) * 2.0;
    col += (hash12(qt_TexCoord0 * res + fract(time) * 17.0) - 0.5) / 120.0;
    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
