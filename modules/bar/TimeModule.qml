pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import "BarDateTime.js" as BarDateTime

MouseArea {
    id: root

    signal activated

    property bool vertical: false
    property bool showDate: true

    readonly property color firstDigitColor: ShellSettings.barFrostedGlass
        ? Appearance.barLayer0Text : Appearance.primary
    readonly property color secondDigitColor: ShellSettings.barFrostedGlass
        ? Appearance.barSubtext : Appearance.tertiary
    readonly property color colonColor:
        Appearance.withAlpha(Appearance.barSubtext, 0.45)
    readonly property real horizontalClockWidth: horizontalClock.implicitWidth + Appearance.px(18)
    readonly property real horizontalDateWidth: dateSeparator.implicitWidth + dateLabel.implicitWidth
        + 2 * (Appearance.px(4) + timeRow.spacing)
    readonly property int clockFontSize:
        Appearance.fontSize + Appearance.px(3)
    property real digitWeight: 3 * Appearance.scale

    readonly property int digitWidth: Appearance.px(13)
    readonly property int digitHeight: Appearance.px(17)
    readonly property int colonWidth: Appearance.px(7)
    readonly property string timeText:
        I18n.locale.toString(now, ShellSettings.timeFormat)
    readonly property string dateText:
        I18n.locale.toString(now, ShellSettings.dateFormat)

    property date now: new Date()

    function digitOrdinalAt(characterIndex) {
        let ordinal = 0;
        for (let index = 0; index < characterIndex; ++index) {
            if (/[0-9]/.test(timeText.charAt(index)))
                ++ordinal;
        }
        return ordinal;
    }

    function digitColorAt(characterIndex) {
        return digitOrdinalAt(characterIndex) % 2 === 0
            ? firstDigitColor : secondDigitColor;
    }

    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    implicitWidth: vertical ? Appearance.barHeight : timeRow.implicitWidth + Appearance.px(18)
    implicitHeight: vertical ? verticalTime.implicitHeight + Appearance.px(12) : Appearance.barHeight
    onClicked: activated()

    BarControlSurface {
        control: root
        vertical: root.vertical
    }

    RowLayout {
        id: timeRow
        visible: !root.vertical

        anchors.centerIn: parent
        spacing: Appearance.px(1)

        Row {
            id: horizontalClock
            spacing: timeRow.spacing

            Repeater {
                model: root.timeText.length

                delegate: Item {
                    required property int index

                    readonly property string character:
                        root.timeText.charAt(index)
                    readonly property bool isDigit: /[0-9]/.test(character)
                    readonly property bool isColon: character === ":"

                    implicitWidth: isDigit
                        ? root.digitWidth
                        : isColon ? root.colonWidth
                        : staticCharacter.implicitWidth
                    implicitHeight: root.digitHeight

                    AnimatedDigit {
                        visible: parent.isDigit
                        anchors.fill: parent
                        value: parent.character
                        fillColor: root.digitColorAt(parent.index)
                    }

                    Item {
                        id: colon

                        visible: parent.isColon
                        anchors.fill: parent

                        Repeater {
                            model: [0.36, 0.67]

                            delegate: Rectangle {
                                required property real modelData

                                width: Math.max(3, colon.width * 0.60)
                                height: width
                                radius: width / 2
                                x: (colon.width - width) / 2 - Appearance.px(1)
                                y: modelData * colon.height - height / 2
                                color: root.colonColor
                            }
                        }
                    }

                    AppText {
                        id: staticCharacter

                        visible: !parent.isDigit && !parent.isColon
                        anchors.centerIn: parent
                        text: parent.character
                        color: root.firstDigitColor
                        font {
                            family: Appearance.fontFamily
                            pixelSize: root.clockFontSize
                            weight: Font.ExtraBold
                        }
                    }
                }
            }
        }

        AppText {
            id: dateSeparator
            visible: root.showDate
            Layout.leftMargin: Appearance.px(4)
            Layout.rightMargin: Appearance.px(4)
            text: "|"
            color: Appearance.barSubtext
            verticalAlignment: Text.AlignVCenter
            font {
                family: Appearance.fontFamily
                pixelSize: Appearance.fontSize
            }
        }

        AppText {
            id: dateLabel
            visible: root.showDate
            text: root.dateText
            color: Appearance.barLayer1Text
            verticalAlignment: Text.AlignVCenter
            font {
                family: Appearance.fontFamily
                pixelSize: Appearance.fontSize
            }
        }
    }

    Column {
        id: verticalTime
        visible: root.vertical
        anchors.centerIn: parent
        spacing: Appearance.px(2)
        Repeater {
            model: BarDateTime.fieldFormats(ShellSettings.timeFormat, false)
            delegate: Row {
                id: timePair
                required property string modelData
                readonly property string digits: I18n.locale.toString(root.now, modelData)
                scale: Math.min(1, (root.width - Appearance.px(6)) / Math.max(1, implicitWidth))
                anchors.horizontalCenter: parent.horizontalCenter
                Repeater {
                    model: timePair.digits.length
                    delegate: Item {
                        id: timeCharacter
                        required property int index
                        readonly property string character: timePair.digits.charAt(index)
                        readonly property bool isDigit: /[0-9]/.test(character)
                        width: isDigit ? root.digitWidth : literal.implicitWidth
                        height: root.digitHeight
                        AnimatedDigit {
                            anchors.fill: parent
                            visible: timeCharacter.isDigit
                            value: timeCharacter.character
                            fillColor: timeCharacter.index % 2 === 0 ? root.firstDigitColor : root.secondDigitColor
                        }
                        AppText {
                            id: literal
                            anchors.centerIn: parent
                            visible: !timeCharacter.isDigit
                            text: timeCharacter.character
                            color: root.firstDigitColor
                            font.pixelSize: root.clockFontSize
                        }
                    }
                }
            }
        }
        Repeater {
            model: root.showDate ? BarDateTime.fieldFormats(ShellSettings.dateFormat, true) : []
            delegate: AppText {
                required property string modelData
                anchors.horizontalCenter: verticalTime.horizontalCenter
                text: I18n.locale.toString(root.now, modelData)
                scale: Math.min(1, (root.width - Appearance.px(6)) / Math.max(1, implicitWidth))
                color: Appearance.barLayer1Text
                font.pixelSize: Appearance.px(10)
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    component AnimatedDigit: Item {
        id: digit

        required property string value
        required property color fillColor
        property string displayedValue: ""
        property string outgoingValue: ""
        property real progress: 1
        property bool initialized: false

        implicitWidth: root.digitWidth
        implicitHeight: root.digitHeight
        clip: true

        function updateValue() {
            if (!initialized)
                return;
            if (value === displayedValue)
                return;

            slideAnimation.stop();
            outgoingValue = displayedValue;
            displayedValue = value;
            progress = 0;
            slideAnimation.start();
        }

        onValueChanged: updateValue()

        Component.onCompleted: {
            displayedValue = value;
            initialized = true;
        }

        ClockDigit {
            stroke: Math.max(1, root.digitWeight)
            width: parent.width
            height: parent.height
            y: digit.progress * parent.height
            visible: digit.outgoingValue !== ""
            value: digit.outgoingValue
            fillColor: digit.fillColor
            opacity: 1 - digit.progress * 0.35
        }

        ClockDigit {
            stroke: Math.max(1, root.digitWeight)
            width: parent.width
            height: parent.height
            y: (digit.progress - 1) * parent.height
            value: digit.displayedValue
            fillColor: digit.fillColor
            opacity: 0.65 + digit.progress * 0.35
        }

        NumberAnimation {
            id: slideAnimation

            target: digit
            property: "progress"
            from: 0
            to: 1
            duration: Math.max(180,
                Math.round(ShellSettings.animationDuration * 0.8))
            easing.type: Easing.OutCubic
            onFinished: digit.outgoingValue = ""
        }
    }
}
