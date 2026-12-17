import QtQuick
import QtQuick.Controls
import Quickshell
import Olvex.Config
import qs.components
import qs.components.controls
import qs.modules.bar as Bar
import qs.modules.bar.popouts as BarPopouts
import qs.services

CustomMouseArea {
    id: root

    required property ShellScreen screen
    required property BarPopouts.Wrapper popouts
    required property DrawerVisibilities visibilities
    required property Panels panels
    required property Bar.BarWrapper bar
    required property real borderThickness
    required property var safeBorder
    required property bool fullscreen
    property var oskWindow: null

    property point dragStart
    property bool cornerPressConsumed: false
    property bool dashboardShortcutActive
    property bool qspanelShortcutActive: false
    property bool secondaryPanelShortcutActive: false
    property bool wallpaperShortcutActive: false
    property bool launcherHoverDisabled: false

    readonly property int floatingGap: safeBorder.floating ? (safeBorder.gap ?? 5) : 0
    readonly property real hoverTolerance: root.borderThickness + floatingGap
    readonly property real verticalTolerance: root.borderThickness + floatingGap
    readonly property bool panelsOnLeft: panels.edgeLayout.qsEdge === "left"
    readonly property bool qsOnTop: Boolean(Config.qspanel && Config.qspanel.togglesPosition === "top")

    function inLeftBarArea(x: real, y: real): bool {
        if (bar.isTop) {
            if (bar.shouldBeVisible && bar.implicitHeight > 0)
                return y <= bar.implicitHeight + 12;
            return y <= Math.max(8, safeBorder.thickness + floatingGap);
        }
        if (bar.isBottom) {
            if (bar.shouldBeVisible && bar.implicitHeight > 0)
                return y >= height - bar.implicitHeight - 12;
            return y >= height - Math.max(8, safeBorder.thickness + floatingGap);
        }
        if (bar.isRight) {
            if (bar.shouldBeVisible && bar.implicitWidth > 0)
                return x >= width - bar.implicitWidth - 12;
            return x >= width - Math.max(8, safeBorder.thickness + floatingGap);
        }
        if (bar.shouldBeVisible && bar.implicitWidth > 0)
            return x <= bar.implicitWidth + 12;
        return x <= Math.max(8, safeBorder.thickness + floatingGap);
    }
    function inSecondaryPanelArea(x: real, y: real): bool {
        const secEdge = panels.edgeLayout.secondaryEdge;
        if (!secEdge)
            return false;
        if (bar.position === "left" && x < bar.implicitWidth)
            return false;
        if (bar.isRight && x > width - bar.implicitWidth)
            return false;
        if (bar.isTop && y < bar.implicitHeight)
            return false;
        if (bar.isBottom && y > height - bar.implicitHeight)
            return false;
        if (secEdge === "top")
            return visibilities.secondaryPanel ? (y <= 80) : (y <= 4);
        if (secEdge === "left")
            return visibilities.secondaryPanel ? (x <= 80) : (x <= 4);
        if (secEdge === "right")
            return visibilities.secondaryPanel ? (x >= width - 80) : (x >= width - 4);
        return visibilities.secondaryPanel ? (y >= height - 80) : (y >= height - 4);
    }

    function withinPanelHeight(panel: Item, x: real, y: real): bool {
        const topBase = bar.isTop ? bar.implicitHeight : (panels.secondaryIsTop && panels.secondaryPanelVisible ? 80 : root.borderThickness);
        const panelY = topBase + floatingGap + panel.y;
        return y >= panelY && y <= panelY + panel.height;
    }

    function withinPanelWidth(panel: Item, x: real, y: real): bool {
        const leftBase = (bar.position === "left") ? bar.implicitWidth : (panels.secondaryIsLeft && panels.secondaryPanelVisible ? 80 : root.borderThickness);
        const panelX = leftBase + floatingGap + panel.x;
        return x >= panelX && x <= panelX + panel.width;
    }

    function inPopout(x: real, y: real): bool {
        if (!popouts.hasCurrent)
            return false;

        const pop = panels.popoutsWrapper;
        if (!pop)
            return false;

        const content = pop.content;
        const cWidth = Math.max(pop.width, content ? (content.nonAnimWidth || content.implicitWidth) : 0);
        const cHeight = Math.max(pop.height, content ? (content.nonAnimHeight || content.implicitHeight) : 0);

        // 1. Direct hit on popout content (with 16px safety padding)
        const pt = pop.mapFromItem(root, x, y);
        if (pt.x >= -16 && pt.x <= cWidth + 16 && pt.y >= -16 && pt.y <= cHeight + 16)
            return true;

        // 2. Continuous bridge corridor between the bar edge and the popout
        if (bar.isHorizontal) {
            const inHorizontalRange = x >= (pop.x - 32) && x <= (pop.x + cWidth + 32);
            if (bar.isTop)
                return y >= (bar.implicitHeight - 16) && y <= (bar.implicitHeight + cHeight + 32) && inHorizontalRange;
            return y <= (height - bar.implicitHeight + 16) && y >= (height - bar.implicitHeight - cHeight - 32) && inHorizontalRange;
        }
        const inVerticalRange = y >= (pop.y - 32) && y <= (pop.y + cHeight + 32);
        if (bar.isRight) {
            const leftOfBar = x <= (width - bar.implicitWidth + 16);
            const rightOfPopout = x >= (width - bar.implicitWidth - cWidth - 32);
            return leftOfBar && rightOfPopout && inVerticalRange;
        }
        const rightOfBar = x >= (bar.implicitWidth - 16);
        const leftOfPopout = x <= (bar.implicitWidth + cWidth + 32);

        return rightOfBar && leftOfPopout && inVerticalRange;
    }

    function inLeftPanel(panel: Item, x: real, y: real): bool {
        return inPopout(x, y);
    }

    // Panel-side edge panels (right side normally, opposite left side when taskbar is on right).
    function inRightPanel(panel: Item, x: real, y: real): bool {
        const offset = panel.offsetScale ?? 0; // qmllint disable missing-property
        if (root.panelsOnLeft) {
            if (offset < 1 && panel.width > 0) {
                const leftBase = root.borderThickness + floatingGap;
                return x <= leftBase + panel.x + panel.width && withinPanelHeight(panel, x, y);
            }
            return x <= 4 && withinPanelHeight(panel, x, y);
        }
        if (offset < 1 && panel.width > 0) {
            // Open / peeking — use live panel geometry
            const leftBase = (bar.position === "left") ? bar.implicitWidth : (panels.secondaryIsLeft && panels.secondaryPanelVisible ? 80 : root.borderThickness);
            return x >= leftBase + floatingGap + panel.x && withinPanelHeight(panel, x, y);
        }
        // Fully closed — right-edge hot zone inside bar edge
        const inX = x >= width - 4 && x <= width;
        return inX && withinPanelHeight(panel, x, y);
    }

    // Top panel-side corner hot zone — drag inward opens top-docked panel (or combined qspanel).
    function inTopRightCorner(x: real, y: real): bool {
        const edge = Math.max(14, safeBorder.thickness + floatingGap);
        const topBound = bar.isTop ? Math.ceil(bar.implicitHeight) : 0;
        if (root.panelsOnLeft) {
            return (x >= 0 && x <= 80 && y >= 0 && y <= edge)
                || (topBound > 0 && x >= 0 && x <= 80 && y >= topBound && y <= topBound + edge)
                || (x >= 0 && x <= edge && y >= 0 && y <= topBound + 80);
        }
        return (x >= width - 80 && x <= width && y >= 0 && y <= edge)
            || (topBound > 0 && x >= width - 80 && x <= width && y >= topBound && y <= topBound + edge)
            || (x >= width - edge && x <= width && y >= 0 && y <= topBound + 80);
    }

    // Heads-up notifs sit top-right — never steal their press/drag (expand / dismiss)
    function overNotifications(x: real, y: real): bool {
        const n = panels.notifications;
        if (!n || n.height <= 0 || n.width <= 0)
            return false;
        const p = n.mapFromItem(root, x, y);
        return p.x >= 0 && p.y >= 0 && p.x <= n.width && p.y <= n.height;
    }

    function inTopPanel(panel: Item, x: real, y: real): bool {
        if (!withinPanelWidth(panel, x, y))
            return false;
        const topBase = bar.isTop ? bar.implicitHeight : ((bar.isBottom && panels.secondaryPanelVisible) ? 80 : safeBorder.thickness);
        if (panel.offsetScale !== undefined && panel.offsetScale < 1) {
            const panelHeight = panel.height * (1 - panel.offsetScale);
            return y >= topBase && y <= topBase + floatingGap + panelHeight;
        }
        if (panel.peekOffset !== undefined && panel.peekOffset > 0) {
            return y >= topBase && y <= topBase + Math.max(7, panel.peekOffset - 10);
        }
        // Closed state: edge hover trigger right below Top Bar (or screen top)
        const triggerH = Math.max(4, safeBorder.thickness + floatingGap);
        return y >= topBase && y <= topBase + triggerH;
    }

    function inDashboardTrigger(x: real, y: real): bool {
        if (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle !== "classic")
            return false;
        const panel = panels.dashboard;
        const edge = panel.slideEdge;
        if (edge === "left") {
            if (!withinPanelHeight(panel, x, y))
                return false;
            const leftBase = safeBorder.thickness;
            if (panel.offsetScale !== undefined && panel.offsetScale < 1) {
                const panelWidth = panel.width * (1 - panel.offsetScale);
                return x >= 0 && x <= leftBase + floatingGap + panelWidth;
            }
            if (panel.peekOffset !== undefined && panel.peekOffset > 0) {
                return x >= 0 && x <= leftBase + floatingGap + Math.max(7, panel.peekOffset - 10);
            }
            const triggerW = Math.max(8, safeBorder.thickness + floatingGap);
            return x >= 0 && x <= triggerW;
        }
        if (edge === "right") {
            if (!withinPanelHeight(panel, x, y))
                return false;
            const rightBase = safeBorder.thickness;
            if (panel.offsetScale !== undefined && panel.offsetScale < 1) {
                const panelWidth = panel.width * (1 - panel.offsetScale);
                return x <= width && x >= width - (rightBase + floatingGap + panelWidth);
            }
            if (panel.peekOffset !== undefined && panel.peekOffset > 0) {
                return x <= width && x >= width - (rightBase + floatingGap + Math.max(7, panel.peekOffset - 10));
            }
            const triggerW = Math.max(8, safeBorder.thickness + floatingGap);
            return x <= width && x >= width - triggerW;
        }
        if (edge === "bottom") {
            if (!withinPanelWidth(panel, x, y))
                return false;
            const bottomBase = safeBorder.thickness;
            if (panel.offsetScale !== undefined && panel.offsetScale < 1) {
                const panelHeight = panel.height * (1 - panel.offsetScale);
                return y <= height && y >= height - (bottomBase + floatingGap + panelHeight);
            }
            if (panel.peekOffset !== undefined && panel.peekOffset > 0) {
                return y <= height && y >= height - (bottomBase + floatingGap + Math.max(7, panel.peekOffset - 10));
            }
            const triggerH = Math.max(4, safeBorder.thickness + floatingGap);
            return y <= height && y >= height - triggerH;
        }
        return inTopPanel(panel, x, y);
    }

    // Screen corner matching launcher button (opposite QS horizontal side so corners never collide)
    function inBottomLeftCorner(x: real, y: real): bool {
        const edgeH = Math.max(6, safeBorder.thickness + floatingGap);
        const barW = bar.isHorizontal ? 48 : Math.max(48, bar.clampedWidth, bar.implicitWidth);
        const inCornerX = root.panelsOnLeft ? (x >= width - barW) : (x <= barW);
        const inCornerY = bar.isTop ? (y <= edgeH) : (y >= height - edgeH);
        return inCornerX && inCornerY;
    }

    // Bottom panel-side corner hot zone (bottom-left when qsEdge is left, bottom-right otherwise)
    function inBottomRightCorner(x: real, y: real): bool {
        const cornerSize = Math.max(18, safeBorder.thickness + floatingGap);
        const inX = root.panelsOnLeft ? (x >= 0 && x <= cornerSize) : (x >= width - cornerSize && x <= width);
        if (!inX)
            return false;
        if (y >= height - cornerSize && y <= height)
            return true;
        if (bar.isBottom) {
            const bottomBound = height - Math.ceil(bar.implicitHeight);
            return y >= bottomBound - cornerSize && y <= bottomBound;
        }
        return false;
    }

    function inBottomPanel(panel: Item, x: real, y: real, isCorner = false): bool {
        if (!withinPanelWidth(panel, x, y))
            return false;
        const bottomBase = bar.isBottom ? bar.implicitHeight : safeBorder.thickness;
        if (panel.offsetScale !== undefined && panel.offsetScale < 1) {
            const panelHeight = panel.height * (1 - panel.offsetScale);
            return y >= height - bottomBase - floatingGap - panelHeight;
        }
        return y >= height - bottomBase - Math.max(4, floatingGap);
    }

    function onWheel(event) {
        if (fullscreen)
            return;
        if (bar.isHorizontal ? (bar.isTop ? event.y < bar.implicitHeight : event.y >= height - bar.implicitHeight)
                             : (bar.isRight ? event.x >= width - bar.implicitWidth : event.x < bar.implicitWidth)) {
            bar.handleWheel(bar.isHorizontal ? event.x : event.y, event.angleDelta);
            event.accepted = true;
            return;
        }
        // Top-right corner: Brightness scroll
        if (event.x >= width - 100 && event.y <= 100 && Config.bar.scrollActions.brightness) {
            const monitor = Brightness.getMonitorForScreen(screen);
            if (monitor) {
                const curB = typeof monitor.brightness === "number" ? monitor.brightness : 0;
                if (event.angleDelta.y > 0)
                    monitor.setBrightness(Math.min(1.0, curB + GlobalConfig.services.brightnessIncrement));
                else if (event.angleDelta.y < 0)
                    monitor.setBrightness(Math.max(0, curB - GlobalConfig.services.brightnessIncrement));
            }
            event.accepted = true;
            return;
        }
        // Bottom-right corner: Sound / Volume scroll
        if (event.x >= width - 100 && event.y >= height - 100 && Config.bar.scrollActions.volume) {
            if (event.angleDelta.y > 0)
                Audio.incrementVolume();
            else if (event.angleDelta.y < 0)
                Audio.decrementVolume();
            event.accepted = true;
            return;
        }
        if (visibilities.launcher
                && inBottomPanel(panels.launcher, event.x, event.y)
                && withinPanelWidth(panels.launcher, event.x, event.y)) {
            event.accepted = false;
        }
    }

    anchors.fill: parent
    acceptedButtons: fullscreen ? Qt.NoButton : Qt.AllButtons
    hoverEnabled: !fullscreen

    propagateComposedEvents: true
    onPressed: event => {
        if (Visibilities.areaPickerActive) {
            event.accepted = false;
            return;
        }

        // Heads-up notifs (any size) — never steal expand / swipe / action clicks
        if (overNotifications(event.x, event.y)) {
            event.accepted = false;
            return;
        }

        dragStart = Qt.point(event.x, event.y);
        cornerPressConsumed = false;

        // Click launcher corner to toggle launcher
        if (inBottomLeftCorner(event.x, event.y)) {
            cornerPressConsumed = true;
            visibilities.launcher = !visibilities.launcher;
            if (!visibilities.launcher)
                root.launcherHoverDisabled = true;
            event.accepted = true;
            return;
        }

        // Click bottom panel-side corner to toggle bottom-docked panel (or combined QS panel)
        if (inBottomRightCorner(event.x, event.y)) {
            cornerPressConsumed = true;
            const isSeparatePanel = Boolean(Config.qspanel && Config.qspanel.panelMode === "separate");
            if (isSeparatePanel && root.qsOnTop) {
                if (Config.notificationcenter.enabled)
                    visibilities.notificationcenter = !visibilities.notificationcenter;
            } else if (Config.qspanel.enabled) {
                visibilities.qspanel = !visibilities.qspanel;
                qspanelShortcutActive = visibilities.qspanel;
            }
            event.accepted = true;
            return;
        }

        // Click peeked dashboard to open
        if (Config.dashboard.showOnHover && inDashboardTrigger(event.x, event.y) && !visibilities.dashboard) {
            visibilities.dashboard = true;
            dashboardShortcutActive = true;
            event.accepted = true;
            return;
        }

        // ── Determine which panels/surfaces contain the click ──────────────
        const inBar = inLeftBarArea(event.x, event.y);
        const secEdge = panels.edgeLayout.secondaryEdge;
        const inBp = panels.secondaryPanel.visible && (secEdge === "top"
            ? (event.y <= panels.secondaryPanel.height + root.borderThickness + floatingGap)
            : (secEdge === "left"
                ? (event.x <= panels.secondaryPanel.width + root.borderThickness + floatingGap)
                : (secEdge === "right"
                    ? (event.x >= width - panels.secondaryPanel.width - root.borderThickness - floatingGap)
                    : (event.y >= height - panels.secondaryPanel.height - root.borderThickness - floatingGap))));

        let inPopoutContent = false;
        if (popouts.hasCurrent) {
            const pop = panels.popoutsWrapper;
            const content = pop ? pop.content : null;
            const cWidth = Math.max(pop ? pop.width : 0, content ? (content.nonAnimWidth || content.implicitWidth) : 0);
            const cHeight = Math.max(pop ? pop.height : 0, content ? (content.nonAnimHeight || content.implicitHeight) : 0);
            const pt = pop ? pop.mapFromItem(root, event.x, event.y) : ({ x: -1, y: -1 });
            inPopoutContent = pt.x >= 0 && pt.x <= cWidth && pt.y >= 0 && pt.y <= cHeight;
        }

        let inFlyout = false;
        if (panels.overflowFlyoutVisible) {
            const flyout = panels.overflowFlyoutContainer;
            const pt = flyout ? flyout.mapFromItem(root, event.x, event.y) : ({ x: -1, y: -1 });
            inFlyout = flyout && pt.x >= 0 && pt.x <= flyout.width && pt.y >= 0 && pt.y <= flyout.height;
        }

        let inMenu = false;
        if (panels.contextMenuVisible) {
            const menu = panels.contextMenuContainer;
            const pt = menu ? menu.mapFromItem(root, event.x, event.y) : ({ x: -1, y: -1 });
            inMenu = menu && pt.x >= 0 && pt.x <= menu.width && pt.y >= 0 && pt.y <= menu.height;
        }

        let inUtil = false;
        if (visibilities.qspanel) {
            const util = panels.qspanel;
            const utilMapped = util ? util.mapFromItem(root, event.x, event.y) : ({ x: -1, y: -1 });
            const exL = util ? (util.expansionExtraLeft ?? 0) : 0;
            const exR = util ? (util.expansionExtraRight ?? 0) : 0;
            const exT = util ? (util.expansionExtraTop ?? 0) : 0;
            const exB = util ? (util.expansionExtraBottom ?? 0) : 0;
            inUtil = util && utilMapped.x >= -exL && utilMapped.y >= -exT
                && utilMapped.x <= util.width + exR && utilMapped.y <= util.height + exB;
        }

        let inNotifCenter = false;
        if (visibilities.notificationcenter) {
            const nc = panels.notificationcenter;
            const ncMapped = nc ? nc.mapFromItem(root, event.x, event.y) : ({ x: -1, y: -1 });
            inNotifCenter = nc && ncMapped.x >= 0 && ncMapped.y >= 0 && ncMapped.x <= nc.width && ncMapped.y <= nc.height;
        }

        let inDash = false;
        if (visibilities.dashboard) {
            const dash = panels.dashboard;
            const dashMapped = dash ? dash.mapFromItem(root, event.x, event.y) : ({ x: -1, y: -1 });
            inDash = dashMapped.x >= 0 && dashMapped.y >= 0 && dashMapped.x <= dash.width && dashMapped.y <= dash.height;
        }

        let inLaunch = false;
        if (visibilities.launcher) {
            const lch = panels.launcher;
            if (lch && lch.morphActive) {
                const lchMapped = lch.mapFromItem(root, event.x, event.y);
                inLaunch = lchMapped.x >= 0 && lchMapped.y >= 0 && lchMapped.x <= lch.width && lchMapped.y <= lch.height;
            } else {
                inLaunch = inBottomPanel(lch, event.x, event.y);
            }
            if (!inLaunch && bar.osIcon) {
                const osMapped = bar.osIcon.mapFromItem(root, event.x, event.y);
                inLaunch = osMapped.x >= 0 && osMapped.y >= 0 && osMapped.x <= bar.osIcon.width && osMapped.y <= bar.osIcon.height;
            }
        }

        let inWallpaper = false;
        if (visibilities.wallpaperLauncher) {
            inWallpaper = inBottomPanel(panels.wallpaperSelector, event.x, event.y);
            if (!inWallpaper && bar.osIcon) {
                const osMapped = bar.osIcon.mapFromItem(root, event.x, event.y);
                inWallpaper = osMapped.x >= 0 && osMapped.y >= 0 && osMapped.x <= bar.osIcon.width && osMapped.y <= bar.osIcon.height;
            }
        }

        // ── Dismiss open menus/drawers when clicking empty area (outside all open drawers) ───
        let dismissedAny = false;

        if (panels.overflowFlyoutVisible && !inFlyout) {
            panels.overflowFlyoutVisible = false;
            dismissedAny = true;
        }
        if (panels.contextMenuVisible && !inMenu) {
            panels.hideContextMenu();
            dismissedAny = true;
        }
        if (popouts.hasCurrent && !inPopoutContent && !inBar) {
            popouts.hasCurrent = false;
            bar.closeTray();
            dismissedAny = true;
        }

        const inAnyOpenDrawer = inUtil || inNotifCenter || inDash || inLaunch || inWallpaper;
        const inCornerTrigger = inTopRightCorner(event.x, event.y);
        if (!inAnyOpenDrawer && !inCornerTrigger) {
            if (visibilities.qspanel) {
                if (panels.qspanel && panels.qspanel.props && panels.qspanel.props.expansionActive !== "") {
                    panels.qspanel.props.expansionActive = "";
                    dismissedAny = true;
                } else {
                    visibilities.qspanel = false;
                    qspanelShortcutActive = false;
                    dismissedAny = true;
                }
            }
            if (visibilities.dashboard) {
                visibilities.dashboard = false;
                dashboardShortcutActive = false;
                dismissedAny = true;
            }
            if (visibilities.launcher) {
                visibilities.launcher = false;
                dismissedAny = true;
            }
            if (visibilities.wallpaperLauncher) {
                visibilities.wallpaperLauncher = false;
                dismissedAny = true;
            }
            if (visibilities.notificationcenter) {
                visibilities.notificationcenter = false;
                dismissedAny = true;
            }
            if (visibilities.powermenu) {
                visibilities.powermenu = false;
                dismissedAny = true;
            }
        } else if (visibilities.powermenu) {
            const pm = panels.powermenu;
            const pmMapped = pm ? pm.mapFromItem(root, event.x, event.y) : ({ x: -1, y: -1 });
            const inPower = pmMapped.x >= 0 && pmMapped.y >= 0 && pmMapped.x <= pm.width && pmMapped.y <= pm.height;
            if (!inPower) {
                visibilities.powermenu = false;
                dismissedAny = true;
            }
        }
        if (dismissedAny) {
            event.accepted = false;
            return;
        }

        const isDragTrigger = inTopRightCorner(event.x, event.y)
                           || inDashboardTrigger(event.x, event.y)
                           || inBottomPanel(panels.launcher, event.x, event.y)
                           || inRightPanel(panels.qspanel, event.x, event.y)
                           || inRightPanel(panels.notificationcenter, event.x, event.y)
                           || inBar
                           || inBp;

        if (!isDragTrigger && !inUtil && !inNotifCenter && !inDash && !inLaunch && !inWallpaper && !inPopoutContent && !inFlyout && !inMenu) {
            event.accepted = false;
            return;
        }

        dragStart = Qt.point(event.x, event.y);
        event.accepted = true;
    }

    onClicked: event => {
        if (cornerPressConsumed || inBottomLeftCorner(dragStart.x, dragStart.y) || inBottomRightCorner(dragStart.x, dragStart.y)) {
            cornerPressConsumed = false;
            event.accepted = true;
            return;
        }
        event.accepted = false;
    }

    // No click-to-open on top-right — drag only (see onPositionChanged).

    onContainsMouseChanged: {
        if (!containsMouse) {
            if (Visibilities.areaPickerActive)
                return;

            root.panels.dashboard.hovered = false;
            root.panels.qspanel.hovered = false;

            if (!secondaryPanelShortcutActive)
                visibilities.secondaryPanel = false;

            if (!popouts.currentName.startsWith("traymenu")) {
                popouts.hasCurrent = false;
                bar.closeTray();
            }

            if (!visibilities.bar)
                bar.isHovered = false;
        }
    }

    onPositionChanged: event => {
        if (Visibilities.areaPickerActive || popouts.isDetached)
            return;

        const x = event.x;
        const y = event.y;
        const dragX = x - dragStart.x;
        const dragY = y - dragStart.y;

        // Show/hide bar in non-exclusive mode on hover when not persistent
        if (Config.bar.showOnHover && !visibilities.bar && !Config.bar.persistent) {
            const outsideBar = bar.isTop ? (y > bar.implicitHeight + 16)
                : (bar.isBottom ? (y < height - bar.implicitHeight - 16)
                : (bar.isRight ? (x < width - bar.implicitWidth - 16) : (x > bar.implicitWidth + 16)));
            if (inLeftBarArea(x, y) || inPopout(x, y)) {
                bar.isHovered = true;
            } else if (outsideBar && !inPopout(x, y)) {
                bar.isHovered = false;
            }
        } else if (!Config.bar.showOnHover && !visibilities.bar) {
            bar.isHovered = false;
        }

        // Show/hide bar on drag
        const barDragThresh = Config.bar.dragThreshold ?? 20;
        const barThicknessNow = bar.isHorizontal ? bar.implicitHeight : bar.implicitWidth;
        const dragStartMax = (bar.shouldBeVisible && barThicknessNow > 0)
            ? barThicknessNow + 16
            : Math.max(24, barDragThresh);
        const startedInBar = bar.isTop ? (dragStart.y <= dragStartMax)
            : (bar.isBottom ? (dragStart.y >= height - dragStartMax)
            : (bar.isRight ? (dragStart.x >= width - dragStartMax) : (dragStart.x <= dragStartMax)));
        if (pressed && startedInBar && !inTopRightCorner(dragStart.x, dragStart.y)) {
            const inwardDrag = bar.isTop ? dragY : (bar.isBottom ? -dragY : (bar.isRight ? -dragX : dragX));
            if (inwardDrag > barDragThresh) {
                visibilities.bar = true;
            } else if (inwardDrag < -barDragThresh) {
                visibilities.bar = false;
                bar.isHovered = false;
            }
        }

        // Show/hide powermenu on drag
        if (pressed && (dragStart.x > width - 50)) {
            if (dragX > Config.powermenu.dragThreshold)
                visibilities.powermenu = false;
        }

        // Top panel-side corner drag inward → top-docked panel in separate mode, or QS panel in combined mode.
        // Panel-side edge drag outward → close active panel.
        if (pressed) {
            const isSeparatePanel = Boolean(Config.qspanel && Config.qspanel.panelMode === "separate");
            const topIsQs = !isSeparatePanel || root.qsOnTop;
            const baseThresh = topIsQs
                ? (Config.qspanel.dragThreshold ?? 40)
                : Math.min(40, Config.notificationcenter.dragThreshold ?? 40);
            const utilThresh = safeBorder.floating ? baseThresh : Math.max(20, Math.round(baseThresh * 0.65));
            const inwardDrag = root.panelsOnLeft ? dragX : -dragX;
            const outwardDrag = -inwardDrag;
            const startedAtPanelEdge = root.panelsOnLeft
                ? (dragStart.x >= 0 && dragStart.x < Math.max(60, utilThresh + 20))
                : (dragStart.x > width - Math.max(60, utilThresh + 20) && dragStart.x <= width);

            if (inTopRightCorner(dragStart.x, dragStart.y) && !overNotifications(dragStart.x, dragStart.y)) {
                // Require clear inward drag; horizontal must dominate vertical
                if (inwardDrag > utilThresh && Math.abs(dragX) >= Math.abs(dragY) * 0.55) {
                    if (isSeparatePanel && !root.qsOnTop) {
                        if (Config.notificationcenter.enabled && !visibilities.notificationcenter)
                            visibilities.notificationcenter = true;
                    } else if (Config.qspanel.enabled && !visibilities.qspanel) {
                        visibilities.qspanel = true;
                        qspanelShortcutActive = true;
                    }
                }
            } else if ((visibilities.qspanel || visibilities.notificationcenter) && startedAtPanelEdge) {
                if (outwardDrag > utilThresh) {
                    if (visibilities.qspanel) {
                        visibilities.qspanel = false;
                        qspanelShortcutActive = false;
                    }
                    if (visibilities.notificationcenter) {
                        visibilities.notificationcenter = false;
                    }
                }
            }
        }


        // Show launcher on hover, or show/hide on drag if hover is disabled
        if (Config.launcher.showOnHover) {
            const inLauncherArea = inBottomLeftCorner(x, y);
            if (!visibilities.launcher && inLauncherArea && !root.launcherHoverDisabled) {
                visibilities.launcher = true;
            } else if (!inLauncherArea && root.launcherHoverDisabled) {
                root.launcherHoverDisabled = false;
            }
        } else if (!visibilities.wallpaperLauncher && !wallpaperShortcutActive && pressed) {
            if (!visibilities.launcher && inBottomLeftCorner(dragStart.x, dragStart.y)) {
                if (dragY < -Config.launcher.dragThreshold)
                    visibilities.launcher = true;
            } else if (visibilities.launcher && inBottomPanel(panels.launcher, dragStart.x, dragStart.y)
                    && withinPanelWidth(panels.launcher, x, y)) {
                if (dragY > Config.launcher.dragThreshold)
                    visibilities.launcher = false;
            }
        }

        if (visibilities.wallpaperLauncher && inBottomPanel(panels.wallpaperSelector, x, y))
            wallpaperShortcutActive = false;

        // Peek dashboard on hover
        const showDashboard = Config.dashboard.showOnHover && inDashboardTrigger(x, y);
        panels.dashboard.hovered = showDashboard && !visibilities.dashboard;

        // Show/hide dashboard on drag (for touchscreen devices)
        const dashEdge = panels.dashboard.slideEdge;
        const withinDashAxis = (dashEdge === "left" || dashEdge === "right")
            ? withinPanelHeight(panels.dashboard, x, y)
            : withinPanelWidth(panels.dashboard, x, y);
        if (pressed && inDashboardTrigger(dragStart.x, dragStart.y) && withinDashAxis) {
            const dashDrag = dashEdge === "left"
                ? dragX
                : (dashEdge === "right" ? -dragX : (dashEdge === "bottom" ? -dragY : dragY));
            if (dashDrag > Config.dashboard.dragThreshold)
                visibilities.dashboard = true;
            else if (dashDrag < -Config.dashboard.dragThreshold)
                visibilities.dashboard = false;
        }

        // Show/hide qspanel hover peek from the QS edge when secondary panel is off
        const _secondaryPanelOff = !(Config.bar.secondaryPanel && Config.bar.secondaryPanel.enabled !== undefined ? Config.bar.secondaryPanel.enabled : true);
        if (_secondaryPanelOff && panels.edgeLayout.qsPeekEnabled && !visibilities.qspanel && !qspanelShortcutActive) {
            panels.qspanel.hovered = inRightPanel(panels.qspanel, x, y);
        } else if (!_secondaryPanelOff || !panels.edgeLayout.qsPeekEnabled) {
            panels.qspanel.hovered = false;
        }

        // Show secondaryPanel on hover (suppressed while powermenu/power menu is open)
        const showSecondaryPanel = !visibilities.powermenu && root.inSecondaryPanelArea(x, y);

        // Always update visibility based on hover if not in shortcut mode
        if (!secondaryPanelShortcutActive) {
            visibilities.secondaryPanel = showSecondaryPanel;
        } else if (showSecondaryPanel) {
            // If hovering over secondaryPanel area while in shortcut mode, transition to hover control
            secondaryPanelShortcutActive = false;
        }

        // Show popouts on hover
        const onBarEdge = bar.isHorizontal
            ? (bar.isTop ? (y < bar.implicitHeight) : (y >= height - bar.implicitHeight))
            : (bar.isRight ? (x >= width - bar.implicitWidth) : (x < bar.implicitWidth));
        if (onBarEdge) {
            if (!popouts.currentName.startsWith("traymenu")) {
                bar.checkPopout(bar.isHorizontal ? x : y);
            }
        } else if (inPopout(x, y)) {
            // Mouse is inside or transitioning into the popout menu — keep open!
        } else {
            // Tray menus close only when clicked outside or on the icon again
            if (!popouts.currentName.startsWith("traymenu")) {
                popouts.hasCurrent = false;
                bar.closeTray();
            }
        }
    }

    // Monitor individual visibility changes
    Connections {
        function onLauncherChanged() {
            if (root.visibilities.launcher) {
                root.launcherHoverDisabled = false;
            } else {
                // If launcher is hidden, clear shortcut flags for dashboard
                root.dashboardShortcutActive = false;
                root.qspanelShortcutActive = false;
                root.wallpaperShortcutActive = false;

                // Disable hover activation if mouse is still in the launcher area
                if (root.inBottomPanel(root.panels.launcher, root.mouseX, root.mouseY))
                    root.launcherHoverDisabled = true;

                // Also hide dashboard if not being hovered
                const inDashboardArea = root.inDashboardTrigger(root.mouseX, root.mouseY);

                if (!inDashboardArea) {
                    root.panels.dashboard.hovered = false;
                }
            }
        }

        function onDashboardChanged() {
            if (root.visibilities.dashboard) {
                // Dashboard became visible, immediately check if this should be shortcut mode
                const inDashboardArea = root.inDashboardTrigger(root.mouseX, root.mouseY);
                if (!inDashboardArea) {
                    root.dashboardShortcutActive = true;
                }
            } else {
                // Dashboard hidden, clear shortcut flag
                root.dashboardShortcutActive = false;
            }
        }

        function onQspanelChanged() {
            if (root.visibilities.qspanel) {
                // Utilities became visible, immediately check if this should be shortcut mode
                const inUtilitiesArea = root.inRightPanel(root.panels.qspanel, root.mouseX, root.mouseY);
                if (!inUtilitiesArea) {
                    root.qspanelShortcutActive = true;
                }
            } else {
                // Utilities hidden, clear shortcut flag
                root.qspanelShortcutActive = false;
            }
        }

        function onSecondaryPanelChanged() {
            if (root.visibilities.secondaryPanel) {
                const inPanel = root.inSecondaryPanelArea(root.mouseX, root.mouseY);
                if (!inPanel) {
                    root.secondaryPanelShortcutActive = true;
                }
            } else {
                root.secondaryPanelShortcutActive = false;
            }
        }

        function onPowermenuChanged() {
            if (root.visibilities.powermenu) {
                root.visibilities.secondaryPanel = false;
                root.secondaryPanelShortcutActive = false;
            }
        }

        function onWallpaperLauncherChanged() {
            if (root.visibilities.wallpaperLauncher) {
                const inWallpaperArea = root.inBottomPanel(root.panels.wallpaperSelector, root.mouseX, root.mouseY);
                if (!inWallpaperArea)
                    root.wallpaperShortcutActive = true;
            } else {
                root.wallpaperShortcutActive = false;
            }
        }

        target: root.visibilities
    }
}
