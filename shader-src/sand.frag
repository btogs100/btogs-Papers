#version 440
// Zen Garden: raked sand around mossy stones, lit low from the side so every groove shows.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float aspect; vec2 res; vec2 texel; float spacing; float palette; float scrim; float clockY; float time;
    vec4 s0; vec4 s1; vec4 s2;      // stones: x, y (0..1), size, lift (while carried)
};
layout(binding = 1) uniform sampler2D marks;
layout(binding = 2) uniform sampler2D thingsTex;
//#include common

vec3 stone(int i) {
    vec4 s = i == 0 ? s0 : i == 1 ? s1 : s2;
    return vec3(s.x * aspect, s.y, s.z);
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

    vec4 top = texture(thingsTex, uv);               // stones, petals and their shadows
    col = col * (1.0 - top.a) + top.rgb;
    col *= 1.0 - 0.18 * pow(length((uv - 0.5) * vec2(1.0, 1.3)), 2.0);
    col *= 1.0 - scrim * 0.12 * exp(-pow((uv.y - clockY) * 3.5, 2.0));
    fragColor = vec4(col, 1.0);
}
