#version 440
// Her desktop's clouds (Sky.qml), 2026-12-24, in place of eleven blurred ovals: soft layered cloud that drifts and slowly
// changes shape. Drawn small and stretched (it is all soft), a few times a second. The noise repeats after a whole number
// of cells, so the drift (ox1, ox2: cells, wrapped by Sky.qml) never jumps.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float ox1;     // drift of the big shapes, 0..32
    float ox2;     // drift of the detail, 0..32
    float cover;   // 0 a few clouds .. 1 closed sky
    float aspect;
    vec4 lit;      // a cloud's bright side
    vec4 shade;    // its underside
};
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p, float per) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float x0 = mod(i.x, per), x1 = mod(i.x + 1.0, per);
    return mix(mix(h1(vec2(x0, i.y)), h1(vec2(x1, i.y)), f.x), mix(h1(vec2(x0, i.y + 1.0)), h1(vec2(x1, i.y + 1.0)), f.x), f.y);
}
float fbm(vec2 p, float per) {
    float a = 0.5, v = 0.0;
    for (int o = 0; o < 5; o++) { v += a * noise(p, per); p = p * 2.0 + vec2(0.0, 19.7); per *= 2.0; a *= 0.5; }
    return v / 0.96875;
}
void main() {
    vec2 q = vec2(qt_TexCoord0.x * aspect, qt_TexCoord0.y);
    float big = fbm(vec2(q.x * 1.6 + ox1, q.y * 4.2), 32.0);
    float fine = fbm(vec2(q.x * 3.4 + ox2 + big * 0.9, q.y * 8.5 + 40.0), 32.0);
    float d = big * 0.68 + fine * 0.32;
    float lo = mix(0.52, 0.22, cover);
    float a = smoothstep(lo, lo + mix(0.20, 0.36, cover), d);
    a *= 1.0 - smoothstep(0.50, 0.80, qt_TexCoord0.y);          // thinning out towards the hills
    float up = fbm(vec2(q.x * 1.6 + ox1, (q.y - 0.045) * 4.2), 32.0);
    float light = clamp(0.5 + (big - up) * 2.6 + (fine - 0.5) * 0.7, 0.0, 1.0);
    vec3 c = mix(shade.rgb, lit.rgb, light) + (h1(gl_FragCoord.xy) - 0.5) / 255.0;
    a *= mix(0.80, 0.94, cover);
    fragColor = vec4(clamp(c, 0.0, 1.0) * a, a) * qt_Opacity;
}
