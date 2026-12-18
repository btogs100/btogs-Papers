#version 440
// Koi Pond: one step of the wave equation on a small half-float texture.
// r = height now, g = height one step ago.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    vec2 texel; float aspect; float damping;
    vec4 d0; vec4 d1; vec4 d2; vec4 d3;     // pokes: x, y (0..1), radius (in screen heights), strength
    float reset;
};
layout(binding = 1) uniform sampler2D prev;

float poke(vec2 uv, vec4 d) {
    if (d.w == 0.0) return 0.0;
    vec2 q = (uv - d.xy) * vec2(aspect, 1.0);
    float x = dot(q, q) / (d.z * d.z);
    return x < 1.0 ? d.w * (1.0 - x) * (1.0 - x) : 0.0;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec4 c = texture(prev, uv);
    float l = texture(prev, uv - vec2(texel.x, 0.0)).r;
    float r = texture(prev, uv + vec2(texel.x, 0.0)).r;
    float u = texture(prev, uv - vec2(0.0, texel.y)).r;
    float d = texture(prev, uv + vec2(0.0, texel.y)).r;
    float h = (l + r + u + d) * 0.5 - c.g;
    h *= damping;
    h -= poke(uv, d0) + poke(uv, d1) + poke(uv, d2) + poke(uv, d3);
    // the banks soak waves up instead of bouncing them straight back
    vec2 e = min(uv, 1.0 - uv);
    h *= smoothstep(0.0, 0.03, min(e.x, e.y));
    if (reset > 0.5) fragColor = vec4(0.0, 0.0, 0.0, 1.0);
    else fragColor = vec4(clamp(h, -4.0, 4.0), c.r, 0.0, 1.0);
}
