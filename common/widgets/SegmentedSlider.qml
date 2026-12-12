pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import qs.common

Controls.Slider {
    id: root

    property bool useBarPalette: false
    property string valueText: ""
    property string iconText: ""
    property color iconColor: controlPalette.layer1Text
    readonly property color fillText: useBarPalette ? Appearance.barOnPrimary : Theme.palette.m3onPrimary
    signal iconActivated

    implicitHeight: Appearance.largeControlHeight
    leftPadding: 0
    rightPadding: 0
    topPadding: 0
    bottomPadding: 0

    BarPalette {
        id: controlPalette
        enabled: root.useBarPalette
    }

    background: Item {
        id: sliderTrack

        readonly property real handleCenter:
            root.visualPosition * (width - sliderHandle.width)
                + sliderHandle.width / 2
        readonly property real handleGap: Appearance.px(5)

        x: root.leftPadding
        y: root.topPadding + root.availableHeight / 2 - height / 2
        width: root.availableWidth
        height: Appearance.compactControlHeight

        Rectangle {
            width: Math.max(0,
                sliderTrack.handleCenter - sliderTrack.handleGap)
            height: parent.height
            radius: Math.min(Appearance.fieldRadius, width / 2)
            topRightRadius: Math.min(Appearance.detailRadius, width / 2)
            bottomRightRadius: topRightRadius
            color: root.enabled ? controlPalette.primary : controlPalette.layer1Active
        }

        Rectangle {
            x: Math.min(parent.width,
                sliderTrack.handleCenter + sliderTrack.handleGap)
            width: Math.max(0, parent.width - x)
            height: parent.height
            radius: Math.min(Appearance.fieldRadius, width / 2)
            topLeftRadius: Math.min(Appearance.detailRadius, width / 2)
            bottomLeftRadius: topLeftRadius
            color: controlPalette.layer1Active
            border.width: 1
            border.color: Appearance.withAlpha(controlPalette.outline, 0.5)
        }

        AppText {
            readonly property bool fitsFill: sliderTrack.handleCenter - sliderTrack.handleGap
                >= width + Appearance.controlRadius + Appearance.spacingTiny

            anchors.verticalCenter: parent.verticalCenter
            x: fitsFill ? Appearance.controlRadius
                : sliderTrack.handleCenter + sliderTrack.handleGap + Appearance.spacingSmall
            text: root.valueText
            color: root.enabled && fitsFill ? root.fillText : controlPalette.layer1Text
            font {
                family: Appearance.fontFamily
                pixelSize: Appearance.smallFontSize
            }
        }

        Item {
            id: iconSlot
            readonly property bool fitsTrack: sliderTrack.handleCenter + sliderTrack.handleGap
                <= parent.width - width - Appearance.spacingTiny

            anchors.verticalCenter: parent.verticalCenter
            x: fitsTrack ? parent.width - width - Appearance.px(5)
                : sliderTrack.handleCenter - sliderTrack.handleGap - width
            width: Appearance.iconButtonSize
            height: parent.height

            AppText {
                anchors.centerIn: parent
                text: root.iconText
                color: root.enabled && !iconSlot.fitsTrack ? root.fillText : root.iconColor
                font {
                    family: Appearance.iconFontFamily
                    weight: Font.Normal
                    pixelSize: Appearance.px(16)
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.enabled
                cursorShape: enabled
                    ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.iconActivated()
            }
        }

        Rectangle {
            anchors {
                right: parent.right
                rightMargin: Appearance.px(3)
                verticalCenter: parent.verticalCenter
            }
            width: Appearance.px(3)
            height: width
            radius: width / 2
            visible: sliderTrack.handleCenter + sliderTrack.handleGap < parent.width - Appearance.px(6)
            color: controlPalette.subtext
        }
    }

    handle: Rectangle {
        id: sliderHandle

        x: root.leftPadding + root.visualPosition
            * (root.availableWidth - width)
        y: root.topPadding + root.availableHeight / 2 - height / 2
        implicitWidth: Appearance.px(3)
        implicitHeight: root.height
        radius: Appearance.fullRadius
        color: root.enabled ? controlPalette.primary : controlPalette.subtext
    }
}
