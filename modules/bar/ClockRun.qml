pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Row {
    id: run
    required property string text

    readonly property color primaryInk: Appearance.barPrimary
    readonly property color accentInk: Appearance.barTertiary
    readonly property color colonInk: Appearance.mix(primaryInk, accentInk, 0.5)
    readonly property int clockFontSize:
        Appearance.fontSize + Appearance.px(3)

    readonly property int digitWidth: Appearance.px(14)
    readonly property int digitHeight: Appearance.px(18)
    spacing: Appearance.px(1)

    Repeater {
        model: run.text.length

        delegate: Item {
            id: cell
            required property int index
            readonly property string character: run.text.charAt(index)
            readonly property bool numeric: /[0-9]/.test(character)
            // The second digit of each pair uses the accent in both orientations.
            readonly property bool accented: numeric
                && /(?:^|\D)(?:\d\d)*\d$/.test(run.text.slice(0, index))
            readonly property bool period: /[AP]M/.test(run.text.slice(index, index + 2))
                || (character === "M" && index > 0 && /[AP]/.test(run.text.charAt(index - 1)))
            readonly property bool colon: character === ":"
            width: numeric ? run.digitWidth
                : period ? Appearance.px(character === "M" ? 17 : 14)
                : colon ? Appearance.px(9)
                : character === " " ? Appearance.px(4) : literal.implicitWidth
            height: run.digitHeight

            AnimatedDigit {
                anchors.fill: parent
                visible: cell.numeric || cell.period
                value: cell.numeric || cell.period ? cell.character : ""
                fillColor: cell.accented ? run.accentInk : run.primaryInk
            }

            Column {
                anchors.centerIn: parent
                visible: cell.colon
                spacing: Appearance.px(3)
                Repeater {
                    model: cell.colon ? 2 : 0
                    Rectangle {
                        width: Appearance.px(5)
                        height: width
                        radius: width / 2
                        color: run.colonInk
                    }
                }
            }

            BarLabel {
                id: literal
                visible: !cell.numeric && !cell.period && !cell.colon
                anchors.centerIn: parent
                text: cell.character
                color: run.primaryInk
                font.pixelSize: run.clockFontSize
                font.weight: Font.ExtraBold
            }
        }
    }

    component AnimatedDigit: Item {
        id: digit

        required property string value
        required property color fillColor
        property string displayedValue: ""
        property string outgoingValue: ""
        property real progress: 1
        property bool initialized: false

        implicitWidth: run.digitWidth
        implicitHeight: run.digitHeight
        clip: true

        function updateValue() {
            if (!initialized)
                return;
            if (value === displayedValue)
                return;
            slideAnimation.stop();
            if (!value || !displayedValue) {
                outgoingValue = "";
                displayedValue = value;
                progress = 1;
                return;
            }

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
            width: parent.width
            height: parent.height
            y: digit.progress * parent.height
            visible: digit.outgoingValue !== ""
            value: digit.outgoingValue
            fillColor: digit.fillColor
            opacity: 1 - digit.progress * 0.35
        }

        ClockDigit {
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
