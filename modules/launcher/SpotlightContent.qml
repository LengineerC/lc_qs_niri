pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.common
import qs.common.widgets
import "Calculator.js" as Calculator
import "SpotlightCatalog.js" as Catalog
import "../../common/SpotlightSearch.js" as SpotlightSearch

Item {
    id: root

    required property bool active
    required property real revealProgress
    required property string initialMode
    required property string initialCommand
    required property int requestSerial
    signal closeRequested

    property string mode: "search"
    property string directory: ""
    property var history: []
    property string appLayout: "grid"
    property string appOrder: "smart"
    property bool detailedClipboard: false
    property bool resultCopied: false
    property string feedback: ""
    property string requestKey: ""
    property var response: ({})
    property bool railExpanded: false
    property int railIndex: -1
    property real railProgress: 0
    property real toolPress: 0
    readonly property bool resultsPresented: resultsSurface.visible
    readonly property Item searchRegion: searchSurface
    readonly property Item resultRegion: resultsSurface
    readonly property alias modeButtons: railRepeater
    readonly property int gridColumns: Math.max(1, Math.floor(appGrid.width / Appearance.px(112)))
    readonly property string helperPath: Quickshell.shellPath("scripts/spotlight.py")
    readonly property var searchEngine: SpotlightSearch.engineFor(ShellSettings.spotlightSearchEngine)
    readonly property var calculation: Calculator.calculate(query)

    // Glass mode follows the shell's fixed dark glass palette. Without it,
    // Spotlight follows the regular light/dark theme.
    readonly property bool glassMode: ShellSettings.barFrostedGlass
    readonly property bool dark: glassMode || Theme.darkMode
    readonly property color primaryText: glassMode
        ? "#f5f5f7" : Appearance.layer1Text
    readonly property color secondaryText: glassMode
        ? "#a9abb2" : Appearance.subtext
    readonly property color glassBase: dark ? "#1c1d21" : "#f7f8fa"
    readonly property color white: "#ffffff"
    readonly property color black: "#000000"
    readonly property color surfaceColor: glassMode
        ? Appearance.withAlpha(glassBase, 0.68) : Appearance.layer1
    readonly property color surfaceBorder: glassMode
        ? Appearance.withAlpha(white, 0.12) : Appearance.layer0Border
    readonly property color accentColor: glassMode
        ? Appearance.barPrimary : Appearance.primary
    readonly property color textSelectionColor: glassMode
        ? Appearance.barPrimaryContainer : Appearance.primary
    readonly property color textSelectionTextColor: glassMode
        ? Appearance.barPrimaryContainerText : Theme.palette.m3onPrimary
    readonly property color selectedColor: glassMode
        ? Appearance.barLayer1Active : Appearance.primaryContainer
    readonly property color hoveredColor: glassMode
        ? Appearance.barLayer1Hover
        : Appearance.mix(Appearance.layer1,
            Appearance.primaryContainer, 0.58)
    readonly property color idleResultColor:
        Appearance.withAlpha(hoveredColor, 0)
    readonly property color selectedTextColor: glassMode
        ? Appearance.barLayer0Text : Appearance.primaryContainerText
    readonly property color selectedSecondaryTextColor:
        Appearance.withAlpha(selectedTextColor, 0.72)
    readonly property var applications: {
        const seen = new Set();
        return Array.from(DesktopEntries.applications.values)
            .filter(entry => {
                if (!entry || entry.noDisplay || !entry.name)
                    return false;
                if (seen.has(entry.id))
                    return false;
                seen.add(entry.id);
                return true;
            })
            .sort((first, second) =>
                first.name.localeCompare(second.name, I18n.language));
    }
    readonly property var filteredApplications: {
        const query = root.query.toLocaleLowerCase();
        if (!query)
            return applications;
        return applications.map(entry => ({
            entry: entry,
            score: searchScore(entry, query)
        })).filter(result => result.score >= 0)
            .sort((first, second) => {
                if (first.score !== second.score)
                    return first.score - second.score;
                return first.entry.name.localeCompare(
                    second.entry.name, I18n.language);
            }).map(result => result.entry);
    }
    function searchableText(entry) {
        return [
            entry.name,
            entry.genericName,
            entry.comment,
            entry.id,
            entry.startupClass,
            Array.from(entry.keywords || []).join(" ")
        ].filter(value => value).join(" ").toLocaleLowerCase();
    }

    function searchScore(entry, query) {
        const name = String(entry.name || "").toLocaleLowerCase();
        const genericName = String(
            entry.genericName || "").toLocaleLowerCase();
        const id = String(entry.id || "").toLocaleLowerCase();
        if (name === query)
            return 0;
        if (name.startsWith(query))
            return 10;
        if (genericName.startsWith(query))
            return 20;
        if (id.startsWith(query))
            return 30;
        const nameIndex = name.indexOf(query);
        if (nameIndex >= 0)
            return 40 + nameIndex;
        const searchIndex = searchableText(entry).indexOf(query);
        return searchIndex >= 0 ? 100 + searchIndex : -1;
    }

    readonly property string query: Catalog.literal(searchInput.text.trim())
    readonly property bool isTool: ["calc", "web", "currency", "time", "map"].includes(mode)
    readonly property var results: buildResults()
    readonly property bool panelVisible: mode !== "search" && mode !== "web"
        || (mode === "search" && query.length > 0)
    readonly property bool gridActive: mode === "apps" && appLayout === "grid"
    readonly property var view: gridActive ? appGrid : resultList

    function row(kind, name, subtitle, glyph, value) {
        return { kind, name, genericName: subtitle, glyph, value };
    }

    function catalogRows(entries, kind) {
        return entries.filter(entry => Catalog.matches([entry[0], I18n.tr(entry[1]), entry[3]], query))
            .map(entry => row(kind, I18n.tr(entry[1]), kind === "command" ? "/" + entry[0]
                : I18n.tr(kind === "setting" ? "settings" : "spotlightActions"), entry[2], entry[0]));
    }

    function applicationRows() {
        const apps = filteredApplications.slice();
        if (appOrder === "most-used" || appOrder === "recent" || (!query && appOrder === "smart")) {
            apps.sort((a, b) => {
                const first = usage.records[a.id] ?? {};
                const second = usage.records[b.id] ?? {};
                return appOrder === "recent" ? (second.last ?? 0) - (first.last ?? 0)
                    : (second.count ?? 0) - (first.count ?? 0) || (second.last ?? 0) - (first.last ?? 0);
            });
        } else if (appOrder === "name") {
            apps.sort((a, b) => a.name.localeCompare(b.name, I18n.language));
        }
        return apps.map(entry => ({
            kind: "app", name: entry.name, genericName: entry.genericName || entry.comment,
            icon: entry.icon, value: entry
        }));
    }

    function buildResults() {
        if (mode === "commands")
            return catalogRows(Catalog.commands, "command");
        if (mode === "settings")
            return catalogRows(Catalog.settings, "setting");
        if (mode === "actions")
            return catalogRows(Catalog.actions, "action");
        if (mode === "apps")
            return applicationRows();
        if (mode === "clipboard")
            return ClipboardService.entries
                .filter(entry => Catalog.matches([entry.preview, entry.mime], query))
                .map(entry => Object.assign(row("clipboard", entry.preview
                    || I18n.tr("spotlightImage"), entry.mime, "󰅍", entry.id), {
                        imagePath: entry.kind === "image" ? entry.path : "",
                        genericName: detailedClipboard
                            ? [entry.mime, Math.ceil(entry.size / 1024) + " KiB",
                                entry.timestamp ? new Date(entry.timestamp * 1000).toLocaleString() : ""]
                                .filter(Boolean).join("  ·  ") : ""
                    }));
        if (mode === "files") {
            if (requestKey !== "files:" + query + ":" + directory)
                return [];
            return (response.rows ?? []).map(file => row(file.directory ? "folder" : "file",
                file.name, file.path, file.directory ? "󰉋" : "󰈔", file.path));
        }
        if (mode === "web")
            return [];
        if (mode === "calc")
            return calculation === null ? [] : [calculationRow()];
        if (mode === "time" || mode === "currency") {
            if (requestKey === mode + ":" + query)
                return (response.values ?? []).map(value => row("copy", value,
                    response.detail ?? "", mode === "time" ? "󰥔" : "󰆼", value));
            if (query)
                return [];
            const examples = mode === "time"
                ? [["spotlightNowTemplate", "now to Asia/Shanghai"],
                    ["spotlightTimeTemplate", Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm")
                        + " Asia/Shanghai to America/New_York"]]
                : [["spotlightCurrency", "100 USD to CNY"], ["spotlightCurrency", "100 CNY to EUR"]];
            return examples.map(example => row("example", I18n.tr(example[0]), example[1], "󰏫", example[1]));
        }
        if (mode === "map")
            return [row("map", I18n.tr("spotlightMap"), savedCoordinates, "󰍎", savedCoordinates)];
        if (!query)
            return [];
        const rows = applicationRows().slice(0, 6)
            .concat(catalogRows(Catalog.settings, "setting").slice(0, 2),
                catalogRows(Catalog.actions, "action").slice(0, 2));
        if (calculation !== null)
            rows.unshift(calculationRow());
        rows.push(row("switch", I18n.tr("spotlightFindFiles"), query, "󰈔", "files"),
            row("switch", I18n.tr("spotlightWeb"), query, "󰖟", "web"));
        return rows;
    }

    function calculationRow() {
        return row("copy", calculation, query + "  ·  "
            + I18n.tr(resultCopied ? "spotlightCopied" : "spotlightCopyHint"), "󰃬", calculation);
    }

    readonly property string savedCoordinates: ShellSettings.weatherLatitude.toFixed(5)
        + ", " + ShellSettings.weatherLongitude.toFixed(5)

    function remember() {
        return { mode, text: searchInput.text, directory, index: view.currentIndex };
    }

    function navigate(next, text = "", keepParent = false) {
        if (keepParent)
            history = history.concat(remember());
        else
            history = [];
        setRail(false);
        if (mode !== next && (isTool || ["calc", "web", "currency", "time", "map"].includes(next)))
            toolAnimation.restart();
        mode = next;
        directory = "";
        searchInput.text = text;
        feedback = "";
        resultCopied = false;
        resetSelection();
        if (next === "clipboard")
            ClipboardService.refresh();
        scheduleQuery();
        focusSearch();
    }

    function returnToParent() {
        if (!history.length)
            return false;
        const previous = history[history.length - 1];
        if (isTool)
            toolAnimation.restart();
        history = history.slice(0, -1);
        mode = previous.mode;
        directory = previous.directory;
        searchInput.text = previous.text;
        feedback = "";
        scheduleQuery();
        Qt.callLater(() => select(previous.index));
        return true;
    }

    function setRail(expanded, index = -1) {
        railExpanded = expanded;
        railIndex = index;
        railAnimation.stop();
        railAnimation.from = railProgress;
        railAnimation.to = expanded ? 1 : 0;
        railAnimation.duration = Math.max(1, Math.round(620 * Math.abs(railAnimation.to - railProgress)));
        railAnimation.start();
    }

    function chooseRail(index) {
        navigate(Catalog.rail[index].id);
    }

    function runCommand(name, args = "") {
        const command = Catalog.command(name.toLowerCase());
        if (!command) {
            feedback = I18n.tr("spotlightUnknownCommand");
            return false;
        }
        const action = command[3];
        if (["search", "apps", "files", "clipboard", "commands", "settings", "actions"].includes(action)) {
            navigate(action, args);
        } else if (["calc", "currency", "time", "web", "map"].includes(action)) {
            navigate(action, args, true);
        } else if (Catalog.isPresentation(action)) {
            if (action === "list" || action === "grid")
                appLayout = action;
            else if (action === "compact" || action === "detail")
                detailedClipboard = action === "detail";
            else
                appOrder = action;
            navigate(action === "compact" || action === "detail" ? "clipboard" : "apps", args);
        } else {
            dispatch(action);
        }
        return true;
    }

    function dispatch(action) {
        if (action === "light" || action === "dark") {
            Theme.setMode(action);
            if (searchInput.text.startsWith("/"))
                searchInput.clear();
            return;
        }
        if (action === "map") {
            navigate("map", "", true);
            return;
        }
        closeRequested();
        if (action.startsWith("section-")) {
            Qt.callLater(() => SettingsLauncher.sectionRequested(action.slice(8)));
            return;
        }
        if (action === "overview") {
            Qt.callLater(() => NiriService.toggleOverview());
            return;
        }
        const destinations = {
            monitor: ["systemMonitor", "open"],
            "clipboard-panel": ["clipboard", "open"],
            "open-settings": ["settingsWindow", "open"]
        };
        const target = destinations[action] ?? ["settingsWindow", action];
        Qt.callLater(() => Quickshell.execDetached(
            ["qs", "-p", Quickshell.shellPath("shell.qml"), "ipc", "call", ...target]));
    }

    function launch(entry, keepOpen = false, reveal = false) {
        if (!entry)
            return;
        switch (entry.kind) {
        case "app": {
            const id = entry.value.id;
            const next = Object.assign({}, usage.records);
            next[id] = { count: (next[id]?.count ?? 0) + 1, last: Date.now() };
            usage.records = next;
            usageStorage.setText(JSON.stringify(next));
            closeRequested();
            entry.value.execute();
            break;
        }
        case "setting":
        case "action":
            dispatch(entry.value);
            break;
        case "switch":
            navigate(entry.value, query, true);
            break;
        case "command":
            runCommand(entry.value);
            break;
        case "copy":
            Quickshell.clipboardText = entry.value;
            resultCopied = true;
            feedback = I18n.tr("spotlightCopied");
            break;
        case "clipboard":
            if (!clipboardRestore.running) {
                clipboardRestore.session = requestSerial;
                clipboardRestore.closeOnSuccess = !keepOpen;
                clipboardRestore.exec(["python3", ClipboardService.scriptPath, "copy",
                    ClipboardService.historyDirectory, entry.value]);
            }
            break;
        case "folder":
            if (!reveal) {
                history = history.concat(remember());
                directory = entry.value;
                searchInput.clear();
                scheduleQuery();
                break;
            }
            // A revealed folder uses the same file-manager path as other results.
        case "file":
            if (!fileOperation.running) {
                fileOperation.session = requestSerial;
                fileOperation.closeOnSuccess = !reveal;
                fileOperation.exec(["python3", helperPath, reveal ? "reveal" : "open", entry.value]);
            }
            break;
        case "example":
            searchInput.text = entry.value;
            if (mode === "time")
                scheduleQuery();
            focusSearch();
            break;
        case "map":
            activateMap();
            break;
        }
    }

    function activateMap() {
        const match = query.match(/^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$/);
        if (query && (!match || !WeatherService.setCoordinates(Number(match[1]), Number(match[2])))) {
            feedback = I18n.tr("spotlightBadCoordinates");
            return;
        }
        if (query) {
            feedback = I18n.tr("spotlightCoordinatesSaved");
            return;
        }
        const lat = ShellSettings.weatherLatitude;
        const lon = ShellSettings.weatherLongitude;
        closeRequested();
        Qt.openUrlExternally("https://www.openstreetmap.org/?mlat=" + lat + "&mlon=" + lon
            + "#map=12/" + lat + "/" + lon);
    }

    function launchCurrent(keepOpen = false, reveal = false) {
        if (railExpanded) {
            chooseRail(Math.max(0, railIndex));
            return;
        }
        if (!isTool && /^\/[^\s]+/.test(searchInput.text.trim()) && mode !== "files") {
            const match = searchInput.text.trim().match(/^\/([^\s]+)(?:\s+(.*))?$/);
            if (match)
                runCommand(match[1], match[2] ?? "");
            return;
        }
        if (mode === "web") {
            if (query) {
                closeRequested();
                Qt.openUrlExternally(searchEngine.url + encodeURIComponent(query));
            }
            return;
        }
        if (mode === "currency" && query && (requestKey !== mode + ":" + query || response.error)) {
            startQuery();
            return;
        }
        if (mode === "map") {
            activateMap();
            return;
        }
        launch(results[Math.max(0, view.currentIndex)], keepOpen, reveal);
    }

    function select(index) {
        if (!results.length) {
            view.currentIndex = -1;
            return;
        }
        view.currentIndex = Math.max(0, Math.min(results.length - 1, index));
        view.positionViewAtIndex(view.currentIndex, ListView.Contain);
    }

    function moveSelection(offset) {
        select(Math.max(0, view.currentIndex) + offset);
    }

    function focusSearch() {
        if (active)
            searchInput.forceActiveFocus(Qt.ShortcutFocusReason);
    }

    function resetSelection() {
        select(0);
        view.positionViewAtBeginning();
    }

    function resetSession() {
        if (!active)
            return;
        appLayout = "grid";
        appOrder = "smart";
        detailedClipboard = false;
        navigate(initialMode);
        if (initialCommand)
            runCommand(initialCommand);
        Qt.callLater(focusSearch);
    }

    function handleEscape() {
        if (railExpanded) {
            setRail(false);
        } else if (returnToParent()) {
            return;
        } else if (searchInput.text.length) {
            searchInput.clear();
        } else if (mode !== "search") {
            navigate("search");
        } else {
            closeRequested();
        }
    }

    function handleKey(event) {
        if (DockService.spotlightDragId)
            return true;
        if (searchInput.preeditText.length > 0)
            return false;
        const control = !!(event.modifiers & Qt.ControlModifier);
        const shift = !!(event.modifiers & Qt.ShiftModifier);
        const key = event.key;
        if (control && key >= Qt.Key_0 && key <= Qt.Key_4) {
            if (key === Qt.Key_0)
                navigate("search", isTool ? "" : query);
            else
                chooseRail(key - Qt.Key_1);
        } else if (control && key === Qt.Key_K) {
            navigate("web", query, true);
        } else if (key === Qt.Key_Tab || key === Qt.Key_Backtab
                || (railExpanded && (key === Qt.Key_Left || key === Qt.Key_Right))) {
            const offset = shift || key === Qt.Key_Backtab || key === Qt.Key_Left ? -1 : 1;
            const current = Catalog.rail.findIndex(entry => entry.id === mode);
            if (railExpanded)
                railIndex = (railIndex + offset + Catalog.rail.length) % Catalog.rail.length;
            else
                setRail(true, current >= 0 ? current : offset > 0 ? 0 : Catalog.rail.length - 1);
        } else if (key === Qt.Key_Escape) {
            if (!event.isAutoRepeat)
                handleEscape();
        } else if (key === Qt.Key_Up || key === Qt.Key_Down) {
            moveSelection((key === Qt.Key_Up ? -1 : 1) * (gridActive ? gridColumns : 1));
        } else if (gridActive && !control && (key === Qt.Key_Left || key === Qt.Key_Right)
                && !searchInput.text) {
            moveSelection(key === Qt.Key_Left ? -1 : 1);
        } else if (key === Qt.Key_PageUp || key === Qt.Key_PageDown) {
            moveSelection(key === Qt.Key_PageUp ? -5 : 5);
        } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (!event.isAutoRepeat)
                launchCurrent(shift, control && mode === "files");
        } else if (key === Qt.Key_Delete && mode === "clipboard" && !searchInput.selectedText
                && !searchInput.text) {
            const entry = results[view.currentIndex];
            if (entry && !event.isAutoRepeat)
                ClipboardService.deleteEntry(entry.value);
        } else if (key === Qt.Key_Backspace && !searchInput.text && !event.isAutoRepeat) {
            return returnToParent();
        } else {
            if (railExpanded && event.text && !control)
                setRail(false);
            return false;
        }
        return true;
    }

    function scheduleQuery() {
        queryDelay.stop();
        if (queryProcess.running)
            queryProcess.running = false;
        if (active && ((mode === "files" && (query || directory))
                || (mode === "time" && query)))
            queryDelay.restart();
    }

    function startQuery() {
        if (queryProcess.running || (!query && !(mode === "files" && directory)))
            return;
        const key = mode + ":" + query + (mode === "files" ? ":" + directory : "");
        const args = ["python3", helperPath, mode, query];
        if (mode === "files")
            args.push(directory);
        queryProcess.key = key;
        queryProcess.exec(args);
    }

    onActiveChanged: {
        if (active)
            Qt.callLater(resetSession);
        else {
            setRail(false);
            queryDelay.stop();
            if (queryProcess.running)
                queryProcess.running = false;
        }
    }
    onRequestSerialChanged: if (active) Qt.callLater(resetSession)
    onQueryChanged: Qt.callLater(scheduleQuery)
    Component.onCompleted: if (active) Qt.callLater(resetSession)
    onResultsChanged: Qt.callLater(() => {
        if (view.currentIndex < 0 || view.currentIndex >= results.length)
            select(0);
    })

    PersistentProperties {
        id: usage
        reloadableId: "spotlight-app-usage"
        property var records: ({})
    }

    FileView {
        id: usageStorage
        path: ShellSettings.stateDirectory + "/spotlight-usage.json"
        printErrors: false
        onLoaded: {
            try {
                const records = JSON.parse(text());
                if (records && typeof records === "object" && !Array.isArray(records))
                    usage.records = records;
            } catch (error) {}
        }
    }

    NumberAnimation {
        id: railAnimation
        target: root
        property: "railProgress"
        easing.type: Easing.Linear
    }

    SequentialAnimation {
        id: toolAnimation
        NumberAnimation {
            target: root
            property: "toolPress"
            to: 1
            duration: Math.round(Appearance.fastDuration * 0.35)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "toolPress"
            to: 0
            duration: Appearance.fastDuration
            easing.type: Easing.OutBack
        }
    }

    Timer {
        id: queryDelay
        interval: 180
        onTriggered: root.startQuery()
    }

    Process {
        id: queryProcess
        property string key: ""
        stdout: StdioCollector { id: queryOutput }
        onExited: code => {
            const expected = root.mode + ":" + root.query
                + (root.mode === "files" ? ":" + root.directory : "");
            if (!root.active || key !== expected)
                return;
            try {
                root.response = code === 0 ? JSON.parse(queryOutput.text) : { error: "unavailable" };
                root.requestKey = key;
            } catch (error) {
                root.response = { error: "unavailable" };
                root.requestKey = key;
            }
        }
    }

    Process {
        id: fileOperation
        property int session: -1
        property bool closeOnSuccess: true
        stdout: StdioCollector { id: fileOutput }
        onExited: code => {
            if (!root.active || session !== root.requestSerial)
                return;
            let result = { error: "unavailable" };
            try {
                if (code === 0)
                    result = JSON.parse(fileOutput.text);
            } catch (error) {}
            if (result.error)
                root.feedback = root.errorText(result.error);
            else if (closeOnSuccess)
                root.closeRequested();
        }
    }

    Process {
        id: clipboardRestore
        property int session: -1
        property bool closeOnSuccess: true
        onExited: code => {
            if (!root.active || session !== root.requestSerial)
                return;
            if (code !== 0)
                root.feedback = I18n.tr("spotlightUnavailable");
            else if (closeOnSuccess)
                root.closeRequested();
            else
                root.feedback = I18n.tr("spotlightCopied");
        }
    }

    function errorText(error) {
        const keys = {
            fd: "spotlightInstallFd", format: "spotlightBadFormat",
            nonexistent: "spotlightInvalidLocalTime", executable: "spotlightExecutable",
            missing: "spotlightMissingFile", unavailable: "spotlightUnavailable"
        };
        return I18n.tr(keys[error] ?? "spotlightUnavailable");
    }

    readonly property string resultStatus: {
        const key = mode + ":" + query + (mode === "files" ? ":" + directory : "");
        if (requestKey === key && response.error)
            return errorText(response.error);
        if (mode === "files" && requestKey === key && response.limited)
            return I18n.tr("spotlightLimited");
        if (queryProcess.running || queryDelay.running)
            return I18n.tr("spotlightWorking");
        if (mode === "files" && !query)
            return directory || I18n.tr("spotlightFilePrompt");
        if (mode === "currency" && query && requestKey !== key)
            return I18n.tr("spotlightConvertHint");
        return I18n.tr("spotlightNoResults");
    }

    component GlassSurface: Rectangle {
        id: surface
        property bool drawSurface: true

        radius: Appearance.px(24)
        color: drawSurface ? root.surfaceColor : "transparent"
        border.width: drawSurface ? 1 : 0
        border.color: root.surfaceBorder
        RectangularShadow {
            anchors.fill: parent
            z: -1
            visible: surface.drawSurface && ShellSettings.shadowEnabled && root.revealProgress > 0.001
            radius: surface.radius
            blur: Math.max(1, Math.round(Math.min(
                ShellSettings.shadowBlurRadius, 18) * Appearance.scale))
            color: Appearance.withAlpha(root.black,
                Math.min(0.5, ShellSettings.shadowOpacity
                    * (root.dark ? 0.68 : 0.42)))
            offset: Qt.vector2d(0, Math.round(
                Math.min(ShellSettings.shadowOffsetY + 2, 7)
                    * Appearance.scale))
        }

        Behavior on color {
            enabled: !Theme.paletteTransitionRunning
            ColorAnimation { duration: Appearance.spatialDuration }
        }
        Behavior on border.color {
            enabled: !Theme.paletteTransitionRunning
            ColorAnimation { duration: Appearance.spatialDuration }
        }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: surface.drawSurface && root.glassMode
            color: "transparent"
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Appearance.withAlpha(root.white,
                        root.dark ? 0.07 : 0.16)
                }
                GradientStop {
                    position: 0.38
                    color: Appearance.withAlpha(root.white, 0.012)
                }
                GradientStop {
                    position: 1
                    color: Appearance.withAlpha(root.black,
                        root.dark ? 0.10 : 0.035)
                }
            }
        }
    }

    opacity: revealProgress

    Item {
        id: searchStrip
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: Appearance.px(70)
        transform: Scale {
            origin.x: searchStrip.width / 2
            origin.y: Appearance.px(42)
            xScale: 1 - root.toolPress * 0.025
            yScale: 1 - root.toolPress * 0.10
        }

        SpotlightModeMorph {
            id: morph
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Appearance.px(14)
            height: Appearance.px(56)
            progress: root.railProgress
            fill: root.surfaceColor
            outline: root.surfaceBorder
            shadow: Appearance.withAlpha(root.black, ShellSettings.shadowEnabled
                ? Math.min(0.5, ShellSettings.shadowOpacity * (root.dark ? 0.68 : 0.42)) : 0)
            diameter: Math.min(height, width / 6.5)
            gap: Appearance.px(6)
        }

        Repeater {
            id: railRepeater
            model: Catalog.rail
            delegate: Rectangle {
                id: circle
                required property var modelData
                required property int index
                readonly property vector4d shape: morph.circles[index]
                readonly property real iconOpacity: morph.smooth(0.36 + index * 0.025,
                    0.55 + index * 0.025, root.railProgress)
                width: shape.z
                height: width
                x: morph.x + shape.x - width / 2
                y: morph.y + shape.y - height / 2
                radius: width / 2
                visible: root.railProgress > 0 && width > 0
                color: morph.usingShader ? "transparent" : root.surfaceColor
                border.width: iconOpacity > 0.9 && (root.railIndex === index || buttonHover.hovered) ? 1 : 0
                border.color: root.accentColor

                AppText {
                    anchors.centerIn: parent
                    opacity: circle.iconOpacity
                    text: circle.modelData.icon
                    color: root.railIndex === circle.index || buttonHover.hovered
                        ? root.accentColor : root.primaryText
                    font.family: Appearance.iconFontFamily
                    font.pixelSize: Appearance.px(21)
                }
                HoverHandler {
                    id: buttonHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    enabled: root.railExpanded && circle.iconOpacity > 0.5
                    onTapped: root.chooseRail(circle.index)
                }
                Controls.ToolTip.visible: buttonHover.hovered && circle.iconOpacity > 0.9
                Controls.ToolTip.text: I18n.tr(modelData.key)
            }
        }

        GlassSurface {
            id: searchSurface

            anchors {
                top: morph.top
                left: morph.left
            }
            width: morph.pillWidth
            height: morph.height
            radius: height / 2
            drawSurface: !morph.usingShader

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: Appearance.px(18)
                    rightMargin: Appearance.px(15)
                }
                spacing: Appearance.px(12)

                AppText {
                    text: "󰍉"
                    color: searchInput.activeFocus
                        ? root.accentColor : root.secondaryText
                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(21)
                    }

                    TapHandler {
                        onTapped: root.navigate("search", root.isTool ? "" : root.query)
                    }

                    Behavior on color {
                        ColorAnimation { duration: Appearance.fastDuration }
                    }
                }

                AppTextField {
                    id: searchInput

                    Layout.fillWidth: true
                    padding: 0
                    placeholderText: root.mode === "web"
                        ? I18n.tr("spotlightWebPlaceholder").arg(root.searchEngine.labelKey
                            ? I18n.tr(root.searchEngine.labelKey) : root.searchEngine.label)
                        : I18n.tr({
                            apps: "spotlightResults", commands: "spotlightCommands",
                            clipboard: "searchClipboard", files: "spotlightFilePrompt",
                            calc: "spotlightCalcPrompt", currency: "spotlightFxPrompt",
                            time: "spotlightTimePrompt", map: "spotlightMapPrompt",
                            settings: "spotlightFindSettings", actions: "spotlightActions"
                        }[root.mode] ?? "spotlightSearchPlaceholder")
                    color: root.primaryText
                    placeholderTextColor: root.secondaryText
                    selectionColor: root.textSelectionColor
                    selectedTextColor: root.textSelectionTextColor
                    selectByMouse: true
                    background: null
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.px(18)
                        weight: Font.Medium
                    }
                    Keys.priority: Keys.BeforeItem
                    onTextChanged: {
                        if (!root.isTool && root.mode !== "commands" && text.startsWith(">")) {
                            root.navigate("commands", text.slice(1), true);
                            const previous = root.history[root.history.length - 1];
                            previous.text = "";
                            return;
                        }
                        root.resultCopied = false;
                        root.feedback = "";
                        Qt.callLater(root.resetSelection);
                    }
                    Keys.onPressed: event => event.accepted = root.handleKey(event)
                }

                AppText {
                    text: root.railExpanded ? "󰅀" : "󰌒"
                    color: root.railExpanded ? root.accentColor : root.secondaryText
                    font.family: Appearance.iconFontFamily
                    font.pixelSize: Appearance.px(19)
                    TapHandler {
                        onTapped: root.setRail(!root.railExpanded,
                            Math.max(0, Catalog.rail.findIndex(entry => entry.id === root.mode)))
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }

                Rectangle {
                    visible: searchInput.text.length > 0
                    implicitWidth: Appearance.px(24)
                    implicitHeight: width
                    radius: Appearance.fullRadius
                    color: clearArea.containsMouse
                        ? Appearance.withAlpha(root.primaryText, 0.13)
                        : Appearance.withAlpha(root.primaryText, 0.07)

                    AppText {
                        anchors.centerIn: parent
                        text: "󰅖"
                        color: root.secondaryText
                        font {
                            family: Appearance.iconFontFamily
                            weight: Font.Normal
                            pixelSize: Appearance.px(13)
                        }
                    }

                    MouseArea {
                        id: clearArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            searchInput.clear();
                            root.focusSearch();
                        }
                    }
                }
            }
        }
    }

    GlassSurface {
        id: resultsSurface
        property real panelOpacity: root.panelVisible ? 1 : 0
        visible: root.panelVisible || panelOpacity > 0.001
        radius: Appearance.px(22)
        opacity: panelOpacity

        Behavior on panelOpacity {
            NumberAnimation { duration: Appearance.fastDuration }
        }

        anchors {
            top: searchStrip.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: Appearance.px(9)
            leftMargin: Appearance.px(14)
            rightMargin: Appearance.px(14)
            bottomMargin: Appearance.px(14)
        }

        ColumnLayout {
            anchors.fill: parent
            visible: root.panelVisible
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Appearance.px(42)
                Layout.leftMargin: Appearance.px(20)
                Layout.rightMargin: Appearance.px(20)

                AppText {
                    text: root.feedback || I18n.tr({
                        apps: "spotlightResults", commands: "spotlightCommands",
                        clipboard: "clipboard", files: "spotlightFiles", calc: "spotlightCalculator",
                        currency: "spotlightCurrency", time: "spotlightTime", map: "spotlightMap",
                        settings: "spotlightFindSettings", actions: "spotlightActions"
                    }[root.mode] ?? "spotlight")
                    color: root.primaryText
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                        weight: Font.DemiBold
                    }
                }

                Item { Layout.fillWidth: true }

                AppText {
                    text: I18n.tr("spotlightResultCount")
                        .arg(root.results.length)
                    color: root.secondaryText
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: Appearance.px(10)
                Layout.rightMargin: Appearance.px(10)

                ListView {
                    id: resultList
                    property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: resultList; }

                    anchors.fill: parent
                    visible: count > 0
                    clip: true
                        model: root.panelVisible && !root.gridActive ? root.results : []
                    currentIndex: count > 0 ? 0 : -1
                    spacing: Appearance.px(3)
                    boundsBehavior: Flickable.StopAtBounds
                    keyNavigationEnabled: false
                    reuseItems: true
                    cacheBuffer: Appearance.px(128)
                    onCountChanged: Qt.callLater(root.resetSelection)

                    Controls.ScrollBar.vertical: Controls.ScrollBar {
                        policy: Controls.ScrollBar.AsNeeded
                    }

                    delegate: Rectangle {
                        id: resultDelegate

                        required property var modelData
                        required property int index
                        readonly property bool selected:
                            index === resultList.currentIndex
                        readonly property bool highlighted:
                            selected || resultHover.hovered

                        width: resultList.width
                            - (resultList.contentHeight > resultList.height
                                ? Appearance.px(8) : 0)
                        height: Appearance.px(modelData.kind === "copy" ? 68 : 54)
                        radius: Appearance.px(13)
                        color: selected ? root.selectedColor
                            : resultHover.hovered
                                ? root.hoveredColor
                                : root.idleResultColor

                        Behavior on color {
                            enabled: !Theme.paletteTransitionRunning
                            ColorAnimation {
                                duration: Appearance.fastDuration
                            }
                        }

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: Appearance.px(12)
                                rightMargin: Appearance.px(13)
                            }
                            spacing: Appearance.px(12)

                            LauncherIcon {
                                visible: resultDelegate.modelData.kind === "app"
                                iconSize: Appearance.px(38)
                                iconName: resultDelegate.modelData.icon || ""
                                hovered: resultHover.hovered
                                pressed: resultTap.pressed
                            }

                            Image {
                                visible: !!resultDelegate.modelData.imagePath
                                Layout.preferredWidth: Appearance.px(38)
                                Layout.preferredHeight: Appearance.px(38)
                                source: visible ? "file://" + resultDelegate.modelData.imagePath
                                    .split("/").map(encodeURIComponent).join("/") : ""
                                sourceSize.width: Appearance.px(76)
                                sourceSize.height: Appearance.px(76)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }

                            AppText {
                                visible: resultDelegate.modelData.kind !== "app"
                                    && !resultDelegate.modelData.imagePath
                                Layout.preferredWidth: Appearance.px(38)
                                horizontalAlignment: Text.AlignHCenter
                                text: resultDelegate.modelData.glyph ?? ""
                                font.family: Appearance.iconFontFamily
                                color: resultDelegate.highlighted
                                    ? root.selectedTextColor : root.accentColor
                                font.pixelSize: Appearance.px(32)
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 0

                                AppText {
                                    Layout.fillWidth: true
                                    text: resultDelegate.modelData.name
                                    textFormat: Text.PlainText
                                    maximumLineCount: 1
                                    color: resultDelegate.highlighted
                                        ? root.selectedTextColor
                                        : root.primaryText
                                    elide: Text.ElideRight
                                    font {
                                        family: Appearance.fontFamily
                                        pixelSize: resultDelegate.modelData.kind === "copy"
                                            ? Appearance.px(28) : Appearance.fontSize
                                        weight: Font.DemiBold
                                    }
                                }

                                AppText {
                                    Layout.fillWidth: true
                                    visible: text.length > 0
                                    text: resultDelegate.modelData.genericName
                                        || resultDelegate.modelData.comment || ""
                                    textFormat: Text.PlainText
                                    color: resultDelegate.highlighted
                                        ? root.selectedSecondaryTextColor
                                        : root.secondaryText
                                    elide: Text.ElideRight
                                    font {
                                        family: Appearance.fontFamily
                                        pixelSize: Appearance.smallFontSize
                                    }
                                }
                            }

                        }

                        HoverHandler {
                            id: resultHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            id: resultTap
                            // Share the press with SpotlightAppDrag until a drag starts.
                            gesturePolicy: TapHandler.DragThreshold
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onTapped: (point, button) => {
                                if (button === Qt.RightButton) {
                                    if (["file", "folder", "clipboard"].includes(resultDelegate.modelData.kind))
                                        context.popup();
                                } else {
                                    root.launch(resultDelegate.modelData);
                                }
                            }
                        }

                        SpotlightAppDrag {
                            anchors.fill: parent
                            desktopId: resultDelegate.modelData.kind === "app"
                                ? resultDelegate.modelData.value.id : ""
                        }

                        Controls.Menu {
                            id: context
                            onClosed: root.focusSearch()
                            Controls.MenuItem {
                                text: I18n.tr("launcherOpenHint")
                                onTriggered: root.launch(resultDelegate.modelData)
                            }
                            Controls.MenuItem {
                                text: I18n.tr("spotlightReveal")
                                visible: resultDelegate.modelData.kind !== "clipboard"
                                onTriggered: root.launch(resultDelegate.modelData, false, true)
                            }
                            Controls.MenuItem {
                                text: I18n.tr("spotlightDelete")
                                visible: resultDelegate.modelData.kind === "clipboard"
                                onTriggered: ClipboardService.deleteEntry(resultDelegate.modelData.value)
                            }
                        }
                    }
                }

                GridView {
                    id: appGrid
                    anchors.fill: parent
                    visible: root.gridActive && count > 0
                    clip: true
                    cellWidth: width / root.gridColumns
                    cellHeight: Appearance.px(100)
                    model: root.gridActive ? root.results : []
                    keyNavigationEnabled: false
                    boundsBehavior: Flickable.StopAtBounds
                    property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: appGrid }

                    delegate: Item {
                        id: tile
                        required property var modelData
                        required property int index
                        width: appGrid.cellWidth
                        height: appGrid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: Appearance.px(4)
                            radius: Appearance.px(14)
                            color: appGrid.currentIndex === tile.index ? root.selectedColor
                                : tileHover.hovered ? root.hoveredColor : "transparent"

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - Appearance.px(10)
                                spacing: Appearance.px(5)
                                LauncherIcon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    iconSize: Appearance.px(44)
                                    iconName: tile.modelData.icon || ""
                                    hovered: tileHover.hovered
                                }
                                AppText {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: tile.modelData.name
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: appGrid.currentIndex === tile.index
                                        ? root.selectedTextColor : root.primaryText
                                }
                            }
                        }
                        HoverHandler {
                            id: tileHover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: root.launch(tile.modelData)
                        }
                        SpotlightAppDrag {
                            anchors.fill: parent
                            desktopId: tile.modelData.value?.id ?? ""
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    visible: root.results.length === 0
                    spacing: Appearance.spacingSmall

                    AppText {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰍉"
                        color: Appearance.withAlpha(root.accentColor, 0.72)
                        font {
                            family: Appearance.iconFontFamily
                            weight: Font.Normal
                            pixelSize: Appearance.px(34)
                        }
                    }

                    AppText {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.feedback || root.resultStatus
                        textFormat: Text.PlainText
                        color: root.secondaryText
                        font {
                            family: Appearance.fontFamily
                            pixelSize: Appearance.fontSize
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: Appearance.px(16)
                Layout.rightMargin: Appearance.px(16)
                implicitHeight: 1
                color: Appearance.withAlpha(root.primaryText, 0.10)
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Appearance.px(36)
                Layout.leftMargin: Appearance.px(20)
                Layout.rightMargin: Appearance.px(20)

                AppText {
                    text: root.mode === "files" ? root.resultStatus !== I18n.tr("spotlightNoResults")
                        ? root.resultStatus : "" : root.feedback
                    visible: text.length > 0
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    color: root.secondaryText
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                        weight: Font.Medium
                    }
                }

                Item { Layout.fillWidth: true }

                AppText {
                    text: I18n.tr("launcherNavigateHint") + "   "
                        + I18n.tr(root.results[root.view.currentIndex]?.kind === "copy"
                            ? "spotlightCopyHint" : "launcherOpenHint") + "   "
                        + I18n.tr("launcherCloseHint")
                    color: root.secondaryText
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                    }
                }
            }
        }
    }
}
