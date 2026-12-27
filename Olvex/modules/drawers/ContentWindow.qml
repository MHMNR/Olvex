
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Olvex.Blobs
import Olvex.Config
import qs.components
import qs.components.containers
import qs.modules.bar
import qs.services
import qs.utils
import QtCore
import "../setup"
import "../qspanel/cards" as Cards

StyledWindow {
    id: root

    readonly property var safeBorder: GlobalConfig.border ?? {
        thickness: 0,
        rounding: 24,
        minThickness: 0,
        floating: true,
        smoothing: 32,
        clampedThickness: 0,
        gap: 5,
        drawerRounding: 19
    }

    readonly property bool _initApps: {
        Qt.application.name = "Olvex";
        Qt.application.organization = "Olvex";
        return true;
    }

    name: "drawers"
    readonly property alias bar: bar
    readonly property alias interactionWrapper: interactions
    readonly property alias visibilities: visibilities

    readonly property real uiScale: UiScale.forScreen(root.screen)
    readonly property real virtualWidth: UiScale.virtualWidth(root.screen ? root.screen.width : 1920, uiScale)
    readonly property real virtualHeight: UiScale.virtualHeight(root.screen ? root.screen.height : 1080, uiScale)
    readonly property Item scaledContentRoot: revealContainer

    // OSK registers itself here so its clicks don't close panels
    property var oskWindow: null
    property var activeTooltipPopup: null
    readonly property bool pointerInside: windowHoverHandler.hovered

    readonly property HyprlandMonitor monitor: Hypr.monitorFor(screen)
    readonly property string activeSpecialName: (monitor && monitor.lastIpcObject && monitor.lastIpcObject.specialWorkspace && monitor.lastIpcObject.specialWorkspace.name) ? String(monitor.lastIpcObject.specialWorkspace.name) : ""
    readonly property bool hasSpecialWorkspace: activeSpecialName.length > 0
    readonly property bool activeSpecialEmpty: {
        const _ = Hypr.toplevelUpdateCounter;
        if (!activeSpecialName)
            return false;
        const specialWs = (Hypr.workspaces.values || []).find(ws => ws.name === activeSpecialName);
        if (!specialWs)
            return true;
        const ipcWins = (specialWs.lastIpcObject && specialWs.lastIpcObject.windows) ? specialWs.lastIpcObject.windows : 0;
        if (ipcWins > 0)
            return false;
        return !(Hypr.toplevels?.values ?? []).some(t => t.workspace?.name === activeSpecialName);
    }
    readonly property bool hasFullscreen: {
        if (hasSpecialWorkspace) {
            const specialName = (monitor && monitor.lastIpcObject && monitor.lastIpcObject.specialWorkspace) ? monitor.lastIpcObject.specialWorkspace.name : "";
            if (!specialName)
                return false;
            const specialWs = Hypr.workspaces.values.find(ws => ws.name === specialName);
            return (specialWs && specialWs.toplevels) ? specialWs.toplevels.values.some(t => t.lastIpcObject && t.lastIpcObject.fullscreen > 1) : false;
        }
        return (monitor && monitor.activeWorkspace && monitor.activeWorkspace.toplevels) ? monitor.activeWorkspace.toplevels.values.some(t => t.lastIpcObject && t.lastIpcObject.fullscreen > 1) : false;
    }
    property real borderThickness: hasFullscreen ? 0 : safeBorder.thickness
    readonly property real borderLayoutThickness: hasFullscreen ? 0 : safeBorder.thickness
    property real borderRounding: hasFullscreen ? 0 : safeBorder.rounding
    readonly property real drawerRounding: hasFullscreen ? 0 : (safeBorder.drawerRounding ?? Math.max(0, safeBorder.rounding - (safeBorder.gap ?? 5)))
    property real shadowOpacity: 0
    readonly property bool effectLayerActive: shadowOpacity > 0.01 && (visibilities.shellMotionActive || morph.active || morph.morphAnimating || notifMorph.active || notifMorph.morphAnimating || audioBrightnessMorph.active || audioBrightnessMorph.morphAnimating || trayMorph.active || trayMorph.morphAnimating || workspaceMorph.active || workspaceMorph.morphAnimating || drawerPillMorph.animating || visibilities.qspanel || visibilities.dashboard || visibilities.launcher || visibilities.wallpaperLauncher || visibilities.powermenu || visibilities.notificationcenter || panels.popouts.hasCurrent || panels.contextMenuVisible || panels.overflowFlyoutVisible || (panels.overflowFlyoutContainer && panels.overflowFlyoutContainer.isMorphAnimating))

    property real topBorderHeight: {
        if (hasFullscreen)
            return 0;
        if (panels.secondaryIsTop && panels.secondaryPanelVisible)
            return 80;
        return root.borderThickness;
    }

    Behavior on topBorderHeight {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    property real bottomBorderHeight: {
        if (hasFullscreen)
            return 0;
        // Expand blob border to 80px whenever panel is visible at bottom edge
        if (panels.secondaryIsBottom && panels.secondaryPanelVisible)
            return 80;
        return root.borderThickness;
    }

    Behavior on bottomBorderHeight {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    property real leftBorderWidth: {
        if (hasFullscreen)
            return 0;
        if (panels.secondaryIsLeft && panels.secondaryPanelVisible)
            return 80;
        return root.borderThickness;
    }

    Behavior on leftBorderWidth {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    property real rightBorderWidth: {
        if (hasFullscreen)
            return 0;
        if (panels.secondaryIsRight && panels.secondaryPanelVisible)
            return 80;
        return root.borderThickness;
    }

    Behavior on rightBorderWidth {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    readonly property int dragMaskPadding: {
        if (focusGrab.active || panels.popouts.isDetached || visibilities.osk)
            return 0;

        const specialWs = (monitor && monitor.lastIpcObject && monitor.lastIpcObject.specialWorkspace) ? monitor.lastIpcObject.specialWorkspace.name : "";
        const activeWins = (monitor && monitor.activeWorkspace && monitor.activeWorkspace.lastIpcObject) ? monitor.activeWorkspace.lastIpcObject.windows : 0;
        if (specialWs || activeWins > 0)
            return 0;

        const thresholds = [];
        for (const panel of ["dashboard", "launcher", "powermenu", "notificationcenter", "qspanel"]) {
            const p = contentItem.Config[panel];
            if (p && p.enabled)
                thresholds.push((p.dragThreshold !== undefined) ? p.dragThreshold : 40);
        }
        return Math.max(...thresholds);
    }

    onHasFullscreenChanged: {
        visibilities.launcher = false;
        visibilities.powermenu = false;
        visibilities.dashboard = false;
    }

    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: focusGrab.active ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property bool launchTransition: false
    Timer {
        id: launchTransitionTimer
        interval: 350
        onTriggered: root.launchTransition = false
    }

    Timer {
        id: shellMotionGrace
        interval: 520
        repeat: false
    }

    function pulseShellMotion() {
        shellMotionGrace.restart();
        Visibilities.pulseShellMotion(shellMotionGrace.interval);
    }

    Connections {
        target: visibilities

        function onQspanelChanged() { root.pulseShellMotion(); }
        function onDashboardChanged() { root.pulseShellMotion(); }
        function onLauncherChanged() { root.pulseShellMotion(); }
        function onWallpaperLauncherChanged() { root.pulseShellMotion(); }
        function onPowermenuChanged() { root.pulseShellMotion(); }
        function onNotificationcenterChanged() { root.pulseShellMotion(); }
    }

    Connections {
        target: panels.popouts

        function onHasCurrentChanged() { root.pulseShellMotion(); }
    }

    Connections {
        target: panels

        function onContextMenuVisibleChanged() { root.pulseShellMotion(); }
        function onOverflowFlyoutVisibleChanged() { root.pulseShellMotion(); }
    }

    readonly property bool anyPanelActive: (visibilities.launcher && (Config.launcher.enabled ?? true))
                                        || (visibilities.wallpaperLauncher && (Config.launcher.enabled ?? true))
                                        || (visibilities.dashboard && (Config.dashboard.enabled ?? true))
                                        || (visibilities.qspanel && (Config.qspanel.enabled ?? true))
                                        || (visibilities.notificationcenter && (Config.notificationcenter.enabled ?? true))
                                        || (visibilities.powermenu && (Config.powermenu.enabled ?? true))
                                        || panels.popouts.hasCurrent
                                        || panels.contextMenuVisible
                                        || panels.overflowFlyoutVisible
                                        || (panels.overflowFlyoutContainer && panels.overflowFlyoutContainer.isMorphAnimating)
                                        || morph.active
                                        || morph.morphAnimating
                                        || notifMorph.active
                                        || notifMorph.morphAnimating
                                        || audioBrightnessMorph.active
                                        || audioBrightnessMorph.morphAnimating
                                        || trayMorph.active
                                        || trayMorph.morphAnimating
                                        || workspaceMorph.active
                                        || workspaceMorph.morphAnimating
                                        || drawerPillMorph.animating

    Region {
        id: emptyRegion
    }

    readonly property bool fullscreenOverlayActive: (visibilities.powermenu && (Config.powermenu.enabled ?? true))
                                                 || panels.powermenu.visible
                                                 || chargingRippleOverlay.active
                                                 || unlockPortalVeil.active
                                                 || appLaunchMorphId.visible
                                                 || root.borderThickness > 0

    mask: (anyPanelActive || activeSpecialEmpty) ? null : (hasFullscreen ? emptyRegion : regions)
    HyprlandWindow.visibleMask: hasFullscreen ? emptyRegion : (fullscreenOverlayActive ? null : visibleRegions)

    Regions {
        id: regions
        bar: bar
        panels: panels
        win: root
        morph: morph
    }

    VisibleRegions {
        id: visibleRegions
        bar: bar
        panels: panels
        win: root
        morph: morph
        notifMorph: notifMorph
        audioBrightnessMorph: audioBrightnessMorph
        trayMorph: trayMorph
        workspaceMorph: workspaceMorph
    }

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    Behavior on borderThickness {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on borderRounding {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on shadowOpacity {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (audioBrightnessMorph && (audioBrightnessMorph.active || audioBrightnessMorph.morphAnimating))
                audioBrightnessMorph.collapse();
            else if (trayMorph && (trayMorph.active || trayMorph.morphAnimating))
                trayMorph.collapse();
            else if (workspaceMorph && (workspaceMorph.active || workspaceMorph.morphAnimating))
                workspaceMorph.collapse();
            else if (visibilities.qspanel && panels.qspanel && panels.qspanel.props && panels.qspanel.props.expansionActive !== "")
                panels.qspanel.props.expansionActive = "";
            else if (visibilities.wallpaperLauncher || visibilities.launcher || visibilities.dashboard
                    || visibilities.qspanel || visibilities.notificationcenter || visibilities.powermenu) {
                visibilities.wallpaperLauncher = false;
                visibilities.launcher = false;
                visibilities.dashboard = false;
                visibilities.qspanel = false;
                visibilities.notificationcenter = false;
                visibilities.powermenu = false;
            } else if (panels.popouts.hasCurrent) {
                panels.popouts.hasCurrent = false;
                bar.closeTray();
            }
        }
    }

    Shortcut {
        sequence: "Ctrl+D"
        enabled: visibilities.dashboard && GlobalConfig.dashboard.enabled
        onActivated: Weather.toggleDemoMode()
    }

    HyprlandFocusGrab {
        id: focusGrab

        active: !Visibilities.areaPickerActive && ((visibilities.launcher && (GlobalConfig.launcher.enabled ?? true)) || (visibilities.wallpaperLauncher && (GlobalConfig.launcher.enabled ?? true)) || (visibilities.powermenu && (GlobalConfig.powermenu.enabled ?? true)) || (visibilities.notificationcenter && (GlobalConfig.notificationcenter.enabled ?? true)) || (visibilities.dashboard && (GlobalConfig.dashboard.enabled ?? true)) || (panels.popouts.hasCurrent && panels.popouts.currentName.startsWith("traymenu")) || (trayMorph && trayMorph.active) || (workspaceMorph && workspaceMorph.active) || (visibilities.qspanel && (GlobalConfig.qspanel.enabled ?? true)))
        windows: [root]
        onActiveChanged: {
            if (active) {
                root.launchTransition = true;
                launchTransitionTimer.restart();
            }
        }
        onCleared: {
            if (root.launchTransition || Visibilities.areaPickerActive || Visibilities.suppressFocusGrabClear)
                return;
            if (visibilities.qspanel && panels.qspanel && panels.qspanel.props && panels.qspanel.props.expansionActive !== "") {
                panels.qspanel.props.expansionActive = "";
                return;
            }
            visibilities.launcher = false;
            visibilities.wallpaperLauncher = false;
            visibilities.powermenu = false;
            visibilities.notificationcenter = false;
            visibilities.dashboard = false;
            visibilities.qspanel = false;
            panels.popouts.hasCurrent = false;
            bar.closeTray();
            if (trayMorph && trayMorph.active && !trayMorph.closingDown)
                trayMorph.collapse();
            if (workspaceMorph && workspaceMorph.active && !workspaceMorph.closingDown)
                workspaceMorph.collapse();
        }
    }

    StyledRect {
        anchors.fill: parent
        opacity: visibilities.powermenu && Config.powermenu.enabled ? 0.5 : 0
        color: Colours.palette.m3scrim

        Behavior on opacity {
            Anim {}
        }
    }

    // Wallpaper-over-wallpaper optical bridge for Lockscreen → Desktop window reveal (below Bar/Panels)
    UnlockPortalVeil {
        id: unlockPortalVeil
        screen: root.screen
    }

    readonly property real shellBlobAlpha: Colours.darkBaseAlpha

    Item {
        id: blobShadowLayer
        x: 0
        y: 0
        width: root.virtualWidth
        height: root.virtualHeight
        transformOrigin: Item.TopLeft
        scale: root.uiScale

        Item {
            id: blobContainer
            anchors.fill: parent
            layer.enabled: Colours.transparencyEnabled
            layer.smooth: true

            // Background fade-in on unlock; single FBO alpha prevents edge quad double-blending
            opacity: root.isVisible ? root.shellBlobAlpha : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: root.isVisible ? 380 : 200
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
            }

            BlobGroup {
                id: drawerGroup
                color: Colours.shellTintDrawer
                smoothing: safeBorder.smoothing
                shadowOpacity: Math.max(0, root.shadowOpacity)
                Behavior on color {
                    CAnim {}
                }
            }

            BlobGroup {
                id: blobGroup
                color: Colours.shellTint
                smoothing: safeBorder.smoothing
                shadowOpacity: Math.max(0, root.shadowOpacity)
                Behavior on color {
                    CAnim {}
                }
            }

            BlobInvertedRect {
                anchors.fill: parent
                anchors.margins: -50 // Make border thicker to smooth out bulge from closed drawers
                group: blobGroup
                radius: root.borderRounding
                borderLeft: (bar.position === "left" ? bar.implicitWidth : root.leftBorderWidth) - anchors.margins
                borderRight: (bar.isRight ? bar.implicitWidth : root.rightBorderWidth) - anchors.margins
                borderTop: (bar.isTop ? bar.implicitHeight : root.topBorderHeight) - anchors.margins
                borderBottom: (bar.isBottom ? bar.implicitHeight : root.bottomBorderHeight) - anchors.margins
            }

            PanelBg {
                id: dashBg

                panel: panels.dashboard
                deformAmount: 0.15
            }

            PanelBg {
                id: launcherBg

                panel: panels.launcher
                deformAmount: 0.1
            }

            PanelBg {
                id: wallpaperSelectorBg

                panel: panels.wallpaperSelector
                deformAmount: 0.1
            }

            PanelBg {
                id: powermenuBg

                panel: panels.powermenuWrapper
                deformAmount: 0.2
                x: visibilities.powermenu ? 0 : panels.powermenuWrapper.x + panels.powermenu.x + panels.x
                y: visibilities.powermenu ? 0 : panels.powermenuWrapper.y + panels.powermenu.y + panels.y
                implicitWidth: visibilities.powermenu ? root.virtualWidth : 0
                implicitHeight: visibilities.powermenu ? root.virtualHeight : 0
                radius: visibilities.powermenu ? 0 : root.drawerRounding
            }

            PanelBg {
                id: notifsBg

                panel: panels.notifications
            }

            PanelBg {
                id: utilsBg

                panel: panels.qspanel
                suppressed: panels.qspanel.isSeparateMode && root.safeBorder.floating
                deformAmount: 0.15
                exLeft: panels.qspanel.expansionVisualExtraLeft ?? 0
                exRight: panels.qspanel.expansionVisualExtraRight ?? 0
                exTop: panels.qspanel.expansionVisualExtraTop ?? 0
                exBot: panels.qspanel.expansionVisualExtraBottom ?? 0
            }

            PanelBg {
                id: notifCenterBg

                panel: panels.notificationcenter
                suppressed: panels.notificationcenter.isSeparateMode && root.safeBorder.floating
                deformAmount: 0.15
            }

            PanelBg {
                id: popoutBg

                panel: panels.popoutsWrapper
                deformAmount: panels.popouts.isDetached ? 0.05 : panels.popouts.hasCurrent ? 0.08 : 0.05
            }

            PanelBg {
                id: overflowFlyoutBg

                panel: panels.overflowFlyoutContainer
                group: drawerGroup
                deformAmount: 0.05
                radius: panels.overflowFlyoutContainer ? panels.overflowFlyoutContainer.radius : Tokens.rounding.large
            }

            BlobRect {
                id: mediaMorphBg

                group: drawerGroup
                visible: implicitWidth > 0 && implicitHeight > 0
                x: morph.musicPill ? morph.musicPill.x : 0
                y: morph.musicPill ? morph.musicPill.y : 0
                width: implicitWidth
                height: implicitHeight
                implicitWidth: (morph.active || morph.morphAnimating) && morph.musicPill ? morph.musicPill.width : 0
                implicitHeight: (morph.active || morph.morphAnimating) && morph.musicPill ? morph.musicPill.height : 0
                radius: morph.musicPill ? morph.musicPill.radius : Tokens.rounding.large
                deformScale: (0.05 * Config.appearance.deformScale) / 10000
            }

            BlobRect {
                id: notifMorphBg

                group: drawerGroup
                visible: implicitWidth > 0 && implicitHeight > 0
                x: notifMorph.notifCard ? notifMorph.notifCard.x : 0
                y: notifMorph.notifCard ? notifMorph.notifCard.y : 0
                width: implicitWidth
                height: implicitHeight
                implicitWidth: (notifMorph.active || notifMorph.morphAnimating) && notifMorph.notifCard ? notifMorph.notifCard.width : 0
                implicitHeight: (notifMorph.active || notifMorph.morphAnimating) && notifMorph.notifCard ? notifMorph.notifCard.height : 0
                radius: notifMorph.notifCard ? notifMorph.notifCard.radius : Tokens.rounding.large
                deformScale: (0.05 * Config.appearance.deformScale) / 10000
            }

            BlobRect {
                id: audioBrightnessMorphBg

                group: drawerGroup
                visible: implicitWidth > 0 && implicitHeight > 0
                x: audioBrightnessMorph.morphCard ? audioBrightnessMorph.morphCard.x : 0
                y: audioBrightnessMorph.morphCard ? audioBrightnessMorph.morphCard.y : 0
                width: implicitWidth
                height: implicitHeight
                implicitWidth: (audioBrightnessMorph.active || audioBrightnessMorph.morphAnimating) && audioBrightnessMorph.morphCard ? audioBrightnessMorph.morphCard.width : 0
                implicitHeight: (audioBrightnessMorph.active || audioBrightnessMorph.morphAnimating) && audioBrightnessMorph.morphCard ? audioBrightnessMorph.morphCard.height : 0
                radius: audioBrightnessMorph.morphCard ? audioBrightnessMorph.morphCard.radius : Tokens.rounding.large
                deformScale: (0.05 * Config.appearance.deformScale) / 10000
            }

            BlobRect {
                id: trayMorphBg

                group: blobGroup
                visible: trayMorph.isHuggingMode && implicitWidth > 0 && implicitHeight > 0
                x: trayMorph.cardScreenX
                y: trayMorph.cardScreenY
                width: implicitWidth
                height: implicitHeight
                implicitWidth: trayMorph.isHuggingMode && (trayMorph.active || trayMorph.morphAnimating) && trayMorph.morphCard ? trayMorph.morphCard.width : 0
                implicitHeight: trayMorph.isHuggingMode && (trayMorph.active || trayMorph.morphAnimating) && trayMorph.morphCard ? trayMorph.morphCard.height : 0
                radius: trayMorph.morphCard ? trayMorph.morphCard.radius : Tokens.rounding.large
                deformScale: (0.05 * Config.appearance.deformScale) / 10000
            }

            BlobRect {
                id: workspaceMorphBg

                group: workspaceMorph.isHuggingMode ? blobGroup : drawerGroup
                visible: implicitWidth > 0 && implicitHeight > 0
                x: workspaceMorph.cardScreenX
                y: workspaceMorph.cardScreenY
                width: implicitWidth
                height: implicitHeight
                implicitWidth: (workspaceMorph.active || workspaceMorph.morphAnimating) && workspaceMorph.morphCard ? workspaceMorph.morphCard.width : 0
                implicitHeight: (workspaceMorph.active || workspaceMorph.morphAnimating) && workspaceMorph.morphCard ? workspaceMorph.morphCard.height : 0
                radius: workspaceMorph.morphCard ? workspaceMorph.morphCard.radius : Tokens.rounding.large
                deformScale: (0.05 * Config.appearance.deformScale) / 10000
            }
        }
    }

    DrawerVisibilities {
        id: visibilities

        Component.onCompleted: {
            Visibilities.load(root.screen, this);
            if (pinnedAppsSettings.pinnedApps !== undefined) {
                const loaded = pinnedAppsSettings.pinnedApps;
                if (loaded) {
                    visibilities.pinnedApps = loaded;
                }
            }
        }

        onPinnedAppsChanged: {
            const currentSettings = pinnedAppsSettings.pinnedApps || [];
            const currentPinned = visibilities.pinnedApps || [];
            let changed = currentSettings.length !== currentPinned.length;
            if (!changed) {
                for (let i = 0; i < currentPinned.length; i++) {
                    if (currentPinned[i] !== currentSettings[i]) {
                        changed = true;
                        break;
                    }
                }
            }
            if (changed) {
                const arr = [];
                for (let i = 0; i < currentPinned.length; i++) {
                    arr.push(currentPinned[i]);
                }
                pinnedAppsSettings.pinnedApps = arr;
            }
        }
    }

    Settings {
        id: pinnedAppsSettings
        category: "DrawerVisibilities"
        property var pinnedApps: []
    }

    // Entrance Animation State (suppressed during lock screen and initial setup wizard)
    readonly property bool isVisible: !LockState.locked && !SetupFactory.active

    Item {
        id: revealContainer
        x: 0
        y: 0
        transformOrigin: Item.TopLeft
        scale: root.uiScale
        width: root.virtualWidth
        height: root.virtualHeight
        opacity: isVisible ? 1 : 0

        Behavior on opacity {
            enabled: !root.isVisible
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        // Removed global behavior to fix jitter on QS Panel and other drawers

        HoverHandler {
            id: windowHoverHandler
            onHoveredChanged: {
                if (!hovered && Visibilities.activeTooltipPopup && typeof Visibilities.activeTooltipPopup.hide === "function")
                    Visibilities.activeTooltipPopup.hide();
            }
        }

        Interactions {
            id: interactions
            anchors.fill: parent

            screen: root.screen
            popouts: panels.popouts
            visibilities: visibilities
            panels: panels
            bar: bar
            borderThickness: root.borderLayoutThickness
            fullscreen: root.hasFullscreen
            safeBorder: root.safeBorder
            oskWindow: root.oskWindow

            Panels {
                id: panels
                z: visibilities.powermenu ? 100 : (drawerPillMorph.animating ? 50 : 0)

                screen: root.screen
                visibilities: visibilities
                bar: bar
                borderThickness: root.borderThickness
                safeBorder: root.safeBorder
                oskWindow: root.oskWindow

                // Wire the flying-icon morph overlay back into Panels so GridAppItem → Panels.triggerAppMorph reaches it
                appLaunchMorph: appLaunchMorphId
                drawerPillMorph: drawerPillMorph

                qspanel.deformMatrix: !drawerPillMorph.morphEnabled ? utilsBg.rawDeformMatrix : Qt.matrix4x4()

                dashboard.transform: Matrix4x4 {
                    matrix: !drawerPillMorph.morphEnabled ? dashBg.deformMatrix : Qt.matrix4x4()
                }
                launcher.transform: Matrix4x4 {
                    matrix: !drawerPillMorph.morphEnabled ? launcherBg.deformMatrix : Qt.matrix4x4()
                }
                wallpaperSelector.transform: Matrix4x4 {
                    matrix: !drawerPillMorph.morphEnabled ? wallpaperSelectorBg.deformMatrix : Qt.matrix4x4()
                }
                powermenu.transform: Matrix4x4 {
                    matrix: !drawerPillMorph.morphEnabled ? powermenuBg.deformMatrix : Qt.matrix4x4()
                }
                notifications.transform: Matrix4x4 {
                    matrix: !drawerPillMorph.morphEnabled ? notifsBg.deformMatrix : Qt.matrix4x4()
                }
                qspanel.transform: Matrix4x4 {
                    matrix: !drawerPillMorph.morphEnabled ? utilsBg.deformMatrix : Qt.matrix4x4()
                }
                notificationcenter.transform: Matrix4x4 {
                    matrix: !drawerPillMorph.morphEnabled ? notifCenterBg.deformMatrix : Qt.matrix4x4()
                }
                popouts.transform: Matrix4x4 {
                    matrix: !drawerPillMorph.morphEnabled ? popoutBg.deformMatrix : Qt.matrix4x4()
                }
            }

            BarWrapper {
                id: bar
                z: 40

                x: bar.isRight ? (parent.width - width) : 0
                y: bar.isBottom ? (parent.height - height) : 0
                width: bar.isHorizontal ? parent.width : bar.implicitWidth
                height: bar.isHorizontal ? bar.implicitHeight : parent.height

                screen: root.screen
                visibilities: visibilities
                popouts: panels.popouts
                mediaMorph: morph
                notificationMorph: notifMorph
                audioBrightnessMorph: audioBrightnessMorph
                trayMorph: trayMorph
                workspaceMorph: workspaceMorph
                drawerPillMorph: drawerPillMorph

                fullscreen: root.hasFullscreen
                safeBorder: root.safeBorder
                enabled: !visibilities.powermenu
                visible: opacity > 0

                // Smooth entrance for bar (instant opacity on unlock so BarWrapper track glide shines)
                opacity: visibilities.powermenu ? 0 : (root.isVisible ? 1 : 0)
                Behavior on opacity {
                    enabled: visibilities.powermenu || !root.isVisible
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }

                Component.onCompleted: Visibilities.bars.set(root.screen, this)
            }
        }

        // Dismiss QS panel when clicking outside — logic moved to Interactions.qml
        // so event.accepted=false properly reaches app windows through the null mask.

        function isInOpenDrawersOrChrome(mx, my) {
            function hit(item, exL, exR, exT, exB) {
                if (!item || !item.visible)
                    return false;
                const m = item.mapToItem(revealContainer, 0, 0);
                return mx >= m.x - (exL || 0) && mx <= m.x + item.width + (exR || 0)
                    && my >= m.y - (exT || 0) && my <= m.y + item.height + (exB || 0);
            }
            if (visibilities.launcher && hit(panels.launcher, 0, 0, 0, 0))
                return true;
            if (visibilities.wallpaperLauncher && hit(panels.wallpaperSelector, 0, 0, 0, 0))
                return true;
            if (visibilities.dashboard && hit(panels.dashboard, 0, 0, 0, 0))
                return true;
            if (visibilities.qspanel && hit(panels.qspanel, panels.qspanel.expansionExtraLeft ?? 0, panels.qspanel.expansionExtraRight ?? 0, panels.qspanel.expansionExtraTop ?? 0, panels.qspanel.expansionExtraBottom ?? 0))
                return true;
            if (visibilities.notificationcenter && hit(panels.notificationcenter, 0, 0, 0, 0))
                return true;
            if (hit(panels.secondaryPanel, 0, 0, 0, 0))
                return true;
            if (bar.osIcon && hit(bar.osIcon, 0, 0, 0, 0))
                return true;
            if (interactions && (interactions.inBottomLeftCorner(mx, my) || interactions.inTopRightCorner(mx, my) || interactions.inBottomRightCorner(mx, my)))
                return true;
            return false;
        }

        // Dismiss empty special workspace when clicking anywhere on empty space (desktop, taskbar empty space, or secondary panel empty space)
        MouseArea {
            anchors.fill: parent
            enabled: root.activeSpecialEmpty && !root.anyPanelActive && !Visibilities.areaPickerActive
            hoverEnabled: false
            z: 44
            propagateComposedEvents: true
            onPressed: mouse => {
                const bp = bar.mapToItem(revealContainer, 0, 0);
                const inBar = bar.visible && mouse.x >= bp.x && mouse.x <= bp.x + bar.width && mouse.y >= bp.y && mouse.y <= bp.y + bar.height;
                const onBarItem = inBar && bar.hasItemAt(revealContainer, mouse.x, mouse.y);
                const onDrawerOrChrome = revealContainer.isInOpenDrawersOrChrome(mouse.x, mouse.y);
                let inSecondary = false;
                let onSecondaryItem = false;
                if (panels.secondaryPanel && panels.secondaryPanel.visible) {
                    const sp = panels.secondaryPanel.mapToItem(revealContainer, 0, 0);
                    inSecondary = mouse.x >= sp.x && mouse.x <= sp.x + panels.secondaryPanel.width && mouse.y >= sp.y && mouse.y <= sp.y + panels.secondaryPanel.height;
                    if (inSecondary) {
                        const hitChild = panels.secondaryPanel.childAt(mouse.x - sp.x, mouse.y - sp.y);
                        onSecondaryItem = hitChild !== null && hitChild.objectName !== "dockBg";
                    }
                }
                const inEmptySpace = (!onBarItem && !onDrawerOrChrome) || (inBar && !onBarItem) || (inSecondary && !onSecondaryItem);
                if (inEmptySpace && root.activeSpecialName) {
                    const shortName = root.activeSpecialName.startsWith("special:") ? root.activeSpecialName.slice(8) : root.activeSpecialName;
                    Hypr.dispatch(`togglespecialworkspace ${shortName}`);
                }
                mouse.accepted = false;
            }
            onClicked: mouse => {
                mouse.accepted = false;
            }
        }

        // Dismiss layer: closes open drawers when clicking outside all of them
        MouseArea {
            anchors.fill: parent
            enabled: visibilities.launcher && !morph.active
            hoverEnabled: false
            z: 48
            propagateComposedEvents: true
            onPressed: mouse => {
                if (!revealContainer.isInOpenDrawersOrChrome(mouse.x, mouse.y) && !Visibilities.areaPickerActive) {
                    visibilities.launcher = false;
                    visibilities.wallpaperLauncher = false;
                    visibilities.dashboard = false;
                    visibilities.qspanel = false;
                    visibilities.notificationcenter = false;
                    visibilities.powermenu = false;
                }
                // Always propagate — Interactions already handled the accept/reject decision
                mouse.accepted = false;
            }
            onClicked: mouse => {
                mouse.accepted = false;
            }
        }

        // Dismiss layer: closes open drawers when clicking outside all of them
        MouseArea {
            anchors.fill: parent
            enabled: visibilities.wallpaperLauncher && !morph.active
            hoverEnabled: false
            z: 47
            propagateComposedEvents: true
            onPressed: mouse => {
                if (!revealContainer.isInOpenDrawersOrChrome(mouse.x, mouse.y) && !Visibilities.areaPickerActive) {
                    visibilities.wallpaperLauncher = false;
                    visibilities.launcher = false;
                    visibilities.dashboard = false;
                    visibilities.qspanel = false;
                    visibilities.notificationcenter = false;
                    visibilities.powermenu = false;
                }
                // Always propagate
                mouse.accepted = false;
            }
            onClicked: mouse => {
                mouse.accepted = false;
            }
        }

        // Dismiss layer: closes tray popout menu when clicking outside it
        MouseArea {
            anchors.fill: parent
            enabled: panels.popouts.hasCurrent && !morph.active && !notifMorph.active && !audioBrightnessMorph.active && !trayMorph.active
            hoverEnabled: false
            z: 46
            propagateComposedEvents: true
            onPressed: mouse => {
                const pop = panels.popoutsWrapper;
                const pt = pop ? pop.mapFromItem(revealContainer, mouse.x, mouse.y) : ({ x: -1, y: -1 });
                const cWidth = pop ? (pop.content ? (pop.content.nonAnimWidth || pop.content.implicitWidth) : pop.width) : 0;
                const cHeight = pop ? (pop.content ? (pop.content.nonAnimHeight || pop.content.implicitHeight) : pop.height) : 0;
                const inPopout = pop && pt.x >= 0 && pt.x <= cWidth && pt.y >= 0 && pt.y <= cHeight;

                if (!inPopout) {
                    panels.popouts.hasCurrent = false;
                    bar.closeTray();
                }
                mouse.accepted = false;
            }
            onClicked: mouse => {
                mouse.accepted = false;
            }
        }

        Cards.MediaMorphOverlay {
            id: morph

            screen: root.screen
        }

        Cards.NotificationMorphOverlay {
            id: notifMorph

            screen: root.screen
        }

        Cards.AudioBrightnessMorphOverlay {
            id: audioBrightnessMorph

            screen: root.screen
        }

        Cards.TrayMorphOverlay {
            id: trayMorph

            screen: root.screen
            bar: bar
        }

        Cards.WorkspaceMorphOverlay {
            id: workspaceMorph

            screen: root.screen
            bar: bar
            visibilities: visibilities
        }

        DrawerPillMorph {
            id: drawerPillMorph

            panels: panels
            bar: bar
            visibilities: visibilities
            drawerRounding: root.drawerRounding
        }

        // Flying-icon overlay for launcher → pinned-dock morph
        AppLaunchMorph {
            id: appLaunchMorphId

            visibilities: visibilities
            secondaryPanel: panels.secondaryPanel
            pinnedLayout: panels.pinnedLayout
        }

        // Full-screen Android 17 charging ripple effect overlay
        ChargingRipple {
            id: chargingRippleOverlay
        }
    }

    component PanelBg: BlobRect {
        required property Item panel
        property bool suppressed: false
        property real deformAmount: 0.15
        property real exLeft: 0
        property real exRight: 0
        property real exTop: 0
        property real exBot: 0
        readonly property bool active: !suppressed && panel.visible && !(panel.morphActive ?? false)

        group: root.safeBorder.floating ? drawerGroup : blobGroup
        visible: implicitWidth > 0 && implicitHeight > 0
        x: panel.x + panels.x - exLeft
        y: panel.y + panels.y - exTop
        width: implicitWidth
        height: implicitHeight
        implicitWidth: active ? (panel.width + exLeft + exRight) : 0
        implicitHeight: active ? (panel.height + exTop + exBot) : 0
        radius: (panel.morphActive ?? false) ? (panel.morphRadius ?? root.drawerRounding) : root.drawerRounding
        deformScale: (panel.morphActive ?? false) ? 0 : ((deformAmount * Config.appearance.deformScale) / 10000)
    }
}
