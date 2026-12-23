#version 440
// Fireflies: a meadow at the edge of a forest on a summer night. The fireflies
// themselves are drawn on top (FirefliesScene.qml); this is the night behind them.
// The grass sways in the breeze and leans away from the pointer.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float time; float aspect; vec2 res; vec2 pointer; float palette; float glow; float scrim; float clockY;
};
layout(binding = 1) uniform sampler2D backTex;      // sky, moon, forest, meadow (drawn once)
//#include common

float fbm1(float x) { return vnoise2(vec2(x, 1.7)) * 0.6 + vnoise2(vec2(x * 2.3, 5.1)) * 0.28 + vnoise2(vec2(x * 5.1, 9.3)) * 0.12; }

// one layer of grass blades; returns coverage. groundY: where the blades start (y down)
float grass(vec2 p, float groundY, float height, float density, float seed, float t, vec2 ptr) {
    float cw = 1.0 / density;
    float cell = floor(p.x / cw);
    float cover = 0.0;
    for (int i = -2; i <= 2; i++) {
        float c = cell + float(i);
        float h = hash12(vec2(c, seed));
        float bx = (c + h) * cw;
        float bh = height * (0.55 + 0.6 * hash12(vec2(c, seed + 3.0)));
        float base = groundY + (hash12(vec2(c, seed + 7.0)) - 0.5) * 0.02;
        float k = (base - p.y) / bh;                       // 0 at the root, 1 at the tip
        if (k < 0.0 || k > 1.0) continue;
        float sway = sin(t * (0.9 + h * 0.6) + bx * 3.0) * 0.012 + sin(t * 2.3 + bx * 7.0) * 0.004;
        // lean away from the pointer when it's close
        float dx = bx - ptr.x, dy = (base - bh * 0.5) - ptr.y;
        float near = ptr.x > -1.0 ? exp(-(dx * dx + dy * dy) / 0.012) : 0.0;
        float lean = sway + sign(dx) * near * 0.05 + (h - 0.5) * 0.03;
        float x = bx + lean * k * k;
        float w = 0.0035 * (1.0 - k) + 0.0006;
        cover = max(cover, smoothstep(w, w * 0.4, abs(p.x - x)) * smoothstep(0.0, 0.35, k));
    }
    return cover;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec2 ptr = pointer.x >= 0.0 ? vec2(pointer.x * aspect, pointer.y) : vec2(-9.0);
    vec4 back = texture(backTex, uv);
    vec3 col = back.rgb;
    // stars
    if (back.a < 0.5 && uv.y < 0.6) {
        vec2 sg = p * 70.0;
        vec2 sid = floor(sg);
        float sh = hash12(sid);
        if (sh > 0.972) {
            float tw = 0.65 + 0.35 * sin(time * (0.8 + sh * 3.0) + sh * 400.0);
            float mag = (sh - 0.972) / 0.028;
            float d = length(fract(sg) - 0.25 - 0.5 * hash22(sid));
            col += mix(vec3(1.0, 0.86, 0.7), vec3(0.75, 0.86, 1.0), fract(sh * 917.0)) * exp(-d * d * mix(700.0, 190.0, mag * mag)) * tw * (0.35 + 0.85 * mag) * smoothstep(0.6, 0.3, uv.y);
        }
    }
    float ground = 0.735 + 0.03 * vnoise2(vec2(p.x * 1.2 + 8.0, 3.0));
    // mist drifting between the trees and over the meadow
    float mist = vnoise2(vec2(p.x * 2.2 - time * 0.020, uv.y * 9.0)) * 0.6 + vnoise2(vec2(p.x * 5.0 + time * 0.028, uv.y * 17.0)) * 0.4;
    vec3 mistC = palette < 0.5 ? vec3(0.13, 0.21, 0.25) : vec3(0.24, 0.16, 0.26);
    col = mix(col, mistC, clamp((exp(-pow((uv.y - 0.655) * 22.0, 2.0)) * 0.42 + exp(-pow((uv.y - 0.735) * 26.0, 2.0)) * 0.75) * mist, 0.0, 0.7));
    // grass: back to front, lit a little by the fireflies' warm glow
    bool blue = palette < 0.5;
    vec3 warm = vec3(0.09, 0.085, 0.01) * glow;
    if (uv.y > ground - 0.08) {
        float g1 = grass(p, ground + 0.015, 0.055, 230.0, 1.0, time, ptr);
        col = mix(col, (blue ? vec3(0.085, 0.155, 0.125) : vec3(0.12, 0.11, 0.15)) + warm, g1 * 0.75);
    }
    if (uv.y > ground - 0.03) {
        float g2 = grass(p, ground + 0.11, 0.12, 150.0, 5.0, time, ptr);
        col = mix(col, (blue ? vec3(0.040, 0.085, 0.066) : vec3(0.062, 0.056, 0.085)) + warm * 0.7, g2 * 0.9);
    }
    // little pale flowers nodding in the middle grass
    if (uv.y > ground + 0.01 && uv.y < 0.96) {
        vec2 fg = vec2(p.x * 17.0 + 0.10 * sin(time * 0.9 + p.x * 3.0), (uv.y - ground) * 24.0);
        vec2 fid = floor(fg);
        float fh = hash12(fid + 31.0);
        if (fh > 0.80) {
            vec2 q = (fract(fg) - 0.3 - 0.4 * hash22(fid)) * vec2(24.0 / 17.0, 1.0);
            float a = atan(q.y, q.x) + fh * 40.0, r = length(q);
            float petal = smoothstep(0.02, -0.02, r - 0.13 * (0.62 + 0.38 * abs(cos(a * 2.5))));
            vec3 fc = fract(fh * 53.0) < 0.6 ? vec3(0.50, 0.56, 0.66) : vec3(0.46, 0.40, 0.66);
            col = mix(col, mix(fc, vec3(0.68, 0.60, 0.26), smoothstep(0.045, 0.02, r)) * (1.0 - 0.6 * smoothstep(ground, 0.98, uv.y)) + warm, petal * 0.9);
        }
    }
    if (uv.y > 0.76) {
        float g3 = grass(p, 1.03, 0.22, 85.0, 9.0, time, ptr);
        col = mix(col, vec3(0.006, 0.013, 0.012) + warm * 0.25, g3);
        float g4 = grass(p + 0.31, 1.03, 0.14, 120.0, 15.0, time, ptr + vec2(0.31, 0.0));
        col = mix(col, vec3(0.002, 0.005, 0.005), g4);
    }
    // a warm hint where the fireflies gather
    col *= 1.0 - scrim * 0.2 * exp(-pow((uv.y - clockY) * 3.5, 2.0));
    col += (hash12(uv * res + fract(time)) - 0.5) / 255.0;
    fragColor = vec4(col, 1.0);
}
