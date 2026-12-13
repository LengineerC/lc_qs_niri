pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common

Variants {
    model: Quickshell.screens.filter(screen => screen && screen.name)

    PanelWindow {
        required property ShellScreen modelData

        screen: modelData
        visible: !!modelData?.name && ShellSettings.screenCornersEnabled
        color: "transparent"
        exclusiveZone: -1
        // Niri hides the entire Top layer when the fullscreen transition settles.
        // Keep the corners on the Bar's layer for both entry and exit.
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell:screen-corners"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        ScreenCorners {}

        mask: Region {
        }

    }

}
