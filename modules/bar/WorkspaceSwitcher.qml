pragma ComponentBehavior: Bound

import QtQuick
import qs.common
import qs.services

Item {
    id: root

    property bool verticalPresentation: false
    property string outputName: ""
    property Item activeItem: null
    property Item hoverItem: null
    property Item pressedItem: null
    property bool wheelLocked: false
    property Item draggedItem: null
    property int dragSourcePosition: -1
    property int dragTargetPosition: -1
    property real dragOffset: 0
    property int dragSourceWorkspaceIndex: -1
    property int dragTargetWorkspaceIndex: -1
    readonly property real padding: Appearance.px(5)
    readonly property string indicatorStyle:
        ShellSettings.workspaceIndicatorStyle
    readonly property bool dotIndicator: indicatorStyle === "dots"
    readonly property real delegateWidth: dotIndicator
        ? Appearance.px(24) : Appearance.px(26)
    readonly property real activeIndicatorWidth:
        indicatorStyle === "circle" ? Appearance.px(24)
        : Appearance.px(20)
    readonly property real activeIndicatorHeight:
        indicatorStyle === "circle" ? Appearance.px(24)
        : Appearance.px(9)
    readonly property color numberColor: Appearance.withAlpha(Appearance.barOnPrimary, 1)
    readonly property real numberLuminance: Theme.relativeLuminance(numberColor)
    readonly property bool darkNumbers: numberLuminance < 0.179
    readonly property color circleColor: Appearance.withAlpha(Appearance.barPrimary, 1)
    readonly property color black: "#000000"
    readonly property color white: "#ffffff"
    readonly property color circleContrastLimit: contrastingCircle(darkNumbers
        ? Appearance.mix(circleColor, black, 0.24) : Appearance.mix(circleColor, white, 0.13))
    readonly property color activeCircle: darkNumbers
        ? circleContrastLimit : Appearance.mix(circleContrastLimit, black, 0.25)
    readonly property color raisedCircle: darkNumbers
        ? Appearance.mix(circleContrastLimit, white, 0.34) : circleContrastLimit
    readonly property color idleNumberColor: Appearance.withAlpha(
        Appearance.mix(Appearance.barLayer0Text, Appearance.barSubtext,
            Theme.darkMode && !ShellSettings.barFrostedGlass ? 0.13 : 0.42),
        ShellSettings.barFrostedGlass ? 0.94 : 1)

    implicitWidth: workspaceRow.implicitWidth + padding * 2
    implicitHeight: Appearance.barHeight

    function contrastingCircle(color) {
        // Keep the same number color as the resource icons, including while
        // the wallpaper palette is changing.
        const text = numberLuminance + 0.05;
        const minimum = 4.6;
        const limit = darkNumbers ? minimum * text : text / minimum;
        const luminance = Theme.relativeLuminance(color) + 0.05;
        if (darkNumbers ? luminance >= limit : luminance <= limit)
            return color;

        const endpoint = darkNumbers ? white : black;
        let low = 0;
        let high = 1;
        for (let i = 0; i < 10; ++i) {
            const blend = (low + high) / 2;
            const candidate = Theme.relativeLuminance(Appearance.mix(color, endpoint, blend)) + 0.05;
            if (darkNumbers ? candidate >= limit : candidate <= limit)
                high = blend;
            else
                low = blend;
        }
        return Appearance.mix(color, endpoint, high);
    }

    function refreshActiveItem() {
        for (let index = 0; index < workspaceRepeater.count; ++index) {
            const item = workspaceRepeater.itemAt(index);
            if (item?.onThisOutput && item.workspaceActive) {
                activeItem = item;
                return;
            }
        }
        // Niri can deliver the old and new workspace role updates separately.
        // Keep the previous item for that event-loop turn instead of flashing.
    }

    function beginHover(item) {
        hoverClear.stop();
        hoverItem = item;
    }

    function endHover(item) {
        if (hoverItem === item)
            hoverClear.restart();
    }

    function visibleWorkspaceItems() {
        const items = [];
        for (let index = 0; index < workspaceRepeater.count; ++index) {
            const item = workspaceRepeater.itemAt(index);
            if (item?.onThisOutput && item.shouldShow)
                items.push(item);
        }
        return items;
    }

    function startWorkspaceDrag(item): void {
        const items = visibleWorkspaceItems();
        const position = items.indexOf(item);
        if (position < 0)
            return;

        hoverClear.stop();
        hoverItem = null;
        draggedItem = item;
        dragSourcePosition = position;
        dragTargetPosition = position;
        dragOffset = 0;
        dragSourceWorkspaceIndex = Number(item.model.index);
        dragTargetWorkspaceIndex = dragSourceWorkspaceIndex;
    }

    function updateWorkspaceDrag(item, translationX): void {
        if (draggedItem !== item)
            return;

        const items = visibleWorkspaceItems();
        if (items.length === 0)
            return;

        const first = items[0];
        const last = items[items.length - 1];
        const minimumOffset = first.x - item.x;
        const maximumOffset = last.x - item.x;
        dragOffset = Math.max(minimumOffset,
            Math.min(maximumOffset, Number(translationX)));

        const draggedCenter = item.x + item.width / 2 + dragOffset;
        let closestPosition = 0;
        let closestDistance = Number.POSITIVE_INFINITY;

        for (let position = 0; position < items.length; ++position) {
            const candidate = items[position];
            const candidateCenter = candidate.x + candidate.width / 2;
            const distance = Math.abs(draggedCenter - candidateCenter);
            if (distance < closestDistance) {
                closestDistance = distance;
                closestPosition = position;
            }
        }

        dragTargetPosition = closestPosition;
        dragTargetWorkspaceIndex = Number(
            items[closestPosition].model.index);
    }

    function workspaceDragShift(item): real {
        if (!draggedItem || item === draggedItem)
            return 0;

        const items = visibleWorkspaceItems();
        const position = items.indexOf(item);
        if (position < 0)
            return 0;

        if (dragTargetPosition > dragSourcePosition
                && position > dragSourcePosition
                && position <= dragTargetPosition) {
            return -draggedItem.width;
        }

        if (dragTargetPosition < dragSourcePosition
                && position >= dragTargetPosition
                && position < dragSourcePosition) {
            return draggedItem.width;
        }

        return 0;
    }

    function finishWorkspaceDrag(item): void {
        if (draggedItem !== item)
            return;

        const workspaceId = Number(item.model.id);
        const sourceIndex = dragSourceWorkspaceIndex;
        const targetIndex = dragTargetWorkspaceIndex;

        draggedItem = null;
        dragSourcePosition = -1;
        dragTargetPosition = -1;
        dragOffset = 0;
        dragSourceWorkspaceIndex = -1;
        dragTargetWorkspaceIndex = -1;

        if (sourceIndex > 0 && targetIndex > 0
                && sourceIndex !== targetIndex) {
            NiriService.moveWorkspaceToIndex(workspaceId, targetIndex);
            postDragRefresh.restart();
        }
    }

    function switchRelative(direction) {
        if (wheelLocked || direction === 0)
            return;

        const outputWorkspaces = [];
        let activeIndex = -1;
        for (let index = 0; index < workspaceRepeater.count; ++index) {
            const item = workspaceRepeater.itemAt(index);
            if (!item?.onThisOutput)
                continue;

            if (item.workspaceActive)
                activeIndex = outputWorkspaces.length;
            outputWorkspaces.push(item);
        }

        const nextIndex = activeIndex + direction;
        if (activeIndex < 0 || nextIndex < 0
                || nextIndex >= outputWorkspaces.length)
            return;

        wheelLocked = true;
        wheelUnlock.restart();
        NiriService.focusWorkspaceById(
            outputWorkspaces[nextIndex].model.id);
    }

    onOutputNameChanged: activeRefresh.restart()

    Timer {
        id: activeRefresh

        interval: 0
        onTriggered: root.refreshActiveItem()
    }

    Timer {
        id: hoverClear

        interval: 0
        onTriggered: root.hoverItem = null
    }

    Timer {
        id: wheelUnlock

        interval: 120
        onTriggered: root.wheelLocked = false
    }

    Timer {
        id: postDragRefresh

        interval: Math.max(120, Appearance.spatialDuration + 34)
        onTriggered: root.refreshActiveItem()
    }

    Connections {
        target: NiriService.workspaces
        ignoreUnknownSignals: true

        function onRowsMoved() {
            activeRefresh.restart();
            postDragRefresh.restart();
        }

        function onRowsInserted() {
            activeRefresh.restart();
        }

        function onModelReset() {
            activeRefresh.restart();
            postDragRefresh.restart();
        }

        function onLayoutChanged() {
            activeRefresh.restart();
            postDragRefresh.restart();
        }
    }

    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const delta = event.angleDelta.y !== 0
                ? event.angleDelta.y : event.pixelDelta.y;
            if (delta === 0)
                return;

            root.switchRelative(delta > 0 ? -1 : 1);
            event.accepted = true;
        }
    }

    TapHandler {
        id: overviewTap

        acceptedButtons: Qt.RightButton
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: NiriService.toggleOverview()
    }

    Rectangle {
        anchors {
            fill: parent
            topMargin: Appearance.spacingTiny
            bottomMargin: Appearance.spacingTiny
        }
        radius: height / 2
        color: Appearance.barLayer1
    }

    Item {
        id: content

        anchors {
            fill: parent
            margins: root.padding
        }

        Rectangle {
            id: activeIndicator

            z: 0
            // Keep the active pill visible when another workspace is being
            // dragged across it. Only the active workspace itself uses the
            // delegate's drag appearance while it is picked up.
            visible: root.activeItem !== null && root.activeItem.visible
                && root.activeItem.workspaceActive
                && root.draggedItem !== root.activeItem
            x: root.activeItem
                ? workspaceRow.x + root.activeItem.x
                    + root.activeItem.dragShift
                    + (root.activeItem.width - width) / 2
                : 0
            anchors.verticalCenter: parent.verticalCenter
            // anchors.verticalCenterOffset: root.dotIndicator
            //     ? Appearance.px(1) : 0
            width: root.activeIndicatorWidth
            height: root.activeIndicatorHeight
            radius: Appearance.fullRadius
            color: root.indicatorStyle === "circle"
                ? root.activeCircle : Appearance.barPrimary

            Behavior on x {
                NumberAnimation {
                    duration: root.draggedItem !== null
                        ? Appearance.fastDuration
                        : Appearance.spatialDuration
                    easing.type: root.draggedItem !== null
                        ? Easing.OutCubic : Easing.BezierSpline
                    easing.bezierCurve: Appearance.spatialCurve
                }
            }

            Behavior on width {
                NumberAnimation {
                    duration: Appearance.fastDuration
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on height {
                NumberAnimation {
                    duration: Appearance.fastDuration
                    easing.type: Easing.OutCubic
                }
            }
        }

        Rectangle {
            id: hoverIndicator

            z: 0.5
            visible: root.dotIndicator && root.draggedItem === null
                && root.hoverItem !== null && root.hoverItem.visible
            x: root.hoverItem
                ? workspaceRow.x + root.hoverItem.x
                    + (root.hoverItem.width - width) / 2
                : 0
            anchors.verticalCenter: parent.verticalCenter
            width: Appearance.px(22)
            height: Appearance.px(18)
            radius: Appearance.fullRadius
            color: root.hoverItem?.selected
                ? Appearance.withAlpha(Appearance.barLayer0Text, 0.08)
                : Appearance.barLayer1Hover
        }

        Row {
            id: workspaceRow

            z: 1
            anchors.centerIn: parent
            spacing: 0

            Repeater {
                id: workspaceRepeater

                model: NiriService.workspaces
                onCountChanged: activeRefresh.restart()

                delegate: Item {
                    id: workspaceDelegate

                    required property var model
                    readonly property bool onThisOutput:
                        model.output === root.outputName
                    readonly property bool workspaceActive: model.isActive
                    readonly property bool workspaceEmpty:
                        Number(model.activeWindowId) === 0
                    readonly property bool shouldShow: onThisOutput
                        && (ShellSettings.showEmptyWorkspaces
                            || !workspaceEmpty || workspaceActive)
                    readonly property bool selected: workspaceActive
                    readonly property bool beingDragged:
                        root.draggedItem === workspaceDelegate
                    readonly property real dragShift:
                        root.workspaceDragShift(workspaceDelegate)

                    visible: shouldShow
                    width: shouldShow ? root.delegateWidth : 0
                    height: shouldShow ? Appearance.px(26) : 0
                    z: beingDragged ? 3 : 1
                    scale: beingDragged ? 1.13 : 1
                    opacity: beingDragged && root.dotIndicator ? 0.92 : 1

                    transform: Translate {
                        x: workspaceDelegate.beingDragged
                            ? root.dragOffset : workspaceDelegate.dragShift

                        Behavior on x {
                            enabled: !workspaceDelegate.beingDragged
                            NumberAnimation {
                                duration: Appearance.fastDuration
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Appearance.fastDuration
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Appearance.fastDuration
                        }
                    }

                    onWorkspaceActiveChanged: activeRefresh.restart()
                    onOnThisOutputChanged: activeRefresh.restart()
                    onShouldShowChanged: activeRefresh.restart()
                    Component.onCompleted: activeRefresh.restart()
                    Component.onDestruction: {
                        if (root.pressedItem === workspaceDelegate)
                            root.pressedItem = null;
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: root.indicatorStyle === "circle"
                            ? root.activeIndicatorWidth : Appearance.px(20)
                        height: root.indicatorStyle === "circle"
                            ? root.activeIndicatorHeight : Appearance.px(20)
                        radius: Appearance.fullRadius
                        color: workspaceDelegate.beingDragged
                            ? (root.dotIndicator ? Appearance.barPrimaryContainer : root.raisedCircle)
                            : "transparent"
                        border.width: root.indicatorStyle === "circle"
                                && workspaceDelegate.model.isUrgent ? 1 : 0
                        border.color: Appearance.barTertiary
                    }

                    Rectangle {
                        // If Niri resets/replaces model rows during a reorder,
                        // draw the active state from the delegate's own role
                        // until activeRefresh resolves the global indicator to
                        // this new item. It occupies the exact same geometry,
                        // so the handoff is invisible.
                        anchors.centerIn: parent
                        visible: workspaceDelegate.workspaceActive
                            && !workspaceDelegate.beingDragged
                            && (!activeIndicator.visible
                                || root.activeItem !== workspaceDelegate)
                        width: root.activeIndicatorWidth
                        height: root.activeIndicatorHeight
                        radius: Appearance.fullRadius
                        color: root.indicatorStyle === "circle"
                            ? root.activeCircle
                            : Appearance.barPrimary
                    }

                    Rectangle {
                        id: compactMarker

                        visible: root.dotIndicator
                        anchors.centerIn: parent
                        width: Appearance.px(8)
                        height: Appearance.px(8)
                        radius: Appearance.fullRadius
                        color: workspaceDelegate.model.isUrgent
                            ? Appearance.barTertiary
                            : workspaceDelegate.selected
                                    && !workspaceDelegate.beingDragged
                                ? "transparent"
                                    : workspaceDelegate.beingDragged
                                        ? Appearance.barPrimaryContainerText
                                        : Appearance.barSubtext

                        Behavior on color {
                            ColorAnimation {
                                duration: Appearance.fastDuration
                            }
                        }
                    }

                    AppText {
                        anchors.centerIn: parent
                        visible: !root.dotIndicator
                        rotation: root.verticalPresentation ? -90 : 0
                        width: root.activeIndicatorWidth - Appearance.px(2)
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: model.name || model.index
                        color: workspaceDelegate.selected || workspaceDelegate.beingDragged
                            ? root.numberColor
                            : root.draggedItem === null && root.hoverItem === workspaceDelegate
                                ? root.circleColor
                                : (model.isUrgent ? Appearance.barTertiary : root.idleNumberColor)
                        font {
                            family: Appearance.fontFamily
                            pixelSize: Appearance.fontSize + Appearance.px(1)
                            weight: Font.Bold
                        }
                    }

                    HoverHandler {
                        id: workspaceHover

                        enabled: workspaceDelegate.onThisOutput
                        cursorShape: workspaceDelegate.beingDragged
                            ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        onHoveredChanged: {
                            if (hovered)
                                root.beginHover(workspaceDelegate);
                            else
                                root.endHover(workspaceDelegate);
                        }
                    }

                    TapHandler {
                        id: workspaceTap

                        enabled: workspaceDelegate.onThisOutput
                        acceptedButtons: Qt.LeftButton
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onPressedChanged: {
                            if (pressed) {
                                root.pressedItem = workspaceDelegate;
                            } else if (root.pressedItem
                                    === workspaceDelegate) {
                                root.pressedItem = null;
                            }
                        }
                        onTapped: {
                            NiriService.focusWorkspaceById(
                                workspaceDelegate.model.id);
                        }
                    }

                    DragHandler {
                        id: workspaceDrag

                        enabled: workspaceDelegate.onThisOutput
                        target: null
                        acceptedButtons: Qt.LeftButton
                        xAxis.enabled: true
                        yAxis.enabled: false
                        dragThreshold: Appearance.px(4)

                        onActiveChanged: {
                            if (active) {
                                root.startWorkspaceDrag(workspaceDelegate);
                                root.updateWorkspaceDrag(
                                    workspaceDelegate,
                                    activeTranslation.x);
                            } else {
                                root.finishWorkspaceDrag(workspaceDelegate);
                            }
                        }

                        onActiveTranslationChanged:
                            root.updateWorkspaceDrag(
                                workspaceDelegate,
                                activeTranslation.x)
                    }
                }
            }
        }
    }
}
