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

    readonly property color primary: Theme.palette.m3primary
    readonly property color secondary: Theme.palette.m3secondary
    readonly property color tertiary: Theme.palette.m3tertiary
    readonly property int waveMode: ["line", "wave", "area", "waveSpectrum",
        "curve-outline", "curve-filled"].indexOf(style)
    readonly property bool gpuWave: waveMode >= 0 && GraphicsInfo.api !== GraphicsInfo.Software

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

    function trace(ctx, points, smooth, extend) {
        if (extend)
            ctx.lineTo(points[0].x, points[0].y);
        else
            ctx.moveTo(points[0].x, points[0].y);
        for (let i = 1; i < points.length; i++) {
            const a = points[i - 1];
            const b = points[i];
            if (smooth) {
                const middle = (a.x + b.x) / 2;
                ctx.bezierCurveTo(middle, a.y, middle, b.y, b.x, b.y);
            } else {
                ctx.lineTo(b.x, b.y);
            }
        }
    }

    ShaderEffect {
        id: waveform

        anchors.fill: parent
        visible: root.gpuWave
        fragmentShader: Qt.resolvedUrl("../../shaders/desktop_spectrum_waveform.frag.qsb")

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
        property vector4d bands6
        property vector4d bands7
        property vector4d bands8
        property vector4d bands9
        property vector4d bands10
        property vector4d bands11
        property vector4d bands12
        property vector4d bands13
        property vector4d bands14
        property vector4d bands15
        property var displayedLevels: Array(64).fill(0)

        FrameAnimation {
            running: root.visible && root.audible && root.gpuWave
            onTriggered: {
                const elapsed = Math.min(frameTime, 0.05);
                const attack = 1 - Math.exp(-elapsed * 64);
                const release = 1 - Math.exp(-elapsed * 38);
                const levels = waveform.displayedLevels;
                for (let i = 0; i < levels.length; i++) {
                    const target = root.sample(i / (levels.length - 1));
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

        function bands(ctx, count, mode) {
            const slot = width / count;
            const gap = Math.min(slot / 3, 5 * pixel);
            const center = height / 2;
            const gradient = ctx.createLinearGradient(0, 0, 0, height);
            gradient.addColorStop(0, tint(root.primary, 0.96));
            if (mode === "spectrum")
                gradient.addColorStop(0.5, tint(root.primary, 0.9));
            gradient.addColorStop(1, tint(root.secondary, 0.63));
            for (let i = 0; i < count; i++) {
                const x = slot * i + (i === 0 ? 0 : gap / 2);
                const right = slot * (i + 1) - (i === count - 1 ? 0 : gap / 2);
                const w = right - x;
                const strength = root.sample(i / (count - 1));
                const amplitude = Math.max(2 * pixel, strength * height);
                ctx.fillStyle = gradient;
                if (mode === "mirror") {
                    ctx.fillRect(x, center - amplitude / 2, w, amplitude / 2);
                    ctx.fillStyle = tint(root.secondary, 0.38);
                    ctx.fillRect(x, center, w, amplitude / 2);
                } else {
                    const y = mode === "bars" ? height - amplitude : center - amplitude / 2;
                    const radius = Math.min(w / 4, amplitude / 2, 4 * pixel);
                    ctx.beginPath();
                    ctx.roundedRect(x, y, w, amplitude, radius, radius);
                    ctx.fill();
                }
            }
        }

        function curves(ctx, mode) {
            const mirrored = mode === "wave" || mode === "waveSpectrum";
            const smooth = mirrored || mode === "curve-outline" || mode === "curve-filled";
            const filled = mode === "area" || mode === "curve-filled" || mode === "waveSpectrum";
            const baseline = mirrored ? height / 2 : height - pixel;
            const top = Array.from({ length: 65 }, (_, i) => {
                const t = i / 64;
                return Qt.point(t * width, baseline - root.sample(t) * (baseline - pixel));
            });
            const bottom = mirrored ? top.map(point => Qt.point(point.x, height - point.y)) : [];
            const fillEnd = Math.max(pixel, height - 3 * pixel);
            const gradient = ctx.createLinearGradient(0, 0, 0, fillEnd);
            gradient.addColorStop(0, tint(root.primary, 0.58));
            gradient.addColorStop(0.72, tint(root.secondary, 0.18));
            gradient.addColorStop(1, tint(root.secondary, 0));

            if (filled) {
                ctx.beginPath();
                root.trace(ctx, top, smooth, false);
                if (mirrored) {
                    root.trace(ctx, bottom.slice().reverse(), smooth, true);
                } else {
                    ctx.lineTo(width, baseline);
                    ctx.lineTo(0, baseline);
                }
                ctx.closePath();
                ctx.fillStyle = gradient;
                ctx.fill();
            }

            ctx.lineWidth = 2 * pixel;
            ctx.strokeStyle = filled ? fadedStroke(ctx, root.primary, 0.94) : tint(root.primary, 0.94);
            ctx.beginPath();
            root.trace(ctx, top, smooth, false);
            ctx.stroke();
            if (mirrored) {
                ctx.strokeStyle = filled ? fadedStroke(ctx, root.secondary, 0.65) : tint(root.secondary, 0.65);
                ctx.beginPath();
                root.trace(ctx, bottom, true, false);
                ctx.stroke();
            }
            if (mode === "line") {
                ctx.fillStyle = root.primary;
                for (let i = 0; i < top.length; i += 4) {
                    ctx.beginPath();
                    ctx.arc(top[i].x, top[i].y, 2 * pixel, 0, 2 * Math.PI);
                    ctx.fill();
                }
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
            const y = height / 2;
            const outer = Math.min(x, y) - 3 * pixel;
            if (outer <= 0)
                return;
            const inner = outer * (ring ? 0.5 : 0.48);
            const cover = inner * 0.83;
            ctx.lineWidth = 1.5 * pixel;
            ctx.strokeStyle = tint(root.secondary, 0.75);
            ctx.beginPath();
            ctx.arc(x, y, inner, 0, 2 * Math.PI);
            ctx.stroke();

            if (ring) {
                ctx.save();
                ctx.beginPath();
                ctx.arc(x, y, cover, 0, 2 * Math.PI);
                ctx.clip();
                if (root.coverSource.toString() !== "" && isImageLoaded(root.coverSource))
                    ctx.drawImage(root.coverSource, x - cover, y - cover, 2 * cover, 2 * cover);
                else {
                    const disc = ctx.createLinearGradient(x, y - cover, x, y + cover);
                    disc.addColorStop(0, tint(root.primary, 0.8));
                    disc.addColorStop(1, tint(root.tertiary, 0.45));
                    ctx.fillStyle = disc;
                    ctx.fillRect(x - cover, y - cover, 2 * cover, 2 * cover);
                }
                ctx.restore();
            }

            const spokes = ring ? 84 : 54;
            const rotation = ring ? Date.now() / 18000 : 0;
            ctx.lineWidth = (ring ? 2.2 : 2.8) * pixel;
            for (let i = 0; i < spokes; i++) {
                const phase = i / (spokes - (ring ? 0 : 1));
                const angle = rotation + (ring ? 2 * Math.PI * phase : Math.PI * (0.75 + 1.5 * phase));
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
                root.trace(ctx, ribbon, true, false);
                ctx.lineTo(width, height);
                ctx.lineTo(0, height);
                ctx.closePath();
                ctx.fillStyle = gradient;
                ctx.fill();

                ctx.beginPath();
                root.trace(ctx, ribbon, true, false);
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
                bands(ctx, root.style === "spectrum" ? Math.max(64, root.levels.length)
                    : root.levels.length, root.style);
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
