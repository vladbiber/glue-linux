#version 440
// The ribbon: two translucent sheets of strands drifting across the screen,
// white and premultiplied, drawn over the month gradient.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
};

// one strand across the screen; k shifts its phases so neighbours fan out and meet
float strand(float x, float t, float k) {
    return 0.6 + 0.05 * x
        + 0.060 * sin(x * 2.7 + t * 0.19 + k)
        + 0.028 * sin(x * 5.1 - t * 0.29 + k * 1.9)
        + 0.012 * sin(x * 9.3 + t * 0.43 + k * 3.1);
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float t = time;
    float a = 0.0;
    for (int s = 0; s < 2; s++) {
        float k0 = float(s) * 2.3;
        float top = 1.0;
        float bot = 0.0;
        for (int i = 0; i < 6; i++) {
            float y = strand(uv.x, t, k0 + float(i) * 0.3);
            top = min(top, y);
            bot = max(bot, y);
            float d = (uv.y - y) * 170.0;
            a += 0.05 * exp(-d * d);
        }
        // soft sheet with bright rims; it glows where it turns edge-on
        float inside = smoothstep(top - 0.01, top + 0.004, uv.y) * (1.0 - smoothstep(bot - 0.004, bot + 0.01, uv.y));
        float rim = exp(-pow((uv.y - top) * 70.0, 2.0)) + exp(-pow((uv.y - bot) * 70.0, 2.0));
        a += inside * (0.07 + 0.22 * (1.0 - smoothstep(0.0, 0.09, bot - top))) + rim * 0.12;
    }
    a *= 0.65 + 0.35 * sin(uv.x * 2.2 - t * 0.07 + 1.0);

    // a few twinkling motes close to the ribbon
    vec2 g = uv * vec2(48.0, 30.0);
    vec2 id = floor(g);
    float h = hash(id);
    vec2 c = id + 0.5 + 0.7 * (vec2(hash(id + 3.7), hash(id + 9.1)) - 0.5);
    float tw = max(0.0, sin(t * (0.6 + h * 1.4) + h * 60.0));
    float near = exp(-pow((uv.y - strand(uv.x, t, 0.5)) * 9.0, 2.0));
    a += step(0.95, h) * near * tw * tw * smoothstep(0.25, 0.0, length(g - c)) * 0.7;

    a = clamp(a, 0.0, 0.85) * qt_Opacity;
    fragColor = vec4(a, a, a, a);
}
