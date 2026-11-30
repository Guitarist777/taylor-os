#version 440
// Her desktop's rain (Sky.qml), drawn per pixel (2026-11-30, her report: "the rain loops weird"). The mockup's look:
// thin streaks at 105 degrees, one every 23 px, rgba(205, 220, 230, 0.16), falling along their own slant at the
// mockup's pace (260 px down and 70 px across every 0.7 s). Each streak is broken into dashes with its own random
// start, so there is no tile, no seam and nothing that jumps back: the time it is given wraps exactly one dash period.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float t;       // seconds, wrapped by Sky.qml at one dash period
    float s;       // the screen's size factor (Sky.qml's sr)
};
float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 d = vec2(-0.25882, 0.96593);          // along a streak, downwards (105 degrees)
    vec2 n = vec2(0.96593, 0.25882);           // across the streaks
    float sp = 23.0 * s;
    float u = dot(p, n) / sp;
    float i = floor(u);
    float across = (u - i - 0.5) * sp;         // px from this band's streak
    float w = max(1.0, s) * 0.5;
    float line = 1.0 - smoothstep(w, w + 0.9, abs(across));
    float L = 260.0 * s;                       // one dash and its gap
    float v = dot(p, d) - t * 384.0 * s + h(i) * L;
    float f = fract(v / L);
    float len = 0.42 + 0.25 * h(i + 7.31);     // how much of the period is streak
    float dash = smoothstep(0.0, 0.05, f) * (1.0 - smoothstep(len - 0.05, len, f));
    float a = 0.16 * line * dash;
    fragColor = vec4(vec3(0.80392, 0.86275, 0.90196) * a, a) * qt_Opacity;
}
