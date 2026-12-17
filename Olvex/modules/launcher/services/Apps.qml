pragma Singleton

import QtQuick
import Quickshell
import Olvex
import Olvex.Config
import qs.services
import qs.utils

Searcher {
    id: root

    property var _allAppsCache: []

    onCatalogChanged: warmCatalog()

    function warmCatalog() {
        if (_allAppsCache.length === 0)
            _allAppsCache = query("").map(e => e.entry);
    }

    function invalidateCatalog() {
        _allAppsCache = [];
        warmCatalog();
    }

    Connections {
        target: Icons
        function onIconThemeChanged() {
            root.invalidateCatalog();
        }
    }

    function launch(entry) {
        if (!entry) return;
        appDb.incrementFrequency(entry.id);

        const targetWs = Visibilities.targetWorkspaceForLaunch;
        const targetSpecial = Visibilities.targetSpecialWorkspaceForLaunch;
        if (targetWs > 0 || targetSpecial !== "") {
            Visibilities.targetWorkspaceForLaunch = -1;
            Visibilities.targetSpecialWorkspaceForLaunch = "";
            const directArgs = entry.runInTerminal
                ? [...GlobalConfig.general.apps.terminal, `${Quickshell.shellDir}/assets/wrap_term_launch.sh`, ...entry.command]
                : [...entry.command];
            const shQuote = s => "'" + String(s).replace(/'/g, "'\\''") + "'";
            const wdPrefix = entry.workingDirectory ? ("cd " + shQuote(entry.workingDirectory) + " && ") : "";
            const shellCmd = wdPrefix + directArgs.map(shQuote).join(" ");
            const luaCmd = shellCmd.replace(/\\/g, "\\\\").replace(/"/g, "\\\"");
            const wsSpec = targetSpecial !== "" ? `special:${targetSpecial} silent` : `${targetWs} silent`;
            const luaExpr = `hl.dsp.exec_cmd("${luaCmd}", { workspace = "${wsSpec}" })`;
            Quickshell.execDetached({
                command: ["hyprctl", "dispatch", luaExpr],
                workingDirectory: entry.workingDirectory
            });
            return;
        }

        const cmdArgs = entry.runInTerminal
            ? ["app2unit", "--", ...GlobalConfig.general.apps.terminal, `${Quickshell.shellDir}/assets/wrap_term_launch.sh`, ...entry.command]
            : ["app2unit", "--", ...entry.command];

        Quickshell.execDetached({
            command: cmdArgs,
            workingDirectory: entry.workingDirectory
        });
    }

    function setKeysAndWeights(newKeys, newWeights) {
        let keysChanged = !keys || keys.length !== newKeys.length || keys.some((v, i) => v !== newKeys[i]);
        let weightsChanged = !weights || weights.length !== newWeights.length || weights.some((v, i) => v !== newWeights[i]);
        if (keysChanged) keys = newKeys;
        if (weightsChanged) weights = newWeights;
    }

    function search(text) {
        const prefix = GlobalConfig.launcher.specialPrefix;

        if (text.startsWith(`${prefix}i `)) {
            setKeysAndWeights(["id", "name"], [0.9, 0.1]);
        } else if (text.startsWith(`${prefix}c `)) {
            setKeysAndWeights(["categories", "name"], [0.9, 0.1]);
        } else if (text.startsWith(`${prefix}d `)) {
            setKeysAndWeights(["comment", "name"], [0.9, 0.1]);
        } else if (text.startsWith(`${prefix}e `)) {
            setKeysAndWeights(["execString", "name"], [0.9, 0.1]);
        } else if (text.startsWith(`${prefix}w `)) {
            setKeysAndWeights(["startupClass", "name"], [0.9, 0.1]);
        } else if (text.startsWith(`${prefix}g `)) {
            setKeysAndWeights(["genericName", "name"], [0.9, 0.1]);
        } else if (text.startsWith(`${prefix}k `)) {
            setKeysAndWeights(["keywords", "name"], [0.9, 0.1]);
        } else {
            setKeysAndWeights(["name"], [1]);

            if (!text.startsWith(`${prefix}t `)) {
                return query(text).map(e => e.entry);
            }
        }

        const results = query(text.slice(prefix.length + 2)).map(e => e.entry);
        if (text.startsWith(`${prefix}t `))
            return results.filter(a => a.runInTerminal);
        return results;
    }

    function selector(item) {
        return keys.map(k => item[k]).join(" ");
    }

    catalog: appDb.apps
    useFuzzy: GlobalConfig.launcher.useFuzzy.apps

    AppDb {
        id: appDb

        path: `${Paths.state}/apps.sqlite`
        favouriteApps: GlobalConfig.launcher.favouriteApps
        entries: DesktopEntries.applications.values.filter(a => !Strings.testRegexList(GlobalConfig.launcher.hiddenApps, a.id))
    }

}
