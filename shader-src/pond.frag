#version 440
// Koi Pond: looking down into clear water. Pebbles and koi below the surface are seen
// through the waves (refraction), with caustics; lily pads float on top and ride the waves.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float time; float aspect; vec2 res; vec2 texel;
    vec4 k0; vec4 k1; vec4 k2; vec4 k3;     // koi: x, y, heading, size (0 = none)
    float palette; float pads; float scrim; float clockY;
};
layout(binding = 1) uniform sampler2D wave;
layout(binding = 2) uniform sampler2D floorTex;      // pebbles, drawn once
vec3 floorCol(vec2 p) { return texture(floorTex, vec2(p.x / aspect, p.y)).rgb; }
//#include common

// sharp, moving light patterns on the floor
float caustics(vec2 p, float t) {
    float c = 0.0;
    vec2 q = p * 9.0;
    for (int i = 0; i < 2; i++) {
        q += vec2(sin(q.y * 0.9 + t * 0.7), cos(q.x * 0.8 - t * 0.6));
        c += pow(abs(sin(q.x) * sin(q.y)), 6.0);
        q *= 1.6;
    }
    return c;
}

// koi: body as a soft capsule along its heading, swaying tail, two fins; returns (mask, pattern)
vec2 koi(vec2 p, vec4 k, float t, float idx) {
    if (k.w <= 0.0) return vec2(0.0);
    vec2 d = p - k.xy;
    if (dot(d, d) > k.w * k.w * 1.2) return vec2(0.0);          // far from this fish
    float ca = cos(k.z), sa = sin(k.z);
    vec2 q = vec2(dot(d, vec2(ca, sa)), dot(d, vec2(-sa, ca))) / k.w;   // x along the body (head +)
    float sway = sin(t * 6.0 + idx * 2.0 - q.x * 3.0) * 0.12 * smoothstep(0.3, -1.0, q.x);
    q.y += sway;
    float body = length(vec2(q.x * 0.5, q.y * (1.0 + 0.6 * smoothstep(0.0, -1.2, q.x)))) ;
    float m = smoothstep(0.34, 0.29, body);
    // tail fin
    vec2 tq = q - vec2(-0.55, 0.0);
    float tail = smoothstep(0.03, -0.03, abs(tq.y) - (0.04 + 0.3 * smoothstep(0.0, -0.45, tq.x))) * smoothstep(-0.5, -0.4, tq.x) * step(tq.x, 0.0);
    // side fins
    vec2 fq = vec2(q.x - 0.25, abs(q.y) - 0.26);
    float fin = smoothstep(0.14, 0.1, length(fq * vec2(1.6, 1.0)));
    float mask = max(m, max(tail * 0.85, fin * 0.7));
    // orange / white / black patches
    float pat = vnoise2(q * 2.3 + idx * 7.0);
    return vec2(mask, pat);
}

vec3 koiColor(float pat, float idx) {
    vec3 orange = vec3(0.95, 0.36, 0.08), white = vec3(0.93, 0.9, 0.85), black = vec3(0.06, 0.05, 0.05);
    if (idx < 0.5) return mix(orange, white, smoothstep(0.45, 0.6, pat));
    if (idx < 1.5) return mix(white, orange, smoothstep(0.55, 0.7, pat));
    if (idx < 2.5) return mix(mix(white, black, smoothstep(0.62, 0.72, pat)), orange, smoothstep(0.35, 0.25, pat));
    return mix(vec3(0.98, 0.75, 0.2), white, smoothstep(0.5, 0.65, pat));
}

vec3 drawKoi(vec3 col, vec2 p, vec4 k, float idx, float light) {
    vec2 kq = koi(p, k, time, idx);
    if (kq.x <= 0.0) return col;
    vec3 kc = koiColor(kq.y, idx) * (0.75 + 0.3 * light);
    return mix(col, mix(kc, kc * vec3(0.7, 0.85, 0.8), 0.25), kq.x * 0.95);
}

// lily pads on the surface: (mask, shade)
vec2 lily(vec2 p, float t) {
    vec2 g = p * 2.2 + vec2(t * 0.004, t * 0.002);
    vec2 id = floor(g), f = fract(g) - 0.5;
    float h = hash12(id + 3.0);
    if (h > pads) return vec2(0.0);
    vec2 c = (hash22(id) - 0.5) * 0.4;
    vec2 q = f - c;
    float a = atan(q.y, q.x) + h * 6.28;
    float r = 0.13 + 0.08 * hash12(id + 9.0);
    float notch = smoothstep(0.0, 0.08, abs(mod(a, 6.2832) - 0.15)) ;
    float m = smoothstep(r, r - 0.01, length(q)) * mix(1.0, notch, step(length(q), r));
    float veins = 0.94 + 0.06 * smoothstep(0.6, 1.0, cos(a * 11.0));
    float rim = smoothstep(r * 0.82, r, length(q));
    float mottled = 0.85 + 0.25 * vnoise2(q * 40.0 + h * 20.0);
    return vec2(m, veins * mottled * (0.85 + 0.35 * rim));
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    // water surface slope from the wave simulation
    float hl = texture(wave, uv - vec2(texel.x, 0.0)).r, hr = texture(wave, uv + vec2(texel.x, 0.0)).r;
    float hu = texture(wave, uv - vec2(0.0, texel.y)).r, hd = texture(wave, uv + vec2(0.0, texel.y)).r;
    vec2 slope = vec2(hr - hl, hd - hu);
    vec3 n = normalize(vec3(-slope * 1.4, 1.0));

    // looking through the water: refracted floor, koi a little above it
    vec2 refr = p + n.xy * 0.05;
    vec3 col = floorCol(refr);
    float light = 0.95 + 0.35 * caustics(refr + n.xy * 0.2, time);
    col *= light;
    float depthTint = 0.55;
    // koi and their shadows on the floor
    vec2 so = refr - vec2(0.012, 0.02);
    float shadow = max(max(koi(so, k0, time, 0.0).x, koi(so, k1, time, 1.0).x), max(koi(so, k2, time, 2.0).x, koi(so, k3, time, 3.0).x));
    col *= 1.0 - shadow * 0.45;
    col = mix(col, col * vec3(0.62, 0.85, 0.78) + vec3(0.0, 0.025, 0.03), depthTint);   // greenish water
    vec2 kp = p + n.xy * 0.035;
    col = drawKoi(col, kp, k0, 0.0, light);
    col = drawKoi(col, kp, k1, 1.0, light);
    col = drawKoi(col, kp, k2, 2.0, light);
    col = drawKoi(col, kp, k3, 3.0, light);

    // surface: sky reflection grows at glancing angles, sun glints on the ripples
    float fres = pow(1.0 - n.z, 2.0) * 3.0 + 0.05;
    vec3 sky = palette < 1.5 ? vec3(0.55, 0.68, 0.78) : vec3(0.75, 0.78, 0.8);
    col = mix(col, sky, clamp(fres, 0.0, 0.6));
    vec3 L = normalize(vec3(-0.4, -0.55, 0.75));
    float spec = pow(max(dot(reflect(-L, n), vec3(0.0, 0.0, 1.0)), 0.0), 220.0);
    col += vec3(1.0, 0.97, 0.9) * spec * 1.6;

    // lily pads ride on the surface
    vec2 lp = lily(p + n.xy * 0.01, time);
    if (lp.x > 0.0) {
        vec3 pad = vec3(0.2, 0.42, 0.13) * lp.y * (0.9 + 0.2 * dot(n, normalize(vec3(-0.4, -0.5, 0.8))));
        col = mix(col * 0.7, pad, lp.x);
    }

    // soft vignette and room for the clock
    float vig = 1.0 - 0.35 * pow(length((uv - 0.5) * vec2(1.0, 1.2)), 2.0);
    col *= vig;
    col *= 1.0 - scrim * 0.25 * exp(-pow((uv.y - clockY) * 3.5, 2.0));
    col += (hash12(uv * res + fract(time)) - 0.5) / 255.0;
    fragColor = vec4(col, 1.0);
}
