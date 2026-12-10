#version 440
// Optics adapted from Liquid Glass UI (Bilal Abdullah Gürşen, MIT):
// https://github.com/bilalgursen/liquid-glass
// See liquid_glass.LICENSE. The QML port composites over Niri's live blur.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cornerRadius;
    float unit;
    float tintAmount;
    vec2 resolution;
    vec2 viewport;
    vec4 tint;
    vec4 backdropTransform;
    vec2 repeatAxes;
    float backdropAmount;
    float lens;
    float darkGlass;
} ubuf;

layout(binding = 1) uniform sampler2D backdrop;

float roundedRect(vec2 p, vec2 halfSize, float radius) {
    vec2 q = abs(p) - halfSize + radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

vec3 backdropAt(vec2 p) {
    vec2 uv = ubuf.backdropTransform.xy + p * ubuf.backdropTransform.zw;
    uv = mix(uv, fract(uv), ubuf.repeatAxes);
    vec2 inside = step(0.0, uv) * step(uv, vec2(1.0));
    return texture(backdrop, clamp(uv, 0.0, 1.0)).rgb * inside.x * inside.y;
}

// Split the channels along the bend, following Liquid Glass UI's bent().
vec3 bent(vec2 p, vec2 bend, float split) {
    return vec3(backdropAt(p + bend * (1.0 + split)).r,
                backdropAt(p + bend).g,
                backdropAt(p + bend * (1.0 - split)).b);
}

float bevelHeight(float distance, float bevel) {
    float t = pow(clamp(-distance / bevel, 0.0, 1.0), 1.0 / 1.4);
    return sqrt(1.0 - (1.0 - t) * (1.0 - t));
}

vec4 over(vec4 below, vec3 rgb, float opacity) {
    return vec4(rgb * opacity, opacity) + below * (1.0 - opacity);
}

void main() {
    vec2 halfSize = ubuf.resolution * 0.5;
    vec2 p = qt_TexCoord0 * ubuf.resolution;
    vec2 local = p - halfSize;
    float radius = min(ubuf.cornerRadius, min(halfSize.x, halfSize.y));
    float dist = roundedRect(local, halfSize, radius);
    float aa = max(fwidth(dist), 0.001);
    float mask = 1.0 - smoothstep(-aa, aa, dist);
    float bevel = min(13.0 * ubuf.unit, min(halfSize.x, halfSize.y) * 0.85);
    bevel = max(bevel, 0.1);
    float e = 1.25 * ubuf.unit;
    vec2 dx = vec2(e, 0.0);
    vec2 dy = vec2(0.0, e);
    float distX = roundedRect(local + dx, halfSize, radius);
    float distY = roundedRect(local + dy, halfSize, radius);
    vec2 dir = normalize(vec2(distX - dist, distY - dist) + 1e-6);

    // GlassCard uses a radial pull of 6.5% of the viewport, with a 0.7
    // half-size band and a power-12 falloff. Compact glass uses a bezel.
    float ratio = clamp(1.0 - abs(dist) / max(0.7 * min(halfSize.x, halfSize.y), 0.1), 0.0, 1.0);
    float radialFalloff = pow(ratio, 12.0);
    vec2 radialBend = -local / max(length(local), 1e-4)
        * radialFalloff * ubuf.viewport * 0.065;
    float x = clamp(-dist / bevel, 0.0, 1.0);
    float bezelFalloff = 1.0 - sqrt((2.0 - x) * x);
    vec2 bezelBend = -dir * 20.0 * ubuf.unit * bezelFalloff;
    vec2 bend = mix(radialBend, bezelBend, ubuf.lens);
    float edge = clamp(mix(radialFalloff, bezelFalloff, ubuf.lens), 0.0, 1.0);

    float h = bevelHeight(dist, bevel);
    vec2 grad = vec2(bevelHeight(distX, bevel) - h, bevelHeight(distY, bevel) - h) / e;
    vec3 normal = normalize(vec3(-grad * 42.0 * ubuf.unit, 1.0));
    float fresnel = pow(clamp(1.0 - normal.z, 0.0, 1.0), 6.0);

    vec4 glass = over(vec4(0.0), ubuf.tint.rgb, ubuf.tintAmount);
    if (ubuf.backdropAmount > 0.0 && edge > 0.002) {
        float spread = 0.07 * ubuf.lens;
        float frost = 3.0 * ubuf.unit;
        vec3 transmitted = bent(p, bend, spread) * 0.5;
        transmitted += (backdropAt(p + bend + vec2(frost, 0.0))
            + backdropAt(p + bend - vec2(frost, 0.0))
            + backdropAt(p + bend + vec2(0.0, frost))
            + backdropAt(p + bend - vec2(0.0, frost))) * 0.125;
        float luma = dot(transmitted, vec3(0.2126, 0.7152, 0.0722));
        transmitted = clamp(mix(vec3(luma), transmitted, 1.5), 0.0, 1.0);
        vec3 tinted = mix(transmitted, ubuf.tint.rgb, ubuf.tintAmount);
        glass = over(glass, tinted, ubuf.backdropAmount * sqrt(edge));
    }

    // The glass bevel catches a narrow upper-left highlight and a weaker
    // lower-right echo. The broad inner bands follow the source optics.
    float up = clamp(-dir.y, 0.0, 1.0);
    float left = clamp(-dir.x, 0.0, 1.0);
    float down = clamp(dir.y, 0.0, 1.0);
    float right = clamp(dir.x, 0.0, 1.0);
    float rimW = max(aa, 0.95 * ubuf.unit);
    float rimLine = 1.0 - smoothstep(0.0, rimW * 1.6, abs(dist + rimW * 1.8));
    float facing = clamp(dot(dir, normalize(vec2(-0.7, -0.7))), 0.0, 1.0);
    float away = clamp(dot(dir, normalize(vec2(0.7, 0.7))), 0.0, 1.0);
    float light = facing * facing * 0.9 + away * away * 0.55;
    float innerBand = smoothstep(-0.19 * bevel, -0.024 * bevel, dist);
    float shadow = innerBand * (up + left * 0.6 + right * 0.3 + down * 0.15);
    glass = over(glass, vec3(0.02), clamp(shadow * mix(0.055, 0.12, ubuf.darkGlass), 0.0, 0.2));
    glass = over(glass, vec3(1.0, 0.97, 0.92),
        clamp(rimLine * (0.12 + light * 0.45) + fresnel * light * 0.17, 0.0, 0.72));
    fragColor = glass * (mask * ubuf.qt_Opacity);
}
