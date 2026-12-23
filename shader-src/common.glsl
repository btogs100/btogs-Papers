// shared helpers (inlined by build script)
const float PI = 3.14159265;
vec3 viewDir(vec2 p01, float aspect, float tanHalf, float pitch) {
    vec2 p = (p01 - 0.5) * 2.0;
    p.x *= aspect;
    vec3 d = normalize(vec3(p.x * tanHalf, p.y * tanHalf, 1.0));
    float c = cos(pitch), s = sin(pitch);
    return vec3(d.x, d.y * c + d.z * s, -d.y * s + d.z * c);
}
float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}
float hash13(vec3 p3) {
    p3 = fract(p3 * 0.1031);
    p3 += dot(p3, p3.zyx + 31.32);
    return fract((p3.x + p3.y) * p3.z);
}
float vnoise2(vec2 x) {
    vec2 i = floor(x); vec2 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash12(i), b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0)), d = hash12(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float vnoise3(vec3 x) {
    vec3 i = floor(x); vec3 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash13(i + vec3(0,0,0)), hash13(i + vec3(1,0,0)), f.x),
                   mix(hash13(i + vec3(0,1,0)), hash13(i + vec3(1,1,0)), f.x), f.y),
               mix(mix(hash13(i + vec3(0,0,1)), hash13(i + vec3(1,0,1)), f.x),
                   mix(hash13(i + vec3(0,1,1)), hash13(i + vec3(1,1,1)), f.x), f.y), f.z);
}

// ---------------------------------------------------------------------------------
// Water on glass, as metaballs. Every drop is a soft "field" built from a few uneven
// blobs; where fields add up past a threshold there is water. So drops are never
// perfect circles, neighbours melt together when they touch, and running drops
// swallow the small beads in their way and leave a trail of new ones.
// p: (x * aspect, y) with y pointing up. px: one screen pixel in p units.
// Returns xy = slope of the water surface (for refraction and lighting),
//         z  = coverage (antialiased), w = thickness 0..1.  trail: wiped path behind runners.
// G: field gradient (for antialiasing). N: gradient times blob size, so the drop's
// shape (and its edge angle) is the same for big and small drops, like real water.
vec2 dropN;
float dropBall(vec2 d, float R, inout vec2 G) {
    float x = dot(d, d) / (R * R);
    if (x >= 1.0) return 0.0;
    float a = 1.0 - x;
    vec2 g = -6.0 * a * a * d / (R * R);
    G += g;
    dropN += g * R;
    return a * a * a;
}

vec4 glassDrops(vec2 p, float t, float amount, float px, out float trail) {
    float F = 0.0;
    vec2 G = vec2(0.0);
    dropN = vec2(0.0);
    trail = 0.0;

    // beads that form, sag a little, and evaporate. Jittered grid; a drop never reaches
    // further than ~0.62 cells from its centre, so only the 2x2 nearest cells can touch p.
    const float S = 11.0;
    vec2 gp = p * S;
    vec2 base = floor(gp - 0.5);
    for (int j = 0; j <= 1; j++) {
        for (int i = 0; i <= 1; i++) {
            vec2 id = base + vec2(float(i), float(j));
            float h = hash12(id + 11.0);
            if (h > amount * 0.6 + 0.04) continue;
            vec2 c = (id + 0.2 + 0.6 * hash22(id + 2.0)) / S;
            vec2 pc = p - c;
            // nothing of this drop (even its biggest lobes) can reach this pixel: skip the rest
            if (dot(pc, pc) > 0.42 / (S * S)) continue;
            float life = fract(t * (0.010 + 0.016 * fract(h * 31.0)) + h * 13.0);
            float grow = smoothstep(0.0, 0.3, life) * (1.0 - smoothstep(0.82, 1.0, life));
            if (grow <= 0.0) continue;
            float sz = fract(h * 7.31);
            float R = (0.2 + 0.45 * sz * sz * sz) / S * sqrt(grow);
            vec2 j2 = hash22(id + 5.0) - 0.5;
            F += dropBall(pc, R, G);
            // second, smaller lobe: uneven outline, weighted downward (gravity)
            F += 0.8 * dropBall(p - c - vec2(j2.x * 0.7, -abs(j2.y) * 0.6 - 0.15) * R, R * (0.55 + 0.25 * fract(h * 3.7)), G) ;
            // occasional tiny satellite droplet
            if (fract(h * 17.0) < 0.35)
                F += dropBall(p - c - vec2(j2.y, j2.x) * R * 1.3, R * 0.3, G);
        }
    }

    // runners: big drops that stop and go down the glass, leaving beads behind
    const float C = 5.0;
    // each runner stays inside its own lane (wobble + size < half a lane), so one lane per pixel
    {
        float k = floor(p.x * C);
        float h = hash12(vec2(k, 3.7));
        if (h < amount * 0.7) {
        float period = 6.0 + 8.0 * fract(h * 9.1);
        float cyc = t / period + h * 5.0;
        float ph = fract(cyc);
        float m = ph + 0.035 * sin(ph * 29.0 + h * 10.0);       // stop-and-go
        float y = 1.15 - 1.35 * m;
        float wob = 0.16 / C;
        float x = (k + 0.5) / C + wob * sin(m * 6.0 + h * 6.0) + 0.3 * wob * sin(m * 23.0 + h);
        float R = 0.026 + 0.016 * fract(h * 3.3);
        if (abs(p.y - y) < R * 1.6) {
            F += dropBall(p - vec2(x, y), R, G);
            F += 0.9 * dropBall(p - vec2(x, y - R * 0.45), R * 0.82, G);   // heavier bottom: teardrop
        }
        float above = p.y - y;
        if (above > 0.0 && above < 0.55) {
            float my = (1.15 - p.y) / 1.35;                       // where the runner was at this height
            float tx = (k + 0.5) / C + wob * sin(my * 6.0 + h * 6.0) + 0.3 * wob * sin(my * 23.0 + h);
            float fade = 1.0 - above / 0.55;
            trail = max(trail, (1.0 - smoothstep(0.6, 1.0, abs(p.x - tx) / (R * 0.9))) * fade);
            float stepY = 0.024;
            float n = floor(above / stepY + 0.5);
            float bh = hash12(vec2(k * 7.0 + floor(cyc), n));
            if (n > 0.5 && bh < 0.5) {
                float by = y + n * stepY;
                float bmy = (1.15 - by) / 1.35;
                float bx = (k + 0.5) / C + wob * sin(bmy * 6.0 + h * 6.0) + 0.3 * wob * sin(bmy * 23.0 + h);
                float br = R * (0.22 + 0.25 * fract(bh * 9.0)) * (0.4 + 0.6 * (1.0 - (by - y) / 0.55));
                F += dropBall(p - vec2(bx + (bh - 0.25) * R * 0.5, by), br, G);
            }
        }
        }
    }

    const float T = 0.32;
    float aa = length(G) * px + 1e-4;
    float cover = smoothstep(T - aa, T + aa, F);
    return vec4(dropN, cover, clamp((F - T) / 0.8, 0.0, 1.0));
}

// Light a drop: n from the field slope. Returns (highlight, caustic, rim) for the caller to mix.
vec3 dropLight(vec4 d, float slopeScale) {
    // water sits on glass as a dome (flat top, steep edge): height ~ sqrt(field - threshold)
    float e = max(d.w * 0.8, 0.015);
    vec2 slope = d.xy * slopeScale * 0.5 / sqrt(e);
    vec3 n = normalize(vec3(-slope, 1.0));
    float rim = smoothstep(0.25, 0.85, 1.0 - n.z);            // steep edge = dark (light bends away)
    vec3 L = normalize(vec3(-0.45, 0.6, 0.65));              // light from the upper left
    float spec = pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 120.0);
    // light focused into a thin bright crescent along the lower edge
    float caustic = smoothstep(0.1, 0.5, -n.y) * smoothstep(0.15, 0.6, 1.0 - n.z) * (1.0 - smoothstep(0.85, 1.0, 1.0 - n.z));
    return vec3(spec, caustic, rim);
}

// ---------------------------------------------------------------------------------
// Simulated water (GlassWater.qml paints every drop as a soft blob into a small texture;
// where blobs add up past a threshold there is water). Smooth B-spline filtering keeps
// the outline and the lighting free of blocky texels when the texture is scaled up.
float bsplineA(sampler2D t, vec2 uv, vec2 ts) {
    vec2 p = uv * ts - 0.5;
    vec2 f = fract(p);
    p -= f;
    vec4 nx = vec4(1.0, 2.0, 3.0, 4.0) - f.x;
    vec4 sx = nx * nx * nx;
    vec4 wx = vec4(sx.x, sx.y - 4.0 * sx.x, sx.z - 4.0 * sx.y + 6.0 * sx.x, 0.0);
    wx.w = 6.0 - wx.x - wx.y - wx.z;
    vec4 ny = vec4(1.0, 2.0, 3.0, 4.0) - f.y;
    vec4 sy = ny * ny * ny;
    vec4 wy = vec4(sy.x, sy.y - 4.0 * sy.x, sy.z - 4.0 * sy.y + 6.0 * sy.x, 0.0);
    wy.w = 6.0 - wy.x - wy.y - wy.z;
    wx /= 6.0; wy /= 6.0;
    vec4 c = p.xxyy + vec2(-0.5, 1.5).xyxy;
    vec4 s = vec4(wx.xz + wx.yw, wy.xz + wy.yw);
    vec4 o = (c + vec4(wx.yw, wy.yw) / s) / ts.xxyy;
    float s0 = texture(t, o.xz).a, s1 = texture(t, o.yz).a, s2 = texture(t, o.xw).a, s3 = texture(t, o.yw).a;
    float ax = s.x / (s.x + s.y), ay = s.z / (s.z + s.w);
    return mix(mix(s3, s2, ax), mix(s1, s0, ax), ay);
}
// uv: texture coordinates (y down). ts: texture size. k: texels per screen pixel.
// Returns xy = slope of the water (y up, for dropLight), z = coverage, w = thickness.
vec4 waterAt(sampler2D w, vec2 uv, vec2 ts, float k) {
    if (texture(w, uv).a < 0.1) return vec4(0.0);
    vec2 e = 1.0 / ts;
    float f = bsplineA(w, uv, ts);
    float fx = bsplineA(w, uv + vec2(e.x, 0.0), ts) - bsplineA(w, uv - vec2(e.x, 0.0), ts);
    float fy = bsplineA(w, uv + vec2(0.0, e.y), ts) - bsplineA(w, uv - vec2(0.0, e.y), ts);
    const float T = 0.3;
    vec2 g = vec2(fx, -fy) * 0.5;                  // field change per texel
    float aa = length(g) * k + 0.004;              // about one screen pixel of soft edge
    return vec4(g * 9.0, smoothstep(T - aa, T + aa, f), clamp((f - T) / 0.6, 0.0, 1.0));
}

// ---------------------------------------------------------------------------------
// Landscape helpers for backdrops that are drawn once (so they can afford detail).
float fbm2(vec2 p) {
    float s = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++) { s += a * vnoise2(p); p = p * 2.03 + 17.3; a *= 0.5; }
    return s;
}
// A row of fir trees standing on baseY (y grows downward). Returns coverage of the trees in x,
// and how far up the tree this point is (0 foot .. 1 tip) in y. px: one pixel in p units.
vec2 firRow(vec2 p, float baseY, float hmin, float hmax, float density, float seed, float px) {
    float cw = 1.0 / density, c0 = floor(p.x / cw);
    vec2 r = vec2(0.0);
    for (int i = -4; i <= 4; i++) {
        float c = c0 + float(i);
        float h = hash12(vec2(c, seed));
        if (h < 0.05) continue;
        float cx = (c + 0.1 + 0.8 * hash12(vec2(c, seed + 1.0))) * cw;
        float th = mix(hmin, hmax, pow(hash12(vec2(c, seed + 2.0)), 1.1));
        float v = (baseY - p.y) / th;
        if (v < -0.05 || v > 1.0) continue;
        float d = p.x - cx + 0.012 * th * sin(v * 9.0 + h * 20.0);
        float side = d < 0.0 ? 0.0 : 0.5;
        // boughs: every tier spreads and droops downwards, then steps back in; left and right differ
        float u = 1.0 - v;
        float tiers = 9.0 + 5.0 * h;
        float k = u * tiers + side + 0.35 * vnoise2(vec2(u * 11.0, c + side * 7.0));
        float tier = fract(k);
        float len = 0.75 + 0.5 * hash12(vec2(floor(k), c + side * 13.0));
        float w = th * (0.23 + 0.08 * h) * pow(u, 0.85) * mix(0.40, 1.0, tier * tier) * len;
        w += th * 0.012 * (vnoise2(vec2(p.y / th * 150.0, c + side)) - 0.5);      // needles
        w = max(w, th * 0.006 * u);
        if (v < 0.05) w = th * 0.012;                                             // trunk
        float m = smoothstep(px, -px, abs(d) - w);
        if (m > r.x) r = vec2(m, v);
    }
    return r;
}
