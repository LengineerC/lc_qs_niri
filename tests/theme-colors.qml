//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.common
import qs.modules.settings

ShellRoot {
    Window {
        visible: true
        width: 680
        height: 490
        color: SettingsPalette.page
        ThemeColorSettings { id: card; width: parent.width }
        Rectangle { id: wallpaper; y: 460; width: 30; height: 30; color: "#cc4411" }
    }

    Timer {
        id: test
        interval: 250
        running: Theme.startupThemeChecked && !Theme.generating
        repeat: true
        property int step: 0
        property string path: Theme.stateDirectory + "/test.png"
        property bool imageReady: false

        function check(ok, reason) {
            if (!ok) {
                console.error("Theme test", step, reason, Theme.mode, Theme.seedColor,
                    Theme.sourceColor, Theme.palette.m3primary, JSON.stringify(Theme.overrides));
                Qt.quit();
                throw new Error(reason);
            }
        }

        function finish() {
            console.log("THEME_OK");
            Qt.quit();
        }

        function checkPicker() {
            const picker = card.colorPicker;
            card.pickColor("tertiary", "#80227EBD");
            for (const format of ["HEX", "RGBA", "HSL", "HSV", "RGB"]) {
                picker.format = format;
                check(picker.hex === "#80227EBD", "lossless " + format);
            }
            picker.editChannel("R", "255");
            check(picker.hex === "#80FF7EBD", "RGB preserves alpha");
            check(!picker.editChannel("G", "256"), "reject out-of-range green");
            picker.format = "RGBA";
            picker.editChannel("A", "0");
            check(picker.hex === "#00FF7EBD", "fully transparent");
            picker.format = "HEX";
            check(picker.editChannel("HEX", "#80000000"), "ARGB input");
            picker.format = "HSL";
            picker.editChannel("H", "120");
            picker.editChannel("S", "100");
            picker.editChannel("L", "50");
            check(picker.hex === "#8000FF00", "HSL from black");
            picker.format = "HSV";
            picker.editChannel("S", "0");
            picker.editChannel("H", "240");
            picker.editChannel("S", "100");
            check(picker.hex === "#800000FF", "hue through gray");
            picker.confirm();
            check(Theme.palette.m3tertiary.toString() === "#800000ff", "apply alpha");
            card.pickColor("", "#3366cc");
            check(!picker.allowAlpha && !picker.editChannel("HEX", "#80000000"), "opaque seed");
            picker.editChannel("HEX", "445566");
            picker.close();
            check(ShellSettings.customThemeColor === "#3366cc", "cancel");
        }

        onTriggered: {
            if (Quickshell.env("PHASE") === "restore") {
                check(!ShellSettings.wallpaperAutoTheme && Theme.sourceColor === "#3366cc", "seed restored");
                check(Theme.palette.m3primary.toString() === "#112233", "light override restored");
                check(Theme.palette.m3tertiary.toString() === "#800000ff", "alpha restored");
                Theme.setOverride("primary", "");
                check(Theme.palette.m3primary.toString() === Theme.generatedColors.primary, "single reset");
                check(Theme.palette.m3secondary.toString() === "#225577", "other role unchanged");
                Theme.resetOverrides();
                check(Theme.palette.m3secondary.toString() === Theme.generatedColors.secondary, "mode reset");
                check(ShellSettings.themeColorOverrides.dark.primary === "#ffeebb", "dark edit retained");
                finish();
                return;
            }
            switch (step) {
            case 0:
                wallpaper.grabToImage(image => test.imageReady = image.saveToFile(test.path));
                Theme.fromColor("3366CC");
                break;
            case 1:
                check(imageReady && Theme.sourceColor === "#3366cc", "custom seed");
                Theme.setWallpaper(path, ShellSettings.wallpaperAutoTheme);
                Theme.setScheme("scheme-content");
                break;
            case 2:
                check(Theme.sourceColor === "#3366cc", "scheme respects manual seed");
                Theme.setOverride("primary", "#ffeebb");
                Theme.setMode("light");
                break;
            case 3:
                check(Theme.paletteMatchesMode() && !Theme.overrides.primary, "light defaults");
                Theme.setOverride("primary", "#112233");
                Theme.setOverride("secondary", "#225577");
                ShellSettings.wallpaperAutoTheme = true;
                break;
            case 4:
                check(Theme.sourceColor !== "#3366cc", "wallpaper seed");
                check(Theme.palette.m3primary.toString() === "#112233", "automatic adjustment");
                Theme.setMode("dark");
                break;
            case 5:
                check(Theme.palette.m3primary.toString() === "#ffeebb", "dark override");
                check(Theme.relativeLuminance(Theme.palette.m3onPrimary) < 0.15, "dark foreground");
                ShellSettings.wallpaperAutoTheme = false;
                break;
            case 6:
                check(Theme.sourceColor === "#3366cc", "manual seed recalled");
                Theme.setMode("light");
                break;
            case 7:
                check(Theme.palette.m3primary.toString() === "#112233", "light override");
                checkPicker();
                Theme.setMode("dark");
                Theme.setMode("light");
                Theme.setMode("dark");
                Theme.fromColor("#227ebd");
                Theme.fromColor("#995588");
                break;
            case 8:
                check(Theme.darkMode && Theme.paletteMatchesMode() && Theme.sourceColor === "#995588",
                    "rapid changes keep the last request");
                check(Theme.palette.m3primary.toString() === "#ffeebb", "rapid mode change");
                Theme.fromColor("#3366cc");
                Theme.setMode("light");
                break;
            case 9:
                finish();
                break;
            }
            ++step;
        }
    }
}
