#version 440
// Fireflies' still parts, drawn once: sky, moon, clouds, hills, forest, mist and the meadow.
// a = 1 where there is land (no stars there).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float aspect; vec2 res; float palette;
};
//#include common

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    float px = 0.7 / res.y;
    bool blue = palette < 0.5;
    vec3 top = blue ? vec3(0.014, 0.024, 0.075) : vec3(0.030, 0.016, 0.075);
    vec3 mid = blue ? vec3(0.035, 0.085, 0.165) : vec3(0.105, 0.050, 0.170);
    vec3 hor = blue ? vec3(0.110, 0.220, 0.270) : vec3(0.300, 0.150, 0.270);
    vec3 col = mix(top, mid, smoothstep(0.0, 0.4, uv.y));
    col = mix(col, hor, smoothstep(0.3, 0.66, uv.y));
    // moon: maria, soft limb, two-part halo
    vec2 mp = vec2(aspect * 0.78, 0.18);
    vec2 mq = (p - mp) / 0.043;
    float md = length(mq);
    vec3 moonC = blue ? vec3(0.62, 0.72, 0.85) : vec3(0.80, 0.68, 0.85);
    col += moonC * (0.16 * exp(-md * 0.32) + 0.30 * exp(-md * 1.1));
    if (md < 1.08) {
        float maria = smoothstep(0.42, 0.66, fbm2(mq * 1.25 + 4.3));
        float crater = vnoise2(mq * 9.0) * 0.5 + vnoise2(mq * 19.0) * 0.5;
        vec3 mc = vec3(0.97, 0.95, 0.87) * (1.0 - 0.30 * maria) * (0.90 + 0.14 * crater);
        mc *= 0.78 + 0.22 * sqrt(max(0.0, 1.0 - md * md));
        col = mix(col, mc, smoothstep(1.03, 0.97, md));
    }
    // thin clouds, silver near the moon
    float cl = fbm2(vec2(p.x * 1.7 + 2.0, p.y * 8.5 + 0.6 * vnoise2(p * 3.0)));
    float cloud = smoothstep(0.50, 0.80, cl) * smoothstep(0.0, 0.1, uv.y) * smoothstep(0.52, 0.28, uv.y);
    col = mix(col, hor * 0.55 + moonC * 0.55 * exp(-md * 0.20), cloud * 0.55);

    float land = 0.0;
    vec3 haze = hor * 0.72;
    // hills and four rows of firs, each nearer row darker and less hazy
    float hill = 0.555 - 0.07 * fbm2(vec2(p.x * 1.1 + 3.0, 2.0));
    float m = smoothstep(-px, px, uv.y - hill);
    col = mix(col, haze * 0.86, m * 0.9); land = max(land, m);
    vec2 f = firRow(p, 0.625 - 0.02 * vnoise2(vec2(p.x * 2.0, 1.0)), 0.035, 0.09, 60.0, 2.0, px);
    m = max(f.x, smoothstep(-px, px, uv.y - 0.622));
    col = mix(col, haze * 0.60 + hor * 0.12 * (1.0 - f.y), m); land = max(land, m);
    f = firRow(p + vec2(5.3, 0.0), 0.668, 0.07, 0.17, 25.0, 11.0, px);
    m = max(f.x, smoothstep(-px, px, uv.y - 0.66));
    col = mix(col, haze * 0.34 + hor * 0.16 * pow(1.0 - f.y, 2.0), m); land = max(land, m);
    f = firRow(p + vec2(3.7, 0.0), 0.72, 0.10, 0.33, 12.0, 7.0, px);
    m = max(f.x, smoothstep(-px, px, uv.y - 0.71));
    // a little moonlight on the boughs
    float needle = vnoise2(p * vec2(190.0, 420.0));
    col = mix(col, vec3(0.012, 0.026, 0.034) + moonC * 0.028 * needle * f.y + hor * 0.09 * pow(1.0 - f.y, 3.0), m); land = max(land, m);

    // meadow: rolling, lit softly by the moon, darker towards us
    float ground = 0.735 + 0.03 * vnoise2(vec2(p.x * 1.2 + 8.0, 3.0));
    m = smoothstep(-0.004, 0.004, uv.y - ground);
    vec3 g1 = blue ? vec3(0.050, 0.105, 0.085) : vec3(0.075, 0.075, 0.100);
    vec3 g2 = blue ? vec3(0.010, 0.026, 0.020) : vec3(0.018, 0.016, 0.028);
    vec3 gc = mix(g1, g2, smoothstep(0.0, 0.17, uv.y - ground)) * (0.72 + 0.55 * fbm2(p * vec2(14.0, 46.0)));
    gc += moonC * 0.045 * exp(-pow((p.x - mp.x) / 0.42, 2.0)) * smoothstep(0.14, 0.0, uv.y - ground);
    col = mix(col, gc, m); land = max(land, m);
    fragColor = vec4(col, land);
}
