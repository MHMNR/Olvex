
import QtQuick
import Quickshell
import qs.modules.bar as Bar

Region {
    id: root

    required property Bar.BarWrapper bar
    required property Panels panels
    required property var win
    required property var morph

    readonly property real s: (win && win.uiScale !== undefined) ? win.uiScale : 1.0
    readonly property real borderThickness: win.safeBorder.thickness
    readonly property real clampedThickness: win.safeBorder.clampedThickness
    readonly property bool borderFloating: win.safeBorder.floating

    readonly property real topEdgeTrigger: 4
    readonly property real bottomEdgeTrigger: 4
    readonly property real rightEdgeTrigger: 3
    readonly property real leftEdgeTrigger: 8

    readonly property real scaledClampedThickness: clampedThickness * s
    readonly property real scaledDragMaskPadding: win.dragMaskPadding * s

    readonly property real topInset: root.bar.isTop
        ? (root.bar.shouldBeVisible ? Math.max(root.bar.clampedWidth, root.bar.implicitHeight) * s : Math.max(topEdgeTrigger, scaledClampedThickness))
        : Math.max(topEdgeTrigger, scaledClampedThickness)
    readonly property real bottomInset: root.bar.isBottom
        ? (root.bar.shouldBeVisible ? Math.max(root.bar.clampedWidth, root.bar.implicitHeight) * s : Math.max(bottomEdgeTrigger, scaledClampedThickness))
        : Math.max(bottomEdgeTrigger, scaledClampedThickness)
    readonly property real rightInset: root.bar.isRight
        ? (root.bar.shouldBeVisible ? Math.max(root.bar.clampedWidth, root.bar.implicitWidth) * s : Math.max(rightEdgeTrigger, scaledClampedThickness))
        : Math.max(rightEdgeTrigger, scaledClampedThickness)
    readonly property real leftInset: root.bar.position === "left"
        ? (root.bar.shouldBeVisible ? Math.max(root.bar.clampedWidth, root.bar.implicitWidth) * s : Math.max(leftEdgeTrigger, scaledClampedThickness))
        : Math.max(leftEdgeTrigger, scaledClampedThickness)

    x: leftInset + scaledDragMaskPadding
    y: topInset + scaledDragMaskPadding
    width: Math.max(0, win.width - leftInset - rightInset - scaledDragMaskPadding * 2)
    height: Math.max(0, win.height - topInset - bottomInset - scaledDragMaskPadding * 2)
    intersection: Intersection.Xor

    R {
        panel: root.panels.dashboard
        readonly property string edge: root.panels.edgeLayout.dashboardEdge
        x: {
            if (edge === "left")
                return 0;
            if (edge === "right")
                return Math.max(0, root.win.width - width);
            return Math.floor((panel.x + (root.bar.position === "left" ? root.bar.implicitWidth : root.borderThickness) + gap) * root.s);
        }
        y: {
            if (edge === "left" || edge === "right")
                return Math.max(0, Math.floor((panel.y + root.panels.topMargin) * root.s));
            if (edge === "bottom")
                return Math.max(0, root.win.height - height);
            return 0;
        }
        customWidth: {
            if (edge === "top" || edge === "bottom")
                return panel.width;
            if (root.panels.dashboard.visible) {
                if (root.panels.dashboard.offsetScale < 1)
                    return root.panels.dashboard.width * (1 - root.panels.dashboard.offsetScale) + root.borderThickness;
                if (root.panels.dashboard.peekOffset > 0)
                    return Math.max(0, root.panels.dashboard.peekOffset - 10) + root.borderThickness;
            }
            return 0;
        }
        customHeight: {
            if (edge === "left" || edge === "right")
                return panel.height;
            if (root.panels.dashboard.visible) {
                if (root.panels.dashboard.offsetScale < 1) {
                    return root.panels.dashboard.height * (1 - root.panels.dashboard.offsetScale) + root.borderThickness;
                } else if (root.panels.dashboard.peekOffset > 0) {
                    return Math.max(0, root.panels.dashboard.peekOffset - 10) + root.borderThickness;
                }
            }
            return 0;
        }
    }

    R {
        panel: root.panels.launcher
        y: Math.max(0, root.win.height - height - (root.bar.isBottom ? Math.ceil(root.bar.implicitHeight * root.s) : 0))
        customHeight: (1 - root.panels.launcher.offsetScale) > 0 ? (panel.height * (1 - root.panels.launcher.offsetScale) + root.borderThickness) : 0
    }

    R {
        panel: root.panels.wallpaperSelector
        y: Math.max(0, root.win.height - height - (root.bar.isBottom ? Math.ceil(root.bar.implicitHeight * root.s) : 0))
        customHeight: (1 - root.panels.wallpaperSelector.offsetScale) > 0 ? (panel.height * (1 - root.panels.wallpaperSelector.offsetScale) + root.borderThickness) : 0
    }

    R {
        id: sessionRegion

        panel: root.panels.powermenuWrapper
        x: Math.max(0, root.win.width - width - (root.bar.isRight ? Math.ceil(root.bar.implicitWidth * root.s) : 0))
        customWidth: (1 - root.panels.powermenu.offsetScale) > 0 ? (panel.width * (1 - root.panels.powermenu.offsetScale) + root.borderThickness) : 0
    }

    R {
        panel: root.panels.notifications
        y: root.bar.isTop ? Math.ceil(root.bar.implicitHeight * root.s) : 0
        customHeight: panel.height > 0 ? (panel.height + root.borderThickness) : 0
    }

    R {
        // QS / qspanel slides in from right (or left when bar is right)
        panel: root.panels.qspanel
        readonly property real exTop: panel.expansionExtraTop ?? 0
        readonly property real exBot: panel.expansionExtraBottom ?? 0
        readonly property real exLeft: panel.expansionExtraLeft ?? 0
        readonly property real exRight: panel.expansionExtraRight ?? 0
        x: (root.panels.edgeLayout.qsEdge === "left") ? 0 : Math.max(0, root.win.width - width)
        y: Math.max(0, Math.floor((panel.y - exTop + root.panels.topMargin) * root.s))
        customWidth: (1 - root.panels.qspanel.offsetScale) > 0
            ? ((panel.width + exLeft + exRight) * (1 - root.panels.qspanel.offsetScale) + root.borderThickness)
            : 0
        customHeight: panel.height > 0 ? (panel.height + exTop + exBot + root.borderThickness) : 0
    }

    R {
        // Separated Notification Center panel slides in from right (or left when bar is right)
        panel: root.panels.notificationcenter
        x: (root.panels.edgeLayout.qsEdge === "left") ? 0 : Math.max(0, root.win.width - width)
        y: Math.max(0, Math.floor((panel.y + root.panels.topMargin) * root.s))
        customWidth: (1 - root.panels.notificationcenter.offsetScale) > 0
            ? (panel.width * (1 - root.panels.notificationcenter.offsetScale) + root.borderThickness)
            : 0
        customHeight: panel.height > 0 ? (panel.height + root.borderThickness) : 0
    }

    R {
        panel: root.panels.secondaryPanel
        y: root.bar.isBottom ? 0 : (root.win.height - height)
        customHeight: root.panels.secondaryPanelVisible ? panel.height : 0
    }

    R {
        panel: root.panels.popoutsWrapper
        customWidth: root.bar.isHorizontal ? panel.width : ((1 - root.panels.popoutsWrapper.offsetScale) > 0 ? (panel.width * (1 - root.panels.popoutsWrapper.offsetScale)) : 0)
        customHeight: root.bar.isHorizontal ? ((1 - root.panels.popoutsWrapper.offsetScale) > 0 ? (panel.height * (1 - root.panels.popoutsWrapper.offsetScale)) : 0) : panel.height
    }

    R {
        panel: root.panels.toasts
        customWidth: root.panels.toasts.implicitHeight > 0 ? root.panels.toasts.width : 0
        customHeight: root.panels.toasts.implicitHeight > 0 ? root.panels.toasts.height : 0
    }

    Region {
        // Launcher corner hot zone matching OsIcon corner (top-left on top bar, bottom-right on right bar, bottom-left otherwise)
        x: root.bar.isRight ? (root.win.width - width) : 0
        width: Math.max(48 * root.s, root.bar.isHorizontal ? (48 * root.s) : Math.max(root.bar.clampedWidth, root.bar.implicitWidth) * root.s)
        height: Math.max(6, root.scaledClampedThickness)
        y: root.bar.isTop ? 0 : Math.max(0, root.win.height - height)
        intersection: Intersection.Subtract
    }

    Region {
        // Bottom panel-side corner hot zone (bottom-left when bar is right, bottom-right otherwise)
        width: Math.max(12 * root.s, root.scaledClampedThickness)
        height: Math.max(12 * root.s, root.scaledClampedThickness)
        x: (root.panels.edgeLayout.qsEdge === "left") ? 0 : Math.max(0, root.win.width - width)
        y: Math.max(0, root.win.height - height - (root.bar.isBottom ? Math.ceil(root.bar.implicitHeight * root.s) : 0))
        intersection: Intersection.Subtract
    }

    component R: Region {
        required property Item panel
        property real customWidth: panel.width
        property real customHeight: panel.height

        readonly property int gap: root.borderFloating ? (win.safeBorder.gap ?? 5) : 0

        x: Math.floor((panel.x + (root.bar.position === "left" ? root.bar.implicitWidth : root.borderThickness) + gap) * root.s)
        y: Math.floor((panel.y + (root.bar.isTop ? root.bar.implicitHeight : root.borderThickness) + gap) * root.s)
        width: customWidth > 0 && customHeight > 0 ? Math.ceil(customWidth * root.s) : 0
        height: customWidth > 0 && customHeight > 0 ? Math.ceil(customHeight * root.s) : 0
        intersection: Intersection.Subtract
    }
}
