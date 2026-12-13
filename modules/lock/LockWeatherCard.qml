pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.common
import qs.common.widgets
import qs.services

LockCard {
    id: root

    readonly property bool spacious: height >= Appearance.px(246)
    readonly property bool narrow: width < Appearance.px(305)
    readonly property var today: WeatherService.dailyForecast[0] ?? null

    headerIcon: "󰖐"
    headerTitle: I18n.tr("weather")
    headerAccessories: [
        LockStatusPill {
            visible: WeatherService.ready
            icon: "󰖎"
            label: WeatherService.formatPercent(WeatherService.current.humidity)
            Accessible.name: I18n.tr("humidity") + " " + label
        }
    ]

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: root.color }
        GradientStop {
            position: 1
            color: Appearance.mix(root.color, Appearance.barPrimaryContainer, 0.45)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.px(root.compact ? 4 : 6)

        RowLayout {
            id: current
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Appearance.px(root.narrow ? 6 : 14)

            AppText {
                Layout.maximumWidth: root.width * 0.37
                visible: WeatherService.ready
                text: WeatherService.currentTemperature
                color: Appearance.barPrimary
                font.pixelSize: Math.max(Appearance.px(17), Math.min(Appearance.px(root.narrow ? 28 : 64),
                    Math.round(root.width * 0.13), Math.round(current.height * 0.69)))
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: Appearance.px(16)
                font.weight: Font.DemiBold
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.px(root.compact ? 1 : 4)

                AppText {
                    id: condition
                    Layout.fillWidth: true
                    text: WeatherService.ready
                        ? WeatherService.description(WeatherService.current.weatherCode)
                        : I18n.tr(WeatherService.loading ? "weatherLoading" : "weatherUnavailable")
                    color: Appearance.barLayer0Text
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.px(root.compact ? 14 : root.spacious ? 20
                        : I18n.language === "en_US" ? 15 : 17)
                    font.weight: Font.DemiBold
                }

                AppText {
                    Layout.fillWidth: true
                    visible: WeatherService.ready && (!root.compact || condition.lineCount === 1)
                    text: (root.narrow || (I18n.language === "en_US" && root.width < Appearance.px(440))
                        ? "󰔏" : I18n.tr("feelsLike")) + " "
                        + WeatherService.formatTemperature(WeatherService.current.apparentTemperature)
                    color: Appearance.barLayer1Text
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.px(root.compact ? 12 : 14)
                }

                AppText {
                    Layout.fillWidth: true
                    visible: root.spacious && !root.narrow && WeatherService.ready && !!root.today
                    text: "↑ " + Math.round(root.today?.temperatureMax ?? 0) + "°    ↓ "
                        + Math.round(root.today?.temperatureMin ?? 0) + "°"
                    color: Appearance.barPrimary
                    font.pixelSize: Appearance.px(14)
                    font.weight: Font.DemiBold
                }
            }

            Item {
                Layout.preferredWidth: Math.min(Appearance.px(146), root.width * (root.narrow ? 0.19 : 0.26))
                Layout.fillHeight: true
                opacity: WeatherService.ready ? 1 : 0.45

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height) * 0.93
                    height: width
                    radius: width / 2
                    color: Appearance.withAlpha(Appearance.barLayer0, 0.36)
                    border.color: Appearance.withAlpha(Appearance.barPrimary, 0.1)
                }

                WeatherArt {
                    anchors.fill: parent
                    code: WeatherService.ready ? WeatherService.current.weatherCode ?? 3 : 3
                    night: WeatherService.current.isDay === 0
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: WeatherService.ready && hours.count > 0
            implicitHeight: Appearance.px(root.compact ? 36 : root.spacious ? 102 : 61)
            radius: Appearance.panelRadius
            color: ShellSettings.barFrostedGlass ? Appearance.barLayer2
                : Appearance.withAlpha(Appearance.barLayer0, 0.72)

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Repeater {
                    id: hours
                    model: WeatherService.hourlyForecast

                    delegate: ColumnLayout {
                        id: forecast
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Appearance.px(root.spacious ? 3 : 1)

                        AppText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: WeatherService.timeFromIso(forecast.modelData.time)
                            color: Appearance.barLayer1Text
                            font.pixelSize: Appearance.px(root.narrow ? 10 : root.spacious ? 14 : 12)
                        }

                        WeatherArt {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredHeight: Appearance.px(root.spacious ? 29 : 20)
                            Layout.preferredWidth: Layout.preferredHeight * 1.2
                            visible: !root.compact
                            code: forecast.modelData.weatherCode ?? 3
                            night: forecast.modelData.isDay === 0
                        }

                        Item {
                            visible: root.spacious
                            implicitHeight: Appearance.px(20)
                        }

                        AppText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: WeatherService.formatTemperature(forecast.modelData.temperature)
                            color: Appearance.barLayer0Text
                            font.pixelSize: Appearance.px(root.compact ? 12 : root.spacious ? 16 : 14)
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            Shape {
                id: trend
                visible: root.spacious && hours.count > 1
                width: parent.width
                height: Appearance.px(11)
                anchors.centerIn: parent
                anchors.verticalCenterOffset: Appearance.px(14)
                preferredRendererType: Shape.CurveRenderer

                readonly property var points: {
                    const temps = WeatherService.hourlyForecast.map(hour => hour.temperature);
                    const low = Math.min(...temps);
                    const high = Math.max(...temps);
                    const span = Math.max(3, high - low);
                    return temps.map((t, i) => Qt.point(width * (i + 0.5) / temps.length,
                        height * (0.5 + ((high + low) / 2 - t) / span)));
                }

                ShapePath {
                    strokeColor: Appearance.withAlpha(Appearance.barPrimary, 0.55)
                    strokeWidth: Appearance.px(2)
                    fillColor: "transparent"
                    PathSvg {
                        path: {
                            const points = trend.points;
                            if (points.length < 2)
                                return "";
                            let d = "M " + points[0].x + " " + points[0].y;
                            for (let i = 1; i < points.length; ++i) {
                                const a = points[i - 1], b = points[i];
                                const mid = (a.x + b.x) / 2;
                                d += " C " + mid + " " + a.y + " " + mid + " " + b.y
                                    + " " + b.x + " " + b.y;
                            }
                            return d;
                        }
                    }
                }

                Repeater {
                    model: trend.points
                    delegate: Rectangle {
                        required property point modelData
                        x: modelData.x - width / 2
                        y: modelData.y - height / 2
                        width: Appearance.px(6)
                        height: width
                        radius: width / 2
                        color: Appearance.barPrimary
                    }
                }
            }
        }
    }
}
