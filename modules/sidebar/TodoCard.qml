pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services

Rectangle {
    id: root

    function addCurrentTask(): void {
        const value = taskInput.text.trim();
        if (!value)
            return;
        TodoService.addTask(value);
        taskInput.clear();
        Qt.callLater(() => taskList.positionViewAtIndex(taskList.count - 1, ListView.Beginning));
        taskInput.forceActiveFocus();
    }

    Layout.fillWidth: true
    implicitHeight: Appearance.px(175)
    radius: Appearance.featureRadius
    color: ShellSettings.barFrostedGlass ? Appearance.barSurfaceColor : Appearance.barLayer3
    clip: true

    MouseArea {
        anchors.fill: parent
        onClicked: forceActiveFocus()
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: Appearance.px(10)
        }
        spacing: Appearance.px(7)

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Appearance.controlHeight
            radius: height / 2
            color: Appearance.barLayer1
            border.width: taskInput.activeFocus ? 1 : 0
            border.color: Appearance.barPrimary

            MouseArea {
                anchors.fill: parent
                onClicked: taskInput.forceActiveFocus()
            }

            SidebarText {
                anchors {
                    left: parent.left
                    leftMargin: Appearance.px(9)
                    verticalCenter: parent.verticalCenter
                }
                text: "󰄬"
                color: Appearance.barPrimary
                font {
                    family: Appearance.iconFontFamily
                    weight: Font.Normal
                    pixelSize: Appearance.px(14)
                }
            }

            AppTextInput {
                id: taskInput
                renderType: TextInput.NativeRendering

                anchors {
                    left: parent.left
                    leftMargin: Appearance.px(30)
                    right: addButton.left
                    rightMargin: Appearance.px(4)
                    verticalCenter: parent.verticalCenter
                }
                color: Appearance.barLayer0Text
                selectionColor: Appearance.barPrimaryContainer
                selectedTextColor: Appearance.barPrimaryContainerText
                clip: true
                verticalAlignment: TextInput.AlignVCenter
                font {
                    family: Appearance.fontFamily
                    pixelSize: Math.max(Appearance.smallFontSize, Appearance.px(12))
                }
                Keys.onReturnPressed: root.addCurrentTask()
                Keys.onEnterPressed: root.addCurrentTask()

                SidebarText {
                    anchors.fill: parent
                    visible: taskInput.text.length === 0
                        && !taskInput.activeFocus
                    text: I18n.tr("addTask")
                    color: Appearance.barSubtext
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    font: taskInput.font
                }
            }

            MouseArea {
                id: addButton

                anchors {
                    right: parent.right
                    rightMargin: Appearance.px(3)
                    verticalCenter: parent.verticalCenter
                }
                width: Appearance.compactControlHeight
                height: width
                enabled: taskInput.text.trim().length > 0
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.addCurrentTask()

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: addButton.enabled ? Appearance.barPrimary : Appearance.barLayer2
                    scale: addButton.pressed ? 0.92 : 1

                    SidebarText {
                        anchors.centerIn: parent
                        text: "+"
                        color: addButton.enabled ? Appearance.barOnPrimary : Appearance.barSubtext
                        font {
                            family: Appearance.monospaceFontFamily
                            pixelSize: Appearance.px(17)
                            weight: Font.Medium
                        }
                    }
                }
            }
        }

        FadingViewport {
            Layout.fillWidth: true
            Layout.fillHeight: true
            fadeFlickable: taskList
            layer.enabled: scrollExtent > 0 && GraphicsInfo.api !== GraphicsInfo.Software

            ListView {
                id: taskList
                pixelAligned: true
                property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: taskList }

                anchors.fill: parent
                clip: true
                spacing: Appearance.px(3)
                model: TodoService.tasks
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

                delegate: MouseArea {
                    id: taskRow
                    required property var modelData
                    readonly property bool done: modelData.completed

                    width: taskList.width - Appearance.px(5)
                    height: Math.max(Appearance.px(32), taskText.implicitHeight + Appearance.px(14))
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: TodoService.toggleTask(modelData.id)

                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.cardRadius
                        color: taskRow.containsMouse ? Appearance.barLayer1Hover
                            : taskRow.done ? "transparent" : Appearance.barLayer1
                    }

                    Rectangle {
                        id: check
                        x: Appearance.px(7)
                        y: Appearance.px(8)
                        width: Appearance.px(16)
                        height: width
                        radius: width / 2
                        color: taskRow.done ? Appearance.barPrimary : "transparent"
                        border.width: taskRow.done ? 0 : Appearance.px(1)
                        border.color: Appearance.barPrimary

                        SidebarText {
                            anchors.centerIn: parent
                            visible: taskRow.done
                            text: "󰄬"
                            color: Appearance.barOnPrimary
                            font.family: Appearance.iconFontFamily
                            font.pixelSize: Appearance.px(11)
                        }
                    }

                    SidebarText {
                        id: taskText
                        anchors.left: check.right
                        anchors.leftMargin: Appearance.px(6)
                        anchors.right: deleteButton.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: taskRow.modelData.text
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: taskRow.done ? Appearance.barLayer1Text : Appearance.barLayer0Text
                        font.pixelSize: Math.max(Appearance.smallFontSize, Appearance.px(12))
                        font.strikeout: taskRow.done
                    }

                    MouseArea {
                        id: deleteButton
                        anchors.right: parent.right
                        y: Appearance.px(4)
                        width: Appearance.px(23)
                        height: width
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: TodoService.deleteTask(taskRow.modelData.id)

                        SidebarText {
                            anchors.centerIn: parent
                            text: "󰅖"
                            color: deleteButton.containsMouse ? Appearance.barError : Appearance.barSubtext
                            opacity: taskRow.containsMouse ? 1 : 0.55
                            font.family: Appearance.iconFontFamily
                            font.pixelSize: Appearance.px(12)
                        }
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                visible: TodoService.initialized && !TodoService.tasks.length
                spacing: Appearance.spacingTiny

                SidebarText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰄬"
                    color: Appearance.barPrimary
                    font.family: Appearance.iconFontFamily
                    font.pixelSize: Appearance.px(22)
                }
                SidebarText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: I18n.tr("noPendingTasks")
                    color: Appearance.barLayer1Text
                    font.pixelSize: Appearance.smallFontSize
                }
            }
        }
    }
}
