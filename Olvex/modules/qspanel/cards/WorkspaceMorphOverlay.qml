pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Olvex.Config
import M3Shapes
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    anchors.fill: parent

    required property ShellScreen screen
    property var bar: null
    property var visibilities: null

    readonly property alias morphCard: morphCard
    readonly property real cardScreenX: classicClip.x + morphCard.x
    readonly property real cardScreenY: classicClip.y + morphCard.y

    property Item sourcePillItem: null
    property bool active: false
    property string phase: "idle" // "idle" | "opening" | "closing"
    property int animGeneration: 0
    property int _runningGen: 0
    property bool isInterrupt: false
    readonly property bool morphAnimating: phase !== "idle"
    readonly property bool closingDown: phase === "closing"

    property real startX: 0
    property real startY: 0
    property real startW: 40
    property real startH: 40

    readonly property real endRadius: (Config && Config.border) ? Config.border.drawerRounding : Tokens.rounding.large
    readonly property real startRadius: Math.min(startW, startH) / 2

    property real morphX: 0
    property real morphY: 0
    property real morphW: 40
    property real morphH: 40
    property real morphRadius: 20
    property real morphPillOpacity: 0.0
    property real morphContentOpacity: 1.0
    property real morphProgress: 0.0

    property real targetX: 0
    property real targetY: 0
    property real targetW: 820
    property real targetH: 310
    property real targetR: endRadius

    property real closeFromX: 0
    property real closeFromY: 0
    property real closeFromW: 820
    property real closeFromH: 310
    property real closeFromR: endRadius
    property real closeT: 0.0

    readonly property bool noAnimations: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations)
        ? (GlobalConfig.appearance.anim.durations.scale <= 0.0)
        : false
    readonly property real speedScale: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations)
        ? Math.max(0.05, GlobalConfig.appearance.anim.durations.scale)
        : 1.0
    readonly property int openDur: noAnimations ? 0 : Math.max(1, Math.round(420 * speedScale))
    readonly property int closeDur: noAnimations ? 0 : Math.max(1, Math.round(320 * speedScale))
    readonly property var openCurve: [0.32, 1.07, 0.36, 1.015, 1.0, 1.0]
    readonly property var closeCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]

    readonly property int workspaceCount: 10
    readonly property int groupCount: Math.max(1, Math.min(10, Visibilities.wsOrganizerGroupCount))
    onGroupCountChanged: if (currentGroup >= groupCount) currentGroup = Math.max(0, groupCount - 1)
    readonly property int maxWorkspaces: 100
    property int currentGroup: 0
    property var groupOccupiedCounts: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property var wsWindowsMap: ({})
    property var specialWindowsMap: ({})
    property var specialWorkspaces: []
    property bool specialMode: false
    property int modelVersion: 0
    property int totalWindows: 0
    property int totalSpecialWindows: 0
    property string hoveredWinTitle: ""

    readonly property int activeWsId: {
        if (GlobalConfig.bar && GlobalConfig.bar.workspaces && GlobalConfig.bar.workspaces.perMonitorWorkspaces) {
            const mon = Hypr.monitorFor(root.screen);
            return (mon && mon.activeWorkspace) ? mon.activeWorkspace.id : Hypr.activeWsId;
        }
        return Hypr.activeWsId;
    }

    // ── Drag-and-drop state ──
    property bool dragActive: false
    property var dragWin: null
    property real dragX: 0
    property real dragY: 0
    property int dragTargetWsId: -1
    property string dragTargetSpecial: ""
    property bool dragHoverSpecialBtn: false
    property string dragTargetWinAddr: ""
    property string dragTargetWinTitle: ""

    function lerp(a: real, b: real, t: real): real {
        return a + (b - a) * t;
    }

    function normalizeAddress(addr): string {
        if (!addr)
            return "";
        const s = String(addr).trim();
        if (!s)
            return "";
        return s.startsWith("0x") ? s : ("0x" + s);
    }

    // Hyprland dwindle-style binary partition: split remaining rect along longer axis
    function computeDwindleTiles(count: int, w: real, h: real, gap: real): var {
        if (count <= 0 || w <= 0 || h <= 0)
            return [];
        if (count === 1)
            return [{ x: 0, y: 0, w: Math.round(w), h: Math.round(h) }];

        const res = [];
        let rx = 0;
        let ry = 0;
        let rw = w;
        let rh = h;

        for (let i = 0; i < count - 1; i++) {
            const splitVert = rw >= rh;
            if (splitVert) {
                const halfW = (rw - gap) * 0.5;
                const tw = Math.max(4, Math.round(halfW));
                res.push({ x: Math.round(rx), y: Math.round(ry), w: tw, h: Math.max(4, Math.round(rh)) });
                const nx = Math.round(rx + halfW + gap);
                rw = (rx + rw) - nx;
                rx = nx;
            } else {
                const halfH = (rh - gap) * 0.5;
                const th = Math.max(4, Math.round(halfH));
                res.push({ x: Math.round(rx), y: Math.round(ry), w: Math.max(4, Math.round(rw)), h: th });
                const ny = Math.round(ry + halfH + gap);
                rh = (ry + rh) - ny;
                ry = ny;
            }
        }
        res.push({ x: Math.round(rx), y: Math.round(ry), w: Math.max(4, Math.round(rw)), h: Math.max(4, Math.round(rh)) });
        return res;
    }

    function resolveWindowIcon(appClass: string, initialClass: string, initialTitle: string, title: string): string {
        const candidates = [appClass, initialClass, initialTitle, title];
        for (let i = 0; i < candidates.length; i++) {
            const c = (candidates[i] || "").trim();
            if (!c)
                continue;
            const exact = DesktopEntries.byId(c) || DesktopEntries.byId(c + ".desktop") || DesktopEntries.heuristicLookup(c);
            if (exact && exact.icon)
                return Icons.resolveIcon(exact.icon, "application-x-executable");
        }
        const fallbackKey = (appClass || initialClass || initialTitle || title || "").trim();
        return Icons.getAppIcon(fallbackKey, "application-x-executable");
    }

    function computeGroupCounts(wsMap): var {
        const counts = [];
        for (let g = 0; g < root.groupCount; g++) {
            let occ = 0;
            const startId = g * 10 + 1;
            for (let k = 0; k < 10; k++) {
                const arr = wsMap[startId + k];
                if (arr && arr.length > 0)
                    occ++;
            }
            counts.push(occ);
        }
        return counts;
    }

    function rebuildModel() {
        if (root.dragActive)
            return;

        const perMon = Boolean(GlobalConfig.bar && GlobalConfig.bar.workspaces && GlobalConfig.bar.workspaces.perMonitorWorkspaces);
        const targetMon = perMon ? Hypr.monitorFor(root.screen) : null;
        const targetMonId = targetMon ? targetMon.id : -1;

        const byWs = ({});
        for (let id = 1; id <= root.maxWorkspaces; id++)
            byWs[id] = [];

        const mon = Hypr.monitorFor(root.screen) || Hypr.focusedMonitor;
        const activeSpecialFull = (mon && mon.lastIpcObject && mon.lastIpcObject.specialWorkspace && mon.lastIpcObject.specialWorkspace.name)
            ? String(mon.lastIpcObject.specialWorkspace.name)
            : "";
        const specialMap = ({});
        const specialByWs = ({});
        const defaultSpecials = ["special", "music", "communication", "sysmon", "todo"];
        function ensureSpecial(name) {
            const clean = name || "special";
            if (!specialMap[clean]) {
                specialMap[clean] = {
                    name: clean,
                    fullName: "special:" + clean,
                    count: 0,
                    active: activeSpecialFull === ("special:" + clean) || activeSpecialFull === clean
                };
                specialByWs[clean] = [];
            }
            return specialMap[clean];
        }
        for (let d = 0; d < defaultSpecials.length; d++)
            ensureSpecial(defaultSpecials[d]);

        const wsList = (Hypr.workspaces && Hypr.workspaces.values) ? Hypr.workspaces.values : [];
        for (let i = 0; i < wsList.length; i++) {
            const ws = wsList[i];
            if (!ws || !ws.name)
                continue;
            const wsName = String(ws.name);
            if (!wsName.startsWith("special:"))
                continue;
            ensureSpecial(wsName.slice(8));
        }

        const toplevels = (Hypr.toplevels && Hypr.toplevels.values) ? Hypr.toplevels.values : [];
        const activeTop = Hypr.activeToplevel;
        let winTotal = 0;
        let specialTotal = 0;

        for (let i = 0; i < toplevels.length; i++) {
            const t = toplevels[i];
            if (!t)
                continue;
            const ipc = t.lastIpcObject;
            const rawWsName = String((t.workspace && t.workspace.name) ? t.workspace.name : (ipc && ipc.workspace && ipc.workspace.name ? ipc.workspace.name : ""));
            const isSpecialWin = rawWsName.startsWith("special:");
            const spName = isSpecialWin ? (rawWsName.slice(8) || "special") : "";
            const wsId = isSpecialWin
                ? -1
                : (t.workspace ? t.workspace.id : (ipc && ipc.workspace ? ipc.workspace.id : -1));
            if (!isSpecialWin && (!wsId || wsId < 1 || wsId > root.maxWorkspaces))
                continue;
            if (perMon && targetMon && t.monitor && t.monitor.id !== targetMonId)
                continue;

            const fullAddr = root.normalizeAddress((ipc && ipc.address) ? ipc.address : t.address);
            const appClass = String((ipc && (ipc.class || ipc.initialClass)) ? (ipc.class || ipc.initialClass) : (t.wayland && t.wayland.appId ? t.wayland.appId : ""));
            const initialClass = String((ipc && ipc.initialClass) ? ipc.initialClass : "");
            const initialTitle = String((ipc && ipc.initialTitle) ? ipc.initialTitle : "");
            const title = String(t.title || (ipc ? ipc.title : "") || appClass || qsTr("Window"));
            const iconSource = root.resolveWindowIcon(appClass, initialClass, initialTitle, title);

            let hasGeom = false;
            let nx = 0.0;
            let ny = 0.0;
            let nw = 1.0;
            let nh = 1.0;
            const isFloating = Boolean(ipc && ipc.floating);
            if (ipc && ipc.at && ipc.size && ipc.at.length >= 2 && ipc.size.length >= 2 && ipc.size[0] > 0 && ipc.size[1] > 0) {
                const winMon = t.monitor || targetMon || Hypr.monitorFor(root.screen);
                const monIpc = winMon ? winMon.lastIpcObject : null;
                let monX = winMon ? (winMon.x !== undefined ? winMon.x : (monIpc ? (monIpc.x ?? 0) : 0)) : 0;
                let monY = winMon ? (winMon.y !== undefined ? winMon.y : (monIpc ? (monIpc.y ?? 0) : 0)) : 0;
                let monW = winMon ? (winMon.width > 0 ? winMon.width : (monIpc ? (monIpc.width ?? 1920) : 1920)) : 1920;
                let monH = winMon ? (winMon.height > 0 ? winMon.height : (monIpc ? (monIpc.height ?? 1080) : 1080)) : 1080;
                if (monIpc && monIpc.reserved && monIpc.reserved.length >= 4) {
                    const rw = monW - monIpc.reserved[0] - monIpc.reserved[2];
                    const rh = monH - monIpc.reserved[1] - monIpc.reserved[3];
                    if (rw > 100 && rh > 100) {
                        monX += monIpc.reserved[0];
                        monY += monIpc.reserved[1];
                        monW = rw;
                        monH = rh;
                    }
                }
                if (monW > 0 && monH > 0) {
                    nx = Math.max(0.0, Math.min(0.95, (ipc.at[0] - monX) / monW));
                    ny = Math.max(0.0, Math.min(0.95, (ipc.at[1] - monY) / monH));
                    nw = Math.max(0.05, Math.min(1.0 - nx, ipc.size[0] / monW));
                    nh = Math.max(0.05, Math.min(1.0 - ny, ipc.size[1] / monH));
                    hasGeom = true;
                }
            }

            const winObj = {
                address: fullAddr,
                title: title,
                appClass: appClass,
                iconSource: iconSource,
                wsId: wsId,
                specialName: spName,
                isFocused: activeTop === t,
                hasGeom: hasGeom,
                nx: nx,
                ny: ny,
                nw: nw,
                nh: nh,
                isFloating: isFloating
            };

            if (isSpecialWin) {
                const entry = ensureSpecial(spName);
                entry.count++;
                specialByWs[spName].push(winObj);
                specialTotal++;
            } else {
                byWs[wsId].push(winObj);
                winTotal++;
            }
        }

        const customKeys = Object.keys(specialMap).filter(k => defaultSpecials.indexOf(k) < 0).sort((a, b) => a.localeCompare(b));
        const orderedKeys = defaultSpecials.concat(customKeys);
        const nextSpecials = [];
        for (let k = 0; k < orderedKeys.length; k++)
            nextSpecials.push(specialMap[orderedKeys[k]]);

        root.specialWorkspaces = nextSpecials;
        root.specialWindowsMap = specialByWs;
        root.wsWindowsMap = byWs;
        root.groupOccupiedCounts = root.computeGroupCounts(byWs);
        root.totalWindows = winTotal;
        root.totalSpecialWindows = specialTotal;
        root.modelVersion++;
    }

    function optimisticMoveWindow(winAddr: string, fromWsId: int, toWsId: int) {
        if (!winAddr || fromWsId === toWsId || toWsId < 1 || toWsId > root.maxWorkspaces)
            return;
        let moved = null;
        const nextMap = ({});
        for (let id = 1; id <= root.maxWorkspaces; id++) {
            const list = root.wsWindowsMap[id] || [];
            const copyWins = [];
            for (let j = 0; j < list.length; j++) {
                const w = list[j];
                if (w.address === winAddr && id === fromWsId) {
                    moved = {
                        address: w.address,
                        title: w.title,
                        appClass: w.appClass,
                        iconSource: w.iconSource,
                        wsId: toWsId,
                        specialName: "",
                        isFocused: w.isFocused,
                        hasGeom: false,
                        nx: 0.0,
                        ny: 0.0,
                        nw: 1.0,
                        nh: 1.0,
                        isFloating: w.isFloating
                    };
                } else {
                    copyWins.push(w);
                }
            }
            nextMap[id] = copyWins;
        }
        if (moved) {
            nextMap[toWsId].push(moved);
            root.wsWindowsMap = nextMap;
            root.groupOccupiedCounts = root.computeGroupCounts(nextMap);
            root.modelVersion++;
        }
    }

    function closeWindow(winData) {
        if (!winData || !winData.address)
            return;
        const addr = winData.address;
        const nextMap = ({});
        let count = 0;
        for (let id = 1; id <= root.maxWorkspaces; id++) {
            const list = root.wsWindowsMap[id] || [];
            const copyWins = [];
            for (let j = 0; j < list.length; j++) {
                if (list[j].address !== addr) {
                    copyWins.push(list[j]);
                    count++;
                }
            }
            nextMap[id] = copyWins;
        }
        root.wsWindowsMap = nextMap;
        root.groupOccupiedCounts = root.computeGroupCounts(nextMap);
        root.totalWindows = count;
        root.modelVersion++;
        root.hoveredWinTitle = "";
        Hypr.dispatch(`closewindow address:${addr}`);
        refreshTimer.restart();
    }

    function optimisticSwapWindows(wsId: int, addrA: string, addrB: string) {
        if (!addrA || !addrB || addrA === addrB || wsId < 1 || wsId > root.maxWorkspaces)
            return;
        const list = root.wsWindowsMap[wsId] || [];
        let idxA = -1;
        let idxB = -1;
        for (let i = 0; i < list.length; i++) {
            if (list[i].address === addrA) idxA = i;
            if (list[i].address === addrB) idxB = i;
        }
        if (idxA < 0 || idxB < 0)
            return;

        const nextMap = ({});
        for (let id = 1; id <= root.maxWorkspaces; id++) {
            if (id !== wsId) {
                nextMap[id] = root.wsWindowsMap[id] || [];
                continue;
            }
            const copy = list.slice();
            const a = copy[idxA];
            const b = copy[idxB];
            copy[idxA] = {
                address: a.address,
                title: a.title,
                appClass: a.appClass,
                iconSource: a.iconSource,
                wsId: a.wsId,
                specialName: a.specialName || "",
                isFocused: a.isFocused,
                hasGeom: b.hasGeom,
                nx: b.nx,
                ny: b.ny,
                nw: b.nw,
                nh: b.nh,
                isFloating: a.isFloating
            };
            copy[idxB] = {
                address: b.address,
                title: b.title,
                appClass: b.appClass,
                iconSource: b.iconSource,
                wsId: b.wsId,
                specialName: b.specialName || "",
                isFocused: b.isFocused,
                hasGeom: a.hasGeom,
                nx: a.nx,
                ny: a.ny,
                nw: a.nw,
                nh: a.nh,
                isFloating: b.isFloating
            };
            nextMap[id] = copy;
        }
        root.wsWindowsMap = nextMap;
        root.modelVersion++;
    }

    function updateDropTarget(cardX: real, cardY: real) {
        root.dragHoverSpecialBtn = false;
        const sbtl = specialModeBtn.mapToItem(morphCard, 0, 0);
        if (specialModeBtn.visible && cardX >= sbtl.x && cardX <= sbtl.x + specialModeBtn.width && cardY >= sbtl.y && cardY <= sbtl.y + specialModeBtn.height) {
            root.dragHoverSpecialBtn = true;
            if (!root.specialMode) {
                root.dragTargetSpecial = "special";
                root.dragTargetWsId = -1;
            } else {
                root.dragTargetWsId = root.activeWsId;
                root.dragTargetSpecial = "";
            }
            root.dragTargetWinAddr = "";
            root.dragTargetWinTitle = "";
            return;
        }

        let matched = -1;
        let matchedSpecial = "";
        let matchedCard = null;
        for (let i = 0; i < wsRepeater.count; i++) {
            const card = wsRepeater.itemAt(i);
            if (!card || !card.visible)
                continue;
            const tl = card.mapToItem(morphCard, 0, 0);
            if (cardX >= tl.x && cardX <= tl.x + card.width && cardY >= tl.y && cardY <= tl.y + card.height) {
                matchedCard = card;
                if (card.isSpecialCard)
                    matchedSpecial = card.specialName;
                else
                    matched = card.wsId;
                break;
            }
        }
        root.dragTargetWsId = matched;
        root.dragTargetSpecial = matchedSpecial;

        let swapAddr = "";
        let swapTitle = "";
        if (matchedCard && !matchedCard.isSpecialCard && root.dragWin && matched === root.dragWin.wsId && matchedCard.tileRepeater) {
            const rep = matchedCard.tileRepeater;
            for (let j = 0; j < rep.count; j++) {
                const tile = rep.itemAt(j);
                if (!tile || tile.address === root.dragWin.address)
                    continue;
                const ttl = tile.mapToItem(morphCard, 0, 0);
                if (cardX >= ttl.x && cardX <= ttl.x + tile.width && cardY >= ttl.y && cardY <= ttl.y + tile.height) {
                    swapAddr = tile.address;
                    swapTitle = tile.title;
                    break;
                }
            }
        }
        root.dragTargetWinAddr = swapAddr;
        root.dragTargetWinTitle = swapTitle;
    }

    function finishDrag() {
        if (!root.dragActive)
            return;
        const win = root.dragWin;
        const targetWs = root.dragTargetWsId;
        const targetSpecial = root.dragTargetSpecial;
        const targetWinAddr = root.dragTargetWinAddr;
        root.dragActive = false;
        root.dragWin = null;
        root.dragTargetWsId = -1;
        root.dragTargetSpecial = "";
        root.dragHoverSpecialBtn = false;
        root.dragTargetWinAddr = "";
        root.dragTargetWinTitle = "";

        if (!win || !win.address)
            return;

        if (targetSpecial !== "") {
            if (targetSpecial !== (win.specialName || "")) {
                Hypr.dispatch(`movetoworkspacesilent special:${targetSpecial},address:${win.address}`);
                refreshTimer.restart();
            }
            return;
        }

        if (targetWs === win.wsId && targetWinAddr && targetWinAddr !== win.address) {
            const list = root.wsWindowsMap[win.wsId] || [];
            let targetWin = null;
            for (let i = 0; i < list.length; i++) {
                if (list[i].address === targetWinAddr) {
                    targetWin = list[i];
                    break;
                }
            }
            if (targetWin) {
                const srcCx = win.hasGeom ? (win.nx + win.nw * 0.5) : 0.5;
                const srcCy = win.hasGeom ? (win.ny + win.nh * 0.5) : 0.5;
                const dstCx = targetWin.hasGeom ? (targetWin.nx + targetWin.nw * 0.5) : 0.5;
                const dstCy = targetWin.hasGeom ? (targetWin.ny + targetWin.nh * 0.5) : 0.5;
                const dx = dstCx - srcCx;
                const dy = dstCy - srcCy;
                const dir = Math.abs(dx) >= Math.abs(dy) ? (dx >= 0 ? "r" : "l") : (dy >= 0 ? "d" : "u");

                root.optimisticSwapWindows(win.wsId, win.address, targetWinAddr);

                Visibilities.suppressFocusGrabClear = true;
                swapFocusGuardTimer.restart();

                const curWs = root.activeWsId;
                const isBgWs = win.wsId !== curWs && curWs > 0;
                const luaCode = isBgWs
                    ? `hl.config({ animations = { enabled = false } }); hl.dispatch(hl.dsp.focus({ window = 'address:${win.address}' })); hl.dispatch(hl.dsp.window.swap({ direction = '${dir}' })); hl.dispatch(hl.dsp.focus({ workspace = '${curWs}' }))`
                    : `hl.dispatch(hl.dsp.focus({ window = 'address:${win.address}' })); hl.dispatch(hl.dsp.window.swap({ direction = '${dir}' }))`;
                Quickshell.execDetached(["hyprctl", "eval", luaCode]);
                if (isBgWs)
                    reenableAnimTimer.restart();
                refreshTimer.restart();
            }
            return;
        }

        if (targetWs > 0 && targetWs !== win.wsId) {
            if (win.wsId > 0)
                root.optimisticMoveWindow(win.address, win.wsId, targetWs);
            Hypr.dispatch(`movetoworkspacesilent ${targetWs},address:${win.address}`);
            refreshTimer.restart();
        }
    }

    Timer {
        id: reenableAnimTimer
        interval: 60
        repeat: false
        onTriggered: Quickshell.execDetached(["hyprctl", "eval", "hl.config({ animations = { enabled = true } })"])
    }

    Timer {
        id: swapFocusGuardTimer
        interval: 220
        repeat: false
        onTriggered: Visibilities.suppressFocusGrabClear = false
    }

    Timer {
        id: refreshTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (root.active)
                root.rebuildModel();
        }
    }

    Timer {
        id: delayedIconRefreshTimer
        interval: 480
        repeat: false
        onTriggered: {
            if (root.active)
                root.rebuildModel();
        }
    }

    Connections {
        target: Hypr
        function onToplevelUpdateCounterChanged() {
            if (root.active) {
                root.rebuildModel();
                delayedIconRefreshTimer.restart();
            }
        }
        function onActiveWsIdChanged() {
            if (root.active)
                root.rebuildModel();
        }
    }

    Connections {
        target: Hypr.toplevels
        function onValuesChanged() {
            if (root.active) {
                root.rebuildModel();
                delayedIconRefreshTimer.restart();
            }
        }
    }

    Connections {
        target: Hypr.workspaces
        function onValuesChanged() {
            if (root.active)
                root.rebuildModel();
        }
    }

    Connections {
        target: Visibilities
        function onToggleWorkspaceOrganizer() {
            const focused = Hypr.focusedMonitor;
            if (!focused || !root.screen || focused.name === root.screen.name)
                root.toggle(root.sourcePillItem);
        }
    }

    FontMetrics {
        id: wsCardLabelMetrics
        font.family: Tokens.font.family.sans
        font.pointSize: Tokens.font.size.smaller
        font.weight: Font.DemiBold
    }

    readonly property real cardMargin: Tokens.padding.large
    readonly property int gridCols: 5
    readonly property real animatedCardW: Math.max(740, Math.min(960, root.width - 80))
    readonly property real cellWidth: (animatedCardW - cardMargin * 2 - 32) / 5
    readonly property real displayAspectH: Math.round(Math.max(54, (cellWidth - 10) * 9 / 16))
    readonly property real cardLabelH: Math.ceil(wsCardLabelMetrics.height)
    readonly property int expectedRows: root.specialMode ? Math.max(1, Math.ceil(root.specialWorkspaces.length / gridCols)) : 2
    readonly property real expectedGridH: expectedRows * (displayAspectH + 3 + cardLabelH + 10) + Math.max(0, expectedRows - 1) * 8
    readonly property real contentDesiredH: headerRow.implicitHeight + contentCol.spacing + expectedGridH + cardMargin * 2
    readonly property real animatedCardH: Math.max(240, contentDesiredH)

    readonly property bool launcherOpen: Boolean(root.visibilities && root.visibilities.launcher)
    readonly property bool launcherFocusedForWs: launcherOpen || Visibilities.targetWorkspaceForLaunch > 0 || Visibilities.targetSpecialWorkspaceForLaunch !== ""
    readonly property string barPosition: (Config.bar && Config.bar.position) ? Config.bar.position : "left"
    readonly property bool isClassicMode: Boolean(GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle === "classic")
    readonly property bool isHuggingMode: isClassicMode && !(Config.border ? Config.border.floating : true)
    readonly property bool isHorizontalBar: barPosition === "top" || barPosition === "bottom"
    readonly property bool opensRight: startX < root.width / 2

    readonly property real borderThickness: (Config && Config.border) ? Config.border.thickness : 0
    readonly property real drawerGap: isHuggingMode ? 0 : ((Config && Config.border && Config.border.gap !== undefined) ? Config.border.gap : 10)
    readonly property real safeLeft: (barPosition === "left" ? (bar ? bar.implicitWidth : 0) : borderThickness) + drawerGap
    readonly property real safeRight: (barPosition === "right" ? (bar ? bar.implicitWidth : 0) : borderThickness) + drawerGap
    readonly property real safeTop: (barPosition === "top" ? (bar ? bar.implicitHeight : 0) : borderThickness) + drawerGap
    readonly property real safeBottom: (barPosition === "bottom" ? (bar ? bar.implicitHeight : 0) : borderThickness) + drawerGap

    readonly property real endX: {
        if (!isHorizontalBar) {
            return barPosition === "left"
                ? safeLeft
                : (root.width - safeRight - animatedCardW);
        }
        return Math.max(
            safeLeft,
            Math.min(
                root.width - safeRight - animatedCardW,
                startX + (startW - animatedCardW) / 2
            )
        );
    }
    readonly property real endY: {
        if (launcherFocusedForWs)
            return safeTop;
        if (isHorizontalBar) {
            return barPosition === "top"
                ? safeTop
                : (root.height - safeBottom - animatedCardH);
        }
        return Math.max(
            safeTop,
            Math.min(
                root.height - safeBottom - animatedCardH,
                startY + (startH - animatedCardH) / 2
            )
        );
    }
    readonly property real slideHiddenX: isHorizontalBar ? endX : (opensRight ? (endX - animatedCardW - 6) : (endX + animatedCardW + 6))
    readonly property real slideHiddenY: isHorizontalBar ? (barPosition === "top" ? (endY - animatedCardH - 6) : (endY + animatedCardH + 6)) : endY

    function syncOrganizerBounds() {
        Visibilities.wsOrganizerBottomY = (root.active && !root.closingDown)
            ? (root.endY + root.animatedCardH)
            : 0;
    }

    onLauncherOpenChanged: {
        if (!launcherOpen) {
            Visibilities.targetWorkspaceForLaunch = -1;
            Visibilities.targetSpecialWorkspaceForLaunch = "";
        }
        syncOrganizerBounds();
    }
    onEndYChanged: syncOrganizerBounds()
    onAnimatedCardHChanged: syncOrganizerBounds()
    onActiveChanged: syncOrganizerBounds()
    onClosingDownChanged: syncOrganizerBounds()

    visible: active || morphAnimating
    z: 2000

    function syncSourceGeometry(): bool {
        if (!sourcePillItem || sourcePillItem.width <= 0 || sourcePillItem.height <= 0)
            return false;
        const anchor = root.parent ?? root;
        const p1 = sourcePillItem.mapToItem(anchor, 0, 0);
        const p2 = sourcePillItem.mapToItem(anchor, sourcePillItem.width, sourcePillItem.height);
        const s = (typeof sourcePillItem.scale === "number" && sourcePillItem.scale > 0.01) ? sourcePillItem.scale : 1.0;
        const w = Math.max(1, (p2.x - p1.x) / s);
        const h = Math.max(1, (p2.y - p1.y) / s);
        startW = w;
        startH = h;
        startX = (p1.x + p2.x) * 0.5 - w * 0.5;
        startY = (p1.y + p2.y) * 0.5 - h * 0.5;
        return true;
    }

    function open(pillItem, openSpecial) {
        if (!Visibilities.wsOrganizerEnabled)
            return;
        if (root.active && root.phase !== "closing")
            return;

        if (pillItem)
            sourcePillItem = pillItem;
        if (!syncSourceGeometry())
            return;

        root.dragActive = false;
        root.dragWin = null;
        root.dragTargetWsId = -1;
        root.dragTargetSpecial = "";
        root.dragHoverSpecialBtn = false;
        root.specialMode = Boolean(openSpecial);
        root.dragTargetWinAddr = "";
        root.dragTargetWinTitle = "";
        root.hoveredWinTitle = "";
        root.currentGroup = Math.max(0, Math.min(root.groupCount - 1, Math.floor((Math.max(1, root.activeWsId) - 1) / 10)));
        root.rebuildModel();

        const fromMidClose = root.phase === "closing";

        animGeneration++;
        openAnim.stop();
        closeAnim.stop();
        _runningGen = animGeneration;

        if (fromMidClose) {
            morphX = classicClip.x + morphCard.x;
            morphY = classicClip.y + morphCard.y;
            morphW = morphCard.width;
            morphH = morphCard.height;
            morphRadius = morphCard.radius;
        } else {
            if (isClassicMode) {
                morphX = slideHiddenX;
                morphY = slideHiddenY;
                morphW = animatedCardW;
                morphH = animatedCardH;
                morphRadius = endRadius;
                morphPillOpacity = 0.0;
                morphContentOpacity = 1.0;
            } else {
                morphX = startX;
                morphY = startY;
                morphW = startW;
                morphH = startH;
                morphRadius = startRadius;
                morphPillOpacity = 1.0;
                morphContentOpacity = 0.0;
            }
            morphProgress = 0.0;
        }

        isInterrupt = fromMidClose;
        targetX = root.endX;
        targetY = root.endY;
        targetW = root.animatedCardW;
        targetH = root.animatedCardH;
        targetR = root.endRadius;

        if (root.noAnimations) {
            morphX = targetX;
            morphY = targetY;
            morphW = targetW;
            morphH = targetH;
            morphRadius = targetR;
            morphPillOpacity = 0.0;
            morphContentOpacity = 1.0;
            morphProgress = 1.0;
            active = true;
            phase = "idle";
            return;
        }

        active = true;
        phase = "opening";
        openAnim.restart();
    }

    function expand(pillItem, openSpecial) {
        open(pillItem, openSpecial);
    }

    function toggle(pillItem, openSpecial) {
        if (root.active && root.phase !== "closing")
            collapse();
        else
            open(pillItem, openSpecial);
    }

    function collapse() {
        if ((!root.active && root.phase === "idle") || root.phase === "closing")
            return;

        root.dragActive = false;
        root.dragWin = null;
        root.dragTargetWsId = -1;
        root.dragTargetSpecial = "";
        root.dragHoverSpecialBtn = false;
        root.hoveredWinTitle = "";
        Visibilities.targetWorkspaceForLaunch = -1;
        Visibilities.targetSpecialWorkspaceForLaunch = "";
        Visibilities.wsOrganizerBottomY = 0;
        syncSourceGeometry();
        const fromMidOpen = root.phase === "opening";

        animGeneration++;
        openAnim.stop();
        closeAnim.stop();
        _runningGen = animGeneration;

        closeFromX = fromMidOpen ? morphX : (classicClip.x + morphCard.x);
        closeFromY = fromMidOpen ? morphY : (classicClip.y + morphCard.y);
        closeFromW = fromMidOpen ? morphW : morphCard.width;
        closeFromH = fromMidOpen ? morphH : morphCard.height;
        closeFromR = fromMidOpen ? morphRadius : morphCard.radius;
        closeT = 0.0;

        if (!fromMidOpen) {
            morphX = classicClip.x + morphCard.x;
            morphY = classicClip.y + morphCard.y;
            morphW = morphCard.width;
            morphH = morphCard.height;
            morphRadius = morphCard.radius;
            morphContentOpacity = 1.0;
            morphPillOpacity = 0.0;
            morphProgress = 1.0;
        }

        isInterrupt = fromMidOpen;
        targetX = root.startX;
        targetY = root.startY;
        targetW = root.startW;
        targetH = root.startH;
        targetR = root.startRadius;

        if (root.noAnimations) {
            active = false;
            phase = "idle";
            morphProgress = 0.0;
            morphContentOpacity = 0.0;
            morphPillOpacity = 0.0;
            return;
        }

        phase = "closing";
        closeAnim.restart();
    }

    function close() {
        collapse();
    }

    ParallelAnimation {
        id: openAnim

        NumberAnimation {
            target: root
            property: "morphX"
            to: root.targetX
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphY"
            to: root.targetY
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphW"
            to: root.targetW
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphH"
            to: root.targetH
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphRadius"
            to: root.targetR
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphProgress"
            to: 1.0
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphPillOpacity"
            to: 0.0
            duration: Math.max(1, Math.round(110 * root.speedScale))
            easing.type: Easing.OutQuad
        }
        SequentialAnimation {
            PauseAnimation { duration: root.isInterrupt ? 0 : Math.max(0, Math.round(105 * root.speedScale)) }
            NumberAnimation {
                target: root
                property: "morphContentOpacity"
                to: 1.0
                duration: Math.max(1, Math.round(250 * root.speedScale))
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
            }
        }

        onFinished: {
            if (root._runningGen !== root.animGeneration || root.phase !== "opening")
                return;
            root.morphPillOpacity = 0.0;
            root.morphContentOpacity = 1.0;
            root.morphProgress = 1.0;
            root.morphRadius = root.endRadius;
            root.isInterrupt = false;
            root.phase = "idle";
        }
    }

    FrameAnimation {
        running: root.closingDown
        onTriggered: root.syncSourceGeometry()
    }

    ParallelAnimation {
        id: closeAnim

        NumberAnimation {
            target: root
            property: "closeT"
            from: 0.0
            to: 1.0
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphProgress"
            to: 0.0
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphContentOpacity"
            to: root.isClassicMode ? 1.0 : 0.0
            duration: Math.max(1, Math.round(120 * root.speedScale))
            easing.type: Easing.InCubic
        }
        SequentialAnimation {
            PauseAnimation { duration: root.isInterrupt ? 0 : Math.max(0, Math.round(50 * root.speedScale)) }
            NumberAnimation {
                target: root
                property: "morphPillOpacity"
                to: root.isClassicMode ? 0.0 : 1.0
                duration: Math.max(1, Math.round(190 * root.speedScale))
                easing.type: Easing.OutCubic
            }
        }

        onFinished: {
            if (root._runningGen !== root.animGeneration || root.phase !== "closing")
                return;
            root.isInterrupt = false;
            root.phase = "idle";
            root.active = false;
            root.morphProgress = 0.0;
            root.dragActive = false;
            root.dragWin = null;
            root.dragTargetWsId = -1;
            root.dragTargetSpecial = "";
            root.dragHoverSpecialBtn = false;
            root.specialMode = false;
            root.hoveredWinTitle = "";
        }
    }

    // Outside click dismiss
    MouseArea {
        anchors.fill: parent
        enabled: root.active && !root.closingDown && !root.launcherOpen
        z: 0
        onClicked: mouse => {
            const cardX = classicClip.x + morphCard.x;
            const cardY = classicClip.y + morphCard.y;
            const insideCard = mouse.x >= cardX && mouse.x <= cardX + morphCard.width
                && mouse.y >= cardY && mouse.y <= cardY + morphCard.height;
            if (!insideCard)
                root.collapse();
        }
    }

    // Source WS pill hit-target: allows clicking pill anytime (mid-open, open, mid-close) to toggle/interrupt
    MouseArea {
        x: root.startX
        y: root.startY
        width: root.startW
        height: root.startH
        z: 100
        enabled: (root.active || root.morphAnimating) && !root.launcherOpen
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            mouse.accepted = true;
            root.toggle(root.sourcePillItem, root.specialMode);
        }
    }

    // Clip slide origin in classic mode
    Item {
        id: classicClip

        x: (root.isClassicMode && !root.isHorizontalBar && root.opensRight) ? root.endX : 0
        y: (root.isClassicMode && root.isHorizontalBar && root.barPosition === "top") ? root.endY : 0
        width: (root.isClassicMode && !root.isHorizontalBar)
            ? (root.opensRight ? Math.max(0, root.width - x) : Math.max(0, root.endX + root.animatedCardW))
            : root.width
        height: (root.isClassicMode && root.isHorizontalBar)
            ? (root.barPosition === "top" ? Math.max(0, root.height - y) : Math.max(0, root.endY + root.animatedCardH))
            : root.height
        clip: root.isClassicMode
        z: 1

        StyledRect {
            id: morphCard

            x: (root.closingDown ? root.lerp(root.closeFromX, root.isClassicMode ? root.slideHiddenX : root.startX, root.closeT) : (root.morphAnimating ? root.morphX : root.endX)) - classicClip.x
            Behavior on x {
                enabled: root.active && !root.morphAnimating
                Anim { type: Anim.DefaultSpatial }
            }
            y: (root.closingDown ? root.lerp(root.closeFromY, root.isClassicMode ? root.slideHiddenY : root.startY, root.closeT) : (root.morphAnimating ? root.morphY : root.endY)) - classicClip.y
            Behavior on y {
                enabled: root.active && !root.morphAnimating
                Anim { type: Anim.DefaultSpatial }
            }
            width: root.closingDown ? root.lerp(root.closeFromW, root.isClassicMode ? root.closeFromW : root.startW, root.closeT) : (root.morphAnimating ? root.morphW : root.animatedCardW)
            height: root.closingDown ? root.lerp(root.closeFromH, root.isClassicMode ? root.closeFromH : root.startH, root.closeT) : (root.morphAnimating ? root.morphH : root.animatedCardH)
            Behavior on height {
                enabled: root.active && !root.morphAnimating
                Anim { type: Anim.DefaultSpatial }
            }
            radius: root.closingDown ? root.lerp(root.closeFromR, root.isClassicMode ? root.endRadius : root.startRadius, root.closeT) : (root.morphAnimating ? root.morphRadius : root.endRadius)
            opacity: root.isClassicMode ? Math.max(0.0, Math.min(1.0, root.morphProgress * 1.35)) : 1.0
            color: "transparent"
            border.width: 0
            border.color: "transparent"
            clip: true
            z: 1

            // Swallow card background clicks
            MouseArea {
                anchors.fill: parent
                z: 0
            }

            // In-flight click absorber: clicking shrinking card during collapse interrupts and re-opens
            MouseArea {
                z: 99
                anchors.fill: parent
                enabled: root.closingDown
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    mouse.accepted = true;
                    root.open(root.sourcePillItem, root.specialMode);
                }
            }

            // Pill Echo during start/end of morph matching actual WS pill
            StyledRect {
                anchors.fill: parent
                radius: morphCard.radius
                visible: root.morphPillOpacity > 0.01
                opacity: root.morphPillOpacity
                color: Colours.palette.m3surfaceContainerHigh
                border.width: 0
                border.color: "transparent"
                z: 1

                readonly property int shownCount: Math.max(1, Math.min(5, (Config.bar && Config.bar.workspaces) ? Config.bar.workspaces.shown : 5))
                readonly property int activeSlot: ((Math.max(1, root.activeWsId) - 1) % shownCount)

                Grid {
                    anchors.centerIn: parent
                    columns: root.isHorizontalBar ? parent.shownCount : 1
                    rows: root.isHorizontalBar ? 1 : parent.shownCount
                    spacing: Tokens.spacing.small

                    Repeater {
                        model: parent.parent.shownCount

                        delegate: StyledRect {
                            required property int index
                            readonly property bool isCurrent: index === parent.parent.activeSlot

                            width: isCurrent
                                ? (root.isHorizontalBar ? Math.round(Tokens.font.size.small * 2.1) : Math.round(Tokens.font.size.small * 0.9))
                                : Math.round(Tokens.font.size.small * 0.65)
                            height: isCurrent
                                ? (root.isHorizontalBar ? Math.round(Tokens.font.size.small * 0.9) : Math.round(Tokens.font.size.small * 2.1))
                                : Math.round(Tokens.font.size.small * 0.65)
                            radius: Math.min(width, height) / 2
                            color: isCurrent
                                ? Colours.palette.m3primary
                                : Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.45)
                            border.width: 0
                            border.color: "transparent"
                        }
                    }
                }
            }

            // Main 5x2 Workspace Display Skeleton Grid
            ColumnLayout {
                id: contentCol

                anchors.fill: parent
                anchors.margins: root.cardMargin
                spacing: 10
                visible: root.morphContentOpacity > 0.01
                opacity: root.morphContentOpacity
                z: 2

                // Header with Top-Left 10-Group Dial
                RowLayout {
                    id: headerRow
                    Layout.fillWidth: true
                    spacing: 10

                    StyledText {
                        visible: !root.specialMode && Visibilities.wsOrganizerShowGroupDial && root.groupCount > 1
                        text: qsTr("GROUP")
                        font.weight: Font.Medium
                        font.letterSpacing: 0.6
                        textPointSize: Tokens.font.size.smaller - 1
                        color: Colours.palette.m3onSurfaceVariant
                        Layout.alignment: Qt.AlignVCenter
                    }

                    StyledRect {
                        id: groupDial
                        visible: !root.specialMode && Visibilities.wsOrganizerShowGroupDial && root.groupCount > 1

                        property int hoveredTick: -1
                        readonly property int curOccCount: (root.currentGroup >= 0 && root.currentGroup < root.groupOccupiedCounts.length)
                            ? root.groupOccupiedCounts[root.currentGroup]
                            : 0

                        Layout.preferredWidth: dialRow.implicitWidth + 8
                        Layout.preferredHeight: 34
                        radius: 17
                        color: Colours.palette.m3surfaceContainerHigh
                        border.width: 0
                        border.color: "transparent"

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            onWheel: wheel => {
                                if (wheel.angleDelta.y > 0)
                                    root.currentGroup = Math.max(0, root.currentGroup - 1);
                                else if (wheel.angleDelta.y < 0)
                                    root.currentGroup = Math.min(root.groupCount - 1, root.currentGroup + 1);
                            }
                        }

                        Row {
                            id: dialRow
                            anchors.centerIn: parent
                            spacing: 10

                            // Rotating M3 Cookie Medallion with upright group index
                            Item {
                                width: 26
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter

                                MaterialShape {
                                    anchors.fill: parent
                                    shape: MaterialShape.Cookie9Sided
                                    color: Colours.palette.m3primary
                                    strokeColor: "transparent"
                                    strokeWidth: 0
                                    rotation: root.currentGroup * 36
                                    scale: vernierArea.pressed ? 0.92 : 1.0

                                    Behavior on rotation { Anim { type: Anim.FastSpatial } }
                                    Behavior on scale { Anim { type: Anim.FastSpatial } }
                                }

                                StyledText {
                                    anchors.centerIn: parent
                                    text: String(root.currentGroup + 1)
                                    font.weight: Font.Bold
                                    textPointSize: Tokens.font.size.smaller
                                    color: Colours.palette.m3onPrimary
                                }
                            }

                            // Precision Vernier Wave Scrubber
                            Item {
                                id: vernierBox
                                width: 108
                                height: 24
                                anchors.verticalCenter: parent.verticalCenter

                                Row {
                                    id: tickRow
                                    anchors.centerIn: parent
                                    spacing: 8

                                    Repeater {
                                        id: tickRepeater
                                        model: root.groupCount

                                        delegate: Item {
                                            id: tickSlot
                                            required property int index

                                            readonly property bool isSelected: root.currentGroup === index
                                            readonly property int occCount: (index >= 0 && index < root.groupOccupiedCounts.length)
                                                ? root.groupOccupiedCounts[index]
                                                : 0
                                            readonly property int hoverDist: groupDial.hoveredTick >= 0
                                                ? Math.abs(groupDial.hoveredTick - index)
                                                : 99
                                            readonly property real baseH: isSelected ? 16 : (occCount > 0 ? 11 : 6)
                                            readonly property real waveH: hoverDist === 0
                                                ? Math.max(baseH, 15)
                                                : (hoverDist === 1 ? Math.max(baseH, 10) : baseH)

                                            width: 3
                                            height: 22

                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                y: 0
                                                width: 3
                                                height: 3
                                                radius: 1.5
                                                color: Colours.palette.m3primary
                                                visible: !tickSlot.isSelected && tickSlot.occCount > 0
                                            }

                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.bottom: parent.bottom
                                                anchors.bottomMargin: 2
                                                width: tickSlot.isSelected ? 3 : 2.5
                                                height: tickSlot.waveH
                                                radius: width / 2
                                                color: tickSlot.isSelected
                                                    ? Colours.palette.m3primary
                                                    : (tickSlot.occCount > 0
                                                        ? Qt.alpha(Colours.palette.m3primary, 0.65)
                                                        : (tickSlot.hoverDist === 0
                                                            ? Colours.palette.m3onSurface
                                                            : Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.30)))

                                                Behavior on height { Anim { type: Anim.FastSpatial } }
                                                Behavior on color { CAnim { duration: Tokens.anim.durations.small } }
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: vernierArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.SizeHorCursor
                                    preventStealing: true

                                    function indexForX(px) {
                                        return Math.max(0, Math.min(root.groupCount - 1, Math.floor((px / Math.max(1, width)) * root.groupCount)));
                                    }

                                    onPressed: mouse => {
                                        const idx = indexForX(mouse.x);
                                        groupDial.hoveredTick = idx;
                                        root.currentGroup = idx;
                                    }
                                    onPositionChanged: mouse => {
                                        const idx = indexForX(mouse.x);
                                        groupDial.hoveredTick = idx;
                                        if (pressed)
                                            root.currentGroup = idx;
                                    }
                                    onExited: groupDial.hoveredTick = -1
                                }
                            }

                            // Concentric Tonal Range + Count Readout Pill (17 - 4 = 13)
                            StyledRect {
                                id: readoutPill
                                anchors.verticalCenter: parent.verticalCenter
                                width: readoutContent.implicitWidth + 18
                                height: 26
                                radius: 13
                                color: Colours.palette.m3surfaceContainerHighest
                                border.width: 0
                                border.color: "transparent"

                                Behavior on width { Anim { type: Anim.FastSpatial } }

                                Row {
                                    id: readoutContent
                                    anchors.centerIn: parent
                                    spacing: 7

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4

                                        StyledText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: qsTr("WS")
                                            font.weight: Font.Medium
                                            textPointSize: Tokens.font.size.smaller - 1
                                            color: Colours.palette.m3onSurfaceVariant
                                        }

                                        StyledText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: qsTr("%1–%2").arg(root.currentGroup * 10 + 1).arg(root.currentGroup * 10 + 10)
                                            font.weight: Font.DemiBold
                                            textPointSize: Tokens.font.size.smaller
                                            color: Colours.palette.m3onSurface
                                        }
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 1
                                        height: 10
                                        radius: 0.5
                                        color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.28)
                                        visible: groupDial.curOccCount > 0
                                    }

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4
                                        visible: groupDial.curOccCount > 0

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 5
                                            height: 5
                                            radius: 2.5
                                            color: Colours.palette.m3primary
                                        }

                                        StyledText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: String(groupDial.curOccCount)
                                            font.weight: Font.DemiBold
                                            textPointSize: Tokens.font.size.smaller
                                            color: Colours.palette.m3primary
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        id: quickJumpRow
                        visible: !root.specialMode && Visibilities.wsOrganizerShowGroupDial && root.groupCount > 1
                        spacing: 4

                        Repeater {
                            model: root.groupCount

                            delegate: StyledRect {
                                id: quickJumpChip
                                required property int index

                                readonly property int occCount: (index >= 0 && index < root.groupOccupiedCounts.length)
                                    ? root.groupOccupiedCounts[index]
                                    : 0

                                visible: index !== root.currentGroup && occCount > 0
                                width: jumpContentRow.implicitWidth + 14
                                height: 26
                                radius: 13
                                color: jumpHover.hovered ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHigh
                                border.width: 0
                                border.color: "transparent"

                                Behavior on color { CAnim { duration: Tokens.anim.durations.small } }

                                HoverHandler { id: jumpHover }

                                StateLayer {
                                    anchors.fill: parent
                                    radius: 13
                                    color: Colours.palette.m3primary
                                    onClicked: root.currentGroup = quickJumpChip.index
                                }

                                Row {
                                    id: jumpContentRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: Colours.palette.m3primary
                                    }

                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: qsTr("%1–%2").arg(quickJumpChip.index * 10 + 1).arg(quickJumpChip.index * 10 + 10)
                                        textPointSize: Tokens.font.size.smaller
                                        color: jumpHover.hovered ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                                    }
                                }
                            }
                        }
                    }

                    StyledRect {
                        id: specialModeBtn

                        readonly property bool isDropTarget: root.dragActive && root.dragHoverSpecialBtn

                        Layout.preferredWidth: specialBtnRow.implicitWidth + 18
                        Layout.preferredHeight: 34
                        radius: 17
                        border.width: 0
                        border.color: "transparent"
                        scale: isDropTarget ? 1.05 : 1.0
                        color: isDropTarget
                            ? Colours.palette.m3primary
                            : (root.specialMode
                                ? Colours.palette.m3tertiaryContainer
                                : (specialBtnHover.hovered ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh))

                        Behavior on width { Anim { type: Anim.FastSpatial } }
                        Behavior on scale { Anim { type: Anim.FastSpatial } }
                        Behavior on color { CAnim { duration: Tokens.anim.durations.small } }

                        HoverHandler { id: specialBtnHover }

                        StateLayer {
                            anchors.fill: parent
                            radius: 17
                            color: root.specialMode ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3tertiary
                            onClicked: root.specialMode = !root.specialMode
                        }

                        Row {
                            id: specialBtnRow
                            anchors.centerIn: parent
                            spacing: 6

                            MaterialIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.specialMode ? "grid_view" : "auto_awesome"
                                iconPointSize: 15
                                color: specialModeBtn.isDropTarget
                                    ? Colours.palette.m3onPrimary
                                    : (root.specialMode ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3tertiary)
                            }

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.specialMode ? qsTr("Workspaces") : qsTr("Special")
                                font.weight: Font.DemiBold
                                textPointSize: Tokens.font.size.smaller
                                color: specialModeBtn.isDropTarget
                                    ? Colours.palette.m3onPrimary
                                    : (root.specialMode ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurface)
                            }

                            StyledRect {
                                width: Math.max(16, spCountTxt.implicitWidth + 6)
                                height: 16
                                radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: specialModeBtn.isDropTarget
                                    ? Qt.alpha(Colours.palette.m3onPrimary, 0.22)
                                    : (root.specialMode ? Qt.alpha(Colours.palette.m3onTertiaryContainer, 0.16) : Colours.palette.m3tertiaryContainer)
                                border.width: 0
                                border.color: "transparent"
                                visible: !root.specialMode && root.totalSpecialWindows > 0

                                StyledText {
                                    id: spCountTxt
                                    anchors.centerIn: parent
                                    text: String(root.totalSpecialWindows)
                                    font.weight: Font.DemiBold
                                    textPointSize: Tokens.font.size.smaller - 1
                                    color: specialModeBtn.isDropTarget ? Colours.palette.m3onPrimary : Colours.palette.m3onTertiaryContainer
                                }
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.dragActive
                            ? (root.dragHoverSpecialBtn && root.specialMode
                                ? qsTr("Move to workspace %1").arg(root.activeWsId)
                                : (root.dragTargetSpecial
                                    ? qsTr("Drop into special:%1").arg(root.dragTargetSpecial)
                                    : (root.dragTargetWinTitle
                                        ? qsTr("Swap with %1").arg(root.dragTargetWinTitle)
                                        : qsTr("Drop onto workspace %1").arg(root.dragTargetWsId > 0 ? root.dragTargetWsId : "…"))))
                            : (Visibilities.targetSpecialWorkspaceForLaunch !== ""
                                ? qsTr("Select an app below to open in special:%1").arg(Visibilities.targetSpecialWorkspaceForLaunch)
                                : (Visibilities.targetWorkspaceForLaunch > 0
                                    ? qsTr("Select an app below to open in Workspace %1").arg(Visibilities.targetWorkspaceForLaunch)
                                    : (root.hoveredWinTitle ? root.hoveredWinTitle : "")))
                        opacity: text.length > 0 ? 1.0 : 0.0
                        textPointSize: Tokens.font.size.smaller
                        color: (root.dragActive || Visibilities.targetWorkspaceForLaunch > 0 || Visibilities.targetSpecialWorkspaceForLaunch !== "" || root.hoveredWinTitle)
                            ? Colours.palette.m3primary
                            : Colours.palette.m3onSurfaceVariant

                        Behavior on opacity { Anim { type: Anim.FastEffects } }
                    }

                    StyledRect {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: 15
                        color: closeBtnHover.hovered ? Colours.palette.m3surfaceContainerHighest : "transparent"
                        border.width: 0
                        border.color: "transparent"

                        HoverHandler { id: closeBtnHover }

                        StateLayer {
                            anchors.fill: parent
                            radius: 15
                            color: Colours.palette.m3onSurface
                            onClicked: root.collapse()
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "close"
                            iconPointSize: 16
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }
                }

                // 5x2 Grid of Workspace Display Skeletons (no scroll; full view)
                GridLayout {
                    id: wsGrid

                    Layout.fillWidth: true
                    columns: root.gridCols
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        id: wsRepeater
                        model: root.specialMode ? root.specialWorkspaces.length : root.workspaceCount

                        delegate: StyledRect {
                            id: wsCard

                            required property int index

                            readonly property bool isSpecialCard: root.specialMode
                            readonly property var specialObj: (isSpecialCard && index >= 0 && index < root.specialWorkspaces.length)
                                ? root.specialWorkspaces[index]
                                : null
                            readonly property string specialName: specialObj ? specialObj.name : ""
                            readonly property int wsId: isSpecialCard ? -1 : (root.currentGroup * 10 + index + 1)
                            readonly property bool isActiveWs: isSpecialCard
                                ? Boolean(specialObj && specialObj.active)
                                : (wsId === root.activeWsId)
                            readonly property bool isDropTarget: root.dragActive && (isSpecialCard
                                ? (root.dragTargetSpecial === specialName && (!root.dragWin || root.dragWin.specialName !== specialName))
                                : (root.dragTargetWsId === wsId && (!root.dragWin || root.dragWin.wsId !== wsId)))
                            readonly property alias tileRepeater: tileRepeater

                            ListModel {
                                id: tileListModel
                            }

                            function syncTiles() {
                                const incoming = isSpecialCard
                                    ? (root.specialWindowsMap[wsCard.specialName] || [])
                                    : (root.wsWindowsMap[wsCard.wsId] || []);
                                const wanted = ({});
                                for (let i = 0; i < incoming.length; i++)
                                    wanted[incoming[i].address] = incoming[i];

                                for (let i = tileListModel.count - 1; i >= 0; i--) {
                                    if (!wanted[tileListModel.get(i).address])
                                        tileListModel.remove(i);
                                }

                                for (let j = 0; j < incoming.length; j++) {
                                    const w = incoming[j];
                                    let foundIdx = -1;
                                    for (let k = 0; k < tileListModel.count; k++) {
                                        if (tileListModel.get(k).address === w.address) {
                                            foundIdx = k;
                                            break;
                                        }
                                    }
                                    if (foundIdx >= 0) {
                                        const cur = tileListModel.get(foundIdx);
                                        if (cur.title !== w.title)
                                            tileListModel.setProperty(foundIdx, "title", w.title);
                                        if (cur.iconSource !== w.iconSource)
                                            tileListModel.setProperty(foundIdx, "iconSource", w.iconSource);
                                        if (cur.appClass !== w.appClass)
                                            tileListModel.setProperty(foundIdx, "appClass", w.appClass);
                                        if (cur.wsId !== w.wsId)
                                            tileListModel.setProperty(foundIdx, "wsId", w.wsId);
                                        if (cur.specialName !== w.specialName)
                                            tileListModel.setProperty(foundIdx, "specialName", w.specialName);
                                        if (cur.isFocused !== w.isFocused)
                                            tileListModel.setProperty(foundIdx, "isFocused", w.isFocused);
                                        if (cur.hasGeom !== w.hasGeom)
                                            tileListModel.setProperty(foundIdx, "hasGeom", w.hasGeom);
                                        if (cur.nx !== w.nx)
                                            tileListModel.setProperty(foundIdx, "nx", w.nx);
                                        if (cur.ny !== w.ny)
                                            tileListModel.setProperty(foundIdx, "ny", w.ny);
                                        if (cur.nw !== w.nw)
                                            tileListModel.setProperty(foundIdx, "nw", w.nw);
                                        if (cur.nh !== w.nh)
                                            tileListModel.setProperty(foundIdx, "nh", w.nh);
                                        if (cur.isFloating !== w.isFloating)
                                            tileListModel.setProperty(foundIdx, "isFloating", w.isFloating);
                                    } else {
                                        tileListModel.append(w);
                                    }
                                }
                            }

                            Component.onCompleted: syncTiles()

                            Connections {
                                target: root
                                function onModelVersionChanged() {
                                    wsCard.syncTiles();
                                }
                                function onCurrentGroupChanged() {
                                    wsCard.syncTiles();
                                }
                                function onSpecialModeChanged() {
                                    wsCard.syncTiles();
                                }
                            }

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: wsCardCol.implicitHeight + 10
                            radius: 14
                            border.width: 0
                            border.color: "transparent"
                            scale: isDropTarget ? 1.02 : 1.0
                            color: isDropTarget
                                ? Qt.alpha(Colours.palette.m3primary, 0.30)
                                : (isActiveWs
                                    ? Qt.alpha(wsCard.isSpecialCard ? Colours.palette.m3tertiary : Colours.palette.m3primary, 0.18)
                                    : (wsCardHover.hovered
                                        ? Colours.palette.m3surfaceContainerHighest
                                        : (tileListModel.count > 0
                                            ? Colours.palette.m3surfaceContainerHigh
                                            : Colours.palette.m3surfaceContainer)))

                            Behavior on color { CAnim { duration: Tokens.anim.durations.small } }
                            Behavior on scale { Anim { type: Anim.FastSpatial } }

                            HoverHandler { id: wsCardHover }

                            // Clicking card body switches to / toggles this workspace
                            StateLayer {
                                anchors.fill: parent
                                radius: wsCard.radius
                                color: wsCard.isSpecialCard ? Colours.palette.m3tertiary : Colours.palette.m3primary
                                onClicked: {
                                    if (wsCard.isSpecialCard)
                                        Hypr.dispatch(`togglespecialworkspace ${wsCard.specialName}`);
                                    else
                                        Hypr.dispatch(`workspace ${wsCard.wsId}`);
                                    root.collapse();
                                }
                            }

                            ColumnLayout {
                                id: wsCardCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 5
                                spacing: 3

                                // 16:9 Mini Display Skeleton Container (concentric: 14 - 5 = 9)
                                StyledRect {
                                    id: miniDisplay
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(Math.max(54, width * 9 / 16))
                                    radius: 9
                                    border.width: 0
                                    border.color: "transparent"
                                    color: Colours.palette.m3surfaceContainerLowest
                                    clip: true

                                    // Interactive + button on empty workspace -> open launcher below targeting this WS
                                    StyledRect {
                                        visible: Visibilities.wsOrganizerShowAddButton && tileListModel.count === 0
                                        anchors.centerIn: parent
                                        width: 34
                                        height: 34
                                        radius: 17
                                        color: wsCard.isDropTarget
                                            ? Qt.alpha(Colours.palette.m3primary, 0.28)
                                            : (addBtnHover.hovered
                                                ? Qt.alpha(Colours.palette.m3primary, 0.20)
                                                : "transparent")
                                        border.width: 0
                                        border.color: "transparent"
                                        z: 2

                                        Behavior on color { CAnim { duration: Tokens.anim.durations.small } }

                                        HoverHandler { id: addBtnHover }

                                        StateLayer {
                                            anchors.fill: parent
                                            radius: 17
                                            color: Colours.palette.m3primary
                                            onClicked: {
                                                if (wsCard.isSpecialCard) {
                                                    Visibilities.targetWorkspaceForLaunch = -1;
                                                    Visibilities.targetSpecialWorkspaceForLaunch = wsCard.specialName;
                                                } else {
                                                    Visibilities.targetSpecialWorkspaceForLaunch = "";
                                                    Visibilities.targetWorkspaceForLaunch = wsCard.wsId;
                                                }
                                                root.syncOrganizerBounds();
                                                if (root.visibilities)
                                                    root.visibilities.launcher = true;
                                            }
                                        }

                                        MaterialIcon {
                                            anchors.centerIn: parent
                                            text: "add"
                                            iconPointSize: 18
                                            opacity: (wsCardHover.hovered || addBtnHover.hovered || wsCard.isDropTarget) ? 1.0 : 0.28
                                            color: (wsCard.isDropTarget || addBtnHover.hovered)
                                                ? Colours.palette.m3primary
                                                : Colours.palette.m3onSurfaceVariant

                                            Behavior on opacity { Anim { type: Anim.FastEffects } }
                                        }
                                    }

                                    // Tiled App Skeleton Stage inside mini display
                                    Item {
                                        id: tileStage
                                        anchors.fill: parent
                                        anchors.margins: 3

                                        readonly property var tileRects: root.computeDwindleTiles(
                                            tileListModel.count,
                                            width,
                                            height,
                                            3
                                        )

                                        Repeater {
                                            id: tileRepeater
                                            model: tileListModel

                                            delegate: StyledRect {
                                                id: winTile

                                                required property string address
                                                required property string title
                                                required property string appClass
                                                required property string iconSource
                                                required property int wsId
                                                required property string specialName
                                                required property bool isFocused
                                                required property bool hasGeom
                                                required property real nx
                                                required property real ny
                                                required property real nw
                                                required property real nh
                                                required property bool isFloating
                                                required property int index

                                                readonly property var geom: (index >= 0 && index < tileStage.tileRects.length)
                                                    ? tileStage.tileRects[index]
                                                    : { x: 0, y: 0, w: tileStage.width, h: tileStage.height }
                                                readonly property bool beingDragged: root.dragActive && root.dragWin && root.dragWin.address === address
                                                readonly property bool isSwapTarget: root.dragActive && root.dragTargetWinAddr === address && !beingDragged
                                                property bool _ready: false
                                                Component.onCompleted: Qt.callLater(() => { _ready = true; })

                                                x: hasGeom ? Math.round(nx * tileStage.width + 1) : geom.x
                                                y: hasGeom ? Math.round(ny * tileStage.height + 1) : geom.y
                                                width: hasGeom ? Math.max(6, Math.round((nx + nw) * tileStage.width - 1) - x) : geom.w
                                                height: hasGeom ? Math.max(6, Math.round((ny + nh) * tileStage.height - 1) - y) : geom.h
                                                z: isFloating ? 5 : 1
                                                radius: Math.max(4, Math.min(7, Math.floor(Math.min(width, height) * 0.16)))
                                                border.width: 0
                                                border.color: "transparent"
                                                scale: beingDragged ? 0.94 : (isSwapTarget ? 0.96 : ((_ready || root.morphAnimating) ? 1.0 : 0.88))
                                                opacity: beingDragged ? 0.28 : ((_ready || root.morphAnimating) ? 1.0 : 0.0)
                                                color: isSwapTarget
                                                    ? Qt.alpha(Colours.palette.m3primary, 0.36)
                                                    : (isFocused
                                                        ? Qt.alpha(Colours.palette.m3primary, 0.28)
                                                        : (tileHover.hovered ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh))

                                                Behavior on x { enabled: winTile._ready && !root.morphAnimating; Anim { type: Anim.DefaultSpatial } }
                                                Behavior on y { enabled: winTile._ready && !root.morphAnimating; Anim { type: Anim.DefaultSpatial } }
                                                Behavior on width { enabled: winTile._ready && !root.morphAnimating; Anim { type: Anim.DefaultSpatial } }
                                                Behavior on height { enabled: winTile._ready && !root.morphAnimating; Anim { type: Anim.DefaultSpatial } }
                                                Behavior on scale { enabled: !root.morphAnimating; Anim { type: Anim.FastSpatial } }
                                                Behavior on color { CAnim { duration: Tokens.anim.durations.small } }
                                                Behavior on opacity { enabled: !root.morphAnimating; Anim { type: Anim.FastEffects } }

                                                HoverHandler {
                                                    id: tileHover
                                                    onHoveredChanged: {
                                                        if (hovered)
                                                            root.hoveredWinTitle = winTile.title;
                                                        else if (root.hoveredWinTitle === winTile.title)
                                                            root.hoveredWinTitle = "";
                                                    }
                                                }

                                                IconImage {
                                                    anchors.centerIn: parent
                                                    width: Math.min(28, Math.max(14, Math.floor(Math.min(winTile.width, winTile.height) * 0.52)))
                                                    height: width
                                                    source: winTile.iconSource
                                                    asynchronous: true
                                                    smooth: true
                                                }

                                                MouseArea {
                                                    id: tileMouse

                                                    anchors.fill: parent
                                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                    cursorShape: root.dragActive ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                                    property real pressX: 0
                                                    property real pressY: 0
                                                    property int pressBtn: Qt.NoButton
                                                    property bool movedPastThreshold: false

                                                    onPressed: mouse => {
                                                        pressX = mouse.x;
                                                        pressY = mouse.y;
                                                        pressBtn = mouse.button;
                                                        movedPastThreshold = false;
                                                    }

                                                    onPositionChanged: mouse => {
                                                        if (!pressed || pressBtn !== Qt.LeftButton)
                                                            return;
                                                        const dx = mouse.x - pressX;
                                                        const dy = mouse.y - pressY;
                                                        if (!movedPastThreshold && (dx * dx + dy * dy) > 36) {
                                                            movedPastThreshold = true;
                                                            root.dragWin = {
                                                                address: winTile.address,
                                                                title: winTile.title,
                                                                appClass: winTile.appClass,
                                                                iconSource: winTile.iconSource,
                                                                wsId: winTile.wsId,
                                                                specialName: winTile.specialName,
                                                                isFocused: winTile.isFocused,
                                                                hasGeom: winTile.hasGeom,
                                                                nx: winTile.nx,
                                                                ny: winTile.ny,
                                                                nw: winTile.nw,
                                                                nh: winTile.nh,
                                                                isFloating: winTile.isFloating
                                                            };
                                                            root.dragActive = true;
                                                        }
                                                        if (movedPastThreshold && root.dragActive) {
                                                            const p = tileMouse.mapToItem(morphCard, mouse.x, mouse.y);
                                                            root.dragX = p.x;
                                                            root.dragY = p.y;
                                                            root.updateDropTarget(p.x, p.y);
                                                        }
                                                    }

                                                    onReleased: mouse => {
                                                        const winSnap = {
                                                            address: winTile.address,
                                                            title: winTile.title,
                                                            appClass: winTile.appClass,
                                                            iconSource: winTile.iconSource,
                                                            wsId: winTile.wsId,
                                                            specialName: winTile.specialName,
                                                            isFocused: winTile.isFocused
                                                        };
                                                        if (pressBtn === Qt.RightButton) {
                                                            if (mouse.x >= 0 && mouse.x <= width && mouse.y >= 0 && mouse.y <= height)
                                                                root.closeWindow(winSnap);
                                                        } else if (movedPastThreshold && root.dragActive) {
                                                            const p = tileMouse.mapToItem(morphCard, mouse.x, mouse.y);
                                                            root.updateDropTarget(p.x, p.y);
                                                            root.finishDrag();
                                                        } else if (winSnap.address) {
                                                            if (winSnap.specialName && !wsCard.isActiveWs)
                                                                Hypr.dispatch(`togglespecialworkspace ${winSnap.specialName}`);
                                                            Hypr.dispatch(`focuswindow address:${winSnap.address}`);
                                                            root.collapse();
                                                        }
                                                        movedPastThreshold = false;
                                                        pressBtn = Qt.NoButton;
                                                    }

                                                    onCanceled: {
                                                        if (root.dragActive) {
                                                            root.dragActive = false;
                                                            root.dragWin = null;
                                                            root.dragTargetWsId = -1;
                                                            root.dragTargetWinAddr = "";
                                                            root.dragTargetWinTitle = "";
                                                        }
                                                        movedPastThreshold = false;
                                                        pressBtn = Qt.NoButton;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Compact label below display skeleton
                                StyledText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: wsCard.isSpecialCard
                                        ? (wsCard.specialName ? (wsCard.specialName.charAt(0).toUpperCase() + wsCard.specialName.slice(1)) : "")
                                        : String(wsCard.wsId)
                                    font.weight: wsCard.isActiveWs ? Font.DemiBold : Font.Medium
                                    textPointSize: Tokens.font.size.smaller
                                    color: wsCard.isActiveWs
                                        ? (wsCard.isSpecialCard ? Colours.palette.m3tertiary : Colours.palette.m3primary)
                                        : (tileListModel.count > 0 ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant)
                                }
                            }
                        }
                    }
                }
            }

            // Floating Drag Ghost following pointer inside morphCard
            StyledRect {
                id: dragGhost

                visible: root.dragActive && root.dragWin !== null
                x: Math.max(8, Math.min(morphCard.width - width - 8, root.dragX - width * 0.5))
                y: Math.max(8, Math.min(morphCard.height - height - 8, root.dragY - height * 0.5))
                width: Math.min(200, ghostRow.implicitWidth + 18)
                height: 34
                radius: 10
                scale: root.dragActive ? 1.04 : 0.92
                Behavior on scale { Anim { type: Anim.FastSpatial } }
                color: Colours.palette.m3primaryContainer
                border.width: 0
                border.color: "transparent"
                z: 100

                RowLayout {
                    id: ghostRow
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 9
                    spacing: 7

                    IconImage {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        Layout.alignment: Qt.AlignVCenter
                        source: root.dragWin ? root.dragWin.iconSource : ""
                        smooth: true
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        text: root.dragWin ? root.dragWin.title : ""
                        elide: Text.ElideRight
                        font.weight: Font.Medium
                        textPointSize: Tokens.font.size.smaller
                        color: Colours.palette.m3onPrimaryContainer
                    }
                }
            }
        }
    }
}
