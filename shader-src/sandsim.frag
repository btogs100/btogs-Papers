#version 440
// Zen Garden: the marks you leave in the sand, kept in a small half-float texture.
// r = raked height, g = how much the raking replaces the garden's pattern, b = finger line.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float aspect; float mode;          // 0 nothing, 1 finger (hover), 2 rake (drag)
    vec4 seg;                          // x0, y0, x1, y1 (0..1)
    vec4 ring;                         // x, y, radius, on
    float fadeRake; float fadeFinger; float spacing; float reset;
};
layout(binding = 1) uniform sampler2D prev;

float segDist(vec2 p, vec2 a, vec2 b) {
    vec2 ab = b - a;
    float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0);
    return length(p - a - ab * t);
}
// a groove with a little ridge of pushed-up sand on each side
float groove(float d, float w) {
    return -(1.0 - smoothstep(0.0, w, d)) + 0.45 * exp(-pow((d - w * 1.45) / (w * 0.5), 2.0));
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec4 c = texture(prev, uv);
    if (reset > 0.5) { fragColor = vec4(0.0, 0.0, 0.0, 1.0); return; }
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec2 a = vec2(seg.x * aspect, seg.y), b = vec2(seg.z * aspect, seg.w);
    float r = c.r, g = c.g, f = c.b;
    if (mode > 2.5) {
        // a smoothing board: presses the sand flat
        float infl = smoothstep(spacing * 3.2, spacing * 2.4, segDist(p, a, b));
        r = mix(r, 0.0, infl); g = mix(g, 1.0, infl); f *= 1.0 - infl;
    } else if (mode > 1.5) {
        // a rake with five tines, pulled from a to b
        vec2 dir = b - a;
        dir = length(dir) > 1e-5 ? normalize(dir) : vec2(1.0, 0.0);
        vec2 nrm = vec2(-dir.y, dir.x);
        float w = spacing * 0.32;
        float band = segDist(p, a, b);
        // flat ends: each frame only rakes alongside its own stroke, so strokes join cleanly
        vec2 ab = b - a;
        float t = dot(p - a, ab) / max(dot(ab, ab), 1e-8);
        float along = smoothstep(-0.02, 0.02, t) * smoothstep(1.02, 0.98, t);
        float infl = smoothstep(spacing * 2.9, spacing * 2.3, band) * along;
        if (infl > 0.0) {
            float best = 9.0;
            float side = dot(p - a, nrm);                         // distance across the rake
            for (int k = -2; k <= 2; k++) best = min(best, abs(side - float(k) * spacing));
            r = mix(r, groove(best, w), infl);
            g = mix(g, 1.0, infl);
        }
    } else if (mode > 0.5) {
        // a fingertip drawn through the sand: shallow, fades in a little while
        float d = segDist(p, a, b);
        float w = spacing * 0.22;
        float infl = smoothstep(w * 2.4, w * 1.6, d);
        f = mix(f, groove(d, w) * 0.6, infl);
    }
    if (ring.w > 0.5) {
        // raked circles around where you clicked
        float d = length(p - vec2(ring.x * aspect, ring.y));
        float infl = smoothstep(ring.z, ring.z * 0.85, d);
        float wave = cos(d / spacing * 6.2832);
        r = mix(r, wave * 0.8 * smoothstep(spacing * 0.5, spacing * 1.2, d), infl);
        g = mix(g, 1.0, infl);
        f *= 1.0 - infl;
    }
    // the garden slowly settles back to its own pattern
    r *= 1.0 - fadeRake; g *= 1.0 - fadeRake; f *= 1.0 - fadeFinger;
    fragColor = vec4(r, g, f, 1.0);
}
