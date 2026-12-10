#version 440
// Grow and card optics adapted from Liquid Glass UI's engine.ts and glass-card.tsx.
// Copyright (c) 2026 Bilal Abdullah Gürşen. See liquid_glass.LICENSE.
// Qt supplies the wallpaper texture in output coordinates and composites over niri's blur.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cornerRadius;
    float popupProgress;
    float shapePadding;
    float controlHeight;
    float deviceScale;
    float tintAmount;
    vec2 resolution;
    vec2 viewport;
    vec4 tint;
    vec4 backdropTransform;
    vec2 repeatAxes;
    float backdropAmount;
    float darkGlass;
} ubuf;

layout(binding = 1) uniform sampler2D backdrop;

const vec3 luminance = vec3(0.2126, 0.7152, 0.0722);
const float bevel = 120.0 * 0.42;

float roundRect(vec2 p, vec2 halfSize, float radius) {
    vec2 q = abs(p) - halfSize + radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

float heightAt(float distance) {
    float t = pow(clamp(-distance / bevel, 0.0, 1.0), 1.0 / 1.4);
    return sqrt(1.0 - (1.0 - t) * (1.0 - t));
}

vec3 dim(vec3 k) {
    return pow(clamp(k, 0.0, 1.0), vec3(1.0 / 2.2));
}

vec3 backdropAt(vec2 p, float lod) {
    vec2 uv = ubuf.backdropTransform.xy + p * ubuf.backdropTransform.zw;
    uv = mix(uv, fract(uv), ubuf.repeatAxes);
    vec2 inside = step(0.0, uv) * step(uv, vec2(1.0));
    vec4 c = textureLod(backdrop, clamp(uv, 0.0, 1.0), max(lod, 0.0));
    return mix(ubuf.tint.rgb, c.rgb + (1.0 - c.a) * ubuf.tint.rgb,
        inside.x * inside.y * step(0.001, ubuf.backdropAmount));
}

vec3 bent(vec2 p, vec2 bend, float split, float lod) {
    if (split == 0.0)
        return backdropAt(p + bend, lod);
    return vec3(backdropAt(p + bend * (1.0 + split), lod).r,
        backdropAt(p + bend, lod).g, backdropAt(p + bend * (1.0 - split), lod).b);
}

vec3 frosted(vec2 p, float sigma, float deviceUnit) {
    float lod = max(log2(sigma * 0.8 * deviceUnit) - 0.5, 0.0);
    vec3 sum = vec3(0.0);
    float total = 0.0;
    // The reference's 32-tap golden-angle Gaussian.
    for (int i = 0; i < 32; i++) {
        float f = float(i) + 0.5;
        float r = sqrt(f / 32.0) * 2.5;
        float a = f * 2.39996323;
        float w = exp(-0.5 * r * r);
        sum += backdropAt(p + r * sigma * vec2(cos(a), sin(a)), lod) * w;
        total += w;
    }
    return sum / total;
}

vec3 mirrorPatch(vec2 p, vec2 across, float lod) {
    return backdropAt(p, lod) * 0.4
        + (backdropAt(p + across, lod) + backdropAt(p - across, lod)) * 0.3;
}

vec4 over(vec4 below, vec3 rgb, float alpha) {
    return vec4(rgb * alpha, alpha) + below * (1.0 - alpha);
}

vec4 cardGlass(vec2 px, vec2 local, vec2 dir, vec2 halfSize, float dist, float unit) {
    float rimDepth = max(-dist * unit, 0.0);
    float dark = ubuf.darkGlass;
    // Let niri's non-xray blur show the workspace through the middle of the card.
    vec4 glass = over(vec4(0.0), ubuf.tint.rgb, ubuf.tintAmount);

    // GlassCard's radial pull. Limit the wallpaper contribution to the optical band so
    // the card does not replace whatever window lies underneath with a wallpaper copy.
    float ratio = clamp(1.0 - abs(dist) / (0.7 * min(halfSize.x, halfSize.y)), 0.0, 1.0);
    float bendEdge = pow(ratio, 12.0);
    if (ubuf.backdropAmount > 0.0 && bendEdge > 0.015) {
        vec2 bend = -local / max(length(local), 1e-4) * ubuf.viewport * 0.065 * bendEdge;
        vec3 sharp = bent(px, bend, 0.065, 0.35);
        vec3 frost = frosted(px + bend, 3.0, ubuf.deviceScale);
        vec3 transmitted = mix(sharp, frost, 0.55);
        vec3 straight = backdropAt(px, 0.75);
        vec3 difference = abs(sharp - straight);
        float contrast = max(max(difference.r, difference.g), difference.b);
        float coverage = smoothstep(0.015, 0.6, bendEdge) * smoothstep(0.015, 0.27, contrast);
        transmitted = clamp(mix(vec3(dot(transmitted, luminance)), transmitted, 1.5), 0.0, 1.0);
        glass = over(glass, mix(transmitted, ubuf.tint.rgb, 0.20), coverage * 0.46);
    }

    // The rounded bevel reflects even when the wallpaper is flat or unavailable.
    float facing = max(dot(dir, vec2(-0.7071)), 0.0);
    float away = max(dot(dir, vec2(0.7071)), 0.0);
    float shine = mix(0.08, 0.11, dark) + 0.58 * facing * facing + 0.33 * away * away;
    float innerShade = 1.0 - smoothstep(1.0, 14.0, rimDepth);
    glass = over(glass, vec3(0.0), innerShade * (0.075 + 0.12 * away));
    float shoulder = exp(-rimDepth / 4.5);
    float rim = 1.0 - smoothstep(0.0, 1.65, abs(rimDepth - 1.1));
    glass = over(glass, vec3(1.0), shine * (0.40 * shoulder + 0.60 * rim));
    return glass;
}

void main() {
    float t = clamp(ubuf.popupProgress, 0.0, 1.0);
    float card = smoothstep(0.0, 0.3, t);
    float strength = 1.0 - card;
    float unit = max(ubuf.controlHeight, 1.0) / 120.0;
    float deviceUnit = unit * ubuf.deviceScale;
    vec2 px = qt_TexCoord0 * ubuf.resolution;
    vec2 halfSize = max(vec2(0.5), ubuf.resolution * 0.5 - ubuf.shapePadding) / unit;
    vec2 local = (px - ubuf.resolution * 0.5) / unit;
    float radius = max(0.0, min(ubuf.cornerRadius, min(halfSize.x, halfSize.y) * unit - 0.5)) / unit;
    float dist = roundRect(local, halfSize, radius);
    float aa = max(fwidth(dist), 1e-4);
    float mask = 1.0 - smoothstep(-aa, aa, dist);

    float ny = local.y / halfSize.y;
    float nx = local.x / halfSize.x;
    float soft = 34.0 * mix(0.6, 1.0, t);
    float offset = 22.0 * mix(0.5, 1.0, t);
    float near = 1.0 - smoothstep(-6.0, soft, roundRect(local - vec2(0.0, offset), halfSize, radius));
    float far = 1.0 - smoothstep(-10.0, soft * 1.5, roundRect(local - vec2(0.0, offset * 1.6), halfSize, radius));
    float shadow = (near + far) * (0.12 * mix(0.55, 1.0, t) * strength);
    shadow *= (smoothstep(-0.1, 0.9, ny) * 0.92 + 0.08) * smoothstep(-4.0, 14.0, dist);
    // Adapt the separate CSS card shadow to the translucent Wayland surface.
    float cardDistance = roundRect((px - ubuf.resolution * 0.5 - vec2(0.0, 7.0)) / unit, halfSize, radius) * unit;
    float cardShadow = 1.0 - smoothstep(-6.0, 23.0, cardDistance);
    float edgeDistance = min(min(px.x, px.y), min(ubuf.resolution.x - px.x, ubuf.resolution.y - px.y));
    float shadowAlpha = mix(1.0 - dim(vec3(1.0 - shadow)).r,
        cardShadow * mix(0.105, 0.24, ubuf.darkGlass), card) * smoothstep(0.0, 8.0, edgeDistance);
    vec4 outside = vec4(0.0, 0.0, 0.0, shadowAlpha);
    if (mask <= 0.0) {
        fragColor = outside * ubuf.qt_Opacity;
        return;
    }

    vec2 e = vec2(1.25, 0.0);
    vec2 nextDist = vec2(roundRect(local + e, halfSize, radius), roundRect(local + e.yx, halfSize, radius));
    vec2 dir = normalize(nextDist - dist + 1e-6);
    if (card >= 1.0) {
        fragColor = mix(outside, cardGlass(px, local, dir, halfSize, dist, unit), mask) * ubuf.qt_Opacity;
        return;
    }

    float bendEdge = 1.0 - smoothstep(0.0, bevel * 0.35 * mix(1.0, 0.7, card), -dist);
    vec2 bend = -dir * 44.0 * pow(bendEdge, mix(1.6, 12.0, card)) * unit;
    float lod = max(mix(0.35, 2.2, pow(bendEdge, 1.3)) + log2(deviceUnit / 2.27), 0.0);
    vec3 glass = ubuf.tint.rgb;
    if (ubuf.backdropAmount > 0.0) {
        glass = bent(px, bend, 0.12 * strength * 0.35, lod);
        if (card > 0.0) {
            float sigma = 10.25 * card * mix(1.0, 1.15, pow(bendEdge, 1.3));
            glass = mix(glass, frosted(px + bend, sigma, ubuf.deviceScale), 0.89);
        }
        glass = max(mix(vec3(dot(glass, luminance)), glass, mix(1.0, 1.5, card)), 0.0);
    }

    float top = ((1.0 - smoothstep(-0.05, 0.75, ny)) * (1.0 - nx * 0.12) * 0.18 + 0.02) * strength;
    glass *= dim(1.0 - vec3(1.0, 1.0, 0.72) * top);
    glass = mix(glass, ubuf.tint.rgb, 0.6);

    if (strength > 0.0) {
        float up = max(-dir.y, 0.0);
        float down = max(dir.y, 0.0);
        float left = max(-dir.x, 0.0);
        float right = max(dir.x, 0.0);
        float inner = 0.1 * strength;
        float innerBand = smoothstep(bevel * -0.19, bevel * -0.024, dist);
        glass *= dim(vec3(1.0 - innerBand * (up + left * 0.6 + right * 0.3 + down * 0.15) * inner * 2.2));
        float deepBand = smoothstep(bevel * -0.73, bevel * -0.13, dist);
        glass *= dim(vec3(1.0 - deepBand * left * inner * 2.0));
        float ring = (dist + bevel * 0.45) / (bevel * 0.26);
        glass *= dim(vec3(1.0 - exp(-ring * ring) * (right * 0.9 + up * 0.5 + left * 0.4 + down * 0.3) * inner * 1.5));

        float h = heightAt(dist);
        vec2 gradient = (vec2(heightAt(nextDist.x), heightAt(nextDist.y)) - h) / e.x;
        vec3 normal = normalize(vec3(-gradient * 42.0, 1.0));
        float fresnel = pow(clamp(1.0 - normal.z, 0.0, 1.0), 6.0);
        float rimW = max(1.1 / deviceUnit, 1.0);
        float rimLine = 1.0 - smoothstep(0.0, rimW * 1.6, abs(dist + rimW * 1.8));
        float along = local.y / 30.0;
        float fall = exp(-along * along);
        float studio = right * right * fall * 0.9 + down * down * 0.2 + left * left * 0.55;
        float reach = clamp(ubuf.controlHeight * 0.55, 24.0, 96.0);
        float inside = min(halfSize.x, halfSize.y) * unit;
        float into = clamp(-dist * unit / (0.58 * min(inside, reach)), 0.0, 1.0);
        vec3 bounce = vec3(1.0);
        vec3 under = ubuf.tint.rgb;
        vec3 hue = vec3(0.0);
        float mirror = 0.0;
        if (into < 1.0 && ubuf.backdropAmount > 0.0) {
            const vec3 weights = vec3(0.25, 0.35, 0.4);
            vec2 atRim = px - dir * dist * unit;
            vec2 across = vec2(-dir.y, dir.x) * reach * 0.7;
            // Read the full wallpaper at the same footprint as the reference's half-size surroundings image.
            vec2 sourceScale = vec2(textureSize(backdrop, 0)) * ubuf.backdropTransform.zw;
            float mirrorLod = log2(max(reach * max(sourceScale.x, sourceScale.y), 1.0));
            vec3 seen = vec3(0.0);
            vec3 below = vec3(0.0);
            for (int i = 0; i < 3; i++) {
                float ahead = reach * (1.0 - into) * (0.4 + 0.3 * float(i));
                seen += mirrorPatch(atRim + dir * ahead, across, mirrorLod) * weights[i];
                below += mirrorPatch(atRim - dir * min(ahead, inside), across, mirrorLod) * weights[i];
            }
            vec3 lies = abs(below - ubuf.tint.rgb);
            under = mix(ubuf.tint.rgb, below, smoothstep(0.08, 0.24, max(max(lies.r, lies.g), lies.b)));
            float seenMax = max(max(seen.r, seen.g), seen.b);
            bounce = mix(bounce, seen / max(seenMax, 1e-3), smoothstep(0.08, 0.5, seenMax));
            vec3 differs = (seen - under) * 1.8;
            float much = max(max(abs(differs.r), abs(differs.g)), abs(differs.b));
            hue = differs / max(much, 1e-4);
            float band = (1.0 - into) * 0.7 * smoothstep(0.0, rimW * 1.8, -dist);
            mirror = min(max(rimLine, band) * strength, 1.0) * min(much, 1.0);
        }
        vec3 rim = mix(vec3(1.0), bounce, down * 0.6);
        rim = mix(rim, bounce * 0.6, left * 0.85);
        glass += rim * (rimLine * studio * 0.55 + fresnel * right * 0.02) * strength;
        glass *= 1.0 - max(-hue, 0.0) * mirror * 0.65;
        glass += max(clamp(under + hue, 0.0, 1.0) - glass, 0.0) * mirror;
        glass += vec3(1.0, 0.92, 0.86) * smoothstep(0.72, 0.98, 1.0 - h) * down * 0.08 * strength;
    }

    float alpha = mix(0.78, 0.88, ubuf.darkGlass);
    vec4 material = vec4(clamp(glass, 0.0, 1.0) * alpha, alpha);
    if (card > 0.0)
        material = mix(material, cardGlass(px, local, dir, halfSize, dist, unit), card);
    fragColor = mix(outside, material, mask) * ubuf.qt_Opacity;
}
