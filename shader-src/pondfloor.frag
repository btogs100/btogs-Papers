#version 440
// Koi Pond: the pebble floor. It never changes, so it's drawn once into a texture.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float aspect; float palette;
};
//#include common

// ---- pond floor: rounded pebbles of different sizes and colours, sitting in silt
vec3 pebbles(vec2 p, float scale, float seed, out float cover) {
    vec2 g = p * scale;
    vec2 id = floor(g), f = fract(g);
    float best = 9.0; vec2 bid = vec2(0.0); vec2 bq = vec2(0.0);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        vec2 o = vec2(float(i), float(j));
        vec2 c = o + 0.2 + 0.6 * hash22(id + o + seed);
        float h = hash12(id + o + seed * 3.0);
        // each pebble: an ellipse with its own size and angle
        vec2 q = f - c;
        float an = h * 6.28, ca = cos(an), sa = sin(an);
        q = vec2(ca * q.x + sa * q.y, -sa * q.x + ca * q.y) / vec2(0.36 + 0.14 * h, 0.27 + 0.1 * fract(h * 7.0));
        float d = length(q);
        if (d < best) { best = d; bid = id + o; bq = q; }
    }
    cover = smoothstep(1.0, 0.86, best);
    float h = hash12(bid + seed);
    vec3 base;
    if (palette < 0.5) base = mix(mix(vec3(0.33, 0.27, 0.2), vec3(0.55, 0.5, 0.42), h), vec3(0.45, 0.33, 0.24), step(0.8, h));
    else if (palette < 1.5) base = mix(vec3(0.17, 0.19, 0.21), vec3(0.38, 0.4, 0.42), h);
    else base = mix(vec3(0.55, 0.5, 0.44), vec3(0.78, 0.74, 0.66), h);
    base *= 0.9 + 0.2 * vnoise2(bq * 3.0 + h * 9.0);                    // speckles
    // rounded: lit from the upper left, darker towards the edge
    float z = sqrt(max(0.0, 1.0 - best * best));
    vec3 nn = normalize(vec3(bq * 0.9, z + 0.2));
    float lit = 0.55 + 0.6 * max(0.0, dot(nn, normalize(vec3(-0.5, -0.6, 0.7))));
    return base * lit;
}
vec3 floorCol(vec2 p) {
    vec3 silt = palette < 1.5 ? vec3(0.13, 0.12, 0.08) : vec3(0.42, 0.38, 0.3);
    silt *= 0.8 + 0.3 * vnoise2(p * 18.0);
    float c1, c2;
    vec3 big = pebbles(p, 9.0, 0.0, c1);
    vec3 small = pebbles(p + 0.37, 20.0, 5.0, c2);
    vec3 c = mix(silt, small, c2 * 0.9);
    c = mix(c * (1.0 - 0.35 * smoothstep(1.2, 0.9, c1)), big, c1);       // big stones shade what's around them
    float moss = smoothstep(0.6, 0.85, vnoise2(p * 2.5 + 4.0));
    return mix(c, vec3(0.13, 0.2, 0.08), moss * 0.55);
}

void main() {
    vec2 uv = qt_TexCoord0;
    fragColor = vec4(floorCol(vec2(uv.x * aspect, uv.y)), 1.0);
}
