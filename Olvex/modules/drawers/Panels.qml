import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QCtls
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Hyprland
import Olvex.Config
import Olvex.Services
import qs.components
import qs.components.containers
import qs.components.effects
import qs.components.controls as Controls
import qs.services
import qs.modules.bar as Bar
import qs.modules.dashboard as Dashboard
import qs.modules.launcher as Launcher
import qs.modules.notifications as Notifications
import qs.modules.notificationcenter as NotificationCenter
import qs.modules.powermenu as Session
import qs.modules.qspanel as Utilities
import qs.modules.bar.popouts as BarPopouts
import qs.modules.qspanel.toasts as Toasts
import qs.modules.setup
import Quickshell.Widgets
import qs.modules.launcher.services as LauncherServices
import qs.utils

Item {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property Bar.BarWrapper bar
    required property real borderThickness
    required property var safeBorder

    readonly property alias notifications: notifications
    readonly property bool qsOnTop: Boolean(Config.qspanel && Config.qspanel.togglesPosition === "top")
    readonly property alias powermenu: powermenu
    readonly property alias powermenuWrapper: powermenuWrapper
    readonly property alias launcher: launcher
    readonly property alias wallpaperSelector: wallpaperSelector
    readonly property alias dashboard: dashboard
    readonly property alias popouts: popoutsWrapper.content
    readonly property alias popoutsWrapper: popoutsWrapper
    readonly property alias qspanel: qspanel
    readonly property alias notificationcenter: notificationcenter
    readonly property alias toasts: toasts
    readonly property alias secondaryPanel: secondaryPanel
    readonly property alias bottomPanel: secondaryPanel
    readonly property alias contextMenuContainer: menuContainer
    readonly property alias overflowFlyoutContainer: overflowFlyout

    readonly property alias pinnedLayout: layout

    // App launch morph — set by ContentWindow after creation
    property var appLaunchMorph: null
    property var drawerPillMorph: null
    property var oskWindow: null
    readonly property real oskHeight: (visibilities && visibilities.osk && visibilities.isOskDocked) ? ((oskWindow && oskWindow.osk) ? oskWindow.osk.implicitHeight : 350) : 0
    readonly property real oskOffset: oskHeight

    readonly property bool powermenuVisible: powermenu.visible

    property bool overflowFlyoutVisible: false
    property Item overflowHoveredItem: null
    Timer {
        id: clearOverflowHoverTimer
        interval: 75
        onTriggered: root.overflowHoveredItem = null
    }

    onOverflowFlyoutVisibleChanged: {
        if (!overflowFlyoutVisible) {
            clearOverflowHoverTimer.stop();
            overflowHoveredItem = null;
        }
    }

    // Focus to receive key events
    focus: true
    Keys.onEscapePressed: {
        if (overflowFlyoutVisible) {
            overflowFlyoutVisible = false;
            event.accepted = true;
        } else if (contextMenuVisible) {
            hideContextMenu();
            event.accepted = true;
        } else if (visibilities.wallpaperLauncher || visibilities.launcher || visibilities.dashboard
                || visibilities.qspanel || visibilities.notificationcenter || visibilities.powermenu) {
            visibilities.wallpaperLauncher = false;
            visibilities.launcher = false;
            visibilities.dashboard = false;
            visibilities.qspanel = false;
            visibilities.notificationcenter = false;
            visibilities.powermenu = false;
            event.accepted = true;
        } else if (popoutsWrapper.content.hasCurrent) {
            popoutsWrapper.content.hasCurrent = false;
            bar.closeTray();
            event.accepted = true;
        }
    }

    // Expand active edge margin to 80px for secondaryPanel; reserve bar thickness on active edge.
    readonly property real targetTopMargin: {
        const gap = safeBorder.floating ? safeBorder.gap : 0;
        if (bar.isTop)
            return bar.implicitHeight + gap;
        if (secondaryIsTop && secondaryPanelVisible)
            return 80 + gap;
        return borderThickness + gap;
    }

    readonly property real targetBottomMargin: {
        const gap = safeBorder.floating ? safeBorder.gap : 0;
        if (bar.isBottom)
            return bar.implicitHeight + gap;
        if (secondaryIsBottom && secondaryPanelVisible)
            return 80 + gap;
        return borderThickness + gap;
    }

    readonly property real targetLeftMargin: {
        const gap = safeBorder.floating ? safeBorder.gap : 0;
        if (bar.position === "left")
            return bar.implicitWidth + gap;
        if (secondaryIsLeft && secondaryPanelVisible)
            return 80 + gap;
        return borderThickness + gap;
    }

    readonly property real targetRightMargin: {
        const gap = safeBorder.floating ? safeBorder.gap : 0;
        if (bar.isRight)
            return bar.implicitWidth + gap;
        if (secondaryIsRight && secondaryPanelVisible)
            return 80 + gap;
        return borderThickness + gap;
    }

    readonly property real targetSafeX: targetLeftMargin
    readonly property real targetSafeY: targetTopMargin
    readonly property real targetSafeW: Math.max(100, (parent ? parent.width : 1920) - targetLeftMargin - targetRightMargin)
    readonly property real targetSafeH: Math.max(100, (parent ? parent.height : 1080) - targetTopMargin - targetBottomMargin)
    readonly property real morphPad: Math.max(14, Math.round((safeBorder.rounding ?? 24) * 0.75))

    property real topMargin: targetTopMargin
    property real bottomMargin: targetBottomMargin
    property real leftMargin: targetLeftMargin
    property real rightMargin: targetRightMargin

    // Secondary panel config
    readonly property bool secondaryPanelEnabled: (Config.bar.secondaryPanel && Config.bar.secondaryPanel.enabled !== undefined ? Config.bar.secondaryPanel.enabled : true)
        && !(Config.bar.secondaryPanel && Config.bar.secondaryPanel.excludedScreens && Strings.testRegexList(Config.bar.secondaryPanel.excludedScreens, root.screen.name))
    readonly property string secondaryPanelMode: Config.bar.secondaryPanel && Config.bar.secondaryPanel.visibilityMode ? Config.bar.secondaryPanel.visibilityMode : "always"
    readonly property bool secondaryPanelDockBg: Visibilities.secondaryPanelDockBackground && (Config.bar && Config.bar.secondaryPanel ? (Config.bar.secondaryPanel.dockBackground !== false) : true)

    // Central Edge Allocator: prevents primary bar, secondary bar, and drawer hover-peek collisions across all 12 bar combos
    readonly property string primaryBarEdge: bar.position || "left"
    readonly property string secondaryBarEdge: {
        if (!secondaryPanelEnabled)
            return "";
        const rawPos = (Config.bar && Config.bar.secondaryPanel && Config.bar.secondaryPanel.position)
            ? String(Config.bar.secondaryPanel.position)
            : "";
        if ((rawPos === "top" || rawPos === "bottom" || rawPos === "left" || rawPos === "right") && rawPos !== primaryBarEdge)
            return rawPos;
        return bar.isBottom ? "top" : "bottom";
    }
    readonly property bool secondaryIsTop: secondaryBarEdge === "top"
    readonly property bool secondaryIsBottom: secondaryBarEdge === "bottom"
    readonly property bool secondaryIsLeft: secondaryBarEdge === "left"
    readonly property bool secondaryIsRight: secondaryBarEdge === "right"
    readonly property bool secondaryIsVertical: secondaryIsLeft || secondaryIsRight
    readonly property var edgeLayout: {
        const occupied = secondaryBarEdge !== "" ? [primaryBarEdge, secondaryBarEdge] : [primaryBarEdge];
        let qsEdge = "right";
        let qsPeekEnabled = true;
        if (occupied.indexOf("right") === -1) {
            qsEdge = "right";
        } else if (occupied.indexOf("left") === -1) {
            qsEdge = "left";
        } else {
            qsEdge = "right";
            qsPeekEnabled = false;
        }
        const dashOrder = ["top", "left", "right", "bottom"];
        let dashboardEdge = "top";
        for (let i = 0; i < dashOrder.length; i++) {
            const e = dashOrder[i];
            if (occupied.indexOf(e) === -1 && e !== qsEdge) {
                dashboardEdge = e;
                break;
            }
        }
        return {
            primaryEdge: primaryBarEdge,
            secondaryEdge: secondaryBarEdge,
            qsEdge: qsEdge,
            qsPeekEnabled: qsPeekEnabled,
            dashboardEdge: dashboardEdge
        };
    }

    // Backward-compatibility aliases
    readonly property alias bottomPanelEnabled: root.secondaryPanelEnabled
    readonly property alias bottomPanelMode: root.secondaryPanelMode
    readonly property alias bottomPanelDockBg: root.secondaryPanelDockBg

    property bool hasWindowsOverlappingPanel: false
    property bool _lastOverlapState: false
    property int _geometryStableTicks: 0
    property int geometryPollInterval: 1000

    // Context menu state - for root-level popup menu
    property string contextMenuAppId: ""
    property bool contextMenuVisible: false
    property bool contextMenuCanAnimateMove: false
    property real contextMenuMorphStartX: 0
    property real contextMenuMorphStartY: 0
    property real contextMenuMorphStartW: 80
    property real contextMenuMorphStartH: 28
    property real contextMenuMorphStartR: 8
    property string contextMenuMorphTitle: ""
    property Item contextMenuSourceItem: null
    property real contextMenuX: 0
    property real contextMenuY: 0
    property var contextMenuWindows: []  // List of running windows for this app
    property Item contextMenuHoveredItem: null
    Timer {
        id: clearContextMenuHoverTimer
        interval: 75
        onTriggered: root.contextMenuHoveredItem = null
    }
    readonly property int contextMenuWidth: 240
    readonly property int contextMenuRowHeight: 40
    readonly property int contextMenuIconCell: 20
    readonly property int contextMenuCloseCell: 24

    property real lastContextMenuHideMs: 0

    function showContextMenu(appId, sourceItem) {
        // Same physical click that just dismissed the menu via the backdrop (press passes through
        // to the icon) must not re-open it. Any later click re-opens interactively, even mid-collapse.
        if (!contextMenuVisible && contextMenuAppId === appId && (Date.now() - lastContextMenuHideMs) < 80)
            return;

        // If same menu already open, toggle close
        if (contextMenuVisible && contextMenuAppId === appId) {
            hideContextMenu();
            return;
        }

        const isSwitching = contextMenuVisible && menuContainer.opacity > 0.8;
        contextMenuCanAnimateMove = isSwitching;
        contextMenuSourceItem = sourceItem;

        // Cancel any pending fade-out timer to allow smooth morphing
        menuFadeOutTimer.stop();
        menuContainer.closing = false;
        menuContainer.settling = false;

        // Capture active tooltip rect to morph seamlessly between tooltip <-> context menu
        if (!isSwitching && dockTooltip.visible && dockTooltip.opacity > 0.05) {
            const tipPos = dockTooltip.mapToItem(root, 0, 0);
            contextMenuMorphStartX = tipPos.x;
            contextMenuMorphStartY = tipPos.y;
            contextMenuMorphStartW = dockTooltip.width;
            contextMenuMorphStartH = dockTooltip.height;
            contextMenuMorphStartR = dockTooltip.radius;
            contextMenuMorphTitle = dockTooltip.targetTitle;
        } else if (sourceItem && !(menuContainer.visible && !contextMenuVisible)) {
            // (skipped when re-opening mid-collapse: the card is in flight, keep its morph rect)
            const entry = getCachedEntry(appId);
            const tipTitle = entry ? (entry.name || appId) : appId;
            const srcPos = sourceItem.mapToItem(root, 0, 0);
            const tipW = Math.max(48, tipTitle.length * 7.5 + Tokens.padding.normal * 2);
            const tipH = 28;
            if (root.secondaryIsVertical) {
                contextMenuMorphStartX = Math.round(root.secondaryIsLeft ? (srcPos.x + sourceItem.width + 8) : (srcPos.x - tipW - 8));
                contextMenuMorphStartY = Math.round(srcPos.y + (sourceItem.height - tipH) / 2);
            } else {
                contextMenuMorphStartX = Math.round(srcPos.x + (sourceItem.width - tipW) / 2);
                contextMenuMorphStartY = Math.round(root.secondaryIsTop ? (srcPos.y + sourceItem.height + 8) : (srcPos.y - tipH - 8));
            }
            contextMenuMorphStartW = tipW;
            contextMenuMorphStartH = tipH;
            contextMenuMorphStartR = Tokens.rounding.small;
            contextMenuMorphTitle = tipTitle;
        }

        // Collect all windows for this app
        const toplevels = Hypr.toplevels?.values ?? [];
        const windows = [];
        for (let i = 0; i < toplevels.length; i++) {
            const ipc = toplevels[i].lastIpcObject;
            if (ipc && root.matchesApp(appId, ipc)) {
                windows.push({
                    title: ipc.title || "Untitled",
                    address: normalizeAddress(ipc.address),
                    workspaceId: ipc.workspace?.id ?? 1
                });
            }
        }

        // Position menu relative to sourceItem in root coordinates
        const pos = sourceItem.mapToItem(root, 0, 0);
        const menuW = root.contextMenuWidth;
        const minMargin = 8;
        let mx = pos.x + sourceItem.width / 2 - menuW / 2;
        let my = pos.y + sourceItem.height / 2 - 80;

        if (root.secondaryIsVertical) {
            mx = root.secondaryIsLeft
                ? (secondaryPanel.x + secondaryPanel.width + 8)
                : (secondaryPanel.x - menuW - 8);
            const rootH = root.height > 0 ? root.height : 1080;
            my = Math.max(minMargin, Math.min(pos.y + sourceItem.height / 2 - 40, rootH - minMargin));
        } else {
            const rootW = root.width > 0 ? root.width : 1920;
            if (mx < minMargin)
                mx = minMargin;
            else if (mx + menuW > rootW - minMargin)
                mx = rootW - menuW - minMargin;
        }

        // Y for horizontal edges is computed dynamically in menuContainer based on height
        contextMenuWindows = windows;
        contextMenuAppId = appId;
        contextMenuX = mx;
        contextMenuY = my;
        contextMenuVisible = true;
    }

    function hideContextMenu(pointerInRoot) {
        if (!contextMenuVisible)
            return;

        if (contextMenuSourceItem && contextMenuSourceItem.parent) {
            const hitTarget = contextMenuSourceItem.parent;
            let checkX = -9999;
            let checkY = -9999;
            if (pointerInRoot !== undefined && pointerInRoot !== null) {
                const pt = hitTarget.mapFromItem(root, pointerInRoot.x, pointerInRoot.y);
                checkX = pt.x;
                checkY = pt.y;
            } else if (backdropArea.containsMouse || backdropArea.lastRootX >= 0) {
                const rx = backdropArea.containsMouse ? backdropArea.mapToItem(root, backdropArea.mouseX, backdropArea.mouseY).x : backdropArea.lastRootX;
                const ry = backdropArea.containsMouse ? backdropArea.mapToItem(root, backdropArea.mouseX, backdropArea.mouseY).y : backdropArea.lastRootY;
                const pt = hitTarget.mapFromItem(root, rx, ry);
                checkX = pt.x;
                checkY = pt.y;
            }
            if (checkX >= -8 && checkX <= hitTarget.width + 8 && checkY >= -8 && checkY <= hitTarget.height + 8) {
                clearPinnedHoverTimer.stop();
                dockTooltip.suppressNextFadeIn = true;
                pinnedState.hoveredAppIcon = hitTarget;
                // Morph target = the tooltip's real, live rect (bindings re-evaluate synchronously),
                // so the hand-off to dockTooltip lands pixel-exact with no jump.
                const tp = dockTooltip.mapToItem(root, 0, 0);
                contextMenuMorphStartX = Math.round(tp.x);
                contextMenuMorphStartY = Math.round(tp.y);
                contextMenuMorphStartW = dockTooltip.targetWidth;
                contextMenuMorphStartH = dockTooltip.targetHeight;
                contextMenuMorphStartR = Tokens.rounding.small;
                contextMenuMorphTitle = dockTooltip.targetTitle;
            }
        }

        lastContextMenuHideMs = Date.now();
        menuContainer.closing = true;
        contextMenuVisible = false;
        contextMenuCanAnimateMove = false;
        clearContextMenuHoverTimer.stop();
        contextMenuHoveredItem = null;
        menuFadeOutTimer.restart();
    }

    function normalizeAddress(addr) {
        if (!addr)
            return "";
        const str = String(addr);
        return str.startsWith("0x") ? str : "0x" + str;
    }

    readonly property var _entryLookupCache: ({})
    function getCachedEntry(appId) {
        if (!appId)
            return undefined;
        if (_entryLookupCache[appId] !== undefined)
            return _entryLookupCache[appId];

        let found = undefined;
        const apps = DesktopEntries.applications.values;
        for (let i = 0; i < apps.length; i++) {
            if (apps[i].id === appId || apps[i].id.replace(/\.desktop$/i, "") === appId) {
                found = apps[i];
                break;
            }
        }
        if (!found) {
            found = DesktopEntries.byId(appId) || DesktopEntries.byId(appId.replace(/\.desktop$/i, "") + ".desktop") || DesktopEntries.heuristicLookup(appId);
        }
        if (found) {
            _entryLookupCache[appId] = found;
        }
        return found;
    }

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() {
            for (let k in root._entryLookupCache) delete root._entryLookupCache[k];
        }
    }

    Connections {
        target: Icons
        function onIconThemeChanged() {
            for (let k in root._entryLookupCache) delete root._entryLookupCache[k];
        }
    }

    function matchesApp(appId, ipc) {
        if (!appId || !ipc)
            return false;
        const wClass = ipc.class || "";
        const wInitClass = ipc.initialClass || "";
        if (!wClass && !wInitClass)
            return false;

        const cleanApp = appId.replace(/\.desktop$/i, "").toLowerCase();
        const cleanClass = wClass.replace(/\.desktop$/i, "").toLowerCase();
        const cleanInit = wInitClass.replace(/\.desktop$/i, "").toLowerCase();

        // 1. Direct or stripped class match
        if (cleanClass && (cleanApp === cleanClass || cleanClass === appId.toLowerCase()))
            return true;
        if (cleanInit && (cleanApp === cleanInit || cleanInit === appId.toLowerCase()))
            return true;

        // 2. DesktopEntries exact ID / lookup match via cache
        const entryApp = getCachedEntry(appId);
        if (entryApp) {
            const entryAppId = entryApp.id ? entryApp.id.replace(/\.desktop$/i, "").toLowerCase() : "";
            if (entryAppId && (entryAppId === cleanClass || entryAppId === cleanInit))
                return true;

            const entryClass = wClass ? getCachedEntry(wClass) : null;
            if (entryClass && (entryApp === entryClass || (entryApp.id && entryClass.id && entryApp.id === entryClass.id)))
                return true;

            const entryInit = wInitClass ? getCachedEntry(wInitClass) : null;
            if (entryInit && (entryApp === entryInit || (entryApp.id && entryInit.id && entryApp.id === entryInit.id)))
                return true;
        }

        // 3. Reverse-DNS matching ONLY (must contain dot '.', e.g. org.localsend.localsend_app vs localsend)
        // Never split on '-' or '_' to prevent false matches between distinct apps (e.g. antigravity vs antigravity-ide)
        if (cleanClass.includes(".")) {
            const dotSegments = cleanClass.split(".");
            for (let i = 0; i < dotSegments.length; i++) {
                const seg = dotSegments[i];
                if (seg === cleanApp) return true;
                if (seg.endsWith("_app") && seg.slice(0, -4) === cleanApp) return true;
            }
        }
        if (cleanInit.includes(".")) {
            const dotSegments = cleanInit.split(".");
            for (let i = 0; i < dotSegments.length; i++) {
                const seg = dotSegments[i];
                if (seg === cleanApp) return true;
                if (seg.endsWith("_app") && seg.slice(0, -4) === cleanApp) return true;
            }
        }

        return false;
    }

    function getRunningCount(targetAppId) {
        if (!targetAppId)
            return 0;
        const toplevels = Hypr.toplevels?.values ?? [];
        let count = 0;
        for (let i = 0; i < toplevels.length; i++) {
            const ipc = toplevels[i].lastIpcObject;
            if (ipc && matchesApp(targetAppId, ipc))
                count++;
        }
        return count;
    }

    function isAppPinned(appIdOrClass, ipc) {
        const pinned = root.visibilities.pinnedApps || [];
        if (!pinned || pinned.length === 0)
            return false;

        for (let i = 0; i < pinned.length; i++) {
            const pId = pinned[i];
            if (ipc && matchesApp(pId, ipc))
                return true;
            if (appIdOrClass) {
                const cleanPId = pId.replace(/\.desktop$/i, "").toLowerCase();
                const cleanCheck = String(appIdOrClass).replace(/\.desktop$/i, "").toLowerCase();
                if (cleanPId === cleanCheck)
                    return true;

                // Reverse-DNS only (must contain dot '.')
                if (cleanCheck.includes(".") && cleanCheck.split(".").indexOf(cleanPId) !== -1)
                    return true;

                const entryP = getCachedEntry(pId);
                const entryCheck = getCachedEntry(appIdOrClass);
                if (entryP && entryCheck && (entryP === entryCheck || (entryP.id && entryCheck.id && entryP.id === entryCheck.id)))
                    return true;
            }
        }
        return false;
    }

    // Resolve entry from appId at action time — never store the live object
    function contextMenuEntry() {
        if (!contextMenuAppId)
            return undefined;
        const apps = DesktopEntries.applications.values;
        for (let i = 0; i < apps.length; i++) {
            if (apps[i].id === contextMenuAppId || apps[i].id.replace(/\.desktop$/i, "") === contextMenuAppId)
                return apps[i];
        }
        return DesktopEntries.heuristicLookup(contextMenuAppId);
    }

    // Trigger app launch morph: flying icon from launcher to pinned dock slot
    function triggerAppMorph(appId, iconSource, sx, sy, sw, sh) {
        if (!root.appLaunchMorph)
            return;
        root.appLaunchMorph.trigger(appId, iconSource, {
            x: sx,
            y: sy,
            w: sw,
            h: sh
        });
    }

    function checkOverlap() {
        const mon = Hypr.monitorFor(root.screen);
        const ws = mon?.activeWorkspace;
        const specialName = mon?.lastIpcObject?.specialWorkspace?.name ?? "";
        const specialWs = specialName.length > 0
            ? (Hyprland.workspaces?.values ?? []).find(w => w && w.name === specialName)
            : null;
        const monX = mon?.lastIpcObject?.x ?? 0;
        const monY = mon?.lastIpcObject?.y ?? 0;
        const screenW = root.screen.width;
        const screenH = root.screen.height;
        const thickness = Math.round(80 * UiScale.forScreen(root.screen));
        const edge = root.edgeLayout.secondaryEdge;
        const windows = (ws?.toplevels?.values ?? []).concat(specialWs?.toplevels?.values ?? []);
        for (let i = 0; i < windows.length; i++) {
            const ipc = windows[i].lastIpcObject;
            if (!ipc)
                continue;
            const winX = ipc.at?.[0] ?? 0;
            const winY = ipc.at?.[1] ?? 0;
            const winW = ipc.size?.[0] ?? 0;
            const winH = ipc.size?.[1] ?? 0;
            if (winW <= 0 || winH <= 0)
                continue;
            if (edge === "top" && winY < (monY + thickness))
                return true;
            if (edge === "left" && winX < (monX + thickness))
                return true;
            if (edge === "right" && (winX + winW) > (monX + screenW - thickness))
                return true;
            if (edge === "bottom" && (winY + winH) > (monY + screenH - thickness))
                return true;
        }
        return false;
    }
    // Hyprland IPC limitation: it DOES NOT emit any events when windows
    // are toggled floating/tiled or dragged manually.
    // The ONLY way to know a window moved into the panel's space is to actively sync.
    // Poll overlap for smarthide; fast when state may change, slow when stable.
    Timer {
        id: geometrySyncLoop
        interval: 350
        property int ticksLeft: 0
        running: ticksLeft > 0 && secondaryPanelMode === "smarthide" && root.secondaryPanelEnabled && !LockState.locked
        repeat: true
        onTriggered: {
            ticksLeft--;
            Hyprland.refreshToplevels();
            const overlap = checkOverlap();
            if (overlap !== hasWindowsOverlappingPanel)
                hasWindowsOverlappingPanel = overlap;
            _lastOverlapState = overlap;
        }

        function kick(ticks = 3): void {
            ticksLeft = Math.max(ticksLeft, ticks);
            restart();
            Hyprland.refreshToplevels();
            const overlap = root.checkOverlap();
            if (overlap !== root.hasWindowsOverlappingPanel)
                root.hasWindowsOverlappingPanel = overlap;
            root._lastOverlapState = overlap;
        }
    }

    Connections {
        target: Hypr
        function onToplevelUpdateCounterChanged(): void {
            if (root.secondaryPanelMode !== "smarthide")
                return;
            geometrySyncLoop.kick(3);
        }
        function onActiveWsIdChanged(): void {
            if (root.secondaryPanelMode !== "smarthide")
                return;
            geometrySyncLoop.kick(3);
        }
        function onFocusedWorkspaceChanged(): void {
            if (root.secondaryPanelMode !== "smarthide")
                return;
            geometrySyncLoop.kick(3);
        }
    }

    Connections {
        target: Hyprland.workspaces
        function onValuesChanged(): void {
            if (root.secondaryPanelMode === "smarthide")
                geometrySyncLoop.kick(3);
        }
    }

    Connections {
        target: Hyprland.toplevels
        function onValuesChanged(): void {
            if (root.secondaryPanelMode === "smarthide")
                geometrySyncLoop.kick(3);
        }
    }

    Connections {
        target: Hypr.monitorFor(root.screen)
        function onLastIpcObjectChanged(): void {
            if (root.secondaryPanelMode === "smarthide")
                geometrySyncLoop.kick(3);
        }
    }

    // Close context menu when launcher opens
    Connections {
        target: root.visibilities
        function onLauncherChanged(): void {
            if (root.visibilities.launcher && root.contextMenuVisible) {
                root.hideContextMenu();
            }
        }
    }

    // Timer to clear menu data after morph-out animation completes
    Timer {
        id: menuFadeOutTimer
        interval: 380
        onTriggered: {
            menuContainer.closing = false;
            contextMenuAppId = "";
            contextMenuWindows = [];
            contextMenuSourceItem = null;
        }
    }

    // Whether the panel should be visible based on mode
    readonly property bool secondaryPanelVisible: {
        if (!secondaryPanelEnabled)
            return false;
        if (visibilities.powermenu)
            return false;
        // Force panel visible when context menu or overflow flyout is open/animating (suppress autohide)
        if (contextMenuVisible || menuContainer.isMorphAnimating || overflowFlyoutVisible || (overflowFlyoutContainer && overflowFlyoutContainer.isMorphAnimating))
            return true;
        if (visibilities.osk && visibilities.isOskDocked) {
            return visibilities.secondaryPanel;
        }
        if (secondaryPanelMode === "smarthide") {
            // If a window overlaps the secondary panel area, react like autohide (hover to show)
            // If no window overlaps, always show
            return hasWindowsOverlappingPanel ? visibilities.secondaryPanel : true;
        }
        if (secondaryPanelMode === "autohide") {
            // Use Interactions.qml hover-controlled visibilities.secondaryPanel
            return visibilities.secondaryPanel;
        }
        // "always" mode
        return true;
    }

    readonly property alias bottomPanelVisible: root.secondaryPanelVisible

    Component.onCompleted: {
        geometrySyncLoop.kick(10);
    }

    Behavior on topMargin {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on bottomMargin {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on leftMargin {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on rightMargin {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    anchors.fill: parent
    anchors.topMargin: topMargin
    anchors.bottomMargin: bottomMargin
    anchors.leftMargin: leftMargin
    anchors.rightMargin: rightMargin

    Notifications.Wrapper {
        id: notifications

        visibilities: root.visibilities
        powermenuPanel: powermenuWrapper

        anchors.top: parent.top
        anchors.right: parent.right
        // Above other panel chrome so expand / swipe hit the card, not qspanel hot-zone
        z: 30
    }

    Item {
        id: powermenuWrapper

        anchors.fill: parent
        anchors.leftMargin: -root.anchors.leftMargin
        anchors.topMargin: -root.anchors.topMargin
        anchors.rightMargin: -root.anchors.rightMargin
        anchors.bottomMargin: -root.anchors.bottomMargin
        z: 999

        Session.Wrapper {
            id: powermenu

            visibilities: root.visibilities

            anchors.fill: parent
        }
    }

    Launcher.Wrapper {
        id: launcher

        screen: root.screen
        visibilities: root.visibilities
        panels: root
        drawerPillMorph: root.drawerPillMorph

        property real settledMorphX: Math.max(root.targetSafeX + root.morphPad, Math.min(root.targetSafeX + root.targetSafeW - width - root.morphPad, launcher.morphX))
        Behavior on settledMorphX {
            enabled: launcher.morphActive && !launcher.morphAnimating
            Anim { type: Anim.DefaultSpatial }
        }
        property real settledMorphY: {
            const floorY = Visibilities.wsOrganizerBottomY > 0
                ? Math.max(root.targetSafeY + root.morphPad, Math.round(Visibilities.wsOrganizerBottomY + 14))
                : (root.targetSafeY + root.morphPad);
            const targetY = (Visibilities.wsOrganizerBottomY > 0 || (root.drawerPillMorph && root.drawerPillMorph.bentoLayoutActive) || bar.isTop)
                ? launcher.morphY
                : ((launcher.morphY + launcher.morphTargetH) - height);
            return Math.max(floorY, Math.min(root.targetSafeY + root.targetSafeH - height - root.morphPad, targetY));
        }
        Behavior on settledMorphY {
            enabled: launcher.morphActive && !launcher.morphAnimating
            Anim { type: Anim.DefaultSpatial }
        }

        x: {
            if (!launcher.morphActive)
                return root.solvedLayout.bottomX;
            if (launcher.morphAnimating)
                return launcher.morphX - root.x;
            return launcher.settledMorphX - root.x;
        }
        y: {
            if (!launcher.morphActive)
                return root.height - height - launcher.classicBottomMargin;
            if (launcher.morphAnimating)
                return launcher.morphY - root.y;
            return launcher.settledMorphY - root.y;
        }
        width: (launcher.morphActive && launcher.morphAnimating)
            ? launcher.morphW
            : ((launcher.morphActive && root.drawerPillMorph && root.drawerPillMorph.bentoLayoutActive && launcher.morphTargetW > 0)
                ? launcher.morphTargetW
                : implicitWidth)
        height: (launcher.morphActive && launcher.morphAnimating)
            ? launcher.morphH
            : ((launcher.morphActive && root.drawerPillMorph && root.drawerPillMorph.bentoLayoutActive && launcher.morphTargetH > 0)
                ? launcher.morphTargetH
                : implicitHeight)
        Behavior on x {
            enabled: launcher.visible && !launcher.morphActive
            Anim { type: Anim.DefaultSpatial }
        }
        Behavior on width {
            enabled: launcher.morphActive && !launcher.morphAnimating
            Anim { type: Anim.DefaultSpatial }
        }
        Behavior on height {
            enabled: launcher.morphActive && !launcher.morphAnimating
            Anim { type: Anim.FastSpatial }
        }
        availableMaxHeight: {
            const wsAvailH = Visibilities.wsOrganizerBottomY > 0
                ? Math.max(220, root.targetSafeY + root.targetSafeH - Math.round(Visibilities.wsOrganizerBottomY + 14) - root.morphPad)
                : Math.max(240, root.targetSafeH - root.morphPad * 2);
            const safeMaxH = Math.min(Math.max(240, root.targetSafeH - root.morphPad * 2), wsAvailH);
            if (launcher.morphActive)
                return launcher.morphTargetH > 0 ? Math.min(launcher.morphTargetH, safeMaxH) : safeMaxH;
            if (Visibilities.wsOrganizerBottomY > 0)
                return root.solvedLayout.bottomMaxH > 0 ? Math.min(root.solvedLayout.bottomMaxH, wsAvailH) : wsAvailH;
            return root.solvedLayout.bottomMaxH;
        }
        availableMaxWidth: (launcher.morphActive && launcher.morphTargetW > 0) ? launcher.morphTargetW : (launcher.morphActive ? -1 : root.solvedLayout.bottomMaxW)
        z: root.activeDrawerName === "launcher" ? 20 : 10
        collisionSuppressed: launcher.morphActive ? false : root.isSuppressedByCollision("launcher")
    }

    // Independent Wallpaper Selector drawer
    Launcher.WallpaperWrapper {
        id: wallpaperSelector

        screen: root.screen
        visibilities: root.visibilities
        panels: root

        x: root.solvedLayout.bottomX
        Behavior on x {
            enabled: wallpaperSelector.visible
            Anim { type: Anim.DefaultSpatial }
        }
        anchors.bottom: parent.bottom
        width: root.solvedLayout.wpMaxW
        Behavior on width {
            enabled: wallpaperSelector.visible
            Anim { type: Anim.DefaultSpatial }
        }
        z: root.activeDrawerName === "wallpaperLauncher" ? 20 : 10
        collisionSuppressed: root.isSuppressedByCollision("wallpaperLauncher")
    }

    Dashboard.Wrapper {
        id: dashboard

        visibilities: root.visibilities
        drawerPillMorph: root.drawerPillMorph
        slideEdge: root.edgeLayout.dashboardEdge
        centerOffsetX: bar.isHorizontal ? 0 : ((bar.isRight ? 1 : -1) * (bar.implicitWidth - root.borderThickness) / 2)
        targetDockedX: root.solvedLayout.dashX
        targetDockedY: root.solvedLayout.dashY
        z: root.activeDrawerName === "dashboard" ? 20 : 10
        collisionSuppressed: root.isSuppressedByCollision("dashboard")
    }

    BarPopouts.ClipWrapper {
        id: popoutsWrapper

        screen: root.screen
        bar: root.bar
        borderThickness: root.borderThickness
    }

    Utilities.Wrapper {
        id: qspanel

        visibilities: root.visibilities
        drawerPillMorph: root.drawerPillMorph
        popouts: popoutsWrapper.content
        slideFromLeft: root.edgeLayout.qsEdge === "left"
        panelSpaceAbove: Math.max(0, y)
        panelSpaceBelow: Math.max(0, fullH - (y + height))
        panelSpaceInward: Math.max(0, parent.width - width - (bar.isHorizontal ? 0 : bar.implicitWidth) - 48)
        z: root.activeDrawerName === "qspanel" ? 20 : 10
        collisionSuppressed: root.isSuppressedByCollision("qspanel")

        readonly property real fullH: Math.max(100, parent.height)
        readonly property real morphFullH: Math.max(240, root.targetSafeH - root.morphPad * 2)
        readonly property real targetSettledH: qspanel.isSeparateMode
            ? Math.min(qspanel.morphActive ? morphFullH : fullH, Math.round(qspanel.compactHeight))
            : (qspanel.morphActive ? morphFullH : fullH)
        property real settledMorphY: {
            return Math.max(root.targetSafeY + root.morphPad, Math.min(root.targetSafeY + root.targetSafeH - targetSettledH - root.morphPad, qspanel.morphY));
        }
        Behavior on settledMorphY {
            enabled: qspanel.morphActive && !qspanel.morphAnimating && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
            Anim { type: Anim.DefaultSpatial }
        }
        y: {
            if (qspanel.morphActive) {
                if (qspanel.morphAnimating)
                    return qspanel.morphY - root.y;
                return Math.round(qspanel.settledMorphY - root.y);
            }
            return qspanel.isSeparateMode
                ? (root.qsOnTop ? 0 : (parent.height - height))
                : 0;
        }
        height: (qspanel.morphActive && qspanel.morphAnimating)
            ? qspanel.morphH
            : targetSettledH
        Behavior on height {
            enabled: qspanel.morphActive && !qspanel.morphAnimating && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
            Anim { type: Anim.DefaultSpatial }
        }
    }

    NotificationCenter.Wrapper {
        id: notificationcenter

        visibilities: root.visibilities
        drawerPillMorph: root.drawerPillMorph
        slideFromLeft: root.edgeLayout.qsEdge === "left"
        z: root.activeDrawerName === "notificationcenter" ? 20 : 10
        collisionSuppressed: root.isSuppressedByCollision("notificationcenter")

        readonly property real fullH: Math.max(100, parent.height - (safeBorder.floating ? 2 : 0))
        readonly property real morphMaxH: Math.max(220, root.targetSafeH - root.morphPad * 2)
        readonly property real sideGap: Math.max(36, Math.ceil((safeBorder.smoothing ?? 32) * 1.25))
        readonly property real maxH: (qspanel.isSeparateMode && root.visibilities.qspanel)
            ? Math.max(180, fullH - qspanel.height - sideGap)
            : fullH
        readonly property real targetSettledH: (notificationcenter.morphActive && root.drawerPillMorph && root.drawerPillMorph.bentoLayoutActive && notificationcenter.morphTargetH > 0)
            ? notificationcenter.morphTargetH
            : Math.min(notificationcenter.morphActive ? morphMaxH : maxH, Math.round(notificationcenter.morphActive ? notificationcenter.desiredHeight : notificationcenter.animatedHeight))
        property real settledMorphY: {
            return Math.max(root.targetSafeY + root.morphPad, Math.min(root.targetSafeY + root.targetSafeH - targetSettledH - root.morphPad, notificationcenter.morphY));
        }
        Behavior on settledMorphY {
            enabled: notificationcenter.morphActive && !notificationcenter.morphAnimating && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
            Anim { type: Anim.DefaultSpatial }
        }
        y: {
            if (notificationcenter.morphActive) {
                if (notificationcenter.morphAnimating)
                    return notificationcenter.morphY - root.y;
                return Math.round(notificationcenter.settledMorphY - root.y);
            }
            return root.qsOnTop ? (parent.height - height - (safeBorder.floating ? 1 : 0)) : (safeBorder.floating ? 1 : 0);
        }
        height: (notificationcenter.morphActive && notificationcenter.morphAnimating)
            ? notificationcenter.morphH
            : targetSettledH
        Behavior on height {
            enabled: notificationcenter.morphActive && !notificationcenter.morphAnimating
            Anim { type: Anim.DefaultSpatial }
        }
    }

    property string activeDrawerName: ""
    property int drawerStateEpoch: 0

    // Resolution-independent 3-Tier Cooperative Spatial Layout Solver
    function computeDrawerLayout() {
        const W = Math.max(320, root.width > 0 ? root.width : 1920);
        const H = Math.max(240, root.height > 0 ? root.height : 1080);
        const gap = Math.max(36, Math.ceil((safeBorder.smoothing ?? 32) * 1.25));
        const baseCenterOffsetX = bar.isHorizontal ? 0 : ((bar.isRight ? 1 : -1) * (bar.implicitWidth - root.borderThickness) / 2);
        const pad2 = Tokens.padding.large * 2;

        function launcherWidthForAvail(availW) {
            const cols = Math.max(3, Math.min(5, Math.floor((availW - pad2 - 40) / 110)));
            return { cols: cols, w: cols * 110 + 40 + pad2 };
        }

        const dashW = Math.min(Math.max(480, W - 24), Math.max(854, dashboard.implicitWidth));
        const dashH = Math.min(Math.max(320, H - 24), Math.max(480, dashboard.implicitHeight));
        const launchW = Math.min(Math.max(370, W - 24), 550 + 40 + pad2);
        const launchMinW = 3 * 110 + 40 + pad2;
        const launchFullH = Math.min(Math.max(326, H - 24), 526 + pad2);
        const launchMinStackH = 2 * 120 + 46 + pad2;
        const wpDefaultW = Math.min(W - 32, 1030);
        const wpH = Math.max(260, wallpaperSelector.implicitHeight > 0 ? wallpaperSelector.implicitHeight : 360);

        const dashOpen = Boolean(root.visibilities.dashboard);
        const launchOpen = Boolean(root.visibilities.launcher);
        const wpOpen = Boolean(root.visibilities.wallpaperLauncher);
        const bottomOpen = launchOpen || wpOpen;
        const bottomPrefH = wpOpen ? wpH : launchFullH;

        function corridorForYBand(yTop, yBottom) {
            let left = 0;
            let right = W;
            const sidePanels = [
                { open: Boolean(root.visibilities.qspanel), item: qspanel },
                { open: Boolean(root.visibilities.notificationcenter), item: notificationcenter }
            ];
            for (let i = 0; i < sidePanels.length; i++) {
                const sp = sidePanels[i];
                if (!sp.open || !sp.item)
                    continue;
                const sy0 = sp.item.y;
                const sy1 = sp.item.y + sp.item.height;
                if (yTop < sy1 + gap && yBottom + gap > sy0) {
                    if (sp.item.slideFromLeft) {
                        left = Math.max(left, sp.item.width + gap);
                    } else {
                        right = Math.min(right, W - sp.item.width - gap);
                    }
                }
            }
            return { left: left, right: Math.max(left, right) };
        }

        function centerInCorridor(itemW, corr) {
            const availW = corr.right - corr.left;
            if (availW <= itemW)
                return corr.left;
            const preferredX = (W - itemW) / 2 + baseCenterOffsetX;
            return Math.max(corr.left, Math.min(corr.right - itemW, preferredX));
        }

        const dashEdge = root.edgeLayout.dashboardEdge;
        const dashHoriz = dashEdge === "left" || dashEdge === "right";
        const defaultDashY = Math.max(0, (H - dashH) / 2);
        const dCorr = corridorForYBand(dashEdge === "bottom" ? Math.max(0, H - dashH) : 0, dashEdge === "bottom" ? H : dashH);
        const bCorr = corridorForYBand(Math.max(0, H - bottomPrefH), H);

        let dashX = dashEdge === "left"
            ? 0
            : (dashEdge === "right" ? Math.max(0, W - dashW) : centerInCorridor(dashW, dCorr));
        let dashY = dashHoriz ? defaultDashY : (dashEdge === "bottom" ? Math.max(0, H - dashH) : 0);
        let wpMaxW = wpOpen ? Math.max(Math.min(W - 32, 520), Math.min(wpDefaultW, bCorr.right - bCorr.left)) : wpDefaultW;
        let effBottomW = wpOpen ? wpMaxW : launchW;
        let bottomMaxW = -1;
        let bottomMaxH = -1;

        if (launchOpen && !dashOpen && (bCorr.right - bCorr.left) < launchW && (bCorr.right - bCorr.left) >= launchMinW) {
            const fitSolo = launcherWidthForAvail(bCorr.right - bCorr.left);
            bottomMaxW = fitSolo.w;
            effBottomW = fitSolo.w;
        }
        let bottomX = centerInCorridor(effBottomW, bCorr);

        if (dashOpen && bottomOpen) {
            if (dashEdge !== "bottom" && dashH + gap + bottomPrefH <= H) {
                if (dashHoriz)
                    dashY = 0;
            } else if (dashEdge === "left") {
                const availLeft = Math.max(bCorr.left, dashW + gap);
                const availW = bCorr.right - availLeft;
                if (availW >= (wpOpen ? 520 : launchMinW)) {
                    dashY = 0;
                    if (wpOpen) {
                        wpMaxW = Math.min(wpDefaultW, availW);
                        effBottomW = wpMaxW;
                    } else {
                        const fit = launcherWidthForAvail(availW);
                        bottomMaxW = fit.w;
                        effBottomW = fit.w;
                    }
                    bottomX = availLeft + Math.max(0, (availW - effBottomW) / 2);
                } else if (launchOpen && (H - dashH - gap) >= launchMinStackH) {
                    dashY = 0;
                    bottomMaxH = Math.max(launchMinStackH, H - dashH - gap);
                    const bCorr2 = corridorForYBand(Math.max(0, H - bottomMaxH), H);
                    if ((bCorr2.right - bCorr2.left) < launchW && (bCorr2.right - bCorr2.left) >= launchMinW) {
                        const fit2 = launcherWidthForAvail(bCorr2.right - bCorr2.left);
                        bottomMaxW = fit2.w;
                        effBottomW = fit2.w;
                    }
                    bottomX = centerInCorridor(effBottomW, bCorr2);
                }
            } else if (dashEdge === "right") {
                const availRight = Math.min(bCorr.right, W - dashW - gap);
                const availW = availRight - bCorr.left;
                if (availW >= (wpOpen ? 520 : launchMinW)) {
                    dashY = 0;
                    if (wpOpen) {
                        wpMaxW = Math.min(wpDefaultW, availW);
                        effBottomW = wpMaxW;
                    } else {
                        const fit = launcherWidthForAvail(availW);
                        bottomMaxW = fit.w;
                        effBottomW = fit.w;
                    }
                    bottomX = bCorr.left + Math.max(0, (availW - effBottomW) / 2);
                } else if (launchOpen && (H - dashH - gap) >= launchMinStackH) {
                    dashY = 0;
                    bottomMaxH = Math.max(launchMinStackH, H - dashH - gap);
                    const bCorr2 = corridorForYBand(Math.max(0, H - bottomMaxH), H);
                    if ((bCorr2.right - bCorr2.left) < launchW && (bCorr2.right - bCorr2.left) >= launchMinW) {
                        const fit2 = launcherWidthForAvail(bCorr2.right - bCorr2.left);
                        bottomMaxW = fit2.w;
                        effBottomW = fit2.w;
                    }
                    bottomX = centerInCorridor(effBottomW, bCorr2);
                }
            } else if (dashEdge === "bottom") {
                const corrMinL = Math.max(dCorr.left, bCorr.left);
                const corrMaxR = Math.min(dCorr.right, bCorr.right);
                const minPairNeed = dashW + gap + (wpOpen ? 520 : launchMinW);
                if ((corrMaxR - corrMinL) >= minPairNeed) {
                    const remainW = corrMaxR - corrMinL - dashW - gap;
                    if (wpOpen) {
                        wpMaxW = Math.min(wpDefaultW, remainW);
                        effBottomW = wpMaxW;
                    } else {
                        const fit = launcherWidthForAvail(remainW);
                        bottomMaxW = fit.w;
                        effBottomW = fit.w;
                    }
                    const pairW = dashW + gap + effBottomW;
                    const startX = corrMinL + (corrMaxR - corrMinL - pairW) / 2;
                    dashX = Math.max(corrMinL, Math.min(corrMaxR - dashW, startX));
                    bottomX = Math.max(corrMinL, Math.min(corrMaxR - effBottomW, dashX + dashW + gap));
                }
            } else {
                const corrMinL = dCorr.left;
                const corrMaxR = bCorr.right;
                const minPairNeed = dashW + gap + (wpOpen ? 520 : launchMinW);
                if ((corrMaxR - corrMinL) >= minPairNeed && dCorr.left + dashW + gap <= bCorr.right - (wpOpen ? 520 : launchMinW)) {
                    const remainW = corrMaxR - corrMinL - dashW - gap;
                    if (wpOpen) {
                        wpMaxW = Math.min(wpDefaultW, remainW);
                        effBottomW = wpMaxW;
                    } else {
                        const fit = launcherWidthForAvail(remainW);
                        bottomMaxW = fit.w;
                        effBottomW = fit.w;
                    }
                    const pairW = dashW + gap + effBottomW;
                    const startX = corrMinL + (corrMaxR - corrMinL - pairW) / 2;
                    dashX = Math.max(dCorr.left, Math.min(dCorr.right - dashW, startX));
                    bottomX = Math.max(bCorr.left, Math.min(bCorr.right - effBottomW, dashX + dashW + gap));
                } else if (launchOpen && (H - dashH - gap) >= launchMinStackH) {
                    bottomMaxH = Math.max(launchMinStackH, H - dashH - gap);
                    const bCorr2 = corridorForYBand(Math.max(0, H - bottomMaxH), H);
                    if ((bCorr2.right - bCorr2.left) < launchW && (bCorr2.right - bCorr2.left) >= launchMinW) {
                        const fit2 = launcherWidthForAvail(bCorr2.right - bCorr2.left);
                        bottomMaxW = fit2.w;
                        effBottomW = fit2.w;
                    }
                    bottomX = centerInCorridor(effBottomW, bCorr2);
                }
            }
        }

        return {
            dashX: Math.round(dashX),
            dashY: Math.round(dashY),
            bottomX: Math.round(bottomX),
            bottomMaxH: bottomMaxH > 0 ? Math.round(bottomMaxH) : -1,
            bottomMaxW: bottomMaxW > 0 ? Math.round(bottomMaxW) : -1,
            wpMaxW: Math.round(wpMaxW)
        };
    }

    readonly property var solvedLayout: {
        const _ep = root.drawerStateEpoch;
        if (_ep < 0)
            return computeDrawerLayout();
        return computeDrawerLayout();
    }

    function getOpenDrawerRect(name, layout) {
        const L = layout ?? root.solvedLayout;
        if (name === "dashboard") {
            if (dashboard.morphActive) {
                const dw = dashboard.morphAnimating ? dashboard.morphTargetW : (dashboard.width > 0 ? dashboard.width : dashboard.morphTargetW);
                const dh = dashboard.morphAnimating ? dashboard.morphTargetH : (dashboard.height > 0 ? dashboard.height : dashboard.morphTargetH);
                const dx = dashboard.morphAnimating ? (dashboard.morphTargetX - root.x) : Math.max(8, Math.min(root.width - dw - 8, dashboard.morphX - root.x));
                const dy = dashboard.morphAnimating ? (dashboard.morphTargetY - root.y) : Math.max(8, Math.min(root.height - dh - 8, dashboard.morphY - root.y));
                return { x: dx, y: dy, w: dw, h: dh };
            }
            const dw = dashboard.implicitWidth > 0 ? dashboard.implicitWidth : dashboard.width;
            const dh = dashboard.implicitHeight > 0 ? dashboard.implicitHeight : dashboard.height;
            return {
                x: L.dashX,
                y: (dashboard.slideEdge === "left" || dashboard.slideEdge === "right")
                    ? L.dashY
                    : (dashboard.slideEdge === "bottom" ? Math.max(0, root.height - dh) : 0),
                w: dw,
                h: dh
            };
        }
        if (name === "launcher") {
            if (launcher.morphActive) {
                const lw = launcher.morphAnimating ? launcher.morphTargetW : (launcher.width > 0 ? launcher.width : launcher.morphTargetW);
                const lh = launcher.morphAnimating ? launcher.morphTargetH : (launcher.height > 0 ? launcher.height : launcher.morphTargetH);
                const lx = launcher.morphAnimating
                    ? (launcher.morphTargetX - root.x)
                    : Math.max(8, Math.min(root.width - lw - 8, launcher.morphX - root.x));
                const lyRaw = launcher.morphAnimating
                    ? (launcher.morphTargetY - root.y)
                    : (bar.isTop ? (launcher.morphY - root.y) : ((launcher.morphY + launcher.morphTargetH) - lh - root.y));
                const ly = launcher.morphAnimating ? lyRaw : Math.max(8, Math.min(root.height - lh - 8, lyRaw));
                return {
                    x: lx,
                    y: ly,
                    w: lw,
                    h: lh
                };
            }
            const rawLw = launcher.implicitWidth > 0 ? launcher.implicitWidth : launcher.width;
            const lw = (L.bottomMaxW > 0) ? Math.min(rawLw, L.bottomMaxW) : rawLw;
            const rawLh = launcher.implicitHeight > 0 ? launcher.implicitHeight : launcher.height;
            const lh = (L.bottomMaxH > 0) ? Math.min(rawLh, L.bottomMaxH) : rawLh;
            return { x: L.bottomX, y: Math.max(0, root.height - lh), w: lw, h: lh };
        }
        if (name === "wallpaperLauncher") {
            return { x: L.bottomX, y: Math.max(0, root.height - wallpaperSelector.height), w: L.wpMaxW, h: wallpaperSelector.height };
        }
        if (name === "qspanel") {
            if (qspanel.morphActive) {
                const qw = qspanel.morphAnimating ? qspanel.morphTargetW : (qspanel.width > 0 ? qspanel.width : qspanel.morphTargetW);
                const qh = qspanel.morphAnimating ? qspanel.morphTargetH : (qspanel.height > 0 ? qspanel.height : qspanel.morphTargetH);
                const qx = qspanel.morphAnimating ? (qspanel.morphTargetX - root.x) : Math.max(8, Math.min(root.width - qw - 8, qspanel.morphX - root.x));
                const qyRaw = qspanel.morphAnimating
                    ? (qspanel.morphTargetY - root.y)
                    : (bar.isTop ? (qspanel.morphY - root.y) : ((qspanel.morphY + qspanel.morphTargetH) - qh - root.y));
                const qy = qspanel.morphAnimating ? qyRaw : Math.max(8, Math.min(root.height - qh - 8, qyRaw));
                return { x: qx, y: qy, w: qw, h: qh };
            }
            const qx = qspanel.slideFromLeft ? 0 : Math.max(0, root.width - qspanel.width);
            return { x: qx, y: qspanel.y, w: qspanel.width, h: qspanel.height };
        }
        if (name === "notificationcenter") {
            if (notificationcenter.morphActive) {
                const nw = notificationcenter.morphAnimating ? notificationcenter.morphTargetW : (notificationcenter.width > 0 ? notificationcenter.width : notificationcenter.morphTargetW);
                const nh = notificationcenter.morphAnimating ? notificationcenter.morphTargetH : (notificationcenter.height > 0 ? notificationcenter.height : notificationcenter.morphTargetH);
                const nx = notificationcenter.morphAnimating ? (notificationcenter.morphTargetX - root.x) : Math.max(8, Math.min(root.width - nw - 8, notificationcenter.morphX - root.x));
                const nyRaw = notificationcenter.morphAnimating
                    ? (notificationcenter.morphTargetY - root.y)
                    : (bar.isTop ? (notificationcenter.morphY - root.y) : ((notificationcenter.morphY + notificationcenter.morphTargetH) - nh - root.y));
                const ny = notificationcenter.morphAnimating ? nyRaw : Math.max(8, Math.min(root.height - nh - 8, nyRaw));
                return { x: nx, y: ny, w: nw, h: nh };
            }
            const nx = notificationcenter.slideFromLeft ? 0 : Math.max(0, root.width - notificationcenter.width);
            const nh = Math.min(notificationcenter.maxH, notificationcenter.animatedHeight);
            const ny = root.qsOnTop ? (root.height - nh - (safeBorder.floating ? 1 : 0)) : (safeBorder.floating ? 1 : 0);
            return { x: nx, y: ny, w: notificationcenter.width, h: nh };
        }
        if (name === "powermenu") {
            return { x: 0, y: 0, w: root.width, h: root.height };
        }
        return null;
    }

    function drawersCollide(aName, bName, layout) {
        if (!aName || !bName || aName === bName)
            return false;
        if ((aName === "launcher" && bName === "wallpaperLauncher") || (aName === "wallpaperLauncher" && bName === "launcher"))
            return true;
        if ((aName === "qspanel" && bName === "notificationcenter") || (aName === "notificationcenter" && bName === "qspanel")) {
            if (!qspanel.isSeparateMode)
                return true;
        }
        if (aName === "powermenu" || bName === "powermenu")
            return true;
        const a = getOpenDrawerRect(aName, layout);
        const b = getOpenDrawerRect(bName, layout);
        if (!a || !b || a.w <= 0 || a.h <= 0 || b.w <= 0 || b.h <= 0)
            return false;
        const pad = 0;
        return a.x < b.x + b.w + pad && a.x + a.w + pad > b.x
            && a.y < b.y + b.h + pad && a.y + a.h + pad > b.y;
    }

    function handleDrawerOpened(openedName) {
        root.activeDrawerName = openedName;
        const layout = root.computeDrawerLayout();
        const candidates = ["dashboard", "launcher", "wallpaperLauncher", "qspanel", "notificationcenter", "powermenu"];
        for (let i = 0; i < candidates.length; i++) {
            const other = candidates[i];
            if (other !== openedName && root.visibilities[other] && root.drawersCollide(openedName, other, layout)) {
                root.visibilities[other] = false;
            }
        }
    }

    function handleDrawerClosed(closedName) {
        if (root.activeDrawerName !== closedName)
            return;
        const order = ["powermenu", "qspanel", "notificationcenter", "launcher", "wallpaperLauncher", "dashboard"];
        for (let i = 0; i < order.length; i++) {
            if (order[i] !== closedName && root.visibilities[order[i]]) {
                root.activeDrawerName = order[i];
                return;
            }
        }
        root.activeDrawerName = "";
    }

    function isSuppressedByCollision(drawerName) {
        const _ep = root.drawerStateEpoch;
        if (_ep < 0)
            return false;
        return Boolean(!root.visibilities[drawerName]
            && root.activeDrawerName !== ""
            && root.activeDrawerName !== drawerName
            && root.visibilities[root.activeDrawerName]
            && root.drawersCollide(drawerName, root.activeDrawerName));
    }

    Connections {
        target: root.visibilities
        function onDashboardChanged() {
            root.drawerStateEpoch += 1;
            if (root.visibilities.dashboard)
                root.handleDrawerOpened("dashboard");
            else
                root.handleDrawerClosed("dashboard");
        }
        function onLauncherChanged() {
            root.drawerStateEpoch += 1;
            if (root.visibilities.launcher)
                root.handleDrawerOpened("launcher");
            else
                root.handleDrawerClosed("launcher");
        }
        function onWallpaperLauncherChanged() {
            root.drawerStateEpoch += 1;
            if (root.visibilities.wallpaperLauncher)
                root.handleDrawerOpened("wallpaperLauncher");
            else
                root.handleDrawerClosed("wallpaperLauncher");
        }
        function onQspanelChanged() {
            root.drawerStateEpoch += 1;
            if (root.visibilities.qspanel) {
                if (root.audioBrightnessMorph && (root.audioBrightnessMorph.active || root.audioBrightnessMorph.morphAnimating))
                    root.audioBrightnessMorph.collapse();
                root.handleDrawerOpened("qspanel");
            } else {
                root.handleDrawerClosed("qspanel");
            }
        }
        function onNotificationcenterChanged() {
            root.drawerStateEpoch += 1;
            if (root.visibilities.notificationcenter)
                root.handleDrawerOpened("notificationcenter");
            else
                root.handleDrawerClosed("notificationcenter");
        }
        function onPowermenuChanged() {
            root.drawerStateEpoch += 1;
            if (root.visibilities.powermenu)
                root.handleDrawerOpened("powermenu");
            else
                root.handleDrawerClosed("powermenu");
        }
    }

    Connections {
        target: GlobalConfig.qspanel
        function onPanelModeChanged() {
            if (GlobalConfig.qspanel.panelMode !== "separate" && root.visibilities.notificationcenter) {
                root.visibilities.notificationcenter = false;
            }
        }
    }

    Toasts.Toasts {
        id: toasts
        active: !SetupFactory.active

        // Float above secondary panel / screen bottom in bottom-center
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: (root.secondaryIsBottom && root.secondaryPanelEnabled && root.secondaryPanelVisible) ? secondaryPanel.top : parent.bottom
        anchors.bottomMargin: Tokens.padding.large + ((root.secondaryIsBottom && root.secondaryPanelEnabled && root.secondaryPanelVisible) ? 12 : 24)
        z: 35
    }

    Item {
        id: secondaryPanel

        readonly property real safeParentWidth: parent ? (parent.width > 100 ? parent.width : (root.screen?.width ?? 1920)) : 1920
        readonly property real safeParentHeight: parent ? (parent.height > 100 ? parent.height : (root.screen?.height ?? 1080)) : 1080
        readonly property real safeGap: safeBorder.floating ? safeBorder.gap : 0
        readonly property real padLeft: bar.position === "left" ? 0 : (root.borderThickness + safeGap)
        readonly property real padRight: bar.isRight ? 0 : (root.borderThickness + safeGap)
        readonly property real padTop: bar.isTop ? 0 : (root.borderThickness + safeGap)
        readonly property real padBottom: bar.isBottom ? 0 : (root.borderThickness + safeGap)

        width: root.secondaryIsVertical ? 80 : (safeParentWidth + padLeft + padRight)
        height: root.secondaryIsVertical ? (safeParentHeight + padTop + padBottom) : 80
        visible: root.secondaryPanelEnabled
        // Always sit above sliding drawer items (z: 10..20)
        z: 35

        // Slide relative to docked edge via unified 4-edge slideProgress so all edges get identical overshoot bounce
        opacity: root.secondaryPanelVisible ? 1 : 0
        x: root.secondaryIsLeft
            ? -root.leftMargin
            : (root.secondaryIsRight ? (safeParentWidth + root.rightMargin - width) : -padLeft)
        y: root.secondaryIsTop
            ? -root.topMargin
            : (root.secondaryIsBottom ? (safeParentHeight + root.bottomMargin - height) : -padTop)

        property real slideProgress: root.secondaryPanelVisible ? 0 : 1
        Behavior on slideProgress {
            enabled: parent ? (parent.width > 100 && parent.height > 100) : false
            Anim {
                type: Anim.FastSpatial
                duration: Tokens.anim.durations.expressiveDefaultSpatial
            }
        }
        readonly property real slideOffsetX: root.secondaryIsLeft
            ? (-width * slideProgress)
            : (root.secondaryIsRight ? (width * slideProgress) : 0)
        readonly property real slideOffsetY: root.secondaryIsTop
            ? (-height * slideProgress)
            : (root.secondaryIsBottom ? (height * slideProgress) : 0)

        property real unlockSlideX: 0
        property real unlockSlideY: 0
        transform: Translate {
            x: secondaryPanel.slideOffsetX + secondaryPanel.unlockSlideX
            y: secondaryPanel.slideOffsetY + secondaryPanel.unlockSlideY
        }

        ParallelAnimation {
            id: unlockDockAnim
            NumberAnimation {
                target: secondaryPanel
                property: "unlockSlideX"
                to: 0
                duration: 520
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1, 1]
            }
            NumberAnimation {
                target: secondaryPanel
                property: "unlockSlideY"
                to: 0
                duration: 520
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1, 1]
            }
        }

        Timer {
            id: unlockDockDelay
            interval: (LockState.lastUnlockedStyle === "unified-dock" || LockState.lastUnlockedStyle === "command-bar") ? 0 : 30
            onTriggered: unlockDockAnim.restart()
        }

        Connections {
            target: LockState
            function onLockedChanged() {
                if (LockState.locked) {
                    unlockDockDelay.stop();
                    unlockDockAnim.stop();
                    secondaryPanel.unlockSlideX = root.secondaryIsLeft ? -24 : (root.secondaryIsRight ? 24 : 0);
                    secondaryPanel.unlockSlideY = root.secondaryIsTop ? -24 : (root.secondaryIsBottom ? 24 : 0);
                }
            }
            function onDesktopReveal(style, originNorm) {
                if (root.secondaryPanelEnabled && root.secondaryPanelVisible) {
                    unlockDockAnim.stop();
                    secondaryPanel.unlockSlideX = root.secondaryIsLeft ? -24 : (root.secondaryIsRight ? 24 : 0);
                    secondaryPanel.unlockSlideY = root.secondaryIsTop ? -24 : (root.secondaryIsBottom ? 24 : 0);
                    unlockDockDelay.interval = (style === "unified-dock" || style === "command-bar") ? 0 : 30;
                    unlockDockDelay.restart();
                } else {
                    secondaryPanel.unlockSlideX = 0;
                    secondaryPanel.unlockSlideY = 0;
                }
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 300
                easing.type: Easing.OutCubic
            }
        }

        // Clean premium glassmorphic overlay for the full-width panel background
        StyledRect {
            anchors.fill: parent
            color: "transparent"

            // Dismiss open drawers when clicking empty space in the secondary panel
            MouseArea {
                anchors.fill: parent
                property bool pressOwned: false
                function isPassthroughCorner(mx, my) {
                    const inter = root.parent;
                    if (!inter)
                        return false;
                    const p = mapToItem(inter, mx, my);
                    return inter.inTopRightCorner(p.x, p.y)
                        || inter.inBottomRightCorner(p.x, p.y)
                        || inter.inBottomLeftCorner(p.x, p.y);
                }
                onPressed: mouse => {
                    if (isPassthroughCorner(mouse.x, mouse.y)) {
                        pressOwned = false;
                        mouse.accepted = false;
                        return;
                    }
                    pressOwned = true;
                }
                onClicked: mouse => {
                    if (!pressOwned || isPassthroughCorner(mouse.x, mouse.y)) {
                        pressOwned = false;
                        mouse.accepted = false;
                        return;
                    }
                    pressOwned = false;
                    if (root.overflowFlyoutVisible) {
                        root.overflowFlyoutVisible = false;
                        return;
                    }
                    if (root.contextMenuVisible) {
                        root.hideContextMenu();
                        return;
                    }
                    if (root.visibilities.launcher) {
                        root.visibilities.launcher = false;
                        return;
                    }
                    if (root.visibilities.qspanel) {
                        if (qspanel && qspanel.props && qspanel.props.expansionActive !== "") {
                            qspanel.props.expansionActive = "";
                            return;
                        }
                        root.visibilities.qspanel = false;
                    }
                    if (root.visibilities.notificationcenter) {
                        root.visibilities.notificationcenter = false;
                    }
                    if (root.visibilities.dashboard) {
                        root.visibilities.dashboard = false;
                    }
                }
            }

            // Pill layout container — adapts automatically to horizontal & vertical secondary bar edges
            Rectangle {
                id: dockContainer
                anchors.centerIn: parent
                width: root.secondaryIsVertical ? Math.round(layout.itemSize + 18) : (layout.width + 20)
                height: root.secondaryIsVertical ? (layout.height + 20) : Math.round(layout.itemSize + 18)
                radius: Math.round((root.secondaryIsVertical ? width : height) * (20 / 70))
                visible: (pinnedModel.count > 0 || unpinnedModel.count > 0) && (root.secondaryIsVertical ? layout.height : layout.width) > 20
                opacity: visible ? 1 : 0
                Behavior on opacity {
                    enabled: dockContainer.dockReady
                    NumberAnimation { duration: 120 }
                }

                property bool dockReady: false
                function checkReady() {
                    if (!dockReady && (pinnedModel.count > 0 || unpinnedModel.count > 0) && layout.dockMetrics.totalWidth > 0) {
                        Qt.callLater(() => {
                            dockReady = true;
                        });
                    }
                }

                readonly property bool showBg: root.secondaryPanelDockBg
                color: showBg ? Colours.tileGlassStrong : "transparent"
                border.color: showBg ? Colours.tileShine : "transparent"
                border.width: showBg ? 1 : 0

                Behavior on color {
                    enabled: dockContainer.dockReady
                    CAnim {}
                }
                Behavior on border.color {
                    enabled: dockContainer.dockReady
                    CAnim {}
                }
                Behavior on width {
                    enabled: dockContainer.dockReady
                    SpringAnimation { spring: 7.5; damping: 0.75; mass: 1.0; epsilon: 0.005 }
                }
                Behavior on height {
                    enabled: dockContainer.dockReady
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }
                Behavior on radius {
                    enabled: dockContainer.dockReady
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: parent.radius - 1
                    color: "transparent"
                    border.color: dockContainer.showBg ? Colours.tileShineSoft : "transparent"
                    border.width: dockContainer.showBg ? 1 : 0
                    visible: dockContainer.showBg
                    antialiasing: true
                    smooth: true
                    Behavior on border.color {
                        enabled: dockContainer.dockReady
                        CAnim {}
                    }
                }

                // Manual positioning container for drag-and-drop with Auto-Shrink & Overflow
                Item {
                    id: layout
                    x: Math.round((dockContainer.width - width) * 0.5)
                    y: Math.round((dockContainer.height - height) * 0.5)

                    readonly property real maxAvailableWidth: Math.max(280,
                        (root.secondaryIsVertical
                            ? (root.height > 0 ? root.height : (root.screen ? root.screen.height : 1080))
                            : (root.width > 0 ? root.width : (root.screen ? root.screen.width : 1920))) - 160)

                    readonly property var dockMetrics: {
                        const defaultSize = 52;
                        const defaultSpacing = 12;
                        const minSize = 36;
                        const shrinkSpacing = 8;
                        const maxW = layout.maxAvailableWidth;

                        const removingOffset = (pinnedState.isRemoving && pinnedState.removingIndex >= 0 && pinnedState.removingIndex < pinnedModel.count) ? 1 : 0;
                        const pCount = Math.max(0, pinnedModel.count - removingOffset);
                        const uCount = unpinnedModel.count;
                        const total = pCount + uCount;
                        const hasSep = (pCount > 0 && uCount > 0);

                        if (total <= 0) {
                            return {
                                itemSize: defaultSize,
                                itemSpacing: defaultSpacing,
                                slotStep: defaultSize + defaultSpacing,
                                pinnedCount: 0,
                                unpinnedCount: 0,
                                visiblePinnedCount: 0,
                                visibleCount: 0,
                                hasSeparator: false,
                                separatorWidth: 0,
                                pinnedSectionWidth: 0,
                                hasOverflow: false,
                                overflowCount: 0,
                                totalWidth: 0
                            };
                        }

                        // 1. Check if standard size fits (all pinned + separator + all unpinned)
                        const sepW_std = hasSep ? (defaultSpacing * 2 + 1) : 0;
                        const pinnedW_std = pCount > 0 ? (pCount * defaultSize + (pCount - 1) * defaultSpacing) : 0;
                        const unpinnedW_std = uCount > 0 ? (uCount * defaultSize + (uCount - 1) * defaultSpacing) : 0;
                        const stdWidth = pinnedW_std + (hasSep ? sepW_std : 0) + unpinnedW_std;

                        if (stdWidth <= maxW) {
                            return {
                                itemSize: defaultSize,
                                itemSpacing: defaultSpacing,
                                slotStep: defaultSize + defaultSpacing,
                                pinnedCount: pCount,
                                unpinnedCount: uCount,
                                visiblePinnedCount: pCount,
                                visibleCount: pCount,
                                hasSeparator: hasSep,
                                separatorWidth: sepW_std,
                                pinnedSectionWidth: pinnedW_std,
                                hasOverflow: false,
                                overflowCount: 0,
                                totalWidth: stdWidth
                            };
                        }

                        // 2. Try auto-shrinking down to minSize
                        const sepW_shrink = hasSep ? (shrinkSpacing * 2 + 1) : 0;
                        const numGaps = (pCount > 0 ? (pCount - 1) : 0) + (uCount > 0 ? (uCount - 1) : 0);
                        const candidateSize = (maxW - (hasSep ? sepW_shrink : 0) - numGaps * shrinkSpacing) / total;

                        if (candidateSize >= minSize) {
                            const sz = Math.max(minSize, Math.min(defaultSize, Math.floor(candidateSize)));
                            const sp = shrinkSpacing;
                            const sepW = hasSep ? (sp * 2 + 1) : 0;
                            const pinnedW = pCount > 0 ? (pCount * sz + (pCount - 1) * sp) : 0;
                            const unpinnedW = uCount > 0 ? (uCount * sz + (uCount - 1) * sp) : 0;
                            const w = pinnedW + (hasSep ? sepW : 0) + unpinnedW;
                            return {
                                itemSize: sz,
                                itemSpacing: sp,
                                slotStep: sz + sp,
                                pinnedCount: pCount,
                                unpinnedCount: uCount,
                                visiblePinnedCount: pCount,
                                visibleCount: pCount,
                                hasSeparator: hasSep,
                                separatorWidth: sepW,
                                pinnedSectionWidth: pinnedW,
                                hasOverflow: false,
                                overflowCount: 0,
                                totalWidth: w
                            };
                        }

                        // 3. Overflow mode (pinned apps overflow into +N button, unpinned running apps remain visible)
                        const sz = minSize;
                        const sp = shrinkSpacing;
                        const step = sz + sp;
                        const sepW = hasSep ? (sp * 2 + 1) : 0;
                        const unpinnedW = uCount > 0 ? (uCount * sz + (uCount - 1) * sp) : 0;
                        const availableForPinned = maxW - (hasSep ? sepW : 0) - unpinnedW;
                        const maxVisiblePinned = Math.max(1, Math.min(pCount - 1, Math.floor((availableForPinned - sz) / step)));
                        const overflowCount = Math.max(0, pCount - maxVisiblePinned);
                        const hasOverflow = overflowCount > 0;
                        const visiblePinnedCount = hasOverflow ? maxVisiblePinned : pCount;
                        const pinnedSectionWidth = hasOverflow
                            ? (visiblePinnedCount * step + sz)
                            : (pCount > 0 ? (pCount * sz + (pCount - 1) * sp) : 0);
                        const totalW = pinnedSectionWidth + (hasSep ? sepW : 0) + unpinnedW;

                        return {
                            itemSize: sz,
                            itemSpacing: sp,
                            slotStep: step,
                            pinnedCount: pCount,
                            unpinnedCount: uCount,
                            visiblePinnedCount: visiblePinnedCount,
                            visibleCount: visiblePinnedCount,
                            hasSeparator: hasSep,
                            separatorWidth: sepW,
                            pinnedSectionWidth: pinnedSectionWidth,
                            hasOverflow: hasOverflow,
                            overflowCount: overflowCount,
                            totalWidth: totalW
                        };
                    }

                    readonly property real itemSize: dockMetrics.itemSize
                    readonly property real itemSpacing: dockMetrics.itemSpacing
                    readonly property real slotStep: dockMetrics.slotStep
                    readonly property int visiblePinnedCount: dockMetrics.visiblePinnedCount
                    readonly property int visibleCount: dockMetrics.visibleCount
                    readonly property bool hasOverflow: dockMetrics.hasOverflow
                    readonly property int overflowCount: dockMetrics.overflowCount

                    width: root.secondaryIsVertical ? layout.itemSize : dockMetrics.totalWidth
                    height: root.secondaryIsVertical ? dockMetrics.totalWidth : layout.itemSize

                    ListModel {
                        id: pinnedModel
                        onCountChanged: dockContainer.checkReady()
                    }
                    ListModel {
                        id: unpinnedModel
                        onCountChanged: dockContainer.checkReady()
                    }

                    Connections {
                        target: root.visibilities
                        function onPinnedAppsChanged() {
                            if (!pinnedState.isDragging && !pinnedState.isLandingNow)
                                pinnedState.syncModel(root.visibilities.pinnedApps || []);
                            unpinnedState.syncUnpinned();
                        }
                    }

                    Connections {
                        target: Hypr
                        function onToplevelUpdateCounterChanged() {
                            unpinnedState.syncUnpinned();
                        }
                    }

                    Connections {
                        target: Hypr.toplevels
                        function onValuesChanged() {
                            unpinnedState.syncUnpinned();
                        }
                    }

                    Timer {
                        id: startupSyncTimer
                        interval: 150
                        repeat: true
                        running: true
                        property int attempts: 0
                        onTriggered: {
                            attempts++;
                            unpinnedState.syncUnpinned();
                            Hypr.toplevelUpdateCounter++;
                            if ((Hypr.toplevels?.values?.length ?? 0) > 0 || attempts >= 8) {
                                running = false;
                            }
                        }
                    }

                    Component.onCompleted: {
                        pinnedState.syncModel(root.visibilities.pinnedApps || []);
                        unpinnedState.syncUnpinned();
                    }

                    Timer {
                        id: clearPinnedHoverTimer
                        interval: 75
                        onTriggered: pinnedState.hoveredAppIcon = null
                    }

                    QtObject {
                        id: pinnedState
                        property string draggedAppId: ""
                        property int draggedOriginalIndex: -1
                        property bool draggedFromOverflow: false
                        property string dragIconSource: ""
                        property Item hoveredAppIcon: null
                        property int hoverTargetSlot: -1
                        property real dragStartX: 0
                        property real dragStartY: 0
                        property real dragRootX: 0
                        property real dragRootY: 0
                        property bool isDragging: false
                        property bool isLandingNow: false
                        property string landingAppId: ""
                        readonly property real dragThreshold: 10

                        // Removal animation state
                        property string removingAppId: ""
                        property int removingIndex: -1
                        property bool removingIsExternal: false
                        readonly property bool isRemoving: removingAppId !== "" && removingIndex >= 0

                        function syncModel(apps) {
                            if (!isRemoving && !isDragging && !isLandingNow && pinnedModel.count > 0 && apps.length === pinnedModel.count - 1) {
                                let removedId = "";
                                for (let i = 0; i < pinnedModel.count; i++) {
                                    const id = pinnedModel.get(i).appId;
                                    if (apps.indexOf(id) === -1) {
                                        removedId = id;
                                        break;
                                    }
                                }
                                if (removedId !== "") {
                                    unpinApp(removedId, true);
                                    return;
                                }
                            }
                            if (isRemoving) {
                                commitRemoval();
                            }
                            while (pinnedModel.count > apps.length)
                                pinnedModel.remove(pinnedModel.count - 1);
                            for (let i = 0; i < apps.length; i++) {
                                if (i < pinnedModel.count) {
                                    if (pinnedModel.get(i).appId !== apps[i])
                                        pinnedModel.set(i, { "appId": apps[i] });
                                } else {
                                    pinnedModel.append({ "appId": apps[i] });
                                }
                            }
                        }
                        function unpinApp(appId, isExternal) {
                            if (isDragging) cancelDrag();
                            if (isRemoving) commitRemoval();

                            let idx = -1;
                            for (let i = 0; i < pinnedModel.count; i++) {
                                if (pinnedModel.get(i).appId === appId) {
                                    idx = i;
                                    break;
                                }
                            }
                            if (idx === -1) {
                                for (let i = 0; i < pinnedModel.count; i++) {
                                    const pId = pinnedModel.get(i).appId;
                                    if (root.isAppPinned(pId, { class: appId })) {
                                        idx = i;
                                        appId = pId;
                                        break;
                                    }
                                }
                            }
                            if (idx === -1) return;

                            if (hoveredAppIcon && hoveredAppIcon.appId === appId) {
                                hoveredAppIcon = null;
                            }

                            removingAppId = appId;
                            removingIndex = idx;
                            removingIsExternal = !!isExternal;
                            removeEndTimer.restart();
                        }
                        function commitRemoval() {
                            if (!isRemoving) return;
                            const idx = removingIndex;
                            const appId = removingAppId;
                            const isExt = removingIsExternal;

                            removingAppId = "";
                            removingIndex = -1;
                            removingIsExternal = false;

                            if (idx >= 0 && idx < pinnedModel.count && pinnedModel.get(idx).appId === appId) {
                                pinnedModel.remove(idx);
                            }

                            if (!isExt) {
                                const pinned = [];
                                for (let i = 0; i < pinnedModel.count; i++) {
                                    pinned.push(pinnedModel.get(i).appId);
                                }
                                root.visibilities.pinnedApps = pinned;
                            }
                        }
                        function startDrag(appId, index, startX, startY, rootX = 0, rootY = 0, iconSource = "") {
                            if (isRemoving) commitRemoval();
                            draggedAppId = appId;
                            draggedOriginalIndex = index;
                            draggedFromOverflow = (index >= layout.dockMetrics.visiblePinnedCount);
                            dragIconSource = iconSource;
                            dragStartX = startX;
                            dragStartY = startY;
                            dragRootX = rootX || startX;
                            dragRootY = rootY || startY;
                            hoverTargetSlot = draggedFromOverflow ? 0 : index;
                            isDragging = false;
                        }
                        function updateDrag(mouseX, mouseY, rootX = 0, rootY = 0) {
                            if (!isDragging) {
                                const dx = mouseX - dragStartX, dy = mouseY - dragStartY;
                                if (Math.sqrt(dx*dx + dy*dy) > dragThreshold) isDragging = true;
                            }
                            if (isDragging) {
                                if (rootX !== 0 || rootY !== 0) {
                                    dragRootX = rootX;
                                    dragRootY = rootY;
                                }
                                const dragCoord = root.secondaryIsVertical ? mouseY : mouseX;
                                hoverTargetSlot = Math.max(0, Math.min(layout.dockMetrics.visiblePinnedCount - 1, Math.round(dragCoord / layout.slotStep)));
                            }
                        }
                        function endDrag() {
                            if (isDragging && draggedOriginalIndex !== hoverTargetSlot) {
                                const from = draggedOriginalIndex, to = hoverTargetSlot, appId = draggedAppId;
                                isDragging = false;
                                draggedFromOverflow = false;
                                dragIconSource = "";
                                isLandingNow = true;
                                landingAppId = appId;
                                pinnedModel.move(from, to, 1);
                                const newOrder = [];
                                for (let i = 0; i < pinnedModel.count; i++) newOrder.push(pinnedModel.get(i).appId);
                                root.visibilities.pinnedApps = newOrder;
                                draggedAppId = "";
                                draggedOriginalIndex = -1;
                                hoverTargetSlot = -1;
                                landingEndTimer.restart();
                            } else {
                                draggedAppId = "";
                                draggedOriginalIndex = -1;
                                hoverTargetSlot = -1;
                                draggedFromOverflow = false;
                                dragIconSource = "";
                                isDragging = false;
                                isLandingNow = false;
                            }
                        }
                        function cancelDrag() {
                            draggedAppId = "";
                            draggedOriginalIndex = -1;
                            hoverTargetSlot = -1;
                            draggedFromOverflow = false;
                            dragIconSource = "";
                            isDragging = false;
                        }
                        function getTargetX(currentIndex) {
                            const step = layout.slotStep;
                            if (isDragging) {
                                if (currentIndex === draggedOriginalIndex) return hoverTargetSlot * step;
                                if (draggedOriginalIndex < hoverTargetSlot) {
                                    if (currentIndex > draggedOriginalIndex && currentIndex <= hoverTargetSlot)
                                        return (currentIndex - 1) * step;
                                } else {
                                    if (currentIndex < draggedOriginalIndex && currentIndex >= hoverTargetSlot)
                                        return (currentIndex + 1) * step;
                                }
                            }
                            if (isRemoving) {
                                if (currentIndex === removingIndex) return currentIndex * step;
                                if (currentIndex > removingIndex) return (currentIndex - 1) * step;
                            }
                            return currentIndex * step;
                        }

                        function pinApp(appId) {
                            if (!appId) return;
                            const current = [...(root.visibilities.pinnedApps || [])];
                            if (current.indexOf(appId) === -1) {
                                current.push(appId);
                                root.visibilities.pinnedApps = current;
                            }
                        }
                    }

                    QtObject {
                        id: unpinnedState

                        function isPinned(appClass, ipc) {
                            return root.isAppPinned(appClass, ipc);
                        }

                        function syncUnpinned() {
                            const toplevels = Hypr.toplevels?.values ?? [];
                            const seen = new Set();
                            const unpinnedList = [];

                            for (let i = 0; i < toplevels.length; i++) {
                                const t = toplevels[i];
                                const ipc = t.lastIpcObject;
                                if (!ipc || !ipc.class || ipc.class === "") continue;

                                const appClass = ipc.class;
                                if (appClass.startsWith("olvex") || appClass.startsWith("quickshell")) continue;

                                if (root.isAppPinned(appClass, ipc)) continue;

                                if (seen.has(appClass)) continue;
                                seen.add(appClass);

                                unpinnedList.push(appClass);
                            }

                            for (let i = unpinnedModel.count - 1; i >= 0; i--) {
                                const existingId = unpinnedModel.get(i).appId;
                                if (unpinnedList.indexOf(existingId) === -1) {
                                    unpinnedModel.remove(i);
                                }
                            }

                            for (let j = 0; j < unpinnedList.length; j++) {
                                const id = unpinnedList[j];
                                let found = false;
                                for (let i = 0; i < unpinnedModel.count; i++) {
                                    if (unpinnedModel.get(i).appId === id) {
                                        found = true;
                                        break;
                                    }
                                }
                                if (!found) {
                                    unpinnedModel.append({ "appId": id });
                                }
                            }
                        }
                    }

                    Timer {
                        id: removeEndTimer
                        interval: 280
                        onTriggered: pinnedState.commitRemoval()
                    }

                    Timer {
                        id: landingEndTimer
                        interval: 450
                        onTriggered: { pinnedState.isLandingNow = false; pinnedState.landingAppId = ""; }
                    }

                    Connections {
                        target: root.visibilities
                        function onPinnedAppsLandingAppIdChanged() {
                            const appId = root.visibilities.pinnedAppsLandingAppId;
                            if (appId && appId !== "") {
                                pinnedState.isLandingNow = true;
                                pinnedState.landingAppId = appId;
                                root.visibilities.pinnedAppsLandingAppId = "";
                            }
                        }
                    }

                    Rectangle {
                        id: pinnedHoverHighlight
                        visible: pinnedState.hoveredAppIcon !== null && !(pinnedState.isRemoving && pinnedState.hoveredAppIcon && pinnedState.hoveredAppIcon.appId === pinnedState.removingAppId)
                        opacity: visible ? 1 : 0
                        color: Colours.layer(Colours.palette.m3surfaceVariant, 0.8)
                        border.color: "transparent"
                        border.width: 0
                        width: layout.itemSize
                        height: layout.itemSize
                        radius: Math.round(layout.itemSize * (12 / 52))
                        x: pinnedState.hoveredAppIcon ? pinnedState.hoveredAppIcon.x : x
                        y: pinnedState.hoveredAppIcon ? (pinnedState.hoveredAppIcon.y + (pinnedState.hoveredAppIcon.height - height) / 2) : y
                        Behavior on x { enabled: pinnedHoverHighlight.opacity > 0 && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0; SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 } }
                        Behavior on y { enabled: pinnedHoverHighlight.opacity > 0 && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0; SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 } }
                        Behavior on width { enabled: (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0; SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 } }
                        Behavior on height { enabled: (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0; SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 } }
                        Behavior on opacity { enabled: (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0; NumberAnimation { duration: 150 } }
                    }

                    // Slot drop target highlight on dock during drag
                    Rectangle {
                        id: slotDropHighlight
                        visible: pinnedState.isDragging && pinnedState.hoverTargetSlot >= 0
                        opacity: visible ? 1 : 0
                        width: layout.itemSize
                        height: layout.itemSize
                        radius: Math.round(layout.itemSize * (12 / 52))
                        color: Colours.layer(Colours.palette.m3primary, 0.18)
                        border.color: Colours.palette.m3primary
                        border.width: 1.5
                        x: root.secondaryIsVertical ? (layout.width - width) / 2 : pinnedState.hoverTargetSlot * layout.slotStep
                        y: root.secondaryIsVertical ? pinnedState.hoverTargetSlot * layout.slotStep : (layout.height - height) / 2
                        z: 2

                        Behavior on x { enabled: !root.secondaryIsVertical; SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 } }
                        Behavior on y { enabled: root.secondaryIsVertical; SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 } }
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }

                    Repeater {
                        model: pinnedModel

                        Item {
                            id: appWrapper
                            required property var model
                            required property int index

                            readonly property string appId: model.appId
                            readonly property bool isBeingRemoved: pinnedState.isRemoving && pinnedState.removingAppId === appId
                            property string cachedIcon: ""
                            property var entry: {
                                const apps = DesktopEntries.applications.values;
                                return root.getCachedEntry(appId);
                            }

                            function updateCachedIcon() {
                                let newIcon = "";
                                if (entry && entry.icon) {
                                    newIcon = Icons.resolveIcon(entry.icon, "application-x-executable");
                                } else if (appId) {
                                    newIcon = Icons.getAppIcon(appId, "application-x-executable");
                                } else {
                                    newIcon = "application-x-executable";
                                }
                                cachedIcon = "";
                                Qt.callLater(() => {
                                    cachedIcon = newIcon;
                                });
                            }

                            onEntryChanged: updateCachedIcon()
                            onAppIdChanged: updateCachedIcon()

                            Connections {
                                target: Icons
                                function onIconThemeChanged() { appWrapper.updateCachedIcon(); }
                            }

                            visible: (index < layout.visibleCount) || isBeingRemoved
                            width: layout.itemSize
                            height: layout.itemSize
                            opacity: isBeingRemoved ? 0.0 : 1.0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 180
                                    easing.type: Easing.OutCubic
                                }
                            }

                            property int runningInstances: root.getRunningCount(appId)

                            function normalizeAddress(addr) {
                                if (!addr) return "";
                                const str = String(addr);
                                return str.startsWith("0x") ? str : "0x" + str;
                            }

                            function updateRunningCount() {
                                runningInstances = root.getRunningCount(appId);
                            }

                            Connections {
                                target: Hypr
                                function onToplevelUpdateCounterChanged() { appWrapper.updateRunningCount(); }
                            }

                            Component.onCompleted: {
                                updateCachedIcon();
                                updateRunningCount();
                            }

                            Connections {
                                target: pinnedState
                                function onLandingAppIdChanged() {
                                    if (pinnedState.landingAppId === appId) landingAnim.start();
                                }
                            }

                            x: root.secondaryIsVertical
                                ? ((pinnedState.draggedAppId === appId && pinnedState.isDragging)
                                    ? (root.secondaryIsLeft ? 12 : -12)
                                    : (isBeingRemoved ? ((layout.width - width) / 2 + (root.secondaryIsLeft ? 10 : -10)) : (layout.width - width) / 2))
                                : pinnedState.getTargetX(index)
                            y: root.secondaryIsVertical
                                ? pinnedState.getTargetX(index)
                                : ((pinnedState.draggedAppId === appId && pinnedState.isDragging)
                                    ? (root.secondaryIsTop ? 12 : -12)
                                    : (isBeingRemoved ? ((layout.height - height) / 2 + (root.secondaryIsTop ? 10 : -10)) : (layout.height - height) / 2))
                            z: (pinnedState.draggedAppId === appId) ? 100 : (isBeingRemoved ? 50 : 0)

                            Behavior on x { SpringAnimation { spring: 6.5; damping: 0.75; mass: 1.0; epsilon: 0.005 } }
                            Behavior on y { SpringAnimation { spring: 7.0; damping: 0.68; mass: 1.0; epsilon: 0.005 } }

                            Rectangle {
                                id: iconBg
                                objectName: "iconBg"
                                anchors.centerIn: parent
                                width: layout.itemSize
                                height: layout.itemSize
                                radius: Math.round(layout.itemSize * (12 / 52))
                                smooth: false
                                antialiasing: true

                                color: "transparent"
                                border.color: "transparent"
                                border.width: 1

                                scale: isBeingRemoved ? 0.0
                                    : ((pinnedState.isLandingNow && pinnedState.landingAppId === appId) ? 1.0
                                    : ((pinnedState.draggedAppId === appId && pinnedState.isDragging) ? 1.25
                                    : (dragArea.containsMouse && !pinnedState.isDragging ? 1.1 : 1.0)))

                                Behavior on scale {
                                    enabled: !(pinnedState.isLandingNow && pinnedState.landingAppId === appId)
                                    SpringAnimation { spring: 7.0; damping: 0.68; mass: 1.0; epsilon: 0.005 }
                                }
                                Behavior on color {
                                    ColorAnimation { duration: Tokens.anim.durations.small; easing: Tokens.anim.standard }
                                }

                                SequentialAnimation {
                                    id: landingAnim
                                    NumberAnimation {
                                        target: iconBg; property: "scale"; from: 1.0; to: 0.92
                                        duration: Tokens.anim.durations.expressiveFastEffects
                                        easing: Tokens.anim.expressiveFastSpatial
                                    }
                                    NumberAnimation {
                                        target: iconBg; property: "scale"; from: 0.92; to: 1.0
                                        duration: Tokens.anim.durations.expressiveDefaultEffects
                                        easing: Tokens.anim.emphasizedDecel
                                    }
                                }

                                IconImage {
                                    id: icon
                                    asynchronous: true
                                    source: appWrapper.cachedIcon
                                    anchors.fill: parent
                                    anchors.margins: Math.max(3, Math.round(layout.itemSize * (6 / 52)))
                                    smooth: true

                                    scale: (pinnedState.draggedAppId === appId && pinnedState.isDragging) ? 1.15
                                        : (pinnedState.isLandingNow && pinnedState.landingAppId === appId) ? 1.0 : 1.0

                                    Behavior on scale {
                                        enabled: !(pinnedState.isLandingNow && pinnedState.landingAppId === appId)
                                        SpringAnimation { spring: 7.0; damping: 0.68; mass: 1.0; epsilon: 0.005 }
                                    }

                                    SequentialAnimation {
                                        id: iconAnim
                                        ScaleAnimator {
                                            target: icon; from: 1.0; to: 1.4
                                            duration: Tokens.anim.durations.small; easing: Tokens.anim.emphasized
                                        }
                                        ScaleAnimator {
                                            target: icon; from: 1.4; to: 1.0
                                            duration: Tokens.anim.durations.normal; easing: Tokens.anim.emphasized
                                        }
                                    }
                                }

                                // Running instances indicator bar
                                Item {
                                    anchors.top: iconBg.bottom
                                    anchors.topMargin: 2
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: layout.itemSize
                                    height: appWrapper.runningInstances > 0 ? 3 : 0
                                    visible: appWrapper.runningInstances > 0

                                    Behavior on height {
                                        enabled: dockContainer.dockReady
                                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                                    }

                                    Row {
                                        anchors.fill: parent
                                        spacing: appWrapper.runningInstances > 1 ? 1 : 0
                                        Repeater {
                                            model: appWrapper.runningInstances
                                            Rectangle {
                                                width: (layout.itemSize - (appWrapper.runningInstances > 1 ? (appWrapper.runningInstances - 1) : 0)) / appWrapper.runningInstances
                                                height: 3; radius: 1.5
                                                color: Colours.palette.m3primary
                                                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }
                                            }
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: dragArea
                                anchors.fill: parent
                                anchors.margins: -4
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                hoverEnabled: true
                                cursorShape: Qt.ArrowCursor
                                enabled: !appWrapper.isBeingRemoved
                                property bool isPressing: false

                                onPressed: mouse => {
                                    if (root.contextMenuVisible && mouse.button === Qt.LeftButton) {
                                        root.hideContextMenu();
                                    }
                                    if (root.overflowFlyoutVisible) {
                                        root.overflowFlyoutVisible = false;
                                    }
                                    if (mouse.button === Qt.LeftButton) {
                                        isPressing = true;
                                        pinnedState.startDrag(appId, index, appWrapper.x + mouse.x, appWrapper.y + mouse.y);
                                    } else if (mouse.button === Qt.RightButton) {
                                        root.showContextMenu(appId, iconBg);
                                    }
                                }
                                onContainsMouseChanged: {
                                    if (containsMouse && !pinnedState.isDragging) {
                                        clearPinnedHoverTimer.stop();
                                        pinnedState.hoveredAppIcon = appWrapper;
                                    } else if (pinnedState.hoveredAppIcon === appWrapper) {
                                        clearPinnedHoverTimer.restart();
                                    }
                                }
                                onPositionChanged: mouse => {
                                    if (isPressing && pinnedState.draggedAppId === appId)
                                        pinnedState.updateDrag(appWrapper.x + mouse.x, appWrapper.y + mouse.y);
                                }
                                onReleased: mouse => {
                                    if (mouse.button === Qt.LeftButton) {
                                        if (pinnedState.draggedAppId === appId) {
                                            if (!pinnedState.isDragging && appWrapper.entry) {
                                                iconAnim.start();
                                                const toplevels = Hypr.toplevels?.values ?? [];
                                                const matches = [];
                                                for (let i = 0; i < toplevels.length; i++) {
                                                    const ipc = toplevels[i].lastIpcObject;
                                                    if (ipc && root.matchesApp(appId, ipc)) matches.push(toplevels[i]);
                                                }
                                                if (matches.length === 0) {
                                                    LauncherServices.Apps.launch(appWrapper.entry);
                                                } else if (matches.length === 1) {
                                                    const ipc = matches[0].lastIpcObject;
                                                    const addr = appWrapper.normalizeAddress(ipc.address);
                                                    const wsId = ipc.workspace?.id ?? 1;
                                                    Hypr.dispatch(`workspace ${wsId}`);
                                                    Hypr.dispatch(`focuswindow address:${addr}`);
                                                } else {
                                                    const activeWindow = Hyprland.activeToplevel;
                                                    const activeIpc = activeWindow?.lastIpcObject;
                                                    const activeAddr = appWrapper.normalizeAddress(activeIpc?.address);
                                                    let activeIndex = -1;
                                                    for (let i = 0; i < matches.length; i++) {
                                                        const matchIpc = matches[i].lastIpcObject;
                                                        const matchAddr = appWrapper.normalizeAddress(matchIpc?.address);
                                                        if (matchAddr === activeAddr) { activeIndex = i; break; }
                                                    }
                                                    const targetWindow = activeIndex === -1 ? matches[0] : matches[(activeIndex + 1) % matches.length];
                                                    const targetIpc = targetWindow.lastIpcObject;
                                                    const targetAddr = appWrapper.normalizeAddress(targetIpc?.address);
                                                    const targetWsId = targetIpc?.workspace?.id ?? 1;
                                                    Hypr.dispatch(`workspace ${targetWsId}`);
                                                    Hypr.dispatch(`focuswindow address:${targetAddr}`);
                                                }
                                                root.visibilities.secondaryPanel = false;
                                            }
                                            pinnedState.endDrag();
                                        }
                                        isPressing = false;
                                    }
                                }
                                onCanceled: {
                                    if (pinnedState.draggedAppId === appId) pinnedState.cancelDrag();
                                    isPressing = false;
                                }
                            }
                        }
                    }

                    // ── Divider between Pinned and Unpinned ──────────
                    Rectangle {
                        id: dockDivider
                        visible: layout.dockMetrics.hasSeparator
                        width: root.secondaryIsVertical ? Math.round(layout.itemSize * 0.52) : 1
                        height: root.secondaryIsVertical ? 1 : Math.round(layout.itemSize * 0.52)
                        radius: 0.5
                        color: Qt.alpha(Colours.palette.m3onSurface, 0.22)
                        opacity: visible ? 1 : 0

                        x: root.secondaryIsVertical
                            ? (layout.width - width) / 2
                            : (layout.dockMetrics.pinnedSectionWidth + layout.dockMetrics.itemSpacing)
                        y: root.secondaryIsVertical
                            ? (layout.dockMetrics.pinnedSectionWidth + layout.dockMetrics.itemSpacing)
                            : (layout.height - height) / 2

                        Behavior on x { enabled: !root.secondaryIsVertical; SpringAnimation { spring: 6.5; damping: 0.75; mass: 1.0; epsilon: 0.005 } }
                        Behavior on y { enabled: root.secondaryIsVertical; SpringAnimation { spring: 6.5; damping: 0.75; mass: 1.0; epsilon: 0.005 } }
                        Behavior on opacity { Anim { type: Anim.FastEffects } }
                    }

                    // ── Unpinned Running Apps ─────────────────────────────────
                    Repeater {
                        model: unpinnedModel

                        Item {
                            id: unpinnedAppWrapper
                            required property var model
                            required property int index

                            readonly property string appId: model.appId
                            property string cachedIcon: ""
                            property var entry: {
                                const apps = DesktopEntries.applications.values;
                                return root.getCachedEntry(appId);
                            }

                            function updateCachedIcon() {
                                let newIcon = "";
                                if (entry && entry.icon) {
                                    newIcon = Icons.resolveIcon(entry.icon, "application-x-executable");
                                } else if (appId) {
                                    newIcon = Icons.getAppIcon(appId, "application-x-executable");
                                } else {
                                    newIcon = "application-x-executable";
                                }
                                cachedIcon = "";
                                Qt.callLater(() => {
                                    cachedIcon = newIcon;
                                });
                            }

                            onEntryChanged: updateCachedIcon()
                            onAppIdChanged: updateCachedIcon()

                            Connections {
                                target: Icons
                                function onIconThemeChanged() { unpinnedAppWrapper.updateCachedIcon(); }
                            }

                            width: layout.itemSize
                            height: layout.itemSize

                            property int runningInstances: root.getRunningCount(appId)

                            function normalizeAddress(addr) {
                                if (!addr) return "";
                                const str = String(addr);
                                return str.startsWith("0x") ? str : "0x" + str;
                            }

                            function updateRunningCount() {
                                runningInstances = root.getRunningCount(appId);
                            }

                            Connections {
                                target: Hypr
                                function onToplevelUpdateCounterChanged() { unpinnedAppWrapper.updateRunningCount(); }
                            }

                            Component.onCompleted: {
                                updateCachedIcon();
                            }

                            x: {
                                if (root.secondaryIsVertical)
                                    return (layout.width - width) / 2;
                                const sepW = layout.dockMetrics.hasSeparator ? layout.dockMetrics.separatorWidth : 0;
                                return layout.dockMetrics.pinnedSectionWidth + sepW + index * layout.slotStep;
                            }
                            y: {
                                if (!root.secondaryIsVertical)
                                    return (layout.height - height) / 2;
                                const sepW = layout.dockMetrics.hasSeparator ? layout.dockMetrics.separatorWidth : 0;
                                return layout.dockMetrics.pinnedSectionWidth + sepW + index * layout.slotStep;
                            }
                            z: 0

                            Behavior on x { SpringAnimation { spring: 6.5; damping: 0.75; mass: 1.0; epsilon: 0.005 } }
                            Behavior on y { SpringAnimation { spring: 7.0; damping: 0.68; mass: 1.0; epsilon: 0.005 } }

                            Rectangle {
                                id: unpinnedIconBg
                                objectName: "unpinnedIconBg"
                                anchors.centerIn: parent
                                width: layout.itemSize
                                height: layout.itemSize
                                radius: Math.round(layout.itemSize * (12 / 52))
                                smooth: false
                                antialiasing: true

                                color: "transparent"
                                border.color: "transparent"
                                border.width: 1

                                scale: unpinnedMouseArea.containsMouse ? 1.1 : 1.0

                                Behavior on scale {
                                    SpringAnimation { spring: 7.0; damping: 0.68; mass: 1.0; epsilon: 0.005 }
                                }
                                Behavior on color {
                                    ColorAnimation { duration: Tokens.anim.durations.small; easing: Tokens.anim.standard }
                                }

                                IconImage {
                                    id: unpinnedIcon
                                    asynchronous: true
                                    source: unpinnedAppWrapper.cachedIcon
                                    anchors.fill: parent
                                    anchors.margins: Math.max(3, Math.round(layout.itemSize * (6 / 52)))
                                    smooth: true

                                    SequentialAnimation {
                                        id: unpinnedIconAnim
                                        ScaleAnimator {
                                            target: unpinnedIcon; from: 1.0; to: 1.4
                                            duration: Tokens.anim.durations.small; easing: Tokens.anim.emphasized
                                        }
                                        ScaleAnimator {
                                            target: unpinnedIcon; from: 1.4; to: 1.0
                                            duration: Tokens.anim.durations.normal; easing: Tokens.anim.emphasized
                                        }
                                    }
                                }

                                // Running instances indicator bar
                                Item {
                                    anchors.top: unpinnedIconBg.bottom
                                    anchors.topMargin: 2
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: layout.itemSize
                                    height: unpinnedAppWrapper.runningInstances > 0 ? 3 : 0
                                    visible: unpinnedAppWrapper.runningInstances > 0

                                    Behavior on height {
                                        enabled: dockContainer.dockReady
                                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                                    }

                                    Row {
                                        anchors.fill: parent
                                        spacing: unpinnedAppWrapper.runningInstances > 1 ? 1 : 0
                                        Repeater {
                                            model: Math.max(1, unpinnedAppWrapper.runningInstances)
                                            Rectangle {
                                                width: (layout.itemSize - (unpinnedAppWrapper.runningInstances > 1 ? (unpinnedAppWrapper.runningInstances - 1) : 0)) / Math.max(1, unpinnedAppWrapper.runningInstances)
                                                height: 3; radius: 1.5
                                                color: Colours.palette.m3primary
                                                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }
                                            }
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: unpinnedMouseArea
                                anchors.fill: parent
                                anchors.margins: -4
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                hoverEnabled: true
                                cursorShape: Qt.ArrowCursor

                                onPressed: mouse => {
                                    if (root.contextMenuVisible && mouse.button === Qt.LeftButton) {
                                        root.hideContextMenu();
                                    }
                                    if (root.overflowFlyoutVisible) {
                                        root.overflowFlyoutVisible = false;
                                    }
                                    if (mouse.button === Qt.RightButton) {
                                        root.showContextMenu(appId, unpinnedIconBg);
                                    }
                                }
                                onContainsMouseChanged: {
                                    if (containsMouse && !pinnedState.isDragging) {
                                        clearPinnedHoverTimer.stop();
                                        pinnedState.hoveredAppIcon = unpinnedAppWrapper;
                                    } else if (pinnedState.hoveredAppIcon === unpinnedAppWrapper) {
                                        clearPinnedHoverTimer.restart();
                                    }
                                }
                                onClicked: mouse => {
                                    if (mouse.button === Qt.LeftButton) {
                                        unpinnedIconAnim.start();
                                        const toplevels = Hypr.toplevels?.values ?? [];
                                        const matches = [];
                                        for (let i = 0; i < toplevels.length; i++) {
                                            const ipc = toplevels[i].lastIpcObject;
                                            if (ipc && root.matchesApp(appId, ipc)) matches.push(toplevels[i]);
                                        }
                                        if (matches.length === 0) {
                                            if (unpinnedAppWrapper.entry)
                                                LauncherServices.Apps.launch(unpinnedAppWrapper.entry);
                                        } else if (matches.length === 1) {
                                            const ipc = matches[0].lastIpcObject;
                                            const addr = unpinnedAppWrapper.normalizeAddress(ipc.address);
                                            const wsId = ipc.workspace?.id ?? 1;
                                            Hypr.dispatch(`workspace ${wsId}`);
                                            Hypr.dispatch(`focuswindow address:${addr}`);
                                        } else {
                                            const activeWindow = Hyprland.activeToplevel;
                                            const activeIpc = activeWindow?.lastIpcObject;
                                            const activeAddr = unpinnedAppWrapper.normalizeAddress(activeIpc?.address);
                                            let activeIndex = -1;
                                            for (let i = 0; i < matches.length; i++) {
                                                const matchIpc = matches[i].lastIpcObject;
                                                const matchAddr = unpinnedAppWrapper.normalizeAddress(matchIpc?.address);
                                                if (matchAddr === activeAddr) { activeIndex = i; break; }
                                            }
                                            const targetWindow = activeIndex === -1 ? matches[0] : matches[(activeIndex + 1) % matches.length];
                                            const targetIpc = targetWindow.lastIpcObject;
                                            const targetAddr = unpinnedAppWrapper.normalizeAddress(targetIpc?.address);
                                            const targetWsId = targetIpc?.workspace?.id ?? 1;
                                            Hypr.dispatch(`workspace ${targetWsId}`);
                                            Hypr.dispatch(`focuswindow address:${targetAddr}`);
                                        }
                                        root.visibilities.secondaryPanel = false;
                                    }
                                }
                            }
                        }
                    }

                    // Overflow Button on Dock
                    Item {
                        id: overflowBtn
                        visible: layout.hasOverflow
                        width: layout.itemSize
                        height: layout.itemSize
                        x: root.secondaryIsVertical ? (layout.width - width) / 2 : (layout.dockMetrics.visiblePinnedCount * layout.slotStep)
                        y: root.secondaryIsVertical ? (layout.dockMetrics.visiblePinnedCount * layout.slotStep) : (layout.height - height) / 2
                        z: 10

                        Behavior on x {
                            enabled: !root.secondaryIsVertical
                            SpringAnimation { spring: 6.5; damping: 0.75; mass: 1.0; epsilon: 0.005 }
                        }
                        Behavior on y {
                            enabled: root.secondaryIsVertical
                            SpringAnimation { spring: 6.5; damping: 0.75; mass: 1.0; epsilon: 0.005 }
                        }

                        Rectangle {
                            id: overflowIconBg
                            objectName: "overflowIconBg"
                            anchors.centerIn: parent
                            width: layout.itemSize
                            height: layout.itemSize
                            radius: Math.round(layout.itemSize * (12 / 52))
                            color: overflowArea.containsMouse
                                ? Colours.layer(Colours.palette.m3surfaceVariant, 0.8)
                                : Colours.layer(Colours.palette.m3surfaceVariant, 0.35)
                            border.color: overflowArea.containsMouse ? Qt.alpha(Colours.palette.m3onSurface, 0.12) : "transparent"
                            border.width: 1

                            scale: overflowArea.containsMouse ? 1.1 : 1.0
                            opacity: (root.overflowFlyoutVisible || overflowFlyout.shouldBeVisible) ? 0 : 1

                            Behavior on scale { SpringAnimation { spring: 7.0; damping: 0.68; mass: 1.0; epsilon: 0.005 } }
                            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "more_horiz"
                                iconPointSize: Math.max(14, Math.round(layout.itemSize * (20 / 52)))
                                color: overflowArea.containsMouse
                                    ? Colours.palette.m3primary
                                    : Colours.palette.m3onSurface
                            }

                            // Badge count
                            Rectangle {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: -2
                                anchors.rightMargin: -2
                                width: Math.max(16, badgeText.implicitWidth + 6)
                                height: 16
                                radius: 8
                                color: Colours.palette.m3primary
                                visible: layout.overflowCount > 0

                                StyledText {
                                    id: badgeText
                                    anchors.centerIn: parent
                                    text: "+" + layout.overflowCount
                                    color: Colours.palette.m3onPrimary
                                    textPointSize: 8
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        MouseArea {
                            id: overflowArea
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.contextMenuVisible)
                                    root.hideContextMenu();
                                if (overflowBtn) {
                                    const pt = overflowBtn.mapToItem(root, 0, 0);
                                    overflowFlyout.savedStartPoint = Qt.point(Math.round(pt.x), Math.round(pt.y));
                                    overflowFlyout.savedStartSize = Qt.size(layout.itemSize, layout.itemSize);
                                    overflowFlyout.savedStartRadius = Math.round(layout.itemSize * (12 / 52));
                                }
                                root.overflowFlyoutVisible = !root.overflowFlyoutVisible;
                            }
                        }
                    }
                }
            }

            // ── Smooth Sliding & Morphing Dock Tooltip ───────────────────────────────
            StyledRect {
                id: dockTooltip
                property bool suppressNextFadeIn: false
                property bool delayElapsed: false
                readonly property Item hoveredTarget: pinnedState.hoveredAppIcon
                Timer {
                    id: dockTooltipDelayTimer
                    interval: 500
                    onTriggered: dockTooltip.delayElapsed = true
                }
                onHoveredTargetChanged: {
                    if (hoveredTarget) {
                        if (suppressNextFadeIn || menuContainer.settling || menuContainer.isMorphAnimating || delayElapsed) {
                            dockTooltipDelayTimer.stop();
                            delayElapsed = true;
                        } else {
                            dockTooltipDelayTimer.restart();
                        }
                    } else {
                        dockTooltipDelayTimer.stop();
                        delayElapsed = false;
                    }
                }
                onSuppressNextFadeInChanged: {
                    if (suppressNextFadeIn && hoveredTarget) {
                        dockTooltipDelayTimer.stop();
                        delayElapsed = true;
                    }
                }
                readonly property string targetTitle: {
                    if (!hoveredTarget) return "";
                    if (hoveredTarget.entry) {
                        return hoveredTarget.entry.name || hoveredTarget.appId || "";
                    }
                    return hoveredTarget.appId || "";
                }

                readonly property bool shouldShow: root.secondaryPanelVisible && hoveredTarget !== null && delayElapsed && !pinnedState.isDragging && targetTitle !== "" && !root.contextMenuVisible && !menuContainer.isMorphAnimating
                visible: !root.contextMenuVisible && !menuContainer.isMorphAnimating && (shouldShow || opacity > 0.01)
                opacity: shouldShow ? 1.0 : 0.0
                transformOrigin: Item.Bottom
                scale: shouldShow ? 1.0 : 0.86

                readonly property real targetWidth: dockTooltipLabel.implicitWidth + (Tokens.padding.normal * 2)
                readonly property real targetHeight: 28

                width: targetWidth
                height: targetHeight
                implicitWidth: targetWidth
                implicitHeight: targetHeight
                radius: Tokens.rounding.small
                color: Colours.tileSurface
                border.width: 0
                clip: true

                // Position tooltip inward relative to the active secondary edge
                x: {
                    if (!hoveredTarget)
                        return x;
                    if (root.secondaryIsLeft)
                        return Math.round(dockContainer.x + dockContainer.width + 8);
                    if (root.secondaryIsRight)
                        return Math.round(Math.min(0, dockContainer.x) - targetWidth - 8);
                    return Math.round(hoveredTarget.mapToItem(secondaryPanel, 0, 0).x + (hoveredTarget.width - targetWidth) / 2);
                }
                y: {
                    if (!hoveredTarget)
                        return y;
                    if (root.secondaryIsVertical)
                        return Math.round(hoveredTarget.mapToItem(secondaryPanel, 0, 0).y + (hoveredTarget.height - targetHeight) / 2);
                    if (root.secondaryIsTop)
                        return Math.round(dockContainer.y + dockContainer.height + 5);
                    return Math.round(Math.min(0, dockContainer.y) - targetHeight - 5);
                }
                z: 100

                StyledText {
                    id: dockTooltipLabel
                    x: Math.round((dockTooltip.width - implicitWidth) * 0.5)
                    y: Math.round((dockTooltip.height - implicitHeight) * 0.5)
                    text: dockTooltip.targetTitle
                    color: Colours.palette.m3onSurface
                    font.weight: Font.Medium
                    textPointSize: Tokens.font.size.small
                }

                Behavior on x {
                    enabled: dockTooltip.opacity > 0.01
                    SpringAnimation {
                        spring: 7.5
                        damping: 0.78
                        mass: 1.0
                        epsilon: 0.005
                    }
                }

                Behavior on y {
                    enabled: dockTooltip.opacity > 0.01
                    SpringAnimation {
                        spring: 7.5
                        damping: 0.78
                        mass: 1.0
                        epsilon: 0.005
                    }
                }

                Behavior on width {
                    enabled: dockTooltip.opacity > 0.01
                    SpringAnimation {
                        spring: 7.5
                        damping: 0.78
                        mass: 1.0
                        epsilon: 0.005
                    }
                }

                Behavior on height {
                    enabled: dockTooltip.opacity > 0.01
                    SpringAnimation {
                        spring: 7.5
                        damping: 0.78
                        mass: 1.0
                        epsilon: 0.005
                    }
                }

                Behavior on opacity {
                    enabled: !dockTooltip.suppressNextFadeIn && !menuContainer.settling && !menuContainer.isMorphAnimating
                    NumberAnimation {
                        duration: 140
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on scale {
                    enabled: !dockTooltip.suppressNextFadeIn && !menuContainer.settling && !menuContainer.isMorphAnimating
                    Anim {
                        type: Anim.FastSpatial
                    }
                }
                onVisibleChanged: {
                    if (visible && suppressNextFadeIn) {
                        Qt.callLater(() => { suppressNextFadeIn = false; });
                    } else if (!visible && !menuContainer.isMorphAnimating && !root.contextMenuVisible) {
                        suppressNextFadeIn = false;
                    }
                }
            }
        }
    }

    // Global backdrop to close overflow flyout when clicking outside
    MouseArea {
        id: overflowDismissBackdrop
        visible: root.overflowFlyoutVisible && !pinnedState.isDragging
        anchors.fill: parent
        z: 9997
        acceptedButtons: Qt.AllButtons
        onPressed: {
            root.overflowFlyoutVisible = false;
        }
    }

    // ── More Apps Container Transform Overlay ─────────────────────────────────
    Item {
        id: overflowFlyout
        opacity: (pinnedState.isDragging && pinnedState.draggedFromOverflow) ? 0.35 : 1.0
        Behavior on opacity { NumberAnimation { duration: 180 } }

        readonly property point currentBtnPoint: {
            if (!layout.hasOverflow || !overflowBtn) return Qt.point(0, 0);
            const _ = secondaryPanel.x + secondaryPanel.y + dockContainer.x + dockContainer.y + layout.x + layout.y + overflowBtn.x + overflowBtn.y;
            const pt = overflowBtn.mapToItem(root, 0, 0);
            return Qt.point(Math.round(pt.x), Math.round(pt.y));
        }

        property point savedStartPoint: currentBtnPoint
        property size savedStartSize: Qt.size(layout.itemSize, layout.itemSize)
        property real savedStartRadius: Tokens.rounding.small
        property real radius: savedStartRadius

        readonly property int overflowItemCount: layout.hasOverflow ? layout.dockMetrics.overflowCount : 0
        readonly property real endW: 260
        readonly property real endH: Math.min(overflowItemCount * 40 + 58, 380)
        readonly property real endX: {
            if (root.secondaryIsLeft)
                return secondaryPanel.x + secondaryPanel.width + 10;
            if (root.secondaryIsRight)
                return secondaryPanel.x - endW - 10;
            const minMargin = 8;
            const maxMargin = root.width - endW - minMargin;
            const btnX = (currentBtnPoint.x > 0) ? currentBtnPoint.x : (savedStartPoint.x > 0 ? savedStartPoint.x : currentBtnPoint.x);
            let mx = btnX + savedStartSize.width / 2 - endW / 2;
            return Math.max(minMargin, Math.min(mx, maxMargin));
        }
        readonly property real endY: {
            if (root.secondaryIsVertical) {
                const minMargin = 8;
                const maxMargin = root.height - endH - minMargin;
                const btnY = (currentBtnPoint.y > 0) ? currentBtnPoint.y : (savedStartPoint.y > 0 ? savedStartPoint.y : currentBtnPoint.y);
                let my = btnY + savedStartSize.height / 2 - endH / 2;
                return Math.max(minMargin, Math.min(my, maxMargin));
            }
            return root.secondaryIsTop ? (secondaryPanel.y + secondaryPanel.height + 10) : (secondaryPanel.y - endH - 10);
        }
        readonly property real endR: Tokens.rounding.large

        readonly property bool isMorphAnimating: expandTransition.running || collapseTransition.running
        readonly property bool shouldBeVisible: root.overflowFlyoutVisible || isMorphAnimating
        visible: shouldBeVisible && layout.hasOverflow
        z: 9998

        // Start at collapsed position by default
        x: (currentBtnPoint.x > 0) ? currentBtnPoint.x : savedStartPoint.x
        y: (currentBtnPoint.y > 0) ? currentBtnPoint.y : savedStartPoint.y
        width: savedStartSize.width
        height: savedStartSize.height

        state: root.overflowFlyoutVisible ? "expanded" : "collapsed"

        states: [
            State {
                name: "expanded"
                PropertyChanges {
                    target: overflowFlyout
                    x: overflowFlyout.endX
                    y: overflowFlyout.endY
                    width: overflowFlyout.endW
                    height: overflowFlyout.endH
                    radius: overflowFlyout.endR
                }
                PropertyChanges {
                    target: overflowSurface
                    color: Colours.layer(Colours.palette.m3surfaceVariant, 0.25)
                }
                PropertyChanges {
                    target: collapsedContent
                    opacity: 0
                }
                PropertyChanges {
                    target: expandedContent
                    opacity: 1
                }
            },
            State {
                name: "collapsed"
                PropertyChanges {
                    target: overflowFlyout
                    x: (overflowFlyout.currentBtnPoint.x > 0) ? overflowFlyout.currentBtnPoint.x : overflowFlyout.savedStartPoint.x
                    y: (overflowFlyout.currentBtnPoint.y > 0) ? overflowFlyout.currentBtnPoint.y : overflowFlyout.savedStartPoint.y
                    width: overflowFlyout.savedStartSize.width
                    height: overflowFlyout.savedStartSize.height
                    radius: overflowFlyout.savedStartRadius
                }
                PropertyChanges {
                    target: overflowSurface
                    color: overflowArea.containsMouse
                        ? Colours.layer(Colours.palette.m3surfaceVariant, 0.45)
                        : Colours.layer(Colours.palette.m3surfaceVariant, 0.25)
                }
                PropertyChanges {
                    target: collapsedContent
                    opacity: 1
                }
                PropertyChanges {
                    target: expandedContent
                    opacity: 0
                }
            }
        ]

        transitions: [
            Transition {
                id: expandTransition
                from: "collapsed"; to: "expanded"
                ParallelAnimation {
                    NumberAnimation {
                        target: overflowFlyout
                        properties: "x,y,width,height,radius"
                        duration: 320
                        easing: Tokens.anim.expressiveDefaultSpatial
                    }
                    ColorAnimation {
                        target: overflowSurface
                        properties: "color"
                        duration: 320
                    }
                    NumberAnimation {
                        target: collapsedContent
                        property: "opacity"
                        to: 0
                        duration: 80
                        easing.type: Easing.OutCubic
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: 60 }
                        ParallelAnimation {
                            NumberAnimation {
                                target: expandedContent
                                property: "opacity"
                                to: 1
                                duration: 240
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: flyoutLayout
                                property: "y"
                                from: 8
                                to: 0
                                duration: 240
                                easing: Tokens.anim.emphasizedDecel
                            }
                        }
                    }
                }
            },
            Transition {
                id: collapseTransition
                from: "expanded"; to: "collapsed"
                ParallelAnimation {
                    NumberAnimation {
                        target: overflowFlyout
                        properties: "x,y,width,height,radius"
                        duration: 320
                        easing: Tokens.anim.expressiveDefaultSpatial
                    }
                    ColorAnimation {
                        target: overflowSurface
                        properties: "color"
                        duration: 320
                    }
                    NumberAnimation {
                        target: expandedContent
                        property: "opacity"
                        to: 0
                        duration: 80
                        easing.type: Easing.InQuad
                    }
                    NumberAnimation {
                        target: flyoutLayout
                        property: "y"
                        to: 6
                        duration: 80
                        easing.type: Easing.InQuad
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: 60 }
                        NumberAnimation {
                            target: collapsedContent
                            property: "opacity"
                            to: 1
                            duration: 220
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        ]

        Connections {
            target: root
            function onOverflowFlyoutVisibleChanged() {
                if (overflowBtn) {
                    const pt = overflowBtn.mapToItem(root, 0, 0);
                    overflowFlyout.savedStartPoint = Qt.point(Math.round(pt.x), Math.round(pt.y));
                    overflowFlyout.savedStartSize = Qt.size(layout.itemSize, layout.itemSize);
                    overflowFlyout.savedStartRadius = Tokens.rounding.small;
                }
            }
        }


        Rectangle {
            id: overflowSurface
            anchors.fill: parent
            radius: overflowFlyout.radius
            clip: expandedContent.visible && expandedContent.opacity > 0.05
            color: Colours.layer(Colours.palette.m3surfaceVariant, 0.25)
            antialiasing: true
            smooth: true

            // Collapsed button content (crossfades out on expand)
            Item {
                id: collapsedContent
                anchors.fill: parent
                opacity: 1
                visible: opacity > 0

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "more_horiz"
                    iconPointSize: Math.max(14, Math.round(layout.itemSize * (20 / 52)))
                    color: overflowArea.containsMouse
                        ? Colours.palette.m3primary
                        : Colours.palette.m3onSurface
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: -2
                    anchors.rightMargin: -2
                    width: Math.max(16, badgeTextCollapsed.implicitWidth + 6)
                    height: 16
                    radius: 8
                    color: Colours.palette.m3primary
                    visible: layout.overflowCount > 0

                    StyledText {
                        id: badgeTextCollapsed
                        anchors.centerIn: parent
                        text: "+" + layout.overflowCount
                        color: Colours.palette.m3onPrimary
                        textPointSize: 8
                        font.weight: Font.Bold
                    }
                }
            }

            // Expanded flyout card content (crossfades in on expand)
            Item {
                id: expandedContent
                width: overflowFlyout.endW
                height: overflowFlyout.endH
                anchors.top: parent.top
                anchors.left: parent.left
                opacity: 0
                visible: opacity > 0

                ColumnLayout {
                    id: flyoutLayout
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    // Header
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        Layout.leftMargin: 4
                        Layout.rightMargin: 4
                        spacing: 8

                        MaterialIcon {
                            text: "apps"
                            iconPointSize: 14
                            color: Colours.palette.m3primary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: qsTr("More Pinned Apps")
                            textPointSize: Tokens.font.size.small
                            font.weight: Font.DemiBold
                            color: Colours.palette.m3onSurface
                        }

                        StyledText {
                            text: String(layout.overflowCount)
                            textPointSize: Tokens.font.size.smaller
                            font.weight: Font.Bold
                            color: Colours.palette.m3primary
                        }
                    }

                    // Divider
                    StyledRect {
                        Layout.fillWidth: true
                        height: 1
                        color: Qt.alpha(Colours.palette.m3outline, 0.2)
                    }

                    // Scrollable list of overflow items with sliding hover marker
                    Item {
                        id: listContainer
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        // Sliding hover highlight marker
                        StyledRect {
                            id: overflowHoverHighlight
                            readonly property Item target: root.overflowHoveredItem
                            readonly property real _scroll: overflowScroll.contentY

                            z: 0
                            visible: target !== null && root.overflowFlyoutVisible
                            opacity: visible ? 0.08 : 0
                            color: Colours.palette.m3onSurface
                            radius: Tokens.rounding.small

                            x: {
                                const _ = _scroll;
                                return target ? target.mapToItem(listContainer, 0, 0).x : x;
                            }
                            y: {
                                const _ = _scroll;
                                return target ? target.mapToItem(listContainer, 0, 0).y : y;
                            }
                            width: target ? target.width : width
                            height: target ? target.height : height

                            Behavior on x {
                                enabled: overflowHoverHighlight.opacity > 0 && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
                                SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 }
                            }
                            Behavior on y {
                                enabled: overflowHoverHighlight.opacity > 0 && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
                                SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 }
                            }
                            Behavior on width {
                                enabled: overflowHoverHighlight.opacity > 0 && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
                                SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 }
                            }
                            Behavior on height {
                                enabled: overflowHoverHighlight.opacity > 0 && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
                                SpringAnimation { spring: 7.0; damping: 0.8; mass: 1.0; epsilon: 0.005 }
                            }
                            Behavior on opacity {
                                enabled: (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
                                NumberAnimation { duration: 150 }
                            }
                        }

                        StyledFlickable {
                            id: overflowScroll
                            anchors.fill: parent
                            contentHeight: overflowCol.implicitHeight
                            contentWidth: width
                            flickableDirection: Flickable.VerticalFlick
                            edgeFades: false
                            smoothWheel: true
                            interactive: !pinnedState.isDragging

                            Column {
                                id: overflowCol
                                width: overflowScroll.width
                                spacing: 2

                                Repeater {
                                    model: layout.hasOverflow ? layout.dockMetrics.overflowCount : 0

                                    Item {
                                        id: overflowRow
                                        required property int index
                                        readonly property int realIndex: layout.dockMetrics.visiblePinnedCount + index
                                        readonly property string appId: realIndex < pinnedModel.count ? pinnedModel.get(realIndex).appId : ""
                                        readonly property var entry: {
                                            if (!appId) return undefined;
                                            const apps = DesktopEntries.applications.values;
                                            for (let i = 0; i < apps.length; i++) {
                                                if (apps[i].id === appId || apps[i].id.replace(/\.desktop$/i, "") === appId) return apps[i];
                                            }
                                            return DesktopEntries.heuristicLookup(appId);
                                        }
                                        property string cachedIcon: Icons.resolveIcon(entry?.icon || "", "image-missing")

                                        Connections {
                                            target: Icons
                                            function onIconThemeChanged() {
                                                overflowRow.cachedIcon = "";
                                                Qt.callLater(() => {
                                                    overflowRow.cachedIcon = Icons.resolveIcon(overflowRow.entry?.icon || "", "image-missing");
                                                });
                                            }
                                        }

                                        property int runningInstances: 0

                                        function updateRunningCount() {
                                            if (!appId) { runningInstances = 0; return; }
                                            const toplevels = Hypr.toplevels?.values ?? [];
                                            let count = 0;
                                            for (let i = 0; i < toplevels.length; i++) {
                                                const ipc = toplevels[i].lastIpcObject;
                                                if (ipc && root.matchesApp(appId, ipc)) count++;
                                            }
                                            runningInstances = count;
                                        }

                                        Connections {
                                            target: Hypr
                                            function onToplevelUpdateCounterChanged() { overflowRow.updateRunningCount(); }
                                        }

                                        Component.onCompleted: updateRunningCount()

                                        width: overflowCol.width
                                        implicitHeight: 38
                                        height: implicitHeight
                                        opacity: (pinnedState.draggedAppId === overflowRow.appId && pinnedState.isDragging) ? 0.3 : 1.0

                                        Behavior on opacity { NumberAnimation { duration: 150 } }

                                        MouseArea {
                                            id: rowMouseArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            cursorShape: pinnedState.isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                            property bool isPressing: false

                                            onContainsMouseChanged: {
                                                if (containsMouse && !pinnedState.isDragging) {
                                                    clearOverflowHoverTimer.stop();
                                                    root.overflowHoveredItem = overflowRow;
                                                } else if (root.overflowHoveredItem === overflowRow) {
                                                    clearOverflowHoverTimer.restart();
                                                }
                                            }

                                            onPressed: mouse => {
                                                if (mouse.button === Qt.LeftButton) {
                                                    isPressing = true;
                                                    const ptLayout = overflowRow.mapToItem(layout, mouse.x, mouse.y);
                                                    const ptRoot = overflowRow.mapToItem(root, mouse.x, mouse.y);
                                                    pinnedState.startDrag(overflowRow.appId, overflowRow.realIndex, ptLayout.x, ptLayout.y, ptRoot.x, ptRoot.y, overflowRow.cachedIcon);
                                                } else if (mouse.button === Qt.RightButton) {
                                                    root.overflowFlyoutVisible = false;
                                                    root.showContextMenu(overflowRow.appId, overflowRow);
                                                }
                                            }

                                            onPositionChanged: mouse => {
                                                if (isPressing && pinnedState.draggedAppId === overflowRow.appId) {
                                                    const ptLayout = overflowRow.mapToItem(layout, mouse.x, mouse.y);
                                                    const ptRoot = overflowRow.mapToItem(root, mouse.x, mouse.y);
                                                    pinnedState.updateDrag(ptLayout.x, ptLayout.y, ptRoot.x, ptRoot.y);
                                                }
                                            }

                                            onReleased: mouse => {
                                                if (mouse.button === Qt.LeftButton) {
                                                    if (pinnedState.draggedAppId === overflowRow.appId) {
                                                        if (pinnedState.isDragging) {
                                                            pinnedState.endDrag();
                                                            root.overflowFlyoutVisible = false;
                                                        } else {
                                                            pinnedState.cancelDrag();
                                                            if (overflowRow.entry) {
                                                                LauncherServices.Apps.launch(overflowRow.entry);
                                                                root.overflowFlyoutVisible = false;
                                                                root.visibilities.secondaryPanel = false;
                                                            }
                                                        }
                                                    }
                                                    isPressing = false;
                                                }
                                            }

                                            onCanceled: {
                                                if (pinnedState.draggedAppId === overflowRow.appId) {
                                                    pinnedState.cancelDrag();
                                                }
                                                isPressing = false;
                                            }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            spacing: 10

                                            IconImage {
                                                Layout.preferredWidth: 24
                                                Layout.preferredHeight: 24
                                                asynchronous: true
                                                source: overflowRow.cachedIcon
                                                smooth: true
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                text: overflowRow.entry ? (overflowRow.entry.name || overflowRow.appId) : overflowRow.appId
                                                textPointSize: Tokens.font.size.small
                                                color: Colours.palette.m3onSurface
                                                elide: Text.ElideRight
                                            }

                                            // Running instances indicator dot
                                            Rectangle {
                                                visible: overflowRow.runningInstances > 0
                                                Layout.preferredWidth: 6
                                                Layout.preferredHeight: 6
                                                radius: 3
                                                color: Colours.palette.m3primary
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Floating Drag Avatar when dragging an app from overflow flyout to dock
    Item {
        id: floatingDragAvatar
        visible: pinnedState.isDragging && pinnedState.draggedFromOverflow && pinnedState.dragIconSource !== ""
        width: layout.itemSize
        height: layout.itemSize
        x: pinnedState.dragRootX - width / 2
        y: pinnedState.dragRootY - height / 2
        z: 10001
        opacity: visible ? 1.0 : 0.0

        Behavior on opacity { NumberAnimation { duration: 150 } }

        Rectangle {
            anchors.fill: parent
            radius: Math.round(layout.itemSize * (12 / 52))
            color: Colours.layer(Colours.palette.m3surfaceVariant, 0.95)
            border.color: Colours.palette.m3primary
            border.width: 1.5
            scale: 1.2
            antialiasing: true
            smooth: true

            Behavior on scale { SpringAnimation { spring: 7.0; damping: 0.68; mass: 1.0; epsilon: 0.005 } }

            IconImage {
                anchors.fill: parent
                anchors.margins: Math.max(3, Math.round(layout.itemSize * (6 / 52)))
                asynchronous: true
                source: pinnedState.dragIconSource
                smooth: true
            }
        }
    }

    // Global backdrop to close menu when clicking outside (at root level to cover entire screen)
    MouseArea {
        id: backdropArea
        property real lastRootX: -1
        property real lastRootY: -1
        visible: root.contextMenuVisible
        anchors.fill: parent
        z: 9999
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPositionChanged: mouse => {
            const p = backdropArea.mapToItem(root, mouse.x, mouse.y);
            lastRootX = p.x;
            lastRootY = p.y;
        }
        onPressed: mouse => {
            root.hideContextMenu(backdropArea.mapToItem(root, mouse.x, mouse.y));
            mouse.accepted = false;
        }
        onClicked: mouse => root.hideContextMenu(backdropArea.mapToItem(root, mouse.x, mouse.y))
    }

    // Menu card — positioned at root level above the panel (morphs directly between tooltip <-> context menu)
    Item {
        id: menuContainer

        property real radius: root.contextMenuMorphStartR

        readonly property int _winCount: root.contextMenuWindows ? root.contextMenuWindows.length : 0
        readonly property bool _hasHeader: root.contextMenuMorphTitle !== ""
        readonly property int _totalItems: (_hasHeader ? 1 : 0) + _winCount + 2
        readonly property real _computedMenuH: (_hasHeader ? 28 : 0) + (_winCount + 2) * root.contextMenuRowHeight + Math.max(0, _totalItems - 1) * 2 + Tokens.padding.normal * 2
        readonly property real targetMenuHeight: Math.min(Math.max(_computedMenuH, menuCol.implicitHeight + Tokens.padding.normal * 2), 350)
        readonly property real targetMenuY: {
            if (root.secondaryIsVertical)
                return Math.max(8, Math.min(root.contextMenuY, (root.height > 0 ? root.height : 1080) - targetMenuHeight - 8));
            return root.secondaryIsTop ? (secondaryPanel.y + secondaryPanel.height + 8) : (secondaryPanel.y - targetMenuHeight - 8);
        }
        readonly property bool isMorphAnimating: closing || menuExpandTransition.running || menuCollapseTransition.running
        // True from the instant close is requested until the collapse transition ends,
        // so dockTooltip never flashes in before the morph actually starts.
        property bool closing: false
        // Short overlap window after the collapse ends: dockTooltip is already visible
        // underneath while this card (pixel-identical) stays on top, then it is removed.
        // Same idea as MediaMorphOverlay's instant, overlapped swap with the bar pill.
        property bool settling: false

        Timer {
            id: settleTimer
            interval: 16
            onTriggered: menuContainer.settling = false
        }

        Connections {
            target: menuCollapseTransition
            function onRunningChanged() {
                if (!menuCollapseTransition.running) {
                    // Only a *completed* close hands off to the tooltip; an interrupted
                    // collapse (menu re-opened mid-flight) must not.
                    menuContainer.settling = !root.contextMenuVisible && pinnedState.hoveredAppIcon !== null;
                    if (menuContainer.settling)
                        settleTimer.restart();
                    menuContainer.closing = false;
                }
            }
        }

        z: 10000
        visible: root.contextMenuVisible || isMorphAnimating || settling
        transformOrigin: Item.Bottom

        x: root.contextMenuMorphStartX
        y: root.contextMenuMorphStartY
        width: root.contextMenuMorphStartW
        height: root.contextMenuMorphStartH
        opacity: 0

        state: root.contextMenuVisible ? "expanded" : "collapsed"

        states: [
            State {
                name: "expanded"
                PropertyChanges {
                    target: menuContainer
                    x: root.contextMenuX
                    y: menuContainer.targetMenuY
                    width: root.contextMenuWidth
                    height: menuContainer.targetMenuHeight
                    radius: Tokens.rounding.normal
                    opacity: 1.0
                }
                PropertyChanges {
                    target: menuSurface
                    color: Colours.tileSurface
                }
                PropertyChanges {
                    target: menuTooltipGhost
                    opacity: 0.0
                }
                PropertyChanges {
                    target: menuScroll
                    opacity: 1.0
                }
            },
            State {
                name: "collapsed"
                PropertyChanges {
                    target: menuContainer
                    x: root.contextMenuMorphStartX
                    y: root.contextMenuMorphStartY
                    width: root.contextMenuMorphStartW
                    height: root.contextMenuMorphStartH
                    radius: root.contextMenuMorphStartR
                    opacity: pinnedState.hoveredAppIcon !== null ? 1.0 : 0.0
                }
                PropertyChanges {
                    target: menuSurface
                    color: Colours.tileSurface
                }
                PropertyChanges {
                    target: menuTooltipGhost
                    opacity: 1.0
                }
                PropertyChanges {
                    target: menuScroll
                    opacity: 0.0
                }
            }
        ]

        transitions: [
            Transition {
                id: menuExpandTransition
                from: "collapsed"; to: "expanded"
                ParallelAnimation {
                    NumberAnimation {
                        target: menuContainer
                        properties: "x,y,width,height,radius"
                        duration: 340
                        easing: Tokens.anim.expressiveDefaultSpatial
                    }
                    ColorAnimation {
                        target: menuSurface
                        properties: "color"
                        duration: 280
                    }
                    NumberAnimation {
                        target: menuContainer
                        property: "opacity"
                        to: 1.0
                        duration: 80
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: menuTooltipGhost
                        property: "opacity"
                        duration: 90
                        easing.type: Easing.OutCubic
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: 70 }
                        NumberAnimation {
                            target: menuScroll
                            property: "opacity"
                            duration: 220
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            },
            Transition {
                id: menuCollapseTransition
                from: "expanded"; to: "collapsed"
                ParallelAnimation {
                    NumberAnimation {
                        target: menuContainer
                        properties: "x,y,width,height,radius"
                        duration: 320
                        easing: Tokens.anim.expressiveDefaultSpatial
                    }
                    ColorAnimation {
                        target: menuSurface
                        properties: "color"
                        duration: 280
                    }
                    NumberAnimation {
                        target: menuScroll
                        property: "opacity"
                        duration: 80
                        easing.type: Easing.InQuad
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: 80 }
                        NumberAnimation {
                            target: menuTooltipGhost
                            property: "opacity"
                            duration: 190
                            easing.type: Easing.OutCubic
                        }
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: 220 }
                        NumberAnimation {
                            target: menuContainer
                            property: "opacity"
                            duration: 100
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        ]

        StyledRect {
            id: menuSurface
            anchors.fill: parent
            radius: parent.radius
            color: Colours.tileSurface
            clip: true

            // Outgoing/incoming tooltip label ghost during morph phase
            StyledText {
                id: menuTooltipGhost
                anchors.centerIn: parent
                text: root.contextMenuMorphTitle
                color: Colours.palette.m3onSurface
                font.weight: Font.Medium
                textPointSize: Tokens.font.size.small
                visible: opacity > 0.01
                opacity: 0.0
                z: 2
            }

            // Sliding hover highlight marker
            StyledRect {
                id: contextMenuHoverHighlight
                visible: root.contextMenuHoveredItem !== null
                opacity: visible ? 0.08 : 0
                color: Colours.palette.m3onSurface
                radius: Tokens.rounding.small

                // Position it matching the hoveredItem
                x: root.contextMenuHoveredItem ? root.contextMenuHoveredItem.mapToItem(parent, 0, 0).x : x
                y: root.contextMenuHoveredItem ? root.contextMenuHoveredItem.mapToItem(parent, 0, 0).y : y
                width: root.contextMenuHoveredItem ? root.contextMenuHoveredItem.width : width
                height: root.contextMenuHoveredItem ? root.contextMenuHoveredItem.height : height

                Behavior on x {
                    enabled: contextMenuHoverHighlight.opacity > 0 && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
                    SpringAnimation {
                        spring: 7.0
                        damping: 0.8
                        mass: 1.0
                        epsilon: 0.005
                    }
                }
                Behavior on y {
                    enabled: contextMenuHoverHighlight.opacity > 0 && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
                    SpringAnimation {
                        spring: 7.0
                        damping: 0.8
                        mass: 1.0
                        epsilon: 0.005
                    }
                }
                Behavior on opacity {
                    enabled: (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
                    NumberAnimation {
                        duration: 150
                    }
                }
            }

            QCtls.ScrollView {
                id: menuScroll
                width: root.contextMenuWidth
                height: menuContainer.targetMenuHeight
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                clip: true
                opacity: 1.0
                QCtls.ScrollBar.vertical.policy: QCtls.ScrollBar.AsNeeded
                QCtls.ScrollBar.horizontal.visible: false

                ColumnLayout {
                    id: menuCol
                    width: parent.width
                    spacing: 2
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.topMargin: 8
                    anchors.bottomMargin: 8

                    readonly property var m3Emphasized: [0.2, 0.0, 0.0, 1.0, 1, 1]

                    // App name header at top of context menu
                    Item {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        visible: root.contextMenuMorphTitle !== ""

                        StyledText {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            text: root.contextMenuMorphTitle
                            textPointSize: Tokens.font.size.small
                            font.weight: Font.DemiBold
                            color: Colours.palette.m3onSurface
                            elide: Text.ElideRight
                        }

                        StyledRect {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            height: 1
                            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.35)
                        }
                    }

                    // Running windows (if any)
                    Repeater {
                        model: root.contextMenuWindows ?? []

                        StyledRect {
                            id: windowItem
                            required property int index
                            required property var modelData
                            readonly property bool active: windowState.containsMouse || windowState.pressed || root.contextMenuHoveredItem === windowItem

                            Layout.fillWidth: true
                            implicitHeight: root.contextMenuRowHeight

                            opacity: visible ? 1 : 0
                            scale: visible ? 1 : 0.95
                            transformOrigin: Item.Top
                            visible: true

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 200
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: menuCol.m3Emphasized
                                }
                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 200
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: menuCol.m3Emphasized
                                }
                            }

                            Timer {
                                id: closeAnimationTimer
                                interval: 200
                                onTriggered: {
                                    const win = windowItem.modelData;
                                    if (win && win.address) {
                                        Hypr.dispatch(`closewindow address:${win.address}`);
                                    }
                                }
                            }

                            radius: Tokens.rounding.small
                            topLeftRadius: Tokens.rounding.small
                            topRightRadius: Tokens.rounding.small
                            bottomLeftRadius: Tokens.rounding.small
                            bottomRightRadius: Tokens.rounding.small
                            color: "transparent"

                            Behavior on color {
                                ColorAnimation {
                                    duration: 200
                                }
                            }

                            StateLayer {
                                id: windowState
                                radius: parent.radius
                                topLeftRadius: parent.topLeftRadius
                                topRightRadius: parent.topRightRadius
                                bottomLeftRadius: parent.bottomLeftRadius
                                bottomRightRadius: parent.bottomRightRadius
                                color: windowItem.active ? Colours.palette.m3primary : Colours.palette.m3onSurface
                                disabled: !root.contextMenuVisible
                                hoverEnabled: false

                                onClicked: {
                                    const win = windowItem.modelData;
                                    if (win) {
                                        Hypr.dispatch(`workspace ${win.workspaceId}`);
                                        Hypr.dispatch(`focuswindow address:${win.address}`);
                                        root.hideContextMenu();
                                        root.visibilities.secondaryPanel = false;
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.NoButton
                                onEntered: {
                                    clearContextMenuHoverTimer.stop();
                                    if (root.contextMenuVisible) {
                                        root.contextMenuHoveredItem = windowItem;
                                    }
                                }
                                onExited: {
                                    if (root.contextMenuHoveredItem === windowItem) {
                                        clearContextMenuHoverTimer.restart();
                                    }
                                }
                            }

                            RowLayout {
                                id: windowRow
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 8
                                spacing: 12

                                MaterialIcon {
                                    Layout.alignment: Qt.AlignVCenter
                                    Layout.preferredWidth: root.contextMenuIconCell
                                    Layout.preferredHeight: root.contextMenuIconCell
                                    text: "tab"
                                    iconPointSize: Tokens.font.size.normal
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    color: windowItem.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                                }

                                Item {
                                    Layout.alignment: Qt.AlignVCenter
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: windowTitle.implicitHeight
                                    clip: true

                                    StyledText {
                                        id: windowTitle
                                        text: windowTitleMetrics.elidedText
                                        textPixelSize: 14
                                        color: windowItem.active ? Colours.palette.m3primary : Colours.palette.m3onSurface
                                        anchors.verticalCenter: parent.verticalCenter

                                        readonly property string fullTitle: windowItem.modelData?.title ?? qsTr("Untitled")
                                        readonly property real textWidth: windowTitleMetrics.tightBoundingRect.width
                                        readonly property real containerWidth: parent.width
                                        readonly property bool needsScroll: textWidth > containerWidth

                                        TextMetrics {
                                            id: windowTitleMetrics
                                            text: windowTitle.fullTitle
                                            font.pixelSize: windowTitle.resolvedPixelSize
                                            font.family: windowTitle.font.family
                                            elide: Text.ElideRight
                                            elideWidth: windowTitle.containerWidth
                                        }
                                    }
                                }

                                Item {
                                    Layout.alignment: Qt.AlignVCenter
                                    Layout.preferredWidth: root.contextMenuCloseCell
                                    Layout.preferredHeight: root.contextMenuCloseCell
                                    opacity: windowItem.active ? 1 : 0

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 200
                                            easing.type: Easing.OutCubic
                                        }
                                    }

                                    MaterialIcon {
                                        id: closeIcon
                                        text: "close"
                                        iconPointSize: Tokens.font.size.normal
                                        color: Colours.palette.m3primary
                                        anchors.centerIn: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter

                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.margins: -4
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                windowItem.opacity = 0;
                                                windowItem.scale = 0.85;
                                                windowItem.visible = false;
                                                closeAnimationTimer.restart();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // "Open New Window"
                    StyledRect {
                        id: openItem
                        readonly property bool active: openNewState.containsMouse || openNewState.pressed

                        Layout.fillWidth: true
                        implicitHeight: root.contextMenuRowHeight

                        opacity: 1
                        scale: 1
                        transformOrigin: Item.Top

                        radius: Tokens.rounding.small
                        topLeftRadius: Tokens.rounding.small
                        topRightRadius: Tokens.rounding.small
                        bottomLeftRadius: Tokens.rounding.small
                        bottomRightRadius: Tokens.rounding.small

                        color: "transparent"

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: menuCol.m3Emphasized
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: menuCol.m3Emphasized
                            }
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: 200
                            }
                        }

                        StateLayer {
                            id: openNewState
                            radius: parent.radius
                            topLeftRadius: parent.topLeftRadius
                            topRightRadius: parent.topRightRadius
                            bottomLeftRadius: parent.bottomLeftRadius
                            bottomRightRadius: parent.bottomRightRadius

                            color: openItem.active ? Colours.palette.m3primary : Colours.palette.m3onSurface
                            disabled: !root.contextMenuVisible
                            hoverEnabled: false

                            onClicked: {
                                const e = root.contextMenuEntry();
                                if (e)
                                    LauncherServices.Apps.launch(e);
                                root.hideContextMenu();
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.NoButton
                            onEntered: {
                                clearContextMenuHoverTimer.stop();
                                if (root.contextMenuVisible) {
                                    root.contextMenuHoveredItem = openItem;
                                }
                            }
                            onExited: {
                                if (root.contextMenuHoveredItem === openItem) {
                                    clearContextMenuHoverTimer.restart();
                                }
                            }
                        }

                        RowLayout {
                            id: openRow
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            MaterialIcon {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.preferredWidth: root.contextMenuIconCell
                                Layout.preferredHeight: root.contextMenuIconCell
                                text: "add"
                                iconPointSize: Tokens.font.size.normal
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                color: openItem.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.fillWidth: true
                                text: qsTr("Open New Window")
                                textPixelSize: 14
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignLeft
                                color: openItem.active ? Colours.palette.m3primary : Colours.palette.m3onSurface
                            }
                        }
                    }

                    // "Remove from Panel" / "Pin to Panel"
                    StyledRect {
                        id: removeItem
                        readonly property bool isPinned: root.isAppPinned(root.contextMenuAppId, null)
                        readonly property bool active: removeState.containsMouse || removeState.pressed

                        Layout.fillWidth: true
                        implicitHeight: root.contextMenuRowHeight

                        opacity: 1
                        scale: 1
                        transformOrigin: Item.Top

                        radius: Tokens.rounding.small
                        topLeftRadius: Tokens.rounding.small
                        topRightRadius: Tokens.rounding.small
                        bottomLeftRadius: Tokens.rounding.small
                        bottomRightRadius: Tokens.rounding.small

                        color: "transparent"

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: menuCol.m3Emphasized
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: menuCol.m3Emphasized
                            }
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: 200
                            }
                        }

                        StateLayer {
                            id: removeState
                            radius: parent.radius
                            topLeftRadius: parent.topLeftRadius
                            topRightRadius: parent.topRightRadius
                            bottomLeftRadius: parent.bottomLeftRadius
                            bottomRightRadius: parent.bottomRightRadius

                            color: removeItem.active ? Colours.palette.m3primary : Colours.palette.m3onSurface
                            disabled: !root.contextMenuVisible
                            hoverEnabled: false

                            onClicked: {
                                const appId = root.contextMenuAppId;
                                root.hideContextMenu();
                                if (removeItem.isPinned) {
                                    pinnedState.unpinApp(appId);
                                } else {
                                    pinnedState.pinApp(appId);
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.NoButton
                            onEntered: {
                                clearContextMenuHoverTimer.stop();
                                if (root.contextMenuVisible) {
                                    root.contextMenuHoveredItem = removeItem;
                                }
                            }
                            onExited: {
                                if (root.contextMenuHoveredItem === removeItem) {
                                    clearContextMenuHoverTimer.restart();
                                }
                            }
                        }

                        RowLayout {
                            id: removeRow
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            MaterialIcon {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.preferredWidth: root.contextMenuIconCell
                                Layout.preferredHeight: root.contextMenuIconCell
                                text: removeItem.isPinned ? "keep_off" : "keep"
                                iconPointSize: Tokens.font.size.normal
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                color: removeItem.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.fillWidth: true
                                text: removeItem.isPinned ? qsTr("Remove from Panel") : qsTr("Pin to Panel")
                                textPixelSize: 14
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignLeft
                                color: removeItem.active ? Colours.palette.m3primary : Colours.palette.m3onSurface
                            }
                        }
                    }
                }
            }
        }
    }
}
