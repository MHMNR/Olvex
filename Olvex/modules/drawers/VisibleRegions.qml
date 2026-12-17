import QtQuick
import Quickshell
import qs.modules.bar as Bar
import qs.services

Region {
    id: root

    required property Bar.BarWrapper bar
    required property Panels panels
    required property var win
    required property var morph
    required property var notifMorph
    required property var audioBrightnessMorph
    required property var trayMorph
    required property var workspaceMorph

    readonly property real s: (win && win.uiScale !== undefined) ? win.uiScale : 1.0
    readonly property int blobPad: Math.ceil(((win.safeBorder ? win.safeBorder.smoothing : 32) * 2 + 40) * s)
    readonly property int panelPad: blobPad + Math.ceil(48 * s)
    readonly property int cornerCap: win.borderRounding > 0 ? Math.ceil((win.borderRounding + 8) * s) + blobPad : 0
    readonly property string secEdge: panels.edgeLayout.secondaryEdge
    readonly property bool secVert: secEdge === "left" || secEdge === "right"
    readonly property real secBorderThickness: {
        if (secEdge === "top") return win.topBorderHeight;
        if (secEdge === "bottom") return win.bottomBorderHeight;
        if (secEdge === "left") return win.leftBorderWidth;
        if (secEdge === "right") return win.rightBorderWidth;
        return 0;
    }
    readonly property bool secStripActive: (secEdge !== "") && (secBorderThickness > 0.5 || (panels.secondaryPanel.visible && panels.secondaryPanel.opacity > 0.001))

    x: 0
    y: 0
    width: 0
    height: 0
    intersection: Intersection.Combine

    // Bar edge strip + screen rounded corners
    Region {
        x: root.bar.isHorizontal ? 0 : (root.bar.isRight ? Math.max(0, root.win.width - width) : 0)
        y: root.bar.isBottom ? Math.max(0, root.win.height - height) : 0
        width: (root.bar.visible || root.win.borderRounding > 0)
            ? (root.bar.isHorizontal ? root.win.width : Math.min(root.win.width, Math.ceil((root.bar.implicitWidth + root.win.borderRounding + 12) * root.s) + root.blobPad))
            : 0
        height: (root.bar.visible || root.win.borderRounding > 0)
            ? (root.bar.isHorizontal ? Math.min(root.win.height, Math.ceil((root.bar.implicitHeight + root.win.borderRounding + 12) * root.s) + root.blobPad) : root.win.height)
            : 0
        intersection: Intersection.Combine
    }

    // Opposite-edge top/left concave screen corner cap
    Region {
        width: root.cornerCap
        height: root.cornerCap
        x: root.bar.isRight ? 0 : Math.max(0, root.win.width - width)
        y: root.bar.isTop ? Math.max(0, root.win.height - height) : 0
        intersection: Intersection.Combine
    }

    // Opposite-edge bottom/left concave screen corner cap
    Region {
        width: !root.secStripActive ? root.cornerCap : 0
        height: width
        x: (root.bar.isRight || root.bar.isTop || root.bar.isBottom) ? 0 : Math.max(0, root.win.width - width)
        y: root.bar.isBottom ? 0 : Math.max(0, root.win.height - height)
        intersection: Intersection.Combine
    }

    // Secondary panel strip (supports all 4 edges: top, bottom, left, right)
    Region {
        x: root.secEdge === "right" ? Math.max(0, root.win.width - width) : 0
        y: root.secEdge === "bottom" ? Math.max(0, root.win.height - height) : 0
        width: !root.secStripActive
            ? 0
            : (root.secVert
                ? Math.min(root.win.width, Math.ceil((Math.max(root.secBorderThickness, 96) + root.win.borderRounding) * root.s) + root.blobPad)
                : root.win.width)
        height: !root.secStripActive
            ? 0
            : (root.secVert
                ? root.win.height
                : Math.min(root.win.height, Math.ceil((Math.max(root.secBorderThickness, 96) + root.win.borderRounding) * root.s) + root.blobPad))
        intersection: Intersection.Combine
    }

    // Drawers & panels inside `panels`
    PanelRegion {
        panel: root.panels.dashboard
    }

    PanelRegion {
        panel: root.panels.launcher
    }

    PanelRegion {
        panel: root.panels.wallpaperSelector
    }

    PanelRegion {
        panel: root.panels.notifications
    }

    PanelRegion {
        panel: root.panels.qspanel
        extraTop: panel.expansionExtraTop ?? 0
        extraBottom: panel.expansionExtraBottom ?? 0
        extraLeft: panel.expansionExtraLeft ?? 0
        extraRight: panel.expansionExtraRight ?? 0
    }

    PanelRegion {
        panel: root.panels.notificationcenter
    }

    PanelRegion {
        panel: root.panels.popoutsWrapper
    }

    PanelRegion {
        panel: root.panels.toasts
        active: panel !== null && panel.visible && panel.implicitHeight > 0 && panel.width > 0
        pad: Math.ceil(36 * root.s)
    }

    PanelRegion {
        panel: root.panels.contextMenuContainer
        active: panel !== null && panel.visible && panel.opacity > 0.001 && panel.width > 0 && panel.height > 0
    }

    PanelRegion {
        panel: root.panels.overflowFlyoutContainer
        active: panel !== null && panel.visible && panel.opacity > 0.001 && panel.width > 0 && panel.height > 0
    }

    // Morph overlays (direct children of revealContainer)
    OverlayRegion {
        active: Boolean(root.morph && (root.morph.active || root.morph.morphAnimating))
        card: root.morph ? root.morph.musicPill : null
    }

    OverlayRegion {
        active: Boolean(root.notifMorph && (root.notifMorph.active || root.notifMorph.morphAnimating))
        card: root.notifMorph ? root.notifMorph.notifCard : null
    }

    OverlayRegion {
        active: Boolean(root.audioBrightnessMorph && (root.audioBrightnessMorph.active || root.audioBrightnessMorph.morphAnimating))
        card: root.audioBrightnessMorph ? root.audioBrightnessMorph.morphCard : null
    }

    OverlayRegion {
        active: Boolean(root.trayMorph && (root.trayMorph.active || root.trayMorph.morphAnimating))
        card: root.trayMorph ? root.trayMorph.morphCard : null
    }

    OverlayRegion {
        active: Boolean(root.workspaceMorph && (root.workspaceMorph.active || root.workspaceMorph.morphAnimating))
        card: root.workspaceMorph ? root.workspaceMorph.morphCard : null
    }

    // Active Tooltip popup (reparented to revealContainer)
    Region {
        readonly property var tip: Visibilities.activeTooltipPopup || (root.win ? root.win.activeTooltipPopup : null)
        readonly property bool sameWindow: Boolean(tip && tip.parent && root.win && root.win.scaledContentRoot && (tip.parent === root.win.scaledContentRoot || tip.parent.Window.window === root.win.scaledContentRoot.Window.window))
        readonly property real tipW: tip ? Math.max(tip.width || 0, tip.targetWidth || 0) : 0
        readonly property real tipH: tip ? Math.max(tip.height || 0, tip.targetHeight || 0) : 0
        readonly property bool tipActive: Boolean(sameWindow && tip.visible && tipW > 0 && tipH > 0)
        readonly property point p0: tipActive ? tip.parent.mapToItem(null, tip.x, tip.y) : Qt.point(0, 0)
        readonly property point p1: tipActive ? tip.parent.mapToItem(null, tip.x + tipW, tip.y + tipH) : Qt.point(0, 0)
        readonly property int tipPad: Math.ceil(20 * root.s)

        x: tipActive ? Math.max(0, Math.floor(Math.min(p0.x, p1.x)) - tipPad) : 0
        y: tipActive ? Math.max(0, Math.floor(Math.min(p0.y, p1.y)) - tipPad) : 0
        width: tipActive ? Math.max(0, Math.min(root.win.width, Math.ceil(Math.max(p0.x, p1.x)) + tipPad) - x) : 0
        height: tipActive ? Math.max(0, Math.min(root.win.height, Math.ceil(Math.max(p0.y, p1.y)) + tipPad) - y) : 0
        intersection: Intersection.Combine
    }

    component PanelRegion: Region {
        required property Item panel
        property bool active: panel !== null && panel.visible && panel.width > 0 && panel.height > 0
        property int pad: root.panelPad
        property real extraTop: 0
        property real extraBottom: 0
        property real extraLeft: 0
        property real extraRight: 0

        readonly property int rawX: active ? Math.floor((root.panels.x + panel.x - extraLeft) * root.s) - pad : 0
        readonly property int rawY: active ? Math.floor((root.panels.y + panel.y - extraTop) * root.s) - pad : 0
        readonly property int rawRight: active ? Math.ceil((root.panels.x + panel.x + panel.width + extraRight) * root.s) + pad : 0
        readonly property int rawBottom: active ? Math.ceil((root.panels.y + panel.y + panel.height + extraBottom) * root.s) + pad : 0

        x: active ? Math.max(0, rawX) : 0
        y: active ? Math.max(0, rawY) : 0
        width: active ? Math.max(0, Math.min(root.win.width, rawRight) - x) : 0
        height: active ? Math.max(0, Math.min(root.win.height, rawBottom) - y) : 0
        intersection: Intersection.Combine
    }

    component OverlayRegion: Region {
        required property bool active
        required property Item card
        readonly property bool valid: active && card !== null && card.width > 0 && card.height > 0
        readonly property int rawX: valid ? Math.floor(card.x * root.s) - root.panelPad : 0
        readonly property int rawY: valid ? Math.floor(card.y * root.s) - root.panelPad : 0
        readonly property int rawRight: valid ? Math.ceil((card.x + card.width) * root.s) + root.panelPad : 0
        readonly property int rawBottom: valid ? Math.ceil((card.y + card.height) * root.s) + root.panelPad : 0

        x: valid ? Math.max(0, rawX) : 0
        y: valid ? Math.max(0, rawY) : 0
        width: valid ? Math.max(0, Math.min(root.win.width, rawRight) - x) : 0
        height: valid ? Math.max(0, Math.min(root.win.height, rawBottom) - y) : 0
        intersection: Intersection.Combine
    }
}
