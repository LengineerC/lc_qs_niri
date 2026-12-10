pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Rectangle {
    id: root

    property color surfaceColor: Appearance.barSurfaceColor
    property bool applyLiquidGlass: true
    property alias sampleWallpaper: optics.sampleWallpaper
    property alias lensShape: optics.lensShape
    property alias windowOffset: optics.windowOffset
    property alias transformProgress: optics.transformProgress
    property alias liquidTint: optics.tint
    property alias liquidOpacity: optics.tintAmount
    readonly property bool drawingLiquidGlass: optics.drawing

    color: drawingLiquidGlass ? "transparent" : surfaceColor

    LiquidGlass {
        id: optics

        anchors.fill: parent
        applyMaterial: root.applyLiquidGlass
        cornerRadius: root.radius
    }
}
