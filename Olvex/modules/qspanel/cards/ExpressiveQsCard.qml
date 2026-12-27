import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Olvex.Config
import qs.components
import qs.components.controls
import qs.components.icons
import qs.services
import qs.utils
import qs.modules.bar.popouts as BarPopouts
import qs.modules.settings

// Android 16 / Material 3 Expressive Quick Settings Card
// Zones: Header + Paginated 4-Col Reflow Grid + Meta Strip + Dual Sliders + Dynamic Footer
// Plus inline Edit Mode with live reflow, 1x1 <-> 2x1 handle drag resize, reorder, add/remove.
StyledRect {
    id: root

    required property var props
    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts
    property Item contentRoot
    property real expansionMorphProgress: 0.0
    property string activeDialogTileId: ""
    property bool expansionTileHidden: false
    readonly property string hiddenTileId: (root.expansionTileHidden && root.activeDialogTileId !== "") ? root.activeDialogTileId : ""
    readonly property color inactiveTileColor: Colours.light
        ? Colours.tintContainer(Colours.containerAtLevel(2), 0.16)
        : Colours.opaqueDarkContainer(3)

    // ── Service State ───────────────────────────────────────────────────────
    property bool warpConnected: false
    property bool airplaneEnabled: false
    property bool _savedWifiBeforeAirplane: true
    property bool _savedBtBeforeAirplane: true

    property bool editMode: false
    property string selectedTileId: ""
    property int currentPage: 0
    property var undoStack: []
    property var localTileEntries: []
    property var editBaseEntries: []
    property var visualOrder: []
    property var editSpanOverrides: ({})
    property bool _suppressBaseSync: false
    property bool _internalWrite: false
    property string draggingTileId: ""
    property var _dragInitialSnapshot: null
    property bool _dragDidSwap: false
    property real _lastSwapCenterX: -1e6
    property real _lastSwapCenterY: -1e6
    property string expandedSlider: "" // "" | "brightness" | "audio"

    // Toast flash state for 1x1 compact tile taps
    property string toastMessage: ""
    readonly property bool toastActive: toastMessage !== ""

    readonly property bool isPanelOpen: Boolean(root.visibilities && root.visibilities.qspanel)
    onIsPanelOpenChanged: {
        if (isPanelOpen) {
            if (pageResetTimer.running) {
                pageResetTimer.stop();
                root.currentPage = 0;
                gridSnapAnim.stop();
                gridPager.trackX = 0;
            }
            if (root.warpTilePresent)
                warpOpenDeferTimer.restart();
        } else {
            warpOpenDeferTimer.stop();
            root.editMode = false;
            root.expandedSlider = "";
            root.selectedTileId = "";
            root.draggingTileId = "";
            root.undoStack = [];
            root.toastMessage = "";
            toastResetTimer.stop();
            root.props.expansionActive = "";
            root.props.expansionSourceItem = null;
            if (root.currentPage !== 0)
                pageResetTimer.restart();
        }
    }

    Timer {
        id: pageResetTimer
        interval: 340
        repeat: false
        onTriggered: {
            if (!root.isPanelOpen) {
                root.currentPage = 0;
                gridSnapAnim.stop();
                gridPager.trackX = 0;
            }
        }
    }
    // ── Edit Mode Shared-Element Morph State ────────────────────────────────
    property bool tilesInEdit: false
    property bool editSettled: false
    property bool morphToNormal: false
    property bool morphSnap: false

    readonly property real editOriginX: trayFlick.x + editScrollCol.x + editBoxFrame.x + editCanvasHost.x
    readonly property real editOriginY: trayFlick.y + editScrollCol.y + editBoxFrame.y + editCanvasHost.y - trayFlick.contentY

    function normalGeom(tileId) {
        const pg = root.pages[Math.min(root.currentPage, Math.max(0, root.pages.length - 1))];
        const items = pg ? pg.items : [];
        for (let i = 0; i < items.length; i++) {
            if (items[i].id === tileId) {
                const it = items[i];
                return {
                    x: gridPagerClip.x + it.x,
                    y: gridPagerClip.y + it.y,
                    w: it.colSpan === 2 ? (root.cellW * 2 + root.cellGap) : root.cellW
                };
            }
        }
        return null;
    }

    Timer {
        id: morphEnterTimer
        interval: 0
        onTriggered: {
            root.morphSnap = false;
            root.morphToNormal = false;
            morphSettleTimer.restart();
            enterEditFadeAnim.restart();
        }
    }

    Timer {
        id: morphSettleTimer
        interval: 340
        onTriggered: {
            if (root.editMode)
                root.editSettled = true;
        }
    }

    Timer {
        id: morphExitStartTimer
        interval: 16
        onTriggered: {
            root.morphSnap = false;
            Qt.callLater(() => {
                if (!root.editMode) {
                    root.morphToNormal = true;
                    morphExitTimer.restart();
                }
            });
        }
    }

    Timer {
        id: morphExitTimer
        interval: 270
        onTriggered: {
            root.tilesInEdit = false;
            root.morphSnap = true;
            root.morphToNormal = false;
            Qt.callLater(() => root.morphSnap = false);
        }
    }

    ParallelAnimation {
        id: enterEditFadeAnim
        NumberAnimation { target: normalView; property: "opacity"; to: 0.0; duration: 160; easing.type: Easing.OutCubic }
        NumberAnimation { target: editView; property: "opacity"; to: 1.0; duration: 300; easing.type: Easing.OutCubic }
    }

    ParallelAnimation {
        id: exitEditFadeAnim
        NumberAnimation { target: editView; property: "opacity"; to: 0.0; duration: 110; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: 90 }
            NumberAnimation { target: normalView; property: "opacity"; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
        }
    }

    onEditModeChanged: {
        if (editMode) {
            exitEditFadeAnim.stop();
            dropCommitTimer.stop();
            root.syncEditModel();
            root.expandedSlider = "";
            morphExitStartTimer.stop();
            morphExitTimer.stop();
            morphSettleTimer.stop();
            root.editSettled = false;
            root.morphSnap = true;
            root.morphToNormal = true;
            root.tilesInEdit = true;
            morphEnterTimer.restart();
        } else {
            enterEditFadeAnim.stop();
            if (dropCommitTimer.running) {
                dropCommitTimer.stop();
                root.commitVisualOrder();
            }
            morphEnterTimer.stop();
            morphSettleTimer.stop();
            root.selectedTileId = "";
            root.draggingTileId = "";
            root.undoStack = [];
            root.currentPage = Math.max(0, Math.min(root.currentPage, root.pages.length - 1));
            root.editSettled = false;
            root.morphSnap = true;
            root.morphToNormal = false;
            morphExitStartTimer.restart();
            exitEditFadeAnim.restart();
        }
    }

    onActiveTileEntriesChanged: {
        if (root._suppressBaseSync) {
            root._suppressBaseSync = false;
            return;
        }
        if (root.draggingTileId === "" && !dropCommitTimer.running)
            root.syncEditModel();
    }

    property bool _layoutReady: false
    Component.onCompleted: {
        root.syncFromConfig();
        Qt.callLater(() => root._layoutReady = true);
    }

    Connections {
        target: GlobalConfig.qspanel ? GlobalConfig.qspanel : null
        ignoreUnknownSignals: true
        function onQuickTogglesChanged() {
            if (!root._internalWrite)
                root.syncFromConfig();
        }
    }

    readonly property var defaultTileSchema: [
        { id: "wifi", enabled: true, colSpan: 2 },
        { id: "bluetooth", enabled: true, colSpan: 2 },
        { id: "dnd", enabled: true, colSpan: 2 },
        { id: "recorder", enabled: true, colSpan: 2 },
        { id: "nightLight", enabled: true, colSpan: 1 },
        { id: "mic", enabled: true, colSpan: 1 },
        { id: "gameMode", enabled: true, colSpan: 1 },
        { id: "idleInhibit", enabled: true, colSpan: 1 },
        { id: "powerProfile", enabled: true, colSpan: 2 },
        { id: "displayProjection", enabled: true, colSpan: 2 },
        { id: "warp", enabled: true, colSpan: 1 },
        { id: "airplane", enabled: true, colSpan: 1 },
        { id: "osk", enabled: true, colSpan: 1 },
        { id: "themeMode", enabled: true, colSpan: 1 }
    ]

    readonly property var tileCatalog: [
        { id: "wifi", category: qsTr("Connectivity"), defaultSpan: 2, hasDialog: true, splitTarget: true },
        { id: "bluetooth", category: qsTr("Connectivity"), defaultSpan: 2, hasDialog: true, splitTarget: true },
        { id: "airplane", category: qsTr("Connectivity"), defaultSpan: 1, hasDialog: false, splitTarget: false },
        { id: "warp", category: qsTr("Connectivity"), defaultSpan: 1, hasDialog: false, splitTarget: false },
        { id: "vpn", category: qsTr("Connectivity"), defaultSpan: 1, hasDialog: false, splitTarget: false },
        { id: "dnd", category: qsTr("Display & Audio"), defaultSpan: 2, hasDialog: false, splitTarget: false },
        { id: "doNotDisturb", category: qsTr("Display & Audio"), defaultSpan: 1, hasDialog: false, splitTarget: false },
        { id: "nightLight", category: qsTr("Display & Audio"), defaultSpan: 1, hasDialog: true, splitTarget: true },
        { id: "themeMode", category: qsTr("Display & Audio"), defaultSpan: 1, hasDialog: false, splitTarget: false },
        { id: "mic", category: qsTr("Display & Audio"), defaultSpan: 1, hasDialog: false, splitTarget: false },
        { id: "displayProjection", category: qsTr("Display & Audio"), defaultSpan: 2, hasDialog: true, splitTarget: false },
        { id: "recorder", category: qsTr("System"), defaultSpan: 2, hasDialog: true, splitTarget: false },
        { id: "powerProfile", category: qsTr("System"), defaultSpan: 2, hasDialog: true, splitTarget: false },
        { id: "gameMode", category: qsTr("System"), defaultSpan: 1, hasDialog: false, splitTarget: false },
        { id: "idleInhibit", category: qsTr("System"), defaultSpan: 1, hasDialog: false, splitTarget: false },
        { id: "osk", category: qsTr("System"), defaultSpan: 1, hasDialog: false, splitTarget: false },
        { id: "reduceMotion", category: qsTr("System"), defaultSpan: 1, hasDialog: false, splitTarget: false }
    ]

    readonly property var categoryGroups: [
        { name: qsTr("Connectivity"), ids: ["wifi", "bluetooth", "airplane", "warp", "vpn"] },
        { name: qsTr("Display & Audio"), ids: ["dnd", "doNotDisturb", "nightLight", "themeMode", "mic", "displayProjection"] },
        { name: qsTr("System"), ids: ["recorder", "powerProfile", "gameMode", "idleInhibit", "osk", "reduceMotion"] }
    ]

    function catalogMeta(tileId) {
        for (let i = 0; i < tileCatalog.length; i++) {
            if (tileCatalog[i].id === tileId)
                return tileCatalog[i];
        }
        return null;
    }

    function syncFromConfig() {
        const raw = GlobalConfig.qspanel?.quickToggles ?? Config.qspanel?.quickToggles;
        const rawList = [];
        let hasExpressiveSchema = false;
        if (raw && raw.length !== undefined) {
            for (let i = 0; i < raw.length; i++) {
                const it = raw[i];
                if (!it)
                    continue;
                rawList.push(it);
                if (it.colSpan !== undefined && it.colSpan !== null)
                    hasExpressiveSchema = true;
            }
        }
        const source = hasExpressiveSchema ? rawList : defaultTileSchema;
        const out = [];
        const seen = new Set();
        for (let i = 0; i < source.length; i++) {
            const entry = source[i];
            if (!entry || entry.enabled === false)
                continue;
            const id = String(entry.id || "");
            if (!id || seen.has(id))
                continue;
            const meta = catalogMeta(id);
            if (!meta)
                continue;
            seen.add(id);
            const rawSpan = Number(entry.colSpan);
            const span = (rawSpan === 2 || rawSpan === 1) ? rawSpan : meta.defaultSpan;
            out.push({ id: id, enabled: true, colSpan: span });
        }
        root.localTileEntries = out.length > 0 ? out : defaultTileSchema.slice();
    }

    // Active tile list (synchronous JS state backed by GlobalConfig.qspanel.quickToggles)
    readonly property var activeTileEntries: {
        const base = (root.localTileEntries && root.localTileEntries.length > 0)
            ? root.localTileEntries
            : root.defaultTileSchema;
        const hasVpn = GlobalConfig.qspanel?.vpn?.provider?.some(p => typeof p === "object" ? (p.enabled === true) : false);
        const out = [];
        for (let i = 0; i < base.length; i++) {
            const e = base[i];
            if (e.id === "vpn" && !hasVpn && !root.editMode)
                continue;
            out.push(e);
        }
        return out.length > 0 ? out : defaultTileSchema.slice();
    }

    property real _lastSwapMs: 0

    function snapshotActive() {
        return root.activeTileEntries.map(e => ({
            id: String(e.id),
            enabled: true,
            colSpan: e.colSpan === 2 ? 2 : 1
        }));
    }

    function pushUndoSnapshot(snap) {
        const next = root.undoStack.slice();
        next.push(snap || snapshotActive());
        if (next.length > 20)
            next.shift();
        root.undoStack = next;
    }

    function applyTilesInMemory(nextEntries) {
        const clean = [];
        for (let i = 0; i < nextEntries.length; i++) {
            const item = nextEntries[i];
            const spanVal = Number(item.colSpan) === 2 ? 2 : 1;
            clean.push({ id: String(item.id), enabled: true, colSpan: spanVal });
        }
        // Update local state synchronously first so colSpan/grid reflow commit immediately
        root.localTileEntries = clean;
        if (GlobalConfig.qspanel) {
            root._internalWrite = true;
            try {
                GlobalConfig.qspanel.quickToggles = clean;
            } finally {
                root._internalWrite = false;
            }
        }
    }

    function persistTiles(nextEntries, recordUndo) {
        if (recordUndo !== false)
            pushUndoSnapshot(snapshotActive());
        applyTilesInMemory(nextEntries);
        if (GlobalConfig.qspanel)
            GlobalConfig.save();
    }

    function undoTileEdit() {
        if (root.undoStack.length === 0)
            return;
        const nextStack = root.undoStack.slice();
        const prev = nextStack.pop();
        root.undoStack = nextStack;
        root.selectedTileId = "";
        persistTiles(prev, false);
    }

    function previewTileSpan(tileId, newSpan) {
        const span = (newSpan === 2 ? 2 : 1);
        const ov = Object.assign({}, root.editSpanOverrides);
        ov[tileId] = span;
        root.editSpanOverrides = ov;
    }

    function commitTileSpan(tileId, newSpan) {
        const span = (newSpan === 2 ? 2 : 1);
        const ov = Object.assign({}, root.editSpanOverrides);
        ov[tileId] = span;
        root.editSpanOverrides = ov;

        const cur = root.activeTileEntries;
        const next = [];
        for (let i = 0; i < cur.length; i++) {
            const e = cur[i];
            next.push({ id: e.id, enabled: true, colSpan: e.id === tileId ? span : e.colSpan });
        }
        root._suppressBaseSync = true;
        persistTiles(next);
    }

    function moveSelectedTile(delta) {
        if (!selectedTileId)
            return;
        const cur = root.activeTileEntries.slice();
        const idx = cur.findIndex(e => e.id === selectedTileId);
        if (idx < 0)
            return;
        const target = idx + delta;
        if (target < 0 || target >= cur.length)
            return;
        const tmp = cur[idx];
        cur[idx] = cur[target];
        cur[target] = tmp;
        persistTiles(cur);
    }

    function removeTileById(tileId) {
        if (!tileId || root.activeTileEntries.length <= 1)
            return;
        const next = root.activeTileEntries.filter(e => e.id !== tileId);
        if (root.selectedTileId === tileId)
            root.selectedTileId = "";
        persistTiles(next);
    }

    function removeSelectedTile() {
        removeTileById(root.selectedTileId);
    }

    function addTileById(tileId) {
        if (isTileActive(tileId))
            return;
        const meta = catalogMeta(tileId);
        if (!meta)
            return;
        const next = root.activeTileEntries.slice();
        next.push({ id: tileId, enabled: true, colSpan: meta.defaultSpan });
        persistTiles(next);
        selectedTileId = tileId;
    }

    function resetTilesToDefault() {
        selectedTileId = "";
        persistTiles(defaultTileSchema);
    }

    function syncEditModel() {
        const base = root.activeTileEntries.slice();
        const ord = [];
        for (let i = 0; i < base.length; i++)
            ord.push(i);
        root.editSpanOverrides = ({});
        root.editBaseEntries = base;
        root.visualOrder = ord;
    }

    function commitVisualOrder() {
        if (root._dragDidSwap) {
            const ordered = root.orderedEditEntries.slice();
            if (root._dragInitialSnapshot)
                pushUndoSnapshot(root._dragInitialSnapshot);
            applyTilesInMemory(ordered);
            if (GlobalConfig.qspanel)
                GlobalConfig.save();
        }
        root._dragInitialSnapshot = null;
        root._dragDidSwap = false;
        root.syncEditModel();
    }

    Timer {
        id: dropCommitTimer
        interval: 230
        repeat: false
        onTriggered: root.commitVisualOrder()
    }

    function beginTileDrag(tileId) {
        if (dropCommitTimer.running) {
            dropCommitTimer.stop();
            root.commitVisualOrder();
        }
        root.draggingTileId = tileId;
        root.selectedTileId = tileId;
        root._dragInitialSnapshot = snapshotActive();
        root._dragDidSwap = false;
        root._lastSwapCenterX = -1e6;
        root._lastSwapCenterY = -1e6;
    }

    function reorderDraggedTile(tileId, centerX, centerY, cW, cH, gap) {
        const maxW = Math.max(cW, root.gridCols * cW + Math.max(0, root.gridCols - 1) * gap);
        const maxH = Math.max(cH, root.editRows * cH + Math.max(0, root.editRows - 1) * gap);
        const clampedX = Math.max(0, Math.min(maxW, centerX));
        const clampedY = Math.max(0, Math.min(maxH, centerY));

        if (root._dragDidSwap) {
            const mdx = clampedX - root._lastSwapCenterX;
            const mdy = clampedY - root._lastSwapCenterY;
            if ((mdx * mdx + mdy * mdy) < 196)
                return;
        }

        const items = root.editItems;
        let targetId = "";
        for (let i = 0; i < items.length; i++) {
            const it = items[i];
            if (it.id === tileId)
                continue;
            const rx = it.col * (cW + gap);
            const ry = it.row * (cH + gap);
            const rw = it.colSpan === 2 ? (cW * 2 + gap) : cW;
            const cx = rx + rw / 2;
            const cy = ry + cH / 2;
            // Inner 65% core hysteresis prevents ping-pong oscillation across row/col boundaries
            if (Math.abs(clampedX - cx) <= rw * 0.325 && Math.abs(clampedY - cy) <= cH * 0.325) {
                targetId = it.id;
                break;
            }
        }
        if (!targetId || targetId === tileId)
            return;

        const base = root.editBaseEntries;
        const ord = root.visualOrder.slice();
        const fromPos = ord.findIndex(idx => base[idx] && base[idx].id === tileId);
        const toPos = ord.findIndex(idx => base[idx] && base[idx].id === targetId);
        if (fromPos < 0 || toPos < 0 || fromPos === toPos)
            return;
        const moved = ord.splice(fromPos, 1)[0];
        ord.splice(toPos, 0, moved);
        root._dragDidSwap = true;
        root._lastSwapCenterX = clampedX;
        root._lastSwapCenterY = clampedY;
        root.visualOrder = ord;
    }

    function endTileDrag() {
        root.draggingTileId = "";
        if (root._dragDidSwap) {
            dropCommitTimer.restart();
        } else {
            root._dragInitialSnapshot = null;
            root._dragDidSwap = false;
        }
    }

    function isTileActive(tileId) {
        const cur = root.activeTileEntries;
        for (let i = 0; i < cur.length; i++) {
            if (cur[i].id === tileId)
                return true;
        }
        return false;
    }

    // ── Warp Background Processes (gated while QS panel is open) ────────────
    readonly property bool warpTilePresent: isTileActive("warp")
    property bool warpConnecting: false

    Timer {
        id: warpSyncGuardTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (root.isPanelOpen && root.warpTilePresent && !warpStatusProc.running)
                warpStatusProc.running = true;
        }
    }

    Timer {
        id: warpPollTimer
        interval: root.warpConnecting ? 700 : 3000
        repeat: true
        running: root.isPanelOpen && root.warpTilePresent
        onTriggered: {
            if (!warpStatusProc.running && !warpActionProc.running)
                warpStatusProc.running = true;
        }
    }

    Timer {
        id: warpOpenDeferTimer
        interval: 380
        repeat: false
        onTriggered: {
            if (root.isPanelOpen && root.warpTilePresent && !warpStatusProc.running && !warpActionProc.running)
                warpStatusProc.running = true;
        }
    }

    Process {
        id: warpStatusProc
        command: ["/usr/bin/warp-cli", "status"]
        running: false
        stdout: SplitParser {
            onRead: line => {
                const lower = line.toLowerCase();
                if (lower.includes("disconnected")) {
                    if (!warpSyncGuardTimer.running) {
                        root.warpConnected = false;
                        root.warpConnecting = false;
                    }
                } else if (lower.includes("connecting")) {
                    root.warpConnected = true;
                    root.warpConnecting = true;
                } else if (lower.includes("connected")) {
                    root.warpConnected = true;
                    root.warpConnecting = false;
                }
            }
        }
    }

    Process {
        id: warpActionProc
        onExited: code => {
            if (root.isPanelOpen && root.warpTilePresent && !warpStatusProc.running)
                warpStatusProc.running = true;
        }
    }

    // ── Toast Helper ────────────────────────────────────────────────────────
    Timer {
        id: toastResetTimer
        interval: 1800
        onTriggered: root.toastMessage = ""
    }

    function flashCompactToast(label, isOn) {
        toastMessage = `${label} • ${isOn ? qsTr("On") : qsTr("Off")}`;
        toastResetTimer.restart();
    }

    function toggleAirplaneMode() {
        const next = !airplaneEnabled;
        if (next) {
            _savedWifiBeforeAirplane = Boolean(Nmcli.wifiEnabled);
            _savedBtBeforeAirplane = Boolean(Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled);
            if (Nmcli.hasWifiHw && Nmcli.wifiEnabled)
                Nmcli.toggleWifi();
            if (Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled)
                Bluetooth.defaultAdapter.enabled = false;
        } else {
            if (Nmcli.hasWifiHw && _savedWifiBeforeAirplane && !Nmcli.wifiEnabled)
                Nmcli.toggleWifi();
            if (Bluetooth.defaultAdapter && _savedBtBeforeAirplane)
                Bluetooth.defaultAdapter.enabled = true;
        }
        airplaneEnabled = next;
    }

    // ── Live Tile Resolver (binds reactively to Olvex singletons) ───────────
    function resolveTileState(tileId) {
        switch (tileId) {
        case "wifi": {
            const hasHw = Nmcli.hasWifiHw || Nmcli.hasEthernetHw;
            const ethConn = Boolean(Nmcli.activeEthernet && Nmcli.activeEthernet.connected);
            const active = (Nmcli.hasWifiHw && Nmcli.wifiEnabled) || (Nmcli.hasEthernetHw && ethConn);
            let sub = qsTr("Off");
            if (!hasHw)
                sub = qsTr("No hardware");
            else if (ethConn)
                sub = (Nmcli.activeEthernet.connection && Nmcli.activeEthernet.connection.length > 0)
                    ? Nmcli.activeEthernet.connection
                    : qsTr("Ethernet");
            else if (Nmcli.wifiEnabled)
                sub = (Nmcli.active && Nmcli.active.ssid) ? Nmcli.active.ssid : qsTr("On");
            return {
                title: qsTr("Internet"),
                subtitle: sub,
                icon: ethConn ? "settings_ethernet" : "wifi",
                active: active,
                disabled: !hasHw,
                deviceConnected: false,
                wifiStrength: (typeof Nmcli !== "undefined" && Nmcli.active) ? (Nmcli.active.strength / 100.0) : 1.0,
                expansionKey: "network"
            };
        }
        case "bluetooth": {
            const adapter = Bluetooth.defaultAdapter;
            const enabled = Boolean(adapter && adapter.enabled);
            const devs = (enabled && Bluetooth.devices && Bluetooth.devices.values) ? [...Bluetooth.devices.values] : [];
            const connected = devs.filter(d => d.connected);
            let sub = enabled ? qsTr("On") : qsTr("Off");
            if (connected.length === 1) {
                const d = connected[0];
                sub = d.name || d.address || (d.batteryAvailable ? `${Math.round(d.battery * 100)}%` : qsTr("Connected"));
            } else if (connected.length > 1) {
                sub = qsTr("%1 connected").arg(connected.length);
            }
            return {
                title: qsTr("Bluetooth"),
                subtitle: sub,
                icon: "bluetooth",
                active: enabled,
                disabled: false,
                deviceConnected: connected.length > 0,
                wifiStrength: 1.0,
                expansionKey: "bluetooth"
            };
        }
        case "dnd": {
            const soundsEnabled = (GlobalConfig.services && GlobalConfig.services.uiSounds && GlobalConfig.services.uiSounds.enabled !== undefined)
                ? GlobalConfig.services.uiSounds.enabled
                : true;
            const soundVol = (GlobalConfig.services && GlobalConfig.services.uiSounds && typeof GlobalConfig.services.uiSounds.volume === "number")
                ? GlobalConfig.services.uiSounds.volume
                : 0.8;
            const silent = !soundsEnabled || soundVol <= 0.001;
            return {
                title: qsTr("Silent"),
                subtitle: silent ? qsTr("On") : qsTr("Off"),
                icon: silent ? "notifications_off" : "notifications",
                active: silent,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        }
        case "doNotDisturb":
            return {
                title: qsTr("Do Not Disturb"),
                subtitle: Notifs.dnd ? qsTr("On") : qsTr("Off"),
                icon: Notifs.dnd ? "do_not_disturb_on" : "do_not_disturb_off",
                active: Boolean(Notifs.dnd),
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        case "recorder": {
            const active = Recorder.running || Recorder.selecting;
            let sub = qsTr("Ready");
            if (Recorder.selecting) {
                sub = qsTr("Selecting area");
            } else if (Recorder.running) {
                const elapsed = Math.floor(Recorder.elapsed || 0);
                const mins = Math.floor(elapsed / 60);
                const secs = (elapsed % 60).toString().padStart(2, "0");
                sub = Recorder.paused ? qsTr("Paused • %1:%2").arg(mins).arg(secs) : qsTr("Rec • %1:%2").arg(mins).arg(secs);
            }
            return {
                title: qsTr("Recorder"),
                subtitle: sub,
                icon: active ? "stop_circle" : "screen_record",
                active: active,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: "recorder"
            };
        }
        case "nightLight":
            return {
                title: qsTr("Night Light"),
                subtitle: NightLight.enabled ? `${NightLight.temperature}K` : qsTr("Off"),
                icon: "wb_twilight",
                active: Boolean(NightLight.enabled),
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: "nightlight"
            };
        case "themeMode":
            return {
                title: qsTr("Dark Mode"),
                subtitle: Colours.light ? qsTr("Off") : qsTr("On"),
                icon: Colours.light ? "light_mode" : "contrast",
                active: !Colours.light,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        case "mic":
            return {
                title: qsTr("Microphone"),
                subtitle: !Audio.sourceMuted ? qsTr("Active") : qsTr("Muted"),
                icon: !Audio.sourceMuted ? "mic" : "mic_off",
                active: !Audio.sourceMuted,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        case "gameMode":
            return {
                title: qsTr("Game Mode"),
                subtitle: GameMode.enabled ? qsTr("Active") : qsTr("Off"),
                icon: "gamepad",
                active: Boolean(GameMode.enabled),
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        case "idleInhibit":
            return {
                title: qsTr("Keep Awake"),
                subtitle: IdleInhibitor.enabled ? qsTr("Awake") : qsTr("Off"),
                icon: "coffee",
                active: Boolean(IdleInhibitor.enabled),
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        case "reduceMotion": {
            const reduced = (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) <= 0.0;
            return {
                title: qsTr("Reduce Motion"),
                subtitle: reduced ? qsTr("On") : qsTr("Off"),
                icon: reduced ? "motion_photos_off" : "animation",
                active: reduced,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        }
        case "powerProfile": {
            const p = PowerProfiles.profile;
            const pLabel = p === PowerProfile.PowerSaver
                ? qsTr("Power Saver")
                : (p === PowerProfile.Performance ? qsTr("Performance") : qsTr("Balanced"));
            const pIcon = p === PowerProfile.PowerSaver
                ? "energy_savings_leaf"
                : (p === PowerProfile.Performance ? "rocket_launch" : "balance");
            return {
                title: qsTr("Power"),
                subtitle: pLabel,
                icon: pIcon,
                active: p !== PowerProfile.Balanced,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: "powerprofile"
            };
        }
        case "displayProjection": {
            const mode = DisplayProjection.activeProjection;
            const labelMap = {
                "primary": qsTr("PC screen"),
                "secondary": qsTr("Second screen"),
                "mirror": qsTr("Duplicate")
            };
            const iconMap = {
                "primary": "laptop",
                "secondary": "tv",
                "mirror": "sync"
            };
            return {
                title: qsTr("Displays"),
                subtitle: labelMap[mode] || qsTr("Extend"),
                icon: iconMap[mode] || "splitscreen",
                active: mode !== "expand",
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: "displayprojection"
            };
        }
        case "warp":
            return {
                title: qsTr("1.1.1.1"),
                subtitle: root.warpConnecting ? qsTr("Connecting...") : (root.warpConnected ? qsTr("Connected") : qsTr("Off")),
                icon: "vpn_lock",
                active: root.warpConnected,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        case "vpn": {
            const on = VPN.connected && VPN.status.state !== "needs-auth" && VPN.status.state !== "error";
            return {
                title: qsTr("VPN"),
                subtitle: on ? qsTr("Connected") : qsTr("Off"),
                icon: "vpn_key",
                active: on,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        }
        case "airplane":
            return {
                title: qsTr("Airplane"),
                subtitle: root.airplaneEnabled ? qsTr("On") : qsTr("Off"),
                icon: root.airplaneEnabled ? "airplanemode_active" : "airplanemode_inactive",
                active: root.airplaneEnabled,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        case "osk":
            return {
                title: qsTr("Keyboard"),
                subtitle: root.visibilities.osk ? qsTr("Visible") : qsTr("Off"),
                icon: "keyboard",
                active: Boolean(root.visibilities.osk),
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        default:
            return {
                title: tileId,
                subtitle: "",
                icon: "widgets",
                active: false,
                disabled: false,
                deviceConnected: false,
                wifiStrength: 1.0,
                expansionKey: ""
            };
        }
    }

    function executeTileToggle(tileId) {
        const before = resolveTileState(tileId);
        let nextActive = !before.active;
        switch (tileId) {
        case "wifi":
            Nmcli.toggleLastUsedInternet();
            break;
        case "bluetooth": {
            const a = Bluetooth.defaultAdapter;
            if (a) a.enabled = !a.enabled;
            break;
        }
        case "dnd": {
            if (GlobalConfig.services && GlobalConfig.services.uiSounds) {
                const currentlySilent = !GlobalConfig.services.uiSounds.enabled
                    || (typeof GlobalConfig.services.uiSounds.volume === "number" && GlobalConfig.services.uiSounds.volume <= 0.001);
                if (currentlySilent) {
                    GlobalConfig.services.uiSounds.enabled = true;
                    if (typeof GlobalConfig.services.uiSounds.volume === "number" && GlobalConfig.services.uiSounds.volume <= 0.001)
                        GlobalConfig.services.uiSounds.volume = 0.8;
                    nextActive = false;
                } else {
                    GlobalConfig.services.uiSounds.enabled = false;
                    nextActive = true;
                }
                GlobalConfig.save();
            }
            break;
        }
        case "doNotDisturb":
            Notifs.dnd = !Notifs.dnd;
            nextActive = Notifs.dnd;
            break;
        case "recorder":
            if (Recorder.running || Recorder.selecting) Recorder.stop();
            else {
                const recArgs = ["-f", root.props.recordingFps || "60"];
                if (root.props.recordingRegion)
                    recArgs.push("-r");
                if (root.props.recordingDeviceAudio)
                    recArgs.push("-a");
                if (root.props.recordingMicAudio)
                    recArgs.push("-m");
                const qKey = root.props.recordingQuality || "high";
                const qMap = { low: "medium", medium: "high", high: "very_high", highest: "ultra" };
                recArgs.push("-q", qMap[qKey] || "very_high");
                if (qKey !== "highest" && root.props.recordingLastRes)
                    recArgs.push("-w", root.props.recordingLastRes);
                Recorder.start(recArgs);
                root.visibilities.qspanel = false;
            }
            break;
        case "nightLight":
            NightLight.toggle();
            break;
        case "themeMode":
            Colours.setMode(Colours.light ? "dark" : "light");
            break;
        case "mic": {
            const src = Audio.source;
            if (src && src.ready && src.audio)
                src.audio.muted = !src.audio.muted;
            break;
        }
        case "gameMode":
            GameMode.enabled = !GameMode.enabled;
            break;
        case "idleInhibit":
            IdleInhibitor.enabled = !IdleInhibitor.enabled;
            break;
        case "reduceMotion": {
            const reduced = (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) <= 0.0;
            GlobalConfig.appearance.anim.durations.scale = reduced ? 1.0 : 0.0;
            GlobalConfig.save();
            break;
        }
        case "powerProfile": {
            const p = PowerProfiles.profile;
            PowerProfiles.profile = p === PowerProfile.Balanced
                ? PowerProfile.Performance
                : (p === PowerProfile.Performance ? PowerProfile.PowerSaver : PowerProfile.Balanced);
            break;
        }
        case "displayProjection": {
            const modes = ["expand", "mirror", "primary", "secondary"];
            const idx = modes.indexOf(DisplayProjection.activeProjection);
            DisplayProjection.applyProjection(modes[(idx + 1) % modes.length]);
            break;
        }
        case "warp": {
            const target = !root.warpConnected;
            root.warpConnected = target;
            root.warpConnecting = target;
            warpSyncGuardTimer.restart();
            if (warpActionProc.running)
                warpActionProc.running = false;
            warpActionProc.command = ["/usr/bin/warp-cli", target ? "connect" : "disconnect"];
            warpActionProc.running = true;
            break;
        }
        case "vpn":
            VPN.toggle();
            break;
        case "airplane":
            toggleAirplaneMode();
            break;
        case "osk": {
            const willOpen = !root.visibilities.osk;
            root.visibilities.osk = willOpen;
            if (willOpen)
                root.visibilities.qspanel = false;
            break;
        }
        }
        return { label: before.title, nextActive: nextActive };
    }

    function settingsIdForTile(tileId) {
        switch (tileId) {
        case "dnd":
            return "sound_uisounds_toggle";
        case "mic":
            return "sound_input_volume";
        case "themeMode":
            return "appearance_theme_mode";
        case "idleInhibit":
            return "power_timeouts_caffeine";
        case "airplane":
            return "network_wifi_toggle";
        default:
            return "";
        }
    }

    function openTileDialog(tileId, sourceItem) {
        const info = resolveTileState(tileId);
        if (!info.expansionKey) {
            const settingId = settingsIdForTile(tileId);
            if (settingId) {
                const entry = PaneRegistry.searchItems.find(item => item.id === settingId);
                if (entry) {
                    if (root.visibilities)
                        root.visibilities.qspanel = false;
                    WindowFactory.create(null, {
                        currentId: entry.pageId,
                        activeSection: entry.sectionId
                    });
                    PaneRegistry.flashHighlight(
                        entry.id,
                        entry.sectionId,
                        entry.pageId,
                        "",
                        entry.rowTitle || entry.title || "",
                        entry.id
                    );
                }
            }
            return;
        }
        if (!sourceItem)
            return;
        const pos = sourceItem.mapToItem(null, 0, 0);
        const localPos = root.contentRoot ? sourceItem.mapToItem(root.contentRoot, 0, 0) : Qt.point(pos.x, pos.y);
        root.props.expansionSource = Qt.rect(pos.x, pos.y, sourceItem.width, sourceItem.height);
        root.props.expansionLocalSource = Qt.point(localPos.x, localPos.y);
        root.props.expansionSourceItem = sourceItem;
        root.props.expansionActive = info.expansionKey;
    }

    function openSliderDialog(key, sourceItem) {
        if (!sourceItem)
            return;
        const pos = sourceItem.mapToItem(null, 0, 0);
        const localPos = root.contentRoot ? sourceItem.mapToItem(root.contentRoot, 0, 0) : Qt.point(pos.x, pos.y);
        root.props.expansionSource = Qt.rect(pos.x, pos.y, sourceItem.width, sourceItem.height);
        root.props.expansionLocalSource = Qt.point(localPos.x, localPos.y);
        root.props.expansionSourceItem = sourceItem;
        root.props.expansionActive = key;
    }

    // ── Bin-Packing 4-Column Reflow Calculator (Greedy 1x1 Backfill) ────────
    readonly property int gridCols: Math.max(2, Math.min(6, (Config.qspanel && Config.qspanel.gridCols !== undefined) ? Config.qspanel.gridCols : 4))
    readonly property int maxRowsPerPage: Math.max(1, Math.min(6, (Config.qspanel && Config.qspanel.gridRows !== undefined) ? Config.qspanel.gridRows : 4))
    readonly property bool showBrightnessSlider: (Config.qspanel && Config.qspanel.showBrightnessSlider !== undefined) ? Config.qspanel.showBrightnessSlider : true
    readonly property bool showVolumeSlider: (Config.qspanel && Config.qspanel.showVolumeSlider !== undefined) ? Config.qspanel.showVolumeSlider : true
    readonly property bool anySliderVisible: (root.showBrightnessSlider && root.hasBrightnessSupport) || root.showVolumeSlider
    readonly property bool slidersOnTop: Boolean(Config.qspanel && Config.qspanel.sliderPosition === "top")
    readonly property real cellGap: Tokens.spacing.small
    readonly property real cellH: 62
    readonly property real cellW: Math.max(58, (((gridPagerClip && gridPagerClip.width > 0) ? gridPagerClip.width : mainLayout.width) - cellGap * (gridCols - 1)) / gridCols)

    function computePages(entries, cols, maxRows, cellW, cellH, gap) {
        const result = [];
        let pageItems = [];
        let grid = [];

        function ensureRow(r) {
            while (grid.length <= r)
                grid.push(new Array(cols).fill(false));
        }

        function findSlot(span) {
            let r = 0;
            while (maxRows <= 0 || r < maxRows) {
                ensureRow(r);
                for (let c = 0; c <= cols - span; c++) {
                    let free = true;
                    for (let k = 0; k < span; k++) {
                        if (grid[r][c + k]) {
                            free = false;
                            break;
                        }
                    }
                    if (free)
                        return { row: r, col: c };
                }
                r++;
            }
            return null;
        }

        for (let i = 0; i < entries.length; i++) {
            const t = entries[i];
            const span = Math.min(cols, Math.max(1, t.colSpan || 1));
            let slot = findSlot(span);
            if (!slot) {
                result.push({ items: pageItems, rows: Math.max(1, grid.length) });
                pageItems = [];
                grid = [];
                slot = findSlot(span);
            }
            ensureRow(slot.row);
            for (let k = 0; k < span; k++)
                grid[slot.row][slot.col + k] = true;
            pageItems.push({
                id: t.id,
                colSpan: span,
                col: slot.col,
                row: slot.row,
                x: slot.col * (cellW + gap),
                y: slot.row * (cellH + gap)
            });
        }
        if (pageItems.length > 0)
            result.push({ items: pageItems, rows: Math.max(1, grid.length) });
        if (result.length === 0)
            result.push({ items: [], rows: 1 });
        return result;
    }

    readonly property real editCellW: Math.max(52, (((editCanvasHost && editCanvasHost.width > 0) ? editCanvasHost.width : (mainLayout.width - Tokens.padding.normal * 2)) - cellGap * (gridCols - 1)) / gridCols)
    readonly property var pages: computePages(root.activeTileEntries, root.gridCols, root.maxRowsPerPage, root.cellW, root.cellH, root.cellGap)
    readonly property var orderedEditEntries: {
        const base = root.editBaseEntries;
        const ord = root.visualOrder;
        const ov = root.editSpanOverrides;
        if (!base || base.length === 0)
            return [];
        const src = (!ord || ord.length !== base.length) ? base.map((_, i) => i) : ord;
        const out = [];
        for (let i = 0; i < src.length; i++) {
            const idx = src[i];
            if (idx >= 0 && idx < base.length) {
                const e = base[idx];
                const span = (ov && ov[e.id] !== undefined) ? ov[e.id] : e.colSpan;
                out.push({ id: e.id, enabled: e.enabled, colSpan: span });
            }
        }
        return out;
    }
    readonly property var editLayout: computePages(root.orderedEditEntries, root.gridCols, 0, root.editCellW, root.cellH, root.cellGap)[0]
    readonly property var editItems: root.editLayout ? root.editLayout.items : []
    readonly property int editRows: root.editLayout ? Math.max(1, root.editLayout.rows) : 1

    function editPosFor(tileId) {
        const items = root.editItems;
        for (let i = 0; i < items.length; i++) {
            if (items[i].id === tileId)
                return items[i];
        }
        return null;
    }
    readonly property int maxPageRows: {
        let m = 2;
        for (let i = 0; i < pages.length; i++)
            m = Math.max(m, pages[i].rows);
        return Math.min(maxRowsPerPage, m);
    }

    onPagesChanged: {
        if (currentPage >= pages.length)
            currentPage = Math.max(0, pages.length - 1);
    }

    // ── Brightness Monitor Lookup ───────────────────────────────────────────
    readonly property var activeMonitor: {
        const mon = Brightness.monitors && Brightness.monitors.length > 0 ? Brightness.getMonitor("active") : null;
        return mon ? mon : (Brightness.monitors && Brightness.monitors.length > 0 ? Brightness.monitors[0] : null);
    }
    readonly property bool hasBrightnessSupport: {
        if (!activeMonitor)
            return false;
        const b = activeMonitor.brightness;
        return typeof b === "number" && !isNaN(b) && isFinite(b) && b >= 0;
    }

    // ── Root Card Shell (Clean M3 Tonal Surface, Zero Borders/Gradients) ───
    Layout.fillWidth: true
    readonly property real estimatedSlidersHeight: {
        const b = (root.showBrightnessSlider && root.hasBrightnessSupport) ? 1 : 0;
        const v = root.showVolumeSlider ? 1 : 0;
        const n = b + v;
        return n > 0 ? (n * 54 + Math.max(0, n - 1) * Tokens.spacing.small) : 0;
    }
    readonly property real editBudgetH: {
        if (!root.isSeparateMode)
            return (root.contentRoot && root.contentRoot.height > 0) ? root.contentRoot.height : 560;
        const winH = root.Window.window
            ? (root.Window.window.virtualHeight > 0 ? root.Window.window.virtualHeight : root.Window.window.height)
            : 900;
        return Math.max(540, Math.min(winH - 96, 840));
    }
    readonly property real estimatedEditHeight: Math.max(editView.implicitHeight, root.editBudgetH - Tokens.padding.large * 2)
    implicitHeight: (root.editMode ? root.estimatedEditHeight : normalView.implicitHeight) + Tokens.padding.large * 2
    clip: true
    readonly property real outerRadius: (typeof Config !== "undefined" && Config && Config.border) ? Config.border.drawerRounding : Tokens.rounding.normal
    readonly property bool isSeparateMode: Boolean(Config.qspanel && Config.qspanel.panelMode === "separate")
    readonly property bool tooltipsSuppressed: !root.visibilities.qspanel || root.props.expansionActive !== "" || root.expansionMorphProgress > 0.01
    onTooltipsSuppressedChanged: {
        if (tooltipsSuppressed && Visibilities.activeTooltipPopup && typeof Visibilities.activeTooltipPopup.hide === "function")
            Visibilities.activeTooltipPopup.hide();
    }
    radius: isSeparateMode ? outerRadius : Math.max(outerRadius / 2, outerRadius - Tokens.padding.large)
    color: isSeparateMode ? "transparent" : Colours.tileGlassStrong
    border.width: 0
    border.color: "transparent"

    Behavior on implicitHeight {
        enabled: root._layoutReady
        Anim { type: Anim.DefaultSpatial }
    }

    Item {
        id: mainLayout
        anchors.fill: parent
        anchors.margins: Tokens.padding.large

        // ════════════════════════════════════════════════════════════════════
        // NORMAL EXPRESSIVE QS VIEW
        // ════════════════════════════════════════════════════════════════════
        ColumnLayout {
            id: normalView
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Tokens.spacing.normal
            opacity: 1
            visible: true
            enabled: !root.editMode

            Loader {
                id: topSlidersLoader
                Layout.fillWidth: true
                Layout.preferredHeight: active ? (item ? item.implicitHeight : root.estimatedSlidersHeight) : 0
                active: root.anySliderVisible && root.slidersOnTop
                visible: active
                sourceComponent: slidersComp
            }

            // ── ZONE 2: Paginated 4-Col Reflow Tile Grid ────────────────────
            Item {
                id: gridPagerClip
                opacity: root.tilesInEdit ? 0 : 1
                Layout.fillWidth: true
                Layout.preferredHeight: root.maxPageRows * root.cellH + Math.max(0, root.maxPageRows - 1) * root.cellGap
                clip: true

                Timer {
                    id: gridWheelCooldown
                    interval: 180
                    repeat: false
                }

                WheelHandler {
                    enabled: !root.editMode && root.pages.length > 1 && root.props.expansionActive === ""
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        if (gridWheelCooldown.running)
                            return;
                        const d = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                            ? event.angleDelta.x
                            : event.angleDelta.y;
                        if (d < -10 && root.currentPage < root.pages.length - 1) {
                            root.currentPage++;
                            gridWheelCooldown.restart();
                            event.accepted = true;
                        } else if (d > 10 && root.currentPage > 0) {
                            root.currentPage--;
                            gridWheelCooldown.restart();
                            event.accepted = true;
                        }
                    }
                }

                Item {
                    id: gridPager
                    anchors.fill: parent

                    property real trackX: 0
                    property real _dragStartX: 0
                    property int _dragStartPage: 0

                    NumberAnimation {
                        id: gridSnapAnim
                        target: gridPager
                        property: "trackX"
                        duration: 320
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.1
                    }

                    function animateToPage(pg: int): void {
                        if (width <= 0 || root.pages.length <= 0)
                            return;
                        const clamped = Math.max(0, Math.min(root.pages.length - 1, pg));
                        const targetX = -clamped * width;
                        if (Math.abs(trackX - targetX) < 0.5) {
                            gridSnapAnim.stop();
                            trackX = targetX;
                            return;
                        }
                        gridSnapAnim.stop();
                        gridSnapAnim.to = targetX;
                        gridSnapAnim.restart();
                    }

                    function snapFromTrack(): void {
                        if (width <= 0 || root.pages.length <= 0)
                            return;
                        const delta = -(trackX - (-_dragStartPage * width));
                        let target = _dragStartPage;
                        if (delta > width * 0.16)
                            target = Math.min(root.pages.length - 1, _dragStartPage + 1);
                        else if (delta < -width * 0.16)
                            target = Math.max(0, _dragStartPage - 1);
                        else
                            target = Math.max(0, Math.min(root.pages.length - 1, Math.round(-trackX / width)));
                        if (root.currentPage !== target)
                            root.currentPage = target;
                        else
                            animateToPage(target);
                    }

                    onWidthChanged: {
                        if (!gridDrag.active && !gridSnapAnim.running && width > 0)
                            trackX = -root.currentPage * width;
                    }

                    Connections {
                        target: root
                        function onCurrentPageChanged(): void {
                            if (!gridDrag.active)
                                gridPager.animateToPage(root.currentPage);
                        }
                    }

                    DragHandler {
                        id: gridDrag
                        enabled: !root.editMode && root.pages.length > 1 && root.props.expansionActive === ""
                        target: null
                        xAxis.enabled: true
                        yAxis.enabled: false
                        dragThreshold: 6
                        grabPermissions: PointerHandler.CanTakeOverFromAnything

                        onActiveChanged: {
                            if (active) {
                                gridSnapAnim.stop();
                                gridPager._dragStartX = gridPager.trackX;
                                gridPager._dragStartPage = root.currentPage;
                            } else {
                                gridPager.snapFromTrack();
                            }
                        }

                        onTranslationChanged: {
                            if (!active || gridPager.width <= 0)
                                return;
                            const minX = -Math.max(0, root.pages.length - 1) * gridPager.width;
                            let raw = gridPager._dragStartX + translation.x;
                            if (raw > 0)
                                raw = raw * 0.28;
                            else if (raw < minX)
                                raw = minX + (raw - minX) * 0.28;
                            gridPager.trackX = raw;
                        }
                    }

                    Row {
                        id: gridTrack
                        x: gridPager.trackX
                        height: gridPager.height

                        Repeater {
                            model: root.pages
                            delegate: Item {
                                id: pageContainer
                                required property var modelData
                                width: gridPager.width
                                height: gridPager.height

                                readonly property real squeezePx: root.editMode ? 0 : 8
                                property int pressedIndex: -1
                                property int pressedRow: -1
                                property int pressedColStart: -1
                                property int pressedColEnd: -1
                                property bool pressedHasLeft: false
                                property bool pressedHasRight: false

                                function setPressedTile(idx, item) {
                                    const items = pageContainer.modelData ? pageContainer.modelData.items : [];
                                    pressedIndex = idx;
                                    pressedRow = item.row;
                                    pressedColStart = item.col;
                                    pressedColEnd = item.col + item.colSpan - 1;
                                    pressedHasLeft = items.some(t => t.row === item.row && (t.col + t.colSpan) === item.col);
                                    pressedHasRight = items.some(t => t.row === item.row && t.col === (item.col + item.colSpan));
                                }

                                function clearPressedTile() {
                                    pressedIndex = -1;
                                    pressedRow = -1;
                                    pressedColStart = -1;
                                    pressedColEnd = -1;
                                    pressedHasLeft = false;
                                    pressedHasRight = false;
                                }

                                Connections {
                                    target: root
                                    function onEditModeChanged() { pageContainer.clearPressedTile(); }
                                    function onCurrentPageChanged() { pageContainer.clearPressedTile(); }
                                    function onIsPanelOpenChanged() { if (!root.isPanelOpen) pageContainer.clearPressedTile(); }
                                }

                                Connections {
                                    target: gridDrag
                                    function onActiveChanged() {
                                        if (gridDrag.active)
                                            pageContainer.clearPressedTile();
                                    }
                                }

                                Repeater {
                                    model: modelData.items
                            delegate: ExpressiveTile {
                                id: gridTile
                                required property int index
                                required property var modelData
                                readonly property var resolved: root.resolveTileState(modelData.id)

                                tileId: modelData.id
                                colSpan: modelData.colSpan
                                cellW: root.cellW
                                cellH: root.cellH
                                gap: root.cellGap
                                slotX: modelData.x
                                slotY: modelData.y

                                readonly property bool inSqueezeRow: !root.editMode
                                    && pageContainer.pressedIndex !== -1
                                    && modelData.row === pageContainer.pressedRow
                                readonly property bool isPressedTile: inSqueezeRow && index === pageContainer.pressedIndex
                                readonly property bool isLeftNeighbor: inSqueezeRow && (modelData.col + modelData.colSpan) === pageContainer.pressedColStart
                                readonly property bool isRightNeighbor: inSqueezeRow && modelData.col === (pageContainer.pressedColEnd + 1)

                                squeezeWTarget: {
                                    if (isPressedTile)
                                        return (pageContainer.pressedHasLeft ? pageContainer.squeezePx / 2 : 0)
                                             + (pageContainer.pressedHasRight ? pageContainer.squeezePx / 2 : 0);
                                    if (isLeftNeighbor || isRightNeighbor)
                                        return -pageContainer.squeezePx / 2;
                                    return 0;
                                }
                                squeezeXTarget: {
                                    if (isPressedTile)
                                        return pageContainer.pressedHasLeft ? -pageContainer.squeezePx / 2 : 0;
                                    if (isRightNeighbor)
                                        return pageContainer.squeezePx / 2;
                                    return 0;
                                }

                                title: resolved.title
                                subtitle: resolved.subtitle
                                icon: resolved.icon
                                active: resolved.active
                                disabled: resolved.disabled
                                deviceConnected: resolved.deviceConnected
                                wifiStrength: resolved.wifiStrength
                                splitTarget: {
                                    const meta = root.catalogMeta(modelData.id);
                                    return meta ? meta.splitTarget : false;
                                }
                                hasDialog: {
                                    const meta = root.catalogMeta(modelData.id);
                                    return meta ? meta.hasDialog : false;
                                }
                                isExpanding: root.hiddenTileId !== "" && root.hiddenTileId === modelData.id
                                isPanelVisible: root.isPanelOpen && !root.editMode && !root.tilesInEdit

                                onPressStateChanged: isPressed => {
                                    if (isPressed) {
                                        if (modelData.colSpan === 2)
                                            return;
                                        pageContainer.setPressedTile(index, modelData);
                                    } else if (pageContainer.pressedIndex === index) {
                                        pageContainer.clearPressedTile();
                                    }
                                }
                                onToggled: {
                                    const res = root.executeTileToggle(modelData.id);
                                    if (modelData.colSpan === 1)
                                        root.flashCompactToast(res.label, res.nextActive);
                                }
                                onDetailRequested: root.openTileDialog(modelData.id, gridTile)
                                    onTappedCompact: _labelText => {}
                                }
                            }
                        }
                    }
                }
            }
        }

            // ── ZONE 3: Meta Strip (Page Dots) ─────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                visible: root.pages.length > 1
                spacing: Tokens.spacing.small

                Item {
                    Layout.fillWidth: true
                }

                // Morphing Page Indicator Dots
                Row {
                    spacing: 6
                    Layout.alignment: Qt.AlignVCenter

                    Repeater {
                        model: root.pages.length
                        delegate: StyledRect {
                            required property int index
                            readonly property bool isCurrent: root.currentPage === index
                            width: isCurrent ? 18 : 6
                            height: 6
                            radius: 3
                            color: isCurrent ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
                            border.width: 0
                            border.color: "transparent"

                            Behavior on width {
                                Anim { type: Anim.FastSpatial }
                            }
                            Behavior on color {
                                CAnim {}
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.currentPage = index
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            // ── ZONE 4: Dual Expandable M3 Expressive Segmented Sliders ─────
            Loader {
                id: bottomSlidersLoader
                Layout.fillWidth: true
                Layout.preferredHeight: active ? (item ? item.implicitHeight : root.estimatedSlidersHeight) : 0
                active: root.anySliderVisible && !root.slidersOnTop
                visible: active
                sourceComponent: slidersComp
            }

            Component {
                id: slidersComp
                ColumnLayout {
                    width: parent ? parent.width : 0
                    spacing: Tokens.spacing.small

                    ExpressiveSliderRow {
                        id: brightnessSliderRow
                        visible: root.showBrightnessSlider && root.hasBrightnessSupport
                        iconMode: "brightness"
                        from: 0.0
                        to: 1.0
                        value: root.activeMonitor ? root.activeMonitor.brightness : 0.75
                        buttonActive: Boolean(NightLight.enabled)
                        buttonIcon: "wb_twilight"
                        buttonMode: "material"
                        expandable: typeof NightLight !== "undefined" && NightLight !== null
                        expanded: root.props.expansionActive === "brightness"
                        suppressTooltips: root.tooltipsSuppressed
                        isExpanding: root.expansionTileHidden && root.activeDialogTileId === "__slider_brightness__"
                        tooltipText: qsTr("Brightness • %1%").arg(Math.round((root.activeMonitor ? root.activeMonitor.brightness : 0.75) * 100))
                        expandTooltipText: qsTr("Display & Night Light")
                        buttonTooltipText: NightLight.enabled ? qsTr("Night Light • On") : qsTr("Night Light • Off")
                        onExpandToggled: root.openSliderDialog("brightness", brightnessSliderRow.trackPill)
                        onMoved: newVal => {
                            if (root.activeMonitor)
                                root.activeMonitor.setBrightness(newVal);
                        }
                        onToggleClicked: NightLight.toggle()
                    }

                    ExpressiveSliderRow {
                        id: audioSliderRow
                        visible: root.showVolumeSlider
                        iconMode: "volume"
                        from: 0.0
                        to: 1.0
                        sliderEnabled: Boolean(Audio.sink && Audio.sink.ready && Audio.sink.audio)
                        value: Audio.volume
                        buttonActive: !Audio.muted
                        buttonMode: "volume"
                        expandable: true
                        expanded: root.props.expansionActive === "audio"
                        suppressTooltips: root.tooltipsSuppressed
                        isExpanding: root.expansionTileHidden && root.activeDialogTileId === "__slider_audio__"
                        tooltipText: qsTr("Volume • %1%").arg(Math.round(Audio.volume * 100))
                        expandTooltipText: qsTr("Sound & Audio")
                        buttonTooltipText: Audio.muted ? qsTr("Unmute") : qsTr("Mute")
                        onExpandToggled: root.openSliderDialog("audio", audioSliderRow.trackPill)
                        onMoved: newVal => Audio.setVolume(newVal)
                        onToggleClicked: {
                            if (Audio.sink && Audio.sink.ready && Audio.sink.audio)
                                Audio.sink.audio.muted = !Audio.sink.audio.muted;
                        }
                    }
                }
            }

            // ── ZONE 5: Footer Bar (Edit + Settings + Power Actions) ────────
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                Item {
                    Layout.fillWidth: true
                }

                IconButton {
                    id: editFooterBtn
                    type: IconButton.Tonal
                    icon: "edit"
                    onClicked: {
                        root.selectedTileId = "";
                        root.editMode = true;
                    }

                    Tooltip {
                        target: editFooterBtn.stateLayer
                        side: Tooltip.Top
                        delay: 450
                        bgColor: Qt.rgba(Colours.tileSurface.r, Colours.tileSurface.g, Colours.tileSurface.b, 1.0)
                        text: qsTr("Edit tiles")
                    }
                }

                IconButton {
                    id: settingsFooterBtn
                    type: IconButton.Tonal
                    icon: "settings"
                    onClicked: {
                        root.visibilities.qspanel = false;
                        WindowFactory.create();
                    }

                    Tooltip {
                        target: settingsFooterBtn.stateLayer
                        side: Tooltip.Top
                        delay: 450
                        bgColor: Qt.rgba(Colours.tileSurface.r, Colours.tileSurface.g, Colours.tileSurface.b, 1.0)
                        text: qsTr("Settings")
                    }
                }

                IconButton {
                    id: powerFooterBtn
                    type: IconButton.Filled
                    icon: "power_settings_new"
                    onClicked: {
                        root.visibilities.qspanel = false;
                        root.visibilities.powermenu = !root.visibilities.powermenu;
                    }

                    Tooltip {
                        target: powerFooterBtn.stateLayer
                        side: Tooltip.Top
                        delay: 450
                        bgColor: Qt.rgba(Colours.tileSurface.r, Colours.tileSurface.g, Colours.tileSurface.b, 1.0)
                        text: qsTr("Power menu")
                    }
                }
            }
        }

        // ════════════════════════════════════════════════════════════════════
        // SHARED TILE MORPH LAYER (enter/exit transition between grid & edit)
        // ════════════════════════════════════════════════════════════════════
        Item {
            id: tileLayer
            anchors.fill: parent
            z: 5
            opacity: (root.tilesInEdit && !root.editSettled) ? 1 : 0
            visible: root.tilesInEdit && !root.editSettled
            enabled: false

            Repeater {
                model: root.tileCatalog
                delegate: ExpressiveTile {
                    id: morphTile
                    required property var modelData
                    readonly property var pos: root.editPosFor(modelData.id)
                    readonly property var resolved: root.resolveTileState(modelData.id)
                    readonly property var nGeom: root.normalGeom(modelData.id)
                    readonly property bool useNormal: root.morphToNormal && nGeom !== null

                    visible: pos !== null && !(root.morphToNormal && nGeom === null)
                    enabled: false
                    snapPos: root.morphSnap
                    tileId: modelData.id
                    colSpan: pos ? pos.colSpan : modelData.defaultSpan
                    cellW: root.editCellW
                    cellH: root.cellH
                    gap: root.cellGap
                    slotX: useNormal ? nGeom.x : (pos ? root.editOriginX + pos.x : 0)
                    slotY: useNormal ? nGeom.y : (pos ? root.editOriginY + pos.y : 0)
                    morphWidth: useNormal ? nGeom.w : (pos ? (pos.colSpan === 2 ? (root.editCellW * 2 + root.cellGap) : root.editCellW) : -1)

                    title: resolved.title
                    subtitle: resolved.subtitle
                    icon: resolved.icon
                    active: resolved.active
                    editMode: !root.morphToNormal
                    selected: root.editMode && root.selectedTileId === modelData.id
                }
            }
        }

        // ════════════════════════════════════════════════════════════════════
        // EDIT MODE VIEW (Live Grid Reflow + Handle Resize + Available Tray)
        // ════════════════════════════════════════════════════════════════════
        ColumnLayout {
            id: editView
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Tokens.spacing.normal
            opacity: 0
            visible: root.editMode || opacity > 0.01
            enabled: root.editMode

            // ── Edit Mode Action Bar ────────────────────────────────────────
            RowLayout {
                id: editActionBar
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                implicitHeight: 40
                spacing: Tokens.spacing.small - 2

                IconButton {
                    type: IconButton.Text
                    icon: "arrow_back"
                    onClicked: {
                        root.selectedTileId = "";
                        root.editMode = false;
                    }
                }

                StyledText {
                    text: qsTr("Edit tiles")
                    textPointSize: Tokens.font.size.normal + 1
                    font.weight: Font.DemiBold
                    color: Colours.palette.m3onSurface
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                IconButton {
                    type: IconButton.Text
                    icon: "undo"
                    disabled: root.undoStack.length === 0
                    onClicked: root.undoTileEdit()
                }

                IconButton {
                    type: IconButton.Text
                    icon: "restart_alt"
                    onClicked: root.resetTilesToDefault()
                }

                StyledRect {
                    id: removeBtn
                    readonly property bool canRemove: root.selectedTileId !== "" && root.activeTileEntries.length > 1
                    visible: root.selectedTileId !== ""
                    implicitWidth: removeRow.implicitWidth + Tokens.padding.normal * 2
                    implicitHeight: 34
                    radius: height / 2
                    color: canRemove ? Colours.palette.m3errorContainer : root.inactiveTileColor
                    border.width: 0
                    border.color: "transparent"

                    StateLayer {
                        anchors.fill: parent
                        radius: removeBtn.radius
                        disabled: !removeBtn.canRemove
                        color: Colours.palette.m3onErrorContainer
                        onClicked: root.removeSelectedTile()
                    }

                    RowLayout {
                        id: removeRow
                        anchors.centerIn: parent
                        spacing: 4

                        MaterialIcon {
                            text: "delete"
                            iconPointSize: Tokens.font.size.small + 2
                            color: removeBtn.canRemove ? Colours.palette.m3onErrorContainer : Qt.alpha(Colours.palette.m3onSurface, 0.38)
                        }
                        StyledText {
                            text: qsTr("Remove")
                            textPointSize: Tokens.font.size.small - 1
                            font.weight: Font.DemiBold
                            color: removeBtn.canRemove ? Colours.palette.m3onErrorContainer : Qt.alpha(Colours.palette.m3onSurface, 0.38)
                        }
                    }
                }
            }

            // ── Scrollable Edit Body (Active Grid + Hint + Available Tiles Tray) ──
            Flickable {
                id: trayFlick
                readonly property real screenBudgetH: root.editBudgetH
                readonly property real maxTrayH: Math.max(
                    260,
                    screenBudgetH - Tokens.padding.large * 2 - editActionBar.implicitHeight - editView.spacing - 16
                )
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(maxTrayH, editScrollCol.implicitHeight > 0 ? editScrollCol.implicitHeight : maxTrayH)
                contentWidth: width
                contentHeight: editScrollCol.implicitHeight
                flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds
                interactive: root.draggingTileId === ""
                clip: true

                ColumnLayout {
                    id: editScrollCol
                    width: trayFlick.width
                    spacing: Tokens.spacing.normal

                    // ── Active Grid Box (scrolls with tray like Android) ────
                    StyledRect {
                        id: editBoxFrame
                        Layout.fillWidth: true
                        readonly property real exactGridH: root.editRows * root.cellH + Math.max(0, root.editRows - 1) * root.cellGap
                        Layout.preferredHeight: exactGridH + Tokens.padding.normal * 2
                        radius: Tokens.rounding.large
                        color: Qt.alpha(Colours.palette.m3surfaceContainerLowest, 0.45)
                        border.width: 1.5
                        border.color: (root.selectedTileId !== "" || root.draggingTileId !== "") ? Colours.palette.m3primary : Colours.palette.m3outline
                        clip: true

                        Behavior on Layout.preferredHeight {
                            enabled: root._layoutReady && root.editSettled
                            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                        }

                        Behavior on border.color {
                            CAnim {}
                        }

                        Item {
                            id: editCanvasHost
                            anchors.fill: parent
                            anchors.margins: Tokens.padding.normal
                            clip: false
                            visible: root.editSettled

                            Repeater {
                                model: root.editBaseEntries
                                delegate: ExpressiveTile {
                                    required property var modelData
                                    readonly property var pos: root.editPosFor(modelData.id)
                                    readonly property var resolved: root.resolveTileState(modelData.id)

                                    tileId: modelData.id
                                    colSpan: pos ? pos.colSpan : modelData.colSpan
                                    cellW: root.editCellW
                                    cellH: root.cellH
                                    gap: root.cellGap
                                    slotX: pos ? pos.x : 0
                                    slotY: pos ? pos.y : 0

                                    title: resolved.title
                                    subtitle: resolved.subtitle
                                    icon: resolved.icon
                                    active: resolved.active
                                    editMode: true
                                    selected: root.selectedTileId === modelData.id

                                    onSelectRequested: {
                                        root.selectedTileId = (root.selectedTileId === modelData.id) ? "" : modelData.id;
                                    }
                                    onRemoveRequested: {
                                        root.removeTileById(modelData.id);
                                    }
                                    onColSpanPreview: newSpan => {
                                        root.previewTileSpan(modelData.id, newSpan);
                                    }
                                    onColSpanCommitted: newSpan => {
                                        root.commitTileSpan(modelData.id, newSpan);
                                    }
                                    onDragReorderStarted: {
                                        root.beginTileDrag(modelData.id);
                                    }
                                    onDragReorderMoved: (centerX, centerY) => {
                                        root.reorderDraggedTile(modelData.id, centerX, centerY, root.editCellW, root.cellH, root.cellGap);
                                    }
                                    onDragReorderEnded: {
                                        root.endTileDrag();
                                    }
                                }
                            }
                        }
                    }

                    // ── Helper Hint ──────────────────────────────────────────
                    StyledText {
                        id: editHintText
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        Layout.bottomMargin: 2
                        text: qsTr("Drag to move • Tap to resize")
                        textPointSize: 12
                        font.weight: Font.Medium
                        color: Colours.palette.m3onSurfaceVariant
                        elide: Text.ElideRight
                    }

                    ColumnLayout {
                        id: trayCol
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                    Repeater {
                        model: root.categoryGroups
                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.small - 2

                            StyledText {
                                text: modelData.name
                                textPointSize: 12
                                font.weight: Font.DemiBold
                                color: Colours.palette.m3primary
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: Tokens.spacing.small
                                rowSpacing: Tokens.spacing.small - 2

                                Repeater {
                                    model: modelData.ids
                                    delegate: Item {
                                        required property string modelData
                                        readonly property bool alreadyAdded: root.isTileActive(modelData)
                                        readonly property var info: root.resolveTileState(modelData)

                                        Layout.fillWidth: true
                                        implicitHeight: 56
                                        enabled: !alreadyAdded
                                        opacity: alreadyAdded ? 0.35 : 1.0

                                        StyledRect {
                                            anchors.fill: parent
                                            radius: height / 2
                                            color: alreadyAdded ? Colours.palette.m3surfaceContainer : Colours.palette.m3surfaceContainerHigh
                                            border.width: 0
                                            border.color: "transparent"

                                            StateLayer {
                                                anchors.fill: parent
                                                radius: parent.radius
                                                disabled: alreadyAdded
                                                preventStealing: false
                                                color: Colours.palette.m3onSurface
                                                onClicked: root.addTileById(modelData)
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: Tokens.padding.normal + 2
                                                anchors.rightMargin: Tokens.padding.normal + 2
                                                spacing: Tokens.spacing.small + 2

                                                MaterialIcon {
                                                    text: info.icon
                                                    iconPointSize: Tokens.font.size.normal + 2
                                                    color: Colours.palette.m3onSurface
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1

                                                    StyledText {
                                                        Layout.fillWidth: true
                                                        text: info.title
                                                        textPointSize: Tokens.font.size.small
                                                        font.weight: Font.Medium
                                                        color: Colours.palette.m3onSurface
                                                        elide: Text.ElideRight
                                                    }

                                                    StyledText {
                                                        Layout.fillWidth: true
                                                        visible: text !== ""
                                                        text: info.subtitle ? info.subtitle : ""
                                                        textPointSize: Math.max(10, Tokens.font.size.smaller - 1)
                                                        color: Colours.palette.m3onSurfaceVariant
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }
                                        }

                                        // Circular '+' badge for tiles available to add
                                        StyledRect {
                                            visible: !alreadyAdded
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.topMargin: 2
                                            anchors.rightMargin: 2
                                            width: 20
                                            height: 20
                                            radius: 10
                                            color: Colours.palette.m3primary
                                            border.width: 0
                                            border.color: "transparent"

                                            MaterialIcon {
                                                anchors.centerIn: parent
                                                text: "add"
                                                iconPointSize: 13
                                                color: Colours.palette.m3onPrimary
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
    }
}
