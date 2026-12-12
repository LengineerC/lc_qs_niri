pragma ComponentBehavior: Bound

import QtQuick
import qs.common.widgets

Rectangle {
    id: frame

    default property alias contents: crop.content

    RoundedViewport {
        id: crop
        anchors.fill: parent
        anchors.margins: frame.border.width
        radius: Math.max(0, frame.radius - frame.border.width)
    }
}
