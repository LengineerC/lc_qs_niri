pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.common

Item {
    id: root

    required property int weatherCode
    required property bool daytime
    required property bool animationsActive

    readonly property bool clear: weatherCode === 0
    readonly property bool partlyCloudy: weatherCode === 1 || weatherCode === 2
    readonly property bool fog: weatherCode === 45 || weatherCode === 48
    readonly property bool drizzle: weatherCode >= 51 && weatherCode <= 57
    readonly property bool snow: (weatherCode >= 71 && weatherCode <= 77)
        || weatherCode === 85 || weatherCode === 86
    readonly property bool storm: weatherCode >= 95
    readonly property bool rain: drizzle || storm || (weatherCode >= 61 && weatherCode <= 67)
        || (weatherCode >= 80 && weatherCode <= 82)
    readonly property bool dark: ShellSettings.barFrostedGlass || Theme.darkMode
    readonly property color ink: Appearance.barPrimary
    readonly property color light: dark ? "#ffffff" : Appearance.barLayer0
    readonly property color base: ShellSettings.barFrostedGlass
        ? Appearance.withAlpha(Appearance.barGlassBaseColor, 0.38) : Appearance.barLayer3
    readonly property color sky: Appearance.mix(base,
        storm || !daytime ? Appearance.barTertiary : ink, dark ? 0.11 : 0.23)
    readonly property color horizon: Appearance.mix(base, light, dark ? 0.04 : 0.64)
    readonly property color foreground: dark
        ? Appearance.mix(Appearance.barGlassBaseColor, ink, 0.08) : ink

    // A stable seed keeps the scene consistent when the popup is reopened.
    function sample(seed) {
        const value = Math.sin(seed * 127.1 + 311.7) * 43758.5453;
        return value - Math.floor(value);
    }

    // Fade drifting details near the text, without a hard cutoff as they cross it.
    function detailOpacity(x, y) {
        const edge = Math.max(Math.abs(x - 162) - 49, Math.abs(y - 93) - 40);
        return Math.max(0.10, Math.min(1, edge / 22));
    }

    // Slow clouds don't need to wake up at the display refresh rate. Use the
    // elapsed time so the particle speed is independent of timer granularity.
    property real seconds: 0
    Timer {
        property double lastTick: 0
        interval: root.rain ? 16 : root.snow ? 33 : 50
        running: root.visible && root.animationsActive && root.width > 0 && root.height > 0
        repeat: true
        onRunningChanged: if (running) lastTick = Date.now()
        onTriggered: {
            const now = Date.now();
            root.seconds += Math.max(0, Math.min(now - lastTick, 100)) / 1000;
            lastTick = now;
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: root.sky }
            GradientStop { position: 0.78; color: root.horizon }
            GradientStop { position: 1; color: root.base }
        }
    }

    // Design coordinates match the weather card at normal scale.
    Item {
        width: 820
        height: 190
        transform: Scale {
            xScale: root.width / 820
            yScale: root.height / 190
        }

        Shape {
            visible: root.clear || root.partlyCloudy
            preferredRendererType: Shape.CurveRenderer
            x: visible ? -8 + 23 * Math.sin(root.seconds * 0.34) : 0
            opacity: visible ? 0.85 + 0.15 * Math.cos(root.seconds * 0.73) : 0

            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 65; centerY: 8
                    focalX: centerX; focalY: centerY
                    centerRadius: 158
                    GradientStop {
                        position: 0
                        color: Appearance.withAlpha(root.daytime ? root.light : root.ink,
                            root.dark ? 0.25 : 0.8)
                    }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathSvg { path: "M -110 0 H 230 V 170 H -110 Z" }
            }

            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 100; y1: 0; x2: 100; y2: 139
                    GradientStop {
                        position: 0
                        color: Appearance.withAlpha(root.light, !root.daytime ? 0 : root.dark ? 0.15 : 0.52)
                    }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathSvg {
                    path: `M 48 0 L 0 145 H -39 L 44 0 Z M 59 0 L 94 145 H 65 L 55 0 Z
                           M 66 0 L 194 145 H 139 L 61 0 Z M 78 0 L 320 145 H 285 L 73 0 Z`
                }
            }
        }

        Repeater {
            model: root.clear || root.partlyCloudy ? (root.daytime ? 9 : 23) : 0

            delegate: Shape {
                required property int index
                readonly property real offset: index * 1.71
                readonly property real originX: 9 + (index * 139) % 343
                readonly property real originY: 8 + root.sample(index) * 105
                x: originX + (root.daytime ? 8 * Math.sin(root.seconds * 0.42 + offset) : 0)
                y: originY + (root.daytime ? 6 * Math.cos(root.seconds * 0.59 + offset) : 0)
                scale: (index % 4 === 0 ? 1 : 0.52) * (root.daytime ? 0.68 : 1)
                opacity: (0.48 + 0.34 * Math.sin(root.seconds * 1.2 + offset))
                    * root.detailOpacity(x, y)
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: -1
                    fillColor: root.daytime || root.dark ? root.light : root.ink
                    PathSvg { path: "M 0 -5 Q 0.6 -0.6 4 0 Q 0.6 0.6 0 5 Q -0.6 0.6 -4 0 Q -0.6 -0.6 0 -5 Z" }
                }
            }
        }

        // Two cloud banks catch the light at their upper edges and fade into the sky.
        Shape {
            visible: !root.clear
            preferredRendererType: Shape.CurveRenderer
            x: visible ? -35 + 62 * Math.sin(root.seconds * 0.14) : 0
            y: root.partlyCloudy ? -10 : 0
            opacity: root.dark ? 0.32 : 0.86

            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 5; x2: 0; y2: 66
                    GradientStop { position: 0; color: Appearance.withAlpha(root.light, 0.82) }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathSvg {
                    path: `M -90 38 Q -65 9 -32 21 C -16 -2 26 -5 42 22
                           Q 52 16 68 24 C 83 5 124 4 136 31 Q 154 27 166 42 Q 196 37 218 67
                           Q 243 46 268 50 C 277 26 301 18 323 25 C 340 0 387 -2 399 22
                           Q 419 13 436 35 Q 459 34 470 51 Q 522 17 579 33
                           C 613 -7 657 -2 678 29 Q 700 22 720 43 C 768 12 800 21 825 30
                           C 848 -1 886 2 903 27 Q 930 19 960 43 V 77 H -90 Z`
                }
            }
        }

        Shape {
            visible: !root.clear && !root.fog
            preferredRendererType: Shape.CurveRenderer
            x: visible ? 20 + 38 * Math.sin(root.seconds * 0.23 + 0.6) : 0
            y: root.partlyCloudy ? -15 : 4
            opacity: root.partlyCloudy ? 0.5 : 1

            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 10; x2: 0; y2: 79
                    GradientStop {
                        position: 0
                        color: Appearance.withAlpha(root.rain ? root.ink : root.light,
                            root.dark ? 0.23 : root.rain ? 0.14 : 0.88)
                    }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathSvg {
                    path: `M -100 32 C -71 8 -27 10 -16 38 Q 4 28 17 47 Q 38 41 55 57
                           Q 76 58 94 81 H 135 Q 153 47 176 58 Q 181 33 205 32
                           C 222 -3 274 1 283 34 C 303 17 333 32 336 56 Q 357 48 384 78
                           H 509 Q 533 37 560 49 C 585 8 616 15 640 36 Q 682 17 704 57
                           C 736 48 744 55 765 76 C 798 21 876 0 937 44 V 92 H -100 Z`
                }
            }
        }

        // The low central valley leaves the current temperature and feels-like label clear.
        Shape {
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 90; x2: 0; y2: 179
                    GradientStop { position: 0; color: Appearance.withAlpha(root.ink, 0.3) }
                    GradientStop { position: 1; color: Appearance.withAlpha(root.ink, 0.035) }
                }
                PathSvg {
                    path: `M 0 118 Q 15 125 32 137 L 52 145 Q 72 136 82 141 L 124 154
                           Q 151 151 168 155 L 207 137 L 216 136 L 263 101
                           Q 267 98 271 102 L 304 122 L 327 115 Q 354 105 426 147
                           C 542 191 630 66 696 104 Q 771 138 820 91 V 190 H 0 Z`
                }
            }

            ShapePath {
                strokeWidth: -1
                fillColor: Appearance.withAlpha(root.light, root.snow ? 0.86 : root.dark ? 0.18 : 0.56)
                PathSvg {
                    path: `M 233 123 L 263 101 Q 267 98 271 102 L 296 117
                           L 275 111 L 279 118 L 265 108 L 253 121 L 255 114 Z`
                }
            }

            ShapePath {
                strokeWidth: -1
                fillColor: Appearance.withAlpha(root.ink, root.fog ? 0.09 : 0.16)
                PathSvg {
                    path: `M 0 130 C 31 126 62 149 97 155 S 140 157 162 164
                           C 196 156 202 142 232 140 S 278 119 303 124
                           C 397 154 496 115 580 149 S 743 155 820 109 V 190 H 0 Z`
                }
            }

            ShapePath {
                strokeWidth: -1
                fillColor: Appearance.withAlpha(root.foreground, root.dark ? 0.41 : 0.23)
                PathSvg {
                    path: `M 0 143 C 58 151 81 173 148 176 S 218 145 297 144
                           C 388 145 451 191 545 164 S 723 181 820 141 V 190 H 0 Z`
                }
            }
        }

        Repeater {
            model: root.fog ? 5 : 2

            delegate: Shape {
                required property int index
                preferredRendererType: Shape.CurveRenderer
                x: (index % 2 ? 58 : -104) + 53 * Math.sin(root.seconds * (0.19 + 0.03 * index) + index)
                y: root.fog ? 160 - index * 32 : 162 - index * 12
                opacity: root.fog ? (root.dark ? 0.25 : 0.58) : 0.13
                ShapePath {
                    strokeWidth: -1
                    fillGradient: RadialGradient {
                        centerX: 173; centerY: 0
                        focalX: centerX; focalY: centerY
                        centerRadius: 173
                        GradientStop { position: 0; color: root.light }
                        GradientStop { position: 1; color: "transparent" }
                    }
                    PathSvg { path: "M 0 -174 H 346 V 174 H 0 Z" }
                }
                transform: Scale { yScale: root.fog ? 0.13 : 0.05 }
            }
        }

        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: Appearance.withAlpha(root.foreground, root.dark ? 0.78 : 0.38)
                PathSvg {
                    path: `M 0 154 L 12 156 L 19 147 L 15 148 L 21 140 L 18 141 L 25 129
                           L 32 141 L 29 140 L 35 150 L 31 148 L 38 159 L 43 160
                           L 48 154 L 45 155 L 52 144 L 58 155 L 55 154 L 62 165
                           C 85 174 99 179 128 186 Q 209 190 243 169 L 237 169 L 244 161 L 240 162
                           L 247 150 L 253 161 L 250 161 L 255 166 L 268 161 L 259 162 L 267 151
                           L 263 152 L 270 142 L 266 144 L 275 127 L 284 144 L 280 142
                           L 287 153 L 282 151 L 286 157 C 309 141 384 149 449 176
                           S 726 151 820 158 V 190 H 0 Z`
                }
            }
        }

        // Two short pulses of light in the storm clouds.
        Shape {
            visible: root.storm
            preferredRendererType: Shape.CurveRenderer
            readonly property real beat: visible ? root.seconds % 7.3 : 0
            opacity: Math.max(0, 1 - Math.abs(beat - 2.2) * 5,
                0.57 - Math.abs(beat - 2.54) * 3)
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 255; centerY: 24
                    focalX: centerX; focalY: centerY
                    centerRadius: 95
                    GradientStop { position: 0; color: Appearance.withAlpha(root.light, 0.6) }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathSvg { path: "M 155 0 H 355 V 122 H 155 Z" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeWidth: 1.5
                strokeColor: root.light
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M 269 11 L 251 40 L 255 43 L 242 63 L 251 61 L 224 100 M 250 53 L 266 57 L 274 67" }
            }
        }

        Repeater {
            model: root.snow ? 32 : root.drizzle ? 21 : root.rain ? 44 : 0

            delegate: Rectangle {
                required property int index
                readonly property real depth: root.sample(index + 119)
                readonly property real speed: root.snow ? 14 + depth * 17
                    : (root.drizzle ? 79 : 145) * (0.74 + depth * 0.65)
                readonly property real start: (index * 173 + 23) % 417
                readonly property real offset: root.sample(index + 32) * 222
                readonly property real distance: (offset + root.seconds * speed) % 222
                x: start + (root.snow ? 10 * Math.sin(root.seconds * 0.87 + index * 4) : -distance * 0.23)
                y: distance - 24
                width: root.snow ? 1.6 + depth * 3.3 : 0.8 + depth * 0.7
                height: root.snow ? width : (root.drizzle ? 4 : 9) + depth * 7
                radius: width / 2
                rotation: root.snow ? 0 : 13
                opacity: (0.24 + depth * 0.43) * root.detailOpacity(x, y)
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: root.snow ? "white" : "transparent"
                    }
                    GradientStop {
                        position: 1
                        color: root.snow && root.dark ? "white" : root.ink
                    }
                }
            }
        }
    }
    // Let the landscape recede under the grid of weather measurements.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.32; color: "transparent" }
            GradientStop { position: 0.46; color: Appearance.withAlpha(root.base, 0.72) }
        }
    }
}
