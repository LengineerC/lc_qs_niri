pragma ComponentBehavior: Bound

import QtQuick
import qs.common

WheelHandler {
    id: root

    required property Flickable flickable
    property bool horizontal: false
    // ScrollView disables mouse dragging but must still accept wheel input.
    property bool allowNonInteractive: false
    parent: flickable
    target: null
    blocking: false // Let an outer scroll area handle input at our boundary.
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    acceptedModifiers: Qt.NoModifier
    enabled: flickable && (flickable.interactive || allowNonInteractive)

    property NumberAnimation scrollAnimation: NumberAnimation {
        target: root.flickable
        property: root.horizontal ? "contentX" : "contentY"
        duration: 120
        easing.type: Easing.OutCubic
    }

    onWheel: event => scroll(event)

    function scroll(event) {
        const pixels = horizontal && event.pixelDelta.x !== 0
            ? event.pixelDelta.x : event.pixelDelta.y;
        const angle = horizontal && event.angleDelta.x !== 0
            ? event.angleDelta.x : event.angleDelta.y;
        const delta = pixels !== 0
            ? pixels * Appearance.touchpadScrollMultiplier
            : angle / 120 * 20 * Qt.styleHints.wheelScrollLines
                * Appearance.wheelScrollMultiplier;
        const minimum = horizontal ? flickable.originX - flickable.leftMargin
            : flickable.originY - flickable.topMargin;
        const maximum = Math.max(minimum, horizontal
            ? flickable.originX + flickable.contentWidth - flickable.width + flickable.rightMargin
            : flickable.originY + flickable.contentHeight - flickable.height + flickable.bottomMargin);
        const position = horizontal ? flickable.contentX : flickable.contentY;
        const current = pixels === 0 && scrollAnimation.running
            ? scrollAnimation.to : position;
        const next = Math.max(minimum, Math.min(maximum, current - delta));
        if (delta === 0 || Math.abs(next - current) < 0.01) {
            event.accepted = false;
            return;
        }
        flickable.cancelFlick();
        scrollAnimation.stop();
        if (pixels !== 0) {
            if (horizontal)
                flickable.contentX = next;
            else
                flickable.contentY = next;
        } else {
            scrollAnimation.from = position;
            scrollAnimation.to = next;
            scrollAnimation.start();
        }
        event.accepted = true;
    }
}
