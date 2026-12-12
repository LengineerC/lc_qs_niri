pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.common

Item {
    id: root

    required property int code
    required property bool night
    readonly property bool snow: (code >= 71 && code <= 77) || code === 85 || code === 86
    readonly property bool fog: code === 45 || code === 48
    readonly property bool storm: code >= 95
    readonly property color accent: Appearance.barPrimary

    // All weather symbols use the same 120 × 100 drawing area.
    Item {
        anchors.centerIn: parent
        width: 120
        height: 100
        scale: Math.min(root.width / width, root.height / height)

        Item {
            visible: root.code <= 2
            x: root.code === 0 ? 60 : 79
            y: root.code === 0 ? 50 : 36
            scale: root.code === 0 ? 1 : 0.76

            Rectangle {
                visible: !root.night
                anchors.centerIn: parent
                width: 54
                height: width
                radius: width / 2
                color: Appearance.barTertiary
            }

            Repeater {
                model: root.night ? 0 : 10
                delegate: Rectangle {
                    required property int index
                    x: -2.5
                    y: 0
                    width: 5
                    height: 12
                    radius: 2.5
                    color: Appearance.barTertiary
                    transform: [
                        Translate { y: -46 },
                        Rotation { angle: index * 36 }
                    ]
                }
            }

            Shape {
                visible: root.night
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: Appearance.barTertiary
                    PathSvg { path: "M 5 -36 A 37 37 0 1 0 36 11 A 32 32 0 0 1 5 -36 Z" }
                }
            }
        }

        Shape {
            visible: root.code > 0
            preferredRendererType: Shape.CurveRenderer
            y: root.code <= 3 ? 10 : -5

            ShapePath {
                strokeWidth: -1
                fillColor: Appearance.withAlpha(root.accent, 0.23)
                PathSvg { path: "M 51 61 A 17 17 0 0 1 47 28 A 25 25 0 0 1 95 34 A 14 14 0 0 1 96 62 Z" }
            }

            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 30; y1: 20; x2: 65; y2: 77
                    GradientStop { position: 0; color: Appearance.mix(root.accent, ShellSettings.barFrostedGlass ? Appearance.barGlassBaseColor : Appearance.barLayer0, 0.38) }
                    GradientStop { position: 1; color: root.accent }
                }
                PathSvg { path: "M 26 76 A 19 19 0 0 1 26 38 A 26 26 0 0 1 77 40 A 18 18 0 0 1 77 76 Z" }
            }
        }

        Repeater {
            model: root.fog ? 2 : root.code >= 51 && !root.storm ? 3 : 0

            delegate: Rectangle {
                required property int index
                x: root.fog ? 26 + index * 13 : 32 + index * 21
                y: 77 + (root.fog ? index * 10 : index % 2 * 5)
                width: root.fog ? 56 : root.snow ? 9 : 6
                height: root.fog ? 5 : root.snow ? 9 : root.code < 60 ? 10 : 14
                radius: Math.min(width, height) / 2
                rotation: root.fog || root.snow ? 0 : 25
                color: root.accent
                opacity: index === 1 ? 0.55 : 0.85
            }
        }

        Shape {
            visible: root.storm
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: Appearance.barTertiary
                PathSvg { path: "M 60 49 L 76 49 L 62 68 L 75 68 L 42 98 L 51 76 L 39 76 Z" }
            }
        }
    }
}
