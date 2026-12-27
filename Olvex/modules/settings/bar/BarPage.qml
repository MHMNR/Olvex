

import ".."
import "../ui"
import "../components"
import "../../../components"
import "../../../components/controls"
import "../../../components/containers"
import QtQuick
import Quickshell
import Olvex.Config
import qs.services

Item {
    id: root

    property Session session
    signal back

    function isScreenExcluded(list, name: string): bool {
        return Array.isArray(list) && list.includes(name);
    }

    function setBarScreenEnabled(name: string, on: bool): void {
        if (!GlobalConfig.bar)
            return;
        const cur = Array.isArray(GlobalConfig.bar.excludedScreens) ? GlobalConfig.bar.excludedScreens.slice() : [];
        const next = on ? cur.filter(s => s !== name) : (cur.includes(name) ? cur : cur.concat([name]));
        GlobalConfig.bar.excludedScreens = next;
        GlobalConfig.save();
    }

    function setSecondaryScreenEnabled(name: string, on: bool): void {
        if (!GlobalConfig.bar?.secondaryPanel)
            return;
        const cur = Array.isArray(GlobalConfig.bar.secondaryPanel.excludedScreens) ? GlobalConfig.bar.secondaryPanel.excludedScreens.slice() : [];
        const next = on ? cur.filter(s => s !== name) : (cur.includes(name) ? cur : cur.concat([name]));
        GlobalConfig.bar.secondaryPanel.excludedScreens = next;
        GlobalConfig.save();
    }

    function setNetSpeedEnabled(on: bool): void {
        console.log("Setting netSpeed enabled to", on);
        if (GlobalConfig.bar?.netSpeed) {
            GlobalConfig.bar.netSpeed.enabled = on;
        }
        GlobalConfig.save();
    }

    function netSpeedOn(): bool {
        return GlobalConfig.bar?.netSpeed?.enabled ?? true;
    }

    SettingsPage {
        anchors.fill: parent
        title: qsTr("Bar & Taskbar")
        subtitle: qsTr("Widgets, workspaces and status icons")
        icon: "space_dashboard"
        accent: Colours.palette.m3primary
        onBack: root.back()

        Section {
            title: qsTr("Behavior")
            description: qsTr("How and when the bar appears")
            icon: "settings"

            SettingRow {
                title: qsTr("Always visible")
                description: qsTr("Keep the bar pinned on screen at all times")
                StyledSwitch {
                    checked: Config.bar.persistent
                    onToggled: {
                        GlobalConfig.bar.persistent = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Reveal on hover")
                description: qsTr("Show the bar when the cursor reaches the edge")
                StyledSwitch {
                    checked: Config.bar.showOnHover
                    onToggled: {
                        GlobalConfig.bar.showOnHover = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Scroll to switch workspaces")
                description: qsTr("Change workspace by scrolling over the bar")
                StyledSwitch {
                    checked: Config.bar.scrollActions.workspaces
                    onToggled: {
                        GlobalConfig.bar.scrollActions.workspaces = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Scroll to change brightness")
                description: qsTr("Adjust display brightness by scrolling the bar")
                divider: Quickshell.screens.length > 0
                StyledSwitch {
                    checked: Config.bar.scrollActions.brightness
                    onToggled: {
                        GlobalConfig.bar.scrollActions.brightness = checked;
                        GlobalConfig.save();
                    }
                }
            }
            Repeater {
                model: Quickshell.screens
                delegate: SettingRow {
                    required property int index
                    required property var modelData
                    title: qsTr("Show taskbar on %1").arg(modelData.name)
                    description: `${modelData.width}×${modelData.height}`
                    divider: index < Quickshell.screens.length - 1
                    StyledSwitch {
                        checked: !root.isScreenExcluded(Config.bar.excludedScreens, modelData.name)
                        onToggled: root.setBarScreenEnabled(modelData.name, checked)
                    }
                }
            }
        }

        Section {
            title: qsTr("Secondary panel")
            description: qsTr("Pinned apps strip along the secondary edge")
            icon: "dock_to_bottom"

            SettingRow {
                title: qsTr("Enabled")
                description: qsTr("Show the secondary panel with pinned apps")
                StyledSwitch {
                    checked: Config.bar.secondaryPanel?.enabled ?? true
                    onToggled: {
                        GlobalConfig.bar.secondaryPanel.enabled = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Dock background")
                description: qsTr("Show background container behind pinned apps")
                enabled: Config.bar.secondaryPanel?.enabled ?? true
                opacity: enabled ? 1.0 : 0.38
                Behavior on opacity { Anim { type: Anim.FastEffects } }
                StyledSwitch {
                    enabled: Config.bar.secondaryPanel?.enabled ?? true
                    checked: Visibilities.secondaryPanelDockBackground
                    onToggled: {
                        Visibilities.setSecondaryPanelDockBackground(checked);
                        if (GlobalConfig.bar && GlobalConfig.bar.secondaryPanel) {
                            GlobalConfig.bar.secondaryPanel.dockBackground = checked;
                        }
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Position")
                description: qsTr("Screen edge where the secondary panel is docked")
                enabled: Config.bar.secondaryPanel?.enabled ?? true
                opacity: enabled ? 1.0 : 0.38
                Behavior on opacity { Anim { type: Anim.FastEffects } }
                OptionPicker {
                    enabled: Config.bar.secondaryPanel?.enabled ?? true
                    readonly property string barPos: (Config.bar && Config.bar.position) ? Config.bar.position : "left"
                    readonly property var allPosOptions: [
                        { label: qsTr("Left"), val: "left" },
                        { label: qsTr("Right"), val: "right" },
                        { label: qsTr("Top"), val: "top" },
                        { label: qsTr("Bottom"), val: "bottom" }
                    ]
                    model: allPosOptions.filter(o => o.val !== barPos)
                    currentIndex: {
                        const rawPos = (Config.bar.secondaryPanel && Config.bar.secondaryPanel.position) ? String(Config.bar.secondaryPanel.position) : "";
                        const effPos = (rawPos && rawPos !== barPos) ? rawPos : (barPos === "bottom" ? "top" : "bottom");
                        const idx = model.findIndex(o => o.val === effPos);
                        return idx >= 0 ? idx : 0;
                    }
                    onSelected: i => {
                        if (i >= 0 && i < model.length) {
                            GlobalConfig.bar.secondaryPanel.position = model[i].val;
                            GlobalConfig.save();
                        }
                    }
                }
            }
            SettingRow {
                title: qsTr("Visibility")
                description: qsTr("Always show, hide until hover, or hide when windows overlap")
                divider: Quickshell.screens.length > 0
                enabled: Config.bar.secondaryPanel?.enabled ?? true
                opacity: enabled ? 1.0 : 0.38
                Behavior on opacity { Anim { type: Anim.FastEffects } }
                Segmented {
                    enabled: Config.bar.secondaryPanel?.enabled ?? true
                    model: [{
                            label: qsTr("Always")
                        }, {
                            label: qsTr("Auto hide")
                        }, {
                            label: qsTr("Smart hide")
                        }]
                    currentIndex: {
                        const m = Config.bar.secondaryPanel?.visibilityMode || "always";
                        if (m === "autohide")
                            return 1;
                        if (m === "smarthide")
                            return 2;
                        return 0;
                    }
                    onSelected: i => {
                        GlobalConfig.bar.secondaryPanel.visibilityMode = ["always", "autohide", "smarthide"][i];
                        GlobalConfig.save();
                    }
                }
            }
            Repeater {
                model: Quickshell.screens
                delegate: SettingRow {
                    required property int index
                    required property var modelData
                    title: qsTr("Show secondary panel on %1").arg(modelData.name)
                    description: `${modelData.width}×${modelData.height}`
                    enabled: Config.bar.secondaryPanel?.enabled ?? true
                    opacity: enabled ? 1.0 : 0.38
                    Behavior on opacity { Anim { type: Anim.FastEffects } }
                    divider: index < Quickshell.screens.length - 1
                    StyledSwitch {
                        enabled: Config.bar.secondaryPanel?.enabled ?? true
                        checked: !root.isScreenExcluded(Config.bar.secondaryPanel?.excludedScreens, modelData.name)
                        onToggled: root.setSecondaryScreenEnabled(modelData.name, checked)
                    }
                }
            }
        }

        Section {
            title: qsTr("Workspaces")
            description: qsTr("The workspace indicator shown on the bar")
            icon: "grid_view"

            SettingRow {
                title: qsTr("Workspaces shown")
                description: qsTr("How many workspace dots to display")
                CustomSpinBox {
                    value: Config.bar.workspaces.shown ?? 5
                    min: 1
                    max: 10
                    step: 1
                    onValueModified: v => {
                        GlobalConfig.bar.workspaces.shown = v;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Active indicator")
                description: qsTr("Highlight the currently focused workspace")
                StyledSwitch {
                    checked: Config.bar.workspaces.activeIndicator
                    onToggled: {
                        GlobalConfig.bar.workspaces.activeIndicator = checked;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Active indicator icon")
                description: qsTr("Icon or number style for the active workspace")
                OptionPicker {
                    id: barActiveLabelPicker
                    model: [
                        { label: qsTr("Filled Circle Number"), preview: "❶", isMaterial: false, value: "filled_number" },
                        { label: qsTr("Pacman"), preview: "󰮯", isMaterial: false, value: "󰮯" },
                        { label: qsTr("Star"), preview: "star", isMaterial: true, value: "star" },
                        { label: qsTr("Plain Number"), preview: "1", isMaterial: false, value: "number" },
                        { label: qsTr("Circled Number"), preview: "①", isMaterial: false, value: "circle_number" },
                        { label: qsTr("Arch Linux"), preview: "󰣇", isMaterial: false, value: "󰣇" },
                        { label: qsTr("Fire"), preview: "local_fire_department", isMaterial: true, value: "local_fire_department" },
                        { label: qsTr("Lightning"), preview: "bolt", isMaterial: true, value: "bolt" },
                        { label: qsTr("Sparkles"), preview: "auto_awesome", isMaterial: true, value: "auto_awesome" },
                        { label: qsTr("Rocket"), preview: "rocket_launch", isMaterial: true, value: "rocket_launch" },
                        { label: qsTr("Heart"), preview: "favorite", isMaterial: true, value: "favorite" },
                        { label: qsTr("Terminal"), preview: "terminal", isMaterial: true, value: "terminal" },
                        { label: qsTr("Code"), preview: "code", isMaterial: true, value: "code" },
                        { label: qsTr("Dot"), preview: "circle", isMaterial: true, value: "circle" }
                    ]
                    currentIndex: {
                        const cur = Config.bar.workspaces.activeLabel ?? "󰮯";
                        for (let i = 0; i < model.length; i++) {
                            const v = model[i].value;
                            if (v === cur) return i;
                            if (v === "star" && cur === "") return i;
                            if (v === "local_fire_department" && cur === "󰈸") return i;
                            if (v === "bolt" && (cur === "󱐋" || cur === "zap")) return i;
                            if (v === "auto_awesome" && cur === "󰫢") return i;
                            if (v === "rocket_launch" && cur === "󰄛") return i;
                            if (v === "favorite" && cur === "󰋑") return i;
                            if (v === "terminal" && cur === "󰞷") return i;
                            if (v === "code" && cur === "󰘐") return i;
                            if (v === "circle" && cur === "") return i;
                        }
                        return 0;
                    }
                    onSelected: i => {
                        const opt = model[i];
                        GlobalConfig.bar.workspaces.activeLabel = opt.value;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Show window icons")
                description: qsTr("Display app icons for windows on each workspace")
                StyledSwitch {
                    checked: Config.bar.workspaces.showWindows
                    onToggled: {
                        GlobalConfig.bar.workspaces.showWindows = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Max window icons")
                description: qsTr("Limit the icons shown per workspace")
                CustomSpinBox {
                    value: Config.bar.workspaces.maxWindowIcons ?? 4
                    min: 0
                    max: 10
                    step: 1
                    onValueModified: v => {
                        GlobalConfig.bar.workspaces.maxWindowIcons = v;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Per-monitor workspaces")
                description: qsTr("Show only workspaces on the current display")
                divider: false
                StyledSwitch {
                    checked: GlobalConfig.bar.workspaces.perMonitorWorkspaces
                    onToggled: {
                        GlobalConfig.bar.workspaces.perMonitorWorkspaces = checked;
                        GlobalConfig.save();
                    }
                }
            }
        }

        Section {
            title: qsTr("Workspace Organizer")
            description: qsTr("Long-press the workspace pill or press Super+Tab to organize windows")
            icon: "workspaces"

            SettingRow {
                title: qsTr("Enable organizer")
                description: qsTr("Show the 5×2 workspace overview overlay from taskbar or shortcut")
                StyledSwitch {
                    checked: Visibilities.wsOrganizerEnabled
                    onToggled: {
                        Visibilities.wsOrganizerEnabled = checked;
                    }
                }
            }

            SettingRow {
                title: qsTr("Show group dial")
                description: qsTr("Show the group selector dial and quick-jump chips in the header")
                StyledSwitch {
                    checked: Visibilities.wsOrganizerShowGroupDial
                    onToggled: {
                        Visibilities.wsOrganizerShowGroupDial = checked;
                    }
                }
            }

            SettingRow {
                title: qsTr("Workspace groups")
                description: qsTr("Number of 10-workspace pages available in the organizer")
                CustomSpinBox {
                    value: Visibilities.wsOrganizerGroupCount
                    min: 1
                    max: 10
                    step: 1
                    onValueModified: v => {
                        Visibilities.wsOrganizerGroupCount = v;
                    }
                }
            }

            SettingRow {
                title: qsTr("Quick-launch button")
                description: qsTr("Show + button on empty workspaces to launch apps directly there")
                divider: false
                StyledSwitch {
                    checked: Visibilities.wsOrganizerShowAddButton
                    onToggled: {
                        Visibilities.wsOrganizerShowAddButton = checked;
                    }
                }
            }
        }

        Section {
            title: qsTr("Active window")
            description: qsTr("The focused-window widget")
            icon: "web_asset"

            SettingRow {
                title: qsTr("Compact")
                description: qsTr("Use a smaller, condensed layout")
                StyledSwitch {
                    checked: Config.bar.activeWindow.compact
                    onToggled: {
                        GlobalConfig.bar.activeWindow.compact = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Inverted text alignment")
                description: qsTr("Invert the active window text alignment direction")
                StyledSwitch {
                    checked: Config.bar.activeWindow.inverted
                    onToggled: {
                        GlobalConfig.bar.activeWindow.inverted = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Show popout on hover")
                description: qsTr("Open the active-window popout on hover")
                divider: false
                StyledSwitch {
                    checked: Config.bar.popouts.activeWindow
                    onToggled: {
                        GlobalConfig.bar.popouts.activeWindow = checked;
                        GlobalConfig.save();
                    }
                }
            }
        }

        Section {
            title: qsTr("System tray")
            description: qsTr("The tray-icon area")
            icon: "widgets"

            SettingRow {
                title: qsTr("Background")
                description: qsTr("Draw a container behind the tray icons")
                StyledSwitch {
                    checked: Config.bar.tray.background
                    onToggled: {
                        GlobalConfig.bar.tray.background = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Recolor icons")
                description: qsTr("Tint tray icons to match the theme")
                StyledSwitch {
                    checked: Config.bar.tray.recolour
                    onToggled: {
                        GlobalConfig.bar.tray.recolour = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Compact")
                description: qsTr("Reduce spacing between tray icons")
                divider: false
                StyledSwitch {
                    checked: Config.bar.tray.compact
                    onToggled: {
                        GlobalConfig.bar.tray.compact = checked;
                        GlobalConfig.save();
                    }
                }
            }
        }

        Section {
            title: qsTr("Status icons")
            description: qsTr("Which indicators appear in the bar")
            icon: "toggle_on"

            SettingRow {
                title: qsTr("Audio")
                description: qsTr("Speaker volume and mute state")
                StyledSwitch {
                    checked: Config.bar.status.showAudio
                    onToggled: {
                        GlobalConfig.bar.status.showAudio = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Microphone")
                description: qsTr("Input mute state")
                StyledSwitch {
                    checked: Config.bar.status.showMicrophone
                    onToggled: {
                        GlobalConfig.bar.status.showMicrophone = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Keyboard layout")
                description: qsTr("Current keyboard layout code")
                StyledSwitch {
                    checked: Config.bar.status.showKbLayout
                    onToggled: {
                        GlobalConfig.bar.status.showKbLayout = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Network")
                description: qsTr("Wired/wireless connection status")
                StyledSwitch {
                    checked: Config.bar.status.showNetwork
                    onToggled: {
                        GlobalConfig.bar.status.showNetwork = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Wi‑Fi")
                description: qsTr("Wi‑Fi signal icon")
                StyledSwitch {
                    checked: Config.bar.status.showWifi
                    onToggled: {
                        GlobalConfig.bar.status.showWifi = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Bluetooth")
                description: qsTr("Bluetooth power and connection state")
                StyledSwitch {
                    checked: Config.bar.status.showBluetooth
                    onToggled: {
                        GlobalConfig.bar.status.showBluetooth = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Battery")
                description: qsTr("Charge level and charging state")
                StyledSwitch {
                    checked: Config.bar.status.showBattery
                    onToggled: {
                        GlobalConfig.bar.status.showBattery = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Lock status")
                description: qsTr("Caps and num lock indicators")
                divider: false
                StyledSwitch {
                    checked: Config.bar.status.showLockStatus
                    onToggled: {
                        GlobalConfig.bar.status.showLockStatus = checked;
                        GlobalConfig.save();
                    }
                }
            }
        }

        Section {
            title: qsTr("Clock")
            description: qsTr("The bar clock widget")
            icon: "schedule"

            SettingRow {
                title: qsTr("Background")
                description: qsTr("Draw a container behind the clock")
                StyledSwitch {
                    checked: Config.bar.clock.background
                    onToggled: {
                        GlobalConfig.bar.clock.background = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Show date")
                description: qsTr("Include the date next to the time")
                StyledSwitch {
                    checked: Config.bar.clock.showDate
                    onToggled: {
                        GlobalConfig.bar.clock.showDate = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Show clock icon")
                description: qsTr("Display a small clock glyph")
                divider: false
                StyledSwitch {
                    checked: Config.bar.clock.showIcon
                    onToggled: {
                        GlobalConfig.bar.clock.showIcon = checked;
                        GlobalConfig.save();
                    }
                }
            }
        }

        Section {
            title: qsTr("Network speed")
            description: qsTr("Live upload / download throughput")
            icon: "speed"

            SettingRow {
                title: qsTr("Show network speed")
                description: qsTr("Display live transfer rates in the bar")
                StyledSwitch {
                    checked: root.netSpeedOn()
                    onToggled: root.setNetSpeedEnabled(checked)
                }
            }
            SettingRow {
                title: qsTr("Show icons")
                description: qsTr("Add up/down arrows to the readout")
                StyledSwitch {
                    checked: GlobalConfig.bar?.netSpeed?.showIcons ?? true
                    onToggled: {
                        if (GlobalConfig.bar?.netSpeed)
                            GlobalConfig.bar.netSpeed.showIcons = checked;
                        GlobalConfig.save();
                    }
                }
            }
            SettingRow {
                title: qsTr("Layout")
                description: qsTr("Separate rows or combined into one line")
                Segmented {
                    model: [{
                            label: qsTr("Separate")
                        }, {
                            label: qsTr("Combined")
                        }]
                    currentIndex: (GlobalConfig.bar?.netSpeed?.mode || "separate") === "combined" ? 1 : 0
                    onSelected: i => {
                        console.log("Segmented selected:", i, "=>", i === 1 ? "combined" : "separate");
                        if (GlobalConfig.bar?.netSpeed) {
                            console.log("  → Writing mode to GlobalConfig");
                            GlobalConfig.bar.netSpeed.mode = i === 1 ? "combined" : "separate";
                        }
                        GlobalConfig.save();
                        console.log("  → GlobalConfig.save() called");
                    }
                }
            }
            SettingRow {
                title: qsTr("Refresh interval")
                description: qsTr("How often the speed updates (ms)")
                divider: false
                CustomSpinBox {
                    value: GlobalConfig.bar?.netSpeed?.refreshInterval ?? 1000
                    min: 500
                    max: 10000
                    step: 500
                    onValueModified: v => {
                        if (GlobalConfig.bar?.netSpeed)
                            GlobalConfig.bar.netSpeed.refreshInterval = v;
                        GlobalConfig.save();
                    }
                }
            }
        }
    }
}
