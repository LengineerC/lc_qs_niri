pragma ComponentBehavior: Bound

import QtQuick
import qs.common
import qs.common.widgets

SurfaceCard {
    useBarPalette: SettingsPalette.glassMode
    radius: Appearance.panelRadius
    surfaceColor: SettingsPalette.card
    border.color: SettingsPalette.cardEdge
    padding: Appearance.panelPadding
    contentSpacing: Appearance.px(10)
}
