pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.common
import qs.common.widgets
import qs.services

Item {
    id: root

    required property var notificationEntry
    required property string presentationScreen
    property point wallpaperOffset: Qt.point(0, 0)

    implicitWidth: Appearance.px(400)
    implicitHeight: toastSurface.implicitHeight + Appearance.px(20)
    readonly property real blurSurfaceHeight: toastSurface.height
    property bool entered: false
    property bool componentReady: false
    property bool animateTransitions: false
    property int entryGeneration: 0
    readonly property bool showing:
        entered && !notificationEntry.closing
    readonly property bool transitionRunning:
        opacityAnimation.running || slideAnimation.running
            || scaleAnimation.running || stackAnimation.running

    function prepareEntry() {
        if (!notificationEntry)
            return;

        entryGeneration += 1;
        const generation = entryGeneration;
        const entry = notificationEntry;
        animateTransitions = false;

        if (entry.toastPresentedScreens.includes(presentationScreen)) {
            // Repeater can recreate or recycle delegates when its array
            // changes. An existing notification must not enter again.
            entered = true;
            Qt.callLater(() => {
                if (generation === entryGeneration
                        && entry === notificationEntry)
                    animateTransitions = true;
            });
            return;
        }

        // Track entry animations per output; the shared flag still tells the
        // service whether this notification needs its dismissal animation.
        entry.toastPresentedScreens = entry.toastPresentedScreens.concat(presentationScreen);
        entry.toastPresented = true;
        entered = false;
        Qt.callLater(() => {
            if (generation !== entryGeneration
                    || entry !== notificationEntry)
                return;
            animateTransitions = true;
            entered = true;
        });
    }

    onNotificationEntryChanged: {
        if (componentReady)
            prepareEntry();
    }

    Component.onCompleted: {
        componentReady = true;
        prepareEntry();
    }

    LiquidSurface {
        id: toastSurface

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Appearance.spacingSmall
        }
        implicitHeight: toastContent.implicitHeight + Appearance.px(22)
        radius: Appearance.normalRadius
        surfaceColor: ShellSettings.glassEnabled
            ? Appearance.withAlpha(
                Appearance.barGlassBaseColor, 0.62)
            : Appearance.layer1
        sampleWallpaper: true
        windowOffset: root.wallpaperOffset
        border.width: 1
        border.color: root.notificationEntry.urgency === 2
            ? Appearance.barError : Appearance.barOutline

        // MultiEffect allocates an offscreen texture. Render the shadow only
        // after movement has settled so a burst cannot allocate and blur many
        // short-lived textures on every animation frame.
        layer.enabled: ShellSettings.shadowEnabled
            && !ShellSettings.glassEnabled
            && root.showing && !root.transitionRunning
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowBlur: 1
            blurMax: Math.max(1, Math.round(
                Math.min(ShellSettings.shadowBlurRadius, 10)
                    * Appearance.scale))
            shadowColor: Appearance.withAlpha(
                Appearance.barShadow,
                ShellSettings.shadowOpacity * 0.55
            )
            shadowVerticalOffset: Math.round(
                ShellSettings.shadowOffsetY * 0.5
                    * Appearance.scale)
        }

        MouseArea {
            anchors.fill: parent
            enabled: !root.notificationEntry.closing
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: NotificationService.activate(
                root.notificationEntry)
        }

        RowLayout {
            id: toastContent
            anchors {
                fill: parent
                margins: Appearance.px(11)
            }
            spacing: Appearance.px(11)

            NotificationAvatar {
                Layout.alignment: Qt.AlignTop
                implicitSize: Appearance.px(54)
                notificationEntry: root.notificationEntry
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.px(2)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.px(6)

                    AppText {
                        Layout.fillWidth: true
                        text: root.notificationEntry.appName
                        color: Appearance.barSubtext
                        elide: Text.ElideRight
                        font {
                            family: Appearance.fontFamily
                            pixelSize: Appearance.smallFontSize
                        }
                    }

                    AppText {
                        text: I18n.tr("justNow")
                        color: Appearance.barSubtext
                        font {
                            family: Appearance.fontFamily
                            pixelSize: Appearance.smallFontSize
                        }
                    }
                }

                AppText {
                    Layout.fillWidth: true
                    text: root.notificationEntry.summary
                        || I18n.tr("notification")
                    color: Appearance.barLayer0Text
                    elide: Text.ElideRight
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.fontSize + Appearance.px(1)
                        weight: Font.DemiBold
                    }
                }

                AppText {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.notificationEntry.body
                    color: Appearance.barLayer1Text
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    maximumLineCount: 3
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.fontSize
                    }
                }
            }

            CloseButton {
                Layout.alignment: Qt.AlignTop
                enabled: !root.notificationEntry.closing
                iconColor: Appearance.barSubtext
                hoverColor: Appearance.barLayer1Active
                onClicked: NotificationService.markRead(
                    root.notificationEntry.notificationId)
            }
        }
    }

    opacity: showing ? 1 : 0
    // Closing cards leave the layer surface completely. Their numeric blur
    // region follows this x value, so it is already off-screen before the
    // delegate and compositor region are destroyed.
    x: showing ? 0 : notificationEntry.closing
        ? root.width + Appearance.px(24) : Appearance.px(90)
    scale: showing ? 1 : 0.96

    Behavior on opacity {
        enabled: root.animateTransitions
        NumberAnimation {
            id: opacityAnimation
            duration: root.notificationEntry.closing
                ? NotificationService.toastExitDuration
                : Appearance.spatialDuration
            easing.type: Easing.OutCubic
        }
    }

    Behavior on x {
        enabled: root.animateTransitions
        NumberAnimation {
            id: slideAnimation
            duration: root.notificationEntry.closing
                ? NotificationService.toastExitDuration
                : Appearance.spatialDuration
            easing.type: Easing.OutCubic
        }
    }

    Behavior on scale {
        enabled: root.animateTransitions
        NumberAnimation {
            id: scaleAnimation
            duration: root.notificationEntry.closing
                ? NotificationService.toastExitDuration
                : Appearance.spatialDuration
            easing.type: Easing.OutCubic
        }
    }

    Behavior on y {
        NumberAnimation {
            id: stackAnimation
            duration: Appearance.spatialDuration
            easing.type: Easing.OutCubic
        }
    }
}
