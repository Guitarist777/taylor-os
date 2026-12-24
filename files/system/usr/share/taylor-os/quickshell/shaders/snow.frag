#version 440
// Her desktop's snow (Sky.qml), 2026-12-24, in place of two repeating tiles of dots: flakes at five depths, small slow
// sharp ones far away, bigger softer ones near, each swaying on its way down. Seamless the same way as rain.frag.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float t;       // seconds, 0..600
    float s;
    float day;
    vec4 tint;
};
const float TAU = 6.2831853;
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float flakes(vec2 p, float cell, float speed, float rad, float soft, float fill, float seed) {
    p.x += cell * 0.35 * sin(TAU * t * (9.0 + seed * 2.0) / 600.0 + p.y / size.y * 2.0);      // the breeze
    float i = floor(p.x / cell);
    float n = floor(speed * (0.8 + 0.4 * h1(vec2(i, seed))) * 600.0 / cell);
    float v = p.y / cell - t * n / 600.0 + h1(vec2(i, seed + 3.0));
    float k = mod(floor(v), n);
    float r = h1(vec2(i + 17.0, k + seed * 7.0)), r2 = h1(vec2(k + 5.0, i + seed * 13.0));
    float R = rad * (0.6 + 0.7 * r2);
    float room = cell * 0.5 - R - soft;
    float sway = sin(TAU * (t * floor(40.0 + 50.0 * r) / 600.0 + r2));
    vec2 c = vec2((r - 0.5) * 1.3 * room + sway * 0.35 * room, (r2 - 0.5) * 2.0 * room);
    vec2 q = (vec2(fract(p.x / cell), fract(v)) - 0.5) * cell - c;
    return (1.0 - smoothstep(R, R + soft, length(q))) * step(h1(vec2(r * 91.0, i + k)), fill) * (0.55 + 0.45 * r);
}
void main() {
    vec2 p = qt_TexCoord0 * size;
    float y = qt_TexCoord0.y, a = 0.0;
    a += 0.42 * flakes(p, 26.0 * s, 24.0 * s, 0.75 * s, 0.7 * s, 0.60, 1.0);
    a += 0.55 * flakes(p + 31.0 * s, 47.0 * s, 37.0 * s, 1.15 * s, 0.9 * s, 0.55, 2.0);
    a += 0.68 * flakes(p + 77.0 * s, 88.0 * s, 54.0 * s, 1.9 * s, 1.3 * s, 0.50, 3.0);
    a += 0.42 * flakes(p + 13.0 * s, 170.0 * s, 80.0 * s, 3.4 * s, 3.6 * s, 0.45, 4.0);
    a += 0.13 * flakes(p + 51.0 * s, 330.0 * s, 118.0 * s, 8.0 * s, 13.0 * s, 0.40, 5.0);
    float m = smoothstep(0.5, 0.78, y) * (1.0 - 0.6 * smoothstep(0.8, 1.0, y)) * (0.10 + 0.03 * sin(p.x / s * 0.0043 - TAU * t * 7.0 / 600.0));
    m = max(m + (h1(p + 0.5) - 0.5) / 255.0, 0.0) * tint.a;
    a = min(a, 0.85);
    fragColor = (vec4(vec3(0.95, 0.97, 0.98) * a, a) + vec4(tint.rgb * m, m) * (1.0 - a)) * qt_Opacity;
}
