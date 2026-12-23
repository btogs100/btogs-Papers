#version 440
// Aurora's still parts, drawn once: Milky Way (added to the sky), snowy mountains, a forest shore.
// rgb is ready to add, a = how much of the sky it hides. y points up like in aurora.frag.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float aspect; vec2 res; float palette; float amount;
};
//#include common
const float LAKE = 0.2;

float ridged(vec2 p) {
    float s = 0.0, a = 0.5, w = 1.0;
    for (int i = 0; i < 6; i++) {
        float n = 1.0 - abs(2.0 * vnoise2(p) - 1.0);
        n *= n;
        s += n * a * w; w = clamp(0.25 + n * 1.3, 0.0, 1.0); a *= 0.53;
        p = p * 2.07 + 11.7;
    }
    return s;
}
float outline(float x, float seed) { return ridged(vec2(x, seed)); }

// one range: colour + coverage. top: its height at x
vec4 range(vec2 p, float seed, float freq, float baseY, float height, vec3 rockC, vec3 snowC, vec3 haze, float hz, float px) {
    float top = baseY + height * outline(p.x * freq, seed);
    float m = smoothstep(px, -px, p.y - top);
    if (m <= 0.0) return vec4(0.0);
    float down = (top - p.y) / height;
    // faces: ridges running down from the crest, lit from the left
    vec2 q = vec2(p.x * freq * 3.4 + down * (0.5 + 0.6 * sin(p.x * 5.0 + seed)), p.y * freq * 2.6 + seed * 3.0);
    q += 0.16 * vec2(vnoise2(q * 2.6), vnoise2(q * 2.6 + 7.0));
    float e = 0.030;
    float a = ridged(q), b = ridged(q + vec2(e, e * 0.6));
    float lit = smoothstep(-0.11, 0.13, a - b);
    float snow = smoothstep(0.50, 0.30, down + 1.1 * (fbm2(q * 2.4) - 0.5) - 0.35 * (a - 0.4));
    vec3 c = mix(rockC * (0.45 + 0.9 * lit), snowC * (0.22 + 0.95 * lit), snow);
    c = mix(c, haze, hz * smoothstep(0.1, 1.0, down));                 // mist gathers at the foot
    return vec4(c, m);
}

void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    vec2 p = vec2(uv.x * aspect, uv.y);
    float px = 0.7 / res.y;
    vec3 lo = palette < 0.5 ? vec3(0.10, 1.00, 0.55) : palette < 1.5 ? vec3(0.55, 0.30, 1.00)
            : palette < 2.5 ? vec3(0.00, 0.90, 1.00) : vec3(1.00, 0.35, 0.55);
    // Milky Way: a soft diagonal band with dark dust lanes and dense faint stars
    vec2 mw = mat2(0.80, -0.60, 0.60, 0.80) * (p - vec2(aspect * 0.60, 0.72));
    float band = exp(-pow(mw.x / 0.13, 2.0));
    float dust = smoothstep(0.35, 0.72, fbm2(mw * vec2(9.0, 3.6) + 3.0));
    vec3 sky = vec3(0.045, 0.050, 0.072) * band * (0.35 + 0.9 * fbm2(mw * 6.0)) * (1.0 - 0.75 * dust);
    float hs = hash12(floor(uv * res * 0.8) + 5.0);
    sky += vec3(0.32, 0.34, 0.42) * step(0.9965, hs) * band * (1.0 - 0.6 * dust);
    vec4 o = vec4(sky, 0.0);

    vec3 glow = lo * amount;
    vec4 r1 = range(p + vec2(3.0, 0.0), 1.7, 1.55, LAKE + 0.045, 0.36,
                    vec3(0.020, 0.028, 0.048) + glow * 0.012, vec3(0.100, 0.128, 0.185) + glow * 0.060, vec3(0.035, 0.055, 0.075) + glow * 0.035, 0.8, px);
    o = vec4(mix(o.rgb, r1.rgb, r1.a), max(o.a, r1.a));
    vec4 r2 = range(p + vec2(9.4, 0.0), 6.1, 2.1, LAKE - 0.01, 0.21,
                    vec3(0.010, 0.015, 0.028) + glow * 0.008, vec3(0.055, 0.073, 0.115) + glow * 0.036, vec3(0.022, 0.036, 0.05) + glow * 0.025, 0.7, px);
    o = vec4(mix(o.rgb, r2.rgb, r2.a), max(o.a, r2.a));
    // forest along the shore, y flipped for firRow
    vec2 fp = vec2(p.x, 1.0 - p.y);
    float shore = 0.018 * vnoise2(vec2(p.x * 1.3, 8.0));
    vec2 f1 = firRow(fp, 1.0 - LAKE - shore - 0.008, 0.018, 0.045, 95.0, 3.0, px);
    o = vec4(mix(o.rgb, vec3(0.010, 0.017, 0.024) + glow * 0.012, f1.x), max(o.a, f1.x));
    vec2 f2 = firRow(fp, 1.0 - LAKE - shore * 0.5, 0.026, 0.092, 48.0, 8.0, px);
    float bank = smoothstep(px, -px, p.y - LAKE - shore * 0.5);
    float f = max(f2.x, bank);
    o = vec4(mix(o.rgb, vec3(0.003, 0.006, 0.010) + glow * 0.004 * f2.y, f), max(o.a, f));
    fragColor = o;
}
