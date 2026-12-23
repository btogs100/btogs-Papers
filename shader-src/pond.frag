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

// Koi, in fish space: x along the body (nose at +0.55, tail root at -0.45), y across.
vec2 fishSpace(vec2 p, vec4 k, float t, float idx) {
    vec2 d = p - k.xy;
    float ca = cos(k.z), sa = sin(k.z);
    vec2 q = vec2(dot(d, vec2(ca, sa)), dot(d, vec2(-sa, ca))) / k.w;
    // the swimming wave runs down the body and grows towards the tail
    q.y += sin(t * 5.0 + idx * 2.0 + q.x * 3.6) * 0.11 * smoothstep(0.45, -1.0, q.x);
    return q;
}
float bodyHalf(float x) {               // half width of the body at x
    float u = clamp((0.55 - x) / 1.02, 0.0, 1.0);
    return 0.215 * pow(sin(3.14159 * pow(u, 0.62)), 0.75) * mix(1.0, 0.62, u) + 0.022 * step(0.5, u) * (1.0 - u) * 2.0;
}
float bodySd(vec2 q) { return abs(q.y) - bodyHalf(q.x) + 10.0 * max(0.0, abs(q.x - 0.045) - 0.505); }
float tailSd(vec2 q, float t, float idx) {
    float u = clamp((-0.40 - q.x) / 0.52, 0.0, 1.0);
    float fork = 0.030 + 0.27 * pow(u, 1.25);
    float notch = 0.92 - 0.42 * (1.0 - smoothstep(0.0, 0.24, abs(q.y)));     // V cut in the middle
    return max(abs(q.y + 0.03 * sin(t * 5.0 + idx)) - fork, max(q.x + 0.38, (u - notch) * 0.52));
}
float finSd(vec2 q, float t, float idx) {       // the pair of fans behind the gills, slowly paddling
    vec2 f = vec2(q.x - 0.23, abs(q.y) - 0.12);
    float a = 2.25 + 0.16 * sin(t * 2.2 + idx * 3.0);
    f = vec2(cos(a) * f.x + sin(a) * f.y, -sin(a) * f.x + cos(a) * f.y);
    return max(length(f * vec2(1.0, 1.75)) - 0.25, -f.x);
}
float koiShadow(vec2 p, vec4 k, float t, float idx) {
    vec2 d = p - k.xy;
    if (k.w <= 0.0 || dot(d, d) > k.w * k.w * 1.3) return 0.0;
    vec2 q = fishSpace(p, k, t, idx);
    return max(smoothstep(0.10, -0.06, bodySd(q)), 0.6 * smoothstep(0.08, -0.04, tailSd(q, t, idx)));
}
vec3 koiPattern(vec2 q, float idx) {
    vec3 orange = vec3(0.93, 0.27, 0.05), white = vec3(0.95, 0.93, 0.88), black = vec3(0.05, 0.05, 0.06);
    float a = vnoise2(q * vec2(2.7, 3.4) + idx * 7.3 + 1.0), b = vnoise2(q * vec2(3.6, 4.4) + idx * 3.1 + 20.0);
    if (idx < 0.5) return mix(white, orange, smoothstep(0.42, 0.50, a));                              // kohaku
    if (idx < 1.5) return mix(mix(white, orange, smoothstep(0.46, 0.54, a)), black, smoothstep(0.66, 0.71, b));  // sanke
    if (idx < 2.5) return mix(mix(black, orange, smoothstep(0.40, 0.48, a)), white, smoothstep(0.60, 0.67, b));  // showa
    return mix(vec3(0.98, 0.70, 0.16), vec3(1.0, 0.87, 0.52), smoothstep(0.35, 0.7, a));              // yamabuki (gold)
}
vec3 drawKoi(vec3 col, vec2 p, vec4 k, float idx, float light) {
    vec2 d = p - k.xy;
    if (k.w <= 0.0 || dot(d, d) > k.w * k.w * 1.3) return col;
    vec2 q = fishSpace(p, k, time, idx);
    float aa = 0.9 / (res.y * k.w);
    vec3 finC = idx > 2.5 ? vec3(1.0, 0.80, 0.42) : idx > 1.5 ? vec3(0.62, 0.60, 0.60) : vec3(0.97, 0.90, 0.84);
    // fins: see-through, with rays
    float td = tailSd(q, time, idx);
    float ray = 0.72 + 0.28 * cos(atan(q.y, -q.x - 0.22) * 42.0);
    col = mix(col, finC * ray * (0.65 + 0.35 * light), smoothstep(aa, -aa, td) * (0.86 - 0.42 * clamp((-0.40 - q.x) / 0.52, 0.0, 1.0)));
    float fd = finSd(q, time, idx);
    float fray = 0.72 + 0.28 * cos(atan(abs(q.y) - 0.12, 0.23 - q.x) * 34.0);
    col = mix(col, finC * fray * (0.65 + 0.35 * light), smoothstep(aa, -aa, fd) * 0.62);
    // body
    float bd = bodySd(q);
    float m = smoothstep(aa, -aa, bd);
    if (m > 0.0) {
        float hw = max(bodyHalf(q.x), 0.01);
        float v = q.y / hw;                                          // -1 .. 1 across
        float dome = sqrt(max(0.0, 1.0 - v * v));
        vec3 c = koiPattern(q, idx);
        // scales, fading towards the head
        vec2 sg = vec2(q.x * 17.0, v * 4.5);
        sg.y += 0.5 * mod(floor(sg.x), 2.0);
        vec2 sf = fract(sg) - vec2(0.0, 0.5);
        c *= 1.0 - 0.17 * smoothstep(0.62, 0.95, length(sf * vec2(1.0, 1.1))) * smoothstep(0.34, 0.15, q.x);
        c *= 0.50 + 0.58 * dome;                                      // round body
        c *= 1.0 - 0.28 * smoothstep(0.03, 0.0, abs(q.x - 0.29 - 0.05 * v * v)) * step(0.25, abs(v));   // gill edge
        c = mix(c, finC * 0.92, 0.55 * smoothstep(0.022, 0.0, abs(q.y)) * smoothstep(0.24, 0.14, q.x) * smoothstep(-0.32, -0.2, q.x)); // dorsal fin
        c *= 0.76 + 0.30 * light;
        c += vec3(0.9, 0.95, 1.0) * 0.20 * smoothstep(0.30, 0.0, abs(v + 0.30)) * smoothstep(-0.4, 0.1, q.x); // wet sheen
        float eye = length(vec2(q.x - 0.415, abs(q.y) - 0.118));
        c = mix(c, vec3(0.02), smoothstep(0.034, 0.022, eye));
        c += 0.8 * smoothstep(0.012, 0.004, length(vec2(q.x - 0.423, abs(q.y) - 0.122)));
        col = mix(col, mix(c, c * vec3(0.74, 0.90, 0.86), 0.30), m);
    }
    return col;
}

// lily pads float on the surface, some with a flower. rgb, a = coverage (premultiplied nowhere)
float padShape(vec2 q, float a, float r) {
    float edge = r * (1.0 + 0.020 * sin(a * 7.0) + 0.014 * sin(a * 13.0 + 2.0));
    float cut = abs(mod(a + 3.14159, 6.28318) - 3.14159);              // the wedge
    return max(length(q) - edge, (0.16 - cut) * length(q));
}
vec4 lily(vec2 p, float t, float aa) {
    vec2 g = p * 2.2 + vec2(t * 0.004, t * 0.002);
    vec2 id = floor(g), f = fract(g) - 0.5;
    float h = hash12(id + 3.0);
    if (h > pads) return vec4(0.0);
    vec2 q = f - (hash22(id) - 0.5) * 0.36;
    float rot = h * 40.0 + 0.05 * sin(t * 0.4 + h * 9.0);
    float a = atan(q.y, q.x) + rot;
    float r = 0.13 + 0.08 * hash12(id + 9.0);
    vec4 o = vec4(0.0);
    float d = padShape(q, a, r);
    float m = smoothstep(aa, -aa, d);
    if (m > 0.0) {
        float k = length(q) / r;
        vec3 c = mix(vec3(0.175, 0.36, 0.115), vec3(0.30, 0.50, 0.17), smoothstep(0.1, 1.0, k));
        c *= 0.82 + 0.36 * vnoise2(q * 34.0 + h * 20.0);
        float vein = abs(fract(a * 11.0 / 6.28318 + 0.5) - 0.5) * k;    // distance to the nearest vein
        c += vec3(0.10, 0.13, 0.06) * smoothstep(0.045, 0.0, vein) * smoothstep(1.0, 0.5, k);
        c = mix(c, vec3(0.42, 0.24, 0.12), 0.55 * smoothstep(0.90, 1.0, k));    // reddish rim
        c *= 0.88 + 0.22 * dot(normalize(q + 1e-4), vec2(-0.62, -0.78)) * k;
        o = vec4(c, m);
    }
    if (fract(h * 71.0) > 0.42 && r > 0.145) {                             // a water lily in bloom
        vec2 fq = q - r * 0.52 * vec2(cos(h * 90.0), sin(h * 90.0));
        float fr = length(fq), fa = atan(fq.y, fq.x) + h * 7.0;
        o.rgb *= 1.0 - 0.42 * smoothstep(0.105, 0.05, length(fq - 0.012)) * o.a;
        for (int i = 0; i < 3; i++) {
            float R = 0.082 - 0.021 * float(i);
            float pet = R * (0.52 + 0.48 * pow(abs(cos(fa * 4.0 + float(i) * 0.79)), 0.55));
            float pm = smoothstep(aa, -aa, fr - pet);
            vec3 pc = mix(vec3(1.0, 0.95, 0.97), vec3(0.93, 0.52, 0.69), smoothstep(0.15, 1.0, fr / R)) * (0.80 + 0.09 * float(i));
            pc *= 0.86 + 0.14 * smoothstep(0.0, 0.35, abs(cos(fa * 4.0 + float(i) * 0.79)));
            o = vec4(mix(o.rgb, pc, pm), max(o.a, pm));
        }
        o.rgb = mix(o.rgb, vec3(0.99, 0.78, 0.22) * (0.8 + 0.3 * vnoise2(fq * 260.0)), smoothstep(0.024, 0.017, fr));
    }
    return o;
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
    float shadow = max(max(koiShadow(so, k0, time, 0.0), koiShadow(so, k1, time, 1.0)), max(koiShadow(so, k2, time, 2.0), koiShadow(so, k3, time, 3.0)));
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

    // lily pads ride on the surface; their shadow falls on the floor
    float laa = 1.5 * 2.2 / res.y;
    vec4 lp = lily(p + n.xy * 0.01, time, laa);
    if (lp.a > 0.0) col = mix(col, lp.rgb * (0.88 + 0.24 * dot(n, normalize(vec3(-0.4, -0.5, 0.8)))), lp.a);
    if (lp.a < 1.0) {
        vec4 ls = lily(p - vec2(0.022, 0.034), time, 0.035);
        col *= 1.0 - 0.42 * ls.a * (1.0 - lp.a);
    }

    // soft vignette and room for the clock
    float vig = 1.0 - 0.35 * pow(length((uv - 0.5) * vec2(1.0, 1.2)), 2.0);
    col *= vig;
    col *= 1.0 - scrim * 0.25 * exp(-pow((uv.y - clockY) * 3.5, 2.0));
    col += (hash12(uv * res + fract(time)) - 0.5) / 255.0;
    fragColor = vec4(col, 1.0);
}
