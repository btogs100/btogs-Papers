#version 440
// Fireflies: a meadow at the edge of a forest on a summer night. The fireflies
// themselves are drawn on top (FirefliesScene.qml); this is the night behind them.
// The grass sways in the breeze and leans away from the pointer.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float time; float aspect; vec2 res; vec2 pointer; float palette; float glow; float scrim; float clockY;
};
//#include common

float fbm1(float x) { return vnoise2(vec2(x, 1.7)) * 0.6 + vnoise2(vec2(x * 2.3, 5.1)) * 0.28 + vnoise2(vec2(x * 5.1, 9.3)) * 0.12; }

// a row of fir trees: the top edge (y, down) of the silhouette at x
float firs(float x, float base, float hmin, float hmax, float density, float seed) {
    float cw = 1.0 / density;
    float c0 = floor(x / cw);
    float top = base;
    for (int i = -2; i <= 2; i++) {
        float c = c0 + float(i);
        float h = hash12(vec2(c, seed));
        if (h < 0.12) continue;                                  // a gap in the trees
        float cx = (c + 0.2 + 0.6 * hash12(vec2(c, seed + 1.0))) * cw;
        float th = mix(hmin, hmax, hash12(vec2(c, seed + 2.0)));
        float w = th * (0.26 + 0.08 * h);
        float k = abs(x - cx) / w;                               // 0 at the trunk, 1 at the widest branch
        if (k > 1.0) continue;
        // tiers of branches: a sawtooth on the triangle
        float yy = base - th * (1.0 - k);
        // branches come out in tiers: each tier droops outwards, then steps in again
        float tiers = fract((base - yy) / (th * 0.16) + h);
        yy += th * 0.12 * k * (1.0 - tiers) * (1.0 - tiers);
        top = min(top, yy);
    }
    return top;
}

// one layer of grass blades; returns coverage. groundY: where the blades start (y down)
float grass(vec2 p, float groundY, float height, float density, float seed, float t, vec2 ptr) {
    float cw = 1.0 / density;
    float cell = floor(p.x / cw);
    float cover = 0.0;
    for (int i = -2; i <= 2; i++) {
        float c = cell + float(i);
        float h = hash12(vec2(c, seed));
        float bx = (c + h) * cw;
        float bh = height * (0.55 + 0.6 * hash12(vec2(c, seed + 3.0)));
        float base = groundY + (hash12(vec2(c, seed + 7.0)) - 0.5) * 0.02;
        float k = (base - p.y) / bh;                       // 0 at the root, 1 at the tip
        if (k < 0.0 || k > 1.0) continue;
        float sway = sin(t * (0.9 + h * 0.6) + bx * 3.0) * 0.012 + sin(t * 2.3 + bx * 7.0) * 0.004;
        // lean away from the pointer when it's close
        float dx = bx - ptr.x, dy = (base - bh * 0.5) - ptr.y;
        float near = ptr.x > -1.0 ? exp(-(dx * dx + dy * dy) / 0.012) : 0.0;
        float lean = sway + sign(dx) * near * 0.05 + (h - 0.5) * 0.03;
        float x = bx + lean * k * k;
        float w = 0.0035 * (1.0 - k) + 0.0006;
        cover = max(cover, smoothstep(w, w * 0.4, abs(p.x - x)));
    }
    return cover;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec2 ptr = pointer.x >= 0.0 ? vec2(pointer.x * aspect, pointer.y) : vec2(-9.0);
    // sky
    vec3 top = palette < 0.5 ? vec3(0.02, 0.03, 0.08) : vec3(0.03, 0.02, 0.07);
    vec3 hor = palette < 0.5 ? vec3(0.07, 0.15, 0.2) : vec3(0.16, 0.09, 0.2);
    vec3 col = mix(top, hor, smoothstep(0.05, 0.62, uv.y));
    // stars
    vec2 sg = p * 90.0;
    vec2 sid = floor(sg);
    float sh = hash12(sid);
    if (sh > 0.985) {
        float tw = 0.6 + 0.4 * sin(time * (1.0 + sh * 3.0) + sh * 40.0);
        col += vec3(0.8, 0.85, 1.0) * smoothstep(0.08, 0.0, length(fract(sg) - 0.5)) * tw * (1.0 - smoothstep(0.2, 0.6, uv.y));
    }
    // moon and its halo
    vec2 mp = vec2(aspect * 0.78, 0.18);
    float md = length(p - mp);
    col += vec3(0.5, 0.58, 0.68) * 0.18 * exp(-md * 9.0);
    float craters = 0.88 + 0.12 * vnoise2((p - mp) * 60.0);
    col = mix(col, vec3(0.86, 0.88, 0.8) * craters, smoothstep(0.036, 0.033, md));
    // far hills
    float hills = 0.55 + 0.05 * fbm1(p.x * 1.5 + 3.0);
    col = mix(col, mix(col, vec3(0.05, 0.08, 0.11), 0.8), smoothstep(hills, hills + 0.004, uv.y));
    // two rows of fir trees: far ones paler (haze), near ones black
    float far = firs(p.x, 0.63, 0.06, 0.13, 26.0, 2.0);
    col = mix(col, mix(col, vec3(0.03, 0.05, 0.07), 0.85), smoothstep(far - 0.002, far + 0.003, uv.y));
    col += vec3(0.07, 0.11, 0.13) * 0.7 * exp(-pow((uv.y - 0.64) * 14.0, 2.0)) * (0.7 + 0.3 * vnoise2(vec2(p.x * 2.0 + time * 0.02, 1.0)));
    float nearT = firs(p.x + 3.7, 0.68, 0.09, 0.22, 14.0, 7.0);
    col = mix(col, vec3(0.01, 0.016, 0.02), smoothstep(nearT - 0.002, nearT + 0.003, uv.y));
    // mist lying over the meadow
    col += vec3(0.06, 0.09, 0.1) * 0.8 * exp(-pow((uv.y - 0.72) * 10.0, 2.0)) * (0.6 + 0.4 * vnoise2(vec2(p.x * 1.5 - time * 0.015, 4.0)));
    // meadow
    float ground = 0.74 + 0.03 * fbm1(p.x * 1.2 + 8.0);
    vec3 gcol = palette < 0.5 ? vec3(0.02, 0.05, 0.03) : vec3(0.03, 0.03, 0.05);
    col = mix(col, gcol, smoothstep(ground, ground + 0.004, uv.y));
    // grass: back to front, lit a little by the fireflies' warm glow
    float g1 = grass(p, ground + 0.01, 0.07, 260.0, 1.0, time, ptr);
    col = mix(col, vec3(0.05, 0.09, 0.08) + vec3(0.05, 0.05, 0.0) * glow, g1 * 0.9);
    float g2 = grass(p, ground + 0.12, 0.13, 170.0, 5.0, time, ptr);
    col = mix(col, vec3(0.025, 0.05, 0.04), g2);
    float g3 = grass(p, 1.02, 0.2, 110.0, 9.0, time, ptr);
    col = mix(col, vec3(0.008, 0.015, 0.01), g3);
    // a warm hint where the fireflies gather
    col *= 1.0 - scrim * 0.2 * exp(-pow((uv.y - clockY) * 3.5, 2.0));
    col += (hash12(uv * res + fract(time)) - 0.5) / 255.0;
    fragColor = vec4(col, 1.0);
}
