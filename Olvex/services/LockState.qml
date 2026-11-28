pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool locked: false
    property bool unlocking: false
    property bool lockClockVisible: false
    property int liveWallpaperPosition: 0

    // Handoff state for Lockscreen → Desktop transition
    property string lastUnlockedStyle: "card"
    property point authOriginNorm: Qt.point(0.5, 0.5)
    property bool authOriginSet: false
    property bool clockMorphActive: false
    property bool portalArmed: false
    signal desktopReveal(string style, point originNorm)

    function setAuthOriginFromItem(item: Item, rootSurface: Item): void {
        if (!item || !rootSurface || rootSurface.width <= 0 || rootSurface.height <= 0)
            return;
        const pt = item.mapToItem(rootSurface, item.width * 0.5, item.height * 0.5);
        const nx = Math.max(0.05, Math.min(0.95, pt.x / rootSurface.width));
        const ny = Math.max(0.05, Math.min(0.95, pt.y / rootSurface.height));
        authOriginNorm = Qt.point(nx, ny);
        authOriginSet = true;
    }

    onLockedChanged: {
        if (locked) {
            portalArmed = false;
            authOriginSet = false;
        } else {
            lockClockVisible = false;
            clockMorphActive = false;
        }
    }

    // Screen name -> { x, y, width, height, visible } of DesktopClock for smooth Lock/Unlock morph
    property var desktopClockRects: ({})
    property var desktopClockColors: ({})
    property var lastDesktopClockColors: null

    function setDesktopClockRect(screenName, rect) {
        if (!screenName)
            return;
        const next = Object.assign({}, desktopClockRects);
        next[screenName] = rect;
        desktopClockRects = next;
    }

    function getDesktopClockRect(screenName) {
        if (!screenName)
            return null;
        return desktopClockRects[screenName] ?? null;
    }

    function setDesktopClockColors(screenName, colors) {
        if (!screenName || !colors)
            return;
        const next = Object.assign({}, desktopClockColors);
        next[screenName] = colors;
        desktopClockColors = next;
        lastDesktopClockColors = colors;
    }

    // Native compositor workspace park/reveal on unlock
    property int _parkedWsId: -1
    property bool _wsAnimOverridden: false

    function parkWorkspaceForUnlock(): void {
        if (root._parkedWsId > 0)
            return;
        const mon = Hypr.focusedMonitor;
        if (!mon)
            return;
        const specialName = mon.lastIpcObject?.specialWorkspace?.name ?? "";
        if (specialName)
            return;
        const wsId = mon.activeWorkspace?.id ?? -1;
        if (wsId <= 0 || wsId >= 990)
            return;
        const hasWins = (mon.activeWorkspace?.toplevels?.values?.length ?? 0) > 0;
        if (!hasWins)
            return;

        root._parkedWsId = wsId;
        root._wsAnimOverridden = true;
        Hypr.extras.batchMessage([
            "eval hl.animation({ leaf = 'workspaces', enabled = false })",
            "dispatch hl.dsp.focus({ workspace = '999' })"
        ]);
        wsFailsafeTimer.restart();
    }

    function revealWorkspaceOnUnlock(): void {
        wsFailsafeTimer.stop();
        if (root._parkedWsId <= 0) {
            if (root._wsAnimOverridden)
                root.restoreWorkspaceAnim();
            return;
        }
        const targetWs = root._parkedWsId;
        root._parkedWsId = -1;
        Hypr.extras.batchMessage([
            "eval hl.animation({ leaf = 'workspaces', enabled = true, speed = 5.5, bezier = 'native', style = 'slidefadevert 14%' })",
            `dispatch hl.dsp.focus({ workspace = '${targetWs}' })`
        ]);
        wsAnimRestoreTimer.restart();
    }

    function restoreWorkspaceAnim(): void {
        if (!root._wsAnimOverridden)
            return;
        root._wsAnimOverridden = false;
        Hypr.extras.batchMessage([
            "eval hl.animation({ leaf = 'workspaces', enabled = true, speed = 6, bezier = 'springWS', style = 'slidevert' })"
        ]);
    }

    Timer {
        id: wsFailsafeTimer
        interval: 900
        repeat: false
        onTriggered: root.revealWorkspaceOnUnlock()
    }

    Timer {
        id: wsAnimRestoreTimer
        interval: 620
        repeat: false
        onTriggered: root.restoreWorkspaceAnim()
    }

    function getDesktopClockColors(screenName) {
        if (screenName && desktopClockColors[screenName])
            return desktopClockColors[screenName];
        return lastDesktopClockColors;
    }
}
