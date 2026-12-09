#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float mode;
    float strokeWidth;
    vec2 resolution;
    vec4 primaryColor;
    vec4 secondaryColor;
    vec4 bands0;
    vec4 bands1;
    vec4 bands2;
    vec4 bands3;
    vec4 bands4;
    vec4 bands5;
} ubuf;

const int lastPoint = 23;

float level(int index) {
    int point = index % 4;
    switch (index / 4) {
    case 0: return ubuf.bands0[point];
    case 1: return ubuf.bands1[point];
    case 2: return ubuf.bands2[point];
    case 3: return ubuf.bands3[point];
    case 4: return ubuf.bands4[point];
    default: return ubuf.bands5[point];
    }
}

float curveSlope(float left, float right) {
    return left * right > 0.0 ? 2.0 * left * right / (left + right) : 0.0;
}

float curveHeight(float point) {
    int i = min(int(point), lastPoint - 1);
    float progress = point - float(i);
    float start = level(i);
    float end = level(i + 1);
    float delta = end - start;
    float startSlope = curveSlope(start - level(max(i - 1, 0)), delta);
    float endSlope = curveSlope(delta, level(min(i + 2, lastPoint)) - end);
    return start + progress * (startSlope + progress * (3.0 * delta - 2.0 * startSlope - endSlope
        + progress * (startSlope + endSlope - 2.0 * delta)));
}

vec4 over(vec4 background, vec3 color, float alpha) {
    return vec4(color * alpha, alpha) + background * (1.0 - alpha);
}

float stroke(float distance) {
    float aa = max(fwidth(distance), 1.0 / ubuf.resolution.y);
    float line = ubuf.strokeWidth / ubuf.resolution.y * 0.5;
    return 1.0 - smoothstep(max(0.0, line - aa * 0.5),
                            line + aa * 0.5, abs(distance));
}

void main() {
    vec2 uv = qt_TexCoord0;
    int mode = int(ubuf.mode);
    bool mirrored = mode == 1 || mode == 3;
    bool filled = mode == 2 || mode == 3 || mode == 5;
    bool area = mode == 2;

    float pixel = 1.0 / ubuf.resolution.y;
    float baseline = mirrored ? 0.5 : 1.0 - pixel;
    float amplitude = baseline - pixel;
    float point = clamp(uv.x, 0.0, 1.0) * float(lastPoint);
    float top = baseline - curveHeight(point) * amplitude;
    float bottom = mirrored ? 1.0 - top : baseline;

    vec3 primary = ubuf.primaryColor.rgb;
    vec3 secondary = ubuf.secondaryColor.rgb;
    vec4 color = vec4(0.0);
    if (filled) {
        // Reach zero before the fill ends so its last pixels blend into the wallpaper.
        float fadeWidth = max(pixel, min(0.28, (bottom - top) * 0.65));
        float fade = smoothstep(0.0, fadeWidth, bottom - 2.0 * pixel - uv.y);
        float alpha = mix(area ? 0.78 : 0.58, 0.09, uv.y) * step(top, uv.y) * fade;
        color = over(color, mix(primary, secondary, uv.y), alpha);
    }
    if (mirrored)
        color = over(color, secondary, 0.65 * stroke(uv.y - bottom));
    color = over(color, primary, (area ? 0.8 : 0.94) * stroke(uv.y - top));

    if (mode == 0) {
        int nearest = int(round(point));
        vec2 position = vec2(float(nearest) / float(lastPoint), baseline - level(nearest) * amplitude);
        float distance = length((uv - position) * ubuf.resolution);
        color = over(color, primary, 1.0 - smoothstep(1.0, 3.0, distance));
    }
    if (filled)
        color *= smoothstep(3.0 * pixel, 9.0 * pixel, 1.0 - uv.y);
    fragColor = color * ubuf.qt_Opacity;
}
