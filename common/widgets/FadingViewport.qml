pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Item {
    id: root

    required property Flickable fadeFlickable
    property real radius: Appearance.cardRadius

    readonly property real fadeLength: Math.min(Appearance.px(14), height / 3)
    readonly property real scrollOffset: fadeFlickable.contentY - fadeFlickable.originY
    readonly property real scrollExtent: fadeFlickable.contentHeight - fadeFlickable.height
    readonly property real topFade: Math.max(0, Math.min(1, scrollOffset / Math.max(1, fadeLength)))
    readonly property real bottomFade: Math.max(0, Math.min(1, (scrollExtent - scrollOffset) / Math.max(1, fadeLength)))

    // Keep the layer active while an unmapped window still reports GraphicsInfo.Unknown.
    // The Flickable clips its contents before the layer applies the rounded fade.
    layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
    layer.effect: ShaderEffect {
        property var source
        readonly property vector2d viewportSize: Qt.vector2d(root.width, root.height)
        readonly property real radius: root.radius
        readonly property real fadeFraction: Math.max(0.001, root.fadeLength / Math.max(1, root.height))
        readonly property vector2d clippedEdges: Qt.vector2d(root.topFade, root.bottomFade)
        fragmentShader: Qt.resolvedUrl("../../shaders/viewport_fade.frag.qsb")
    }
}
