#version 440
// Snow that settles on the top edges of the clock's letters, and raindrops that
// splash and bounce off them. The clock face is passed in as a mask texture; this
// item covers the face plus a margin around it (pad, in pixels).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    vec2 size;      // this item, px
    vec2 pad;       // margin around the face, px
    float depth;    // 0..1 settled snow
    float maxSnow;  // px of snow at depth 1
    float rain;     // 0..1
    float time;
    float unit;     // render scale: pixel sizes below are in screen pixels * unit
};
layout(binding = 1) uniform sampler2D mask;
//#include common

float solid(vec2 px) {          // px in this item's coordinates; soft edge for smooth outlines
    vec2 f = px - pad;
    vec2 fs = size - 2.0 * pad;
    if (f.x < 0.0 || f.y < 0.0 || f.x > fs.x || f.y > fs.y) return 0.0;
    return smoothstep(0.25, 0.65, texture(mask, f / fs).a);
}

vec4 over(vec4 dst, vec3 c, float a) { return vec4(c * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a)); }

void main() {
    vec2 px = qt_TexCoord0 * size;          // y grows downward
    vec4 o = vec4(0.0);
    float self = solid(px);
    if (self > 0.98) { fragColor = vec4(0.0); return; }

    // ---- settled snow: soft rounded mounds on the top edges of the letters
    if (depth > 0.01) {
        float T = depth * maxSnow;                       // full pile height here
        // find the letter surface below (fine steps so the outline stays smooth)
        float g = -1.0;
        float stepY = (T * 1.25 + 1.0 * unit) / 10.0;
        for (int k = 0; k <= 10; k++) {
            float dy = stepY * float(k);
            if (solid(px + vec2(0.0, dy)) > 0.5) { g = dy; break; }
        }
        if (g > 0.0) {
            // refine to a fraction of a pixel so the outline is smooth, not stepped
            float lo = g - stepY, hi = g;
            for (int r = 0; r < 4; r++) {
                float mid = 0.5 * (lo + hi);
                if (solid(px + vec2(0.0, mid)) > 0.5) hi = mid; else lo = mid;
            }
            g = 0.5 * (lo + hi);
        }
        if (g >= 0.0) {
            // how much flat ground is around this spot at the same height: piles round off
            // and thin out towards the ends of a stroke instead of stopping in a wall
            float yb = g + 1.5 * unit;
            float sup = 0.0, wsum = 0.0;
            for (int n = -3; n <= 3; n++) {
                if (n == 0) continue;
                float w = 1.0 / float(n * n);
                sup += w * solid(px + vec2(float(n) * max(1.5 * unit, T * 0.55), yb));
                wsum += w;
            }
            sup /= wsum;
            // thin strokes (and small text) only get a light dusting
            float gh = 0.0;
            for (int m = 0; m < 6; m++) {
                float dy = yb + 1.5 * unit * pow(2.0, float(m));
                if (solid(px + vec2(0.0, dy)) > 0.5) gh = dy - yb; else break;
            }
            // soft, uneven top: broad drifts plus fine clumps
            float lump = 0.78 + 0.32 * vnoise2(vec2(px.x / (16.0 * unit), 3.1))
                              + 0.10 * vnoise2(vec2(px.x / (4.5 * unit), 7.7));
            float h = T * lump * smoothstep(0.15, 0.95, sup);
            h = min(h, max(3.0 * unit, gh * 1.5));
            // rounded cross-section: g runs 0 (top of pile) .. h (letter surface)
            float edge = 0.9 * unit;
            float a = 1.0 - smoothstep(h - edge, h + edge, g);
            a *= 1.0 - self;
            if (a > 0.003) {
                float v = clamp(g / max(h, 0.001), 0.0, 1.0);   // 0 = top crust .. 1 = against the letter
                vec3 c = mix(vec3(1.0), vec3(0.80, 0.86, 0.95), smoothstep(0.35, 1.0, v));
                // a bright rim on top and fine sparkle so it reads as powder, not plastic
                c += 0.06 * (1.0 - smoothstep(0.0, 0.25, v));
                float grain = hash12(floor(px / max(1.0, unit)));
                c *= 0.95 + 0.07 * grain;
                c += step(0.985, grain) * 0.15;
                o = over(o, min(c, vec3(1.0)), a * 0.96);
            }
        }
    }

    // ---- rain splashes: droplets thrown up from the surface just below
    if (rain > 0.02) {
        float sy = -1.0;
        for (int k = 0; k <= 12; k++) {
            float dy = float(k) * 2.0 * unit;
            if (solid(px + vec2(0.0, dy)) > 0.5) { sy = px.y + dy; break; }
        }
        if (sy > 0.0) {
            float cw = 15.0 * unit;
            float c0 = floor(px.x / cw);
            for (int n = -1; n <= 1; n++) {
                float cell = c0 + float(n);
                float h = hash12(vec2(cell, 4.7));
                if (h > rain * 0.85) continue;
                float period = 0.9 + 1.6 * fract(h * 7.3);
                float ph = fract(time / period + h * 9.0);
                float life = ph * period;               // seconds since impact
                if (life > 0.55) continue;
                float cx = (cell + 0.2 + 0.6 * fract(h * 3.9)) * cw;
                for (int d = 0; d < 3; d++) {
                    float fd = float(d);
                    float vx = (hash12(vec2(cell, fd + 1.3)) - 0.5) * 70.0 * unit;
                    float vy = (75.0 + 60.0 * hash12(vec2(cell, fd + 5.1))) * unit;
                    vec2 pos = vec2(cx + vx * life, sy - (vy * life - 260.0 * unit * life * life));
                    if (pos.y > sy) continue;
                    float r = (1.5 + 0.6 * fd) * unit;
                    float dd = length(px - pos);
                    float a = (1.0 - smoothstep(r * 0.4, r, dd)) * (1.0 - life / 0.55);
                    o = over(o, vec3(0.85, 0.9, 1.0), a * 0.85);
                }
                // the impact crown right at the surface
                float crown = (1.0 - smoothstep(0.0, 0.12, life)) * (1.0 - smoothstep(1.0 * unit, 4.0 * unit, abs(px.x - cx)))
                            * (1.0 - smoothstep(0.0, 2.5 * unit, sy - px.y));
                o = over(o, vec3(0.9, 0.94, 1.0), crown * 0.7);
            }
        }
    }
    fragColor = o * qt_Opacity;
}
