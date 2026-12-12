pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "ClockGlyphs.js" as Glyphs

Shape {
    id: glyph

    required property string value
    required property color fillColor

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        scale: Qt.size(glyph.width / 14, glyph.height / 18)
        strokeWidth: -1
        fillColor: glyph.fillColor
        fillRule: ShapePath.OddEvenFill
        PathSvg { path: Glyphs.paths[glyph.value] ?? "" }
    }
}
