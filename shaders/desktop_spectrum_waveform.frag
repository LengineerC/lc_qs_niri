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
    vec4 bands6;
    vec4 bands7;
    vec4 bands8;
    vec4 bands9;
    vec4 bands10;
    vec4 bands11;
    vec4 bands12;
    vec4 bands13;
    vec4 bands14;
    vec4 bands15;
} ubuf;

const int lastBand = 63;

float level(int index) {
    int band = index % 4;
    switch (index / 4) {
    case 0: return ubuf.bands0[band];
    case 1: return ubuf.bands1[band];
    case 2: return ubuf.bands2[band];
    case 3: return ubuf.bands3[band];
    case 4: return ubuf.bands4[band];
    case 5: return ubuf.bands5[band];
    case 6: return ubuf.bands6[band];
    case 7: return ubuf.bands7[band];
    case 8: return ubuf.bands8[band];
    case 9: return ubuf.bands9[band];
    case 10: return ubuf.bands10[band];
    case 11: return ubuf.bands11[band];
    case 12: return ubuf.bands12[band];
    case 13: return ubuf.bands13[band];
    case 14: return ubuf.bands14[band];
    default: return ubuf.bands15[band];
    }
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

    float band = clamp(uv.x, 0.0, 1.0) * float(lastBand);
    int index = int(floor(band));
    float progress = fract(band);
    if (mirrored || mode >= 4)
        progress = smoothstep(0.0, 1.0, progress);
    float height = mix(level(index), level(min(index + 1, lastBand)), progress);
    float pixel = 1.0 / ubuf.resolution.y;
    float baseline = mirrored ? 0.5 : 1.0 - pixel;
    float top = baseline - height * (baseline - pixel);
    float bottom = mirrored ? 1.0 - top : baseline;

    vec3 primary = ubuf.primaryColor.rgb;
    vec3 secondary = ubuf.secondaryColor.rgb;
    vec4 color = vec4(0.0);
    if (filled) {
        // Reach zero before the fill ends so its last pixels blend into the wallpaper.
        float fadeWidth = max(pixel, min(0.28, (bottom - top) * 0.65));
        float fade = smoothstep(0.0, fadeWidth, bottom - 2.0 * pixel - uv.y);
        float alpha = mix(0.58, 0.09, uv.y) * step(top, uv.y) * fade;
        color = over(color, mix(primary, secondary, uv.y), alpha);
    }
    if (mirrored)
        color = over(color, secondary, 0.65 * stroke(uv.y - bottom));
    color = over(color, primary, 0.94 * stroke(uv.y - top));

    if (mode == 0) {
        int point = int(round(band));
        vec2 position = vec2(float(point) / float(lastBand), baseline - level(point) * baseline);
        float distance = length((uv - position) * ubuf.resolution);
        color = over(color, primary, 1.0 - smoothstep(1.0, 3.0, distance));
    }
    if (filled)
        color *= smoothstep(3.0 * pixel, 9.0 * pixel, 1.0 - uv.y);
    fragColor = color * ubuf.qt_Opacity;
}
