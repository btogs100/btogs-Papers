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

float solid(vec2 px) {          // px in this item's coordinates
    vec2 f = px - pad;
    vec2 fs = size - 2.0 * pad;
    if (f.x < 0.0 || f.y < 0.0 || f.x > fs.x || f.y > fs.y) return 0.0;
    return step(0.45, texture(mask, f / fs).a);
}

vec4 over(vec4 dst, vec3 c, float a) { return vec4(c * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a)); }

void main() {
    vec2 px = qt_TexCoord0 * size;          // y grows downward
    vec4 o = vec4(0.0);
    if (solid(px) > 0.5) { fragColor = vec4(0.0); return; }

    // ---- settled snow: empty pixel with letter "ground" a short way below it
    if (depth > 0.01) {
        float lump = 0.65 + 0.55 * vnoise2(vec2(px.x / (9.0 * unit), 3.1)) + 0.2 * vnoise2(vec2(px.x / (3.0 * unit), 7.7));
        float t = depth * maxSnow * lump;
        float g = -1.0;
        for (int k = 1; k <= 8; k++) {
            float dy = t * float(k) / 8.0;
            if (solid(px + vec2(0.0, dy)) > 0.5) { g = dy; break; }
        }
        if (g > 0.0) {
            // small text gets a light dusting, big digits a proper pile:
            // measure how thick the stroke is below this point and cap the snow to about that
            float gh = 0.0;
            for (int m = 0; m < 7; m++) {
                float dy = g + 2.0 * unit * pow(2.0, float(m));
                if (solid(px + vec2(0.0, dy)) > 0.5) gh = dy - g; else break;
            }
            t = min(t, max(1.5 * unit, gh * 1.1));
        }
        if (g > 0.0 && g <= t) {
            float a = 1.0 - smoothstep(t * 0.75, t, g * 1.0);
            // shade: bright crust on top, cooler where it meets the letter
            vec3 c = mix(vec3(0.62, 0.71, 0.86), vec3(1.0), smoothstep(0.0, t * 0.8, g));
            o = over(o, c, a * 0.97);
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
