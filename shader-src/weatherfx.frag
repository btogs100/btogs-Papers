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
};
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
    if (drops > 0.0) {
        vec2 gp = p * 9.0;
        vec2 id = floor(gp);
        vec2 f = fract(gp);
        float h = hash12(id + 11.0);
        float life = fract(time * (0.015 + 0.02 * h) + h * 13.0);
        float on = smoothstep(0.0, 0.08, life) * (1.0 - smoothstep(0.75, 0.95, life));
        if (h < drops * 0.45 && on > 0.0) {
            vec2 c = 0.25 + hash22(id + 2.0) * 0.5;
            float r = mix(0.05, 0.13, fract(h * 7.0)) * (0.6 + 0.4 * on);
            vec2 d = (f - c) / r;
            float r2 = dot(d, d);
            if (r2 < 1.0) {
                float body = (1.0 - smoothstep(0.8, 1.0, r2)) * on;
                float rim = smoothstep(0.5, 1.0, r2);
                float spec = smoothstep(0.32, 0.0, length(d - vec2(-0.32, 0.38)));
                float low = smoothstep(0.45, 0.0, length(d - vec2(0.1, -0.55)));
                o = over(o, vec3(0.0), body * rim * 0.28);              // darker edge
                o = over(o, vec3(0.85, 0.9, 1.0), body * (0.06 + low * 0.18)); // light caught inside
                o = over(o, vec3(1.0), body * spec * 0.6);               // highlight
            }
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
