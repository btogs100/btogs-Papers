#version 440
// Weather effects layered on top of any wallpaper (premultiplied alpha output):
// rain streaks, snow, fog, lightning, beads of water on the glass, storm darkening.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float time; float aspect; vec2 res;
    float rain; float snow; float fog; float flash; float drops; float dim; float wind;
    vec3 fogColor;
    vec2 wsize;
    float wk;
};
layout(binding = 1) uniform sampler2D water;
//#include common

float rainLayer(vec2 p, float scale, float speed, float len, float width, float seed, float amount) {
    p.x += p.y * wind * 0.35;
    vec2 st = vec2(p.x * scale, p.y * scale * 0.18 + time * speed);
    vec2 id = floor(st);
    vec2 f = fract(st);
    float h = hash12(id + seed);
    if (h > amount) return 0.0;
    float x = f.x - (0.15 + 0.7 * fract(h * 17.31));
    float y = fract(f.y + h * 5.7);
    float line = 1.0 - smoothstep(0.0, width, abs(x));
    float seg = smoothstep(0.0, 0.08, y) * (1.0 - smoothstep(len * 0.6, len, y));
    return line * seg * (0.55 + 0.45 * fract(h * 91.7));
}

float snowLayer(vec2 p, float scale, float speed, float size, float seed, float amount) {
    vec2 st = p * scale;
    st.y += time * speed;
    st.x += sin(time * 0.6 + st.y * 0.7 + seed) * 0.35 + time * wind * speed * 0.4;
    vec2 id = floor(st);
    vec2 f = fract(st) - 0.5;
    float h = hash12(id + seed);
    if (h > amount) return 0.0;
    vec2 o = (hash22(id + seed * 1.3) - 0.5) * 0.55;
    float d = length(f - o);
    float s = size * (0.6 + 0.6 * fract(h * 37.1));
    return smoothstep(s, s * 0.25, d) * (0.6 + 0.4 * fract(h * 53.3));
}

// blend "src over dst" in premultiplied space
vec4 over(vec4 dst, vec3 c, float a) { return vec4(c * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a)); }

void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec4 o = vec4(0.0, 0.0, 0.0, clamp(dim, 0.0, 0.6));

    if (fog > 0.0) {
        float n = vnoise2(vec2(uv.x * 2.2 * aspect + time * 0.015, uv.y * 3.0))
                + 0.5 * vnoise2(vec2(uv.x * 5.0 * aspect - time * 0.025, uv.y * 6.0 + 3.0));
        float f = fog * (0.5 + 0.5 * (1.0 - uv.y)) * (0.8 + 0.25 * n);
        o = over(o, fogColor, clamp(f, 0.0, 0.88));
    }
    // water on the glass: metaball drops (shaded only; the wallpaper underneath isn't ours to bend)
    if (drops > 0.0) {
        vec4 d = waterAt(water, qt_TexCoord0, wsize, wk);
        if (d.z > 0.001) {
            vec3 lt = dropLight(d, 0.3);
            o = over(o, vec3(0.0), d.z * (0.06 + lt.z * 0.5));                 // dark refracting edge
            o = over(o, vec3(0.86, 0.91, 1.0), d.z * (0.05 + 0.06 * d.w + lt.y * 0.35));
            o = over(o, vec3(1.0), d.z * lt.x * 0.9);                          // highlight
        }
    }
    if (rain > 0.0) {
        float r = rainLayer(p, 55.0, 3.4, 0.55, 0.05, 1.0, rain) * 0.12
                + rainLayer(p, 30.0, 2.2, 0.60, 0.07, 7.0, rain * 0.9) * 0.18
                + rainLayer(p, 14.0, 1.4, 0.65, 0.09, 13.0, rain * 0.6) * 0.22;
        o = over(o, vec3(0.82, 0.87, 0.95), clamp(r, 0.0, 1.0));
    }
    if (snow > 0.0) {
        float s = snowLayer(p, 34.0, 0.9, 0.10, 2.0, snow) * 0.55
                + snowLayer(p, 18.0, 0.55, 0.13, 5.0, snow * 0.8) * 0.75
                + snowLayer(p, 8.0, 0.33, 0.12, 9.0, snow * 0.45) * 0.9;
        o = over(o, vec3(0.97, 0.98, 1.0), clamp(s, 0.0, 1.0));
    }
    if (flash > 0.0) {
        float fl = flash * (0.5 + 0.5 * vnoise2(uv * vec2(3.0, 2.0) + time)) * (0.4 + 0.6 * uv.y);
        o = over(o, vec3(0.85, 0.88, 1.0), clamp(fl * 0.45, 0.0, 1.0));
    }
    fragColor = o * qt_Opacity;
}
