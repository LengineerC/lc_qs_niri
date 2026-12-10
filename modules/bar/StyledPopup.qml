pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services
import "GlassPopupMotion.js" as GlassPopupMotion

// Horizontal adaptation of Caelestia's popouts/ClipWrapper + Wrapper.
// This item must live in the same layer-shell window as the bar.
Item {
    id: root

    readonly property Item popupMaskItem: root
    readonly property bool pointerInside: popupHover.hovered
        || referenceActive && (glassTrigger?.containsMouse ?? false)
        || page === "tray"
            && (dedicatedPanelLoader.item?.menuContainsMouse ?? false)
    readonly property int moveDuration: ShellSettings.animationDuration
    readonly property var moveCurve: ShellSettings.popupBezierCurve
    readonly property bool geometryAnimationRunning:
        popupWidthAnimation.running || popupHeightAnimation.running
    readonly property bool vertical: ShellSettings.barVertical
    readonly property string edge: ShellSettings.barPosition
    // The original animation runs in bar-relative axes: parallel (old X)
    // and inward (old Y). Only map those axes to the selected screen edge.
    property real parallelPosition: targetX
    property real parallelExtent: vertical ? popupHeight : popupWidth
    property real depthExtent: vertical ? popupWidth : popupHeight
    readonly property real targetX: {
        const screenWidth = (vertical ? parent?.height : parent?.width)
            ?? (vertical ? popupHeight : popupWidth);
        const anchorCenter = vertical ? anchorCenterY : anchorCenterX;
        const extent = vertical ? popupHeight : popupWidth;
        const center = Number.isFinite(anchorCenter)
            ? anchorCenter : screenWidth / 2;
        const rawX = center - extent / 2;
        const remaining = screenWidth - Math.floor(rawX + extent);

        if (remaining < 0)
            return rawX + remaining;
        return Math.max(rawX, 0);
    }

    property Item anchorItem: null
    property TimeModule glassTrigger: null
    property rect glassStart: Qt.rect(0, 0, 0, 0)
    readonly property bool useCalendarGlass: ShellSettings.barLiquidGlass
        && page === "calendar" && (glassTrigger?.glassRendererAvailable ?? false)
        && glassStart.width > 0 && glassStart.height > 0
    readonly property bool referenceActive: useCalendarGlass && (shown || glassMotion.progress > 0)
    readonly property bool glassOpening: referenceActive && shown && glassMotion.running
    readonly property real maskRadius: referenceActive ? glassShape.radius : Appearance.normalRadius
    readonly property real clockLabelOpacity: 1 - GlassPopupMotion.smooth(0.02, 0.30, glassMotion.progress)
    readonly property rect glassEnd: Qt.rect(
        !vertical ? targetX : edge === "left" ? Appearance.barHeight
            : (parent?.width ?? 0) - Appearance.barHeight - popupWidth,
        vertical ? targetX : edge === "top" ? Appearance.barHeight
            : (parent?.height ?? 0) - Appearance.barHeight - popupHeight,
        popupWidth, popupHeight)
    readonly property var glassShape: GlassPopupMotion.shape(
        glassStart, glassEnd, Appearance.normalRadius, glassMotion.progress, vertical)
    onUseCalendarGlassChanged: {
        if (useCalendarGlass && shown)
            glassMotion.running = true;
        else if (!useCalendarGlass)
            glassMotion.reset();
    }
    onEdgeChanged: {
        if (referenceActive) {
            close();
            glassMotion.reset();
        }
    }
    // Freeze the trigger's center while the popup is open. Dynamic bar
    // modules (especially media metadata) may resize or move without dragging
    // an already visible panel along with them.
    property real anchorCenterX: NaN
    property real anchorCenterY: NaN
    property string outputName: ""
    property string page: ""
    property bool shown: false
    property real offsetScale: shown ? 0 : 1
    property var deformMatrix
    readonly property real revealProgress: {
        if (useCalendarGlass)
            return Math.max(0, Math.min(1, glassMotion.progress));
        const progress = Math.max(0, Math.min(1, 1 - offsetScale));
        return progress < 0.008 ? 0 : progress;
    }

    property string popupIcon: "󰋼"
    property string popupTitle: ""
    property var popupRows: []
    property int popupBaseWidth: 340
    readonly property Component currentPanelComponent: {
        switch (page) {
        case "system": return systemPanelComponent;
        case "launcher": return launcherPanelComponent;
        case "resources": return resourcePanelComponent;
        case "battery": return batteryPanelComponent;
        case "power": return powerPanelComponent;
        case "weather": return weatherPanelComponent;
        case "calendar": return calendarPanelComponent;
        case "clipboard": return clipboardPanelComponent;
        case "notifications": return notificationPanelComponent;
        case "tray": return trayPanelComponent;
        case "media": return mediaPanelComponent;
        default: return null;
        }
    }
    readonly property int popupWidth: Appearance.px(popupBaseWidth)
    readonly property int popupHeight: {
        if (page === "launcher") {
            const availableHeight =
                (parent?.height ?? Appearance.px(720))
                    - Appearance.barHeight - Appearance.px(8);
            return Math.min(Appearance.px(600),
                Math.max(Appearance.px(390), availableHeight));
        }
        if (page === "resources") {
            return Math.min(Appearance.px(760),
                Math.max(Appearance.px(520),
                    (parent?.height ?? Appearance.px(800))
                        - Appearance.barHeight - Appearance.px(8)));
        }
        if (page === "system") {
            return Math.min(Appearance.px(680),
                Math.max(Appearance.px(420),
                    (parent?.height ?? Appearance.px(760))
                        - Appearance.barHeight - Appearance.px(8)));
        }
        if (page === "battery")
            return loadedPanelHeight(390) + 16;
        if (page === "power")
            return loadedPanelHeight(480) + 16;
        if (page === "weather")
            return loadedPanelHeight(430) + 16;
        if (page === "calendar")
            return loadedPanelHeight(440) + 16;
        if (page === "clipboard") {
            return Math.min(Appearance.px(620),
                Math.max(Appearance.px(390),
                    (parent?.height ?? Appearance.px(720))
                        - Appearance.barHeight - Appearance.px(8)));
        }
        if (page === "notifications") {
            return Math.min(Appearance.px(650),
                Math.max(Appearance.px(430),
                    (parent?.height ?? Appearance.px(760))
                        - Appearance.barHeight - Appearance.px(8)));
        }
        if (page === "tray")
            return loadedPanelHeight(160) + 16;
        if (page === "media") {
            const availableHeight =
                (parent?.height ?? Appearance.px(760))
                    - Appearance.barHeight - Appearance.px(8);
            return Math.min(availableHeight,
                Math.max(Appearance.px(260),
                    loadedPanelHeight(150) + Appearance.px(16)));
        }
        return popupLayout.implicitHeight + Appearance.px(36);
    }

    x: referenceActive ? glassShape.x
        : !vertical ? parallelPosition
        : edge === "left" ? Appearance.barHeight
        : (parent?.width ?? 0) - Appearance.barHeight - width
    y: referenceActive ? glassShape.y
        : vertical ? parallelPosition
        : edge === "top" ? Appearance.barHeight
        : (parent?.height ?? 0) - Appearance.barHeight - height
    width: referenceActive ? glassShape.width
        : vertical ? depthExtent * revealProgress : parallelExtent
    height: referenceActive ? glassShape.height
        : vertical ? parallelExtent : depthExtent * revealProgress
    visible: referenceActive || (width > 0 && revealProgress > 0)
    clip: !referenceActive

    FrameAnimation {
        id: glassMotion

        property real progress: 0
        property real velocity: 0
        property real contentOpacity: 0

        function reset() {
            running = false;
            progress = 0;
            velocity = 0;
            contentOpacity = 0;
        }

        onTriggered: {
            const goal = root.shown ? 1 : 0;
            const dt = Math.min(frameTime, 1 / 30);
            if (dt <= 0)
                return;
            const next = GlassPopupMotion.advance(progress, velocity, goal, dt);
            const follows = GlassPopupMotion.smooth(0.4, 0.9, next.x);
            contentOpacity = goal ? follows : Math.min(follows, Math.max(0, contentOpacity - dt / 0.12));
            velocity = next.v;
            progress = next.x;
            running = progress !== goal || velocity !== 0;
        }
    }

    LiquidGlass {
        id: calendarGlass

        x: -shapePadding
        y: -shapePadding
        width: root.width + 2 * shapePadding
        height: root.height + 2 * shapePadding
        shapePadding: Appearance.px(32)
        applyMaterial: root.referenceActive
        visible: root.referenceActive
        popupProfile: true
        popupProgress: glassMotion.progress
        controlHeight: root.glassStart.height
        cornerRadius: root.maskRadius
        sampleWallpaper: true
        tintAmount: Theme.darkMode ? 0.56 : 0.64
    }

    HoverHandler {
        id: popupHover
    }

    function configure(pageName) {
        page = pageName;
        switch (pageName) {
        case "launcher":
            popupIcon = "󰣇";
            popupTitle = I18n.tr("launcher");
            popupBaseWidth = 500;
            popupRows = [];
            break;
        case "resources":
            popupIcon = "󰍛";
            popupTitle = I18n.tr("systemMonitor");
            popupBaseWidth = 820;
            popupRows = [];
            break;
        case "workspaces":
            popupIcon = "󰕮";
            popupTitle = I18n.tr("workspaces");
            popupBaseWidth = 330;
            popupRows = [
                { icon: "󰮯", label: I18n.tr("currentWorkspace"),
                    value: "1" },
                { icon: "󰁍", label: I18n.tr("scrollOnBar"),
                    value: I18n.tr("switchAction") }
            ];
            break;
        case "calendar":
            popupIcon = "󰃭";
            popupTitle = I18n.locale.toString(
                new Date(), "dddd, MMMM dd");
            popupBaseWidth = 390;
            popupRows = [];
            break;
        case "status":
            popupIcon = "󰒓";
            popupTitle = I18n.tr("systemStatus");
            popupBaseWidth = 370;
            popupRows = [
                { icon: "󰤨", label: I18n.tr("network"),
                    value: I18n.tr("connected") },
                { icon: "󰂯", label: I18n.tr("bluetooth"),
                    value: I18n.tr("on") },
                { icon: "󰂚", label: I18n.tr("notifications"),
                    value: I18n.tr("noUnread") },
                { icon: "󰁹", label: I18n.tr("battery"), value: "100%" },
                { icon: "󰏘", label: I18n.tr("wallpaperPalette"),
                    value: Theme.generating ? I18n.tr("generating")
                        : Theme.scheme.replace("scheme-", "") }
            ];
            break;
        case "system":
            popupIcon = "󰒓";
            popupTitle = I18n.tr("networkDevices");
            popupBaseWidth = 650;
            popupRows = [];
            break;
        case "battery":
            popupIcon = BatteryService.powerIcon();
            popupTitle = BatteryService.panelTitle;
            popupBaseWidth = 420;
            popupRows = [];
            break;
        case "power":
            popupIcon = "󰐥";
            popupTitle = I18n.tr("powerMenu");
            popupBaseWidth = 410;
            popupRows = [];
            break;
        case "weather":
            popupIcon = WeatherService.currentIcon;
            popupTitle = I18n.tr("weather");
            popupBaseWidth = 850;
            popupRows = [];
            break;
        case "clipboard":
            popupIcon = "󰅇";
            popupTitle = I18n.tr("clipboard");
            popupBaseWidth = 520;
            popupRows = [];
            break;
        case "notifications":
            popupIcon = "󰂚";
            popupTitle = I18n.tr("notifications");
            popupBaseWidth = 590;
            popupRows = [];
            break;
        case "tray":
            popupIcon = "󰀻";
            popupTitle = I18n.tr("systemTray");
            popupBaseWidth = 330;
            popupRows = [];
            break;
        case "media":
            popupIcon = "󰝚";
            popupTitle = I18n.tr("media");
            popupBaseWidth = 570;
            popupRows = [];
            break;
        default:
            popupIcon = "󰝚";
            popupTitle = I18n.tr("media");
            popupBaseWidth = 370;
            popupRows = [
                { icon: "󰝚", label: I18n.tr("noMediaPlaying"),
                    value: "" },
                { icon: "󰐊", label: I18n.tr("playerControls"),
                    value: I18n.tr("unavailable") }
            ];
        }
    }

    function loadedPanelHeight(fallbackHeight) {
        return dedicatedPanelLoader.item?.implicitHeight
            ?? Appearance.px(fallbackHeight);
    }

    Component {
        id: systemPanelComponent

        SystemPanel {
            active: root.shown
            outputName: root.outputName
            onCloseRequested: root.close()
        }
    }

    Component {
        id: launcherPanelComponent

        LauncherPanel {
            active: root.shown
            onCloseRequested: root.close()
        }
    }

    Component {
        id: resourcePanelComponent

        ResourcePanel {
            active: root.shown
            onCloseRequested: root.close()
        }
    }

    Component {
        id: batteryPanelComponent

        BatteryPanel {
            onCloseRequested: root.close()
        }
    }

    Component {
        id: powerPanelComponent

        PowerPanel {
            onCloseRequested: root.close()
        }
    }

    Component {
        id: weatherPanelComponent

        WeatherPanel {
            active: root.shown && !root.geometryAnimationRunning
            onCloseRequested: root.close()
        }
    }

    Component {
        id: calendarPanelComponent

        CalendarPanel {
            onCloseRequested: root.close()
        }
    }

    Component {
        id: clipboardPanelComponent

        ClipboardPanel {
            onCloseRequested: root.close()
        }
    }

    Component {
        id: notificationPanelComponent

        NotificationPanel {
            active: root.shown
            onCloseRequested: root.close()
        }
    }

    Component {
        id: trayPanelComponent

        TrayPanel {
            active: root.shown
            onCloseRequested: root.close()
        }
    }

    Component {
        id: mediaPanelComponent

        MediaPanel {
            visualizerActive: root.revealProgress > 0
            onCloseRequested: root.close()
        }
    }

    function showFor(target, pageName) {
        if (shown && anchorItem === target && page === pageName) {
            close();
            return;
        }

        if (pageName === "calendar" && target?.glassAnchor && parent) {
            if (!referenceActive || target !== glassTrigger) {
                const plate = target.glassAnchor;
                glassStart = plate.mapToItem(parent, Qt.rect(0, 0, plate.width, plate.height));
            }
            glassTrigger = target;
        } else {
            glassTrigger = null;
        }
        configure(pageName);
        anchorItem = target;
        if (target && parent) {
            const mappedCenter = target.mapToItem(
                parent, target.width / 2, target.height / 2);
            anchorCenterX = Number.isFinite(mappedCenter.x)
                ? mappedCenter.x : parent.width / 2;
            anchorCenterY = Number.isFinite(mappedCenter.y)
                ? mappedCenter.y : parent.height / 2;
        } else {
            anchorCenterX = (parent?.width ?? popupWidth) / 2;
            anchorCenterY = (parent?.height ?? popupHeight) / 2;
        }
        shown = true;
        if (useCalendarGlass)
            glassMotion.running = true;
    }

    function close() {
        if (!shown)
            return;
        shown = false;
        if (useCalendarGlass)
            glassMotion.running = true;
    }

    Connections {
        target: I18n

        function onLanguageChanged() {
            if (root.page)
                root.configure(root.page);
        }
    }

    Behavior on offsetScale {
        enabled: !root.useCalendarGlass
        NumberAnimation {
            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.moveCurve
        }
    }

    Behavior on parallelPosition {
        enabled: !root.useCalendarGlass && root.revealProgress > 0
        NumberAnimation {
            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.moveCurve
        }
    }

    Behavior on parallelExtent {
        enabled: !root.useCalendarGlass && root.revealProgress > 0
        NumberAnimation {
            id: popupWidthAnimation

            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.moveCurve
        }
    }

    Behavior on depthExtent {
        enabled: !root.useCalendarGlass && root.revealProgress > 0
        NumberAnimation {
            id: popupHeightAnimation

            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.moveCurve
        }
    }

    Item {
        id: popupClip

        anchors.fill: parent
        clip: root.referenceActive
        layer.enabled: root.referenceActive && glassMotion.contentOpacity > 0
            && (glassMotion.contentOpacity < 1 || root.revealProgress < 1)
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 8
            blur: glassMotion.contentOpacity < 1 ? 0.75 * (1 - glassMotion.contentOpacity) : 0
            maskEnabled: true
            maskSource: popupClipMask
        }

        Rectangle {
            id: popupClipMask

            anchors.fill: parent
            radius: root.maskRadius
            visible: false
            layer.enabled: popupClip.layer.enabled
        }
    }

    Item {
        id: popupContent

        parent: popupClip
        width: root.referenceActive ? root.popupWidth
            : root.vertical ? root.depthExtent : root.parallelExtent
        height: root.referenceActive ? root.popupHeight
            : root.vertical ? root.parallelExtent : root.depthExtent
        x: root.referenceActive ? root.glassEnd.x - root.x
            : root.edge === "left" ? (-width - 5) * (1 - root.revealProgress)
            : root.edge === "right" ? 5 * (1 - root.revealProgress) : 0
        y: root.referenceActive ? root.glassEnd.y - root.y
            : root.edge === "top" ? (-height - 5) * (1 - root.revealProgress)
            : root.edge === "bottom" ? 5 * (1 - root.revealProgress) : 0
        opacity: root.referenceActive ? glassMotion.contentOpacity : root.revealProgress
        enabled: !root.referenceActive || opacity > 0
        transform: Matrix4x4 {
            matrix: root.referenceActive ? Qt.matrix4x4() : root.deformMatrix
        }

        LiquidSurface {
            id: innerSurface

            x: 7
            y: 7
            width: root.vertical ? root.popupWidth - 14 : parent.width - 14
            height: root.vertical ? parent.height - 14 : root.popupHeight - 14
            radius: Appearance.smallRadius
            visible: !root.referenceActive
            surfaceColor: Appearance.popupSurfaceColor
            sampleWallpaper: true
            transformProgress: root.revealProgress
            liquidOpacity: Theme.darkMode ? 0.23 : 0.46
            opacity: drawingLiquidGlass || !ShellSettings.glassEnabled
                ? 1 : Appearance.popupGlassTintOpacity
            border.width: 1
            border.color: Appearance.barLayer0Border

            Behavior on opacity {
                NumberAnimation { duration: Appearance.fastDuration }
            }
        }

        ColumnLayout {
            id: popupLayout

            visible: root.currentPanelComponent === null
            x: Appearance.px(21)
            y: Appearance.px(18)
            width: parent.width - Appearance.px(42)
            spacing: Appearance.spacingSmall

            PopupHeader {
                useBarPalette: true
                icon: root.popupIcon
                iconColor: Appearance.barLayer1Text
                iconSize: Appearance.px(18)
                title: root.popupTitle
                titleColor: Appearance.barLayer1Text
                titleFontSize: Appearance.fontSize + Appearance.px(2)
                dividerSpacing: Appearance.px(8)
                onCloseClicked: root.close()
            }

            Repeater {
                model: root.popupRows

                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: Appearance.px(7)

                    AppText {
                        text: modelData.icon
                        color: Appearance.barLayer1Text
                        font {
                            family: Appearance.iconFontFamily
                            weight: Font.Normal
                            pixelSize: Appearance.fontSize + Appearance.px(3)
                        }
                    }

                    AppText {
                        Layout.fillWidth: true
                        text: modelData.label
                        color: Appearance.barLayer1Text
                        elide: Text.ElideRight
                        font {
                            family: Appearance.fontFamily
                            pixelSize: Appearance.fontSize
                        }
                    }

                    AppText {
                        text: modelData.value
                        color: Appearance.barSubtext
                        font {
                            family: Appearance.fontFamily
                            pixelSize: Appearance.smallFontSize
                        }
                    }
                }
            }

        }

        Loader {
            id: dedicatedPanelLoader

            active: root.currentPanelComponent !== null
                && (root.shown || root.revealProgress > 0)
            asynchronous: false
            sourceComponent: root.currentPanelComponent
            anchors {
                top: innerSurface.top
                bottom: innerSurface.bottom
                left: innerSurface.left
                margins: 1
            }
            // Weather is much wider than the other panels. Construct it at
            // its final width and let the popup clip/reveal it while growing;
            // otherwise every child is relaid out on every animation frame.
            width: root.page === "weather"
                ? Math.max(
                    innerSurface.width - 2,
                    Appearance.px(850) - 16)
                : Math.max(0, innerSurface.width - 2)
        }

    }
}
