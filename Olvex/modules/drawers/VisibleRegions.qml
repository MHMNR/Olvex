import QtQuick
import Quickshell
import qs.modules.bar as Bar

Region {
    id: root

    required property Bar.BarWrapper bar
    required property Panels panels
    required property var win
    required property var morph
    required property var notifMorph
    required property var audioBrightnessMorph

    readonly property real s: (win && win.uiScale !== undefined) ? win.uiScale : 1.0
    readonly property int blobPad: Math.ceil(((win.safeBorder ? win.safeBorder.smoothing : 32) * 2 + 40) * s)
    readonly property int panelPad: blobPad + Math.ceil(48 * s)
    readonly property int cornerCap: win.borderRounding > 0 ? Math.ceil((win.borderRounding + 8) * s) + blobPad : 0
    readonly property bool bottomStripActive: win.bottomBorderHeight > 0.5 || (panels.secondaryPanel.visible && panels.secondaryPanel.opacity > 0.001)

    x: 0
    y: 0
    width: 0
    height: 0
    intersection: Intersection.Combine

    // Left bar + left screen rounded corners
    Region {
        x: 0
        y: 0
        width: (root.bar.visible || root.win.borderRounding > 0)
            ? Math.min(root.win.width, Math.ceil((root.bar.implicitWidth + root.win.borderRounding + 12) * root.s) + root.blobPad)
            : 0
        height: width > 0 ? root.win.height : 0
        intersection: Intersection.Combine
    }

    // Top-right concave screen corner cap
    Region {
        width: root.cornerCap
        height: root.cornerCap
        x: Math.max(0, root.win.width - width)
        y: 0
        intersection: Intersection.Combine
    }

    // Bottom-right concave screen corner cap (when bottom dock strip is hidden)
    Region {
        width: !root.bottomStripActive ? root.cornerCap : 0
        height: width
        x: Math.max(0, root.win.width - width)
        y: Math.max(0, root.win.height - height)
        intersection: Intersection.Combine
    }

    // Bottom dock / secondary panel strip (includes dock tooltips)
    Region {
        x: 0
        width: root.bottomStripActive ? root.win.width : 0
        height: root.bottomStripActive
            ? Math.min(root.win.height, Math.ceil((Math.max(root.win.bottomBorderHeight, 96) + root.win.borderRounding) * root.s) + root.blobPad)
            : 0
        y: Math.max(0, root.win.height - height)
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

    // Active Tooltip popup (reparented to revealContainer)
    Region {
        readonly property var tip: root.win.activeTooltipPopup
        readonly property bool tipActive: Boolean(tip && tip.visible && tip.width > 0 && tip.height > 0)
        readonly property int tipPad: Math.ceil(20 * root.s)

        x: tipActive ? Math.max(0, Math.floor(tip.x * root.s) - tipPad) : 0
        y: tipActive ? Math.max(0, Math.floor(tip.y * root.s) - tipPad) : 0
        width: tipActive ? Math.max(0, Math.min(root.win.width - x, Math.ceil(tip.width * root.s) + tipPad * 2)) : 0
        height: tipActive ? Math.max(0, Math.min(root.win.height - y, Math.ceil(tip.height * root.s) + tipPad * 2)) : 0
        intersection: Intersection.Combine
    }

    component PanelRegion: Region {
        required property Item panel
        property bool active: panel !== null && panel.visible && panel.width > 0 && panel.height > 0
        property int pad: root.panelPad

        readonly property int rawX: active ? Math.floor((root.panels.x + panel.x) * root.s) - pad : 0
        readonly property int rawY: active ? Math.floor((root.panels.y + panel.y) * root.s) - pad : 0
        readonly property int rawRight: active ? Math.ceil((root.panels.x + panel.x + panel.width) * root.s) + pad : 0
        readonly property int rawBottom: active ? Math.ceil((root.panels.y + panel.y + panel.height) * root.s) + pad : 0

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
