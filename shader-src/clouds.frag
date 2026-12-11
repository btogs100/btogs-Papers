#version 440
// Baked volumetric clouds: ray-marched through a 3D noise slab with
// light marching toward the sun (or moon). Rendered rarely into a texture,
// slightly wider than the screen so it can drift sideways for free.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float aspect;
    float tanHalf;
    float pitch;
    float widthScale;   // texture covers screen-u in [0, widthScale]
    vec3 lightDir;
    vec3 lightColor;
    vec3 ambTop;
    vec3 ambBottom;
    vec3 hazeColor;
    float coverage;     // 0..1
    float thickness;    // density multiplier
    float darkness;     // storm darkening 0..1
    vec2 wind;          // world offset (km)
    float evolve;       // slow shape evolution
    float steps;        // 12..40
    float octaves;      // 2..4 noise detail (quality)
    float lightSteps;   // 2..4 shadow samples (quality)
};

//#include common

const float BASE = 1.5;   // km
const float TOP  = 3.6;   // km

float fbm3(vec3 p, int oct) {
    float a = 0.5, s = 0.0, n = 0.0;
    for (int i = 0; i < 5; i++) {
        if (i >= oct) break;
        s += a * vnoise3(p);
        n += a;
        p = p * 2.03 + vec3(1.7, 9.2, 3.1);
        a *= 0.5;
    }
    return s / n;
}

float density(vec3 w, int oct) {
    float hf = clamp((w.y - BASE) / (TOP - BASE), 0.0, 1.0);
    // large scale weather map -> cloud fields and gaps
    float field = vnoise2(w.xz * 0.05 + vec2(3.1, 7.7));
    vec3 q = w * vec3(0.42, 0.7, 0.42);
    q.y += evolve;
    float shape = fbm3(q, oct);
    float base = shape * 0.72 + field * 0.28;
    float cov = clamp(coverage, 0.02, 1.0);
    // remap: low coverage keeps only the peaks, full coverage keeps the structure
    float d = clamp((base - (1.0 - cov) * 0.62 - 0.12) / (0.42 * cov + 0.05), 0.0, 1.0);
    // cumulus profile: flat-ish base, rounded tops (tops climb where density is high)
    float prof = smoothstep(0.0, 0.1, hf) * (1.0 - smoothstep(0.25 + 0.65 * d, 0.3 + 0.7 * d, hf));
    d *= prof;
    // erode edges with fine detail for crisp, cauliflower borders
    if (oct > 3 && d > 0.0 && d < 0.75) {
        float det = vnoise3(q * 4.1 + 2.3);
        d = max(0.0, d - (1.0 - d) * det * 0.5);
    }
    return d * thickness;
}

float hg(float mu, float g) {
    float gg = g * g;
    return (1.0 - gg) / (4.0 * PI * pow(max(1.0 + gg - 2.0 * g * mu, 1e-4), 1.5));
}

void main() {
    vec2 uv = vec2(qt_TexCoord0.x * widthScale, 1.0 - qt_TexCoord0.y);
    vec3 rd = viewDir(uv, aspect, tanHalf, pitch);
    if (rd.y < 0.004 || coverage < 0.01) { fragColor = vec4(0.0); return; }

    float t0 = BASE / rd.y;
    float t1 = TOP / rd.y;
    float far = 1.0 - smoothstep(30.0, 85.0, t0);
    if (far <= 0.0) { fragColor = vec4(0.0); return; }
    t1 = min(t1, t0 + 9.0);
    float n = steps;
    float dt = (t1 - t0) / n;
    float t = t0 + dt * hash12(qt_TexCoord0 * 913.7);

    float mu = dot(rd, lightDir);
    float phase = mix(hg(mu, 0.65), hg(mu, -0.2), 0.35) * 4.0 * PI;
    float absorb = mix(2.2, 3.6, darkness);
    vec3 off = vec3(wind.x, 0.0, wind.y);

    float T = 1.0;
    vec3 col = vec3(0.0);
    for (int i = 0; i < 40; i++) {
        if (float(i) >= n || T < 0.02) break;
        vec3 w = rd * t + off;
        float d = density(w, int(octaves));
        if (d > 0.002) {
            // light march toward the light
            float ld = 0.0;
            vec3 lp = w;
            float ls = 1.28 / lightSteps;
            for (int j = 0; j < 4; j++) {
                if (float(j) >= lightSteps) break;
                lp += lightDir * ls;
                ld += density(lp, 2) * ls;
            }
            float hf = clamp((w.y - BASE) / (TOP - BASE), 0.0, 1.0);
            float beer = exp(-ld * absorb * 1.5) + 0.25 * exp(-ld * absorb * 0.35);
            float powder = 1.0 - exp(-d * 4.0);
            vec3 direct = lightColor * beer * mix(0.45, 1.0, powder) * phase;
            vec3 amb = mix(ambBottom, ambTop, hf * hf) * (1.0 - 0.3 * d);
            vec3 S = (direct + amb) * (1.0 - darkness * 0.55);
            float dT = exp(-d * dt * absorb);
            col += T * (1.0 - dT) * S;
            T *= dT;
        }
        t += dt;
    }
    float alpha = (1.0 - T);
    vec3 c = col / max(alpha, 1e-4);
    c = 1.0 - exp(-c * 1.15);
    // distance haze: far clouds melt into the horizon
    float hz = smoothstep(14.0, 80.0, t0);
    c = mix(c, pow(hazeColor, vec3(1.0 / 2.2)) * 0.0 + hazeColor, hz * 0.6);
    alpha *= far;
    c = pow(max(c, 0.0), vec3(1.0 / 2.2));
    fragColor = vec4(c * alpha, alpha) * qt_Opacity;
}
