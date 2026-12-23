#version 440
// Aurora: northern lights over mountains, reflected in a still lake.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float time; float aspect; vec2 res; float palette; float amount; float detail; float scrim; float clockY;
    vec4 ptr;                 // Interactive Mode: x, y (y up), strength, unused
};
layout(binding = 3) uniform sampler2D backTex;      // mountains, forest, Milky Way (drawn once)
//#include common

const float LAKE = 0.2;

void auroraColors(out vec3 lo, out vec3 hi) {
    if (palette < 0.5) { lo = vec3(0.10, 1.00, 0.55); hi = vec3(0.35, 0.25, 0.95); }
    else if (palette < 1.5) { lo = vec3(0.55, 0.30, 1.00); hi = vec3(1.00, 0.30, 0.70); }
    else if (palette < 2.5) { lo = vec3(0.00, 0.90, 1.00); hi = vec3(1.00, 0.50, 0.12); }
    else { lo = vec3(1.00, 0.35, 0.55); hi = vec3(0.55, 0.35, 1.00); }
}

vec3 scene(vec2 uv, float t, bool refl) {
    vec2 p = vec2(uv.x * aspect, uv.y);
    // night sky
    vec3 col = mix(vec3(0.035, 0.06, 0.10), vec3(0.006, 0.010, 0.030), smoothstep(LAKE, 1.0, uv.y));
    // stars
    vec2 sg = p * 90.0;
    vec2 id = floor(sg);
    float h = hash12(id);
    if (h > 0.985) {
        vec2 o = hash22(id) * 0.6 + 0.2;
        float d = length(fract(sg) - o);
        float tw = 0.7 + 0.3 * sin(t * 2.0 + h * 90.0);
        col += vec3(0.85, 0.9, 1.0) * smoothstep(0.12, 0.0, d) * (h - 0.985) / 0.015 * tw * smoothstep(LAKE + 0.1, 0.6, uv.y);
    }
    // aurora curtains
    vec3 lo, hi;
    auroraColors(lo, hi);
    vec3 ac = vec3(0.0);
    for (int i = 0; i < 7; i++) {
        float fi = float(i);
        float xx = p.x * (0.55 + fi * 0.07) + fi * 1.31 + t * 0.018 * (1.0 + fi * 0.15);
        float base = 0.50 + 0.11 * sin(xx * 1.5 + t * 0.045 + fi) + 0.08 * vnoise2(vec2(xx * 2.0 + t * 0.03, fi * 7.0)) + fi * 0.015;
        float d = uv.y - base;
        float lower = smoothstep(-0.02, 0.012, d);
        float fall = exp(-max(d, 0.0) * (3.2 + fi * 0.7));
        float rays = 0.5 + 0.5 * vnoise2(vec2(xx * 26.0 + t * 0.12, fi * 13.0 + t * 0.02));
        rays *= 0.65 + 0.35 * vnoise2(vec2(xx * 5.0 - t * 0.04, fi * 3.0));
        float s = lower * fall * rays * (1.0 - fi * 0.085);
        ac += mix(lo, hi, smoothstep(0.0, 0.28, d)) * s * 0.24;
    }
    ac *= amount;
    // hold the pointer in the sky and the lights gather there
    if (ptr.z > 0.0) {
        vec2 pd = (uv - ptr.xy) * vec2(aspect, 0.55);
        ac *= 1.0 + 1.6 * ptr.z * exp(-dot(pd, pd) * 22.0);
        ac += mix(lo, hi, clamp((uv.y - ptr.y) * 3.0 + 0.4, 0.0, 1.0)) * 0.10 * ptr.z * exp(-dot(pd, pd) * 30.0);
    }
    col += ac;
    // glow of the aurora on the horizon haze
    col += lo * 0.04 * amount * smoothstep(0.55, LAKE, uv.y);

    vec4 land = texture(backTex, vec2(uv.x, 1.0 - uv.y));
    col = col * (1.0 - land.a) + land.rgb;
    return col;
}

void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    float t = time;
    vec3 col;
    if (uv.y >= LAKE) {
        col = scene(uv, t, false);
    } else {
        // still lake: mirrored, with gentle ripples
        float depth = (LAKE - uv.y) / LAKE;
        vec2 r = vec2(uv.x, LAKE + (LAKE - uv.y) * 2.3);
        // ripples: long and low far away, broader near us, with calm patches between them
        float calm = 0.35 + 0.9 * vnoise2(vec2(uv.x * 3.0 - t * 0.02, uv.y * 22.0));
        r.x += 0.0045 * sin(uv.y * 260.0 + t * 1.3) * (0.4 + depth) * calm;
        r.y += (0.010 * (vnoise2(vec2(uv.x * aspect * 26.0, uv.y * 210.0 - t * 0.7)) - 0.5) * (0.3 + depth)) * calm;
        col = scene(r, t, true) * mix(0.7, 0.4, depth);
        col += vec3(0.02, 0.03, 0.04) * (1.0 - depth);
    }
    col = 1.0 - exp(-col * 1.4);
    col = pow(col, vec3(1.0 / 1.25));
    vec2 q = vec2((qt_TexCoord0.x - 0.5) * aspect / 0.55, (qt_TexCoord0.y - clockY) / 0.22);
    col *= 1.0 - scrim * 0.15 * exp(-dot(q, q)) * smoothstep(0.3, 0.7, dot(col, vec3(0.3, 0.59, 0.11)));
    col += (hash12(qt_TexCoord0 * res + fract(time) * 31.0) - 0.5) / 128.0;
    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
