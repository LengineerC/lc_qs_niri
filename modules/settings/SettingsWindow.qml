pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.common
import qs.modules.bar
import "." as SettingsPages

ApplicationWindow {
    id: root

    property int currentPage: 0
    property string requestedSection: ""

    onCurrentPageChanged: requestedSection = ""

    function revealRequestedSection() {
        if (!requestedSection || !pageLoader.item?.revealSection)
            return;
        const section = requestedSection;
        requestedSection = "";
        pageLoader.item.revealSection(section);
    }
    readonly property bool narrow: width < Appearance.px(I18n.language === "en_US" ? 880 : 820)
    visible: false
    title: "QuickShell " + I18n.tr("settings")
    // Always create an alpha-capable surface, even if the first page is opaque.
    // Switching themes only changes the content painted on that surface.
    color: "transparent"
    width: Math.min((screen?.width || Appearance.px(980) / 0.86) * 0.86,
        Appearance.px(980))
    height: Math.min((screen?.height || Appearance.px(920) / 0.92) * 0.92,
        Appearance.px(920))
    minimumWidth: Appearance.px(760)
    minimumHeight: Appearance.px(620)

    readonly property Component currentPageComponent: {
        switch (currentPage) {
        case 1: return systemPageComponent;
        case 2: return stylePageComponent;
        case 3: return displayPageComponent;
        case 4: return orbitPageComponent;
        case 5: return dockPageComponent;
        case 6: return powerPageComponent;
        default: return settingsPageComponent;
        }
    }

    function openWindow() {
        show();
        raise();
        requestActivate();
    }

    function closeWindow() {
        requestedSection = "";
        hide();
    }

    function toggleWindow() {
        if (visible)
            closeWindow();
        else
            openWindow();
    }

    onClosing: event => {
        event.accepted = false;
        closeWindow();
    }

    Component {
        id: settingsPageComponent

        SettingsPages.SettingsContent {
            anchors.fill: parent
            onCloseRequested: root.closeWindow()
        }
    }

    Component {
        id: systemPageComponent

        SystemPanel {
            embedded: true
            anchors.fill: parent
            onCloseRequested: root.closeWindow()
        }
    }

    Component {
        id: stylePageComponent

        SettingsPages.StyleContent {
            anchors.fill: parent
            onCloseRequested: root.closeWindow()
        }
    }

    Component {
        id: displayPageComponent

        SettingsPages.DisplayContent {
            anchors.fill: parent
            onCloseRequested: root.closeWindow()
        }
    }

    Component {
        id: orbitPageComponent
        SettingsPages.OrbitSettings {
            anchors.fill: parent
            onCloseRequested: root.closeWindow()
        }
    }

    Component {
        id: dockPageComponent
        SettingsPages.DockContent {
            anchors.fill: parent
            onCloseRequested: root.closeWindow()
        }
    }

    Component {
        id: powerPageComponent

        SettingsPages.PowerContent {
            anchors.fill: parent
            onCloseRequested: root.closeWindow()
        }
    }

    Connections {
        target: SettingsLauncher

        function onOpenRequested() {
            root.openWindow();
        }

        function onSectionRequested(section) {
            root.currentPage = 0;
            root.requestedSection = section;
            root.openWindow();
            Qt.callLater(root.revealRequestedSection);
        }

        function onPowerRequested() {
            root.currentPage = 6;
            root.openWindow();
        }

        function onCloseRequested() {
            root.closeWindow();
        }

        function onToggleRequested() {
            root.toggleWindow();
        }
    }

    IpcHandler {
        target: "settingsWindow"

        function open(): void {
            root.openWindow();
        }

        function close(): void {
            root.closeWindow();
        }

        function toggle(): void {
            root.toggleWindow();
        }

        function visible(): bool {
            return root.visible;
        }

        function system(): void {
            root.currentPage = 1;
            root.openWindow();
        }

        function quickSettings(): void {
            root.currentPage = 0;
            root.openWindow();
        }

        function style(): void {
            root.currentPage = 2;
            root.openWindow();
        }

        function orbit(): void {
            root.currentPage = 4;
            root.openWindow();
        }

        function displays(): void {
            root.currentPage = 3;
            root.openWindow();
        }

        function dock(): void {
            root.currentPage = 5;
            root.openWindow();
        }

        function power(): void {
            SettingsLauncher.openPower();
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: forceActiveFocus()
    }

    background: Rectangle {
        color: SettingsPalette.window

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: SettingsPalette.windowSheen }
                GradientStop { position: 0.65; color: Appearance.withAlpha(SettingsPalette.primary, 0) }
            }
        }
    }

    Item {
        anchors.fill: parent

        SettingsPages.SettingsNavigation {
            id: navigation
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            compact: root.narrow
            currentPage: root.currentPage
            onPageRequested: page => root.currentPage = page
        }

        Rectangle {
            anchors {
                left: navigation.right
                top: parent.top
                right: parent.right
                bottom: parent.bottom
                margins: Appearance.spacingMedium
                leftMargin: 0
            }
            radius: Appearance.featureRadius
            color: SettingsPalette.page
            border.color: SettingsPalette.cardEdge
            clip: true

            Loader {
                id: pageLoader
                anchors.fill: parent
                active: root.visible
                asynchronous: false
                sourceComponent: root.currentPageComponent
                onLoaded: Qt.callLater(root.revealRequestedSection)
            }
        }
    }
}
