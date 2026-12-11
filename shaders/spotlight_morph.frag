#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 bounds;
    vec2 padding;
    vec4 tint;
    vec4 outlineTint;
    vec4 shadowTint;
    float shadowRadius;
    vec4 pill;
    vec4 dotA;
    vec4 dotB;
    vec4 dotC;
    vec4 dotD;
    vec4 neck;
} u;

float capsule(vec2 point, vec4 shape) {
    if (shape.z < 0.01)
        return 10000.0;
    vec2 halfSize = shape.zw * 0.5;
    float radius = min(halfSize.x, halfSize.y);
    vec2 delta = abs(point - shape.xy) - (halfSize - radius);
    return length(max(delta, 0.0)) + min(max(delta.x, delta.y), 0.0) - radius;
}

float mergeFields(float a, float b, float limit) {
    float overlap = max(limit - abs(a - b), 0.0);
    return min(a, b) - overlap * overlap / (4.0 * max(limit, 0.001));
}

float shapeField(vec2 point) {
    float a = capsule(point, u.pill);
    float b = capsule(point, u.dotA);
    float c = capsule(point, u.dotB);
    float d = capsule(point, u.dotC);
    float e = capsule(point, u.dotD);
    return min(min(mergeFields(a, b, u.neck.x), mergeFields(b, c, u.neck.y)),
        min(mergeFields(c, d, u.neck.z), mergeFields(d, e, u.neck.w)));
}

void main() {
    vec2 point = qt_TexCoord0 * u.bounds - u.padding;
    float field = shapeField(point);
    float edge = max(0.25, fwidth(field) * 0.5);
    float coverage = 1.0 - smoothstep(-edge, edge, field);
    float rim = smoothstep(-1.25 - edge, -1.25 + edge, field);
    vec4 fill = mix(u.tint, u.outlineTint + u.tint * (1.0 - u.outlineTint.a), rim) * coverage;
    float shadowDistance = shapeField(point - vec2(0.0, u.shadowRadius * 0.2));
    vec4 shadow = u.shadowTint * (1.0 - smoothstep(-u.shadowRadius * 0.2,
        u.shadowRadius, shadowDistance)) * (1.0 - coverage);
    fragColor = (fill + shadow) * u.qt_Opacity;
}
