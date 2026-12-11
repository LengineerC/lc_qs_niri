pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Item {
    id: root

    required property real progress
    required property color fill
    required property color outline
    required property color shadow
    required property real diameter
    required property real gap

    readonly property real compactWidth: Math.max(diameter,
        width - 4 * (diameter + gap))
    readonly property real pillWidth: width + (compactWidth - width)
        * spring(0, 6.2, 7.5, 0.4)
    readonly property var circles: [circle(0), circle(1), circle(2), circle(3)]
    readonly property bool usingShader: GraphicsInfo.api !== GraphicsInfo.Software
        && GraphicsInfo.api !== GraphicsInfo.Null && GraphicsInfo.api !== GraphicsInfo.Unknown

    // Damped mode-rail timing adapted from StatIndet/quickshell's
    // Modules/Launcher/SpotlightModeMorphSurface.qml (GPL-3.0).
    function spring(delay, damping, frequency, phase) {
        const t = Math.max(0, progress - delay);
        const end = 1 - delay;
        const value = 1 - Math.exp(-damping * t)
            * (Math.cos(frequency * t) + phase * Math.sin(frequency * t));
        const terminal = 1 - Math.exp(-damping * end)
            * (Math.cos(frequency * end) + phase * Math.sin(frequency * end));
        return value / terminal;
    }

    function smooth(from, to, value) {
        const t = Math.max(0, Math.min(1, (value - from) / (to - from)));
        return t * t * (3 - 2 * t);
    }

    function circle(index) {
        const first = spring(0.055, 10.5, 10.5, 1);
        const growth = [3.8, 3.1, 2.7][index - 1];
        const damping = [7.2, 5.4, 5.4][index - 1];
        const frequency = [8.9, 6.2, 5.35][index - 1];
        const delay = [0.06, 0.036, 0.032][index - 1];
        const travel = index > 0 ? spring(delay, damping, frequency, damping / frequency) : 0;
        const size = diameter * (index === 0 ? first : spring(0, growth, growth, 0));
        const center = compactWidth + gap + diameter / 2
            + diameter * 0.3 * (first - 1) + index * (diameter + gap) * travel;
        return Qt.vector4d(center, height / 2, Math.max(0, size), Math.max(0, size));
    }

    function bridge(index) {
        const current = circles[index];
        const previous = index === 0 ? Qt.vector4d(pillWidth - height / 2,
            height / 2, height, height) : circles[index - 1];
        const radii = (current.z + previous.z) / 2;
        const separation = radii > 0 ? Math.abs(current.x - previous.x) / radii : 0;
        const opening = smooth(0.5, 1, separation);
        const release = smooth(0.27 + index * 0.063, 0.47 + index * 0.063, progress);
        return Math.min(current.z, diameter) * 0.78 * opening * (1 - release);
    }

    Loader {
        anchors.fill: parent
        anchors.margins: -Appearance.px(12)
        active: root.usingShader
        sourceComponent: ShaderEffect {
            property vector2d bounds: Qt.vector2d(width, height)
            property vector2d padding: Qt.vector2d((width - root.width) / 2,
                (height - root.height) / 2)
            property color tint: root.fill
            property color outlineTint: root.outline
            property color shadowTint: root.shadow
            property real shadowRadius: Appearance.px(10)
            property vector4d pill: Qt.vector4d(root.pillWidth / 2, root.height / 2,
                root.pillWidth, root.height)
            property vector4d dotA: root.circles[0]
            property vector4d dotB: root.circles[1]
            property vector4d dotC: root.circles[2]
            property vector4d dotD: root.circles[3]
            property vector4d neck: Qt.vector4d(root.bridge(0), root.bridge(1),
                root.bridge(2), root.bridge(3))
            fragmentShader: Qt.resolvedUrl("../../shaders/spotlight_morph.frag.qsb")
        }
    }
}
