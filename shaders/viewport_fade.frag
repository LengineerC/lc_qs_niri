#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 viewportSize;
    float radius;
    float fadeFraction;
    vec2 clippedEdges;
} ubuf;
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 halfSize = ubuf.viewportSize / 2.0;
    float radius = min(ubuf.radius, min(halfSize.x, halfSize.y));
    vec2 fromCorner = abs(qt_TexCoord0 * ubuf.viewportSize - halfSize) - (halfSize - radius);
    float distance = length(max(fromCorner, 0.0)) + min(max(fromCorner.x, fromCorner.y), 0.0) - radius;
    float edge = max(0.25, fwidth(distance) / 2.0);
    float corners = 1.0 - smoothstep(-edge, edge, distance);

    float start = smoothstep(0.0, ubuf.fadeFraction, qt_TexCoord0.y);
    float end = smoothstep(0.0, ubuf.fadeFraction, 1.0 - qt_TexCoord0.y);
    vec2 fade = mix(vec2(1.0), vec2(start, end), ubuf.clippedEdges);
    fragColor = texture(source, qt_TexCoord0) * (corners * fade.x * fade.y * ubuf.qt_Opacity);
}
