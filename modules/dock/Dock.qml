pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.common.widgets
import qs.services
import "DockMath.js" as DockMath

Scope {
    id: root

    signal launcherRequested(string outputName)

    readonly property string edge: ShellSettings.dockPosition
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property int iconSize: Appearance.px(ShellSettings.dockIconSize)
    readonly property int crossPadding: Appearance.px(9)
    readonly property int mainPadding: Appearance.px(11)
    readonly property int itemSpacing: Appearance.px(10)
    readonly property int separatorGap: Appearance.px(12)
    readonly property int plateSize: iconSize + crossPadding
    readonly property real gap: Math.max(1, iconSize + itemSpacing - plateSize)
    readonly property int capsuleThickness: iconSize + 2 * crossPadding
    readonly property real magnification: ShellSettings.dockMagnificationEnabled
        ? ShellSettings.dockMagnification : 1
    readonly property int iconTextureSize: Math.ceil(iconSize * magnification)
    readonly property int bleed: Appearance.px(2)
    readonly property int innerMargin: (vertical ? Appearance.px(188) : Appearance.px(38))
        + Math.ceil(plateSize * (magnification - 1))
    readonly property int windowThickness: capsuleThickness + innerMargin + bleed
    property DockMenu activeMenu: null

    component DockButton: MouseArea {
        property real magnification: 1

        width: root.plateSize * magnification
        height: width
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
    }

    component DockTip: StyledToolTip {
        id: tip
        required property PanelWindow owner

        width: Math.min(implicitWidth, Appearance.px(174))
        useBarPalette: true
        animationDuration: ShellSettings.dockAnimationDuration
        x: root.vertical ? (root.edge === "left" ? parent.width + gap : -width - gap)
            : fitToEdge(parent.width, width, owner.width, parent.mapToItem(owner.contentItem, 0, 0).x)
        y: root.vertical ? fitToEdge(parent.height, height, owner.height,
            parent.mapToItem(owner.contentItem, 0, 0).y)
            : (root.edge === "top" ? parent.height + gap : -height - gap)
        gap: Appearance.px(6)

        function fitToEdge(anchorSize, size, extent, position) {
            return Math.max(-position, Math.min(extent - size - position,
                Math.round((anchorSize - size) / 2)));
        }

        contentItem: AppText {
            text: tip.text
            color: Appearance.barLayer0Text
            elide: Text.ElideRight
            font {
                family: Appearance.fontFamily
                pixelSize: Appearance.smallFontSize
                weight: Font.Medium
            }
        }

        background: Rectangle {
            radius: Appearance.fieldRadius
            color: ShellSettings.barFrostedGlass
                ? Appearance.withAlpha(Appearance.barGlassBaseColor, 0.94)
                : Appearance.layer3
            border.width: 1
            border.color: Appearance.barOutline
        }
    }

    component DockIcon: DockButton {
        id: icon

        required property string modelData
        required property int index
        required property var dock
        required property Item iconGrid

        readonly property var item: DockService.itemForKey(modelData)
        readonly property int windowCount: item?.windows.length ?? 0
        readonly property bool active: DockMath.isActive(item, DockService.focusedWindowId)
        readonly property bool pinned: item?.pinned ?? false
        readonly property var slot: dock.layout.slots[index]
        readonly property bool beingDragged: dock.draggedIcon === icon
        readonly property double bounceDeadline: DockService.pendingLaunches[modelData] ?? 0
        readonly property bool bounceActive: bounceDeadline > 0
            && dock.visible && dock.acceptsDockInput && !beingDragged
        readonly property int bounceDuration: Math.max(90,
            Math.min(320, ShellSettings.dockAnimationDuration))
        property real launchLift: 0
        readonly property real launchOffset: beingDragged ? 0
            : Math.round(root.iconSize * 0.38) * launchLift * (dock.growsFromStart ? 1 : -1)
        readonly property string iconSource: {
            const entry = item?.entry;
            const appId = item?.windows[0]?.app_id;
            let source = entry?.icon || "application-x-executable";
            // Hidden desktop entries can still supply artwork for running windows.
            if (appId && (entry?.synthetic || entry?.missing))
                source = DesktopEntries.byId(appId)?.icon || source;
            return AppIcons.source(source);
        }
        property bool holdReady: false
        property real pressPosition: 0
        property real grabFraction: 0
        readonly property real mainPosition: beingDragged ? dock.dragVisualPosition
            : (slot?.start ?? 0) + slotOffset
        property real slotOffset: {
            const destination = DockMath.shiftedSlot(index, dock.dragSourceIndex, dock.dragIndex);
            const start = slot?.start ?? 0;
            return (dock.layout.slots[destination]?.start ?? start) - start;
        }
        Behavior on slotOffset {
            enabled: !icon.dock.committingDrag
            NumberAnimation { duration: ShellSettings.dockAnimationDuration; easing.type: Easing.OutCubic }
        }

        magnification: slot?.scale ?? 1
        x: root.vertical ? dock.crossPosition(width) : mainPosition
        y: root.vertical ? mainPosition : dock.crossPosition(height)
        z: beingDragged ? 2 : containsMouse ? 1 : 0
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        preventStealing: holdReady
        cursorShape: beingDragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        onEntered: dock.startHover(icon)
        onExited: dock.endHover(icon)
        function startBounce() {
            // Only start a full jump if it can land before the timeout.
            if (bounceActive && Date.now() + 2 * bounceDuration <= bounceDeadline)
                launchBounce.restart();
        }
        onBounceActiveChanged: if (bounceActive && !launchBounce.running) startBounce()
        onWindowCountChanged: {
            if (containsMouse && windowCount > 0)
                dock.startHover(icon);
        }

        onPressed: event => {
            dock.closePreview();
            if (event.button === Qt.LeftButton && pinned && !dock.draggedIcon) {
                const point = mapToItem(iconGrid, event.x, event.y);
                pressPosition = root.vertical ? point.y : point.x;
                grabFraction = root.vertical ? event.y / height : event.x / width;
                holdTimer.restart();
            }
        }

        onPositionChanged: event => {
            if (!holdReady || !pressed)
                return;
            const point = mapToItem(iconGrid, event.x, event.y);
            const position = root.vertical ? point.y : point.x;
            if (beingDragged)
                dock.dragPointer = position;
            else if (Math.abs(position - pressPosition) > Appearance.px(6))
                dock.startDrag(icon, position, grabFraction);
        }

        onReleased: {
            holdTimer.stop();
            holdReady = false;
            if (beingDragged)
                dock.finishDrag(true);
        }
        onCanceled: {
            holdTimer.stop();
            holdReady = false;
            if (beingDragged)
                dock.finishDrag(false);
        }

        onClicked: event => {
            if (dock.draggedIcon)
                return;
            if (event.button === Qt.RightButton)
                dock.openMenu(icon);
            else if (event.button === Qt.MiddleButton)
                DockService.close(item);
            else
                DockService.launch(item);
        }

        Timer {
            id: holdTimer
            interval: 200
            onTriggered: icon.holdReady = icon.pressed && icon.pinned
        }

        SequentialAnimation {
            id: launchBounce

            NumberAnimation {
                target: icon
                property: "launchLift"
                from: 0
                to: 1
                duration: icon.bounceDuration
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: icon
                property: "launchLift"
                to: 0
                duration: icon.bounceDuration
                easing.type: Easing.InQuad
            }
            onFinished: icon.startBounce()
        }

        Image {
            // Keep the decoded image and effect layer stable throughout a lens sweep.
            anchors.centerIn: parent
            anchors.alignWhenCentered: false
            width: root.iconTextureSize
            height: width
            sourceSize: Qt.size(root.iconTextureSize, root.iconTextureSize)
            source: icon.iconSource
            fillMode: Image.PreserveAspectFit
            scale: root.iconSize * icon.magnification / root.iconTextureSize
            transform: Translate {
                x: root.vertical ? icon.launchOffset : 0
                y: root.vertical ? 0 : icon.launchOffset
            }
            asynchronous: true
            retainWhileLoading: true
            smooth: true
            opacity: ShellSettings.monochromeAppIconsActive
                ? Appearance.monochromeAppIconOpacity : 1
            layer.enabled: ShellSettings.shadowEnabled || ShellSettings.monochromeAppIconsActive
            layer.smooth: true
            layer.effect: MultiEffect {
                saturation: ShellSettings.monochromeAppIconsActive ? -1 : 0
                shadowEnabled: ShellSettings.shadowEnabled
                shadowBlur: 0.8
                blurMax: Appearance.px(12)
                shadowColor: Appearance.withAlpha(Appearance.barShadow, ShellSettings.shadowOpacity * 0.7)
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 2
            }
        }

        Rectangle {
            visible: icon.windowCount > 0
            readonly property int length: Appearance.px(icon.active ? 13 : 5)
            width: root.vertical ? Appearance.px(3) : length
            height: root.vertical ? length : Appearance.px(3)
            x: root.vertical ? (root.edge === "left" ? Appearance.px(1)
                : parent.width - width - Appearance.px(1)) : (parent.width - width) / 2
            y: root.vertical ? (parent.height - height) / 2
                : (root.edge === "top" ? Appearance.px(1) : parent.height - height - Appearance.px(1))
            radius: Math.min(width, height) / 2
            color: icon.active ? Appearance.barPrimary : Appearance.barSubtext
        }

        Rectangle {
            visible: icon.windowCount > 1
            width: Appearance.px(18)
            height: width
            radius: width / 2
            color: Appearance.barPrimary
            anchors {
                top: parent.top
                right: parent.right
            }

            AppText {
                anchors.centerIn: parent
                text: icon.windowCount > 9 ? "9+" : String(icon.windowCount)
                color: Appearance.barOnPrimary
                font {
                    family: Appearance.monospaceFontFamily
                    weight: Font.DemiBold
                    pixelSize: Appearance.px(9)
                }
            }
        }

        DockTip {
            owner: icon.dock
            visible: icon.windowCount === 0 && icon.containsMouse && !icon.pressed && !icon.dock.draggedIcon
                && !icon.dock.menuKey && !launchBounce.running
            text: icon.item?.entry.name || icon.item?.entry.id || I18n.tr("unknownApplication")
        }
    }

    Variants {
        model: Quickshell.screens.filter(screen => screen && screen.name)

        PanelWindow {
            id: dockWindow
            required property ShellScreen modelData
            property Item draggedIcon: null
            property int dragSourceIndex: -1
            property int dropIndex: -1
            property real dropProgress: 0
            property bool committingDrag: false
            property real dragPointer: 0
            property real dragGrab: 0
            property string menuKey: ""
            property real menuZoom: 0
            property Item hoveredIcon: null
            property string previewKey: ""
            property real pointerPosition: 0
            property bool edgeRevealed: false

            readonly property bool autoHide: ShellSettings.dockAutoHide
            readonly property bool acceptsDockInput: !NiriService.overviewOpen && (!autoHide || edgeRevealed || !!DockService.spotlightDragId)
            readonly property bool keepRevealed: edgeHover.hovered || dockHover.hovered
                || !!draggedIcon || contextMenu.visible || preview.visible
            property real autoHideProgress: autoHide && !edgeRevealed
                && !DockService.spotlightDragId ? 1 : 0
            Behavior on autoHideProgress {
                NumberAnimation { duration: ShellSettings.dockAnimationDuration; easing.type: Easing.OutCubic }
            }
            property real overviewProgress: NiriService.overviewOpen ? 1 : 0
            Behavior on overviewProgress {
                NumberAnimation { duration: ShellSettings.dockAnimationDuration; easing.type: Easing.Linear }
            }
            readonly property real retraction: Math.max(overviewProgress, autoHideProgress)
            readonly property real slide: (growsFromStart ? -1 : 1) * root.windowThickness * retraction
            readonly property real slideX: root.vertical ? slide : 0
            readonly property real slideY: root.vertical ? 0 : slide

            property real zoomProgress: menuKey ? menuZoom
                : (dockHover.hovered || preview.pointerInside) && !draggedIcon ? 1 : 0
            Behavior on zoomProgress {
                NumberAnimation { duration: ShellSettings.dockAnimationDuration; easing.type: Easing.OutCubic }
            }

            readonly property real scroll: root.vertical ? viewport.contentY : viewport.contentX
            readonly property real mainSize: root.vertical ? viewport.height : viewport.width
            readonly property var layout: DockMath.lensLayout(Math.max(1, DockService.itemCount),
                root.plateSize, root.gap, Math.max(0, mainSize - 2 * root.mainPadding),
                pointerPosition + scroll - root.mainPadding,
                1 + (root.magnification - 1) * zoomProgress, scroll,
                DockService.pinnedItemCount, root.separatorGap)
            readonly property real mainStart: Math.max(0, layout.start - scroll)
            readonly property real mainEnd: Math.min(mainSize,
                layout.end + 2 * root.mainPadding - scroll)
            readonly property real crossInset: root.crossPadding / 2
            readonly property bool growsFromStart: root.edge === "left" || root.edge === "top"
            readonly property real dragSize: layout.slots[dragSourceIndex]?.size ?? root.plateSize
            // Use the settled slot geometry for hit testing while the lens retracts.
            readonly property var dragSlots: draggedIcon ? DockMath.lensLayout(
                Math.max(1, DockService.itemCount), root.plateSize, root.gap,
                Math.max(0, mainSize - 2 * root.mainPadding), 0, 1, 0,
                DockService.pinnedItemCount, root.separatorGap).slots : []
            readonly property int dragIndex: !draggedIcon ? -1 : dropIndex >= 0 ? dropIndex
                : DockMath.slotIndexAt(dragSlots, dragPointer + (0.5 - dragGrab) * root.plateSize,
                    DockService.pinnedItemCount)
            readonly property real dragPosition: {
                const first = layout.slots[0];
                const last = layout.slots[DockService.pinnedItemCount - 1];
                return draggedIcon && last ? Math.max(first.start,
                    Math.min(last.start + last.size - dragSize, dragPointer - dragGrab * dragSize)) : 0;
            }
            readonly property real dragVisualPosition: dropIndex < 0 ? dragPosition
                : dragPosition * (1 - dropProgress)
                    + (layout.slots[dropIndex]?.start ?? dragPosition) * dropProgress

            function crossPosition(size) {
                return growsFromStart ? root.bleed + crossInset
                    : root.innerMargin + root.capsuleThickness - crossInset - size;
            }

            readonly property int barTop: ShellSettings.barPosition === "top" ? Appearance.barHeight : 0
            readonly property int barBottom: ShellSettings.barPosition === "bottom" ? Appearance.barHeight : 0
            readonly property int barLeft: ShellSettings.barPosition === "left" ? Appearance.barHeight : 0
            readonly property int barRight: ShellSettings.barPosition === "right" ? Appearance.barHeight : 0
            readonly property real screenWidth: modelData?.width ?? 0
            readonly property real screenHeight: modelData?.height ?? 0
            // The compositor places this surface inside the Bar's exclusion.
            readonly property real outputX: root.edge === "right"
                ? screenWidth - barRight - width : barLeft
            readonly property real outputY: root.edge === "bottom"
                ? screenHeight - barBottom - height : barTop

            function startDrag(icon, position, grab) {
                if (!acceptsDockInput || draggedIcon || !icon.pinned)
                    return;
                closePreview();
                dragSourceIndex = icon.index;
                dragPointer = position;
                dragGrab = grab;
                draggedIcon = icon;
            }

            function finishDrag(commit) {
                if (!draggedIcon || dropIndex >= 0)
                    return;
                dropProgress = 0;
                dropIndex = commit ? dragIndex : dragSourceIndex;
                settleDrop.start();
            }

            function resetDrag() {
                settleDrop.stop();
                dragSourceIndex = -1;
                dropIndex = -1;
                draggedIcon = null;
            }

            NumberAnimation on dropProgress {
                id: settleDrop
                running: false
                from: 0
                to: 1
                duration: ShellSettings.dockAnimationDuration
                easing.type: Easing.OutCubic
                onFinished: {
                    const icon = dockWindow.draggedIcon;
                    const source = dockWindow.dragSourceIndex;
                    dockWindow.committingDrag = true;
                    if (icon && DockService.pinnedItems[source]?.key === icon.modelData)
                        DockService.reorder(source, dockWindow.dropIndex);
                    dockWindow.resetDrag();
                    dockWindow.committingDrag = false;
                }
            }

            function openMenu(icon) {
                if (!acceptsDockInput || !icon.item)
                    return;
                closePreview();
                if (root.activeMenu)
                    root.activeMenu.closeMenu();

                menuZoom = zoomProgress;
                const point = icon.mapToItem(contentItem, 0, 0);
                menuKey = icon.modelData;
                root.activeMenu = contextMenu;
                contextMenu.openFor(outputX + (root.vertical ? inputBounds.x : point.x),
                    outputY + (root.vertical ? point.y : inputBounds.y),
                    root.vertical ? inputBounds.width : icon.width,
                    root.vertical ? icon.height : inputBounds.height);
            }

            function startHover(icon) {
                hoveredIcon = icon;
                if (acceptsDockInput && icon.windowCount && !icon.pressed && !menuKey && !draggedIcon) {
                    previewClose.stop();
                    if (previewKey !== icon.modelData)
                        previewOpen.restart();
                } else {
                    previewOpen.stop();
                    previewClose.restart();
                }
            }

            function endHover(icon) {
                if (hoveredIcon !== icon)
                    return;
                hoveredIcon = null;
                previewOpen.stop();
                if (!preview.pointerInside)
                    previewClose.restart();
            }

            function closePreview() {
                previewOpen.stop();
                previewClose.stop();
                previewKey = "";
            }

            function resetInteraction() {
                contextMenu?.closeMenu();
                closePreview();
                resetDrag();
                hoveredIcon = null;
                edgeRevealed = false;
            }

            Timer {
                interval: 90
                running: dockWindow.visible && dockWindow.autoHide && !NiriService.overviewOpen
                    && !dockWindow.edgeRevealed && edgeHover.hovered
                onTriggered: dockWindow.edgeRevealed = true
            }

            Timer {
                interval: 500
                running: dockWindow.visible && dockWindow.autoHide && dockWindow.edgeRevealed
                    && !dockWindow.keepRevealed
                onTriggered: dockWindow.edgeRevealed = false
            }

            Timer {
                id: previewOpen
                interval: 420
                onTriggered: {
                    const icon = dockWindow.hoveredIcon;
                    if (!dockWindow.acceptsDockInput || !icon?.containsMouse || icon.pressed || !icon.windowCount
                            || dockWindow.menuKey || dockWindow.draggedIcon)
                        return;
                    const point = icon.mapToItem(dockWindow.contentItem, 0, 0);
                    preview.anchorX = dockWindow.outputX + point.x + icon.width / 2;
                    preview.anchorY = dockWindow.outputY + point.y + icon.height / 2;
                    preview.crossEdge = root.vertical
                        ? dockWindow.outputX + (dockWindow.growsFromStart
                            ? inputBounds.x + inputBounds.width : inputBounds.x)
                        : dockWindow.outputY + (dockWindow.growsFromStart
                            ? inputBounds.y + inputBounds.height : inputBounds.y);
                    dockWindow.previewKey = icon.modelData;
                }
            }

            Timer {
                id: previewClose
                interval: 200
                onTriggered: if (!preview.pointerInside) dockWindow.closePreview()
            }

            screen: modelData
            visible: ShellSettings.ready && ShellSettings.dockEnabled && !!modelData?.name
            color: "transparent"
            implicitWidth: root.vertical ? root.windowThickness
                : Math.max(1, screenWidth - barLeft - barRight)
            implicitHeight: root.vertical ? Math.max(1, screenHeight - barTop - barBottom)
                : root.windowThickness
            // Use the configured zone even when its initial value is zero.
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: autoHide ? 0 : root.capsuleThickness + root.bleed

            anchors {
                top: root.edge !== "bottom"
                bottom: root.edge !== "top"
                left: root.edge !== "right"
                right: root.edge !== "left"
            }

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell:dock"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region {
                Region { item: dockWindow.acceptsDockInput ? inputBounds : null }
                Region { item: edgeTrigger.visible ? edgeTrigger : null }
            }
            BackgroundEffect.blurRegion: ShellSettings.barFrostedGlass && visible && retraction < 1
                ? capsuleRegion : null

            Region {
                id: capsuleRegion
                x: capsule.x + dockWindow.slideX
                y: capsule.y + dockWindow.slideY
                width: capsule.width
                height: capsule.height
                radius: capsule.radius
            }

            onVisibleChanged: if (!visible) resetInteraction()

            Connections {
                target: ShellSettings
                function onDockPositionChanged() { dockWindow.resetInteraction(); }
                function onBarPositionChanged() { dockWindow.resetInteraction(); }
                function onDockAutoHideChanged() { dockWindow.resetInteraction(); }
            }

            Connections {
                target: NiriService
                function onOverviewOpenChanged() {
                    if (NiriService.overviewOpen)
                        dockWindow.resetInteraction();
                }
            }

            Item {
                id: edgeTrigger

                readonly property int thickness: Appearance.px(12)
                visible: dockWindow.autoHide && !NiriService.overviewOpen
                z: 1
                x: root.edge === "right" ? dockWindow.width - width : 0
                y: root.edge === "bottom" ? dockWindow.height - height : 0
                width: root.vertical ? thickness : dockWindow.width
                height: root.vertical ? dockWindow.height : thickness

                HoverHandler {
                    id: edgeHover
                    enabled: edgeTrigger.visible
                }
            }

            Item {
                id: inputBounds

                readonly property real crossExtent: Math.max(root.capsuleThickness,
                    dockWindow.layout.largest + dockWindow.crossInset)
                readonly property real crossStart: dockWindow.growsFromStart ? root.bleed
                    : root.innerMargin + root.capsuleThickness - crossExtent
                x: (root.vertical ? crossStart : capsule.x) + dockWindow.slideX
                y: (root.vertical ? capsule.y : crossStart) + dockWindow.slideY
                width: root.vertical ? crossExtent : capsule.width
                height: root.vertical ? capsule.height : crossExtent
            }

            DropArea {
                x: inputBounds.x
                y: inputBounds.y
                width: inputBounds.width
                height: inputBounds.height
                z: 2
                enabled: dockWindow.acceptsDockInput && !!DockService.spotlightDragId
                keys: ["application/x-lc-spotlight-app"]

                onDropped: drop => {
                    const id = drop.getDataAsString("application/x-lc-spotlight-app");
                    if (id === DockService.spotlightDragId) {
                        const entry = DockService.applications.find(item => item.id === id);
                        if (entry) {
                            DockService.setPinned(entry, true);
                            drop.accept(Qt.CopyAction);
                        }
                    }
                }
            }

            Rectangle {
                id: capsule
                readonly property real length: Math.max(1, dockWindow.mainEnd - dockWindow.mainStart)

                x: root.vertical ? (root.edge === "left" ? root.bleed : root.innerMargin)
                    : viewport.x + dockWindow.mainStart
                y: root.vertical ? viewport.y + dockWindow.mainStart
                    : (root.edge === "top" ? root.bleed : root.innerMargin)
                width: root.vertical ? root.capsuleThickness : length
                height: root.vertical ? length : root.capsuleThickness
                transform: Translate { x: dockWindow.slideX; y: dockWindow.slideY }
                radius: Appearance.normalRadius
                color: ShellSettings.barFrostedGlass ? Appearance.barSurfaceColor : Appearance.layer2
                border.width: ShellSettings.barFrostedGlass ? 0 : 1
                border.color: Appearance.barOutline
                layer.enabled: ShellSettings.shadowEnabled
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowBlur: 1
                    blurMax: Math.max(1, Math.round(ShellSettings.shadowBlurRadius * Appearance.scale))
                    shadowColor: Appearance.withAlpha(Appearance.barShadow, ShellSettings.shadowOpacity)
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                }
            }

            Flickable {
                id: viewport

                x: root.vertical ? 0 : root.bleed
                y: root.vertical ? root.bleed : 0
                width: root.vertical ? dockWindow.width : Math.max(0, dockWindow.width - 2 * root.bleed)
                height: root.vertical ? Math.max(0, dockWindow.height - 2 * root.bleed) : dockWindow.height
                transform: Translate { x: dockWindow.slideX; y: dockWindow.slideY }
                contentWidth: root.vertical ? width : dockWindow.layout.contentLength + 2 * root.mainPadding
                contentHeight: root.vertical ? dockWindow.layout.contentLength + 2 * root.mainPadding : height
                readonly property bool overflowing: contentWidth > width + 0.5 || contentHeight > height + 0.5
                interactive: overflowing && !dockWindow.draggedIcon
                clip: overflowing
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: root.vertical ? Flickable.VerticalFlick : Flickable.HorizontalFlick

                property ScrollWheelHandler scrollWheel: ScrollWheelHandler {
                    flickable: viewport
                    horizontal: !root.vertical
                }

                HoverHandler {
                    id: dockHover
                    enabled: dockWindow.acceptsDockInput

                    function updatePosition() {
                        if (hovered && !dockWindow.menuKey && !dockWindow.draggedIcon)
                            dockWindow.pointerPosition = root.vertical ? point.position.y : point.position.x;
                    }

                    onPointChanged: updatePosition()
                    onHoveredChanged: updatePosition()
                }

                Item {
                    id: icons
                    x: root.vertical ? 0 : root.mainPadding
                    y: root.vertical ? root.mainPadding : 0
                    width: viewport.contentWidth
                    height: viewport.contentHeight

                    Rectangle {
                        // Keep the screen-facing end fixed, just like the icon slots.
                        readonly property int restLength: Appearance.px(28)
                        readonly property real length: restLength * dockWindow.layout.separatorScale
                        readonly property real inset: (root.plateSize - restLength) / 2
                        readonly property real cross: dockWindow.crossPosition(length)
                            + (dockWindow.growsFromStart ? inset : -inset)
                        readonly property real along: Math.round(dockWindow.layout.separator - 0.5)

                        visible: DockService.pinnedItemCount > 0
                            && DockService.pinnedItemCount < DockService.itemCount
                        x: root.vertical ? cross : along
                        y: root.vertical ? along : cross
                        width: root.vertical ? length : 1
                        height: root.vertical ? 1 : length
                        color: Appearance.barOutline
                    }

                    Repeater {
                        model: ScriptModel { values: DockService.itemKeys }
                        delegate: DockIcon {
                            dock: dockWindow
                            iconGrid: icons
                        }
                    }

                    DockButton {
                        id: launcher
                        visible: DockService.itemCount === 0
                        x: root.vertical ? dockWindow.crossPosition(width) : dockWindow.layout.slots[0].start
                        y: root.vertical ? dockWindow.layout.slots[0].start : dockWindow.crossPosition(height)
                        magnification: dockWindow.layout.slots[0].scale
                        onClicked: root.launcherRequested(dockWindow.modelData.name)

                        AppText {
                            anchors.centerIn: parent
                            text: "󰀻"
                            color: Appearance.barLayer0Text
                            font {
                                family: Appearance.iconFontFamily
                                pixelSize: Appearance.px(22)
                            }
                        }

                        DockTip {
                            owner: dockWindow
                            visible: launcher.containsMouse && !launcher.pressed
                            text: I18n.tr("launcher")
                        }
                    }
                }
            }

            DockPreview {
                id: preview
                targetScreen: dockWindow.modelData
                item: DockService.itemForKey(dockWindow.previewKey)
                onEmptied: dockWindow.closePreview()
                onPointerInsideChanged: {
                    if (pointerInside)
                        previewClose.stop();
                    else if (!dockWindow.hoveredIcon)
                        previewClose.restart();
                }
                onActivated: windowId => {
                    dockWindow.closePreview();
                    DockService.activateWindow(windowId);
                }
            }

            DockMenu {
                id: contextMenu
                targetScreen: dockWindow.modelData
                dockItem: DockService.itemForKey(dockWindow.menuKey)
                onDismissed: {
                    dockWindow.menuKey = "";
                    if (root.activeMenu === contextMenu)
                        root.activeMenu = null;
                }
            }
        }
    }
}
