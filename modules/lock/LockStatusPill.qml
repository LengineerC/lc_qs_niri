pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Rectangle {
    id: root

    required property string label
    required property string icon
    property bool playing: false
    property color foreground: playing ? Appearance.barOnPrimary : Appearance.barPrimary

    implicitWidth: content.width + Appearance.px(18)
    implicitHeight: Appearance.px(26)
    radius: height / 2
    color: playing ? Appearance.barPrimary : Appearance.withAlpha(Appearance.barPrimary, 0.09)

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Appearance.px(6)

        AppText {
            visible: !root.playing
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            color: root.foreground
            font.family: Appearance.iconFontFamily
            font.pixelSize: Appearance.px(14)
            font.weight: Font.Normal
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.playing
            height: Appearance.px(14)
            spacing: Appearance.px(2)

            Repeater {
                model: root.playing ? 4 : 0
                delegate: Rectangle {
                    id: level
                    required property int index

                    anchors.verticalCenter: parent.verticalCenter
                    width: Appearance.px(2)
                    radius: width / 2
                    color: root.foreground

                    SequentialAnimation on height {
                        running: level.visible && root.playing
                        loops: Animation.Infinite
                        NumberAnimation {
                            from: Appearance.px(4)
                            to: Appearance.px(level.index === 0 ? 10 : 14)
                            duration: 190 + (level.index * 83) % 210
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            to: Appearance.px(4)
                            duration: 260
                            easing.type: Easing.InOutSine
                        }
                    }
                }
            }
        }

        AppText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: root.foreground
            font.pixelSize: Appearance.px(13)
            font.weight: Font.DemiBold
        }
    }
}
