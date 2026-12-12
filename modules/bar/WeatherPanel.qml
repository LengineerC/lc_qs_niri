pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services

Item {
    id: root

    signal closeRequested

    // StyledPopup disables this after closing to pause background animations.
    property bool active: visible
    readonly property color chartBrightColor:
        ShellSettings.barFrostedGlass ? "#f5ffffff" : Appearance.barPrimary
    readonly property color chartDimColor:
        ShellSettings.barFrostedGlass
            ? "#a8c9d3dc"
            : Appearance.mix(
                Appearance.barTertiary,
                Appearance.barLayer0Text,
                0.24)
    readonly property color chartGridColor:
        Appearance.withAlpha(Appearance.barOutline, 0.3)
    readonly property color chartGlowColor:
        Appearance.withAlpha(chartBrightColor, 0.18)
    readonly property color chartSurfaceColor:
        ShellSettings.barFrostedGlass
            ? Appearance.withAlpha(Appearance.barGlassBaseColor, 0.48)
            : Appearance.barLayer2
    property real finalContentWidth:
        Math.max(1, Appearance.px(850) - 16)
    readonly property real finalChartWidth:
        Math.max(1, finalContentWidth
            - Appearance.panelPadding * 2
            - Appearance.spacingSmall * 2)

    implicitWidth: Appearance.px(850)
    implicitHeight: contentColumn.implicitHeight
        + Appearance.px(28)

    component PanelText: AppText {
        color: Appearance.barLayer1Text

        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.fontSize
        }
    }

    component ModeButton: Rectangle {
        id: button

        required property string text
        property bool selected: false
        signal clicked

        implicitWidth: label.implicitWidth + Appearance.px(18)
        implicitHeight: Appearance.iconButtonSize

        radius: Appearance.fullRadius

        color: selected
            ? Appearance.barPrimaryContainer
            : area.containsMouse
                ? Appearance.barLayer1Active
                : Appearance.barLayer3

        border.width: 0

        PanelText {
            id: label

            anchors.centerIn: parent
            text: button.text

            color: button.selected
                ? Appearance.barPrimaryContainerText
                : Appearance.barSubtext

            font {
                pixelSize: Appearance.smallFontSize
                weight: button.selected
                    ? Font.DemiBold
                    : Font.Normal
            }
        }

        MouseArea {
            id: area

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }

        Behavior on color {
            ColorAnimation {
                duration: Appearance.fastDuration
            }
        }
    }

    component LegendItem: RowLayout {
        id: legend

        required property color markerColor
        required property string label
        property bool dashed: false

        spacing: Appearance.spacingTiny

        Item {
            Layout.preferredWidth: Appearance.px(14)
            Layout.preferredHeight: Appearance.px(4)

            Rectangle {
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                }
                width: legend.dashed
                    ? Appearance.px(5) : parent.width
                height: Appearance.px(3)
                radius: height / 2
                color: legend.markerColor
            }

            Rectangle {
                visible: legend.dashed
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                width: Appearance.px(5)
                height: Appearance.px(3)
                radius: height / 2
                color: legend.markerColor
            }
        }

        PanelText {
            text: legend.label
            color: Appearance.barSubtext
            font.pixelSize: Appearance.smallFontSize
        }
    }

    component MetricCard: Rectangle {
        id: metric

        required property string icon
        required property string label
        required property string value

        implicitWidth: Appearance.px(180)
        implicitHeight: Appearance.px(48)

        radius: Appearance.cardRadius
        color: ShellSettings.barFrostedGlass
            ? Appearance.withAlpha(Appearance.barGlassBaseColor, 0.66)
            : Appearance.withAlpha(Appearance.barLayer2, 0.86)

        RowLayout {
            anchors {
                fill: parent
                leftMargin: Appearance.px(10)
                rightMargin: Appearance.px(10)
            }
            spacing: Appearance.px(9)

            Rectangle {
                Layout.preferredWidth: Appearance.px(29)
                Layout.preferredHeight: Appearance.px(29)
                Layout.alignment: Qt.AlignVCenter

                radius: Appearance.fullRadius
                color: Appearance.barPrimaryContainer

                AppText {
                    anchors.centerIn: parent
                    text: metric.icon
                    color: Appearance.barPrimaryContainerText

                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(14)
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                PanelText {
                    Layout.fillWidth: true
                    text: metric.label
                    color: Appearance.barSubtext
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.smallFontSize
                }

                PanelText {
                    Layout.fillWidth: true
                    text: metric.value
                    color: Appearance.barLayer0Text
                    elide: Text.ElideRight

                    font {
                        pixelSize: Appearance.fontSize
                        weight: Font.DemiBold
                    }
                }
            }
        }
    }

    /*
     * 逐小时图表
     *
     * mode:
     *   0：气温 + 体感温度
     *   1：降雨概率 + 湿度
     *   2：风速
     */
    component HourlyChart: Item {
        id: hourlyChart

        property int mode: 0
        property int maximumPoints: 10
        property var sourceData: WeatherService.hourlyForecast
        // Draw at the weather panel's final content width. While StyledPopup
        // expands from a smaller panel, the parent clips this stable texture
        // instead of reallocating and repainting it on every animation frame.
        readonly property real renderWidth:
            Math.max(width, root.finalChartWidth)

        clip: true

        readonly property real plotLeft:
            leftPadding + Appearance.px(8)

        readonly property real plotRight:
            renderWidth - rightPadding - Appearance.px(8)

        readonly property real plotTop:
            topPadding

        readonly property real plotBottom:
            height - bottomPadding

        function pointX(index, count) {
            if (count <= 1)
                return (plotLeft + plotRight) / 2;

            return plotLeft
                + index * (plotRight - plotLeft) / (count - 1);
        }

        readonly property var chartData:
            Array.isArray(sourceData)
                ? sourceData.slice(0, maximumPoints)
                : []

        readonly property real leftPadding: Appearance.px(42)
        readonly property real rightPadding: Appearance.px(12)
        readonly property real topPadding: Appearance.px(21)
        readonly property real bottomPadding: Appearance.px(48)

        readonly property color primaryLine:
            root.chartBrightColor
        readonly property color secondaryLine:
            root.chartDimColor

        function repaint() {
            chartCanvas.requestPaint();
        }

        onModeChanged: repaint()
        onChartDataChanged: repaint()
        onRenderWidthChanged: repaint()
        onHeightChanged: repaint()
        onVisibleChanged: {
            if (visible)
                repaint();
        }

        Connections {
            target: Appearance

            function onFontWeightChanged() {
                hourlyChart.repaint();
            }
        }

        Connections {
            target: root

            function onChartBrightColorChanged() {
                hourlyChart.repaint();
            }

            function onChartDimColorChanged() {
                hourlyChart.repaint();
            }

            function onChartGridColorChanged() {
                hourlyChart.repaint();
            }

            function onChartSurfaceColorChanged() {
                hourlyChart.repaint();
            }
        }

        Canvas {
            id: chartCanvas

            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: hourlyChart.renderWidth
            antialiasing: true

            function xFor(index, count) {
                return hourlyChart.pointX(index, count);
            }

            function yFor(value, minimum, maximum, top, bottom) {
                const ratio = (value - minimum)
                    / Math.max(0.0001, maximum - minimum);

                return bottom - ratio * (bottom - top);
            }

            function rangeFor(values, minimumPadding) {
                let minimum = Infinity;
                let maximum = -Infinity;

                for (let index = 0;
                        index < values.length; ++index) {
                    const value = Number(values[index]);

                    if (!Number.isFinite(value))
                        continue;

                    minimum = Math.min(minimum, value);
                    maximum = Math.max(maximum, value);
                }

                if (!Number.isFinite(minimum)
                        || !Number.isFinite(maximum)) {
                    return {
                        minimum: 0,
                        maximum: 1
                    };
                }

                if (minimum === maximum) {
                    minimum -= 1;
                    maximum += 1;
                }

                const padding = Math.max(
                    minimumPadding,
                    (maximum - minimum) * 0.16
                );

                return {
                    minimum: minimum - padding,
                    maximum: maximum + padding
                };
            }

            function drawGrid(context, minimum, maximum,
                    left, right, top, bottom, unit="") {
                const rowCount = 4;

                context.lineWidth = 1;
                context.strokeStyle = root.chartGridColor;
                context.fillStyle = Appearance.barSubtext;
                context.font =
                    Appearance.fontWeight + " "
                    + Appearance.smallFontSize
                    + "px \"" + Appearance.fontFamily + "\"";
                context.textAlign = "right";
                context.textBaseline = "middle";

                for (let index = 0;
                        index <= rowCount; ++index) {
                    const ratio = index / rowCount;
                    const y = top + ratio * (bottom - top);
                    const value = maximum
                        - ratio * (maximum - minimum);

                    context.beginPath();
                    context.moveTo(left, y);
                    context.lineTo(right, y);
                    context.stroke();

                    context.fillText(
                        String(Math.round(value) + unit),
                        left - Appearance.px(7),
                        y
                    );
                }
            }

            function drawLine(context, values, color,
                minimum, maximum,
                left, right, top, bottom,
                suffix, labelOffset,
                dashed=false, fillArea=false) {
                if (!values || values.length === 0)
                    return;

                const points = [];

                for (let index = 0; index < values.length; ++index) {
                    const value = Number(values[index]);

                    if (!Number.isFinite(value))
                        continue;

                    points.push({
                        index: index,
                        value: value,
                        x: xFor(index, values.length),
                        y: yFor(value, minimum, maximum, top, bottom)
                    });
                }

                if (points.length === 0)
                    return;

                context.save();
                context.lineJoin = "round";
                context.lineCap = "round";

                if (fillArea && points.length > 1) {
                    const fillGradient = context.createLinearGradient(
                        0, top, 0, bottom);
                    fillGradient.addColorStop(
                        0, Appearance.withAlpha(color, 0.2));
                    fillGradient.addColorStop(
                        1, Appearance.withAlpha(color, 0.015));

                    context.beginPath();
                    context.moveTo(points[0].x, bottom);
                    context.lineTo(points[0].x, points[0].y);
                    for (let index = 1; index < points.length; ++index)
                        context.lineTo(points[index].x, points[index].y);
                    context.lineTo(points[points.length - 1].x, bottom);
                    context.closePath();
                    context.fillStyle = fillGradient;
                    context.fill();
                }

                context.beginPath();
                context.moveTo(points[0].x, points[0].y);
                for (let index = 1; index < points.length; ++index)
                    context.lineTo(points[index].x, points[index].y);

                context.lineWidth = Appearance.px(dashed ? 1.7 : 2.3);
                context.strokeStyle = color;
                context.setLineDash(dashed
                    ? [Appearance.px(6), Appearance.px(4)] : []);
                context.shadowColor = dashed
                    ? "transparent" : root.chartGlowColor;
                context.shadowBlur = dashed ? 0 : Appearance.px(5);
                context.stroke();
                context.setLineDash([]);
                context.shadowBlur = 0;

                const fontSize = Appearance.smallFontSize;

                context.font = Appearance.fontWeight + " " + fontSize
                    + "px \"" + Appearance.fontFamily + "\"";
                context.textBaseline = "middle";

                for (let index = 0; index < points.length; ++index) {
                    const point = points[index];

                    if (point.index === 0) {
                        context.beginPath();
                        context.arc(
                            point.x,
                            point.y,
                            Appearance.px(6.5),
                            0,
                            Math.PI * 2
                        );
                        context.fillStyle = Appearance.withAlpha(
                            color, dashed ? 0.12 : 0.2);
                        context.fill();
                    }

                    context.beginPath();
                    context.arc(
                        point.x,
                        point.y,
                        Appearance.px(dashed ? 3.1 : 3.5),
                        0,
                        Math.PI * 2
                    );
                    if (dashed) {
                        context.fillStyle = root.chartSurfaceColor;
                        context.fill();
                        context.lineWidth = Appearance.px(1.7);
                        context.strokeStyle = color;
                        context.stroke();
                    } else {
                        context.fillStyle = color;
                        context.fill();
                    }

                    /*
                    * 防止第一个和最后一个标签超出图表：
                    *
                    * 第一个向右展开；
                    * 最后一个向左展开；
                    * 中间标签居中。
                    */
                    if (point.index === 0)
                        context.textAlign = "left";
                    else if (point.index === values.length - 1)
                        context.textAlign = "right";
                    else
                        context.textAlign = "center";

                    const rawLabelY = point.y + labelOffset;
                    const labelY = Math.max(
                        top + fontSize / 2,
                        Math.min(
                            bottom - fontSize / 2,
                            rawLabelY
                        )
                    );

                    context.fillStyle = color;
                    context.fillText(
                        String(Math.round(point.value))
                            + String(suffix ?? ""),
                        point.x,
                        labelY
                    );
                }

                context.restore();
            }

            onPaint: {
                const context = getContext("2d");

                context.clearRect(0, 0, width, height);

                const data = hourlyChart.chartData;
                if (data.length === 0)
                    return;

                const left = hourlyChart.plotLeft - 3;
                const right = hourlyChart.plotRight - 3;
                const top = hourlyChart.plotTop;
                const bottom = hourlyChart.plotBottom;

                const upperLabelOffset = -Appearance.px(12);
                const lowerLabelOffset = Appearance.px(13);

                if (hourlyChart.mode === 0) {
                    const temperatures = data.map(item =>
                        Number(item.temperature));

                    const apparent = data.map(item =>
                        Number(item.apparentTemperature));

                    const range = rangeFor(
                        temperatures.concat(apparent),
                        2
                    );

                    drawGrid(
                        context,
                        range.minimum,
                        range.maximum,
                        left,
                        right,
                        top,
                        bottom,
                        "°C"
                    );

                    drawLine(
                        context,
                        temperatures,
                        hourlyChart.primaryLine,
                        range.minimum,
                        range.maximum,
                        left,
                        right,
                        top,
                        bottom,
                        "°C",
                        upperLabelOffset,
                        false,
                        true
                    );

                    drawLine(
                        context,
                        apparent,
                        hourlyChart.secondaryLine,
                        range.minimum,
                        range.maximum,
                        left,
                        right,
                        top,
                        bottom,
                        "°C",
                        lowerLabelOffset,
                        true,
                        false
                    );
                } else if (hourlyChart.mode === 1) {
                    const precipitation = data.map(item =>
                        Math.max(
                            0,
                            Math.min(
                                100,
                                Number(
                                    item.precipitationProbability
                                )
                            )
                        )
                    );

                    const humidity = data.map(item =>
                        Math.max(
                            0,
                            Math.min(
                                100,
                                Number(item.humidity)
                            )
                        )
                    );

                    drawGrid(
                        context,
                        0,
                        100,
                        left,
                        right,
                        top,
                        bottom,
                        "%"
                    );

                    // 降雨概率折线
                    drawLine(
                        context,
                        precipitation,
                        hourlyChart.primaryLine,
                        0,
                        100,
                        left,
                        right,
                        top,
                        bottom,
                        "%",
                        upperLabelOffset,
                        false,
                        true
                    );

                    // 湿度折线
                    drawLine(
                        context,
                        humidity,
                        hourlyChart.secondaryLine,
                        0,
                        100,
                        left,
                        right,
                        top,
                        bottom,
                        "%",
                        lowerLabelOffset,
                        true,
                        false
                    );
                } else {
                    const wind = data.map(item =>
                        Number(item.windSpeed));

                    const range = rangeFor(wind, 1);

                    range.minimum = Math.max(
                        0,
                        range.minimum
                    );

                    drawGrid(
                        context,
                        range.minimum,
                        range.maximum,
                        left,
                        right,
                        top,
                        bottom,
                        "km/h"
                    );

                    // 风速折线并标注数值
                    drawLine(
                        context,
                        wind,
                        hourlyChart.primaryLine,
                        range.minimum,
                        range.maximum,
                        left,
                        right,
                        top,
                        bottom,
                        "km/h",
                        lowerLabelOffset,
                        false,
                        true
                    );
                }
            }

            Component.onCompleted: requestPaint()
        }

        Item {
            id: hourlyLabels

            anchors {
                left: parent.left
                bottom: parent.bottom
            }

            width: hourlyChart.renderWidth
            height: hourlyChart.bottomPadding

            Repeater {
                model: hourlyChart.chartData

                delegate: Item {
                    required property var modelData
                    required property int index

                    width: Appearance.px(64)
                    height: hourlyLabels.height

                    x: hourlyChart.pointX(
                        index,
                        hourlyChart.chartData.length
                    ) - width / 2

                    Column {
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                            top: parent.top
                            topMargin: Appearance.px(7)
                        }

                        spacing: Appearance.px(2)

                        AppText {
                            anchors.horizontalCenter:
                                parent.horizontalCenter

                            text: WeatherService.icon(
                                modelData.weatherCode,
                                modelData.isDay
                            )

                            color: index === 0
                                ? Appearance.barPrimary
                                : Appearance.barSubtext

                            font {
                                family: Appearance.iconFontFamily
                                weight: Font.Normal
                                pixelSize: Appearance.px(15)
                            }
                        }

                        PanelText {
                            anchors.horizontalCenter:
                                parent.horizontalCenter

                            text: index === 0
                                ? I18n.tr("weatherNow")
                                : WeatherService.timeFromIso(
                                    modelData.time)

                            color: index === 0
                                ? Appearance.barPrimary
                                : Appearance.barSubtext

                            font.pixelSize:
                                Appearance.smallFontSize
                        }
                    }
                }
            }
        }
    }

    /*
     * 未来七天图表
     *
     * mode:
     *   0：最高、最低气温
     *   1：降雨概率
     */
    component DailyChart: Item {
        id: dailyChart

        property int mode: 0
        property var sourceData: WeatherService.dailyForecast
        readonly property real renderWidth:
            Math.max(width, root.finalChartWidth)

        clip: true
        readonly property real plotLeft:
            leftPadding + Appearance.px(8)

        readonly property real plotRight:
            renderWidth - rightPadding - Appearance.px(8)

        readonly property real plotTop:
            topPadding

        readonly property real plotBottom:
            height - bottomPadding

        function pointX(index, count) {
            if (count <= 1)
                return (plotLeft + plotRight) / 2;

            return plotLeft
                + index * (plotRight - plotLeft) / (count - 1);
        }

        readonly property var chartData:
            Array.isArray(sourceData)
                ? sourceData.slice(0, 7)
                : []

        readonly property real leftPadding: Appearance.px(42)
        readonly property real rightPadding: Appearance.px(12)
        readonly property real topPadding: Appearance.px(21)
        readonly property real bottomPadding: Appearance.px(50)

        readonly property color maximumColor:
            root.chartBrightColor
        readonly property color minimumColor:
            root.chartDimColor

        function repaint() {
            chartCanvas.requestPaint();
        }

        onModeChanged: repaint()
        onChartDataChanged: repaint()
        onRenderWidthChanged: repaint()
        onHeightChanged: repaint()
        onVisibleChanged: {
            if (visible)
                repaint();
        }

        Connections {
            target: Appearance

            function onFontWeightChanged() {
                dailyChart.repaint();
            }
        }

        Connections {
            target: root

            function onChartBrightColorChanged() {
                dailyChart.repaint();
            }

            function onChartDimColorChanged() {
                dailyChart.repaint();
            }

            function onChartGridColorChanged() {
                dailyChart.repaint();
            }

            function onChartSurfaceColorChanged() {
                dailyChart.repaint();
            }
        }

        Canvas {
            id: chartCanvas

            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: dailyChart.renderWidth
            antialiasing: true

            function xFor(index, count) {
                return dailyChart.pointX(index, count);
            }

            function yFor(value, minimum, maximum, top, bottom) {
                const ratio = (value - minimum)
                    / Math.max(0.0001, maximum - minimum);

                return bottom - ratio * (bottom - top);
            }

            function rangeFor(values) {
                let minimum = Infinity;
                let maximum = -Infinity;

                for (let index = 0;
                        index < values.length; ++index) {
                    const value = Number(values[index]);

                    if (!Number.isFinite(value))
                        continue;

                    minimum = Math.min(minimum, value);
                    maximum = Math.max(maximum, value);
                }

                if (!Number.isFinite(minimum)
                        || !Number.isFinite(maximum)) {
                    return {
                        minimum: 0,
                        maximum: 1
                    };
                }

                if (minimum === maximum) {
                    minimum -= 1;
                    maximum += 1;
                }

                const padding = Math.max(
                    2,
                    (maximum - minimum) * 0.18
                );

                return {
                    minimum: minimum - padding,
                    maximum: maximum + padding
                };
            }

            function drawGrid(context, minimum, maximum,
                    left, right, top, bottom, unit="") {
                const rowCount = 4;

                context.lineWidth = 1;
                context.strokeStyle = root.chartGridColor;
                context.fillStyle = Appearance.barSubtext;
                context.font =
                    Appearance.fontWeight + " "
                    + Appearance.smallFontSize
                    + "px \"" + Appearance.fontFamily + "\"";
                context.textAlign = "right";
                context.textBaseline = "middle";

                for (let index = 0;
                        index <= rowCount; ++index) {
                    const ratio = index / rowCount;
                    const y = top + ratio * (bottom - top);
                    const value = maximum
                        - ratio * (maximum - minimum);

                    context.beginPath();
                    context.moveTo(left, y);
                    context.lineTo(right, y);
                    context.stroke();

                    context.fillText(
                        String(Math.round(value) + unit),
                        left - Appearance.px(7),
                        y
                    );
                }
            }

            function drawLine(context, values, color,
                    minimum, maximum,
                    left, right, top, bottom,
                    suffix, labelOffset,
                    dashed=false, fillArea=false) {
                if (!values || values.length === 0)
                    return;

                const points = [];

                for (let index = 0; index < values.length; ++index) {
                    const value = Number(values[index]);

                    if (!Number.isFinite(value))
                        continue;

                    points.push({
                        index: index,
                        value: value,
                        x: xFor(index, values.length),
                        y: yFor(value, minimum, maximum, top, bottom)
                    });
                }

                if (points.length === 0)
                    return;

                context.save();
                context.lineJoin = "round";
                context.lineCap = "round";

                if (fillArea && points.length > 1) {
                    const fillGradient = context.createLinearGradient(
                        0, top, 0, bottom);
                    fillGradient.addColorStop(
                        0, Appearance.withAlpha(color, 0.2));
                    fillGradient.addColorStop(
                        1, Appearance.withAlpha(color, 0.015));

                    context.beginPath();
                    context.moveTo(points[0].x, bottom);
                    context.lineTo(points[0].x, points[0].y);
                    for (let index = 1; index < points.length; ++index)
                        context.lineTo(points[index].x, points[index].y);
                    context.lineTo(points[points.length - 1].x, bottom);
                    context.closePath();
                    context.fillStyle = fillGradient;
                    context.fill();
                }

                context.beginPath();
                context.moveTo(points[0].x, points[0].y);
                for (let index = 1; index < points.length; ++index)
                    context.lineTo(points[index].x, points[index].y);

                context.lineWidth = Appearance.px(dashed ? 1.7 : 2.3);
                context.strokeStyle = color;
                context.setLineDash(dashed
                    ? [Appearance.px(6), Appearance.px(4)] : []);
                context.shadowColor = dashed
                    ? "transparent" : root.chartGlowColor;
                context.shadowBlur = dashed ? 0 : Appearance.px(5);
                context.stroke();
                context.setLineDash([]);
                context.shadowBlur = 0;

                const fontSize = Appearance.smallFontSize;

                context.textBaseline = "middle";
                context.font = Appearance.fontWeight + " " + fontSize
                    + "px \"" + Appearance.fontFamily + "\"";

                for (let index = 0; index < points.length; ++index) {
                    const point = points[index];

                    if (point.index === 0) {
                        context.beginPath();
                        context.arc(
                            point.x,
                            point.y,
                            Appearance.px(6.5),
                            0,
                            Math.PI * 2
                        );
                        context.fillStyle = Appearance.withAlpha(
                            color, dashed ? 0.12 : 0.2);
                        context.fill();
                    }

                    context.beginPath();
                    context.arc(
                        point.x,
                        point.y,
                        Appearance.px(dashed ? 3.1 : 3.5),
                        0,
                        Math.PI * 2
                    );
                    if (dashed) {
                        context.fillStyle = root.chartSurfaceColor;
                        context.fill();
                        context.lineWidth = Appearance.px(1.7);
                        context.strokeStyle = color;
                        context.stroke();
                    } else {
                        context.fillStyle = color;
                        context.fill();
                    }

                    if (point.index === 0)
                        context.textAlign = "left";
                    else if (point.index === values.length - 1)
                        context.textAlign = "right";
                    else
                        context.textAlign = "center";

                    const rawLabelY = point.y + labelOffset;
                    const labelY = Math.max(
                        top + fontSize / 2,
                        Math.min(
                            bottom - fontSize / 2,
                            rawLabelY
                        )
                    );

                    context.fillStyle = color;
                    context.fillText(
                        String(Math.round(point.value))
                            + String(suffix ?? ""),
                        point.x,
                        labelY
                    );
                }

                context.restore();
            }

            onPaint: {
                const context = getContext("2d");

                context.clearRect(0, 0, width, height);

                const data = dailyChart.chartData;
                if (data.length === 0)
                    return;

                const left = dailyChart.plotLeft - 3;
                const right = dailyChart.plotRight - 3;
                const top = dailyChart.plotTop;
                const bottom = dailyChart.plotBottom;
                const upperLabelOffset = -Appearance.px(12);
                const lowerLabelOffset = Appearance.px(13);

                if (dailyChart.mode === 0) {
                    const maximumValues = data.map(item =>
                        Number(item.temperatureMax));
                    const minimumValues = data.map(item =>
                        Number(item.temperatureMin));

                    const range = rangeFor(
                        maximumValues.concat(minimumValues));

                    drawGrid(
                        context,
                        range.minimum,
                        range.maximum,
                        left,
                        right,
                        top,
                        bottom,
                        "°C"
                    );

                    drawLine(
                        context,
                        maximumValues,
                        dailyChart.maximumColor,
                        range.minimum,
                        range.maximum,
                        left,
                        right,
                        top,
                        bottom,
                        "°C",
                        upperLabelOffset,
                        false,
                        true
                    );

                    drawLine(
                        context,
                        minimumValues,
                        dailyChart.minimumColor,
                        range.minimum,
                        range.maximum,
                        left,
                        right,
                        top,
                        bottom,
                        "°C",
                        lowerLabelOffset,
                        true,
                        false
                    );
                } else {
                    const precipitation = data.map(item =>
                        Math.max(
                            0,
                            Math.min(
                                100,
                                Number(
                                    item.precipitationProbability
                                )
                            )
                        )
                    );

                    drawGrid(
                        context,
                        0,
                        100,
                        left,
                        right,
                        top,
                        bottom,
                        "%"
                    );

                    drawLine(
                        context,
                        precipitation,
                        dailyChart.maximumColor,
                        0,
                        100,
                        left,
                        right,
                        top,
                        bottom,
                        "%",
                        lowerLabelOffset,
                        false,
                        true
                    );
                }
            }

            Component.onCompleted: requestPaint()
        }

        Item {
            id: dayLabels

            anchors {
                left: parent.left
                bottom: parent.bottom
            }

            width: dailyChart.renderWidth
            height: dailyChart.bottomPadding

            Repeater {
                model: dailyChart.chartData

                delegate: Item {
                    required property var modelData
                    required property int index

                    width: Appearance.px(70)
                    height: dayLabels.height

                    x: dailyChart.pointX(
                        index,
                        dailyChart.chartData.length
                    ) - width / 2

                    Column {
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                            top: parent.top
                            topMargin: Appearance.px(7)
                        }

                        spacing: Appearance.px(2)

                        AppText {
                            anchors.horizontalCenter:
                                parent.horizontalCenter

                            text: WeatherService.icon(
                                modelData.weatherCode, 1)

                            color: index === 0
                                ? Appearance.barPrimary
                                : Appearance.barSubtext

                            font {
                                family: Appearance.iconFontFamily
                                weight: Font.Normal
                                pixelSize: Appearance.px(15)
                            }
                        }

                        PanelText {
                            anchors.horizontalCenter:
                                parent.horizontalCenter

                            text: index === 0
                                ? I18n.tr("weatherToday")
                                : WeatherService.dayName(
                                    modelData.date)

                            color: index === 0
                                ? Appearance.barPrimary
                                : Appearance.barSubtext

                            font.pixelSize:
                                Appearance.smallFontSize
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        id: contentColumn

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Appearance.panelPadding
        }

        spacing: Appearance.px(10)

        PopupHeader {
            useBarPalette: true
            icon: WeatherService.currentIcon
            iconSize: Appearance.px(22)
            title: I18n.tr("weather")
            dividerSpacing: Appearance.px(10)
            onCloseClicked: root.closeRequested()

            Rectangle {
                implicitWidth: Appearance.px(30)
                implicitHeight: Appearance.compactControlHeight
                radius: Appearance.fullRadius
                color: refreshArea.containsMouse
                    ? Appearance.barLayer1Active : "transparent"
                opacity: WeatherService.loading ? 0.55 : 1

                AppText {
                    id: refreshIcon

                    anchors.centerIn: parent
                    text: "󰑐"
                    color: Appearance.barSubtext
                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(15)
                    }

                    RotationAnimator {
                        target: refreshIcon
                        running: root.active && WeatherService.loading
                        from: 0
                        to: 360
                        duration: 900
                        loops: Animation.Infinite
                    }
                }

                MouseArea {
                    id: refreshArea
                    anchors.fill: parent
                    enabled: !WeatherService.loading
                    hoverEnabled: true
                    cursorShape: enabled
                        ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: WeatherService.refresh()
                }
            }
        }


        /*
         * 当前天气
         */
        Rectangle {
            id: currentWeatherCard

            Layout.fillWidth: true
            implicitHeight: Appearance.px(190)
            clip: true

            radius: Appearance.featureRadius
            color: ShellSettings.barFrostedGlass
                ? Appearance.barLayer3
                : Appearance.mix(Appearance.barLayer3, Appearance.barPrimaryContainer, 0.28)

            RoundedViewport {
                anchors.fill: parent
                anchors.margins: currentWeatherCard.border.width
                radius: Math.max(0, currentWeatherCard.radius - currentWeatherCard.border.width)
                visible: WeatherService.ready

                Loader {
                    anchors.fill: parent
                    active: WeatherService.ready
                    sourceComponent: WeatherBackdrop {
                        weatherCode: Number(WeatherService.current.weatherCode ?? -1)
                        daytime: Number(WeatherService.current.isDay ?? 1) !== 0
                        animationsActive: root.active
                    }
                }
            }

            RowLayout {
                anchors {
                    fill: parent
                    margins: Appearance.panelPadding
                }

                visible: WeatherService.ready
                spacing: Appearance.px(16)

                RowLayout {
                    Layout.preferredWidth: Appearance.px(245)
                    Layout.minimumWidth: Appearance.px(225)
                    Layout.maximumWidth: Appearance.px(270)
                    Layout.fillHeight: true

                    spacing: Appearance.px(13)

                    WeatherArt {
                        Layout.preferredWidth: Appearance.px(82)
                        Layout.preferredHeight: Appearance.px(82)
                        Layout.alignment: Qt.AlignVCenter
                        code: WeatherService.current.weatherCode ?? 3
                        night: WeatherService.current.isDay === 0
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Appearance.px(2)

                        PanelText {
                            text: WeatherService.currentTemperature
                            color: Appearance.barLayer0Text

                            font {
                                pixelSize: Appearance.px(31)
                                weight: Font.Medium
                            }
                        }

                        PanelText {
                            Layout.fillWidth: true

                            text: WeatherService.description(
                                WeatherService.current.weatherCode)

                            color: Appearance.barLayer0Text
                            elide: Text.ElideRight

                            font {
                                pixelSize: Appearance.fontSize + 1
                                weight: Font.DemiBold
                            }
                        }

                        PanelText {
                            Layout.fillWidth: true

                            text: I18n.tr("feelsLike") + " "
                                + WeatherService.formatTemperature(
                                    WeatherService.current
                                        .apparentTemperature)

                            color: Appearance.barLayer1Text
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.smallFontSize
                        }
                    }
                }

                Rectangle {
                    Layout.fillHeight: true
                    Layout.topMargin: Appearance.px(2)
                    Layout.bottomMargin: Appearance.px(2)

                    implicitWidth: 1
                    color: Appearance.barOutline
                    opacity: 0.65
                }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    columns: 2
                    rowSpacing: Appearance.px(8)
                    columnSpacing: Appearance.px(8)
                    uniformCellWidths: true
                    uniformCellHeights: true

                    MetricCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        icon: "󰖎"
                        label: I18n.tr("humidity")
                        value: WeatherService.formatPercent(
                            WeatherService.current.humidity)
                    }

                    MetricCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        icon: "󰖝"
                        label: I18n.tr("windSpeed")
                        value: WeatherService.formatWind(
                            WeatherService.current.windSpeed)
                    }

                    MetricCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        icon: "󰒋"
                        label: I18n.tr("pressure")
                        value: WeatherService.formatPressure(
                            WeatherService.current.pressure)
                    }

                    MetricCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        icon: "󰖗"
                        label: I18n.tr("precipitation")
                        value: WeatherService.formatPercent(
                            WeatherService.current
                                .precipitationProbability)
                    }

                    MetricCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        icon: "󰖜"
                        label: I18n.tr("sunrise")
                        value: WeatherService.timeFromIso(
                            WeatherService.current.sunrise)
                    }

                    MetricCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        icon: "󰖛"
                        label: I18n.tr("sunset")
                        value: WeatherService.timeFromIso(
                            WeatherService.current.sunset)
                    }
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                visible: !WeatherService.ready
                spacing: Appearance.spacingSmall

                AppText {
                    Layout.alignment: Qt.AlignHCenter
                    text: WeatherService.loading ? "󰔟" : "󰅚"
                    color: Appearance.barPrimary

                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(28)
                    }
                }

                PanelText {
                    text: WeatherService.loading
                        ? I18n.tr("weatherLoading")
                        : I18n.tr("weatherUnavailable")
                    color: Appearance.barSubtext
                }
            }
        }

        /*
         * 逐小时预报
         */
        ColumnLayout {
            Layout.fillWidth: true
            visible: WeatherService.ready
                && WeatherService.hourlyForecast.length > 0

            spacing: Appearance.px(6)

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.px(6)

                PanelText {
                    Layout.fillWidth: true
                    text: I18n.tr("hourlyForecast")
                    color: Appearance.barLayer0Text
                    font.weight: Font.DemiBold
                }

                LegendItem {
                    visible: hourlyChart.mode === 0
                    markerColor: root.chartBrightColor
                    Layout.alignment: Qt.AlignVCenter
                    label: I18n.tr("temperature")
                }

                LegendItem {
                    visible: hourlyChart.mode === 0
                    Layout.alignment: Qt.AlignVCenter
                    markerColor: root.chartDimColor
                    dashed: true
                    label: I18n.tr("feelsLike")
                }

                LegendItem {
                    visible: hourlyChart.mode === 1
                    markerColor: root.chartBrightColor
                    Layout.alignment: Qt.AlignVCenter
                    label: I18n.tr("precipitation")
                }

                LegendItem {
                    visible: hourlyChart.mode === 1
                    markerColor: root.chartDimColor
                    Layout.alignment: Qt.AlignVCenter
                    dashed: true
                    label: I18n.tr("humidity")
                }

                ModeButton {
                    text: I18n.tr("temperature")
                    selected: hourlyChart.mode === 0
                    onClicked: hourlyChart.mode = 0
                    Layout.alignment: Qt.AlignVCenter
                }

                ModeButton {
                    text: I18n.tr("precipitation")
                    selected: hourlyChart.mode === 1
                    onClicked: hourlyChart.mode = 1
                    Layout.alignment: Qt.AlignVCenter
                }

                ModeButton {
                    text: I18n.tr("windSpeed")
                    selected: hourlyChart.mode === 2
                    onClicked: hourlyChart.mode = 2
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Appearance.px(210)

                radius: Appearance.normalRadius
                color: root.chartSurfaceColor

                HourlyChart {
                    id: hourlyChart

                    anchors {
                        fill: parent
                        margins: Appearance.spacingSmall
                    }
                }
            }
        }

        /*
         * 七日预报
         */
        ColumnLayout {
            Layout.fillWidth: true
            visible: WeatherService.ready
                && WeatherService.dailyForecast.length > 0

            spacing: Appearance.px(6)

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.px(6)

                PanelText {
                    Layout.fillWidth: true
                    text: I18n.tr("dailyForecast")
                    color: Appearance.barLayer0Text
                    font.weight: Font.DemiBold
                }

                LegendItem {
                    visible: dailyChart.mode === 0
                    Layout.alignment: Qt.AlignVCenter
                    markerColor: root.chartBrightColor
                    label: I18n.tr("highTemperature")
                }

                LegendItem {
                    visible: dailyChart.mode === 0
                    Layout.alignment: Qt.AlignVCenter
                    markerColor: root.chartDimColor
                    dashed: true
                    label: I18n.tr("lowTemperature")
                }

                ModeButton {
                    text: I18n.tr("temperature")
                    Layout.alignment: Qt.AlignVCenter
                    selected: dailyChart.mode === 0
                    onClicked: dailyChart.mode = 0
                }

                ModeButton {
                    text: I18n.tr("precipitation")
                    Layout.alignment: Qt.AlignVCenter
                    selected: dailyChart.mode === 1
                    onClicked: dailyChart.mode = 1
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Appearance.px(210)

                radius: Appearance.normalRadius
                color: root.chartSurfaceColor

                DailyChart {
                    id: dailyChart

                    anchors {
                        fill: parent
                        margins: Appearance.spacingSmall
                    }
                }
            }
        }

        PanelText {
            Layout.fillWidth: true
            visible: WeatherService.error !== ""

            text: WeatherService.error
            color: Appearance.barError
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignRight
            font.pixelSize: Appearance.smallFontSize
        }
    }

    Connections {
        target: WeatherService
        ignoreUnknownSignals: true

        function onHourlyForecastChanged() {
            hourlyChart.repaint();
        }

        function onDailyForecastChanged() {
            dailyChart.repaint();
        }

        function onReadyChanged() {
            hourlyChart.repaint();
            dailyChart.repaint();
        }
    }
}
