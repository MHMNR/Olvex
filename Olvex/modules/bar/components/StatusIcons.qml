
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Olvex.Config
import qs.components
import qs.components.controls as Controls
import qs.components.icons
import qs.components.misc
import qs.services
import qs.utils

StyledRect {
    id: root

    property var bar: null
    property bool showNotifIcon: !(Config.qspanel && Config.qspanel.panelMode === "separate")
    readonly property bool isHorizontal: Boolean(bar && bar.isHorizontal)
    property color colour: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3secondary
    readonly property real iconSize: 20
    readonly property alias items: iconColumn

    property Item activeHoveredItem: null
    property string activeTooltipText: ""
    property bool tooltipDelayElapsed: false

    Timer {
        id: tooltipDelayTimer
        interval: 500
        onTriggered: root.tooltipDelayElapsed = true
    }

    Timer {
        id: clearActiveHoverTimer
        interval: 180
        onTriggered: {
            root.activeHoveredItem = null;
            root.activeTooltipText = "";
            root.tooltipDelayElapsed = false;
        }
    }

    function setHoveredItem(item, text) {
        if (item) {
            clearActiveHoverTimer.stop();
            activeHoveredItem = item;
            activeTooltipText = text;
            if (!tooltipDelayElapsed && !tooltipDelayTimer.running)
                tooltipDelayTimer.start();
        } else {
            tooltipDelayTimer.stop();
            clearActiveHoverTimer.restart();
        }
    }

    readonly property var netSpeedConfig: GlobalConfig.bar?.netSpeed ?? null
    readonly property bool netSpeedEnabled: netSpeedConfig?.enabled ?? true
    readonly property bool netSpeedShowIcons: netSpeedConfig?.showIcons ?? true
    readonly property int netSpeedFontSize: netSpeedConfig?.fontSize ?? 10
    readonly property int netSpeedMaxDigits: netSpeedConfig?.maxDigits ?? 0
    readonly property bool showSpeed: root.netSpeedEnabled

    color: Colours.tileSurface
    radius: Tokens.rounding.full

    clip: true
    implicitWidth: isHorizontal ? (iconColumn.implicitWidth + Tokens.padding.normal * 2) : Tokens.sizes.bar.innerWidth
    implicitHeight: isHorizontal ? Tokens.sizes.bar.innerWidth : (iconColumn.implicitHeight + Tokens.spacing.small * 2)

    Ref {
        service: NetworkUsage
        active: root.showSpeed
    }

    GridLayout {
        id: iconColumn

        readonly property real spacing: Tokens.spacing.extraSmall
        columns: root.isHorizontal ? -1 : 1
        rows: root.isHorizontal ? 1 : -1
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        rowSpacing: Tokens.spacing.extraSmall
        columnSpacing: Tokens.spacing.extraSmall

        anchors.centerIn: parent
        width: root.isHorizontal ? implicitWidth : parent.width
        height: root.isHorizontal ? parent.height : implicitHeight

        // Notification indicator w/ unread badge (clicks bubble to StatusIcons -> opens combined qspanel)
        WrappedLoader {
            name: "notifications"
            active: root.showNotifIcon

            sourceComponent: Item {
                id: notifWrap
                readonly property int unreadCount: Notifs.notClosed.length
                readonly property string tooltipStr: Notifs.dnd
                    ? qsTr("Notifications: Do Not Disturb (%1)").arg(unreadCount)
                    : (unreadCount > 0 ? qsTr("Notifications: %1 unread").arg(unreadCount) : qsTr("No notifications"))

                implicitWidth: root.iconSize + 4
                implicitHeight: root.iconSize + 2

                onTooltipStrChanged: {
                    if (root.activeHoveredItem === notifWrap)
                        root.activeTooltipText = tooltipStr;
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    animate: true
                    text: Notifs.dnd ? "notifications_off" : (notifWrap.unreadCount > 0 ? "notifications_active" : "notifications")
                    fill: notifWrap.unreadCount > 0 && !Notifs.dnd ? 1 : 0
                    iconPointSize: 17
                    color: (notifWrap.unreadCount > 0 && !Notifs.dnd) ? Colours.palette.m3primary : root.colour

                    Behavior on color {
                        CAnim {
                            duration: Tokens.anim.durations.expressiveFastEffects
                        }
                    }
                }

                Rectangle {
                    visible: notifWrap.unreadCount > 0
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: -1
                    anchors.rightMargin: -2
                    height: 13
                    width: Math.max(13, notifBadgeText.implicitWidth + 5)
                    radius: height / 2
                    color: Notifs.dnd ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3primary
                    border.width: 0
                    border.color: "transparent"

                    StyledText {
                        id: notifBadgeText
                        anchors.centerIn: parent
                        text: notifWrap.unreadCount > 99 ? "99+" : String(notifWrap.unreadCount)
                        textPointSize: 7
                        font.family: Tokens.font.family.mono
                        font.weight: Font.Bold
                        color: Notifs.dnd ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3onPrimary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    onEntered: root.setHoveredItem(notifWrap, notifWrap.tooltipStr)
                    onExited: root.setHoveredItem(null, "")
                }
            }
        }

        // Recording status
        WrappedLoader {
            name: "recording"
            active: Recorder.running || Recorder.selecting

            sourceComponent: Item {
                implicitWidth: recIcon.implicitWidth
                implicitHeight: recIcon.implicitHeight

                MaterialIcon {
                    id: recIcon

                    anchors.centerIn: parent
                    text: Recorder.selecting ? "crop" : (Recorder.paused ? "pause_circle" : "fiber_manual_record")
                    color: Colours.palette.m3error

                    SequentialAnimation on opacity {
                        running: (Recorder.running && !Recorder.paused) || Recorder.selecting
                        loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 0.25; duration: 600; easing.type: Easing.InOutQuad }
                        NumberAnimation { from: 0.25; to: 1.0; duration: 600; easing.type: Easing.InOutQuad }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Recorder.stop()
                }
            }
        }

        // Lock keys status
        WrappedLoader {
            name: "lockstatus"
            active: Config.bar.status.showLockStatus
            visible: active && (Hypr.capsLock || Hypr.numLock)

            sourceComponent: GridLayout {
                columns: root.isHorizontal ? -1 : 1
                rows: root.isHorizontal ? 1 : -1
                flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
                rowSpacing: 0
                columnSpacing: 0

                Item {
                    Layout.alignment: Qt.AlignCenter
                    visible: implicitWidth > 0.5 && implicitHeight > 0.5
                    implicitWidth: root.isHorizontal ? (Hypr.capsLock ? capslockIcon.implicitWidth : 0) : capslockIcon.implicitWidth
                    implicitHeight: root.isHorizontal ? capslockIcon.implicitHeight : (Hypr.capsLock ? capslockIcon.implicitHeight : 0)

                    MaterialIcon {
                        id: capslockIcon

                        anchors.centerIn: parent

                        scale: Hypr.capsLock ? 1 : 0.5
                        opacity: Hypr.capsLock ? 1 : 0

                        text: "keyboard_capslock_badge"
                        color: root.colour

                        Behavior on opacity {
                            Anim {}
                        }

                        Behavior on scale {
                            Anim {}
                        }
                    }

                    Behavior on implicitWidth {
                        enabled: root.isHorizontal
                        Anim {}
                    }

                    Behavior on implicitHeight {
                        enabled: !root.isHorizontal
                        Anim {}
                    }
                }

                Item {
                    id: numlockWrap
                    Layout.alignment: Qt.AlignCenter
                    Layout.topMargin: !root.isHorizontal && Hypr.capsLock && Hypr.numLock ? iconColumn.spacing : 0
                    Layout.leftMargin: root.isHorizontal && Hypr.capsLock && Hypr.numLock ? iconColumn.spacing : 0
                    visible: implicitWidth > 0.5 && implicitHeight > 0.5

                    implicitWidth: root.isHorizontal ? (Hypr.numLock ? numlockIcon.implicitWidth : 0) : numlockIcon.implicitWidth
                    implicitHeight: root.isHorizontal ? numlockIcon.implicitHeight : (Hypr.numLock ? numlockIcon.implicitHeight : 0)
                    readonly property string tooltipStr: Hypr.numLock ? qsTr("Num Lock: On") : qsTr("Num Lock: Off")
                    onTooltipStrChanged: {
                        if (root.activeHoveredItem === numlockWrap)
                            root.activeTooltipText = tooltipStr;
                    }

                    MaterialIcon {
                        id: numlockIcon

                        anchors.centerIn: parent

                        scale: Hypr.numLock ? 1 : 0.5
                        opacity: Hypr.numLock ? 1 : 0

                        text: "looks_one"
                        color: root.colour

                        Behavior on opacity {
                            Anim {}
                        }

                        Behavior on scale {
                            Anim {}
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                        enabled: Hypr.numLock
                        onEntered: root.setHoveredItem(numlockWrap, numlockWrap.tooltipStr)
                        onExited: root.setHoveredItem(null, "")
                    }

                    Behavior on implicitWidth {
                        enabled: root.isHorizontal
                        Anim {}
                    }

                    Behavior on implicitHeight {
                        enabled: !root.isHorizontal
                        Anim {}
                    }
                }
            }
        }


        // Keyboard layout icon
        WrappedLoader {
            name: "kblayout"
            active: Config.bar.status.showKbLayout

            sourceComponent: StyledText {
                animate: true
                text: Hypr.kbLayout
                color: root.colour
                font.family: Tokens.font.family.mono
            }
        }

        // Unified Network icon (Ethernet Priority -> Wi-Fi -> Disconnected)
        WrappedLoader {
            name: "network"
            active: Config.bar.status.showNetwork && (Nmcli.hasWifiHw || Nmcli.hasEthernetHw)

            sourceComponent: Item {
                id: netWrap
                implicitWidth: root.iconSize
                implicitHeight: root.iconSize

                Loader {
                    anchors.centerIn: parent
                    active: true
                    sourceComponent: (Nmcli.hasEthernetHw && !!Nmcli.activeEthernet) ? ethIconComp : wifiIconComp
                }

                readonly property string tooltipStr: {
                    if (Nmcli.hasEthernetHw && Nmcli.activeEthernet && Nmcli.activeEthernet.connected) {
                        const name = Nmcli.activeEthernet.connection || qsTr("Ethernet");
                        const ip = Nmcli.currentIp;
                        return ip ? `${name}\n${ip}` : name;
                    }
                    if (Nmcli.wifiEnabled && Nmcli.active && Nmcli.active.ssid) {
                        const name = Nmcli.active.ssid;
                        const ip = Nmcli.currentIp;
                        return ip ? `${name}\n${ip}` : name;
                    }
                    return Nmcli.wifiEnabled ? qsTr("Wi-Fi: Disconnected") : qsTr("Wi-Fi: Disabled");
                }

                MouseArea {
                    id: netMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    onEntered: root.setHoveredItem(netWrap, netWrap.tooltipStr)
                    onExited: root.setHoveredItem(null, "")
                }

                Component {
                    id: ethIconComp
                    Item {
                        implicitWidth: root.iconSize
                        implicitHeight: root.iconSize
                        MaterialIcon {
                            anchors.centerIn: parent
                            animate: true
                            text: "settings_ethernet"
                            color: root.colour
                            iconPointSize: 16
                        }
                    }
                }

                Component {
                    id: wifiIconComp
                    WifiLottieIcon {
                        size: root.iconSize
                        wifiEnabled: Nmcli.wifiEnabled
                        connected: Boolean(Nmcli.active)
                        signalStrength: (Nmcli.active?.strength ?? 0) / 100.0
                        color: Nmcli.active ? root.colour : Qt.alpha(root.colour, 0.42)
                        disabledColor: Qt.alpha(root.colour, 0.42)
                    }
                }
            }
        }

        // Bluetooth section
        WrappedLoader {
            Layout.preferredWidth: root.isHorizontal ? implicitWidth : -1
            Layout.preferredHeight: root.isHorizontal ? -1 : implicitHeight

            name: "bluetooth"
            active: Config.bar.status.showBluetooth && (Bluetooth.defaultAdapter !== null)

            sourceComponent: GridLayout {
                id: btCol
                columns: root.isHorizontal ? -1 : 1
                rows: root.isHorizontal ? 1 : -1
                flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
                rowSpacing: Tokens.spacing.extraSmall
                columnSpacing: Tokens.spacing.extraSmall

                readonly property var connectedDevices: Bluetooth.devices.values.filter(d => d.state !== BluetoothDeviceState.Disconnected) // qmllint disable unresolved-type
                readonly property bool hasConnectedDevices: connectedDevices.length > 0

                // Bluetooth icon (shown when no devices connected)
                Item {
                    id: btWrap
                    Layout.alignment: Qt.AlignCenter
                    visible: !btCol.hasConnectedDevices
                    implicitWidth: root.iconSize
                    implicitHeight: root.iconSize

                    BluetoothLottieIcon {
                        anchors.centerIn: parent
                        size: root.iconSize
                        connected: (Bluetooth.defaultAdapter?.enabled ?? false) // qmllint disable unresolved-type
                        color: root.colour
                        disabledColor: Qt.alpha(root.colour, 0.42)
                    }

                    readonly property string tooltipStr: (Bluetooth.defaultAdapter?.enabled ?? false) ? qsTr("Bluetooth: On (No devices)") : qsTr("Bluetooth: Off") // qmllint disable unresolved-type

                    MouseArea {
                        id: btMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                        onEntered: root.setHoveredItem(btWrap, btWrap.tooltipStr)
                        onExited: root.setHoveredItem(null, "")
                    }
                }

                // Connected bluetooth devices (unified icon + battery ring)
                Repeater {
                    model: ScriptModel {
                        values: btCol.connectedDevices
                    }

                    Item {
                        id: devWrap
                        required property BluetoothDevice modelData
                        Layout.alignment: Qt.AlignCenter
                        implicitWidth: root.iconSize
                        implicitHeight: root.iconSize

                        BluetoothDeviceBatteryIcon {
                            anchors.centerIn: parent
                            device: devWrap.modelData
                            size: root.iconSize
                            color: Colours.light ? Colours.palette.m3primary : root.colour
                            trackColor: Qt.alpha(root.colour, 0.20)
                            lowBatteryColor: Colours.palette.m3error
                        }

                        readonly property string tooltipStr: {
                            const d = devWrap.modelData;
                            const name = d.name || qsTr("Bluetooth Device");
                            if (d.batteryAvailable && d.battery >= 0) {
                                return `${name} (${Math.round(d.battery * 100)}%)`;
                            }
                            return name;
                        }

                        MouseArea {
                            id: devMouseArea
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.NoButton
                            onEntered: root.setHoveredItem(devWrap, devWrap.tooltipStr)
                            onExited: root.setHoveredItem(null, "")
                        }
                    }
                }
            }

            Behavior on Layout.preferredWidth {
                enabled: root.isHorizontal
                Anim {}
            }

            Behavior on Layout.preferredHeight {
                enabled: !root.isHorizontal
                Anim {}
            }
        }

        // Battery icon
        WrappedLoader {
            name: "battery"
            active: Config.bar.status.showBattery && UPower.displayDevice.isLaptopBattery

            sourceComponent: Item {
                id: batWrap
                implicitWidth: root.iconSize
                implicitHeight: root.iconSize

                Loader {
                    anchors.centerIn: parent
                    active: true
                    sourceComponent: {
                        if (!UPower.displayDevice.isLaptopBattery)
                            return nonLaptopBattery;
                        return laptopBattery;
                    }

                    Component {
                        id: laptopBattery
                        BatteryLottieIcon {
                            size: root.iconSize
                            level: UPower.displayDevice.percentage
                            charging: [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(UPower.displayDevice.state)
                            color: !UPower.onBattery || UPower.displayDevice.percentage > 0.2 ? root.colour : Colours.palette.m3error
                        }
                    }

                    Component {
                        id: nonLaptopBattery
                        Item {
                            implicitWidth: root.iconSize
                            implicitHeight: root.iconSize
                            MaterialIcon {
                                anchors.centerIn: parent
                                animate: true
                                text: {
                                    if (PowerProfiles.profile === PowerProfile.PowerSaver)
                                        return "energy_savings_leaf";
                                    if (PowerProfiles.profile === PowerProfile.Performance)
                                        return "rocket_launch";
                                    return "balance";
                                }
                                color: root.colour
                                fill: 1
                                iconPointSize: 16
                            }
                        }
                    }
                }

                readonly property string tooltipStr: {
                    const dev = UPower.displayDevice;
                    const pct = Math.round((dev.percentage ?? 0) * 100);
                    if (!dev.isLaptopBattery)
                        return qsTr("Battery: %1%").arg(pct);

                    function formatSeconds(s) {
                        if (!s || s <= 0) return "";
                        const hr = Math.floor(s / 3600);
                        const min = Math.floor((s % 3600) / 60);
                        if (hr > 0) return `${hr}h ${min}m`;
                        return `${min}m`;
                    }

                    const isCharging = [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(dev.state);
                    if (isCharging) {
                        if (dev.state === UPowerDeviceState.FullyCharged || pct >= 100)
                            return qsTr("Battery: 100% (Fully charged)");
                        const timeFull = formatSeconds(dev.timeToFull);
                        return timeFull ? qsTr("Battery: %1% (Charging, %2 left)").arg(pct).arg(timeFull) : qsTr("Battery: %1% (Charging)").arg(pct);
                    } else {
                        const timeEmpty = formatSeconds(dev.timeToEmpty);
                        return timeEmpty ? qsTr("Battery: %1% (%2 remaining)").arg(pct).arg(timeEmpty) : qsTr("Battery: %1%").arg(pct);
                    }
                }

                MouseArea {
                    id: batMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    onEntered: root.setHoveredItem(batWrap, batWrap.tooltipStr)
                    onExited: root.setHoveredItem(null, "")
                }
            }
        }
    }

    // Single unified sliding tooltip for all Status Icons
    Controls.Tooltip {
        id: statusSlidingTooltip
        target: root.activeHoveredItem || root
        side: root.bar ? root.bar.tooltipSide : Controls.Tooltip.Right
        text: root.activeTooltipText
        tooltipVisible: root.tooltipDelayElapsed && root.activeHoveredItem !== null && root.activeTooltipText !== ""
    }

    component WrappedLoader: Loader {
        required property string name

        asynchronous: true
        Layout.alignment: Qt.AlignCenter
        visible: active
    }
}
