pragma ComponentBehavior: Bound

import QtQuick
import qs.common
import qs.services

Item {
    id: root

    property bool verticalPresentation: false
    property string outputName: ""
    property Item activeItem: null
    property real activeWorkspaceId: -1
    property bool dropping: false
    readonly property var recentIds: (NiriService.workspaceHistory[outputName] ?? []).slice(0, 3)
    property Item hoverItem: null
    property Item pressedItem: null
    property bool wheelLocked: false
    property Item draggedItem: null
    property real dragSourceId: -1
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
    readonly property color activeColor: Appearance.barPrimary
    readonly property color numberColor: contrastingInk(activeColor, Appearance.barOnPrimary)
    readonly property color raisedCircle: ShellSettings.barFrostedGlass
        ? "#ffffff" : Theme.palette.m3primaryFixed
    readonly property color raisedNumberColor: ShellSettings.barFrostedGlass
        ? Appearance.barOnPrimary : contrastingInk(raisedCircle, Theme.palette.m3onPrimaryFixed)
    readonly property color idleNumberColor: Appearance.withAlpha(
        Appearance.mix(Appearance.barLayer0Text, Appearance.barSubtext,
            Theme.darkMode && !ShellSettings.barFrostedGlass ? 0.13 : 0.42),
        ShellSettings.barFrostedGlass ? 0.94 : 1)

    readonly property color emptyNumberColor: Appearance.withAlpha(Appearance.barLayer0Text,
        ShellSettings.barFrostedGlass ? 0.52 : 0.48)

    // Keep the fade on the workspace ID, even when the visible slots move.
    readonly property var visibleSlots: {
        const slots = [];
        for (const item of visibleWorkspaceItems()) {
            if (item !== draggedItem)
                slots[Math.round((item.x + item.dragShift) / delegateWidth)] = item;
        }
        return slots;
    }

    implicitWidth: workspaceRow.implicitWidth + padding * 2
    implicitHeight: Appearance.barHeight

    function contrastingInk(background, foreground) {
        // During a palette transition, adjust only the number, never the accent.
        const bg = Theme.relativeLuminance(background) + 0.05;
        const fg = Theme.relativeLuminance(foreground) + 0.05;
        if (Math.max(bg, fg) / Math.min(bg, fg) >= 4.5)
            return foreground;
        return bg / 0.05 > 1.05 / bg ? "#000000" : "#ffffff";
    }

    function refreshActiveItem() {
        workspaceRow.forceLayout();
        // Retain the drag preview until the model takes over the new order.
        const dropped = dropping && (!draggedItem || !postDragRefresh.running
            || visibleWorkspaceItems().indexOf(draggedItem) !== dragSourcePosition
            || draggedItem.workspaceId !== dragSourceId
            || Number(draggedItem.model.index) !== dragSourceWorkspaceIndex);
        if (dropped)
            clearWorkspaceDrag();
        for (let index = 0; index < workspaceRepeater.count; ++index) {
            const item = workspaceRepeater.itemAt(index);
            if (item?.onThisOutput && item.workspaceActive) {
                const switched = item.workspaceId !== activeWorkspaceId;
                activeItem = item;
                activeWorkspaceId = item.workspaceId;
                const center = item.x + item.width / 2 + item.dragShift;
                // Repeated layout events must not interrupt a real switch.
                if (dropped || switched || center !== activeIndicator.destination)
                    activeIndicator.moveTo(center, !dropped && (switched || draggedItem !== null));
                return;
            }
        }
        // Keep the last geometry across a gap between Niri role updates.
        if (workspaceRow.implicitWidth === 0) {
            activeItem = null;
            activeIndicator.positioned = false;
        }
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
        if (dropping)
            return;
        const items = visibleWorkspaceItems();
        const position = items.indexOf(item);
        if (position < 0)
            return;

        hoverClear.stop();
        hoverItem = null;
        draggedItem = item;
        dragSourceId = item.workspaceId;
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

        if (dragSourceWorkspaceIndex > 0 && dragTargetWorkspaceIndex > 0
                && dragSourceWorkspaceIndex !== dragTargetWorkspaceIndex) {
            dropping = true;
            postDragRefresh.restart();
            const result = NiriService.moveWorkspaceToIndex(item.workspaceId, dragTargetWorkspaceIndex);
            if (result.ok) {
                activeRefresh.restart();
                return;
            }
            dropping = false;
        }
        clearWorkspaceDrag();
    }

    function clearWorkspaceDrag(): void {
        draggedItem = null;
        dragSourceId = -1;
        dragSourcePosition = -1;
        dragTargetPosition = -1;
        dragOffset = 0;
        dragSourceWorkspaceIndex = -1;
        dragTargetWorkspaceIndex = -1;
        dropping = false;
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

    onOutputNameChanged: {
        activeWorkspaceId = -1;
        activeIndicator.positioned = false;
        activeRefresh.restart();
    }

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

        Repeater {
            model: root.visibleSlots.length
            delegate: Item {
                id: segment

                required property int index
                readonly property real leftJoin: root.visibleSlots[index - 1]?.highlight ?? 0
                readonly property real rightJoin: root.visibleSlots[index + 1]?.highlight ?? 0

                x: workspaceRow.x + index * root.delegateWidth
                width: root.delegateWidth
                height: Appearance.px(root.dotIndicator ? 18 : 26)
                anchors.verticalCenter: parent.verticalCenter
                opacity: (root.visibleSlots[index]?.highlight ?? 0)
                    * (ShellSettings.barFrostedGlass ? 1 : 0.6)
                visible: opacity > 0
                clip: true

                // Extend the ends into adjacent cells, clipping each cell once
                // so translucent backgrounds never overlap at the joins.
                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: -radius * segment.leftJoin
                    anchors.rightMargin: -radius * segment.rightJoin
                    radius: height / 2
                    color: Appearance.barSecondaryContainer
                }
            }
        }

        WorkspaceIndicator {
            id: activeIndicator

            anchors.verticalCenter: parent.verticalCenter
            x: workspaceRow.x + leftEdge - margin
            // An opaque dot hover must not cover the travelling marker.
            z: 0.75
            visible: positioned && (!dragging || root.draggedItem !== root.activeItem)
            markerWidth: root.activeIndicatorWidth
            markerHeight: root.activeIndicatorHeight
            fill: root.activeColor
            dragging: root.draggedItem !== null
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
            color: root.hoverItem === root.activeItem
                ? Appearance.withAlpha(Appearance.barLayer0Text, 0.08)
                : Appearance.barLayer1Hover
            Behavior on color {
                enabled: hoverIndicator.visible
                ColorAnimation { duration: Appearance.fastDuration }
            }
        }

        Row {
            id: workspaceRow

            z: 1
            anchors.centerIn: parent
            spacing: 0
            onPositioningComplete: activeRefresh.restart()

            Repeater {
                id: workspaceRepeater

                model: NiriService.workspaces
                onCountChanged: activeRefresh.restart()

                delegate: Item {
                    id: workspaceDelegate

                    required property var model
                    readonly property bool onThisOutput:
                        model.output === root.outputName
                    readonly property real workspaceId: Number(model.id)
                    readonly property bool recent: root.recentIds.includes(workspaceId)
                    property real highlight: recent ? 1 : 0
                    Behavior on highlight {
                        enabled: targetValue === 0 && !root.draggedItem && !root.dropping
                        NumberAnimation {
                            duration: Appearance.fastDuration
                            easing.type: Easing.InOutQuad
                        }
                    }
                    readonly property bool workspaceActive: model.isActive
                    readonly property bool workspaceEmpty:
                        Number(model.activeWindowId) === 0
                    readonly property bool shouldShow: onThisOutput
                        && (ShellSettings.showEmptyWorkspaces
                            || !workspaceEmpty || workspaceActive)
                    readonly property bool beingDragged:
                        root.draggedItem === workspaceDelegate
                    readonly property real dragShift:
                        root.workspaceDragShift(workspaceDelegate)

                    // Follow the actual marker across interrupted switches and
                    // drag shifts, independently of when the model changes roles.
                    readonly property real markerInset: {
                        if (!activeIndicator.visible || beingDragged || !shouldShow)
                            return -width;
                        const center = x + width / 2 + shift.x;
                        return Math.min(center - activeIndicator.leftEdge,
                            activeIndicator.rightEdge - center);
                    }

                    visible: shouldShow
                    width: shouldShow ? root.delegateWidth : 0
                    height: shouldShow ? Appearance.px(26) : 0
                    z: beingDragged ? 3 : 1
                    scale: beingDragged ? 1.13 : 1
                    opacity: beingDragged && root.dotIndicator ? 0.92 : 1

                    transform: Translate {
                        id: shift
                        x: workspaceDelegate.beingDragged
                            ? root.dragOffset : workspaceDelegate.dragShift

                        Behavior on x {
                            enabled: !workspaceDelegate.beingDragged && !root.dropping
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

                    onDragShiftChanged: {
                        if (root.activeItem === workspaceDelegate)
                            activeRefresh.restart();
                    }
                    onWorkspaceIdChanged: activeRefresh.restart()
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
                        id: compactMarker

                        visible: root.dotIndicator
                        anchors.centerIn: parent
                        width: Appearance.px(8)
                        height: Appearance.px(8)
                        radius: Appearance.fullRadius
                        color: workspaceDelegate.model.isUrgent ? Appearance.barTertiary
                            : workspaceDelegate.beingDragged ? Appearance.barPrimaryContainerText
                            : workspaceDelegate.recent ? Appearance.barSecondaryContainerText
                            : Appearance.barSubtext
                        opacity: !visible || workspaceDelegate.model.isUrgent ? 1
                            : Math.max(0, Math.min(1, -workspaceDelegate.markerInset / width))
                        scale: 0.6 + 0.4 * opacity
                    }

                    BarLabel {
                        id: number
                        anchors.centerIn: parent
                        visible: !root.dotIndicator
                        rotation: root.verticalPresentation ? -90 : 0
                        width: root.activeIndicatorWidth - Appearance.px(2)
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: model.name || model.index
                        color: workspaceDelegate.beingDragged ? root.raisedNumberColor
                            : workspaceDelegate.markerInset >= width / 2 ? root.numberColor
                            : root.draggedItem === null && root.hoverItem === workspaceDelegate
                                ? root.activeColor
                            : model.isUrgent ? Appearance.barTertiary
                            : workspaceDelegate.workspaceEmpty ? root.emptyNumberColor
                            : workspaceDelegate.recent ? Appearance.barSecondaryContainerText
                            : root.idleNumberColor
                        font {
                            family: Appearance.fontFamily
                            pixelSize: Appearance.fontSize + Appearance.px(1)
                            weight: Font.Bold
                        }
                    }

                    // Wipe the foreground along the moving edge. Keep the text
                    // on the native scene graph, including at fractional scales.
                    Item {
                        visible: number.visible && !workspaceDelegate.beingDragged
                            && Math.abs(workspaceDelegate.markerInset) < number.width / 2
                        clip: true
                        x: visible ? activeIndicator.leftEdge - workspaceDelegate.x - shift.x : 0
                        width: visible ? activeIndicator.rightEdge - activeIndicator.leftEdge : 0
                        height: parent.height

                        BarLabel {
                            x: number.x - parent.x
                            y: number.y
                            width: number.width
                            rotation: number.rotation
                            horizontalAlignment: number.horizontalAlignment
                            elide: number.elide
                            text: number.text
                            font: number.font
                            color: root.numberColor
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
