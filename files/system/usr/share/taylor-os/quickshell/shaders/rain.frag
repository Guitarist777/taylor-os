#version 440
// Her desktop's rain (Sky.qml), redone 2026-12-24 (her ask: "the rain animation kinda sucks"). The old one was one even
// row of identical streaks. This is rain with depth: fine slow drops far away, longer quicker ones nearer, and a few
// soft ones right in front. Every drop has its own place, length and brightness, the wind leans it a little and lets go,
// heavier and lighter curtains drift across, and mist hangs over the hills.
// No seam: `t` runs 0..600 s and every column falls a whole number of its own cells in that time.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float t;       // seconds, 0..600
    float s;       // the screen's size factor (Sky.qml's sr)
    float day;     // 0 night .. 1 midday: a light sky needs stronger streaks
    vec4 tint;     // the mist's colour
};
const float TAU = 6.2831853;
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float wave(float n) { return sin(TAU * n * t / 600.0); }

// one sheet of rain. col: px between columns, cell: px a drop has to itself, speed px/s, len px, wide px (half width)
float sheet(vec2 p, float col, float cell, float speed, float len, float wide, float soft, float fill, float seed) {
    float i = floor(p.x / col);
    float n = floor(speed * (0.86 + 0.28 * h1(vec2(i, seed))) * 600.0 / cell);
    float v = p.y / cell - t * n / 600.0 + h1(vec2(i, seed + 3.0));
    float k = mod(floor(v), n);
    float r = h1(vec2(i + 17.0, k + seed * 7.0)), r2 = h1(vec2(k + 5.0, i + seed * 13.0));
    float l = len * (0.6 + 0.8 * r2);
    float x = (fract(p.x / col) - 0.5) * col - (r - 0.5) * (col - 2.0 * (wide + soft));
    float y = (1.0 - fract(v)) * cell;                 // px above the drop's lower end
    float body = clamp(1.0 - y / l, 0.0, 1.0);
    body *= body * smoothstep(0.0, 1.5 + wide * 2.0, y);   // bright at the lower end, thinning out behind it
    float line = 1.0 - smoothstep(wide, wide + soft, abs(x));
    return line * body * step(h1(vec2(r * 91.0, i + k)), fill) * (0.45 + 0.55 * r);
}
void main() {
    vec2 p = qt_TexCoord0 * size;
    float y = qt_TexCoord0.y;
    float wind = 0.115 + 0.030 * wave(23.0) + 0.018 * wave(61.0);
    float cx = p.x / s;
    // heavier and lighter curtains
    float cur = 0.72 + 0.17 * sin(cx * 0.0061 + TAU * t * 41.0 / 600.0) + 0.11 * sin(cx * 0.0137 - y * 1.3 + TAU * t * 67.0 / 600.0);
    float a = 0.0;
    a += 0.20 * sheet(vec2(p.x + p.y * wind * 0.80, p.y), 7.0 * s, 74.0 * s, 470.0 * s, 17.0 * s, 0.30 * s, 0.55 * s, 0.75 * cur, 1.0) * mix(1.0, 0.55, y);
    a += 0.27 * sheet(vec2(p.x + p.y * wind * 0.92, p.y), 17.0 * s, 170.0 * s, 760.0 * s, 38.0 * s, 0.38 * s, 0.60 * s, 0.70 * cur, 2.0);
    a += 0.34 * sheet(vec2(p.x + p.y * wind, p.y), 47.0 * s, 330.0 * s, 1130.0 * s, 78.0 * s, 0.48 * s, 0.75 * s, 0.55 * cur, 3.0);
    a += 0.075 * sheet(vec2(p.x + p.y * wind * 1.12, p.y), 190.0 * s, 820.0 * s, 1650.0 * s, 170.0 * s, 0.9 * s, 2.6 * s, 0.50, 4.0);
    a *= mix(1.0, 1.55, day);
    // mist over the hills, thicker where the rain is heavier
    float m = smoothstep(0.48, 0.74, y) * (1.0 - 0.75 * smoothstep(0.76, 1.0, y));
    m *= 0.115 + 0.045 * sin(cx * 0.0043 + 1.0 - TAU * t * 11.0 / 600.0) + 0.030 * sin(cx * 0.0101 + y * 9.0 + TAU * t * 17.0 / 600.0);
    m += (h1(p + 0.5) - 0.5) / 255.0;                      // no visible bands
    m = max(m, 0.0) * tint.a;
    a = min(a, 0.6);
    vec4 o = vec4(tint.rgb * m, m);
    o = vec4(vec3(0.82, 0.88, 0.92) * a, a) + o * (1.0 - a);
    fragColor = o * qt_Opacity;
}
