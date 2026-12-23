#version 440
// Zen Garden: everything lying on the sand (stones, moss, petals) with its shadows, on a
// see-through layer. Only redrawn when a stone moves, so raking stays cheap.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float aspect; vec2 res;
    vec4 s0; vec4 s1; vec4 s2;      // stones: x, y (0..1), size, lift (while carried)
    float petals;
};
//#include common

void shade(inout vec4 o, float k) { k = clamp(k, 0.0, 1.0); o.rgb *= 1.0 - k; o.a = o.a + (1.0 - o.a) * k; }
void put(inout vec4 o, vec3 c, float k) { k = clamp(k, 0.0, 1.0); o = vec4(mix(o.rgb, c, k), o.a + (1.0 - o.a) * k); }
vec3 stone(int i) {
    vec4 s = i == 0 ? s0 : i == 1 ? s1 : s2;
    return vec3(s.x * aspect, s.y, s.z);
}
float lift(int i) { return i == 0 ? s0.w : i == 1 ? s1.w : s2.w; }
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


void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec3 L = normalize(vec3(-0.62, -0.5, 0.6));      // same sun as in sand.frag
    vec4 o = vec4(0.0);
    // soft shade of maple leaves from a tree outside the picture
    vec2 lpv = p * vec2(9.0, 10.0) + vec2(0.0, 1.3);
    float leaves = smoothstep(0.40, 0.62, fbm2(lpv + 0.8 * vec2(vnoise2(p * 21.0), vnoise2(p * 21.0 + 9.0))));
    float under = smoothstep(0.95, 0.15, length((uv - vec2(1.02, -0.04)) * vec2(1.25, 1.0)));
    shade(o, 0.24 * leaves * under);

    // stones, their moss, and the shadows they cast on the sand
    for (int i = 0; i < 3; i++) {
        float hh;
        vec3 s = stone(i);
        float up = lift(i);
        // a tight dark contact shadow and a longer soft one
        float ds = stoneSd(p + L.xy * (0.012 + 0.05 * up) * (0.6 + s.z * 9.0), i, hh);
        shade(o, (0.42 - 0.15 * up) * smoothstep(0.016 + 0.03 * up, -0.012, ds));
        float d = stoneSd(p + vec2(0.0, 0.035 * up), i, hh);
        if (up < 0.01) shade(o, 0.35 * smoothstep(0.010, 0.0, d));
        // moss creeping onto the sand around the foot
        float creep = smoothstep(0.024, 0.004, d + 0.016 * vnoise2(p * 42.0 + float(i))) * (1.0 - up) * smoothstep(0.35, 0.6, vnoise2(p * 13.0 + float(i) * 4.0));
        put(o, vec3(0.24, 0.31, 0.12) * (0.55 + 0.75 * vnoise2(p * 230.0)), creep * 0.9);
        if (d < 0.004) {
            vec2 pp = p + vec2(0.0, 0.035 * up);
            vec2 q = (pp - s.xy) / s.z;
            pp -= s.xy;                                   // the texture belongs to the stone and moves with it
            // chiselled facets (big planes) + fine roughness
            vec2 fq = q * 1.9 + float(i) * 4.0;
            float e = 0.05;
            float f0 = fbm2(fq);
            vec2 facet = vec2(fbm2(fq + vec2(e, 0.0)) - f0, fbm2(fq + vec2(0.0, e)) - f0) / e;
            vec2 rq = pp * 150.0;
            vec2 rough = vec2(vnoise2(rq) - vnoise2(rq + vec2(1.0, 0.0)), vnoise2(rq) - vnoise2(rq + vec2(0.0, 1.0)));
            vec3 sn = normalize(vec3(q * 1.15 - facet * 0.9 + rough * 0.28, hh * 1.1 + 0.18));
            float tex = fbm2(pp * 38.0 + float(i) * 5.0);
            vec3 rock = mix(vec3(0.25, 0.25, 0.26), vec3(0.58, 0.56, 0.53), smoothstep(0.2, 0.8, tex));
            rock = mix(rock, vec3(0.44, 0.36, 0.28), 0.45 * smoothstep(0.55, 0.75, vnoise2(pp * 12.0 + 7.0)));   // iron stain
            float crack = smoothstep(0.018, 0.0, abs(fbm2(q * 1.5 + float(i) * 9.0 + 0.5 * fbm2(q * 4.0)) - 0.47));
            rock *= 1.0 - 0.40 * crack;
            rock = mix(rock, vec3(0.70, 0.72, 0.62), 0.55 * smoothstep(0.62, 0.68, fbm2(pp * 24.0 + 3.0 + float(i))));    // lichen
            float moss = smoothstep(0.50, 0.68, fbm2(pp * 13.0 + float(i) * 3.0) * 0.75 + 0.28 * (0.5 + 0.5 * q.y));
            rock = mix(rock, vec3(0.25, 0.35, 0.11) * (0.5 + 0.9 * vnoise2(pp * 210.0)), moss);
            float dl = max(0.0, dot(sn, L));
            vec3 rc = rock * (vec3(0.24, 0.26, 0.31) + vec3(1.20, 1.12, 0.98) * dl);
            rc *= 0.62 + 0.38 * smoothstep(0.0, 0.5, hh);                    // darker where it meets the ground
            rc += vec3(1.0, 0.94, 0.84) * pow(max(0.0, dot(reflect(-L, sn), vec3(0.0, 0.0, 1.0))), 14.0) * 0.16 * (1.0 - moss);
            put(o, rc, smoothstep(0.0022, -0.0022, d));
        }
    }
    // fallen cherry petals
    if (petals > 0.0) {
        vec2 g = p * 7.5;
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
            vec2 id = floor(g) + vec2(float(i), float(j));
            float h = hash12(id + 61.0);
            if (h > petals * 0.22) continue;
            vec2 c = (id + hash22(id + 8.0)) / 7.5;
            float an = h * 97.0 * 6.28, ca = cos(an), sa = sin(an);
            vec2 q = p - c;
            vec2 qs = q + L.xy * 0.004;
            q = vec2(ca * q.x + sa * q.y, -sa * q.x + ca * q.y) / 0.0135;
            qs = vec2(ca * qs.x + sa * qs.y, -sa * qs.x + ca * qs.y) / 0.0135;
            // a petal: an egg with a small notch at the wide end
            float pd = length(q * vec2(1.0, 1.55 - 0.35 * q.x)) - 0.86 + 0.42 * smoothstep(0.16, 0.0, abs(q.y)) * smoothstep(0.45, 0.9, q.x);
            float ps = length(qs * vec2(1.0, 1.55 - 0.35 * qs.x)) - 0.86;
            float pa = 1.2 / (res.y * 0.0135);
            shade(o, 0.30 * smoothstep(0.3, -0.2, ps));
            vec3 pc = mix(vec3(0.99, 0.86, 0.89), vec3(0.93, 0.60, 0.70), smoothstep(0.4, -0.8, q.x)) * (0.90 + 0.16 * q.y);
            pc *= 1.0 - 0.10 * smoothstep(0.10, 0.0, abs(q.y));
            put(o, pc, smoothstep(pa, -pa, pd));
        }
    }
    fragColor = o;
}
