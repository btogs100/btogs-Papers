#version 440
// Baked sky: physically based single-scattering atmosphere (Rayleigh + Mie).
// Expensive, so it is rendered into a texture only every few minutes.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float aspect;
    float tanHalf;
    float pitch;
    vec3 sunDir;
    vec3 moonDir;
    float sunPower;
    float moonPower;
    float haze;      // 0 clear .. 1 hazy
    float overcast;  // 0 .. 1  greys out the sky
    float night;     // 0 day .. 1 full night
    float steps;     // primary steps (8..16)
};

//#include common

const float Re = 6360e3;
const float Ra = 6420e3;
const float Hr = 8.0e3;
const float Hm = 1.2e3;
const vec3 bR = vec3(5.5e-6, 13.0e-6, 22.4e-6);

float sphereFar(vec3 ro, vec3 rd, float r) {
    float b = dot(ro, rd);
    float c = dot(ro, ro) - r * r;
    float d = b * b - c;
    if (d < 0.0) return -1.0;
    return -b + sqrt(d);
}

vec3 atmosphere(vec3 rd, vec3 L, float power, float bM, float g) {
    vec3 ro = vec3(0.0, Re + 2.0, 0.0);
    float tmax = sphereFar(ro, rd, Ra);
    float n = steps;
    float ds = tmax / n;
    float mu = dot(rd, L);
    float pR = 3.0 / (16.0 * PI) * (1.0 + mu * mu);
    float gg = g * g;
    float pM = 3.0 / (8.0 * PI) * ((1.0 - gg) * (1.0 + mu * mu)) /
               ((2.0 + gg) * pow(max(1.0 + gg - 2.0 * g * mu, 1e-4), 1.5));
    vec3 sR = vec3(0.0);
    vec3 sM = vec3(0.0);
    float odR = 0.0, odM = 0.0;
    for (int i = 0; i < 16; i++) {
        if (float(i) >= n) break;
        vec3 pos = ro + rd * (ds * (float(i) + 0.5));
        float h = length(pos) - Re;
        float hr = exp(-h / Hr) * ds;
        float hm = exp(-h / Hm) * ds;
        odR += hr; odM += hm;
        float tl = sphereFar(pos, L, Ra);
        float dl = tl / 6.0;
        float lR = 0.0, lM = 0.0;
        bool lit = true;
        for (int j = 0; j < 6; j++) {
            vec3 pl = pos + L * (dl * (float(j) + 0.5));
            float hl = length(pl) - Re;
            if (hl < 0.0) { lit = false; break; }
            lR += exp(-hl / Hr) * dl;
            lM += exp(-hl / Hm) * dl;
        }
        if (lit) {
            vec3 tau = bR * (odR + lR) + bM * 1.1 * (odM + lM);
            vec3 att = exp(-tau);
            sR += att * hr;
            sM += att * hm;
        }
    }
    return power * (sR * bR * pR + sM * bM * pM * 0.14);
}

void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    vec3 rd = viewDir(uv, aspect, tanHalf, pitch);
    float below = clamp(-rd.y * 12.0, 0.0, 1.0);
    vec3 r = rd;
    r.y = max(r.y, 0.045);
    r = normalize(r);

    float bM = mix(21e-6, 90e-6, haze);
    vec3 col = vec3(0.0);
    if (sunPower > 0.0)
        col += atmosphere(r, sunDir, sunPower, bM, mix(0.76, 0.6, haze));
    if (moonPower > 0.0)
        col += atmosphere(r, moonDir, moonPower, bM, 0.76) * vec3(0.75, 0.85, 1.1);

    // Deep night base (airglow + light pollution near the horizon)
    float up = clamp(r.y, 0.0, 1.0);
    vec3 nightBase = mix(vec3(0.030, 0.042, 0.080), vec3(0.006, 0.010, 0.028), pow(up, 0.5));
    col += nightBase * night;

    // Exposure / tonemap
    vec3 c = 1.0 - exp(-col * 1.6);
    // art direction: richer, iOS-like blues
    float l0 = dot(c, vec3(0.299, 0.587, 0.114));
    c = max(mix(vec3(l0), c, 1.45), 0.0);
    c *= vec3(0.92, 0.98, 1.06);
    float hzn = exp(-max(r.y - 0.045, 0.0) * 14.0);
    float l1 = dot(c, vec3(0.299, 0.587, 0.114));
    c = mix(c, vec3(l1) * vec3(0.95, 0.99, 1.05) * 1.06, hzn * 0.55 * (1.0 - night));

    // Overcast: desaturate and flatten towards a soft grey dome
    float lum = dot(c, vec3(0.299, 0.587, 0.114));
    vec3 grey = vec3(lum) * vec3(0.96, 0.98, 1.03);
    float domeLight = mix(0.62, 0.78, up) * (1.0 - night * 0.9) + 0.02;
    vec3 overcastSky = mix(grey, vec3(domeLight) * vec3(0.93, 0.96, 1.0), 0.65);
    c = mix(c, overcastSky * mix(1.0, 0.25, night), overcast);

    // Below the horizon: soft haze fading slightly darker
    c = mix(c, c * 0.95, below);

    c = pow(max(c, 0.0), vec3(1.0 / 2.2));
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
