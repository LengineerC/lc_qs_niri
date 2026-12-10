pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

Item {
    id: glyph

    required property string value
    required property color fillColor
    required property real stroke
    readonly property real inset: stroke * 0.58

    readonly property list<string> digitPaths: [
        "M 0.58 0.02 C 0.28 -0.01 0.08 0.20 0.06 0.50 C 0.04 0.80 0.21 1.01 0.49 0.98 C 0.77 0.95 0.92 0.72 0.94 0.43 C 0.96 0.16 0.84 0.04 0.58 0.02",
        "M 0.16 0.24 L 0.54 0.03 L 0.43 0.97",
        "M 0.14 0.23 C 0.29 0.01 0.69 -0.04 0.84 0.15 C 1.00 0.36 0.73 0.52 0.53 0.64 L 0.10 0.96 L 0.78 0.96",
        "M 0.18 0.13 C 0.43 -0.03 0.79 0.01 0.84 0.23 C 0.88 0.40 0.72 0.49 0.53 0.52 C 0.76 0.51 0.88 0.64 0.83 0.79 C 0.77 1.00 0.39 1.04 0.12 0.88",
        "M 0.76 0.97 L 0.83 0.03 M 0.78 0.11 L 0.10 0.65 L 0.87 0.65",
        "M 0.84 0.06 L 0.27 0.06 L 0.18 0.48 C 0.41 0.39 0.75 0.42 0.82 0.63 C 0.90 0.88 0.55 1.06 0.14 0.88",
        "M 0.79 0.08 C 0.42 0.14 0.16 0.39 0.12 0.68 C 0.08 0.96 0.43 1.05 0.69 0.91 C 0.95 0.77 0.84 0.49 0.59 0.46 C 0.42 0.43 0.25 0.49 0.15 0.62",
        "M 0.13 0.07 L 0.88 0.07 L 0.34 0.97",
        "M 0.55 0.02 C 0.28 0.01 0.15 0.16 0.20 0.32 C 0.25 0.48 0.68 0.51 0.76 0.31 C 0.84 0.11 0.70 0.02 0.55 0.02 M 0.48 0.50 C 0.20 0.52 0.08 0.72 0.17 0.87 C 0.28 1.05 0.70 1.02 0.80 0.81 C 0.90 0.60 0.69 0.50 0.48 0.50",
        "M 0.78 0.48 C 0.63 0.60 0.26 0.57 0.18 0.34 C 0.09 0.09 0.36 -0.04 0.62 0.04 C 0.84 0.11 0.83 0.33 0.78 0.48 C 0.71 0.73 0.55 0.90 0.29 0.98"
    ]

    Shape {
        x: glyph.inset
        y: glyph.inset
        width: Math.max(1, glyph.width - glyph.inset * 2)
        height: Math.max(1, glyph.height - glyph.inset * 2)
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            scale: Qt.size(Math.max(1, glyph.width - glyph.inset * 2),
                Math.max(1, glyph.height - glyph.inset * 2))
            strokeColor: glyph.fillColor
            strokeWidth: glyph.stroke
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            fillColor: "transparent"

            PathSvg {
                path: glyph.value.length === 1 ? glyph.digitPaths[Number(glyph.value)] ?? "" : ""
            }
        }
    }
}
