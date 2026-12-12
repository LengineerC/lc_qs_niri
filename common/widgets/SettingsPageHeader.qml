pragma ComponentBehavior: Bound

import QtQuick
import qs.common

PopupHeader {
    showCloseButton: true
    showDivider: false
    headerRowHeight: Appearance.largeControlHeight
    iconSize: Appearance.px(20)
    iconSlotSize: Appearance.px(40)
    iconBackground: SettingsPalette.primaryContainer
    iconColor: SettingsPalette.primaryContainerText
    titleFontSize: Appearance.largeFontSize + Appearance.px(4)
    titleFontWeight: Font.Bold
    contentSpacing: Appearance.spacingMedium
}
