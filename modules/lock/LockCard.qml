pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Rectangle {
    id: root

    required property string headerIcon
    required property string headerTitle
    property alias headerAccessories: header.data
    default property alias bodyContent: body.data

    readonly property bool compact: height < Appearance.px(178)
    readonly property int padding: Appearance.px(16)

    color: ShellSettings.barFrostedGlass
        ? Appearance.withAlpha("white", 0.085)
        : Appearance.mix(Appearance.barLayer1, Appearance.barPrimaryContainer, 0.09)
    radius: Appearance.featureRadius
    border.width: 1
    border.color: Appearance.barLayer0Border
    clip: true

    LockCardHeader {
        id: header

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: root.padding
        }
        height: Appearance.px(28)
        icon: root.headerIcon
        title: root.headerTitle
    }

    Item {
        id: body

        anchors {
            top: header.bottom
            topMargin: Appearance.px(6)
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: root.padding
            rightMargin: root.padding
            bottomMargin: root.compact ? Appearance.px(10) : root.padding
        }
    }
}
