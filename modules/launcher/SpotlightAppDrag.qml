pragma ComponentBehavior: Bound

import QtQuick
import qs.common
import qs.services

Item {
    id: root

    required property string desktopId
    property string draggedId: ""

    Drag.dragType: Drag.Automatic
    Drag.supportedActions: Qt.CopyAction
    Drag.proposedAction: Qt.CopyAction
    Drag.mimeData: ({ "application/x-lc-spotlight-app": draggedId })
    Drag.onDragFinished: finish()

    function finish() {
        if (DockService.spotlightDragId === draggedId)
            DockService.spotlightDragId = "";
        draggedId = "";
        Drag.active = false;
    }

    DragHandler {
        target: null
        acceptedButtons: Qt.LeftButton
        enabled: ShellSettings.dockEnabled && root.desktopId.length > 0
        onActiveChanged: {
            if (!active || root.draggedId)
                return;
            root.draggedId = root.desktopId;
            DockService.spotlightDragId = root.draggedId;
            root.Drag.active = true;
        }
    }

    Component.onDestruction: if (draggedId) finish()
}
