#version 440
// Per-frame composite. Cheap: a few texture reads plus procedural rain,
// snow, glass droplets, fog, stars, sun and moon.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float aspect;
    float tanHalf;
    float pitch;
    float widthScale;
    vec3 sunDir;
    vec3 moonDir;
    vec3 sunColor;
    vec3 fogColor;
    vec2 res;
    float sunVis;
    float moonVis;
    float moonPhase;
    float skyMix;
    float cloudMix;
    float panA;
    float panB;
    float time;
    float rain;
    float snow;
    float fog;
    float flash;
    float drops;
    float stars;
    float wind;
    float cloudCover;
    float lowq;
    float scrim;
    float clockY;
};
layout(binding = 1) uniform sampler2D skyA;
layout(binding = 2) uniform sampler2D skyB;
layout(binding = 3) uniform sampler2D cloudA;
layout(binding = 4) uniform sampler2D cloudB;

//#include common

vec4 clouds(vec2 uv) {
    vec4 a = texture(cloudA, vec2((uv.x + panA) / widthScale, uv.y));
    vec4 b = texture(cloudB, vec2((uv.x + panB) / widthScale, uv.y));
    return mix(a, b, cloudMix);
}

vec3 skyTex(vec2 uv) {
    return mix(texture(skyA, uv).rgb, texture(skyB, uv).rgb, skyMix);
}

// background without precipitation (also used for droplet refraction)
vec3 background(vec2 uv, vec3 rd, bool detail) {
    vec3 col = skyTex(uv);
    float above = smoothstep(-0.01, 0.03, rd.y);
    if (detail && stars > 0.0) {
        vec2 sc = vec2(atan(rd.x, rd.z), asin(clamp(rd.y, -1.0, 1.0))) * 57.2958 / 0.42;
        vec2 id = floor(sc);
        float h = hash12(id);
        if (h > 0.975) {
            vec2 o = hash22(id + 7.3) * 0.7 + 0.15;
            float px = res.y / (2.0 * atan(tanHalf) * 57.2958) * 0.42;
            float d = length(fract(sc) - o) * px;
            float mag = pow((h - 0.975) / 0.025, 3.0);
            float tw = 0.75 + 0.25 * sin(time * (1.5 + h * 3.0) + h * 80.0);
            float s = exp(-d * d * 1.1) * (0.25 + 0.95 * mag) * tw;
            vec3 tint = mix(vec3(1.0, 0.85, 0.7), vec3(0.75, 0.85, 1.0), hash12(id + 3.1));
            col += s * tint * stars * above * smoothstep(0.0, 0.25, rd.y);
        }
    }
    // sun disk + tight halo
    if (sunVis > 0.0) {
        float mu = dot(rd, sunDir);
        float disk = smoothstep(0.99984, 0.99990, mu);
        float halo = pow(max(mu, 0.0), 1400.0) * 0.45 + pow(max(mu, 0.0), 120.0) * 0.10
                   + pow(max(mu, 0.0), 14.0) * 0.04;
        col += sunColor * (disk * 1.6 + halo) * sunVis * above;
    }
    // moon with phase
    if (moonVis > 0.0) {
        vec3 u = normalize(cross(vec3(0.0, 1.0, 0.0), moonDir));
        vec3 v = cross(moonDir, u);
        float rad = 0.028;
        vec2 l = vec2(dot(rd, u), dot(rd, v)) / rad;
        float r2 = dot(l, l);
        if (dot(rd, moonDir) > 0.0) {
            float glow = exp(-r2 * 0.015) * 0.12 + exp(-r2 * 0.25) * 0.08;
            col += vec3(0.7, 0.78, 0.95) * glow * moonVis;
            if (r2 < 1.15) {
                float edge = 1.0 - smoothstep(0.92, 1.0, sqrt(r2));
                float k = cos(moonPhase * 2.0 * PI);
                float lx = moonPhase < 0.5 ? l.x : -l.x;
                float term = k * sqrt(max(1.0 - l.y * l.y, 0.0));
                float lit = smoothstep(term - 0.08, term + 0.08, lx);
                float maria = 0.82 + 0.18 * vnoise2(l * 2.3 + 4.0) - 0.08 * vnoise2(l * 6.0);
                vec3 mc = vec3(0.93, 0.94, 0.98) * maria;
                col = mix(col, col * 0.85 + mc * (0.04 + 0.96 * lit), edge * moonVis);
            }
        }
    }
    vec4 c = clouds(uv);
    vec3 cl = c.rgb;
    if (flash > 0.0) {
        float fl = flash * (0.55 + 0.45 * vnoise2(uv * vec2(3.0, 2.0) + time));
        cl += c.a * fl * vec3(0.78, 0.82, 1.0) * 0.9;
        col += flash * 0.12 * vec3(0.8, 0.85, 1.0);
    }
    col = col * (1.0 - c.a) + cl;
    return col;
}

float rainLayer(vec2 p, float scale, float speed, float len, float width, float seed, float amount) {
    p.x += p.y * wind * 0.35;
    vec2 st = vec2(p.x * scale, p.y * scale * 0.18 + time * speed);
    vec2 id = floor(st);
    vec2 f = fract(st);
    float h = hash12(id + seed);
    if (h > amount) return 0.0;
    float x = f.x - (0.15 + 0.7 * fract(h * 17.31));
    float y = fract(f.y + h * 5.7);
    float line = 1.0 - smoothstep(0.0, width, abs(x));
    float seg = smoothstep(0.0, 0.08, y) * (1.0 - smoothstep(len * 0.6, len, y));
    return line * seg * (0.55 + 0.45 * fract(h * 91.7));
}

float snowLayer(vec2 p, float scale, float speed, float size, float seed, float amount) {
    vec2 st = p * scale;
    st.y += time * speed;
    st.x += sin(time * 0.6 + st.y * 0.7 + seed) * 0.35 + time * wind * speed * 0.4;
    vec2 id = floor(st);
    vec2 f = fract(st) - 0.5;
    float h = hash12(id + seed);
    if (h > amount) return 0.0;
    vec2 o = (hash22(id + seed * 1.3) - 0.5) * 0.55;
    float d = length(f - o);
    float s = size * (0.6 + 0.6 * fract(h * 37.1));
    return smoothstep(s, s * 0.25, d) * (0.6 + 0.4 * fract(h * 53.3));
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 suv = vec2(uv.x, 1.0 - uv.y);
    vec3 rd = viewDir(suv, aspect, tanHalf, pitch);
    vec3 col = background(uv, rd, true);

    // fog: height-weighted with slow drifting density
    if (fog > 0.0) {
        float n = vnoise2(vec2(suv.x * 2.2 * aspect + time * 0.015, suv.y * 3.0))
                + 0.5 * vnoise2(vec2(suv.x * 5.0 * aspect - time * 0.025, suv.y * 6.0 + 3.0));
        float f = fog * (0.55 + 0.45 * (1.0 - suv.y)) * (0.8 + 0.25 * n);
        col = mix(col, fogColor, clamp(f, 0.0, 0.93));
    }

    // glass droplets (refract an inverted, minified view of the scene)
    if (drops > 0.0) {
        vec2 gp = vec2(suv.x * aspect, suv.y) * 9.0;
        vec2 id = floor(gp);
        vec2 f = fract(gp);
        float h = hash12(id + 11.0);
        float life = fract(time * (0.015 + 0.02 * h) + h * 13.0);
        float on = smoothstep(0.0, 0.08, life) * (1.0 - smoothstep(0.75, 0.95, life));
        if (h < drops * 0.45 && on > 0.0) {
            vec2 c = 0.25 + hash22(id + 2.0) * 0.5;
            float r = mix(0.05, 0.13, fract(h * 7.0)) * (0.6 + 0.4 * on);
            vec2 d = (f - c) / r;
            d.y *= 0.92;
            float r2 = dot(d, d);
            if (r2 < 1.0) {
                vec2 cuv = vec2((id.x + c.x) / 9.0 / aspect, 1.0 - (id.y + c.y) / 9.0);
                vec2 duv = vec2(f.x - c.x, -(f.y - c.y)) / 9.0;
                duv.x /= aspect;
                vec3 refr;
                if (lowq > 0.5) {
                    refr = col * 1.08 + 0.02;   // Low quality: no refraction lookup
                } else {
                    vec2 ruv = clamp(cuv - duv * 5.0 + vec2(0.0, 0.04), 0.0, 1.0);
                    vec3 rrd = viewDir(vec2(ruv.x, 1.0 - ruv.y), aspect, tanHalf, pitch);
                    refr = background(ruv, rrd, false);
                }
                float rim = smoothstep(0.6, 1.0, r2);
                vec3 dc = refr * (1.0 + 0.12 * (1.0 - r2)) * (1.0 - rim * 0.22);
                float spec = smoothstep(0.32, 0.0, length(d - vec2(-0.32, 0.38)));
                float caustic = smoothstep(0.45, 0.0, length(d - vec2(0.1, -0.55))) * 0.25;
                dc += (spec * 0.55 + caustic) * vec3(1.0, 1.0, 1.02);
                float a = (1.0 - smoothstep(0.8, 1.0, r2)) * on;
                col = mix(col, dc, a * 0.9);
            }
        }
    }

    // falling rain streaks, three depth layers
    if (rain > 0.0) {
        vec2 p = vec2(suv.x * aspect, suv.y);
        float r = rainLayer(p, 30.0, 2.2, 0.60, 0.07, 7.0, rain * 0.9) * 0.18
                + rainLayer(p, 14.0, 1.4, 0.65, 0.09, 13.0, rain * 0.6) * 0.22;
        if (lowq < 0.5) r += rainLayer(p, 55.0, 3.4, 0.55, 0.05, 1.0, rain) * 0.10;
        vec3 rc = mix(vec3(0.75, 0.8, 0.88), col + 0.25, 0.4);
        col = mix(col, rc, clamp(r, 0.0, 1.0));
        col *= 1.0 - rain * 0.08;
    }

    // snow, three depth layers (near flakes are bigger and softer)
    if (snow > 0.0) {
        vec2 p = vec2(suv.x * aspect, suv.y);
        float s = snowLayer(p, 18.0, 0.55, 0.13, 5.0, snow * 0.8) * 0.75
                + snowLayer(p, 8.0, 0.33, 0.12, 9.0, snow * 0.45) * 0.9;
        if (lowq < 0.5) s += snowLayer(p, 34.0, 0.9, 0.10, 2.0, snow) * 0.55;
        col = mix(col, vec3(0.97, 0.98, 1.0), clamp(s, 0.0, 1.0));
    }

    // soft legibility scrim behind the clock
    if (scrim > 0.0) {
        vec2 q = vec2((uv.x - 0.5) * aspect / 0.55, (uv.y - clockY) / 0.22);
        float lum = dot(col, vec3(0.299, 0.587, 0.114));
        col *= 1.0 - scrim * smoothstep(0.35, 0.85, lum) * 0.22 * exp(-dot(q, q));
    }
    // gentle vignette + dither to kill gradient banding
    vec2 vc = uv - 0.5;
    col *= 1.0 - 0.22 * pow(dot(vc, vc) * 2.2, 1.6);
    col += (hash12(uv * res + fract(time) * 61.0) - 0.5) / 160.0;
    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
