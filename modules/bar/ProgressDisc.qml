pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Item {
    id: root

    property real value: 0
    property real animatedValue: Number.isFinite(value)
        ? Math.max(0, Math.min(1, value)) : 0
    required property string icon
    property int iconSize: 15
    property real iconOffsetX: 0
    property bool warning: false
    property bool animated: true
    property int implicitSize: Appearance.px(24)

    // Invert the disc for a warning so the vertical bar still has an alert cue.
    readonly property bool inverted: warning && ShellSettings.barFrostedGlass
    readonly property color fillColor: Appearance.withAlpha(
        inverted ? Appearance.barOnPrimary : warning ? Appearance.barError : Appearance.barPrimary, 1)
    readonly property color iconColor: Appearance.withAlpha(
        warning ? Appearance.barOnError : Appearance.barOnPrimary, 1)
    readonly property color trackColor: Appearance.withAlpha(
        Appearance.mix(fillColor, iconColor, 0.30), ShellSettings.barFrostedGlass ? 0.65 : 0.78)

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    Behavior on animatedValue {
        enabled: root.animated
        NumberAnimation {
            duration: Appearance.spatialDuration
            easing.type: Easing.OutCubic
        }
    }

    Canvas {
        anchors.fill: parent
        antialiasing: true
        renderTarget: Canvas.Image

        readonly property real progress: root.animatedValue
        readonly property int inset: Appearance.px(1)
        readonly property color trackColor: root.trackColor
        readonly property color fillColor: root.fillColor

        onProgressChanged: requestPaint()
        onTrackColorChanged: requestPaint()
        onFillColorChanged: requestPaint()
        onInsetChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onAvailableChanged: {
            if (available)
                requestPaint();
        }

        onPaint: {
            const context = getContext("2d");
            const centerX = width / 2;
            const centerY = height / 2;
            const radius = Math.max(0, Math.min(centerX, centerY) - inset);
            const sweep = 2 * Math.PI;
            const start = -Math.PI / 2;
            context.clearRect(0, 0, width, height);

            context.beginPath();
            context.fillStyle = progress >= 1 ? fillColor : trackColor;
            context.arc(centerX, centerY, radius, 0, sweep);
            context.fill();

            if (progress > 0 && progress < 1) {
                context.beginPath();
                context.fillStyle = fillColor;
                context.moveTo(centerX, centerY);
                context.arc(centerX, centerY, radius, start, start + sweep * progress);
                context.closePath();
                context.fill();
            }
        }
    }

    Rectangle {
        visible: root.inverted
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.color: root.iconColor
        border.width: Appearance.px(1)
    }

    TextMetrics {
        id: glyphMetrics
        text: glyph.text
        font: glyph.font
        renderType: glyph.renderType
    }

    AppText {
        id: glyph
        anchors.verticalCenter: parent.verticalCenter
        // Symbol glyphs can have unequal left and right bearings.
        x: (root.width - glyphMetrics.tightBoundingRect.width) / 2
            - glyphMetrics.tightBoundingRect.x + root.iconOffsetX * Appearance.scale
        text: root.icon
        color: root.iconColor
        font {
            family: Appearance.iconFontFamily
            weight: Font.Normal
            pixelSize: Appearance.px(root.iconSize)
        }
    }
}
