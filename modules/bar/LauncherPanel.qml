pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.common.widgets

Item {
    id: root

    property bool active: false
    signal closeRequested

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
        const query = searchInput.text.trim().toLocaleLowerCase();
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
            })
            .map(result => result.entry);
    }

    implicitWidth: Appearance.px(500)
    implicitHeight: Appearance.px(600)
    readonly property color detailColor: Appearance.mix(Appearance.barLayer1Text, Appearance.barSubtext, 0.35)
    readonly property bool compact: height < Appearance.px(360)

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

    function launch(entry) {
        if (!entry)
            return;
        closeRequested();
        entry.execute();
    }

    function launchCurrent() {
        if (applicationList.count === 0)
            return;
        const index = Math.max(0, applicationList.currentIndex);
        launch(filteredApplications[index]);
    }

    function moveSelection(offset) {
        if (applicationList.count === 0)
            return;
        applicationList.scrollWheel.scrollAnimation.stop();
        applicationList.cancelFlick();
        const current = Math.max(0, applicationList.currentIndex);
        applicationList.currentIndex = Math.max(0,
            Math.min(applicationList.count - 1, current + offset));
        applicationList.positionViewAtIndex(
            applicationList.currentIndex, ListView.Contain);
        // Keep the selected row's text above the viewport fades.
        const item = applicationList.currentItem;
        if (!item || viewport.scrollExtent <= 0)
            return;
        const margin = viewport.fadeLength;
        const top = item.y - margin;
        const bottom = item.y + item.height + margin - applicationList.height;
        const offsetY = Math.min(top, Math.max(bottom, applicationList.contentY));
        applicationList.contentY = Math.max(applicationList.originY,
            Math.min(applicationList.originY + viewport.scrollExtent, offsetY));
    }

    onActiveChanged: {
        if (active) {
            applicationList.currentIndex =
                filteredApplications.length > 0 ? 0 : -1;
            Qt.callLater(() => {
                if (root.active)
                    searchInput.forceActiveFocus();
            });
        } else {
            searchInput.clear();
            applicationList.currentIndex = -1;
        }
    }

    component PanelText: AppText {
        color: Appearance.barLayer1Text
        textFormat: Text.PlainText
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.fontSize
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: Appearance.spacingSmall
        }
        spacing: Appearance.px(10)

        PopupHeader {
            visible: !root.compact
            useBarPalette: true
            showDivider: false
            contentLeftMargin: Appearance.spacingTiny
            contentRightMargin: Appearance.spacingTiny
            icon: "✦"
            iconSize: Appearance.px(20)
            iconSlotSize: Appearance.px(32)
            iconBackground: Appearance.barPrimaryContainer
            iconColor: Appearance.barPrimaryContainerText
            title: I18n.tr("applications")
            titleFontSize: Appearance.largeFontSize + Appearance.px(1)
            titleFontWeight: Font.Bold

            CountBadge { count: root.filteredApplications.length }
        }

        LauncherSearchSurface {
            Layout.fillWidth: true
            highlighted: searchInput.activeFocus

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: Appearance.px(15)
                    rightMargin: Appearance.px(8)
                }
                spacing: Appearance.spacingSmall

                AppText {
                    text: "󰍉"
                    color: searchInput.activeFocus
                        ? Appearance.barPrimary : Appearance.barSubtext
                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(19)
                    }
                }

                AppTextField {
                    id: searchInput

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    padding: 0
                    verticalAlignment: TextInput.AlignVCenter
                    placeholderText: I18n.tr("searchApplications")
                    color: Appearance.barLayer0Text
                    placeholderTextColor: root.detailColor
                    selectionColor: Appearance.barPrimaryContainer
                    selectedTextColor: Appearance.barPrimaryContainerText
                    selectByMouse: true
                    background: null
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.fontSize
                    }

                    onTextChanged: {
                        applicationList.scrollWheel.scrollAnimation.stop();
                        applicationList.currentIndex =
                            root.filteredApplications.length > 0 ? 0 : -1;
                        applicationList.positionViewAtBeginning();
                    }

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Down) {
                            root.moveSelection(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up) {
                            root.moveSelection(-1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return
                                || event.key === Qt.Key_Enter) {
                            root.launchCurrent();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Escape) {
                            root.closeRequested();
                            event.accepted = true;
                        }
                    }
                }

                CloseButton {
                    visible: searchInput.text.length > 0
                    iconColor: root.detailColor
                    hoverColor: Appearance.barLayer1Active
                    onClicked: {
                        searchInput.clear();
                        searchInput.forceActiveFocus();
                    }
                }
            }
        }

        FadingViewport {
            id: viewport
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            radius: Appearance.panelRadius
            fadeFlickable: applicationList
            layer.enabled: scrollExtent > 0 && GraphicsInfo.api !== GraphicsInfo.Software

            ListView {
                id: applicationList
                property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: applicationList; }

                anchors.fill: parent
                visible: count > 0
                clip: true
                spacing: Appearance.px(3)
                model: root.filteredApplications
                currentIndex: count > 0 ? 0 : -1
                boundsBehavior: Flickable.StopAtBounds
                keyNavigationEnabled: false

                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    policy: Controls.ScrollBar.AsNeeded
                }

                delegate: Rectangle {
                    id: applicationEntry

                    required property var modelData
                    required property int index

                    readonly property bool selected: ListView.isCurrentItem
                    readonly property color ink: selected
                        ? Appearance.barPrimaryContainerText : Appearance.barLayer0Text
                    readonly property real endRadius: Appearance.panelRadius

                    width: ListView.view.width
                    height: Math.max(Appearance.px(59), labels.implicitHeight + Appearance.spacingMedium)
                    radius: selected ? endRadius : Appearance.detailRadius
                    topLeftRadius: index === 0 ? endRadius : radius
                    topRightRadius: topLeftRadius
                    bottomLeftRadius: index === applicationList.count - 1 ? endRadius : radius
                    bottomRightRadius: bottomLeftRadius
                    color: selected ? Appearance.barPrimaryContainer : Appearance.barLayer1

                    Behavior on radius {
                        NumberAnimation { duration: Appearance.fastDuration; easing.type: Easing.OutCubic }
                    }

                    Behavior on color {
                        enabled: !Theme.paletteTransitionRunning
                        ColorAnimation { duration: Appearance.fastDuration }
                    }

                    MouseArea {
                        id: entryArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // Re-filtering under a stationary mouse must not replace
                        // the first result or undo arrow-key selection.
                        onPositionChanged: {
                            if (!applicationList.moving)
                                applicationList.currentIndex = applicationEntry.index;
                        }
                        onClicked:
                            root.launch(applicationEntry.modelData)
                    }

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Appearance.px(12)
                            rightMargin: Appearance.px(14)
                        }
                        spacing: Appearance.px(11)

                        LauncherIcon {
                            iconSize: Appearance.px(38)
                            iconName: applicationEntry.modelData.icon
                            hovered: entryArea.containsMouse
                            pressed: entryArea.pressed
                        }

                        ColumnLayout {
                            id: labels
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: Appearance.px(1)

                            PanelText {
                                Layout.fillWidth: true
                                text: applicationEntry.modelData.name
                                color: applicationEntry.ink
                                elide: Text.ElideRight
                                font.weight: Font.DemiBold
                                font.pixelSize: Appearance.fontSize + Appearance.px(1)
                            }

                            PanelText {
                                Layout.fillWidth: true
                                text: applicationEntry.modelData.comment
                                    || applicationEntry.modelData.genericName
                                    || applicationEntry.modelData.id
                                color: applicationEntry.selected
                                    ? Appearance.withAlpha(applicationEntry.ink, 0.82) : root.detailColor
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.smallFontSize
                            }
                        }

                        Rectangle {
                            implicitWidth: Appearance.px(28)
                            implicitHeight: implicitWidth
                            radius: height / 2
                            color: Appearance.withAlpha(applicationEntry.ink, entryArea.pressed ? 0.20 : 0.10)
                            opacity: applicationEntry.selected ? 1 : 0

                            AppText {
                                anchors.centerIn: parent
                                text: "󰌑"
                                color: applicationEntry.ink
                                font.family: Appearance.iconFontFamily
                                font.pixelSize: Appearance.px(15)
                            }

                            Behavior on opacity {
                                NumberAnimation { duration: Appearance.fastDuration }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                visible: applicationList.count === 0
                spacing: Appearance.spacingMedium

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Appearance.px(60)
                    implicitHeight: implicitWidth
                    radius: Appearance.featureRadius
                    color: Appearance.barPrimaryContainer
                    AppText {
                        anchors.centerIn: parent
                        text: "󰍉"
                        color: Appearance.barPrimaryContainerText
                        font.family: Appearance.iconFontFamily
                        font.pixelSize: Appearance.px(28)
                    }
                }

                PanelText {
                    Layout.alignment: Qt.AlignHCenter
                    text: I18n.tr("noApplicationsFound")
                    font.weight: Font.DemiBold
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Appearance.spacingTiny
            Layout.rightMargin: Appearance.spacingTiny
            visible: !root.compact && root.width >= Appearance.px(350)
            spacing: Appearance.spacingLarge

            Repeater {
                model: [
                    { key: "↑ ↓", label: I18n.tr("launcherSelect") },
                    { key: "Enter", label: I18n.tr("launcherOpen") },
                    { key: "Esc", label: I18n.tr("close") }
                ]

                delegate: RowLayout {
                    id: shortcut
                    required property var modelData
                    required property int index
                    spacing: Appearance.px(6)
                    Layout.fillWidth: index === 0
                    opacity: applicationList.count > 0 || index === 2 ? 1 : 0.48

                    Rectangle {
                        implicitWidth: keyText.implicitWidth + Appearance.spacingMedium
                        implicitHeight: Appearance.px(22)
                        radius: Appearance.px(7)
                        color: Appearance.barLayer2
                        PanelText {
                            id: keyText
                            anchors.centerIn: parent
                            text: shortcut.modelData.key
                            font.pixelSize: Appearance.smallFontSize
                            font.weight: Font.DemiBold
                        }
                    }

                    PanelText {
                        Layout.fillWidth: shortcut.index === 0
                        text: shortcut.modelData.label
                        color: root.detailColor
                        font.pixelSize: Appearance.smallFontSize
                    }
                }
            }
        }
    }
}
