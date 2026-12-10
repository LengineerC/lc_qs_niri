pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import qs.common
import qs.services

Loader {
    id: root

    property bool applyMaterial: true
    property bool sampleWallpaper: false
    property bool lensShape: false
    property bool popupProfile: false
    property real popupProgress: 0
    property real shapePadding: 0
    property real controlHeight: height
    property real cornerRadius: 0
    property real tintAmount: Theme.darkMode ? 0.62 : 0.85
    property color tint: Appearance.barGlassBaseColor
    property point windowOffset: Qt.point(0, 0)
    property real transformProgress: 0
    readonly property bool drawing: status === Loader.Ready
    readonly property bool rendererAvailable: GraphicsInfo.api !== GraphicsInfo.Unknown
        && GraphicsInfo.api !== GraphicsInfo.Software
        && GraphicsInfo.api !== GraphicsInfo.Null

    active: applyMaterial && ShellSettings.barLiquidGlass && visible
        && width > 0 && height > 0 && rendererAvailable

    sourceComponent: ShaderEffect {
        id: material

        fragmentShader: Qt.resolvedUrl(root.popupProfile
            ? "../../shaders/liquid_glass_popup.frag.qsb" : "../../shaders/liquid_glass.frag.qsb")
        readonly property real cornerRadius: root.cornerRadius
        readonly property real unit: Appearance.scale
        readonly property real tintAmount: root.tintAmount
        readonly property vector2d resolution: Qt.vector2d(width, height)
        readonly property vector2d viewport: Qt.vector2d(
            Math.max(1, root.Screen.width), Math.max(1, root.Screen.height))
        readonly property color tint: Appearance.withAlpha(root.tint, 1)
        readonly property real lens: root.lensShape ? 1 : 0
        readonly property real darkGlass: Theme.darkMode ? 1 : 0
        readonly property real popupProgress: root.popupProgress
        readonly property real shapePadding: root.shapePadding
        readonly property real controlHeight: root.controlHeight
        readonly property real deviceScale: Math.max(1,
            root.Window.window?.devicePixelRatio ?? root.Screen.devicePixelRatio)
        readonly property var backdrop: backgroundImage
        readonly property real backdropAmount: backgroundImage.status === Image.Ready ? 0.58 : 0
        readonly property int fillMode: WallpaperService.imageFillMode
        readonly property vector2d repeatAxes: Qt.vector2d(
            fillMode === Image.Tile || fillMode === Image.TileHorizontally ? 1 : 0,
            fillMode === Image.Tile || fillMode === Image.TileVertically ? 1 : 0)
        readonly property vector4d backdropTransform: {
            if (backdropAmount === 0)
                return Qt.vector4d(0, 0, 1, 1);

            const imageWidth = Math.max(1, backgroundImage.implicitWidth);
            const imageHeight = Math.max(1, backgroundImage.implicitHeight);
            const scaleX = viewport.x / imageWidth;
            const scaleY = viewport.y / imageHeight;
            let w = viewport.x;
            let h = viewport.y;
            if (fillMode === Image.PreserveAspectCrop || fillMode === Image.PreserveAspectFit) {
                const scale = fillMode === Image.PreserveAspectCrop
                    ? Math.max(scaleX, scaleY) : Math.min(scaleX, scaleY);
                w = imageWidth * scale;
                h = imageHeight * scale;
            } else if (fillMode !== Image.Stretch) {
                w = fillMode === Image.TileVertically ? viewport.x : imageWidth;
                h = fillMode === Image.TileHorizontally ? viewport.y : imageHeight;
            }

            // mapToItem also accounts for the panel's reveal transforms. Read
            // ancestor positions and sizes so the mapping updates as they move.
            let geometry = root.transformProgress;
            for (let item = root; item; item = item.parent)
                geometry += item.x + item.y + item.width + item.height + item.scale;
            const origin = Number.isFinite(geometry) ? root.mapToItem(null, 0, 0) : Qt.point(0, 0);
            const left = repeatAxes.x > 0 ? 0 : (viewport.x - w) / 2;
            const top = repeatAxes.y > 0 ? 0 : (viewport.y - h) / 2;
            if (!root.popupProfile)
                return Qt.vector4d((origin.x + root.windowOffset.x - left) / w,
                    (origin.y + root.windowOffset.y - top) / h, 1 / w, 1 / h);
            const end = root.mapToItem(null, root.width, root.height);
            return Qt.vector4d((origin.x + root.windowOffset.x - left) / w,
                (origin.y + root.windowOffset.y - top) / h,
                (end.x - origin.x) / Math.max(1, root.width) / w,
                (end.y - origin.y) / Math.max(1, root.height) / h);
        }

        Image {
            id: backgroundImage

            visible: false
            source: {
                const url = root.sampleWallpaper ? WallpaperService.fileUrl(WallpaperService.currentPath) : "";
                // Keep the mipmapped wallpaper separate from the plain image in Qt's texture cache.
                return url && root.popupProfile ? url + "#glass-mipmaps" : url;
            }
            sourceSize.width: material.fillMode === Image.Pad || material.repeatAxes.x || material.repeatAxes.y
                ? -1 : 1600
            asynchronous: true
            smooth: true
            mipmap: root.popupProfile
        }
    }
}
