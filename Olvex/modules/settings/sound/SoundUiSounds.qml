import ".."
import "../ui"
import "../components"
import "../../../components"
import "../../../components/controls"
import "../../../components/containers"
import qs.components.filedialog
import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.services

Item {
    id: root

    property Session session
    property string targetSoundProp: ""
    property var customSounds: []

    opacity: 0
    y: 10
    Component.onCompleted: cascadeIn.start()

    ParallelAnimation {
        id: cascadeIn
        NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: Tokens.anim.durations.large; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "y"; to: 0; duration: Tokens.anim.durations.large; easing.type: Easing.OutCubic }
    }

    readonly property var defaultSoundOptions: [
        { label: qsTr("Charger In"), val: "charger-in.mp3" },
        { label: qsTr("Charger Out"), val: "charger-out.mp3" },
        { label: qsTr("Device Connect"), val: "device-in.mp3" },
        { label: qsTr("Device Disconnect"), val: "device-out.mp3" },
        { label: qsTr("Notification 1"), val: "notif.mp3" },
        { label: qsTr("Notification 2"), val: "notif2.mp3" },
        { label: qsTr("Notification 3"), val: "notif3.mp3" },
        { label: qsTr("Notification Urgent"), val: "notificationV.mp3" },
        { label: qsTr("Toast Message"), val: "toast.mp3" },
        { label: qsTr("Warning Alert"), val: "warning.mp3" }
    ]

    function getAllOptions(currentVal) {
        let list = [...root.defaultSoundOptions];
        for (let i = 0; i < root.customSounds.length; i++) {
            const p = root.customSounds[i];
            if (!list.some(item => item.val === p)) {
                list.push({ label: UiSounds.soundLabel(p), val: p });
            }
        }
        if (currentVal && currentVal.startsWith("/") && !list.some(item => item.val === currentVal)) {
            list.push({ label: UiSounds.soundLabel(currentVal), val: currentVal });
        }
        list.push({ label: qsTr("Browse custom file..."), val: "__BROWSE__" });
        return list;
    }

    function idxOfSound(options, soundVal, defaultVal) {
        const val = soundVal || defaultVal;
        for (let i = 0; i < options.length; i++) {
            if (options[i].val === val)
                return i;
        }
        return 0;
    }

    function openPickerFor(propName) {
        root.targetSoundProp = propName;
        soundPicker.open();
    }

    readonly property FileDialog soundPicker: FileDialog {
        title: qsTr("Select Custom Audio File")
        filterLabel: qsTr("Audio Files (*.mp3, *.wav, *.ogg, *.flac, *.m4a, *.opus)")
        filters: ["*.mp3", "*.wav", "*.ogg", "*.flac", "*.m4a", "*.opus"]
        initialCwd: ["Home"]

        onAccepted: path => {
            let urlPath = path;
            if (urlPath.startsWith("file://")) {
                urlPath = urlPath.substring(7);
            }
            if (!urlPath) return;

            if (!root.customSounds.includes(urlPath)) {
                root.customSounds = [...root.customSounds, urlPath];
            }

            if (root.targetSoundProp && GlobalConfig.services.uiSounds[root.targetSoundProp] !== undefined) {
                GlobalConfig.services.uiSounds[root.targetSoundProp] = urlPath;
                GlobalConfig.save();
                UiSounds.preview(urlPath);
            }
        }
    }

    implicitHeight: (col ? col.implicitHeight : 0) + Tokens.padding.large * 2

    component SoundControlRow: RowLayout {
        id: scRow
        spacing: Tokens.spacing.normal

        required property string propName
        required property string soundValue
        property bool isCategoryEnabled: true
        property bool showSwitch: false
        property bool switchValue: true
        signal soundChanged(string newSound)
        signal switchToggled(bool enabled)

        readonly property var opts: root.getAllOptions(scRow.soundValue)
        readonly property bool effectivelyEnabled: scRow.isCategoryEnabled && GlobalConfig.services.uiSounds.enabled

        OptionPicker {
            id: picker
            Layout.preferredWidth: Math.max(160, picker.implicitWidth)
            model: scRow.opts
            currentIndex: root.idxOfSound(scRow.opts, scRow.soundValue, "")
            enabled: scRow.effectivelyEnabled
            opacity: enabled ? 1.0 : 0.45

            onSelected: idx => {
                if (idx >= 0 && idx < scRow.opts.length) {
                    const chosen = scRow.opts[idx].val;
                    if (chosen === "__BROWSE__") {
                        root.openPickerFor(scRow.propName);
                    } else {
                        scRow.soundChanged(chosen);
                        UiSounds.preview(chosen);
                    }
                }
            }
        }

        IconButton {
            type: IconButton.Tonal
            icon: "play_arrow"
            iconPointSize: Tokens.font.size.normal
            disabled: !scRow.effectivelyEnabled
            opacity: scRow.effectivelyEnabled ? 1.0 : 0.45
            onClicked: {
                UiSounds.preview(scRow.soundValue);
            }
        }

        IconButton {
            type: IconButton.Text
            icon: "folder_open"
            iconPointSize: Tokens.font.size.normal
            disabled: !scRow.effectivelyEnabled
            opacity: scRow.effectivelyEnabled ? 1.0 : 0.45
            onClicked: {
                root.openPickerFor(scRow.propName);
            }
        }

        StyledSwitch {
            visible: scRow.showSwitch
            checked: scRow.switchValue
            enabled: GlobalConfig.services.uiSounds.enabled
            onToggled: {
                scRow.switchToggled(checked);
            }
        }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Tokens.padding.large
        anchors.rightMargin: Tokens.padding.large
        anchors.topMargin: Tokens.padding.large
        spacing: Tokens.spacing.large

        // ── General / Master Controls Section ──
        Section {
            Layout.fillWidth: true
            title: qsTr("General")
            description: qsTr("Master toggle and volume for desktop audio feedback")
            icon: "volume_up"
            accentColor: Colours.palette.m3primary

            SettingRow {
                title: qsTr("UI Sound Effects")
                description: qsTr("Play audio feedback for desktop events")
                StyledSwitch {
                    checked: GlobalConfig.services.uiSounds.enabled
                    onToggled: {
                        GlobalConfig.services.uiSounds.enabled = checked;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Effects volume")
                description: qsTr("Master volume level for UI sound effects")
                StyledSlider {
                    width: 200
                    from: 0.05
                    to: 1.0
                    stepSize: 0.05
                    value: GlobalConfig.services.uiSounds.volume || 0.8
                    valueAsPercent: true
                    enabled: GlobalConfig.services.uiSounds.enabled
                    onMoved: {
                        GlobalConfig.services.uiSounds.volume = value;
                        GlobalConfig.save();
                    }
                    onPressedChanged: {
                        if (!pressed) {
                            UiSounds.preview("toast.mp3");
                        }
                    }
                }
            }
        }

        // ── Notifications Section ──
        Section {
            title: qsTr("Notifications")
            description: qsTr("Audio chimes for incoming desktop notifications")
            icon: "notifications"
            accentColor: Colours.palette.m3tertiary

            SettingRow {
                title: qsTr("Enable notification sounds")
                description: qsTr("Play chimes for incoming desktop notifications")
                enabled: GlobalConfig.services.uiSounds.enabled
                StyledSwitch {
                    checked: GlobalConfig.services.uiSounds.notifications
                    enabled: GlobalConfig.services.uiSounds.enabled
                    onToggled: {
                        GlobalConfig.services.uiSounds.notifications = checked;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Notification chime")
                description: qsTr("Sound for regular desktop notifications")
                enabled: GlobalConfig.services.uiSounds.enabled && GlobalConfig.services.uiSounds.notifications
                SoundControlRow {
                    propName: "notificationsSound"
                    soundValue: GlobalConfig.services.uiSounds.notificationsSound || "notif.mp3"
                    isCategoryEnabled: GlobalConfig.services.uiSounds.notifications
                    onSoundChanged: s => {
                        GlobalConfig.services.uiSounds.notificationsSound = s;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Urgent notification")
                description: qsTr("Sound for high-priority / critical alerts")
                enabled: GlobalConfig.services.uiSounds.enabled && GlobalConfig.services.uiSounds.notifications
                SoundControlRow {
                    propName: "notificationsUrgentSound"
                    soundValue: GlobalConfig.services.uiSounds.notificationsUrgentSound || "notificationV.mp3"
                    isCategoryEnabled: GlobalConfig.services.uiSounds.notifications
                    onSoundChanged: s => {
                        GlobalConfig.services.uiSounds.notificationsUrgentSound = s;
                        GlobalConfig.save();
                    }
                }
            }
        }

        // ── Power & Battery Section ──
        Section {
            title: qsTr("Power & Battery")
            description: qsTr("Sounds for AC adapter state and battery alerts")
            icon: "battery_charging_full"
            accentColor: Colours.palette.m3primary

            SettingRow {
                title: qsTr("Enable power & battery sounds")
                description: qsTr("Play audio when charger connects or disconnects")
                enabled: GlobalConfig.services.uiSounds.enabled
                StyledSwitch {
                    checked: GlobalConfig.services.uiSounds.charger
                    enabled: GlobalConfig.services.uiSounds.enabled
                    onToggled: {
                        GlobalConfig.services.uiSounds.charger = checked;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Charger connected")
                description: qsTr("Sound when AC adapter is plugged in")
                enabled: GlobalConfig.services.uiSounds.enabled && GlobalConfig.services.uiSounds.charger
                SoundControlRow {
                    propName: "chargerInSound"
                    soundValue: GlobalConfig.services.uiSounds.chargerInSound || "charger-in.mp3"
                    isCategoryEnabled: GlobalConfig.services.uiSounds.charger
                    onSoundChanged: s => {
                        GlobalConfig.services.uiSounds.chargerInSound = s;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Charger disconnected")
                description: qsTr("Sound when AC adapter is unplugged")
                enabled: GlobalConfig.services.uiSounds.enabled && GlobalConfig.services.uiSounds.charger
                SoundControlRow {
                    propName: "chargerOutSound"
                    soundValue: GlobalConfig.services.uiSounds.chargerOutSound || "charger-out.mp3"
                    isCategoryEnabled: GlobalConfig.services.uiSounds.charger
                    onSoundChanged: s => {
                        GlobalConfig.services.uiSounds.chargerOutSound = s;
                        GlobalConfig.save();
                    }
                }
            }
        }

        // ── Devices & Peripherals Section ──
        Section {
            title: qsTr("Devices & Peripherals")
            description: qsTr("Sounds for Bluetooth and USB device connections")
            icon: "devices"
            accentColor: Colours.palette.m3secondary

            SettingRow {
                title: qsTr("Enable peripheral connection sounds")
                description: qsTr("Play audio when external devices connect or disconnect")
                enabled: GlobalConfig.services.uiSounds.enabled
                StyledSwitch {
                    checked: GlobalConfig.services.uiSounds.device
                    enabled: GlobalConfig.services.uiSounds.enabled
                    onToggled: {
                        GlobalConfig.services.uiSounds.device = checked;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Device connected")
                description: qsTr("Sound when a peripheral connects")
                enabled: GlobalConfig.services.uiSounds.enabled && GlobalConfig.services.uiSounds.device
                SoundControlRow {
                    propName: "deviceInSound"
                    soundValue: GlobalConfig.services.uiSounds.deviceInSound || "device-in.mp3"
                    isCategoryEnabled: GlobalConfig.services.uiSounds.device
                    onSoundChanged: s => {
                        GlobalConfig.services.uiSounds.deviceInSound = s;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Device disconnected")
                description: qsTr("Sound when a peripheral disconnects")
                enabled: GlobalConfig.services.uiSounds.enabled && GlobalConfig.services.uiSounds.device
                SoundControlRow {
                    propName: "deviceOutSound"
                    soundValue: GlobalConfig.services.uiSounds.deviceOutSound || "device-out.mp3"
                    isCategoryEnabled: GlobalConfig.services.uiSounds.device
                    onSoundChanged: s => {
                        GlobalConfig.services.uiSounds.deviceOutSound = s;
                        GlobalConfig.save();
                    }
                }
            }
        }

        // ── Toasts & Alerts Section ──
        Section {
            title: qsTr("Toasts & Alerts")
            description: qsTr("Sounds for toast messages and system warnings")
            icon: "campaign"
            accentColor: Colours.palette.m3primary

            SettingRow {
                title: qsTr("Toast notification")
                description: qsTr("Sound played when a toast popup message appears")
                divider: true
                SoundControlRow {
                    propName: "toastSound"
                    soundValue: GlobalConfig.services.uiSounds.toastSound || "toast.mp3"
                    isCategoryEnabled: GlobalConfig.services.uiSounds.toasts
                    showSwitch: true
                    switchValue: GlobalConfig.services.uiSounds.toasts
                    onSoundChanged: s => {
                        GlobalConfig.services.uiSounds.toastSound = s;
                        GlobalConfig.save();
                    }
                    onSwitchToggled: e => {
                        GlobalConfig.services.uiSounds.toasts = e;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("System warning / Alert")
                description: qsTr("Sound for low battery and critical warnings")
                divider: false
                SoundControlRow {
                    propName: "warningSound"
                    soundValue: GlobalConfig.services.uiSounds.warningSound || "warning.mp3"
                    isCategoryEnabled: GlobalConfig.services.uiSounds.warnings
                    showSwitch: true
                    switchValue: GlobalConfig.services.uiSounds.warnings
                    onSoundChanged: s => {
                        GlobalConfig.services.uiSounds.warningSound = s;
                        GlobalConfig.save();
                    }
                    onSwitchToggled: e => {
                        GlobalConfig.services.uiSounds.warnings = e;
                        GlobalConfig.save();
                    }
                }
            }
        }
    }
}
