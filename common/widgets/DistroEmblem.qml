pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.common

Item {
    id: emblem

    required property BarPalette colors
    required property string icon

    Shape {
        width: 112
        height: width
        transformOrigin: Item.TopLeft
        scale: emblem.width / width
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 18; y1: 6; x2: 92; y2: 106
                GradientStop {
                    position: 0
                    color: Appearance.mix(emblem.colors.primaryContainer,
                        emblem.colors.primary, 0.10)
                }
                GradientStop {
                    position: 1
                    color: Appearance.mix(emblem.colors.secondaryContainer,
                        emblem.colors.tertiary, 0.24)
                }
            }
            PathSvg {
                path: `M56 2 C66 2 69 9 76 10 C83 11 89 11 95 17
                       C101 23 101 29 102 36 C103 43 110 46 110 56
                       C110 66 103 69 102 76 C101 83 101 89 95 95
                       C89 101 83 101 76 102 C69 103 66 110 56 110
                       C46 110 43 103 36 102 C29 101 23 101 17 95
                       C11 89 11 83 10 76 C9 69 2 66 2 56
                       C2 46 9 43 10 36 C11 29 11 23 17 17
                       C23 11 29 11 36 10 C43 9 46 2 56 2Z`
            }
        }

        ShapePath {
            strokeWidth: -1
            fillColor: emblem.colors.tertiary
            PathSvg {
                path: `M94 2 Q95 12 103 13 Q95 14 94 24 Q93 14 85 13 Q93 12 94 2Z
                       M13 87 Q14 94 19 95 Q14 96 13 103 Q12 96 7 95 Q12 94 13 87Z`
            }
        }
    }

    AppText {
        anchors.centerIn: parent
        text: emblem.icon
        color: emblem.colors.primary
        renderType: Text.CurveRendering
        font.family: Appearance.iconFontFamily
        font.weight: Font.Normal
        font.pixelSize: Math.round(emblem.width * 0.64)
    }
}
