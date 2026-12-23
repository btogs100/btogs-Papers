#version 440
// Fluid: soft flowing mesh gradient. Very cheap, rendered at low resolution.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float time; float aspect; vec2 res; float palette; float amount; float detail; float scrim; float clockY;
    vec4 ptr;                 // Interactive Mode: x, y (y up), strength, swirl
};
//#include common

vec3 hex(float r, float g, float b) { return pow(vec3(r, g, b) / 255.0, vec3(2.2)); }

vec3 col(float p, float i) {
    if (p < 0.5) { // btogsOS: navy, cyan, orange, teal, peach
        if (i < 0.5) return hex(8.0, 18.0, 44.0);
        if (i < 1.5) return hex(0.0, 196.0, 222.0);
        if (i < 2.5) return hex(255.0, 128.0, 40.0);
        if (i < 3.5) return hex(10.0, 92.0, 120.0);
        return hex(255.0, 190.0, 150.0);
    } else if (p < 1.5) { // sunset
        if (i < 0.5) return hex(43.0, 16.0, 85.0);
        if (i < 1.5) return hex(213.0, 58.0, 157.0);
        if (i < 2.5) return hex(255.0, 126.0, 95.0);
        if (i < 3.5) return hex(254.0, 180.0, 123.0);
        return hex(122.0, 42.0, 138.0);
    } else if (p < 2.5) { // ocean
        if (i < 0.5) return hex(2.0, 27.0, 58.0);
        if (i < 1.5) return hex(0.0, 119.0, 182.0);
        if (i < 2.5) return hex(0.0, 180.0, 216.0);
        if (i < 3.5) return hex(144.0, 224.0, 239.0);
        return hex(2.0, 62.0, 138.0);
    } else if (p < 3.5) { // lavender
        if (i < 0.5) return hex(45.0, 27.0, 78.0);
        if (i < 1.5) return hex(166.0, 139.0, 220.0);
        if (i < 2.5) return hex(243.0, 196.0, 251.0);
        if (i < 3.5) return hex(108.0, 99.0, 255.0);
        return hex(255.0, 214.0, 224.0);
    }
    // midnight
    if (i < 0.5) return hex(5.0, 6.0, 12.0);
    if (i < 1.5) return hex(27.0, 36.0, 74.0);
    if (i < 2.5) return hex(70.0, 44.0, 110.0);
    if (i < 3.5) return hex(12.0, 66.0, 84.0);
    return hex(40.0, 58.0, 110.0);
}

void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    vec2 p = vec2(uv.x * aspect, uv.y);
    float t = time * 0.09;
    if (ptr.z > 0.0) {                 // the pointer stirs the paint
        vec2 pd = p - vec2(ptr.x * aspect, ptr.y);
        float k = ptr.z * exp(-dot(pd, pd) * 9.0);
        float an = k * ptr.w, ca = cos(an), sa = sin(an);
        p += (mat2(ca, sa, -sa, ca) * pd - pd) - pd * 0.35 * k;
    }
    p += 0.10 * vec2(sin(p.y * 2.3 + t * 1.3), cos(p.x * 1.9 - t * 1.1));
    p += 0.05 * vec2(sin(p.y * 5.1 - t * 0.7), cos(p.x * 4.3 + t * 0.9));
    vec3 acc = vec3(0.0);
    float wsum = 0.0;
    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        vec2 c = vec2(aspect * (0.5 + 0.45 * sin(t * (0.55 + 0.13 * fi) + fi * 1.7)),
                      0.5 + 0.45 * cos(t * (0.47 + 0.11 * fi) + fi * 2.3));
        float d = length(p - c);
        float w = 1.0 / pow(d * d * 3.5 + 0.015, 1.7);
        acc += col(palette, fi) * w;
        wsum += w;
    }
    vec3 c = acc / wsum;
    c = pow(c, vec3(1.0 / 2.2));
    // soft sheen
    c += 0.04 * vnoise2(p * 1.5 + t);
    // legibility behind the clock
    vec2 q = vec2((uv.x - 0.5) * aspect / 0.55, ((1.0 - uv.y) - clockY) / 0.22);
    c *= 1.0 - scrim * 0.12 * exp(-dot(q, q)) * smoothstep(0.35, 0.8, dot(c, vec3(0.3, 0.59, 0.11)));
    c += (hash12(qt_TexCoord0 * res + fract(time * 0.37) * 71.0) - 0.5) * (0.012 + 0.05 * amount);
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * qt_Opacity;
}
