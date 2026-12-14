pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell.Widgets
import qs.common
import qs.common.widgets
import qs.services

Item {
    id: root

    property bool useBarPalette: true
    required property bool panelOpen
    // A reopen during the closing animation reuses the same visible item.
    // Reacquire the search field when Niri returns focus to the bar.
    readonly property bool searchReady: panelOpen && visible && Window.active
    onSearchReadyChanged: if (searchReady) searchInput.forceActiveFocus()

    BarPalette {
        id: panelPalette
        enabled: root.useBarPalette
    }

    signal closeRequested

    readonly property var filteredEntries: {
        const entries = ClipboardService.entries;
        const query = searchInput.text.trim().toLocaleLowerCase();
        if (!query)
            return entries;
        return entries.filter(entry => {
            const searchable = entry.kind === "text"
                ? entry.preview : entry.mime;
            return String(searchable).toLocaleLowerCase().includes(query);
        });
    }
    property string selectedEntryId: ""

    implicitWidth: Appearance.px(520)
    implicitHeight: Appearance.px(560)

    function formatSize(bytes) {
        if (bytes >= 1024 * 1024)
            return (bytes / (1024 * 1024)).toFixed(1) + " MB";
        if (bytes >= 1024)
            return (bytes / 1024).toFixed(1) + " KB";
        return bytes + " B";
    }

    function copyAndClose(entryId) {
        ClipboardService.copyEntry(entryId);
        closeRequested();
    }

    function setSelectedIndex(index, position = true) {
        const count = filteredEntries.length;
        if (count === 0) {
            historyList.currentIndex = -1;
            selectedEntryId = "";
            return;
        }

        const nextIndex = Math.max(0, Math.min(count - 1, index));
        historyList.currentIndex = nextIndex;
        selectedEntryId = String(filteredEntries[nextIndex].id);

        if (position) {
            Qt.callLater(() => historyList.positionViewAtIndex(
                nextIndex, ListView.Contain));
        }
    }

    function reconcileSelection() {
        if (!visible || filteredEntries.length === 0) {
            historyList.currentIndex = -1;
            selectedEntryId = "";
            return;
        }

        if (selectedEntryId) {
            const selectedIndex = filteredEntries.findIndex(
                entry => String(entry.id) === selectedEntryId);
            if (selectedIndex >= 0) {
                setSelectedIndex(selectedIndex);
                return;
            }
        }

        setSelectedIndex(0);
    }

    function moveSelection(offset) {
        if (filteredEntries.length === 0)
            return;

        if (historyList.currentIndex < 0) {
            setSelectedIndex(offset < 0
                ? filteredEntries.length - 1 : 0);
            return;
        }

        setSelectedIndex(historyList.currentIndex + offset);
    }

    function activateSelection() {
        const index = historyList.currentIndex;
        if (index < 0 || index >= filteredEntries.length)
            return;
        copyAndClose(filteredEntries[index].id);
    }

    function prepareHistory() {
        if (!visible)
            return;
        ClipboardService.refresh();
        searchInput.forceActiveFocus();
        reconcileSelection();
    }

    Component.onCompleted: Qt.callLater(prepareHistory)
    onVisibleChanged: if (visible) Qt.callLater(prepareHistory)
    onFilteredEntriesChanged: Qt.callLater(root.reconcileSelection)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.panelPadding
        spacing: Appearance.px(10)

        PopupHeader {
            useBarPalette: root.useBarPalette
            icon: "󰅇"
            title: I18n.tr("clipboard")
            subtitle: I18n.tr("clipboardHistoryHint")
            showDivider: false

            ActionButton {
                useBarPalette: root.useBarPalette
                compact: true
                radius: height / 2
                destructive: true
                icon: "󰃢"
                label: I18n.tr("clear")
                enabled: ClipboardService.entries.length > 0
                onClicked: ClipboardService.clearHistory()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Appearance.featureRadius
            color: panelPalette.layer2

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Appearance.px(10)
                spacing: Appearance.px(9)

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Appearance.largeControlHeight
                    radius: height / 2
                    color: panelPalette.layer1
                    border.width: searchInput.activeFocus ? 2 : 0
                    border.color: panelPalette.primary

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Appearance.panelPadding
                        anchors.rightMargin: Appearance.px(10)
                        spacing: Appearance.spacingSmall

                        AppText {
                            font.family: Appearance.iconFontFamily
                            font.weight: Font.Normal
                            font.pixelSize: Appearance.px(16)
                            text: "󰍉"
                            color: searchInput.activeFocus ? panelPalette.primary : panelPalette.subtext
                        }

                        AppTextField {
                            id: searchInput
                            Layout.fillWidth: true
                            padding: 0
                            placeholderText: I18n.tr("searchClipboard")
                            color: panelPalette.layer0Text
                            placeholderTextColor: panelPalette.subtext
                            selectionColor: panelPalette.primary
                            selectedTextColor: panelPalette.onPrimary
                            selectByMouse: true
                            background: null
                            font.family: Appearance.fontFamily
                            font.pixelSize: Appearance.fontSize

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                                    root.moveSelection(event.key === Qt.Key_Up ? -1 : 1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    root.activateSelection();
                                    event.accepted = true;
                                }
                            }
                        }

                        Rectangle {
                            visible: searchInput.text.length > 0
                            implicitWidth: Appearance.iconButtonSize
                            implicitHeight: implicitWidth
                            radius: height / 2
                            color: searchClearMouse.containsMouse ? panelPalette.layer1Active : "transparent"

                            AppText {
                                font.family: Appearance.iconFontFamily
                                font.weight: Font.Normal
                                font.pixelSize: Appearance.px(16)
                                anchors.centerIn: parent
                                text: "󰅖"
                                color: panelPalette.subtext
                            }

                            MouseArea {
                                id: searchClearMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: searchInput.clear()
                            }
                        }

                        CountBadge {
                            count: root.filteredEntries.length
                            accent: panelPalette.primary
                        }
                    }
                }

                FadingViewport {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Appearance.panelRadius
                    fadeFlickable: historyList

                    ListView {
                        id: historyList
                        property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: historyList }

                        anchors.fill: parent
                        clip: true
                        spacing: Appearance.px(5)
                        model: root.filteredEntries
                        currentIndex: -1
                        boundsBehavior: Flickable.StopAtBounds
                        cacheBuffer: Appearance.px(120)
                        reuseItems: true

                        Controls.ScrollBar.vertical: Controls.ScrollBar {
                            policy: Controls.ScrollBar.AsNeeded
                        }

                        delegate: Rectangle {
                            id: historyEntry

                            required property var modelData
                            required property int index
                            readonly property bool selected: index === historyList.currentIndex
                            readonly property bool isImage: modelData.imageUrls.length > 0
                            readonly property color ink: selected
                                ? panelPalette.primaryContainerText : panelPalette.layer0Text

                            width: historyList.width - Appearance.px(7)
                            height: entryRow.implicitHeight + Appearance.px(20)
                            radius: Appearance.panelRadius
                            color: selected ? panelPalette.primaryContainer
                                : entryMouse.containsMouse ? panelPalette.layer1Hover : panelPalette.layer1

                            MouseArea {
                                id: entryMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyAndClose(historyEntry.modelData.id)
                            }

                            RowLayout {
                                id: entryRow
                                anchors.fill: parent
                                anchors.margins: Appearance.px(10)
                                spacing: Appearance.px(10)

                                Rectangle {
                                    Layout.alignment: Qt.AlignTop
                                    implicitWidth: Appearance.controlHeight
                                    implicitHeight: implicitWidth
                                    radius: width / 2
                                    color: historyEntry.selected ? panelPalette.primary : panelPalette.layer3

                                    AppText {
                                        font.family: Appearance.iconFontFamily
                                        font.weight: Font.Normal
                                        anchors.centerIn: parent
                                        text: historyEntry.isImage ? "󰋩" : "󰈙"
                                        color: historyEntry.selected ? Appearance.barOnPrimary : panelPalette.primary
                                        font.pixelSize: Appearance.px(18)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: Appearance.spacingTiny

                                    AppText {
                                        Layout.fillWidth: true
                                        visible: !historyEntry.isImage
                                        text: historyEntry.modelData.preview || ""
                                        textFormat: Text.PlainText
                                        color: historyEntry.ink
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 4
                                        elide: Text.ElideRight
                                        font.pixelSize: Appearance.fontSize
                                    }

                                    Loader {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: item?.implicitHeight ?? Appearance.px(134)
                                        active: historyEntry.isImage
                                        visible: active
                                        sourceComponent: Row {
                                            id: previews
                                            spacing: Appearance.spacingTiny
                                            readonly property int count: historyEntry.modelData.imageUrls.length
                                            readonly property real cellWidth: Math.max(1,
                                                (width - spacing * (count - 1)) / count)

                                            Repeater {
                                                model: historyEntry.modelData.imageUrls
                                                delegate: ClippingRectangle {
                                                    id: thumbnail
                                                    required property string modelData
                                                    readonly property real ratio: preview.implicitWidth
                                                        / Math.max(1, preview.implicitHeight)
                                                    height: Math.min(Appearance.px(134), previews.cellWidth / Math.max(0.01, ratio))
                                                    width: Math.min(previews.cellWidth, height * ratio)
                                                    radius: Appearance.fieldRadius
                                                    color: "transparent"

                                                    Image {
                                                        id: preview
                                                        anchors.fill: parent
                                                        source: thumbnail.modelData
                                                        asynchronous: true
                                                        cache: false
                                                        fillMode: Image.PreserveAspectFit
                                                        sourceSize.width: Appearance.px(460)
                                                        sourceSize.height: Appearance.px(150)
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    AppText {
                                        Layout.fillWidth: true
                                        text: {
                                            const entry = historyEntry.modelData;
                                            const time = entry.timestamp
                                                ? I18n.locale.toString(new Date(entry.timestamp * 1000), "MM-dd HH:mm") : "";
                                            const detail = historyEntry.isImage && entry.kind === "text"
                                                ? entry.preview : root.formatSize(entry.size);
                                            return [time, detail].filter(Boolean).join("   ·   ");
                                        }
                                        color: historyEntry.selected ? historyEntry.ink : panelPalette.layer1Text
                                        font.pixelSize: Appearance.smallFontSize
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignTop
                                    implicitWidth: Appearance.compactControlHeight
                                    implicitHeight: implicitWidth
                                    radius: height / 2
                                    color: deleteMouse.containsMouse ? panelPalette.errorContainer : "transparent"

                                    AppText {
                                        font.family: Appearance.iconFontFamily
                                        font.weight: Font.Normal
                                        font.pixelSize: Appearance.px(16)
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        color: deleteMouse.containsMouse ? panelPalette.onErrorContainer
                                            : historyEntry.selected ? historyEntry.ink : panelPalette.subtext
                                    }

                                    MouseArea {
                                        id: deleteMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ClipboardService.deleteEntry(historyEntry.modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        visible: !ClipboardService.refreshing && root.filteredEntries.length === 0
                        anchors.centerIn: parent
                        spacing: Appearance.spacingMedium

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Appearance.px(58)
                            height: width
                            radius: width / 2
                            color: panelPalette.layer1

                            AppText {
                                font.family: Appearance.iconFontFamily
                                font.weight: Font.Normal
                                anchors.centerIn: parent
                                text: searchInput.text ? "󰍉" : "󰅇"
                                color: panelPalette.primary
                                font.pixelSize: Appearance.px(26)
                            }
                        }

                        AppText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: searchInput.text ? I18n.tr("noSearchResults") : I18n.tr("clipboardEmpty")
                            color: panelPalette.layer1Text
                            font.pixelSize: Appearance.fontSize
                        }
                    }

                    Controls.BusyIndicator {
                        visible: ClipboardService.refreshing && ClipboardService.entries.length === 0
                        running: visible
                        anchors.centerIn: parent
                    }
                }
            }
        }
    }
}
