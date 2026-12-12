pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services

Item {
    id: root

    signal closeRequested

    implicitWidth: Appearance.px(410)
    implicitHeight: contentColumn.implicitHeight + Appearance.px(28)

    function perform(action) {
        closeRequested();
        Qt.callLater(() => {
            switch (action) {
            case "lock":
                LockService.lock();
                break;
            case "poweroff":
                UserService.powerOff();
                break;
            case "reboot":
                UserService.reboot();
                break;
            case "logout":
                UserService.logout();
                break;
            case "suspend":
                UserService.suspend();
                break;
            }
        });
    }

    component PanelText: AppText {
        color: Appearance.barLayer1Text
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.fontSize
        }
    }

    component PowerAction: Rectangle {
        id: actionButton

        required property string action
        required property string icon
        required property string label
        property bool destructive: false
        property real holdProgress: 0
        property bool holdTriggered: false
        readonly property int holdDuration: 300
        readonly property bool hovered: actionHover.hovered

        Layout.fillWidth: true
        implicitHeight: Appearance.px(52)
        radius: Appearance.detailRadius
        color: destructive
            ? Appearance.mix(Appearance.barLayer2, Appearance.barError, hovered ? 0.17 : 0.06)
            : hovered ? Appearance.barLayer1Hover : Appearance.barLayer2
        scale: actionPressArea.pressed ? 0.985 : 1

        function beginHold() {
            holdReset.stop();
            holdAnimation.stop();
            holdProgress = 0;
            holdTriggered = false;
            holdAnimation.restart();
        }

        function resetHold() {
            holdAnimation.stop();
            holdReset.stop();
            holdProgress = 0;
            holdTriggered = false;
        }

        function cancelHold() {
            if (holdTriggered)
                return;
            holdAnimation.stop();
            if (holdProgress > 0)
                holdReset.restart();
        }

        Item {
            anchors {
                fill: parent
                margins: 1
            }
            clip: true

            Item {
                width: parent.width * actionButton.holdProgress
                height: parent.height
                clip: true

                Rectangle {
                    width: actionButton.width - 2
                    height: parent.height
                    radius: actionButton.radius
                    topLeftRadius: actionButton.topLeftRadius
                    topRightRadius: actionButton.topRightRadius
                    bottomLeftRadius: actionButton.bottomLeftRadius
                    bottomRightRadius: actionButton.bottomRightRadius
                    color: Appearance.withAlpha(actionButton.destructive
                        ? Appearance.barError : Appearance.barPrimary, 0.16)
                }
            }
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: Appearance.px(15)
                rightMargin: Appearance.px(15)
            }
            spacing: Appearance.spacingMedium

            Rectangle {
                implicitWidth: Appearance.controlHeight
                implicitHeight: Appearance.controlHeight
                radius: width / 2
                color: actionButton.destructive ? Appearance.barErrorContainer : Appearance.barLayer1

                AppText {
                    anchors.centerIn: parent
                    text: actionButton.icon
                    color: actionButton.destructive ? Appearance.barOnErrorContainer : Appearance.barPrimary
                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(17)
                    }
                }
            }

            PanelText {
                Layout.fillWidth: true
                text: actionButton.label
                color: actionButton.destructive ? Appearance.barError : Appearance.barLayer0Text
                font.weight: Font.DemiBold
            }

            Rectangle {
                visible: actionButton.hovered || actionButton.holdProgress > 0
                implicitWidth: Appearance.px(44)
                implicitHeight: Appearance.px(5)
                radius: height / 2
                color: Appearance.withAlpha(actionButton.destructive
                    ? Appearance.barError : Appearance.barPrimary, actionButton.hovered ? 0.18 : 0.09)

                Rectangle {
                    width: parent.width * actionButton.holdProgress
                    height: parent.height
                    radius: height / 2
                    color: actionButton.destructive ? Appearance.barError : Appearance.barPrimary
                }
            }
        }

        // Keep hover and press tracking independent. MouseArea.containsMouse
        // can briefly flip while an animated delegate is being re-evaluated,
        // which was visible as a flash on the destructive power-off action.
        HoverHandler {
            id: actionHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            id: actionPressArea

            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            cursorShape: Qt.PointingHandCursor

            onPressed: actionButton.beginHold()
            onReleased: actionButton.cancelHold()
            onCanceled: actionButton.cancelHold()
            onPositionChanged: mouse => {
                if (pressed && (mouse.x < 0 || mouse.x > width || mouse.y < 0 || mouse.y > height))
                    actionButton.cancelHold();
            }
        }

        NumberAnimation {
            id: holdAnimation

            target: actionButton
            property: "holdProgress"
            from: 0
            to: 1
            duration: actionButton.holdDuration
            easing.type: Easing.Linear
            onFinished: {
                actionButton.holdTriggered = true;
                root.perform(actionButton.action);
                actionButton.resetHold();
            }
        }

        NumberAnimation {
            id: holdReset

            target: actionButton
            property: "holdProgress"
            to: 0
            duration: Appearance.fastDuration
            easing.type: Easing.OutCubic
        }

        onVisibleChanged: {
            if (!visible)
                resetHold();
        }

        Behavior on color {
            ColorAnimation {
                duration: Appearance.fastDuration
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Appearance.fastDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    ColumnLayout {
        id: contentColumn

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Appearance.panelPadding
        }
        spacing: Appearance.spacingTiny

        PopupHeader {
            useBarPalette: true
            icon: "󰐥"
            title: I18n.tr("powerMenu")
            showDivider: false
            Layout.bottomMargin: Appearance.spacingSmall

            PanelText {
                text: I18n.tr("holdToConfirm")
                color: Appearance.barLayer1Text
                font.pixelSize: Appearance.smallFontSize
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.bottomMargin: Appearance.px(6)
            implicitHeight: Math.max(Appearance.px(90), account.implicitHeight + Appearance.px(24))
            radius: Appearance.featureRadius
            color: Appearance.mix(Appearance.barLayer3, Appearance.barSecondaryContainer, 0.32)

            RowLayout {
                id: account
                anchors {
                    fill: parent
                    margins: Appearance.spacingMedium
                }
                spacing: Appearance.px(14)

                UserAvatar {
                    useBarPalette: true
                    implicitSize: Appearance.px(64)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.px(3)

                    PanelText {
                        Layout.fillWidth: true
                        text: UserService.displayName
                        color: Appearance.barLayer0Text
                        elide: Text.ElideRight
                        font {
                            pixelSize: Appearance.largeFontSize
                            weight: Font.DemiBold
                        }
                    }

                    PanelText {
                        visible: UserService.loginName && UserService.loginName !== UserService.displayName
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "@" + UserService.loginName
                        color: Appearance.barSubtext
                        font.pixelSize: Appearance.smallFontSize
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingTiny

                        AppText {
                            text: "󰥔"
                            color: Appearance.barPrimary
                            font {
                                family: Appearance.iconFontFamily
                                weight: Font.Normal
                                pixelSize: Appearance.px(14)
                            }
                        }

                        PanelText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: I18n.tr("systemUptime") + " · " + UserService.formatUptime()
                            color: Appearance.barPrimary
                            font.pixelSize: Appearance.smallFontSize
                        }
                    }
                }
            }
        }

        PowerAction {
            topLeftRadius: Appearance.featureRadius
            topRightRadius: Appearance.featureRadius
            action: "lock"
            icon: "󰌾"
            label: I18n.tr("lock")
        }

        PowerAction {
            action: "poweroff"
            icon: "󰐥"
            label: I18n.tr("shutDown")
            destructive: true
        }

        PowerAction {
            action: "reboot"
            icon: "󰜉"
            label: I18n.tr("restart")
        }

        PowerAction {
            action: "logout"
            icon: "󰍃"
            label: I18n.tr("logOut")
        }

        PowerAction {
            bottomLeftRadius: Appearance.featureRadius
            bottomRightRadius: Appearance.featureRadius
            action: "suspend"
            icon: "󰤄"
            label: I18n.tr("suspend")
        }
    }
}
