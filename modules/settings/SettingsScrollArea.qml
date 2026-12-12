pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import qs.common
import qs.common.widgets

FadingViewport {
    id: root

    required property Item pageHeading
    default property alias contents: body.data
    property alias contentY: viewport.contentY

    anchors {
        top: pageHeading.bottom
        left: parent.left
        right: parent.right
        bottom: parent.bottom
        topMargin: Appearance.spacingMedium
        leftMargin: Appearance.pagePadding
        rightMargin: Appearance.px(6)
        bottomMargin: Appearance.panelPadding
    }

    fadeFlickable: viewport
    layer.enabled: scrollExtent > 0 && GraphicsInfo.api !== GraphicsInfo.Software
    layer.smooth: true

    Flickable {
        id: viewport

        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: body.height
        boundsBehavior: Flickable.StopAtBounds
        property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: viewport }
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        MouseArea {
            anchors.fill: parent
            onClicked: root.forceActiveFocus()
        }

        Item {
            id: body
            width: viewport.width - Appearance.px(10)
            height: childrenRect.height
        }
    }
}
