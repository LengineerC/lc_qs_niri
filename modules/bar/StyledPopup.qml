pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services
import "." as CalendarWidgets

// Horizontal adaptation of Caelestia's popouts/ClipWrapper + Wrapper.
// This item must live in the same layer-shell window as the bar.
Item {
    id: root

    readonly property Item popupMaskItem: root
    readonly property int surfaceRadius: Appearance.featureRadius
    readonly property bool pointerInside: popupHover.hovered
        || page === "tray"
            && (dedicatedPanelLoader.item?.menuContainsMouse ?? false)
    readonly property int moveDuration: ShellSettings.animationDuration
    readonly property var moveCurve: ShellSettings.popupBezierCurve
    readonly property bool geometryAnimationRunning:
        popupWidthAnimation.running || popupHeightAnimation.running
    readonly property bool resourceTransition: page === "resources"
        && (popupRevealAnimation.running || geometryAnimationRunning || popupPositionAnimation.running)
    property bool weeklyView: false
    property date calendarDate: new Date()
    readonly property bool weeklyCalendar: page === "calendar" && weeklyView
    readonly property bool centered: weeklyCalendar && ShellSettings.calendarCentered
    readonly property bool systemPage: page === "system"
    readonly property bool fixedPanelSize: systemPage || page === "resources"
        || page === "launcher" || page === "calendar"
        || page === "notifications" || page === "clipboard" || page === "battery"
        || page === "media" || page === "power" || page === "tray"
    readonly property real pixelRatio: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property bool vertical: ShellSettings.barVertical
    readonly property string edge: ShellSettings.barPosition
    // The original animation runs in bar-relative axes: parallel (old X)
    // and inward (old Y). Only map those axes to the selected screen edge.
    property real parallelPosition: targetX
    property real parallelExtent: vertical ? popupHeight : popupWidth
    readonly property real targetDepth: vertical ? popupWidth : popupHeight
    property real depthExtent: targetDepth
    property real resourceStartDepth: 0
    readonly property real shadowDepth: page === "resources" && (shown || revealProgress > 0)
        ? Math.max(targetDepth, depthExtent, geometryAnimationRunning ? resourceStartDepth : 0)
        : vertical ? width : height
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
    // Freeze the trigger's center while the popup is open. Dynamic bar
    // modules (especially media metadata) may resize or move without dragging
    // an already visible panel along with them.
    property real anchorCenterX: NaN
    property real anchorCenterY: NaN
    property string outputName: ""
    property string page: ""
    property bool shown: false
    property bool blobAvailable: true
    property real offsetScale: shown ? 0 : 1
    property var deformMatrix
    readonly property real revealProgress: {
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
        case "calendar": return weeklyView ? weeklyPanelComponent : calendarPanelComponent;
        case "clipboard": return clipboardPanelComponent;
        case "notifications": return notificationPanelComponent;
        case "tray": return trayPanelComponent;
        case "media": return mediaPanelComponent;
        default: return null;
        }
    }
    readonly property int popupWidth: {
        const preferred = Appearance.px(weeklyCalendar ? 950 : popupBaseWidth);
        if ((page !== "weather" && page !== "launcher" && page !== "calendar") || !parent)
            return preferred;
        return Math.max(1, Math.min(preferred,
            parent.width - (vertical ? Appearance.barHeight : 0)));
    }
    readonly property int popupHeight: {
        if (page === "launcher") {
            const availableHeight =
                (parent?.height ?? Appearance.px(720))
                    - Appearance.barHeight - Appearance.px(8);
            return Math.max(1, Math.min(Appearance.px(600), availableHeight));
        }
        if (page === "resources") {
            return Math.min(Appearance.px(760),
                Math.max(Appearance.px(520),
                    (parent?.height ?? Appearance.px(800))
                        - Appearance.barHeight - Appearance.px(8)));
        }
        if (systemPage) {
            return Math.min(Appearance.px(800),
                (parent?.height ?? Appearance.px(760))
                    - Appearance.barHeight - Appearance.px(8),
                loadedPanelHeight(420) + 16);
        }
        if (page === "battery")
            return loadedPanelHeight(390) + 16;
        if (page === "power")
            return loadedPanelHeight(480) + 16;
        if (page === "weather")
            return loadedPanelHeight(430) + 16;
        if (page === "calendar")
            return Math.max(1, Math.min(Appearance.px(weeklyCalendar ? 700 : 482),
                (parent?.height ?? Appearance.px(760))
                    - (vertical ? 0 : Appearance.barHeight) - Appearance.px(8)));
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

    x: contentPosition(centered ? ((parent?.width ?? width) - width
        + (edge === "left" ? Appearance.barHeight : edge === "right" ? -Appearance.barHeight : 0)) / 2
        : !vertical ? parallelPosition
        : edge === "left" ? Appearance.barHeight
        : (parent?.width ?? 0) - Appearance.barHeight - width)
    y: contentPosition(centered ? ((parent?.height ?? height) - height
        + (edge === "top" ? Appearance.barHeight : edge === "bottom" ? -Appearance.barHeight : 0)) / 2
        : vertical ? parallelPosition
        : edge === "top" ? Appearance.barHeight
        : (parent?.height ?? 0) - Appearance.barHeight - height)
    width: vertical ? depthExtent * revealProgress : parallelExtent
    height: vertical ? parallelExtent : depthExtent * revealProgress
    visible: width > 0 && revealProgress > 0
    clip: true

    Rectangle {
        anchors.fill: parent
        visible: !root.blobAvailable
        radius: root.surfaceRadius
        color: Appearance.barSurfaceColor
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

    function contentPosition(position) {
        return systemPage || page === "calendar"
            ? Math.round(position * pixelRatio) / pixelRatio : position;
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

        // The shared loader can change source before its other bindings update
        // on a page switch. Always incubate the monitor asynchronously here.
        Loader {
            asynchronous: true
            // Cache only during motion so the text renders directly at rest.
            layer.enabled: root.resourceTransition
            layer.smooth: true

            sourceComponent: ResourcePanel {
                id: monitor

                // Wait for every axis to settle before collecting processes.
                // Keep rows through dismissal until the loader releases them.
                Timer {
                    interval: 0
                    running: !monitor.active && root.page === "resources" && root.shown
                        && root.revealProgress >= 1 && !root.resourceTransition
                    onTriggered: monitor.active = true
                }
                onCloseRequested: root.close()
            }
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
            active: root.shown && root.revealProgress >= 1 && !root.geometryAnimationRunning
                && !LockService.locked && root.Window.window?.visible === true
            finalContentWidth: Math.max(1, root.popupWidth - 16)
            onCloseRequested: root.close()
        }
    }

    Component {
        id: calendarPanelComponent

        CalendarWidgets.ClockCalendar {
            selected: root.calendarDate
            onWeekRequested: day => {
                root.calendarDate = day;
                root.weeklyView = true;
            }
            onCloseRequested: root.close()
        }
    }

    Component {
        id: weeklyPanelComponent

        CalendarWidgets.WeeklyCalendar {
            anchorDay: root.calendarDate
            onMonthRequested: day => {
                root.calendarDate = day;
                root.weeklyView = false;
            }
            onCloseRequested: root.close()
        }
    }

    Component {
        id: clipboardPanelComponent

        ClipboardPanel {
            panelOpen: root.shown
            onCloseRequested: root.close()
        }
    }

    Component {
        id: notificationPanelComponent

        NotificationPanel {
            active: root.shown && root.revealProgress >= 1 && !root.geometryAnimationRunning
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
            visualizerActive: root.shown && root.revealProgress >= 1 && !LockService.locked
            onCloseRequested: root.close()
        }
    }

    function showFor(target, pageName, weekly = false) {
        if (shown && anchorItem === target && page === pageName) {
            close();
            return;
        }

        if (pageName === "calendar") {
            calendarDate = new Date();
            weeklyView = weekly;
        }
        if (pageName === "resources")
            resourceStartDepth = vertical ? width : height;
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
    }

    function close() {
        shown = false;
    }

    Connections {
        target: I18n

        function onLanguageChanged() {
            if (root.page)
                root.configure(root.page);
        }
    }

    Behavior on offsetScale {
        NumberAnimation {
            id: popupRevealAnimation
            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.moveCurve
        }
    }

    Behavior on parallelPosition {
        enabled: root.revealProgress > 0
        NumberAnimation {
            id: popupPositionAnimation
            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.moveCurve
        }
    }

    Behavior on parallelExtent {
        enabled: root.revealProgress > 0
        NumberAnimation {
            id: popupWidthAnimation

            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.moveCurve
        }
    }

    Behavior on depthExtent {
        enabled: root.revealProgress > 0
        NumberAnimation {
            id: popupHeightAnimation

            duration: root.moveDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.moveCurve
        }
    }

    Item {
        id: popupContent

        width: root.vertical ? root.depthExtent : root.parallelExtent
        height: root.vertical ? root.parallelExtent : root.depthExtent
        x: root.contentPosition(root.edge === "left" ? (-width - 5) * (1 - root.revealProgress)
            : root.edge === "right" ? 5 * (1 - root.revealProgress) : 0)
        y: root.contentPosition(root.edge === "top" ? (-height - 5) * (1 - root.revealProgress)
            : root.edge === "bottom" ? 5 * (1 - root.revealProgress) : 0)
        opacity: root.revealProgress
        transform: Matrix4x4 {
            matrix: root.systemPage || ((root.page === "media" || root.page === "launcher"
                    || root.page === "calendar")
                    && root.revealProgress >= 1
                    && !root.geometryAnimationRunning)
                ? Qt.matrix4x4() : root.deformMatrix
        }

        Item {
            id: panelBounds

            x: root.contentPosition(8)
            y: root.contentPosition(8)
            width: root.vertical ? root.popupWidth - 16 : parent.width - 16
            height: root.vertical && !root.fixedPanelSize
                ? parent.height - 16 : root.popupHeight - 16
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
                top: panelBounds.top
                bottom: panelBounds.bottom
                left: panelBounds.left
            }
            // Lay out the wider panels at their final size while the popup reveals them.
            width: root.page === "weather" || root.fixedPanelSize
                ? Math.max(0, root.popupWidth - 16)
                : Math.max(0, panelBounds.width)
        }

    }
}
