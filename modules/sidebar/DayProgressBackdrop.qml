pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.common

Item {
    id: root

    required property real hour
    required property bool active

    // Keep the palette and the orbit continuous across midnight.
    readonly property real daylight: smoothStep(5, 7.5) - smoothStep(17.5, 20.5)
    readonly property bool sunUp: hour >= 5.5 && hour < 19.5
    readonly property real orbit: sunUp ? (hour - 5.5) / 14
        : (hour < 5.5 ? hour + 4.5 : hour - 19.5) / 10
    readonly property real lightX: 232 + 55 * (sunUp ? orbit : 1 - orbit)
    // Keep the highest point of the orbit below the period badge.
    readonly property real altitude: Math.sin(Math.PI * orbit)
    readonly property real lightY: 94 - altitude * (57 - 17 * altitude)
    readonly property color zenith: tint("#101837", "#5a6498", "#24649b", "#58467e")
    readonly property color horizon: tint("#536da2", "#ffcab0", "#b7edee", "#ffab73")
    readonly property color glow: tint("#c1deff", "#fff1c4", "#fffbd6", "#fff0ac")
    readonly property color ridge: tint("#384d7d", "#aa7891", "#5d9eb2", "#aa5f74")
    readonly property color shore: tint("#202e58", "#524f79", "#285a77", "#5a3d67")
    readonly property color forest: tint("#09132e", "#262a4a", "#103b50", "#291e40")

    function smoothStep(start, end) {
        const t = Math.max(0, Math.min(1, (hour - start) / (end - start)));
        return t * t * (3 - 2 * t);
    }

    function tint(night: color, dawn: color, day: color, dusk: color): color {
        if (hour < 6.5)
            return Appearance.mix(night, dawn, smoothStep(4.8, 6.5));
        if (hour < 12)
            return Appearance.mix(dawn, day, smoothStep(6.5, 9));
        if (hour < 18.75)
            return Appearance.mix(day, dusk, smoothStep(16.5, 18.75));
        return Appearance.mix(dusk, night, smoothStep(18.75, 21.5));
    }

    // Only transforms and opacity vary between clock updates.
    property real seconds: 0
    Timer {
        property double previous: 0
        interval: 50
        running: root.active && root.visible && root.width > 0 && root.height > 0
        repeat: true
        onRunningChanged: if (running) previous = Date.now()
        onTriggered: {
            const now = Date.now();
            root.seconds += Math.max(0, Math.min(100, now - previous)) / 1000;
            previous = now;
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: root.zenith }
            GradientStop { position: 0.56; color: root.horizon }
            GradientStop { position: 1; color: root.forest }
        }
    }

    // Draw the illustration in a 368 × 184 view box. The sun and moon
    // stay circular even on the narrow version of the sidebar.
    Item {
        width: 368
        height: 184
        transform: Scale {
            xScale: root.width / 368
            yScale: root.height / 184
        }

        Repeater {
            model: root.daylight < 1 ? 23 : 0
            delegate: Shape {
                required property int index
                x: 116 + (index * 83 + 41) % 247
                y: 6 + (index * index * 21 + 3 * index) % 67
                scale: index % 5 === 0 ? 0.95 : 0.38
                opacity: (1 - root.daylight) * (0.62 + 0.32 * Math.sin(root.seconds * 1.4 + index * 3.7))
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: "#f3faff"
                    PathSvg { path: "M0 -3 Q0.4 -0.4 2.5 0 Q0.4 0.4 0 3 Q-0.4 0.4 -2.5 0 Q-0.4 -0.4 0 -3Z" }
                }
            }
        }

        Shape {
            x: root.lightX
            y: root.lightY
            transform: Scale { xScale: root.height * 2 / Math.max(1, root.width) }
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 0; centerY: 0
                    focalX: 0; focalY: 0
                    centerRadius: 83
                    GradientStop { position: 0; color: Appearance.withAlpha(root.glow, 0.8) }
                    GradientStop { position: 0.25; color: Appearance.withAlpha(root.glow, 0.32) }
                    GradientStop { position: 1; color: Appearance.withAlpha(root.glow, 0) }
                }
                PathSvg { path: "M-84 -84H84V84H-84Z" }
            }
            ShapePath {
                strokeWidth: -1
                fillColor: root.sunUp ? root.glow : "transparent"
                PathAngleArc { radiusX: 15; radiusY: 15; sweepAngle: 360 }
            }
            ShapePath {
                strokeWidth: -1
                fillColor: root.sunUp ? "transparent" : "#f6faff"
                PathSvg { path: "M-1 -13 C-8 0 3 10 13 4 A13.5 13.5 0 1 1 -1 -13Z" }
            }
        }

        // Thin banks of mist drift at different depths.
        Shape {
            x: 28 * Math.sin(root.seconds * 0.12)
            opacity: 0.18 + 0.52 * root.daylight
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 29; x2: 0; y2: 55
                    GradientStop { position: 0; color: root.glow }
                    GradientStop { position: 1; color: Appearance.withAlpha(root.glow, 0) }
                }
                PathSvg {
                    path: `M-40 44 Q6 43 34 34 Q54 30 71 38 Q98 39 110 44 Q153 50 184 49 H-40Z
                           M268 48 Q299 45 314 39 C331 26 357 26 368 34 Q381 33 406 40 V49Z
                           M142 34 Q165 33 173 30 Q188 25 208 32 L228 34Z`
                }
            }
        }
        Shape {
            x: -21 * Math.sin(root.seconds * 0.19 + 1)
            opacity: 0.1 + 0.28 * root.daylight
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: root.glow
                PathSvg { path: "M72 65 Q132 63 159 56 Q170 54 182 59 Q208 59 222 64 L258 66Z M255 61 Q295 60 311 55 Q327 51 361 60Z" }
            }
        }

        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 44; x2: 0; y2: 99
                    GradientStop { position: 0; color: root.ridge }
                    GradientStop { position: 1; color: Appearance.mix(root.ridge, root.horizon, 0.54) }
                }
                PathSvg {
                    path: `M0 52 L39 66 60 62 102 78 148 58 161 63 183 48 194 55 202 56 228 76
                           L245 71 263 80 286 68 296 69 328 46 344 54 350 52 368 42 V103 H0Z`
                }
            }
            ShapePath {
                strokeWidth: -1
                fillColor: Appearance.withAlpha(root.glow, 0.22 + 0.28 * root.daylight)
                PathSvg {
                    path: `M148 58 L163 72 155 68 150 70 140 66 126 72Z
                           M183 48 L194 55 202 56 228 76 201 64 195 66 186 59 180 62 184 55 172 62Z
                           M328 46 L323 55 331 62 321 58 315 65 311 62 296 69Z`
                }
            }
            ShapePath {
                strokeWidth: -1
                fillColor: root.shore
                PathSvg {
                    path: `M0 65 C47 57 65 89 110 82 Q132 80 155 89 Q181 95 213 98 H0Z
                           M368 58 Q346 60 330 73 C312 78 308 88 278 90 Q252 92 243 98 H368Z`
                }
            }
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 98; x2: 0; y2: 172
                    GradientStop { position: 0; color: root.horizon }
                    GradientStop { position: 0.48; color: root.shore }
                    GradientStop { position: 1; color: root.forest }
                }
                PathSvg { path: "M0 98 H368 V184 H0Z" }
            }
        }

        Repeater {
            model: 10
            delegate: Rectangle {
                required property int index
                readonly property real phase: root.seconds * 0.96 + index * 4.7
                width: 8 + (index * 13) % 34
                height: 1.2
                radius: 0.6
                x: root.lightX - width / 2 + 9 * Math.sin(phase)
                y: 99 + index * 3.2
                opacity: (1 - index * 0.065) * (0.57 + 0.4 * Math.cos(phase))
                color: root.glow
            }
        }

        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: Appearance.mix(root.shore, root.forest, 0.45)
                PathSvg {
                    path: `M0 77 Q61 71 91 95 Q119 97 155 101 L212 104 120 106 158 111 H0Z
                           M368 80 Q329 100 308 101 L280 104 335 105 313 108 H368Z`
                }
            }
            ShapePath {
                strokeWidth: -1
                fillColor: root.forest
                PathSvg {
                    path: `M0 81 Q40 100 73 103 Q111 109 131 121 L170 126 119 128
                           Q176 133 205 150 Q264 133 306 128 L288 125 Q340 109 368 90 V184 H0Z`
                }
            }
        }

        Repeater {
            model: [ [0,85,1.4], [12,91,1.1], [23,95,0.72], [37,99,1.05], [46,103,0.62],
                     [59,105,0.78], [77,108,0.57], [84,110,0.42], [96,114,0.68], [107,116,0.36],
                     [315,124,0.48], [325,120,0.8], [333,117,0.67], [345,111,1.23], [355,104,0.92], [365,102,1.55] ]
            delegate: Shape {
                required property var modelData
                x: modelData[0]
                y: modelData[1]
                scale: modelData[2]
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: root.forest
                    PathSvg {
                        path: "M0 -31 L-5 -19 -2 -20 -7 -11 -4 -12 -9 -3 -1 -4 -1 3 1 3 1 -4 9 -3 4 -12 7 -11 2 -20 5 -19Z"
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Appearance.withAlpha(root.forest, 0.82) }
            GradientStop { position: 0.32; color: Appearance.withAlpha(root.forest, 0.56) }
            GradientStop { position: 0.69; color: Appearance.withAlpha(root.forest, 0) }
        }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.55; color: Appearance.withAlpha(root.forest, 0) }
            GradientStop { position: 0.78; color: Appearance.withAlpha(root.forest, 0.93) }
            GradientStop { position: 1; color: root.forest }
        }
    }
}
