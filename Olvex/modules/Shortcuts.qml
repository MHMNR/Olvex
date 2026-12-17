import QtQuick
import Quickshell
import Quickshell.Io
import Olvex
import Olvex.Internal
import Olvex.Config
import qs.components.misc
import qs.services
import qs.utils
import qs.modules.settings
import "cheatsheet"
import "setup"

Scope {
    id: root

    readonly property bool hasFullscreen: (Hypr.focusedWorkspace && Hypr.focusedWorkspace.toplevels && Hypr.focusedWorkspace.toplevels.values) ? Hypr.focusedWorkspace.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1) : false
    property bool launcherKeyPressed: false
    property var lastPressed: ({})

    function shouldTrigger(name) {
        if (SetupFactory.active) return false;
        if (name === "launcherInterrupt") return true;
        const now = Date.now();
        const last = lastPressed[name] || 0;
        if (now - last < 150) return false;
        lastPressed[name] = now;
        return true;
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "settings"
        description: "Open control center"
        onPressed: {
            if (!root.shouldTrigger("settings")) return;
            WindowFactory.create();
            Visibilities.launcherInterrupted = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "showall"
        description: "Toggle launcher, dashboard and utilities"
        onPressed: {
            if (!root.shouldTrigger("showall")) return;
            if (root.hasFullscreen)
                return;
            const v = Visibilities.getForActive();
            const sepNotif = Boolean(GlobalConfig.qspanel && GlobalConfig.qspanel.panelMode === "separate"
                && GlobalConfig.notificationcenter && GlobalConfig.notificationcenter.enabled);
            const anyOpen = v.launcher || v.dashboard || v.qspanel || (sepNotif && v.notificationcenter);
            const next = !anyOpen;
            Visibilities.bulkShowAllActive = next;
            if (sepNotif)
                v.notificationcenter = next;
            else if (!next)
                v.notificationcenter = false;
            v.qspanel = next;
            v.dashboard = next;
            v.launcher = next;
            Visibilities.launcherInterrupted = true;
            Visibilities.bulkShowAllActive = false;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "dashboard"
        description: "Toggle dashboard"
        onPressed: {
            if (!root.shouldTrigger("dashboard")) return;
            if (root.hasFullscreen)
                return;
            const visibilities = Visibilities.getForActive();
            visibilities.dashboard = !visibilities.dashboard;
            Visibilities.launcherInterrupted = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "powermenu"
        description: "Toggle powermenu menu"
        onPressed: {
            if (!root.shouldTrigger("powermenu")) return;
            if (root.hasFullscreen)
                return;
            const visibilities = Visibilities.getForActive();
            visibilities.powermenu = !visibilities.powermenu;
            Visibilities.launcherInterrupted = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "session"
        description: "Toggle powermenu menu (legacy session alias)"
        onPressed: {
            if (!root.shouldTrigger("powermenu")) return;
            if (root.hasFullscreen)
                return;
            const visibilities = Visibilities.getForActive();
            visibilities.powermenu = !visibilities.powermenu;
            Visibilities.launcherInterrupted = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "launcher"
        description: "Toggle launcher"
        onPressed: {
            if (!root.shouldTrigger("launcher")) return;
            if (!root.launcherKeyPressed) {
                Visibilities.launcherInterrupted = false;
                root.launcherKeyPressed = true;
            }
        }
        onReleased: {
            if (SetupFactory.active) {
                root.launcherKeyPressed = false;
                Visibilities.launcherInterrupted = false;
                return;
            }
            if (root.launcherKeyPressed) {
                Qt.callLater(() => {
                    if (!Visibilities.launcherInterrupted && !root.hasFullscreen && !SetupFactory.active) {
                        const visibilities = Visibilities.getForActive();
                        visibilities.launcher = !visibilities.launcher;
                    }
                    Visibilities.launcherInterrupted = false;
                    root.launcherKeyPressed = false;
                });
            }
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "launcherInterrupt"
        description: "Interrupt launcher keybind"
        onPressed: {
            if (!root.shouldTrigger("launcherInterrupt")) return;
            Visibilities.launcherInterrupted = true;
        }
    }


    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "qspanel"
        description: "Toggle qspanel"
        onPressed: {
            if (!root.shouldTrigger("qspanel")) return;
            if (root.hasFullscreen)
                return;
            const visibilities = Visibilities.getForActive();
            visibilities.qspanel = !visibilities.qspanel;
            Visibilities.launcherInterrupted = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "screenshotRegion"
        description: "Take a region screenshot"
        onPressed: {
            if (!root.shouldTrigger("screenshotRegion")) return;
            Quickshell.execDetached(["olvex", "shell", "picker", "openClip"]);
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "secondaryPanel"
        description: "Toggle secondary panel"
        onPressed: {
            if (!root.shouldTrigger("secondaryPanel") && !root.shouldTrigger("bottomPanel")) return;
            if (root.hasFullscreen)
                return;
            const visibilities = Visibilities.getForActive();
            visibilities.secondaryPanel = !visibilities.secondaryPanel;
            Visibilities.launcherInterrupted = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "wallpapers"
        description: "Open wallpaper selector"
        onPressed: {
            if (!root.shouldTrigger("wallpapers")) return;
            if (root.hasFullscreen)
                return;
            const visibilities = Visibilities.getForActive();
            visibilities.wallpaperLauncher = !visibilities.wallpaperLauncher;
            Visibilities.launcherInterrupted = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "help"
        description: "Toggle keyboard shortcuts help"
        onPressed: {
            if (!root.shouldTrigger("help")) return;
            CheatsheetFactory.toggle();
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "cheatsheet"
        description: "Toggle keyboard shortcuts help"
        onPressed: {
            if (!root.shouldTrigger("cheatsheet")) return;
            CheatsheetFactory.toggle();
        }
    }

    IpcHandler {
        function toggle(drawer: string) {
            if (SetupFactory.active) return;
            if (drawer === "session") drawer = "powermenu";
            if (list().split("\n").includes(drawer)) {
                if (root.hasFullscreen && ["launcher", "powermenu", "dashboard"].includes(drawer))
                    return;
                const visibilities = Visibilities.getForActive();
                visibilities[drawer] = !visibilities[drawer];
            } else {
                console.warn(lc, `Drawer "${drawer}" does not exist`);
            }
        }

        function list(): string {
            const visibilities = Visibilities.getForActive();
            return Object.keys(visibilities).filter(k => typeof visibilities[k] === "boolean").join("\n");
        }

        function openWallpapers() {
            if (SetupFactory.active) return;
            const visibilities = Visibilities.getForActive();
            visibilities.launcherSearchText = `${Config.launcher.actionPrefix}wallpaper `;
            visibilities.launcher = true;
        }

        target: "drawers"
    }

    IpcHandler {
        function toggle() {
            if (SetupFactory.active || !Visibilities.wsOrganizerEnabled) return;
            Visibilities.toggleWorkspaceOrganizer();
        }

        target: "workspaces"
    }

    IpcHandler {
        function open(page: string, section: string) {
            if (SetupFactory.active) return;
            const props = {};
            if (page) props.active = page;
            if (section) {
                if (section === "wallpapers:store") {
                    props.activeSection = "wallpapers";
                    props.wallpapersTab = 1;
                } else {
                    props.activeSection = section;
                }
            }
            WindowFactory.create(null, props);
        }

        target: "settings"
    }

    IpcHandler {
        function info(title: string, message: string, icon: string) {
            Toaster.toast(title, message, icon, Toast.Info);
        }

        function success(title: string, message: string, icon: string) {
            Toaster.toast(title, message, icon, Toast.Success);
        }

        function warn(title: string, message: string, icon: string) {
            Toaster.toast(title, message, icon, Toast.Warning);
        }

        function error(title: string, message: string, icon: string) {
            Toaster.toast(title, message, icon, Toast.Error);
        }

        target: "toaster"
    }

    IpcHandler {
        target: "resizer"
        function pip() {
            WindowResizer.pipActiveWindow();
        }
        function pipWindow(address: string) {
            WindowResizer.pipWindow(address);
        }
    }

    IpcHandler {
        target: "charging"
        function ripple() {
            Visibilities.triggerChargingRipple();
        }
    }

    IpcHandler {
        target: "icons"
        function reload(theme: string) {
            Icons.reloadIcons(theme);
        }
        function get(): string {
            return Icons.currentTheme;
        }
    }

    // Setup wizard test entry (UI preview only; backend sockets are disconnected).
    IpcHandler {
        target: "setup"
        function toggle() {
            SetupFactory.toggle();
        }
        function open() {
            SetupFactory.open();
        }
        function close() {
            SetupFactory.close();
        }
    }

    IpcHandler {
        target: "help"
        function toggle() {
            if (SetupFactory.active) return;
            CheatsheetFactory.toggle();
        }
        function open() {
            if (SetupFactory.active) return;
            CheatsheetFactory.open();
        }
        function close() {
            CheatsheetFactory.close();
        }
    }

    IpcHandler {
        target: "cheatsheet"
        function toggle() {
            if (SetupFactory.active) return;
            CheatsheetFactory.toggle();
        }
        function open() {
            if (SetupFactory.active) return;
            CheatsheetFactory.open();
        }
        function close() {
            CheatsheetFactory.close();
        }
    }

    LoggingCategory {
        id: lc

        name: "olvex.qml.shortcuts"
        defaultLogLevel: LoggingCategory.Info
    }
}
