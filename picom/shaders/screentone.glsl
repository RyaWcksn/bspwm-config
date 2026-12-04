#version 330
// Manga screentone for translucent windows (used on polybar).
// Draws a 45-degree halftone dot grid on the see-through background only;
// text and icons (fully opaque pixels) are left untouched.

in vec2 texcoord;            // pixel position inside the window
uniform sampler2D tex;
uniform float opacity;
vec4 default_post_processing(vec4 c);

const float CELL     = 5.0;  // distance between dots (px)
const float RADIUS   = 1.25; // dot radius (px)
const float STRENGTH = 0.20; // how much more opaque the dots are than the background

vec4 window_shader() {
    vec4 c = texelFetch(tex, ivec2(texcoord), 0);

    // 45-degree rotated grid, like printed screentone
    vec2 p = mat2(0.7071, -0.7071, 0.7071, 0.7071) * texcoord;
    vec2 off = mod(p, CELL) - 0.5 * CELL;
    float m = 1.0 - smoothstep(RADIUS - 0.5, RADIUS + 0.5, length(off));

    // only on the translucent background, never on text
    m *= step(0.01, c.a) * (1.0 - step(0.97, c.a));

    if (m > 0.0) {
        float a = min(1.0, c.a + STRENGTH * m);
        c.rgb *= a / c.a;     // colours are premultiplied by alpha
        c.a = a;
    }
    return default_post_processing(c);
}
