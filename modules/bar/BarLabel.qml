pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.common

AppText {
    textFormat: Text.PlainText
    // Emoji fonts can supply colored bitmaps which ignore Text.color. Leave
    // ordinary labels on the direct text renderer, including at fractional scale.
    layer.enabled: ShellSettings.barFrostedGlass
        && /[\u00a9\u00ae\u203c\u2049\u2122\u2139\u2194-\u21aa\u231a-\u27bf\u2934\u2935\u2b00-\u2bff\u3030\u303d\u3297\u3299\ufe0f\ud83c-\ud83e]/.test(text)
    layer.effect: MultiEffect { saturation: -1 }
}
