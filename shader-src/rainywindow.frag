#version 440
// Rainy Window: city lights (bokeh) seen through fogged glass with sliding raindrops.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float time; float aspect; vec2 res; float palette; float amount; float detail; float scrim; float clockY;
};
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

// returns xy = refraction offset (drop normal), z = drop mask, w = trail (clears fog)
vec4 drops(vec2 uv, float t) {
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec4 res4 = vec4(0.0);
    // sliding drops, one per column
    float cols = 16.0;
    float cx = floor(p.x * cols / aspect * aspect);
    float colW = 1.0 / cols;
    float k = floor(p.x / colW);
    float h = hash12(vec2(k, 3.7));
    if (h < amount * 0.95) {
        float period = 4.0 + 6.0 * fract(h * 9.1);
        float ph = fract(t / period + h * 5.0);
        float move = ph + 0.035 * sin(ph * 37.0 + h * 10.0);
        float dy = 1.15 - 1.3 * move;
        float dx = (k + 0.5) * colW + colW * 0.22 * sin(ph * 9.0 + h * 6.0);
        float r = 0.010 + 0.008 * fract(h * 3.3);
        vec2 dv = (p - vec2(dx, dy)) / vec2(r, r * 1.25);
        float d2 = dot(dv, dv);
        if (d2 < 1.0) {
            res4.xy = dv * r * 1.2;
            res4.z = 1.0 - smoothstep(0.75, 1.0, d2);
        }
        // trail above the drop: clears the fog and leaves small droplets
        float above = p.y - dy;
        if (above > 0.0 && above < 0.4) {
            float tx = abs(p.x - dx) / (r * 0.9);
            float trail = (1.0 - smoothstep(0.5, 1.0, tx)) * (1.0 - above / 0.4);
            res4.w = max(res4.w, trail);
            float seg = fract(above * 34.0);
            vec2 tv = vec2((p.x - dx) / (r * 0.38), (seg - 0.5) / 0.32);
            float td = dot(tv, tv);
            if (td < 1.0 && trail > 0.15 && res4.z == 0.0 && hash12(vec2(k, floor(above * 34.0))) < 0.45) {
                res4.xy = tv * r * 0.35;
                res4.z = (1.0 - smoothstep(0.6, 1.0, td)) * trail;
            }
        }
    }
    // small static droplets that bead up and fade
    if (res4.z == 0.0) {
        vec2 g = p * vec2(38.0, 30.0);
        vec2 id = floor(g);
        vec2 f = fract(g) - 0.5;
        float hh = hash12(id + 21.0);
        float life = fract(t * (0.03 + 0.04 * hh) + hh * 7.0);
        float on = smoothstep(0.0, 0.1, life) * (1.0 - smoothstep(0.7, 1.0, life));
        if (hh < 0.16 * amount + 0.04) {
            vec2 o = (hash22(id) - 0.5) * 0.5;
            float r = (0.12 + 0.22 * fract(hh * 5.0)) * on;
            vec2 dv = (f - o) / max(r, 1e-3);
            float d2 = dot(dv, dv);
            if (d2 < 1.0 && r > 0.01) {
                res4.xy = dv * r / 38.0;
                res4.z = 1.0 - smoothstep(0.65, 1.0, d2);
            }
        }
    }
    return res4;
}

void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    float t = time;
    vec4 dr = drops(uv, t);
    float fog = clamp(detail, 0.0, 1.0) * (1.0 - dr.w * 0.85);
    // fogged glass: blurry, slightly milky
    vec3 blurry = city(uv, 1.0);
    vec3 col = blurry;
    if (fog < 0.999) {
        vec3 clear = city(uv, 0.35);
        col = mix(clear, blurry, fog);
    }
    col = mix(col, col * 0.85 + vec3(0.025, 0.028, 0.035), fog * 0.6);
    // drops act as tiny lenses: sharp, inverted view
    if (dr.z > 0.0) {
        vec2 ruv = uv - vec2(dr.x / aspect, dr.y) * 5.0;
        vec3 lens = city(ruv, 0.3) * 1.25 + vec3(0.02, 0.022, 0.028);
        vec2 n = dr.xy / max(length(dr.xy), 1e-5);
        float rim = smoothstep(0.004, 0.018, length(dr.xy));
        lens *= 1.0 - 0.25 * rim * max(0.0, -n.y);
        lens += vec3(0.9, 0.93, 1.0) * 0.22 * pow(max(0.0, dot(n, normalize(vec2(-0.4, 0.9)))), 3.0) * rim;
        col = mix(col, lens, dr.z * 0.92);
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
