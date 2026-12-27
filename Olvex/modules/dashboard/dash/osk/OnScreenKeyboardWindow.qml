import QtQuick
import Quickshell
import Quickshell.Wayland
import Olvex.Config
import qs.components
import qs.services
import qs.utils

PanelWindow {
    id: root
    
    required property ShellScreen oskScreen
    required property var visibilities
    Config.screen: oskScreen ? oskScreen.name : ""
    readonly property real uiScale: UiScale.forScreen(screen)
    readonly property Item scaledContentRoot: osk
    
    readonly property bool isDocked: visibilities ? visibilities.isOskDocked : false
    readonly property bool isDragging: osk && osk.isDragging

    // Match drawer-item edge & exclusive-zone spacing (mirrors Panels.qml / WorkspaceMorphOverlay.qml)
    readonly property var barItem: (Visibilities.bars && root.oskScreen) ? (Visibilities.bars.get(root.oskScreen) ?? null) : null
    readonly property string barPosition: (Config.bar && Config.bar.position) ? Config.bar.position : "left"
    readonly property real barSpan: barItem ? (barItem.isHorizontal ? barItem.implicitHeight : barItem.implicitWidth) : 0
    readonly property bool isFloating: Config.border ? (Config.border.floating !== false) : true
    readonly property bool isClassicMode: Boolean(GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle === "classic")
    readonly property bool isHuggingMode: isClassicMode && !isFloating
    readonly property real borderThickness: (Config.border && Config.border.thickness !== undefined) ? Config.border.thickness : 0
    readonly property real drawerGap: isHuggingMode ? 0 : ((Config.border && Config.border.gap !== undefined) ? Config.border.gap : 5)

    readonly property real safeLeft: (barPosition === "left" ? barSpan : borderThickness) + drawerGap
    readonly property real safeRight: (barPosition === "right" ? barSpan : borderThickness) + drawerGap
    readonly property real safeBottom: (barPosition === "bottom" ? barSpan : borderThickness) + drawerGap
    readonly property real dockedLeftPx: Math.round(safeLeft * root.uiScale)
    readonly property real dockedBottomPx: Math.round(safeBottom * root.uiScale)
    readonly property real dockedVirtualWidth: Math.max(200, UiScale.virtualWidth(root.width, root.uiScale) - safeLeft - safeRight)
    
    // Keep visible while osk is transitioning off screen
    visible: (visibilities && visibilities.osk) || (osk && osk.y < osk.offScreenY)
    screen: oskScreen
    color: "transparent"
    
    // Stable window height to prevent coordinate jitter
    implicitHeight: screen.height
    implicitWidth: screen.width
    
    mask: Region {
        x: root.isDragging ? 0 : osk.x
        y: root.isDragging ? 0 : Math.round(osk.y - (osk.showingSettings ? 450 * root.uiScale : 0))
        width: root.isDragging ? screen.width : Math.round(osk.width * root.uiScale)
        height: root.isDragging ? screen.height : Math.round((osk.height + (osk.showingSettings ? 450 : 0)) * root.uiScale)
    }

    anchors.top: false
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    
    WlrLayershell.margins.bottom: 0
    WlrLayershell.margins.left: 0
    
    // Smooth exclusive zone for docked mode
    readonly property bool exclusiveZoneEnabled: osk ? osk.exclusiveZone : false
    exclusiveZone: exclusiveZoneEnabled && isDocked && (visibilities && visibilities.osk) && (osk.y <= osk.dockedY + 1) ? Math.round((osk ? osk.renderedHeight : 350 * root.uiScale) + root.dockedBottomPx) : 0
    
    WlrLayershell.namespace: "quickshell:osk"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    
    property real floatingX: (screen.width - (osk ? osk.renderedWidth : 800 * root.uiScale)) / 2
    property real floatingY: screen.height - (osk ? osk.renderedHeight : 350 * root.uiScale) - Math.round(40 * root.uiScale)
    property real startX: 0
    property real startY: 0
    
    Connections {
        target: osk
        function onIsDraggingChanged() {
            if (osk.isDragging) {
                root.startX = root.floatingX;
                root.startY = root.floatingY;
            }
        }
    }

    OnScreenKeyboard {
        id: osk
        visibilities: root.visibilities
        transformOrigin: Item.TopLeft
        scale: root.uiScale
        
        layer.enabled: osk.showingSettings
        layer.smooth: true

        readonly property real safeImplicitHeight: implicitHeight > 100 ? implicitHeight : 350
        readonly property real safeImplicitWidth: implicitWidth > 200 ? implicitWidth : 800
        readonly property real renderedWidth: (isDocked ? Math.round(root.dockedVirtualWidth * root.uiScale) : safeImplicitWidth * root.uiScale)
        readonly property real renderedHeight: safeImplicitHeight * root.uiScale
        
        readonly property real offScreenY: screen.height + 20
        readonly property real dockedY: screen.height - renderedHeight - root.dockedBottomPx
        readonly property real dockedX: root.dockedLeftPx
        
        x: isDocked ? dockedX : floatingX
        y: (visibilities && visibilities.osk) ? (isDocked ? dockedY : floatingY) : offScreenY
        width: isDocked ? root.dockedVirtualWidth : safeImplicitWidth
        
        Behavior on x { enabled: !root.isDragging; Anim { type: Anim.DefaultSpatial } }
        Behavior on y { enabled: !root.isDragging; Anim { type: Anim.DefaultSpatial } }
        Behavior on width { Anim { type: Anim.DefaultSpatial } }
        
        onHideRequested: {
            if (visibilities) {
                visibilities.osk = false;
            }
        }
        
        onDragged: (dx, dy) => {
            if (!isDocked) {
                root.floatingX = Math.max(0, Math.min(screen.width - osk.renderedWidth, root.startX + dx));
                root.floatingY = Math.max(0, Math.min(screen.height - osk.renderedHeight, root.startY + dy));
            }
        }
    }
}
