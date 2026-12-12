pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Item {
    id: root

    required property var levels
    required property bool audible
    property string style: "bars"
    property url coverSource: ""
    property url previousCoverSource: ""

    // Shared by the Canvas styles and the GPU waveform uniforms.
    readonly property bool monochrome: ShellSettings.barFrostedGlass
    readonly property color primary: monochrome ? "#ffffff" : Theme.palette.m3primary
    readonly property color secondary: monochrome ? "#bcbcbc" : Theme.palette.m3secondary
    readonly property color tertiary: monochrome ? "#808080" : Theme.palette.m3tertiary
    readonly property bool radialStyle: style === "circular" || style === "ring"
    readonly property int waveMode: ["line", "wave", "area", "waveSpectrum",
        "curve-outline", "curve-filled"].indexOf(style)
    readonly property bool gpuWave: waveMode >= 0 && GraphicsInfo.api !== GraphicsInfo.Software
    readonly property int curvePointCount: 24 // Matches the number of control points in the spline shader.

    opacity: audible ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation {
            duration: Appearance.fastDuration
            easing.type: Easing.OutCubic
        }
    }

    onLevelsChanged: if (visible && !gpuWave) painter.requestPaint()
    onVisibleChanged: if (visible && !gpuWave) painter.requestPaint()
    onPrimaryChanged: painter.requestPaint()
    onSecondaryChanged: painter.requestPaint()
    onTertiaryChanged: painter.requestPaint()
    onStyleChanged: painter.requestPaint()

    onCoverSourceChanged: {
        if (previousCoverSource.toString() !== "")
            painter.unloadImage(previousCoverSource);
        if (coverSource.toString() !== "")
            painter.loadImage(coverSource);
        previousCoverSource = coverSource;
        painter.requestPaint();
    }

    function sample(position) {
        const band = position * (levels.length - 1);
        const index = Math.floor(band);
        const fraction = band - index;
        const first = levels[index] ?? 0;
        const next = levels[index + 1] ?? first;
        return Math.sqrt(Math.min(1, (first + (next - first) * fraction) / 1000));
    }

    function curveSample(index) {
        const step = 1 / (curvePointCount - 1);
        const t = index / (curvePointCount - 1);
        return (sample(Math.max(0, t - step))
            + 4 * sample(Math.max(0, t - step / 2)) + 6 * sample(t)
            + 4 * sample(Math.min(1, t + step / 2))
            + sample(Math.min(1, t + step))) / 16;
    }

    function curveSlope(left, right) {
        return left * right > 0 ? 2 * left * right / (left + right) : 0;
    }

    function trace(ctx, points, extend) {
        if (extend)
            ctx.lineTo(points[0].x, points[0].y);
        else
            ctx.moveTo(points[0].x, points[0].y);
        for (let i = 1; i < points.length; i++) {
            const a = points[i - 1];
            const b = points[i];
            const delta = b.y - a.y;
            const before = points[Math.max(0, i - 2)];
            const after = points[Math.min(points.length - 1, i + 1)];
            const startSlope = curveSlope(a.y - before.y, delta);
            const endSlope = curveSlope(delta, after.y - b.y);
            const dx = (b.x - a.x) / 3;
            ctx.bezierCurveTo(a.x + dx, a.y + startSlope / 3,
                b.x - dx, b.y - endSlope / 3, b.x, b.y);
        }
    }

    ShaderEffect {
        id: waveform

        anchors.fill: parent
        visible: root.gpuWave
        fragmentShader: Qt.resolvedUrl("../../shaders/desktop_spectrum_curves_24.frag.qsb")

        readonly property real mode: root.waveMode
        readonly property real strokeWidth: Appearance.px(2)
        readonly property vector2d resolution: Qt.vector2d(width, height)
        readonly property color primaryColor: root.primary
        readonly property color secondaryColor: root.secondary
        property vector4d bands0
        property vector4d bands1
        property vector4d bands2
        property vector4d bands3
        property vector4d bands4
        property vector4d bands5
        property var displayedLevels: Array(root.curvePointCount).fill(0)
        readonly property var targetLevels: root.gpuWave && root.audible
            ? Array.from({ length: root.curvePointCount }, (_, i) => root.curveSample(i)) : []

        FrameAnimation {
            running: root.visible && root.audible && root.gpuWave
            onTriggered: {
                const elapsed = Math.min(frameTime, 0.05);
                const attack = 1 - Math.exp(-elapsed * 64);
                const release = 1 - Math.exp(-elapsed * 38);
                const levels = waveform.displayedLevels;
                for (let i = 0; i < levels.length; i++) {
                    const target = waveform.targetLevels[i];
                    levels[i] += (target - levels[i]) * (target > levels[i] ? attack : release);
                }
                for (let i = 0; i < levels.length; i += 4) {
                    waveform["bands" + (i / 4)] = Qt.vector4d(
                        levels[i], levels[i + 1], levels[i + 2], levels[i + 3]);
                }
            }
        }
    }

    Canvas {
        id: painter

        // Preserve edge-to-edge geometry while limiting the texture upload on wide outputs.
        readonly property real rasterScale: Math.max(1, root.width / 1800)
        readonly property real pixel: ShellSettings.scale / rasterScale
        width: root.width / rasterScale
        height: root.height / rasterScale
        transform: Scale { xScale: painter.rasterScale; yScale: painter.rasterScale }
        visible: !root.gpuWave
        antialiasing: true

        onImageLoaded: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function tint(color, alpha) {
            return Appearance.withAlpha(color, alpha);
        }

        function fadedStroke(ctx, color, alpha) {
            const start = Math.max(0, height - 9 * pixel);
            const end = Math.max(start + pixel, height - 3 * pixel);
            const gradient = ctx.createLinearGradient(0, start, 0, end);
            gradient.addColorStop(0, tint(color, alpha));
            gradient.addColorStop(1, tint(color, 0));
            return gradient;
        }

        function bands(ctx, mode) {
            const bottom = mode === "bars";
            const centered = mode === "spectrum";
            const span = width * (bottom ? 1 : centered ? 0.78 : 0.86);
            const count = centered ? 64 : Math.max(2, Math.floor(width / (12 * pixel)));
            const slot = span / count;
            const barWidth = bottom ? Math.min(4 * pixel, slot * 0.75)
                : slot - Math.min(2 * pixel, slot / 3);
            const start = (width - span + slot - barWidth) / 2;
            const maxHeight = Math.min(height - 2 * pixel, 220 * pixel);
            const baseline = height - pixel;
            const center = height / 2;
            const gradient = ctx.createLinearGradient(0, 0, 0, height);
            gradient.addColorStop(0, tint(bottom ? root.primary : root.secondary, 0.96));
            if (!bottom)
                gradient.addColorStop(0.5, tint(root.primary, 0.96));
            gradient.addColorStop(1, tint(root.secondary, bottom ? 0.63 : 0.96));
            ctx.fillStyle = gradient;
            ctx.beginPath();
            for (let i = 0; i < count; i++) {
                const x = start + slot * i;
                const amplitude = Math.max(pixel, root.sample(i / (count - 1)) * maxHeight);
                if (!bottom) {
                    ctx.rect(x, center - amplitude / 2, barWidth, amplitude);
                    continue;
                }
                const y = baseline - amplitude;
                const right = x + barWidth;
                const radius = Math.min(barWidth / 2, amplitude);
                ctx.moveTo(x, baseline);
                ctx.lineTo(x, y + radius);
                ctx.quadraticCurveTo(x, y, x + radius, y);
                ctx.lineTo(right - radius, y);
                ctx.quadraticCurveTo(right, y, right, y + radius);
                ctx.lineTo(right, baseline);
                ctx.closePath();
            }
            ctx.fill();
        }

        function curves(ctx, mode) {
            const mirrored = mode === "wave" || mode === "waveSpectrum";
            const area = mode === "area";
            const filled = area || mode === "curve-filled" || mode === "waveSpectrum";
            const baseline = mirrored ? height / 2 : height - pixel;
            const top = Array.from({ length: root.curvePointCount }, (_, i) => {
                const x = i / (root.curvePointCount - 1) * width;
                return Qt.point(x, baseline - root.curveSample(i) * (baseline - pixel));
            });
            const bottom = mirrored ? top.map(point => Qt.point(point.x, height - point.y)) : [];
            const fillEnd = Math.max(pixel, height - 3 * pixel);
            const gradient = ctx.createLinearGradient(0, 0, 0, fillEnd);
            gradient.addColorStop(0, tint(root.primary, area ? 0.78 : 0.58));
            gradient.addColorStop(0.72, tint(root.secondary, area ? 0.28 : 0.18));
            gradient.addColorStop(1, tint(root.secondary, 0));

            if (filled) {
                ctx.beginPath();
                root.trace(ctx, top, false);
                if (mirrored) {
                    root.trace(ctx, bottom.slice().reverse(), true);
                } else {
                    ctx.lineTo(width, baseline);
                    ctx.lineTo(0, baseline);
                }
                ctx.closePath();
                ctx.fillStyle = gradient;
                ctx.fill();
            }

            ctx.lineWidth = 2 * pixel;
            ctx.strokeStyle = filled ? fadedStroke(ctx, root.primary, area ? 0.8 : 0.94)
                : tint(root.primary, 0.94);
            ctx.beginPath();
            root.trace(ctx, top, false);
            ctx.stroke();
            if (mirrored) {
                ctx.strokeStyle = filled ? fadedStroke(ctx, root.secondary, 0.65) : tint(root.secondary, 0.65);
                ctx.beginPath();
                root.trace(ctx, bottom, false);
                ctx.stroke();
            }
            if (mode === "line") {
                ctx.fillStyle = root.primary;
                ctx.beginPath();
                for (const point of top) {
                    ctx.moveTo(point.x + 2 * pixel, point.y);
                    ctx.arc(point.x, point.y, 2 * pixel, 0, 2 * Math.PI);
                }
                ctx.fill();
            }
        }

        function points(ctx, particles) {
            const columns = Math.max(2, Math.min(120, Math.round(width / (14 * pixel))));
            const rows = particles ? 5 : Math.max(2, Math.min(18, Math.floor(height / (14 * pixel))));
            const stride = width / columns;
            const step = height / rows;
            if (!particles) {
                ctx.fillStyle = tint(root.secondary, 0.12);
                ctx.beginPath();
                const dotRadius = Math.min(stride / 3, 2.6 * pixel);
                for (let row = 0; row < rows; row++) {
                    for (let i = 0; i < columns; i++) {
                        const x = (i + 0.5) * stride;
                        const y = (row + 0.5) * step;
                        ctx.moveTo(x + dotRadius, y);
                        ctx.arc(x, y, dotRadius, 0, 2 * Math.PI);
                    }
                }
                ctx.fill();
            }
            for (let row = 0; row < rows; row++) {
                ctx.fillStyle = tint(row % 3 === 0 ? root.primary : root.secondary,
                    particles ? 0.92 - row * 0.15 : 0.92 - 0.36 * row / rows);
                ctx.beginPath();
                for (let i = 0; i < columns; i++) {
                    const position = i / (columns - 1);
                    const amplitude = root.sample(position);
                    if (!particles && amplitude * rows <= row)
                        continue;
                    const jitter = particles ? (i % 2 ? 1 : -1) * row * pixel : 0;
                    const x = (i + 0.5) * stride + jitter;
                    const y = particles ? height - amplitude * (row + 1) * step
                        : height - (row + 0.5) * step;
                    const radius = Math.min(stride / 3, (particles ? 3.2 - row * 0.46 : 3.5) * pixel);
                    ctx.moveTo(x + radius, y);
                    ctx.arc(x, y, radius, 0, 2 * Math.PI);
                }
                ctx.fill();
            }
        }

        function radial(ctx, ring) {
            const x = width / 2;
            const y = height;
            const outer = Math.min(width * 0.23, y - 4 * pixel);
            if (outer <= 0)
                return;
            const inner = outer * (ring ? 0.5 : 0.48);
            const cover = inner * 0.83;
            ctx.lineWidth = 1.5 * pixel;
            ctx.strokeStyle = tint(root.secondary, 0.75);
            ctx.beginPath();
            ctx.arc(x, y, inner, Math.PI, 2 * Math.PI);
            ctx.stroke();

            if (ring) {
                ctx.save();
                ctx.beginPath();
                ctx.arc(x, y, cover, Math.PI, 2 * Math.PI);
                ctx.closePath();
                ctx.clip();
                // Keep album artwork in its original colors, even with glass enabled.
                if (root.coverSource.toString() !== "" && isImageLoaded(root.coverSource))
                    ctx.drawImage(root.coverSource, x - cover, y - cover, 2 * cover, 2 * cover);
                else {
                    const disc = ctx.createLinearGradient(x, y - cover, x, y);
                    disc.addColorStop(0, tint(root.primary, 0.8));
                    disc.addColorStop(1, tint(root.tertiary, 0.45));
                    ctx.fillStyle = disc;
                    ctx.fillRect(x - cover, y - cover, 2 * cover, cover);
                }
                ctx.restore();
            }

            const spokes = ring ? 72 : 54;
            ctx.lineWidth = (ring ? 2 : 2.8) * pixel;
            for (let i = 0; i < spokes; i++) {
                const phase = i / (spokes - 1);
                const angle = Math.PI * (1 + phase);
                const amplitude = root.sample(ring ? Math.abs(2 * phase - 1) : phase);
                const radius = inner + (outer - inner) * (0.1 + 0.9 * amplitude);
                const cos = Math.cos(angle);
                const sin = Math.sin(angle);
                ctx.strokeStyle = Appearance.mix(root.secondary, root.primary, amplitude);
                ctx.beginPath();
                ctx.moveTo(x + cos * inner, y + sin * inner);
                ctx.lineTo(x + cos * radius, y + sin * radius);
                ctx.stroke();
            }
        }

        function aurora(ctx) {
            const time = Date.now() / 1000;
            const colors = [root.secondary, root.tertiary, root.primary];
            for (let layer = 0; layer < colors.length; layer++) {
                const ribbon = Array.from({ length: 65 }, (_, i) => {
                    const t = i / 64;
                    const sway = Math.sin(t * 9 + time * 0.7 + layer * 1.8);
                    const crest = 0.28 + layer * 0.085 + root.sample(t) * 0.36 + sway * 0.12;
                    return Qt.point(t * width, height * (1 - crest));
                });
                const gradient = ctx.createLinearGradient(0, 0, 0, Math.max(pixel, height - 3 * pixel));
                gradient.addColorStop(0, tint(colors[layer], 0.07));
                gradient.addColorStop(0.48, tint(colors[layer], 0.43));
                gradient.addColorStop(1, tint(colors[layer], 0));
                ctx.beginPath();
                root.trace(ctx, ribbon, false);
                ctx.lineTo(width, height);
                ctx.lineTo(0, height);
                ctx.closePath();
                ctx.fillStyle = gradient;
                ctx.fill();

                ctx.beginPath();
                root.trace(ctx, ribbon, false);
                ctx.strokeStyle = tint(colors[layer], 0.7);
                ctx.lineWidth = 2 * pixel;
                ctx.stroke();
            }
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            if (root.levels.length < 2 || width <= 0 || height <= 0)
                return;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";

            switch (root.style) {
            case "bars":
            case "mirror":
            case "spectrum":
                bands(ctx, root.style);
                break;
            case "dots":
            case "particles":
                points(ctx, root.style === "particles");
                break;
            case "circular":
            case "ring":
                radial(ctx, root.style === "ring");
                break;
            case "aurora":
                aurora(ctx);
                break;
            default:
                curves(ctx, root.style);
                break;
            }
        }
    }
}
