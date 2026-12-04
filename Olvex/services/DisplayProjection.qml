pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Olvex.Config
import qs.services

Singleton {
    id: root

    property string activeProjection: props.activeProjection || "expand"
    property var allMonitors: []
    property bool hasExternalMonitor: false
    property var savedGeometry: ({})
    property string _pendingMode: ""

    Process {
        id: queryProc
        command: ["hyprctl", "-j", "monitors", "all"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const raw = JSON.parse(text);
                    if (Array.isArray(raw))
                        root._handleMonitorList(raw);
                } catch (e) {
                    console.warn("[DisplayProjection] Error parsing monitors:", e);
                }
            }
        }
    }

    Timer {
        id: syncTimer
        interval: 400
        repeat: false
        onTriggered: {
            root.refresh();
            if (typeof DisplayManager !== "undefined" && DisplayManager)
                DisplayManager.refresh();
        }
    }

    Connections {
        target: Hypr.monitors
        function onValuesChanged() {
            syncTimer.restart();
        }
    }

    Component.onCompleted: {
        root.refresh();
    }

    function refresh() {
        if (queryProc.running)
            return;
        queryProc.running = true;
    }

    function splitMonitors(list) {
        if (!Array.isArray(list) || list.length === 0)
            return { primary: null, externals: [] };
        let primary = list.find(m => /^(eDP|LVDS|DSI)/i.test(m.name || ""));
        if (!primary)
            primary = list[0];
        const externals = list.filter(m => m && m.name !== primary.name);
        return { primary: primary, externals: externals };
    }

    function _handleMonitorList(raw) {
        root.allMonitors = raw;
        const split = splitMonitors(raw);
        const primary = split.primary;
        const externals = split.externals;
        root.hasExternalMonitor = externals.length > 0;

        const nextSaved = Object.assign({}, root.savedGeometry);
        const inExpand = Boolean(primary && !primary.disabled && externals.some(e => !e.disabled && (!e.mirrorOf || e.mirrorOf === "none")));
        for (let i = 0; i < raw.length; i++) {
            const m = raw[i];
            if (!m || !m.name || m.disabled || !(m.width > 0 && m.height > 0))
                continue;
            const prev = nextSaved[m.name];
            nextSaved[m.name] = {
                mode: `${m.width}x${m.height}@${Number(m.refreshRate || 60).toFixed(2)}`,
                position: (inExpand || !prev || !prev.position) ? `${Math.round(m.x || 0)}x${Math.round(m.y || 0)}` : prev.position,
                scale: Number(m.scale) || 1,
                transform: parseInt(m.transform) || 0,
                vrr: typeof m.vrr === "number" ? m.vrr : (m.vrr ? 1 : 0),
                cm: m.colorManagementPreset || "srgb"
            };
        }
        root.savedGeometry = nextSaved;

        if (!root._pendingMode) {
            let detected = "expand";
            if (externals.length === 0 || externals.every(e => !!e.disabled)) {
                detected = "primary";
            } else if (primary && !!primary.disabled && externals.some(e => !e.disabled)) {
                detected = "secondary";
            } else if (externals.some(e => !e.disabled && e.mirrorOf && e.mirrorOf !== "none")) {
                detected = "mirror";
            }
            root.activeProjection = detected;
            props.activeProjection = detected;
        }

        if (root._pendingMode) {
            const pending = root._pendingMode;
            root._pendingMode = "";
            root._executeProjection(pending);
        }
    }

    function _formatLuaRule(rule) {
        const out = rule.output;
        if (rule.disable)
            return `hl.monitor({ output = '${out}', disabled = true })`;
        let lua = `hl.monitor({ output = '${out}', disabled = false, mode = '${rule.mode || "preferred"}', position = '${rule.position || "auto"}', scale = ${rule.scale ?? 1}`;
        if (rule.mirror) {
            lua += `, mirror = '${rule.mirror}'`;
        } else {
            // Hyprland keeps an old mirror when the field is omitted; clear it explicitly
            lua += `, mirror = ''`;
            if (rule.transform !== undefined && rule.transform !== 0)
                lua += `, transform = ${rule.transform}`;
            if (rule.vrr !== undefined && rule.vrr !== 0)
                lua += `, vrr = ${rule.vrr}`;
        }
        if (rule.cm && rule.cm !== "srgb")
            lua += `, cm = '${rule.cm}'`;
        lua += ` })`;
        return lua;
    }

    function _formatKeywordRule(rule) {
        const out = rule.output;
        if (rule.disable)
            return `${out},disable`;
        let kw = `${out},${rule.mode || "preferred"},${rule.position || "auto"},${rule.scale ?? 1}`;
        if (rule.mirror) {
            kw += `,mirror,${rule.mirror}`;
        } else {
            if (rule.transform !== undefined && rule.transform !== 0)
                kw += `,transform,${rule.transform}`;
            if (rule.vrr !== undefined && rule.vrr !== 0)
                kw += `,vrr,${rule.vrr}`;
        }
        if (rule.cm && rule.cm !== "srgb")
            kw += `,cm,${rule.cm}`;
        return kw;
    }

    function applyProjection(mode) {
        if (root.allMonitors.length === 0) {
            root._pendingMode = mode;
            root.refresh();
            return;
        }
        root._executeProjection(mode);
    }

    function _executeProjection(mode) {
        const split = splitMonitors(root.allMonitors);
        const primary = split.primary;
        const externals = split.externals;
        if (!primary)
            return;

        if (mode !== "primary" && externals.length === 0) {
            root.activeProjection = "primary";
            props.activeProjection = "primary";
            return;
        }

        const pInfo = root.savedGeometry[primary.name] || {};
        const rules = [];

        if (mode === "primary") {
            rules.push({
                output: primary.name,
                mode: pInfo.mode || "preferred",
                position: "auto",
                scale: pInfo.scale ?? 1,
                transform: pInfo.transform ?? 0,
                vrr: pInfo.vrr ?? 0,
                cm: pInfo.cm || "srgb"
            });
            for (let i = 0; i < externals.length; i++)
                rules.push({ output: externals[i].name, disable: true });
        } else if (mode === "secondary") {
            // Enable external outputs before disabling primary so Hyprland never has 0 active outputs
            for (let i = 0; i < externals.length; i++) {
                const ext = externals[i];
                const eInfo = root.savedGeometry[ext.name] || {};
                rules.push({
                    output: ext.name,
                    mode: eInfo.mode || "preferred",
                    position: i === 0 ? "auto" : "auto-right",
                    scale: eInfo.scale ?? 1,
                    transform: eInfo.transform ?? 0,
                    vrr: eInfo.vrr ?? 0,
                    cm: eInfo.cm || "srgb"
                });
            }
            rules.push({ output: primary.name, disable: true });
        } else if (mode === "mirror") {
            rules.push({
                output: primary.name,
                mode: pInfo.mode || "preferred",
                position: "auto",
                scale: pInfo.scale ?? 1,
                transform: pInfo.transform ?? 0,
                vrr: pInfo.vrr ?? 0,
                cm: pInfo.cm || "srgb"
            });
            for (let i = 0; i < externals.length; i++) {
                const ext = externals[i];
                const eInfo = root.savedGeometry[ext.name] || {};
                rules.push({
                    output: ext.name,
                    mode: eInfo.mode || "preferred",
                    position: "auto",
                    scale: eInfo.scale ?? 1,
                    mirror: primary.name
                });
            }
        } else {
            rules.push({
                output: primary.name,
                mode: pInfo.mode || "preferred",
                position: pInfo.position || "auto",
                scale: pInfo.scale ?? 1,
                transform: pInfo.transform ?? 0,
                vrr: pInfo.vrr ?? 0,
                cm: pInfo.cm || "srgb"
            });
            for (let i = 0; i < externals.length; i++) {
                const ext = externals[i];
                const eInfo = root.savedGeometry[ext.name] || {};
                rules.push({
                    output: ext.name,
                    mode: eInfo.mode || "preferred",
                    position: eInfo.position || "auto-right",
                    scale: eInfo.scale ?? 1,
                    transform: eInfo.transform ?? 0,
                    vrr: eInfo.vrr ?? 0,
                    cm: eInfo.cm || "srgb"
                });
            }
        }

        let luaCmds = "";
        let kwCmds = "";
        for (let i = 0; i < rules.length; i++) {
            const cur = root.allMonitors.find(m => m && m.name === rules[i].output);
            const wasMirrored = Boolean(cur && cur.mirrorOf !== undefined && String(cur.mirrorOf) !== "none" && String(cur.mirrorOf) !== "");
            if (wasMirrored && !rules[i].disable && !rules[i].mirror) {
                // Tear down the stale mirror link before re-enabling as a normal output
                const off = _formatLuaRule({ output: rules[i].output, disable: true }).replace(/"/g, '\\"');
                const offKw = _formatKeywordRule({ output: rules[i].output, disable: true }).replace(/"/g, '\\"');
                luaCmds += `    hyprctl eval "${off}"\n`;
                kwCmds += `    hyprctl keyword monitor "${offKw}"\n`;
            }
            const lua = _formatLuaRule(rules[i]).replace(/"/g, '\\"');
            const kw = _formatKeywordRule(rules[i]).replace(/"/g, '\\"');
            luaCmds += `    hyprctl eval "${lua}"\n`;
            kwCmds += `    hyprctl keyword monitor "${kw}"\n`;
        }

        const script =
            `if [ "$(hyprctl eval "return 'ok'" 2>/dev/null)" = "ok" ]; then\n` +
            luaCmds +
            `else\n` +
            kwCmds +
            `fi\n`;

        root.activeProjection = mode;
        props.activeProjection = mode;
        Quickshell.execDetached(["bash", "-c", script]);
        syncTimer.restart();
    }

    PersistentProperties {
        id: props
        property string activeProjection
        reloadableId: "displayProjection"
    }
}
