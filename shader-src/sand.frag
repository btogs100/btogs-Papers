#version 440
// Zen Garden: raked sand around mossy stones, lit low from the side so every groove shows.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float aspect; vec2 res; vec2 texel; float spacing; float palette; float scrim; float clockY; float time;
};
layout(binding = 1) uniform sampler2D marks;
//#include common

// three stones, placed relative to the screen
vec3 stone(int i) {
    if (i == 0) return vec3(0.24 * aspect, 0.34, 0.075);
    if (i == 1) return vec3(0.74 * aspect, 0.63, 0.1);
    return vec3(0.82 * aspect, 0.42, 0.045);
}
// signed distance to a lumpy stone outline (negative inside); hh = height inside
float stoneSd(vec2 p, int i, out float hh) {
    vec3 s = stone(i);
    vec2 q = (p - s.xy) / vec2(1.25, 1.0);
    float a = atan(q.y, q.x);
    float r = s.z * (1.0 + 0.12 * sin(a * 3.0 + float(i) * 2.0) + 0.06 * sin(a * 7.0 + float(i)));
    float d = length(q) - r;
    hh = sqrt(max(0.0, 1.0 - pow(length(q) / r, 2.0)));
    return d;
}

// the garden's own pattern: straight raked lines, circles around each stone
float basePattern(vec2 p) {
    float h = cos(p.y / spacing * 6.2832);
    for (int i = 0; i < 3; i++) {
        vec3 s = stone(i);
        float d = length((p - s.xy) / vec2(1.25, 1.0));
        float R = s.z + spacing * 6.0;
        float k = smoothstep(R + spacing * 0.6, R - spacing * 0.6, d);
        h = mix(h, cos((d - s.z) / spacing * 6.2832), k);
    }
    return h;
}
float sandHeight(vec2 uv) {
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec4 m = texture(marks, uv);
    return mix(basePattern(p) * 0.8, m.r, clamp(m.g, 0.0, 1.0)) + m.b;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec2 e = vec2(1.0 / res.y);
    float h = sandHeight(uv);
    float hx = sandHeight(uv + vec2(e.x * 1.5, 0.0)) - sandHeight(uv - vec2(e.x * 1.5, 0.0));
    float hy = sandHeight(uv + vec2(0.0, e.y * 1.5)) - sandHeight(uv - vec2(0.0, e.y * 1.5));
    float depth = spacing * 0.09;                    // how deep the grooves are, in screen heights
    vec3 n = normalize(vec3(-hx / (3.0 * e.x) * depth, -hy / (3.0 * e.y) * depth, 1.0));
    vec3 L = normalize(vec3(-0.62, -0.5, 0.6));      // low sun from the upper left

    vec3 sand = palette < 0.5 ? vec3(0.83, 0.77, 0.66) : palette < 1.5 ? vec3(0.78, 0.78, 0.76) : vec3(0.36, 0.37, 0.4);
    float grain = hash12(floor(uv * res));
    sand *= 0.93 + 0.1 * grain + 0.06 * vnoise2(p * 30.0);
    float diff = max(0.0, dot(n, L));
    vec3 col = sand * (0.42 + 0.75 * diff);
    col += vec3(1.0, 0.95, 0.85) * step(0.993, grain) * diff * 0.25;      // glinting grains

    // stones, their moss, and the shadows they cast on the sand
    for (int i = 0; i < 3; i++) {
        float hh;
        vec2 sp = p + L.xy * 0.018 * (1.0 + float(i == 1));
        float ds = stoneSd(sp, i, hh);
        col *= 1.0 - 0.35 * smoothstep(0.012, -0.004, ds);
        float d = stoneSd(p, i, hh);
        if (d < 0.004) {
            vec3 s = stone(i);
            vec2 q = (p - s.xy) / s.z;
            vec3 sn = normalize(vec3(q * 1.5, hh + 0.08) + vec3(vnoise2(p * 60.0) - 0.5, vnoise2(p * 60.0 + 9.0) - 0.5, 0.0) * 0.5);
            float tex = vnoise2(p * 18.0 + float(i) * 5.0) * 0.6 + vnoise2(p * 55.0) * 0.4;
            vec3 rock = mix(vec3(0.24, 0.23, 0.22), vec3(0.47, 0.45, 0.42), tex);
            // moss gathers on the shaded, damp side and in patches
            float moss = smoothstep(0.62, 0.8, vnoise2(p * 7.0 + float(i) * 3.0) * 0.7 + 0.3 * (0.5 + 0.5 * q.y) );
            rock = mix(rock, vec3(0.2, 0.29, 0.12) * (0.75 + 0.45 * vnoise2(p * 90.0)), moss * 0.85);
            vec3 rc = rock * (0.22 + 1.15 * max(0.0, dot(sn, L))) + vec3(0.9, 0.85, 0.75) * pow(max(0.0, dot(reflect(-L, sn), vec3(0.0, 0.0, 1.0))), 12.0) * 0.12;
            col = mix(col, rc, smoothstep(0.003, -0.002, d));
        }
    }
    col *= 1.0 - 0.18 * pow(length((uv - 0.5) * vec2(1.0, 1.3)), 2.0);
    col *= 1.0 - scrim * 0.12 * exp(-pow((uv.y - clockY) * 3.5, 2.0));
    fragColor = vec4(col, 1.0);
}
