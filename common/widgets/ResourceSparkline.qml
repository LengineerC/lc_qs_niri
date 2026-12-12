pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.common

Shape {
    id: root

    property var samples: []
    property color lineColor: Appearance.barPrimary
    // Both directions share a scale. Horizontal tangents keep peaks within the measured range.
    property real maximum: 1024
    readonly property real inset: Appearance.px(3)
    readonly property real plotBottom: Math.max(inset, height - inset)
    readonly property real lastX: Math.max(inset, width - inset)
    readonly property real lastY: sampleY(samples[samples.length - 1] ?? 0)
    readonly property string curvePath: {
        const count = samples.length;
        if (!count)
            return "";
        let y = sampleY(samples[0]);
        let path = "M " + inset + " " + y;
        if (count === 1)
            return path + " H " + lastX;
        const step = (lastX - inset) / (count - 1);
        for (let i = 1; i < count; ++i) {
            const mid = inset + step * (i - 0.5);
            const next = sampleY(samples[i]);
            path += " C " + mid + " " + y + " " + mid + " " + next
                + " " + (inset + step * i) + " " + next;
            y = next;
        }
        return path;
    }

    function sampleY(value) {
        return plotBottom - (plotBottom - inset) * Math.max(0, Math.min(1, value / Math.max(1, maximum)));
    }

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: -1
        fillGradient: LinearGradient {
            x1: 0; y1: 0; x2: 0; y2: root.height
            GradientStop { position: 0; color: Appearance.withAlpha(root.lineColor, 0.28) }
            GradientStop { position: 1; color: "transparent" }
        }
        PathSvg {
            path: root.curvePath ? root.curvePath + " V " + root.plotBottom + " H " + root.inset + " Z" : ""
        }
    }

    ShapePath {
        fillColor: "transparent"
        strokeColor: root.lineColor
        strokeWidth: Appearance.px(2)
        capStyle: ShapePath.RoundCap
        PathSvg { path: root.curvePath }
    }

    Rectangle {
        visible: root.samples.length > 0
        x: root.lastX - radius
        y: root.lastY - radius
        width: root.inset * 2
        height: width
        radius: width / 2
        color: root.lineColor
    }
}
