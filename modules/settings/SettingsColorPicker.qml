pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import "../../common/ThemeColors.js" as ThemeColors

Controls.Popup {
    id: root

    property string title: I18n.tr("chooseColor")
    property bool allowAlpha: false
    property string format: "HEX"
    property color original: "black"
    // Keep HSV at full precision. Switching editors must never round-trip
    // through the displayed numbers, or lose the hue of a gray color.
    property real hue: 0
    property real saturation: 0
    property real brightness: 0
    property real alpha: 1
    // Black and white don't encode saturation. Keep the user's HSL input
    // until lightness moves back into the visible range.
    property real edgeSaturation: 0
    readonly property real hslSaturation: brightness === 0 || (brightness === 1 && saturation === 0)
        ? edgeSaturation : selectedColor.hslSaturation
    readonly property color selectedColor: Qt.hsva(hue, saturation, brightness, allowAlpha ? alpha : 1)
    readonly property string hex: selectedColor.toString().toUpperCase()
    readonly property var formats: allowAlpha ? ["HEX", "RGB", "RGBA", "HSL", "HSV"]
        : ["HEX", "RGB", "HSL", "HSV"]
    property bool invalidInput: false
    signal accepted(string color)

    parent: Controls.Overlay.overlay
    anchors.centerIn: parent
    modal: true
    focus: true
    padding: Appearance.px(18)
    width: Math.max(Appearance.px(420), Appearance.fontSize * 31)
    closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
    Controls.Overlay.modal: Rectangle { color: Appearance.withAlpha(SettingsPalette.scrim, 0.42) }
    background: Rectangle {
        radius: Appearance.panelRadius
        color: SettingsPalette.glassMode
            ? Appearance.withAlpha(Appearance.barGlassBaseColor, 0.97) : SettingsPalette.card
        border.width: 1
        border.color: SettingsPalette.cardEdge
    }

    function pick(value) {
        original = value;
        hue = 0;
        if (!formats.includes(format))
            format = "RGB";
        setColor(original);
        open();
    }

    function setColor(value) {
        edgeSaturation = 0;
        if (value.hsvHue >= 0)
            hue = value.hsvHue;
        saturation = value.hsvSaturation;
        brightness = value.hsvValue;
        alpha = allowAlpha ? value.a : 1;
    }

    function clearEditor() {
        contentItem.forceActiveFocus();
        invalidInput = false;
    }

    function confirm() {
        if (invalidInput)
            return;
        accepted(hex.toLowerCase());
        close();
    }

    function channelText(channel) {
        const c = selectedColor;
        switch (channel) {
        case "HEX": return hex;
        case "R": return String(Math.round(c.r * 255));
        case "G": return String(Math.round(c.g * 255));
        case "B": return String(Math.round(c.b * 255));
        case "A": return String(Math.round(alpha * 1000) / 1000);
        case "H": return String(Math.round(hue * 3600) / 10);
        case "S": return String(Math.round((format === "HSL" ? hslSaturation : saturation) * 1000) / 10);
        case "L": return String(Math.round(c.hslLightness * 1000) / 10);
        case "V": return String(Math.round(brightness * 1000) / 10);
        }
        return "";
    }

    function editChannel(channel, text) {
        if (channel === "HEX") {
            const color = ThemeColors.hex(text, allowAlpha);
            if (!color)
                return false;
            setColor(Qt.color(color));
            return true;
        }
        const value = Number(text);
        const rgb = "RGB".includes(channel);
        const limit = rgb ? 255 : channel === "H" ? 360 : channel === "A" ? 1 : 100;
        if (!text.trim() || !Number.isFinite(value) || value < 0 || value > limit
                || (rgb && !Number.isInteger(value)))
            return false;
        const c = selectedColor;
        if (rgb) {
            setColor(Qt.rgba(channel === "R" ? value / 255 : c.r,
                channel === "G" ? value / 255 : c.g,
                channel === "B" ? value / 255 : c.b, alpha));
        } else if (channel === "A") {
            alpha = value;
        } else if (channel === "H") {
            hue = value / 360;
        } else if (format === "HSL") {
            const sat = channel === "S" ? value / 100 : hslSaturation;
            setColor(Qt.hsla(hue, sat, channel === "L" ? value / 100 : c.hslLightness, alpha));
            edgeSaturation = sat;
        } else if (channel === "S") {
            saturation = value / 100;
        } else {
            brightness = value / 100;
        }
        return true;
    }

    onOpened: clearEditor()
    onClosed: invalidInput = false

    component Marker: Rectangle {
        implicitWidth: Appearance.px(17)
        implicitHeight: implicitWidth
        radius: width / 2
        border.width: Appearance.px(2)
        border.color: "white"
        color: root.selectedColor
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            color: "transparent"
            border.width: 1
            border.color: "#88000000"
            radius: width / 2
        }
    }

    component ColorTrack: Controls.Slider {
        id: track
        property bool opacityTrack: false
        Layout.fillWidth: true
        implicitHeight: Appearance.px(24)
        padding: Appearance.px(8)
        stepSize: 0
        value: opacityTrack ? root.alpha : root.hue
        onMoved: {
            forceActiveFocus();
            if (opacityTrack)
                root.alpha = value;
            else
                root.hue = value;
        }

        background: Item {
            x: track.leftPadding
            y: (track.height - height) / 2
            width: track.availableWidth
            height: Appearance.px(12)
            Image {
                visible: track.opacityTrack
                anchors.fill: parent
                anchors.leftMargin: height / 2
                anchors.rightMargin: height / 2
                fillMode: Image.Tile
                source: "data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='12' height='12'><rect width='12' height='12' fill='white'/><path fill='silver' d='M0 0h6v6H0zM6 6h6v6H6z'/></svg>"
            }
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                gradient: track.opacityTrack ? fade : rainbow
                Gradient {
                    id: fade
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Appearance.withAlpha(root.selectedColor, 0) }
                    GradientStop { position: 1; color: Appearance.withAlpha(root.selectedColor, 1) }
                }
                Gradient {
                    id: rainbow
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#ff0000" }
                    GradientStop { position: 1/6; color: "#ffff00" }
                    GradientStop { position: 2/6; color: "#00ff00" }
                    GradientStop { position: 3/6; color: "#00ffff" }
                    GradientStop { position: 4/6; color: "#0000ff" }
                    GradientStop { position: 5/6; color: "#ff00ff" }
                    GradientStop { position: 1; color: "#ff0000" }
                }
            }
        }
        handle: Marker {
            x: track.leftPadding + track.visualPosition * track.availableWidth - width / 2
            y: (track.height - height) / 2
            color: track.opacityTrack ? root.selectedColor : Qt.hsva(root.hue, 1, 1, 1)
        }
    }

    contentItem: ColumnLayout {
        spacing: Appearance.spacingSmall
        Keys.onReturnPressed: root.confirm()
        Keys.onEnterPressed: root.confirm()

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacingSmall
            Rectangle {
                implicitHeight: Appearance.px(26)
                implicitWidth: implicitHeight * 2
                radius: height / 2
                color: SettingsPalette.layer1
                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    topLeftRadius: height / 2
                    bottomLeftRadius: height / 2
                    color: root.original
                }
                Rectangle {
                    x: width
                    width: parent.width / 2
                    height: parent.height
                    topRightRadius: height / 2
                    bottomRightRadius: height / 2
                    color: root.selectedColor
                }
                MouseArea {
                    id: resetMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.clearEditor();
                        root.setColor(root.original);
                    }
                }
                StyledToolTip {
                    useBarPalette: SettingsPalette.glassMode
                    visible: resetMouse.containsMouse
                    text: I18n.tr("reset")
                }
            }
            AppText {
                Layout.fillWidth: true
                text: root.title
                font.pixelSize: Appearance.fontSize
                font.weight: Font.DemiBold
                color: SettingsPalette.layer0Text
                elide: Text.ElideRight
            }
            CloseButton {
                iconColor: SettingsPalette.subtext
                hoverColor: SettingsPalette.layer1Active
                onClicked: root.close()
            }
        }

        Rectangle {
            id: plane
            Layout.fillWidth: true
            implicitHeight: Appearance.px(172)
            radius: Appearance.cardRadius
            color: Qt.hsva(root.hue, 1, 1, 1)
            Rectangle {
                anchors.fill: parent
                radius: plane.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "white" }
                    GradientStop { position: 1; color: "#00ffffff" }
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: plane.radius
                gradient: Gradient {
                    GradientStop { position: 0; color: "#00000000" }
                    GradientStop { position: 1; color: "black" }
                }
            }
            Marker {
                x: root.saturation * plane.width - width / 2
                y: (1 - root.brightness) * plane.height - height / 2
                color: Appearance.withAlpha(root.selectedColor, 1)
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                function update(point) {
                    root.saturation = Math.max(0, Math.min(1, point.x / width));
                    root.brightness = Math.max(0, Math.min(1, 1 - point.y / height));
                }
                onPressed: mouse => {
                    root.clearEditor();
                    update(mouse);
                }
                onPositionChanged: mouse => { if (pressed) update(mouse); }
            }
        }

        ColorTrack { Layout.topMargin: Appearance.spacingTiny }
        RowLayout {
            visible: root.allowAlpha
            Layout.fillWidth: true
            AppText {
                text: I18n.tr("opacity")
                color: SettingsPalette.subtext
                font.pixelSize: Appearance.smallFontSize
            }
            ColorTrack { opacityTrack: true }
            AppText {
                Layout.preferredWidth: Appearance.px(38)
                horizontalAlignment: Text.AlignRight
                text: Math.round(root.alpha * 100) + "%"
                color: SettingsPalette.layer0Text
                font.pixelSize: Appearance.smallFontSize
            }
        }

        SettingsChoices {
            Layout.fillWidth: true
            options: root.formats.map(name => ({ value: name, label: name }))
            currentValue: root.format
            onChosen: value => {
                root.clearEditor();
                root.format = value;
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacingSmall
            Repeater {
                model: root.format === "HEX" ? ["HEX"] : root.format.split("")
                delegate: Rectangle {
                    id: cell
                    required property string modelData
                    readonly property bool isHex: modelData === "HEX"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: Appearance.px(42)
                    radius: Appearance.fieldRadius
                    color: SettingsPalette.layer1
                    border.width: input.activeFocus ? 1 : 0
                    border.color: root.invalidInput ? SettingsPalette.error : SettingsPalette.primary

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Appearance.spacingSmall
                        anchors.rightMargin: Appearance.spacingSmall
                        spacing: Appearance.spacingTiny
                        AppText {
                            text: cell.modelData
                            color: SettingsPalette.subtext
                            font.pixelSize: Appearance.smallFontSize
                            font.weight: Font.DemiBold
                        }
                        AppTextField {
                            id: input
                            property string draft: ""
                            property bool editing: false
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.fillHeight: true
                            padding: 0
                            background: null
                            selectByMouse: true
                            color: SettingsPalette.layer0Text
                            font.pixelSize: Appearance.fontSize
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            text: editing ? draft : root.channelText(cell.modelData)
                            validator: RegularExpressionValidator {
                                regularExpression: cell.isHex ? /#?[0-9a-fA-F]{0,8}/ : /[0-9]{0,3}(\.[0-9]{0,3})?/
                            }
                            onActiveFocusChanged: {
                                if (activeFocus)
                                    selectAll();
                                else {
                                    editing = false;
                                    root.invalidInput = false;
                                }
                            }
                            onTextEdited: {
                                draft = text;
                                editing = true;
                                root.invalidInput = !root.editChannel(cell.modelData, draft);
                            }
                            onAccepted: root.confirm()
                        }
                        AppText {
                            visible: text.length > 0
                            text: cell.isHex ? (root.allowAlpha ? "#AARRGGBB" : "#RRGGBB")
                                : cell.modelData === "H" ? "°" : "SLV".includes(cell.modelData) ? "%"
                                : cell.modelData === "A" ? "/ 1" : ""
                            color: SettingsPalette.subtext
                            font.pixelSize: Appearance.smallFontSize
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Appearance.spacingTiny
            AppText {
                Layout.fillWidth: true
                text: root.hex
                color: SettingsPalette.subtext
                font.family: Appearance.monospaceFontFamily
                font.pixelSize: Appearance.smallFontSize
            }
            ActionButton {
                useBarPalette: SettingsPalette.glassMode
                icon: ""
                label: I18n.tr("cancel")
                onClicked: root.close()
            }
            ActionButton {
                useBarPalette: SettingsPalette.glassMode
                primary: true
                enabled: !root.invalidInput
                icon: "󰄬"
                label: I18n.tr("confirm")
                onClicked: root.confirm()
            }
        }
    }
}
