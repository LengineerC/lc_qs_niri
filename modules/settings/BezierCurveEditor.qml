pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services

// Chart and control layout based on Nyxuri's wallpaper easing editor.
Item {
    id: root

    required property var curve
    required property int previewDuration
    signal curveEdited(var coordinates)

    readonly property bool sideBySide: width >= Appearance.px(450)
    readonly property bool canFlip: curve[1] <= 1.5 && curve[3] <= 1.5
    property var draftCurve: null
    property real playhead: 0

    implicitHeight: editorLayout.implicitHeight

    function setCoordinate(coordinates, index, value) {
        const vertical = index % 2 === 1;
        coordinates[index] = Math.max(vertical ? -0.5 : 0,
            Math.min(vertical ? 2 : 1, value));
    }

    function play(reverse) {
        if (!reverse && playback.running) {
            playback.stop();
            return;
        }
        playback.stop();
        const end = reverse ? 0 : 1;
        if (playhead === end)
            playhead = 1 - end;
        playback.from = playhead;
        playback.to = end;
        playback.duration = Math.max(1, Math.round(
            previewDuration * Math.abs(end - playhead)));
        playback.start();
    }

    NumberAnimation {
        id: playback
        target: root
        property: "playhead"
    }

    component EditorButton: Controls.Button {
        id: button

        required property string glyph
        property bool iconOnly: true
        property bool selected: false
        property bool accent: false

        Accessible.name: text
        implicitWidth: iconOnly ? Appearance.px(45)
            : implicitContentWidth + 2 * Appearance.spacingMedium
        implicitHeight: Appearance.controlHeight
        horizontalPadding: Appearance.spacingSmall
        verticalPadding: 0
        hoverEnabled: true
        opacity: enabled ? 1 : 0.45

        contentItem: RowLayout {
            spacing: Appearance.spacingSmall

            AppText {
                Layout.fillWidth: button.iconOnly
                horizontalAlignment: Text.AlignHCenter
                text: button.glyph
                color: button.selected || button.accent
                    ? SettingsPalette.primaryContainerText
                    : SettingsPalette.layer1Text
                font.family: Appearance.iconFontFamily
                font.pixelSize: Appearance.px(17)
            }

            AppText {
                visible: !button.iconOnly
                text: button.text
                color: SettingsPalette.primaryContainerText
                font.pixelSize: Appearance.smallFontSize
            }
        }

        background: Rectangle {
            radius: Appearance.fieldRadius
            color: button.down || button.hovered
                ? SettingsPalette.layer1Active
                : button.selected || button.accent
                    ? SettingsPalette.primaryContainer : SettingsPalette.layer1
            border.width: button.activeFocus ? 1 : 0
            border.color: SettingsPalette.primary
        }

        StyledToolTip {
            visible: button.iconOnly && button.hovered
            text: button.text
            useBarPalette: SettingsPalette.glassMode
        }
    }

    GridLayout {
        id: editorLayout

        width: Math.min(root.width, Appearance.px(340) + (root.sideBySide
            ? columnSpacing + actionButtons.implicitWidth : 0))
        columns: root.sideBySide ? 2 : 1
        columnSpacing: Appearance.spacingMedium
        rowSpacing: Appearance.spacingSmall

        ColumnLayout {
            Layout.alignment: Qt.AlignTop | Qt.AlignLeft
            Layout.fillWidth: true
            Layout.maximumWidth: Appearance.px(340)
            spacing: Appearance.px(4)

            Canvas {
                id: chart

                Layout.fillWidth: true
                Layout.preferredHeight: width
                antialiasing: true

                readonly property real inset: Appearance.px(14)
                readonly property real plotSize: Math.max(1, width - 2 * inset)
                readonly property var coordinates: root.draftCurve ?? root.curve
                // Fit overshooting control points without moving the plot during a drag.
                readonly property real minY: pointer.pressed && pointer.pointIndex >= 0
                    ? pointer.dragMinY : Math.min(0, root.curve[1], root.curve[3])
                readonly property real maxY: pointer.pressed && pointer.pointIndex >= 0
                    ? pointer.dragMaxY : Math.max(1, root.curve[1], root.curve[3])
                readonly property real progress: root.playhead
                readonly property color surface: SettingsPalette.glassMode
                    ? SettingsPalette.window : Theme.palette.m3surfaceContainerLowest
                readonly property color axis: SettingsPalette.subtext
                readonly property color stroke: SettingsPalette.primary
                readonly property color handle: SettingsPalette.glassMode
                    ? SettingsPalette.secondaryContainerText : Theme.palette.m3secondary
                readonly property color marker: Appearance.barTertiary

                onCoordinatesChanged: requestPaint()
                onMinYChanged: requestPaint()
                onMaxYChanged: requestPaint()
                onProgressChanged: requestPaint()
                onSurfaceChanged: requestPaint()
                onAxisChanged: requestPaint()
                onStrokeChanged: requestPaint()
                onHandleChanged: requestPaint()
                onMarkerChanged: requestPaint()
                onPlotSizeChanged: requestPaint()

                function plotPoint(x, y) {
                    return Qt.point(inset + x * plotSize,
                        inset + (maxY - y) * plotSize / (maxY - minY));
                }

                function controlPoint(index) {
                    return plotPoint(coordinates[index], Math.max(minY,
                        Math.min(maxY, coordinates[index + 1])));
                }

                function mix(a, b, t) {
                    return Qt.point(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
                }

                // The preview clock advances in X. Find the Bézier parameter for that X.
                function parameterAt(x) {
                    if (x === 0 || x === 1)
                        return x;
                    let low = 0;
                    let high = 1;
                    for (let i = 0; i < 18; ++i) {
                        const t = (low + high) / 2;
                        const u = 1 - t;
                        const position = 3 * u * u * t * coordinates[0]
                            + 3 * u * t * t * coordinates[2] + t * t * t;
                        if (position < x)
                            low = t;
                        else
                            high = t;
                    }
                    return (low + high) / 2;
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.clearRect(0, 0, width, height);
                    const start = plotPoint(0, 0);
                    const end = plotPoint(1, 1);
                    const first = plotPoint(coordinates[0], coordinates[1]);
                    const second = plotPoint(coordinates[2], coordinates[3]);

                    ctx.fillStyle = surface;
                    ctx.fillRect(inset, inset, plotSize, plotSize);
                    ctx.strokeStyle = axis;
                    ctx.lineWidth = Appearance.px(1.4);
                    ctx.strokeRect(inset, inset, plotSize, plotSize);

                    ctx.strokeStyle = Appearance.withAlpha(axis, 0.35);
                    ctx.beginPath();
                    ctx.moveTo(inset, start.y);
                    ctx.lineTo(end.x, start.y);
                    ctx.moveTo(inset, end.y);
                    ctx.lineTo(end.x, end.y);
                    ctx.stroke();

                    const handle1 = controlPoint(0);
                    const handle2 = controlPoint(2);
                    ctx.strokeStyle = Appearance.withAlpha(handle, 0.72);
                    ctx.setLineDash([Appearance.px(5), Appearance.px(5)]);
                    ctx.beginPath();
                    ctx.moveTo(start.x, start.y);
                    ctx.lineTo(handle1.x, handle1.y);
                    ctx.moveTo(end.x, end.y);
                    ctx.lineTo(handle2.x, handle2.y);
                    ctx.stroke();
                    ctx.setLineDash([]);

                    ctx.save();
                    ctx.beginPath();
                    ctx.rect(inset - 2, inset - 2, plotSize + 4, plotSize + 4);
                    ctx.clip();
                    ctx.strokeStyle = stroke;
                    ctx.lineCap = "round";
                    ctx.lineWidth = Appearance.px(3.4);
                    ctx.beginPath();
                    ctx.moveTo(start.x, start.y);
                    ctx.bezierCurveTo(first.x, first.y, second.x, second.y, end.x, end.y);
                    ctx.stroke();

                    // Split the curve at the playhead to paint the completed portion.
                    const t = parameterAt(progress);
                    const a = mix(start, first, t);
                    const b = mix(first, second, t);
                    const c = mix(second, end, t);
                    const d = mix(a, b, t);
                    const dot = mix(d, mix(b, c, t), t);
                    if (progress > 0) {
                        ctx.strokeStyle = marker;
                        ctx.beginPath();
                        ctx.moveTo(start.x, start.y);
                        ctx.bezierCurveTo(a.x, a.y, d.x, d.y, dot.x, dot.y);
                        ctx.stroke();
                    }
                    ctx.restore();

                    for (const index of [0, 2]) {
                        const point = controlPoint(index);
                        const active = pointer.pointIndex === index;
                        const size = Appearance.px(active ? 15 : 13);
                        ctx.fillStyle = surface;
                        ctx.strokeStyle = active ? marker : handle;
                        ctx.lineWidth = Appearance.px(2);
                        ctx.fillRect(point.x - size / 2, point.y - size / 2, size, size);
                        ctx.strokeRect(point.x - size / 2, point.y - size / 2, size, size);
                    }

                    ctx.fillStyle = marker;
                    ctx.beginPath();
                    ctx.arc(dot.x, Math.max(inset, Math.min(dot.y, inset + plotSize)),
                        Appearance.px(8), 0, 2 * Math.PI);
                    ctx.fill();
                }

                MouseArea {
                    id: pointer

                    anchors.fill: parent
                    preventStealing: true
                    hoverEnabled: true
                    cursorShape: pointIndex >= 0 ? Qt.ClosedHandCursor
                        : hitTest(mouseX, mouseY) >= 0 ? Qt.OpenHandCursor : Qt.ArrowCursor

                    property int pointIndex: -1
                    property real dragMinY: 0
                    property real dragMaxY: 1
                    property point origin
                    property point startPosition

                    function hitTest(x, y) {
                        const first = chart.controlPoint(0);
                        const second = chart.controlPoint(2);
                        const d1 = Math.hypot(first.x - x, first.y - y);
                        const d2 = Math.hypot(second.x - x, second.y - y);
                        if (Math.min(d1, d2) > Appearance.px(16))
                            return -1;
                        return d1 <= d2 ? 0 : 2;
                    }

                    onPressed: mouse => {
                        const index = hitTest(mouse.x, mouse.y);
                        if (index < 0) {
                            mouse.accepted = false;
                            return;
                        }
                        root.forceActiveFocus();
                        dragMinY = chart.minY;
                        dragMaxY = chart.maxY;
                        origin = Qt.point(root.curve[index], root.curve[index + 1]);
                        startPosition = Qt.point(mouse.x, mouse.y);
                        pointIndex = index;
                        chart.requestPaint();
                    }

                    onPositionChanged: mouse => {
                        if (pointIndex < 0)
                            return;
                        const next = root.curve.slice(0, 4);
                        root.setCoordinate(next, pointIndex, origin.x
                            + (mouse.x - startPosition.x) / chart.plotSize);
                        root.setCoordinate(next, pointIndex + 1, origin.y
                            - (mouse.y - startPosition.y) / chart.plotSize * (dragMaxY - dragMinY));
                        root.draftCurve = next;
                    }

                    onReleased: {
                        if (root.draftCurve)
                            root.curveEdited(root.draftCurve);
                        root.draftCurve = null;
                        pointIndex = -1;
                        chart.requestPaint();
                    }

                    onCanceled: {
                        root.draftCurve = null;
                        pointIndex = -1;
                        chart.requestPaint();
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Appearance.px(4)

                Repeater {
                    id: coordinateFields
                    model: ["X₁", "Y₁", "X₂", "Y₂"]

                    delegate: Controls.TextField {
                        id: input
                        required property int index
                        required property string modelData
                        property string draft: ""
                        readonly property string displayValue:
                            Number(chart.coordinates[index]).toFixed(2)

                        Accessible.name: modelData
                        Layout.preferredWidth: Appearance.px(45)
                        Layout.preferredHeight: Appearance.px(28)
                        horizontalAlignment: TextInput.AlignHCenter
                        padding: Appearance.px(2)
                        color: activeFocus || hovered ? SettingsPalette.layer1Text
                            : SettingsPalette.subtext
                        selectedTextColor: SettingsPalette.primaryText
                        selectionColor: SettingsPalette.primary
                        font.family: Appearance.monospaceFontFamily
                        font.pixelSize: Appearance.smallFontSize
                        selectByMouse: true
                        inputMethodHints: Qt.ImhFormattedNumbersOnly

                        Binding on text {
                            value: input.displayValue
                            when: !input.activeFocus
                            restoreMode: Binding.RestoreNone
                        }

                        background: Rectangle {
                            radius: Appearance.fieldRadius
                            color: input.activeFocus ? SettingsPalette.layer1 : "transparent"
                            border.width: input.activeFocus ? 1 : 0
                            border.color: SettingsPalette.primary
                        }

                        onTextEdited: draft = text
                        onEditingFinished: {
                            const value = draft.trim().replace(",", ".");
                            if (/^[+-]?(\d+(\.\d*)?|\.\d+)$/.test(value)
                                    && Number.isFinite(Number(value))) {
                                const next = root.curve.slice(0, 4);
                                root.setCoordinate(next, index, Number(value));
                                root.curveEdited(next);
                            }
                            draft = "";
                            text = displayValue;
                        }

                        Keys.onEscapePressed: {
                            draft = "";
                            root.forceActiveFocus();
                        }
                    }
                }

                EditorButton {
                    text: I18n.tr("bezierCopy")
                    glyph: "󰆏"
                    implicitWidth: Appearance.px(30)
                    implicitHeight: Appearance.px(28)
                    background: Rectangle {
                        radius: Appearance.fieldRadius
                        color: parent.hovered || parent.activeFocus
                            ? SettingsPalette.layer1Active : "transparent"
                    }
                    onClicked: ResourceService.copyText(root.curve.slice(0, 4).join(", "))
                }
            }
        }

        ColumnLayout {
            id: actionButtons

            Layout.alignment: Qt.AlignTop | Qt.AlignLeft
            Layout.topMargin: root.sideBySide ? chart.inset : 0
            spacing: Appearance.spacingSmall

            RowLayout {
                spacing: Appearance.px(2)

                EditorButton {
                    text: I18n.tr(playback.running ? "bezierPause" : "bezierPlay")
                    glyph: playback.running ? "󰏤" : "󰐊"
                    selected: playback.running
                    onClicked: root.play(false)
                }
                EditorButton {
                    text: I18n.tr("bezierReverse")
                    glyph: "󰄽"
                    onClicked: root.play(true)
                }
                EditorButton {
                    text: I18n.tr("bezierFlip")
                    glyph: "󰓢"
                    enabled: root.canFlip
                    onClicked: root.curveEdited([
                        1 - root.curve[2], 1 - root.curve[3],
                        1 - root.curve[0], 1 - root.curve[1]
                    ])
                }
            }

            EditorButton {
                text: I18n.tr("bezierEdit")
                glyph: "󰏫"
                iconOnly: false
                accent: true
                onClicked: {
                    const first = coordinateFields.itemAt(0);
                    first.forceActiveFocus();
                    first.selectAll();
                }
            }
        }
    }
}
