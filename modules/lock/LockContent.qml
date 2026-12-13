pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services
import "../../common/ClockFormat.js" as ClockFormat

Item {
    id: root

    property var context: null
    property date now: new Date()

    readonly property bool showCards: width >= Appearance.px(800)
        && height >= Appearance.px(480)
    readonly property int cardSpacing: Appearance.px(12)
    // Interpolate in unscaled layout units, from the smallest three-column
    // layout to a full-height desktop panel. Keep the compact layout intact.
    readonly property real centerExpansion: showCards
        ? Math.min(1, Math.max(0, height / Appearance.px(480) - 1)) : 0
    function centerPx(base, expanded) {
        return Appearance.px(base + (expanded - base) * centerExpansion);
    }

    readonly property int clockSize: Math.max(Appearance.px(28),
        Math.floor(Math.min(centerPx(96, 132), height * 0.16,
            (showCards ? width * 0.35 : width) / (ShellSettings.use12HourClock ? 3.7 : 3))))
    readonly property int inputFontSize: Appearance.fontSize
        + Math.round(Appearance.px(4) * centerExpansion)
    readonly property int inputIconSize: centerPx(18, 22)

    function forceAuthFocus() {
        passwordInput.forceActiveFocus();
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    RowLayout {
        anchors.fill: parent
        spacing: Appearance.px(16)

        ColumnLayout {
            visible: root.showCards
            Layout.preferredWidth: root.width * 0.29
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.cardSpacing

            LockWeatherCard {
                Layout.fillWidth: true
                Layout.preferredHeight: root.height * 0.30
                topLeftRadius: Appearance.px(30)
            }

            LockFastfetchCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            LockMediaCard {
                Layout.fillWidth: true
                Layout.preferredHeight: root.height * 0.30
                bottomLeftRadius: Appearance.px(30)
            }
        }

        ColumnLayout {
            Layout.preferredWidth: root.width * 0.38
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.showCards ? root.centerPx(10, 16) : Appearance.px(4)

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Appearance.px(5)

                AppText {
                    text: ShellSettings.use12HourClock
                        ? ClockFormat.twelveHour(root.now, true)
                        : I18n.locale.toString(root.now, "HH")
                    color: Appearance.barLayer0Text
                    font {
                        family: Appearance.fontFamily
                        pixelSize: root.clockSize
                        weight: Font.Bold
                    }
                }

                AppText {
                    text: ":"
                    color: Appearance.barPrimary
                    font {
                        family: Appearance.fontFamily
                        pixelSize: root.clockSize
                        weight: Font.Bold
                    }
                }

                AppText {
                    text: I18n.locale.toString(
                        root.now, "mm")
                    color: Appearance.barLayer0Text
                    font {
                        family: Appearance.fontFamily
                        pixelSize: root.clockSize
                        weight: Font.Bold
                    }
                }

                AppText {
                    visible: ShellSettings.use12HourClock
                    Layout.leftMargin: Appearance.spacingTiny
                    text: Qt.formatTime(root.now, "AP")
                    color: Appearance.barPrimary
                    font.pixelSize: Math.round(root.clockSize * 0.42)
                    font.weight: Font.Bold
                }
            }

            AppText {
                Layout.fillWidth: true
                text: I18n.locale.toString(
                    root.now, "dddd, MMMM d")
                color: Appearance.barTertiary
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font {
                    family: Appearance.fontFamily
                    pixelSize: root.showCards ? root.centerPx(21, 27) : Appearance.px(17)
                    weight: Font.DemiBold
                }
            }

            UserAvatar {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: root.showCards ? root.centerPx(26, 42) : Appearance.px(6)
                implicitSize: Math.min(
                    root.centerPx(112, 152),
                    root.height * (root.showCards ? 0.19 : 0.15))
                imageInset: Appearance.px(3)
            }

            AppText {
                Layout.fillWidth: true
                text: UserService.displayName
                color: Appearance.barLayer0Text
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font {
                    family: Appearance.fontFamily
                    pixelSize: Appearance.fontSize + root.centerPx(3, 8)
                    weight: Font.DemiBold
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                Layout.maximumWidth: root.centerPx(390, 470)
                Layout.topMargin: root.showCards ? root.centerPx(18, 28) : Appearance.px(6)
                implicitHeight: root.showCards ? root.centerPx(56, 68) : Appearance.px(49)
                radius: Appearance.fullRadius
                color: passwordInput.activeFocus
                    ? Appearance.barLayer3 : Appearance.barLayer2
                border.width: passwordInput.activeFocus ? 2 : 1
                transform: Translate { id: authOffset }

                border.color: root.context?.showFailure
                    ? Appearance.barError
                    : passwordInput.activeFocus
                        ? Appearance.barPrimary
                        : Appearance.barOutline

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: root.centerPx(18, 22)
                        rightMargin: root.centerPx(7, 10)
                    }
                    spacing: root.centerPx(10, 14)

                    AppText {
                        id: authStateIcon

                        text: root.context?.unlockInProgress
                            ? "󰔟" : "󰌾"
                        color: root.context?.showFailure
                            ? Appearance.barError
                            : Appearance.barPrimary
                        font {
                            family: Appearance.iconFontFamily
                            weight: Font.Normal
                            pixelSize: root.inputIconSize
                        }

                        RotationAnimation on rotation {
                            running: root.context
                                ?.unlockInProgress ?? false
                            loops: Animation.Infinite
                            from: 0
                            to: 360
                            duration: 800
                            onStopped: authStateIcon.rotation = 0
                        }
                    }

                    AppTextInput {
                        id: passwordInput

                        Layout.fillWidth: true
                        color: Appearance.barLayer0Text
                        selectionColor: Appearance.barPrimary
                        selectedTextColor:
                            Appearance.barOnPrimary
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        passwordMaskDelay: 0
                        clip: true
                        enabled: !(root.context
                            ?.unlockInProgress ?? false)
                        font {
                            family: Appearance.fontFamily
                            pixelSize: root.inputFontSize
                            letterSpacing: Appearance.px(4)
                        }

                        onTextChanged: {
                            if (root.context
                                    && root.context.currentText
                                        !== text)
                                root.context.currentText = text;
                        }
                        onAccepted: {
                            if (root.context)
                                root.context.tryUnlock();
                        }

                        AppText {
                            anchors {
                                fill: parent
                                verticalCenter: parent.verticalCenter
                            }
                            visible: !passwordInput.text
                            text: I18n.tr("enterPassword")
                            color: Appearance.barSubtext
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            font {
                                family: Appearance.fontFamily
                                pixelSize: root.inputFontSize
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: root.centerPx(39, 48)
                        implicitHeight: implicitWidth
                        radius: Appearance.fullRadius
                        color: unlockArea.containsMouse
                            ? Appearance.barPrimary
                            : Appearance.barPrimaryContainer
                        scale: unlockArea.pressed ? 0.92 : 1

                        AppText {
                            anchors.centerIn: parent
                            text: "󰌑"
                            color: unlockArea.containsMouse
                                ? Appearance.barOnPrimary
                                : Appearance.barPrimaryContainerText
                            font {
                                family: Appearance.iconFontFamily
                                weight: Font.Normal
                                pixelSize: root.inputIconSize
                            }
                        }

                        MouseArea {
                            id: unlockArea
                            anchors.fill: parent
                            enabled: passwordInput.text.length > 0
                                && !(root.context
                                    ?.unlockInProgress ?? false)
                            hoverEnabled: true
                            cursorShape: enabled
                                ? Qt.PointingHandCursor
                                : Qt.ArrowCursor
                            onClicked: root.context.tryUnlock()
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: Appearance.fastDuration
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    z: -1
                    onClicked: passwordInput.forceActiveFocus()
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Appearance.fastDuration
                    }
                }
            }

            // Status text overlays the lower spacer without re-centering the login form.
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 0

                AppText {
                    anchors.top: parent.top
                    width: parent.width
                    text: root.context?.unlockInProgress
                        ? I18n.tr("authenticating")
                        : root.context?.showFailure
                            ? I18n.tr("incorrectPassword")
                            : ""
                    color: root.context?.showFailure
                        ? Appearance.barError
                        : Appearance.barSubtext
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    font.pixelSize: Appearance.smallFontSize
                        + Math.round(Appearance.px(3) * root.centerExpansion)
                }
            }
        }

        ColumnLayout {
            visible: root.showCards
            Layout.preferredWidth: root.width * 0.29
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.cardSpacing

            LockNotificationCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                topRightRadius: Appearance.px(30)
            }

            LockResourceCard {
                Layout.fillWidth: true
                Layout.preferredHeight: root.height * 0.42
                bottomRightRadius: Appearance.px(30)
            }
        }
    }

    Connections {
        target: root.context
        ignoreUnknownSignals: true

        function onCurrentTextChanged() {
            if (passwordInput.text
                    !== root.context.currentText)
                passwordInput.text =
                    root.context.currentText;
        }

        function onUnlockFailed() {
            passwordInput.clear();
            passwordInput.forceActiveFocus();
            failureShake.restart();
        }
    }

    SequentialAnimation {
        id: failureShake

        NumberAnimation {
            target: authOffset
            property: "x"
            to: -Appearance.px(8)
            duration: 55
        }
        NumberAnimation {
            target: authOffset
            property: "x"
            to: Appearance.px(8)
            duration: 80
        }
        NumberAnimation {
            target: authOffset
            property: "x"
            to: 0
            duration: 55
        }
    }
}
