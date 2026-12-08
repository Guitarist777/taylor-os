#version 440
// TAYLOR's look flourish (Glow.qml; her ask 2026-12-08, "like Gemini on the Pixel, a cute green flourish"). One pass,
// drawn per pixel by the graphics card:
//   * the frozen picture of her screen, pulled in to a rounded card on black (the squeeze), while `shot` is 1;
//   * a green light that wraps the edges from the bottom middle up both sides to the top (`sweep` 0..1), then stays as a
//     soft living glow (`glow`), its greens drifting slowly around the edge;
//   * little sparkles along the bottom edge when she has learned it (`spark` 0..1);
//   * `grey` 0..1 turns the light grey (she did not look).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // px
    float t;        // seconds since the flourish began
    float inset;    // px the card is pulled in from each edge
    float radius;   // px, the card's corner
    float shot;     // 1 = draw the frozen picture and the black around it
    float sweep;    // 0..1, how far the light has wrapped
    float glow;     // 0..1, the light's strength
    float spark;    // 0..1, the sparkles' run
    float grey;     // 0..1
    float s;        // the screen's size factor (1 at 1440 p tall)
};
layout(binding = 1) uniform sampler2D src;

float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

// signed distance to a rounded box centred at 0 (negative inside)
float box(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 greens(float u) {
    // TAYLOR green, mint, a fresh leaf green and a sea green, round and round
    vec3 a = vec3(0.310, 0.702, 0.525);   // #4FB386
    vec3 b = vec3(0.659, 0.890, 0.776);   // #A8E3C6
    vec3 c = vec3(0.553, 0.878, 0.478);   // #8DE07A
    vec3 d = vec3(0.247, 0.757, 0.647);   // #3FC1A5
    u = fract(u) * 4.0;
    float f = smoothstep(0.0, 1.0, fract(u));
    if (u < 1.0) return mix(a, b, f);
    if (u < 2.0) return mix(b, c, f);
    if (u < 3.0) return mix(c, d, f);
    return mix(d, a, f);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 c = size * 0.5;
    vec2 half_ = c - vec2(inset);
    float d = box(p - c, half_, radius);          // <0 inside the card
    float inside = 1.0 - smoothstep(-0.75, 0.75, d);

    // the frozen screen, scaled into the card, black around it
    vec3 col = vec3(0.0);
    float a = 0.0;
    if (shot > 0.0) {
        vec2 uv = (p - c) / (half_ * 2.0) + 0.5;
        vec3 pic = texture(src, clamp(uv, 0.0, 1.0)).rgb;
        col = pic * inside;
        a = shot;
        col *= shot;
    }

    // where along the edge this pixel is: 0 at the bottom middle, 1 at the top middle, either side
    vec2 v = p - c;
    float ang = atan(v.x, v.y);                   // 0 straight down (y grows downwards), +-pi straight up
    float along = abs(ang) / 3.14159265;

    // the light: strongest right at the card's edge, fading inwards (and a little outwards onto the black)
    // each edge glows on its own and the two near a corner are joined softly (no picture-frame diagonals)
    vec2 e = max(half_ - abs(p - c), 0.0);                    // px in from the side edges and from the top/bottom
    vec2 eb = exp(-e / (95.0 * s));
    vec2 er = exp(-e / (18.0 * s));
    float body = (1.0 - (1.0 - eb.x) * (1.0 - eb.y)) * inside; // the wide soft haze
    float rim = (1.0 - (1.0 - er.x) * (1.0 - er.y)) * inside;  // the bright band at the very edge
    float out_ = exp(-max(d, 0.0) / (8.0 * s)) * (1.0 - inside) * shot;

    // the wrap: lit behind the head, a bright head at `sweep` (past 1 it is all lit, top middle included)
    float sw = sweep * 1.1;
    float lit = 1.0 - smoothstep(sw - 0.07, sw, along);
    float head = exp(-pow((along - sw) / 0.06, 2.0)) * (sweep < 0.999 ? 1.0 : 0.0);
    vec3 g = greens(along * 0.8 - 0.10 * t);
    g = mix(g, vec3(0.50, 0.53, 0.52), grey);

    // how strong the light is here, 0..1; its colour stays green (never washed to white on a bright screen)
    float k = glow * (lit * (1.0 * body + 0.9 * rim + 0.6 * out_) + head * (0.9 * body + 0.8 * rim + out_));
    k = 1.0 - exp(-1.8 * k);                                  // soft limit
    vec3 tint = mix(g, vec3(0.93, 1.0, 0.96), 0.22 * rim);    // a breath of white only at the very edge

    // sparkles along the bottom: 18 little stars, each twinkling once as the run passes it
    float sp = 0.0;
    if (spark > 0.0 && spark < 1.0) {
        for (int i = 0; i < 18; i++) {
            float fi = float(i);
            float x = (fi + 0.5 + (h(fi) - 0.5) * 0.8) / 18.0 * size.x;
            float y = size.y - inset - (14.0 + 46.0 * h(fi + 3.1)) * s;
            float when = abs(x / size.x - 0.5) * 1.3 + 0.08 * h(fi + 9.7);   // from the middle out
            float life = clamp((spark - when * 0.6) / 0.35, 0.0, 1.0);
            float tw = sin(life * 3.14159265);
            vec2 q = (p - vec2(x, y)) / (1.7 * s);
            float star = exp(-dot(q, q) / 18.0) + 0.8 * exp(-abs(q.x) / 1.8 - abs(q.y) / 16.0) + 0.8 * exp(-abs(q.y) / 1.8 - abs(q.x) / 16.0);
            sp += star * tw * (0.6 + 0.4 * h(fi + 1.3));
        }
    }
    sp = clamp(sp, 0.0, 1.0);

    // premultiplied: over the frozen picture (shot) or see-through over her live screen
    float la = max(k * 0.92, sp);
    vec3 lc = tint * k * 0.92 * (1.0 - sp) + mix(vec3(0.66, 0.89, 0.78), vec3(1.0), 0.45) * sp;
    col = col * (1.0 - la) + lc;
    a = clamp(a + la * (1.0 - a), 0.0, 1.0);
    fragColor = vec4(col, a) * qt_Opacity;
}
