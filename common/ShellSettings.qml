pragma Singleton
pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import "ThemeColors.js" as ThemeColors
import "ClockFormat.js" as ClockFormat
import "SpotlightSearch.js" as SpotlightSearch

Singleton {
    id: root

    property bool showActiveWindowIcon: true
    property bool showEmptyWorkspaces: true
    property bool overviewBlurEnabled: true
    // Null lets the first run adopt the existing Niri layout setting.
    property var niriEmptyWorkspaceAboveFirst: null
    // circle, dots
    property string workspaceIndicatorStyle: "circle"
    property bool barFrostedGlass: false
    property bool monochromeAppIcons: true
    readonly property bool monochromeAppIconsActive:
        barFrostedGlass && monochromeAppIcons
    property bool shadowEnabled: true
    property int shadowBlurRadius: 18
    property real shadowOpacity: 0.45
    property int shadowOffsetY: 4
    property bool screenCornersEnabled: true
    property bool barCornersEnabled: true
    property string screenCornerColor: "#000000"
    property int animationDuration: 500
    property real popupBezierX1: 0.38
    property real popupBezierY1: 1.21
    property real popupBezierX2: 0.22
    property real popupBezierY2: 1.00
    property string barFontFamily: "JetBrainsMono Nerd Font"
    property string monospaceFontFamily: "monospace"
    property int fontWeight: Font.Normal
    property int barFontSize: 13
    property real scale: 1.00
    property string language: "zh_CN"
    property string spotlightSearchEngine: SpotlightSearch.engineFor().id
    property string timeFormat: "HH:mm"
    readonly property bool use12HourClock: ClockFormat.isTwelveHour(timeFormat)
    property string dateFormat: "MMM dd ddd"
    // "group" centers the complete middle row; "clock" pins the clock's
    // midpoint to the Bar midpoint.
    property string barPosition: "top"
    readonly property bool barVertical: barPosition === "left" || barPosition === "right"
    property string barCenterAlignment: "group"
    // -1 follows the active locale; 0/1/6 use JS weekday numbering.
    property bool calendarCentered: false
    property bool calendarStrongGrid: false
    property int calendarHourOpacity: 50
    property int calendarDayOpacity: 90
    property int calendarWeekStart: -1
    property int clipboardMaxEntryMb: 10
    property int clipboardMaxEntries: 100
    property bool doNotDisturb: false
    property bool lockOnStartup: false
    property string wallpaperDirectory: ""
    property bool wallpaperAutoTheme: true
    property string customThemeColor: ""
    property var themeColorOverrides: ({ light: {}, dark: {} })
    property bool desktopSpectrumEnabled: true
    property string desktopSpectrumStyle: "bars"
    property string wallpaperFillMode: "PreserveAspectCrop"
    property string wallpaperTransition: "random"
    property bool showCpuUsage: true
    property bool showMemoryUsage: true
    property bool showCpuTemperature: false
    property bool dockEnabled: false
    property bool dockAutoHide: false
    property int dockAnimationDuration: 200
    property string dockPosition: "bottom"
    property int dockIconSize: 42
    property real dockMagnification: 1.28
    property bool dockMagnificationEnabled: true
    property bool dockShowRunning: true
    property var dockPinnedApps: []
    property var pinnedTrayItemIds: []
    property var trayItemOrderKeys: []
    property string userAvatarPath: ""
    property string weatherLocationName: "上海"
    property real weatherLatitude: 31.2304
    property real weatherLongitude: 121.4737
    property var sidebarModuleOrder: defaultSidebarModuleOrder()

    property bool ready: false
    property bool storageReady: false
    property bool applyingState: false

    readonly property string stateDirectory: stripFileProtocol(
        StandardPaths.standardLocations(StandardPaths.StateLocation)[0])
        + "/lc_qs_niri"
    readonly property string settingsFilePath: stateDirectory + "/settings.json"
    readonly property string sidebarTasksFilePath:
        stateDirectory + "/sidebar-tasks.json"
    readonly property var popupBezierCurve: [
        popupBezierX1, popupBezierY1,
        popupBezierX2, popupBezierY2,
        1, 1
    ]

    function setClockCycle(twelve) {
        timeFormat = ClockFormat.withHourCycle(timeFormat, twelve);
    }

    function stripFileProtocol(path) {
        return String(path).replace(/^file:\/\//, "");
    }

    function desktopSpectrumStyles() {
        return ["bars", "mirror", "line", "wave", "dots", "area", "circular",
            "particles", "spectrum", "waveSpectrum", "aurora", "ring",
            "curve-outline", "curve-filled"];
    }

    function clamped(value, minimum, maximum) {
        return Math.max(minimum, Math.min(maximum, Number(value)));
    }

    function defaultSidebarModuleOrder() {
        return [
            "fastfetch",
            "focusTimer",
            "todo",
            "quickNote",
            "dayProgress"
        ];
    }

    function sanitizedSidebarModuleOrder(value) {
        const validModules = defaultSidebarModuleOrder();
        const result = [];

        if (Array.isArray(value)) {
            for (const entry of value) {
                const moduleKey = String(entry);
                if (validModules.indexOf(moduleKey) >= 0
                        && result.indexOf(moduleKey) < 0) {
                    result.push(moduleKey);
                }
            }
        }

        for (const moduleKey of validModules) {
            if (result.indexOf(moduleKey) < 0)
                result.push(moduleKey);
        }
        return result;
    }

    function sanitizedTrayItemIds(value) {
        const result = [];
        if (!Array.isArray(value))
            return result;

        for (const entry of value) {
            const itemId = String(entry ?? "").trim().slice(0, 512);
            if (itemId && result.indexOf(itemId) < 0)
                result.push(itemId);
            if (result.length >= 64)
                break;
        }
        return result;
    }

    function sanitizedDockPinnedApps(value) {
        const result = [];
        if (!Array.isArray(value))
            return result;
        for (const entry of value) {
            const id = String(entry ?? "").trim().slice(0, 512);
            if (id && result.indexOf(id) < 0)
                result.push(id);
            if (result.length >= 64)
                break;
        }
        return result;
    }

    function setDockPinned(pinned, id) {
        const appId = String(id ?? "").trim();
        if (!appId)
            return;
        const next = sanitizedDockPinnedApps(dockPinnedApps);
        const index = next.indexOf(appId);
        if (pinned && index < 0)
            next.push(appId);
        else if (!pinned && index >= 0)
            next.splice(index, 1);
        dockPinnedApps = next;
    }

    function moveDockPinned(source, target) {
        const next = sanitizedDockPinnedApps(dockPinnedApps);
        if (source < 0 || source >= next.length || target < 0
                || target >= next.length || source === target)
            return;
        next.splice(target, 0, next.splice(source, 1)[0]);
        dockPinnedApps = next;
    }

    function trayItemId(item) {
        if (typeof item === "string")
            return String(item).trim().slice(0, 512);
        return String(item?.id ?? "").trim().slice(0, 512);
    }

    function trayItemTitle(item) {
        if (typeof item === "string")
            return "";
        return String(item?.title || item?.tooltipTitle || "")
            .trim().slice(0, 512);
    }

    function trayItemKey(item) {
        const itemId = trayItemId(item);
        if (!itemId)
            return "";
        if (typeof item === "string")
            return itemId;

        // Neither Id nor Title is guaranteed to be unique across applications.
        // Keep both fields and never match another application's partial key.
        return "item:" + JSON.stringify([itemId, trayItemTitle(item)]);
    }

    function legacyTrayItemAliases(item) {
        const itemId = trayItemId(item);
        const title = trayItemTitle(item);
        return [itemId, itemId ? "id:" + itemId : "",
            title ? "title:" + title : ""].filter(value => value);
    }

    function trayItemAliases(item) {
        const key = trayItemKey(item);
        if (!key)
            return [];
        if (typeof item === "string")
            return [key];

        // Migrate old settings only when an alias has one active owner.
        // Ambiguous legacy state cannot tell which application was intended.
        const items = SystemTray.items.values;
        const aliases = legacyTrayItemAliases(item).filter(alias =>
            !items.some(other => trayItemKey(other) !== key
                && legacyTrayItemAliases(other).indexOf(alias) >= 0));
        return [key].concat(aliases);
    }

    function trayItemListIndex(list, item) {
        for (const alias of trayItemAliases(item)) {
            const index = list.indexOf(alias);
            if (index >= 0)
                return index;
        }
        return -1;
    }

    function trayItemPinned(item) {
        return trayItemListIndex(pinnedTrayItemIds, item) >= 0;
    }

    function setTrayItemPinned(item, pinned) {
        const key = trayItemKey(item);
        if (!key)
            return;

        const next = pinnedTrayItemIds.slice();
        const aliases = trayItemAliases(item);
        let firstIndex = next.length;
        let found = false;
        for (let index = next.length - 1; index >= 0; --index) {
            if (aliases.indexOf(next[index]) < 0)
                continue;
            firstIndex = Math.min(firstIndex, index);
            next.splice(index, 1);
            found = true;
        }
        if (pinned)
            next.splice(found ? firstIndex : next.length, 0, key);
        if (found === pinned
                && JSON.stringify(next)
                    === JSON.stringify(pinnedTrayItemIds))
            return;
        pinnedTrayItemIds = sanitizedTrayItemIds(next);
    }

    function toggleTrayItemPinned(item) {
        setTrayItemPinned(item, !trayItemPinned(item));
    }

    function orderedTrayItems(items) {
        const values = items?.slice ? items.slice() : [];
        const nativeOrder = values.slice();
        values.sort((left, right) => {
            const leftIndex = trayItemListIndex(trayItemOrderKeys, left);
            const rightIndex = trayItemListIndex(trayItemOrderKeys, right);
            if (leftIndex >= 0 && rightIndex >= 0)
                return leftIndex - rightIndex;
            if (leftIndex >= 0)
                return -1;
            if (rightIndex >= 0)
                return 1;
            return nativeOrder.indexOf(left) - nativeOrder.indexOf(right);
        });
        return values;
    }

    function setTrayItemOrder(items) {
        if (!items?.slice)
            return;
        const activeKeys = [];
        for (const item of items) {
            const key = trayItemKey(item);
            if (key && activeKeys.indexOf(key) < 0)
                activeKeys.push(key);
        }
        const inactiveKeys = trayItemOrderKeys.filter(savedKey =>
            activeKeys.indexOf(savedKey) < 0
            && !items.some(item =>
                trayItemAliases(item).indexOf(savedKey) >= 0));
        const next = sanitizedTrayItemIds(
            activeKeys.concat(inactiveKeys));
        if (JSON.stringify(next) !== JSON.stringify(trayItemOrderKeys))
            trayItemOrderKeys = next;
    }

    function moveTrayItem(items, sourceIndex, targetIndex) {
        const ordered = orderedTrayItems(items);
        if (sourceIndex < 0 || sourceIndex >= ordered.length
                || targetIndex < 0 || targetIndex >= ordered.length
                || sourceIndex === targetIndex)
            return;
        const moved = ordered.splice(sourceIndex, 1)[0];
        ordered.splice(targetIndex, 0, moved);
        setTrayItemOrder(ordered);
    }

    function reconcileTrayItems(items) {
        if (!items?.slice)
            return;
        const values = items.slice();

        function canonicalized(list) {
            const next = list.filter(savedKey => {
                const owners = values.filter(item =>
                    legacyTrayItemAliases(item).indexOf(savedKey) >= 0);
                return new Set(owners.map(item => trayItemKey(item))).size <= 1;
            });
            for (const item of values) {
                const key = trayItemKey(item);
                const aliases = trayItemAliases(item);
                let firstIndex = next.length;
                let found = false;
                for (let index = next.length - 1; index >= 0; --index) {
                    if (aliases.indexOf(next[index]) < 0)
                        continue;
                    firstIndex = Math.min(firstIndex, index);
                    next.splice(index, 1);
                    found = true;
                }
                if (found)
                    next.splice(firstIndex, 0, key);
            }
            return sanitizedTrayItemIds(next);
        }

        const pinned = canonicalized(pinnedTrayItemIds);
        if (JSON.stringify(pinned)
                !== JSON.stringify(pinnedTrayItemIds))
            pinnedTrayItemIds = pinned;

        let order = canonicalized(trayItemOrderKeys);
        if (order.length === 0 && values.length > 0)
            order = values.map(item => trayItemKey(item));
        order = sanitizedTrayItemIds(order);
        if (JSON.stringify(order) !== JSON.stringify(trayItemOrderKeys))
            trayItemOrderKeys = order;
    }

    function scheduleSave() {
        if (ready && storageReady && !applyingState)
            saveTimer.restart();
    }

    function save() {
        if (!storageReady || applyingState)
            return;

        settingsStorage.setText(JSON.stringify({
            version: 32,
            showActiveWindowIcon: showActiveWindowIcon,
            showEmptyWorkspaces: showEmptyWorkspaces,
            overviewBlurEnabled: overviewBlurEnabled,
            niriEmptyWorkspaceAboveFirst: niriEmptyWorkspaceAboveFirst,
            workspaceIndicatorStyle: workspaceIndicatorStyle,
            barFrostedGlass: barFrostedGlass,
            monochromeAppIcons: monochromeAppIcons,
            shadowEnabled: shadowEnabled,
            shadowBlurRadius: shadowBlurRadius,
            shadowOpacity: shadowOpacity,
            shadowOffsetY: shadowOffsetY,
            screenCornersEnabled: screenCornersEnabled,
            barCornersEnabled: barCornersEnabled,
            screenCornerColor: screenCornerColor,
            animationDuration: animationDuration,
            popupBezier: [
                popupBezierX1, popupBezierY1,
                popupBezierX2, popupBezierY2
            ],
            barFontFamily: barFontFamily,
            monospaceFontFamily: monospaceFontFamily,
            fontWeight: fontWeight,
            barFontSize: barFontSize,
            scale: scale,
            language: language,
            spotlightSearchEngine: spotlightSearchEngine,
            timeFormat: timeFormat,
            dateFormat: dateFormat,
            barPosition: barPosition,
            barCenterAlignment: barCenterAlignment,
            calendarCentered: calendarCentered,
            calendarStrongGrid: calendarStrongGrid,
            calendarHourOpacity: calendarHourOpacity,
            calendarDayOpacity: calendarDayOpacity,
            calendarWeekStart: calendarWeekStart,
            clipboardMaxEntryMb: clipboardMaxEntryMb,
            clipboardMaxEntries: clipboardMaxEntries,
            doNotDisturb: doNotDisturb,
            lockOnStartup: lockOnStartup,
            wallpaperDirectory: wallpaperDirectory,
            wallpaperAutoTheme: wallpaperAutoTheme,
            customThemeColor: customThemeColor,
            themeColorOverrides: themeColorOverrides,
            desktopSpectrumEnabled: desktopSpectrumEnabled,
            desktopSpectrumStyle: desktopSpectrumStyle,
            wallpaperFillMode: wallpaperFillMode,
            wallpaperTransition: wallpaperTransition,
            showCpuUsage: showCpuUsage,
            showMemoryUsage: showMemoryUsage,
            showCpuTemperature: showCpuTemperature,
            dockEnabled: dockEnabled,
            dockAutoHide: dockAutoHide,
            dockAnimationDuration: dockAnimationDuration,
            dockPosition: dockPosition,
            dockIconSize: dockIconSize,
            dockMagnification: dockMagnification,
            dockMagnificationEnabled: dockMagnificationEnabled,
            dockShowRunning: dockShowRunning,
            dockPinnedApps: dockPinnedApps,
            pinnedTrayItemIds: pinnedTrayItemIds,
            trayItemOrderKeys: trayItemOrderKeys,
            userAvatarPath: userAvatarPath,
            weatherLocationName: weatherLocationName,
            weatherLatitude: weatherLatitude,
            weatherLongitude: weatherLongitude,
            sidebarModuleOrder: sidebarModuleOrder
        }, null, 2));
    }

    function applySavedSettings(data) {
        applyingState = true;
        let needsMigration = false;
        try {
            const state = JSON.parse(data);
            if (state.version !== 32 || "launchpadBackgroundMode" in state
                    || "launcherUseSpotlight" in state)
                needsMigration = true;
            if (typeof state.showActiveWindowIcon === "boolean")
                showActiveWindowIcon = state.showActiveWindowIcon;
            if (typeof state.showEmptyWorkspaces === "boolean")
                showEmptyWorkspaces = state.showEmptyWorkspaces;
            else
                needsMigration = true;
            overviewBlurEnabled = state.overviewBlurEnabled !== false;
            niriEmptyWorkspaceAboveFirst = typeof state.niriEmptyWorkspaceAboveFirst === "boolean"
                ? state.niriEmptyWorkspaceAboveFirst : null;
            if (["circle", "dots"].indexOf(
                    state.workspaceIndicatorStyle) >= 0) {
                workspaceIndicatorStyle = state.workspaceIndicatorStyle;
            } else {
                needsMigration = true;
            }
            if (typeof state.barFrostedGlass === "boolean")
                barFrostedGlass = state.barFrostedGlass;
            else
                needsMigration = true;
            if (typeof state.monochromeAppIcons === "boolean")
                monochromeAppIcons = state.monochromeAppIcons;
            else
                needsMigration = true;
            if (typeof state.shadowEnabled === "boolean")
                shadowEnabled = state.shadowEnabled;
            else
                needsMigration = true;
            if (state.shadowBlurRadius !== undefined)
                shadowBlurRadius = Math.round(clamped(
                    state.shadowBlurRadius, 0, 48));
            else
                needsMigration = true;
            if (state.shadowOpacity !== undefined)
                shadowOpacity = clamped(state.shadowOpacity, 0, 0.9);
            else
                needsMigration = true;
            if (state.shadowOffsetY !== undefined)
                shadowOffsetY = Math.round(clamped(
                    state.shadowOffsetY, -12, 24));
            else
                needsMigration = true;
            if (typeof state.screenCornersEnabled === "boolean")
                screenCornersEnabled = state.screenCornersEnabled;
            else
                needsMigration = true;
            if (typeof state.barCornersEnabled === "boolean") {
                barCornersEnabled = state.barCornersEnabled;
            } else {
                // Older configurations used one switch for both sets of corners.
                barCornersEnabled = screenCornersEnabled;
                needsMigration = true;
            }
            if (typeof state.screenCornerColor === "string"
                    && /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(
                        state.screenCornerColor)) {
                screenCornerColor = state.screenCornerColor;
            } else {
                needsMigration = true;
            }
            if (state.animationDuration !== undefined)
                animationDuration = Math.round(clamped(
                    state.animationDuration, 100, 1200));

            if (Array.isArray(state.popupBezier)
                    && state.popupBezier.length >= 4) {
                popupBezierX1 = clamped(state.popupBezier[0], 0, 1);
                popupBezierY1 = clamped(state.popupBezier[1], -0.5, 2);
                popupBezierX2 = clamped(state.popupBezier[2], 0, 1);
                popupBezierY2 = clamped(state.popupBezier[3], -0.5, 2);
            }

            if (typeof state.barFontFamily === "string"
                    && state.barFontFamily.trim())
                barFontFamily = state.barFontFamily.trim();
            if (typeof state.monospaceFontFamily === "string"
                    && state.monospaceFontFamily.trim())
                monospaceFontFamily = state.monospaceFontFamily.trim();
            else
                needsMigration = true;
            if ([
                    Font.Normal,
                    Font.Medium,
                    Font.DemiBold,
                    Font.Bold
                ].indexOf(Number(state.fontWeight)) >= 0) {
                fontWeight = Number(state.fontWeight);
            } else {
                needsMigration = true;
            }
            if (state.calendarCentered !== undefined)
                calendarCentered = Boolean(state.calendarCentered);
            if (state.calendarStrongGrid !== undefined)
                calendarStrongGrid = Boolean(state.calendarStrongGrid);
            if (state.calendarHourOpacity !== undefined)
                calendarHourOpacity = Math.round(clamped(state.calendarHourOpacity, 10, 100));
            if (state.calendarDayOpacity !== undefined)
                calendarDayOpacity = Math.round(clamped(state.calendarDayOpacity, 10, 100));
            if (state.barFontSize !== undefined)
                barFontSize = Math.round(clamped(state.barFontSize, 9, 24));
            if (state.scale !== undefined)
                scale = clamped(state.scale, 0.75, 1.5);
            if (state.language === "zh_CN" || state.language === "en_US")
                language = state.language;
            else
                needsMigration = true;
            spotlightSearchEngine = SpotlightSearch.engineFor(state.spotlightSearchEngine).id;
            if (spotlightSearchEngine !== state.spotlightSearchEngine)
                needsMigration = true;
            if (typeof state.timeFormat === "string"
                    && state.timeFormat.trim())
                timeFormat = state.timeFormat.trim().slice(0, 64);
            else
                needsMigration = true;
            if (typeof state.dateFormat === "string"
                    && state.dateFormat.trim())
                dateFormat = state.dateFormat.trim().slice(0, 64);
            else
                needsMigration = true;
            if (["top", "bottom", "left", "right"].indexOf(state.barPosition) >= 0)
                barPosition = state.barPosition;
            else
                needsMigration = true;
            if (["group", "clock"].indexOf(
                    state.barCenterAlignment) >= 0) {
                barCenterAlignment = state.barCenterAlignment;
            } else {
                needsMigration = true;
            }
            if ([-1, 0, 1, 6].indexOf(
                    Number(state.calendarWeekStart)) >= 0) {
                calendarWeekStart = Number(state.calendarWeekStart);
            } else {
                needsMigration = true;
            }
            if (state.clipboardMaxEntryMb !== undefined)
                clipboardMaxEntryMb = Math.round(clamped(
                    state.clipboardMaxEntryMb, 1, 100));
            else
                needsMigration = true;
            if (state.clipboardMaxEntries !== undefined)
                clipboardMaxEntries = Math.round(clamped(
                    state.clipboardMaxEntries, 10, 500));
            else
                needsMigration = true;
            if (typeof state.doNotDisturb === "boolean")
                doNotDisturb = state.doNotDisturb;
            else
                needsMigration = true;
            if (typeof state.lockOnStartup === "boolean")
                lockOnStartup = state.lockOnStartup;
            else
                needsMigration = true;
            if (typeof state.wallpaperDirectory === "string")
                wallpaperDirectory = state.wallpaperDirectory;
            else
                needsMigration = true;
            if (typeof state.wallpaperAutoTheme === "boolean")
                wallpaperAutoTheme = state.wallpaperAutoTheme;
            else
                needsMigration = true;
            customThemeColor = ThemeColors.hex(state.customThemeColor);
            const overrides = ThemeColors.sanitizedOverrides(state.themeColorOverrides);
            if (JSON.stringify(overrides) !== JSON.stringify(themeColorOverrides))
                themeColorOverrides = overrides;
            desktopSpectrumEnabled = state.desktopSpectrumEnabled !== false;
            desktopSpectrumStyle = desktopSpectrumStyles().includes(state.desktopSpectrumStyle)
                ? state.desktopSpectrumStyle : "bars";
            if (typeof state.wallpaperFillMode === "string"
                    && [
                        "Stretch",
                        "PreserveAspectFit",
                        "PreserveAspectCrop",
                        "Tile",
                        "TileVertically",
                        "TileHorizontally",
                        "Pad"
                    ].indexOf(state.wallpaperFillMode) >= 0)
                wallpaperFillMode = state.wallpaperFillMode;
            else
                needsMigration = true;
            if (typeof state.wallpaperTransition === "string"
                    && [
                        "none", "fade", "wipe", "disc", "stripes",
                        "iris", "pixelate", "portal", "random"
                    ].indexOf(state.wallpaperTransition) >= 0)
                wallpaperTransition = state.wallpaperTransition;
            else
                needsMigration = true;
            if (typeof state.showCpuUsage === "boolean")
                showCpuUsage = state.showCpuUsage;
            else
                needsMigration = true;
            if (typeof state.showMemoryUsage === "boolean")
                showMemoryUsage = state.showMemoryUsage;
            else
                needsMigration = true;
            if (typeof state.showCpuTemperature === "boolean")
                showCpuTemperature = state.showCpuTemperature;
            else
                needsMigration = true;
            if (typeof state.dockEnabled === "boolean")
                dockEnabled = state.dockEnabled;
            else
                needsMigration = true;
            dockAutoHide = state.dockAutoHide === true;
            if (typeof state.dockAutoHide !== "boolean")
                needsMigration = true;
            if (typeof state.dockAnimationDuration === "number"
                    && Number.isFinite(state.dockAnimationDuration)) {
                dockAnimationDuration = Math.round(clamped(
                    state.dockAnimationDuration, 40, 600));
                if (dockAnimationDuration !== state.dockAnimationDuration)
                    needsMigration = true;
            } else {
                dockAnimationDuration = 200;
                needsMigration = true;
            }
            if (["top", "bottom", "left", "right"].indexOf(
                    state.dockPosition) >= 0) {
                dockPosition = state.dockPosition;
            } else {
                needsMigration = true;
            }
            if (state.dockIconSize !== undefined)
                dockIconSize = Math.round(clamped(state.dockIconSize, 28, 64));
            else
                needsMigration = true;
            if (state.dockMagnification !== undefined)
                dockMagnification = clamped(state.dockMagnification, 1, 1.8);
            else
                needsMigration = true;
            if (typeof state.dockMagnificationEnabled === "boolean")
                dockMagnificationEnabled = state.dockMagnificationEnabled;
            else
                needsMigration = true;
            if (typeof state.dockShowRunning === "boolean")
                dockShowRunning = state.dockShowRunning;
            else
                needsMigration = true;
            if (Array.isArray(state.dockPinnedApps)) {
                dockPinnedApps = sanitizedDockPinnedApps(state.dockPinnedApps);
                if (JSON.stringify(state.dockPinnedApps)
                        !== JSON.stringify(dockPinnedApps)) {
                    needsMigration = true;
                }
            } else {
                dockPinnedApps = [];
                needsMigration = true;
            }
            if (Array.isArray(state.pinnedTrayItemIds)) {
                const sanitizedIds = sanitizedTrayItemIds(
                    state.pinnedTrayItemIds);
                pinnedTrayItemIds = sanitizedIds;
                if (JSON.stringify(state.pinnedTrayItemIds)
                        !== JSON.stringify(sanitizedIds)) {
                    needsMigration = true;
                }
            } else {
                pinnedTrayItemIds = [];
                needsMigration = true;
            }
            if (Array.isArray(state.trayItemOrderKeys)) {
                const sanitizedOrder = sanitizedTrayItemIds(
                    state.trayItemOrderKeys);
                trayItemOrderKeys = sanitizedOrder;
                if (JSON.stringify(state.trayItemOrderKeys)
                        !== JSON.stringify(sanitizedOrder)) {
                    needsMigration = true;
                }
            } else {
                trayItemOrderKeys = [];
                needsMigration = true;
            }
            if (typeof state.userAvatarPath === "string")
                userAvatarPath = stripFileProtocol(state.userAvatarPath);
            else
                needsMigration = true;
            if (typeof state.weatherLocationName === "string"
                    && state.weatherLocationName.trim())
                weatherLocationName =
                    state.weatherLocationName.trim().slice(0, 120);
            else
                needsMigration = true;
            if (Number.isFinite(Number(state.weatherLatitude)))
                weatherLatitude = clamped(
                    state.weatherLatitude, -90, 90);
            else
                needsMigration = true;
            if (Number.isFinite(Number(state.weatherLongitude)))
                weatherLongitude = clamped(
                    state.weatherLongitude, -180, 180);
            else
                needsMigration = true;
            if (Array.isArray(state.sidebarModuleOrder)) {
                const sanitizedOrder = sanitizedSidebarModuleOrder(
                    state.sidebarModuleOrder);
                sidebarModuleOrder = sanitizedOrder;
                if (JSON.stringify(state.sidebarModuleOrder)
                        !== JSON.stringify(sanitizedOrder)) {
                    needsMigration = true;
                }
            } else {
                needsMigration = true;
            }
        } catch (error) {
            console.warn("ShellSettings: cannot parse settings:", error);
        }
        applyingState = false;
        ready = true;
        if (needsMigration)
            Qt.callLater(() => root.save());
    }

    function resetDefaults() {
        showActiveWindowIcon = true;
        showEmptyWorkspaces = true;
        overviewBlurEnabled = true;
        niriEmptyWorkspaceAboveFirst = false;
        workspaceIndicatorStyle = "circle";
        barFrostedGlass = false;
        monochromeAppIcons = true;
        shadowEnabled = true;
        shadowBlurRadius = 18;
        shadowOpacity = 0.45;
        shadowOffsetY = 4;
        screenCornersEnabled = true;
        barCornersEnabled = true;
        screenCornerColor = "#000000";
        animationDuration = 500;
        popupBezierX1 = 0.38;
        popupBezierY1 = 1.21;
        popupBezierX2 = 0.22;
        popupBezierY2 = 1.00;
        barFontFamily = "JetBrainsMono Nerd Font";
        monospaceFontFamily = "monospace";
        fontWeight = Font.Normal;
        barFontSize = 13;
        scale = 1.00;
        language = "zh_CN";
        spotlightSearchEngine = SpotlightSearch.engineFor().id;
        timeFormat = "HH:mm";
        dateFormat = "MMM dd ddd";
        barPosition = "top";
        barCenterAlignment = "group";
        calendarCentered = false;
        calendarStrongGrid = false;
        calendarHourOpacity = 50;
        calendarDayOpacity = 90;
        calendarWeekStart = -1;
        clipboardMaxEntryMb = 10;
        clipboardMaxEntries = 100;
        doNotDisturb = false;
        lockOnStartup = false;
        wallpaperDirectory = "";
        wallpaperAutoTheme = true;
        customThemeColor = "";
        themeColorOverrides = { light: {}, dark: {} };
        desktopSpectrumEnabled = true;
        desktopSpectrumStyle = "bars";
        wallpaperFillMode = "PreserveAspectCrop";
        wallpaperTransition = "random";
        showCpuUsage = true;
        showMemoryUsage = true;
        showCpuTemperature = false;
        dockEnabled = false;
        dockAutoHide = false;
        dockAnimationDuration = 200;
        dockPosition = "bottom";
        dockIconSize = 42;
        dockMagnification = 1.28;
        dockMagnificationEnabled = true;
        dockShowRunning = true;
        dockPinnedApps = [];
        pinnedTrayItemIds = [];
        trayItemOrderKeys = [];
        userAvatarPath = "";
        weatherLocationName = "上海";
        weatherLatitude = 31.2304;
        weatherLongitude = 121.4737;
        sidebarModuleOrder = defaultSidebarModuleOrder();
        save();
    }

    function load() {
        // Forces singleton construction from shell.qml.
    }

    onShowActiveWindowIconChanged: scheduleSave()
    onShowEmptyWorkspacesChanged: scheduleSave()
    onOverviewBlurEnabledChanged: scheduleSave()
    onNiriEmptyWorkspaceAboveFirstChanged: scheduleSave()
    onWorkspaceIndicatorStyleChanged: scheduleSave()
    onBarFrostedGlassChanged: scheduleSave()
    onMonochromeAppIconsChanged: scheduleSave()
    onShadowEnabledChanged: scheduleSave()
    onShadowBlurRadiusChanged: scheduleSave()
    onShadowOpacityChanged: scheduleSave()
    onShadowOffsetYChanged: scheduleSave()
    onScreenCornersEnabledChanged: scheduleSave()
    onBarCornersEnabledChanged: scheduleSave()
    onScreenCornerColorChanged: scheduleSave()
    onAnimationDurationChanged: scheduleSave()
    onPopupBezierX1Changed: scheduleSave()
    onPopupBezierY1Changed: scheduleSave()
    onPopupBezierX2Changed: scheduleSave()
    onPopupBezierY2Changed: scheduleSave()
    onBarFontFamilyChanged: scheduleSave()
    onMonospaceFontFamilyChanged: scheduleSave()
    onFontWeightChanged: scheduleSave()
    onBarFontSizeChanged: scheduleSave()
    onScaleChanged: scheduleSave()
    onLanguageChanged: scheduleSave()
    onSpotlightSearchEngineChanged: scheduleSave()
    onTimeFormatChanged: scheduleSave()
    onDateFormatChanged: scheduleSave()
    onBarPositionChanged: scheduleSave()
    onBarCenterAlignmentChanged: scheduleSave()
    onCalendarCenteredChanged: scheduleSave()
    onCalendarStrongGridChanged: scheduleSave()
    onCalendarHourOpacityChanged: scheduleSave()
    onCalendarDayOpacityChanged: scheduleSave()
    onCalendarWeekStartChanged: scheduleSave()
    onClipboardMaxEntryMbChanged: scheduleSave()
    onClipboardMaxEntriesChanged: scheduleSave()
    onDoNotDisturbChanged: scheduleSave()
    onLockOnStartupChanged: scheduleSave()
    onWallpaperDirectoryChanged: scheduleSave()
    onWallpaperAutoThemeChanged: scheduleSave()
    onCustomThemeColorChanged: scheduleSave()
    onThemeColorOverridesChanged: scheduleSave()
    onDesktopSpectrumEnabledChanged: scheduleSave()
    onDesktopSpectrumStyleChanged: scheduleSave()
    onWallpaperFillModeChanged: scheduleSave()
    onWallpaperTransitionChanged: scheduleSave()
    onShowCpuUsageChanged: scheduleSave()
    onShowMemoryUsageChanged: scheduleSave()
    onShowCpuTemperatureChanged: scheduleSave()
    onDockEnabledChanged: scheduleSave()
    onDockAutoHideChanged: scheduleSave()
    onDockAnimationDurationChanged: scheduleSave()
    onDockPositionChanged: scheduleSave()
    onDockIconSizeChanged: scheduleSave()
    onDockMagnificationChanged: scheduleSave()
    onDockMagnificationEnabledChanged: scheduleSave()
    onDockShowRunningChanged: scheduleSave()
    onDockPinnedAppsChanged: scheduleSave()
    onPinnedTrayItemIdsChanged: scheduleSave()
    onTrayItemOrderKeysChanged: scheduleSave()
    onUserAvatarPathChanged: scheduleSave()
    onWeatherLocationNameChanged: scheduleSave()
    onWeatherLatitudeChanged: scheduleSave()
    onWeatherLongitudeChanged: scheduleSave()
    onSidebarModuleOrderChanged: scheduleSave()

    Component.onCompleted: directoryProcess.running = true

    Timer {
        id: saveTimer
        interval: 120
        onTriggered: root.save()
    }

    Process {
        id: directoryProcess
        command: ["mkdir", "-p", root.stateDirectory]
        onExited: root.storageReady = true
    }

    FileView {
        id: settingsStorage

        path: root.storageReady ? root.settingsFilePath : "/dev/null"
        watchChanges: true
        printErrors: false

        onFileChanged: reload()
        onLoaded: {
            if (root.storageReady)
                root.applySavedSettings(text());
        }
        onLoadFailed: error => {
            if (!root.storageReady)
                return;
            root.ready = true;
            if (error === FileViewError.FileNotFound)
                Qt.callLater(() => root.save());
        }
    }

    IpcHandler {
        target: "settings"

        function setLanguage(language: string): void {
            if (language === "zh_CN" || language === "en_US")
                root.language = language;
        }

        function setTimeFormat(format: string): void {
            const value = format.trim();
            if (value)
                root.timeFormat = value.slice(0, 64);
        }

        function setDateFormat(format: string): void {
            const value = format.trim();
            if (value)
                root.dateFormat = value.slice(0, 64);
        }

        function setBarPosition(position: string): void {
            if (["top", "bottom", "left", "right"].indexOf(position) >= 0)
                root.barPosition = position;
        }

        function setBarCenterAlignment(mode: string): void {
            if (["group", "clock"].indexOf(mode) >= 0)
                root.barCenterAlignment = mode;
        }

        function setWorkspaceIndicatorStyle(style: string): void {
            if (["circle", "dots"].indexOf(style) >= 0) {
                root.workspaceIndicatorStyle = style;
            }
        }

        function setBarFrostedGlass(enabled: bool): void {
            root.barFrostedGlass = enabled;
        }

        function setMonochromeAppIcons(enabled: bool): void {
            root.monochromeAppIcons = enabled;
        }

        function setTrayItemPinned(itemId: string, pinned: bool): void {
            root.setTrayItemPinned(itemId, pinned);
        }

        function setDockPinned(appId: string, pinned: bool): void {
            root.setDockPinned(pinned, appId);
        }

        function moveDockPinned(source: int, target: int): void {
            root.moveDockPinned(source, target);
        }

        function setFontWeight(weight: int): void {
            if ([
                    Font.Normal,
                    Font.Medium,
                    Font.DemiBold,
                    Font.Bold
                ].indexOf(weight) >= 0) {
                root.fontWeight = weight;
            }
        }

        function setCalendarWeekStart(day: int): void {
            if ([-1, 0, 1, 6].indexOf(day) >= 0)
                root.calendarWeekStart = day;
        }

        function setLockOnStartup(enabled: bool): void {
            root.lockOnStartup = enabled;
        }

        function setWallpaperFillMode(mode: string): void {
            if ([
                    "Stretch",
                    "PreserveAspectFit",
                    "PreserveAspectCrop",
                    "Tile",
                    "TileVertically",
                    "TileHorizontally",
                    "Pad"
                ].indexOf(mode) >= 0)
                root.wallpaperFillMode = mode;
        }

        function setWallpaperTransition(transition: string): void {
            if ([
                    "none", "fade", "wipe", "disc", "stripes",
                    "iris", "pixelate", "portal", "random"
                ].indexOf(transition) >= 0)
                root.wallpaperTransition = transition;
        }

        function setScreenCornerColor(color: string): void {
            if (/^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(color))
                root.screenCornerColor = color;
        }

        function setScreenCornersEnabled(enabled: bool): void {
            root.screenCornersEnabled = enabled;
        }

        function setBarCornersEnabled(enabled: bool): void {
            root.barCornersEnabled = enabled;
        }

        function reset(): void {
            root.resetDefaults();
        }

        function status(): string {
            return JSON.stringify({
                showActiveWindowIcon: root.showActiveWindowIcon,
                showEmptyWorkspaces: root.showEmptyWorkspaces,
                overviewBlurEnabled: root.overviewBlurEnabled,
                niriEmptyWorkspaceAboveFirst: root.niriEmptyWorkspaceAboveFirst,
                workspaceIndicatorStyle: root.workspaceIndicatorStyle,
                barFrostedGlass: root.barFrostedGlass,
                monochromeAppIcons: root.monochromeAppIcons,
                shadowEnabled: root.shadowEnabled,
                shadowBlurRadius: root.shadowBlurRadius,
                shadowOpacity: root.shadowOpacity,
                shadowOffsetY: root.shadowOffsetY,
                screenCornersEnabled: root.screenCornersEnabled,
                barCornersEnabled: root.barCornersEnabled,
                screenCornerColor: root.screenCornerColor,
                animationDuration: root.animationDuration,
                popupBezier: root.popupBezierCurve,
                barFontFamily: root.barFontFamily,
                monospaceFontFamily: root.monospaceFontFamily,
                fontWeight: root.fontWeight,
                barFontSize: root.barFontSize,
                scale: root.scale,
                language: root.language,
                spotlightSearchEngine: root.spotlightSearchEngine,
                timeFormat: root.timeFormat,
                dateFormat: root.dateFormat,
                barPosition: root.barPosition,
                barCenterAlignment: root.barCenterAlignment,
                calendarWeekStart: root.calendarWeekStart,
                clipboardMaxEntryMb: root.clipboardMaxEntryMb,
                clipboardMaxEntries: root.clipboardMaxEntries,
                doNotDisturb: root.doNotDisturb,
                lockOnStartup: root.lockOnStartup,
                wallpaperDirectory: root.wallpaperDirectory,
                wallpaperAutoTheme: root.wallpaperAutoTheme,
                desktopSpectrumEnabled: root.desktopSpectrumEnabled,
                desktopSpectrumStyle: root.desktopSpectrumStyle,
                wallpaperFillMode: root.wallpaperFillMode,
                wallpaperTransition: root.wallpaperTransition,
                showCpuUsage: root.showCpuUsage,
                showMemoryUsage: root.showMemoryUsage,
                showCpuTemperature: root.showCpuTemperature,
                dockEnabled: root.dockEnabled,
                dockAutoHide: root.dockAutoHide,
                dockAnimationDuration: root.dockAnimationDuration,
                dockPosition: root.dockPosition,
                dockIconSize: root.dockIconSize,
                dockMagnification: root.dockMagnification,
                dockMagnificationEnabled: root.dockMagnificationEnabled,
                dockShowRunning: root.dockShowRunning,
                dockPinnedApps: root.dockPinnedApps,
                pinnedTrayItemIds: root.pinnedTrayItemIds,
                trayItemOrderKeys: root.trayItemOrderKeys,
                userAvatarPath: root.userAvatarPath,
                weatherLocationName: root.weatherLocationName,
                weatherLatitude: root.weatherLatitude,
                weatherLongitude: root.weatherLongitude,
                sidebarModuleOrder: root.sidebarModuleOrder
            });
        }
    }
}
