pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.common

Item {
    id: root

    default property alias content: viewport.data
    readonly property alias contentItem: viewport
    property real radius: Appearance.cardRadius

    Item {
        id: viewport

        anchors.fill: parent
        clip: true
        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
            && GraphicsInfo.api !== GraphicsInfo.Null && GraphicsInfo.api !== GraphicsInfo.Unknown
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: cornerMask
        }
    }

    Rectangle {
        id: cornerMask

        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: viewport.layer.enabled
    }
}
