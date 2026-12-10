#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float vertical;
    float fadeFraction;
    vec2 clippedEdges;
} ubuf;
layout(binding = 1) uniform sampler2D source;

void main() {
    float position = mix(qt_TexCoord0.x, qt_TexCoord0.y, ubuf.vertical);
    float start = smoothstep(0.0, ubuf.fadeFraction, position);
    float end = smoothstep(0.0, ubuf.fadeFraction, 1.0 - position);
    vec2 opacity = mix(vec2(1.0), vec2(start, end), ubuf.clippedEdges);
    fragColor = texture(source, qt_TexCoord0) * (opacity.x * opacity.y * ubuf.qt_Opacity);
}
