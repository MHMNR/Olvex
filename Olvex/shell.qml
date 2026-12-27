//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_AUTO_SCREEN_SCALE_FACTOR=1
//@ pragma Env QT_ENABLE_HIGHDPI_SCALING=1
//@ pragma Env QT_SCALE_FACTOR_ROUNDING_POLICY=PassThrough
//@ pragma Env QT_ENABLE_HTTP2=0
//@ pragma Env QT_LOGGING_RULES=qt.qml.propertyCache.append.warning=false;quickshell.dbus.properties.warning=false;quickshell.dbus.warning=false;qt.qpa.wayland.textinput*=false;qt.qpa.wayland*=false;qt.network*=false;qt.svg*=false;qt.quick.image*=false
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000
// QSG_RENDER_LOOP is set dynamically in Hyprland env.lua / scripts/olvex (threaded on bare metal, basic in VMs).
// CMake installs Olvex QML plugins into /usr/lib/qt6/qml; dev builds prepend build/qml via scripts/olvex.
// Let Qt Multimedia / FFmpeg auto-select compatible decoding (forcing cuda breaks iGPU Wayland VideoOutput)
// Dev-only debug (enable with OLVEX_DEV=1 when launching qs):
// QML_IMPORT_TRACE=1, QT_DEBUG_PLUGINS=1, QML_DEBUG=1,
// QT_LOGGING_RULES=*.debug=true;qml.debug=true;quickshell.*.debug=true

import "modules"
import "modules/drawers"
import "modules/background"
import "modules/areapicker"
import "modules/lock"
import "modules/setup"
import "modules/olvex" as Olvex
import Olvex.Internal
import Quickshell
import QtQuick
import qs.utils
import qs.services

ShellRoot {
    settings.watchFiles: Quickshell.env("OLVEX_DEV") === "1"
    readonly property bool _initApps: {
        Qt.application.name = "Olvex";
        Qt.application.organization = "Olvex";
        return true;
    }
    readonly property bool olvexWallpaperCyclingActive: Olvex.WallpaperCyclingServiceOlvex.cyclingActive

    Timer {
        id: deferredInitTimer
        interval: 700
        running: true
        repeat: false
        onTriggered: {
            void WindowResizer.active;
            void CpuProfile.enabled;
            void NightLight.enabled;
            void AccountFaces.faces.length;
            void HardwareButtons.hasOwnProperty("objectName");
            void UiSounds.hasOwnProperty("objectName");
        }
    }

    Background { id: bg }
    Shortcuts {}

    Loader {
        active: SetupFactory.shellAllowed
        sourceComponent: Drawers {}
    }
    Loader {
        active: SetupFactory.shellAllowed
        sourceComponent: AreaPicker {}
    }
    Loader {
        id: lockLoader
        active: SetupFactory.shellAllowed
        sourceComponent: Lock {}
    }
    Loader {
        active: SetupFactory.shellAllowed
        sourceComponent: ConfigToasts {}
    }
    Loader {
        active: SetupFactory.shellAllowed
        sourceComponent: BatteryMonitor {}
    }
    Loader {
        active: SetupFactory.shellAllowed
        sourceComponent: UsbMonitor {}
    }
    Loader {
        active: SetupFactory.shellAllowed && lockLoader.item !== null
        sourceComponent: IdleMonitors {
            lock: lockLoader.item
        }
    }
}
