import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import M3Shapes
import Olvex.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.effects
import qs.components.icons
import qs.components.images
import qs.components.widgets
import qs.services
import qs.utils
import "cat"

Item {
    id: root

    anchors.fill: parent

    required property var lock
    required property var pam
    required property var screen

    readonly property string userName: Paths.home.split("/").pop() || "user"
    readonly property string displayUserName: userName.length > 0
        ? (userName.charAt(0).toUpperCase() + userName.slice(1))
        : userName
    readonly property bool hasActiveMedia: !!Players.active && Players.active.playbackStatus !== "Stopped"
    readonly property bool isPlaying: Players.active !== null && Players.activeIsPlaying
    readonly property bool unreadNotifs: !GlobalConfig.lock.hideNotifs && Notifs.notClosed.length > 0
    readonly property real elementOpacity: {
        const v = GlobalConfig.lock.minimalOpacity;
        if (v === undefined || v === null || Number.isNaN(v))
            return 1;
        return Math.max(0.05, Math.min(1, v));
    }
    readonly property bool blurActive: (GlobalConfig.appearance.transparency.blur !== false)
        && (GlobalConfig.lock.cardBlur !== false)
        && !!(root.lock && root.lock.blurredWallpaper)

    readonly property color barSurfaceColor: Qt.alpha(
        Colours.palette.m3surfaceContainerLow,
        root.blurActive ? Math.min(1.0, root.elementOpacity * 0.66) : root.elementOpacity
    )

    readonly property bool isTransitioning: entranceAnim.running || exitAnim.running
    property bool morphReady: false
    property bool canMorphClock: false
    property bool entranceStarted: false
    property real morphDx: 0
    property real morphDy: -20
    property real morphScale: 0.95
    property bool showNotifDrawer: false

    function executePower(cmd) {
        if (!cmd)
            return;
        if (typeof cmd === "string") {
            if (cmd.trim().length > 0)
                Quickshell.execDetached(["sh", "-c", cmd]);
            return;
        }
        if (cmd.length !== undefined && cmd.length > 0) {
            const args = [];
            for (let i = 0; i < cmd.length; i++)
                args.push(String(cmd[i]));
            Quickshell.execDetached(args);
        }
    }

    function prepareClockMorph() {
        const scr = root.screen ? root.screen.name : (root.lock && root.lock.screen ? root.lock.screen.name : "");
        const src = LockState.getDesktopClockRect(scr);
        if (src && src.visible && src.width > 0 && clockSlot.width > 0 && root.lock && root.lock.rootItem) {
            const dst = clockSlot.mapToItem(root.lock.rootItem, 0, 0);
            if (dst && Number.isFinite(dst.x) && Number.isFinite(dst.y)) {
                const s = (root.lock && root.lock.uiScale > 0) ? root.lock.uiScale : 1.0;
                const srcX = src.x / s;
                const srcY = src.y / s;
                const srcW = src.width / s;
                const srcH = src.height / s;
                const srcScale = src.scale / s;
                root.morphDx = (srcX + srcW / 2) - (dst.x + clockSlot.width / 2);
                root.morphDy = (srcY + srcH / 2) - (dst.y + clockSlot.height / 2);
                root.morphScale = (srcScale > 0 && lockClock.clockScale > 0)
                    ? Math.max(0.4, Math.min(2.2, srcScale / lockClock.clockScale))
                    : Math.max(0.4, Math.min(2.2, srcH / Math.max(1, clockSlot.height)));
                return true;
            }
        }
        root.morphDx = 0;
        root.morphDy = -20;
        root.morphScale = 0.95;
        return false;
    }

    function syncClockToDesktop() {
        if (root.entranceStarted || (root.lock && root.lock.unlocking))
            return;
        if (root.prepareClockMorph()) {
            lockClock.x = root.morphDx;
            lockClock.y = root.morphDy;
            lockClock.scale = root.morphScale;
            root.morphReady = true;
            root.canMorphClock = true;
            LockState.lockClockVisible = true;
        }
    }

    // ── Safe Frosted Glass Backdrop Plate ────────────────────────────────────
    component BlurPlate: StyledClippingRect {
        id: plate
        required property Item targetItem
        property real plateRadius: targetItem ? targetItem.radius : Tokens.rounding.large
        property real motionOffset: targetItem && targetItem.motionOffset !== undefined ? targetItem.motionOffset : 0
        readonly property bool blurActive: root.blurActive && plate.Window.window !== null

        anchors.fill: parent
        radius: plateRadius
        visible: blurActive
        color: "transparent"

        ShaderEffectSource {
            id: blurSrc
            anchors.fill: parent
            sourceItem: plate.blurActive ? root.lock.blurredWallpaper : null
            sourceRect: {
                if (!plate.blurActive || !root.lock || !root.lock.rootItem || !plate.targetItem)
                    return Qt.rect(0, 0, 0, 0);
                const _track = plate.motionOffset + plate.targetItem.x + plate.targetItem.y + plate.targetItem.width + plate.targetItem.height;
                const pt = plate.targetItem.mapToItem(root.lock.rootItem, 0, 0);
                if (!pt || pt.x === undefined || pt.y === undefined || Number.isNaN(pt.x) || Number.isNaN(pt.y))
                    return Qt.rect(0, 0, 0, 0);
                const s = (root.lock && root.lock.uiScale !== undefined) ? root.lock.uiScale : 1.0;
                return Qt.rect(
                    Math.max(0, pt.x * s),
                    Math.max(0, pt.y * s),
                    plate.targetItem.width * s,
                    plate.targetItem.height * s
                );
            }
            live: plate.blurActive
            smooth: true
            Component.onDestruction: blurSrc.sourceItem = null
        }
    }

    component CommandPowerPill: Item {
        id: pBtn
        required property string iconName
        required property string label
        required property var command
        property bool destructive: false

        implicitWidth: pHov.hovered ? pRow.implicitWidth + 22 : 36
        implicitHeight: 36

        Behavior on implicitWidth {
            NumberAnimation { duration: 400; easing.type: Easing.OutQuint }
        }

        StyledRect {
            anchors.fill: parent
            radius: 14
            border.width: 0
            border.color: "transparent"
            color: {
                if (pBtn.destructive && pHov.hovered)
                    return Colours.palette.m3errorContainer;
                if (pHov.hovered)
                    return Colours.palette.m3primary;
                return Qt.alpha(Colours.palette.m3onSurface, 0.08);
            }
            Behavior on color { CAnim {} }

            StateLayer {
                radius: 14
                color: (pBtn.destructive && pHov.hovered)
                    ? Colours.palette.m3onErrorContainer
                    : (pHov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface)
                onClicked: root.executePower(pBtn.command)
            }

            HoverHandler {
                id: pHov
                cursorShape: Qt.PointingHandCursor
            }

            Row {
                id: pRow
                anchors.centerIn: parent
                spacing: pHov.hovered ? 6 : 0

                Behavior on spacing {
                    NumberAnimation { duration: 350; easing.type: Easing.OutQuint }
                }

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pBtn.iconName
                    iconPointSize: 16
                    color: (pBtn.destructive && pHov.hovered)
                        ? Colours.palette.m3onErrorContainer
                        : (pHov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant)
                    Behavior on color { CAnim {} }
                }

                Item {
                    width: pHov.hovered ? pLabel.implicitWidth : 0
                    height: 36
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    Behavior on width {
                        NumberAnimation { duration: 350; easing.type: Easing.OutQuint }
                    }

                    StyledText {
                        id: pLabel
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: pBtn.label
                        textPointSize: Math.max(10, Tokens.font.size.small - 1)
                        font.weight: pHov.hovered ? Font.Bold : Font.DemiBold
                        color: (pBtn.destructive && pHov.hovered)
                            ? Colours.palette.m3onErrorContainer
                            : Colours.palette.m3onPrimary
                        opacity: pHov.hovered ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 220 } }
                    }
                }
            }
        }
    }

    // ── Focus & Keyboard Routing ─────────────────────────────────────────────
    focus: true
    Component.onCompleted: {
        forceActiveFocus();
        root.syncClockToDesktop();
        if (root.lock && root.lock.contentReady)
            Qt.callLater(root.startLockEntrance);
    }
    onActiveFocusChanged: {
        if (!activeFocus && root.lock && !root.lock.unlocking)
            forceActiveFocus();
    }

    Keys.onPressed: event => {
        if (root.lock && root.lock.unlocking)
            return;
        if (event.key === Qt.Key_Escape && (notifDrawer.visible || mediaOverlay.active)) {
            root.showNotifDrawer = false;
            mediaOverlay.close(cmdMiniMediaPill, commandBar);
            return;
        }
        if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return)
            inputField.placeholder.animate = false;
        root.pam.handleKey(event);
    }

    // ── Entrance & Unlock Transitions ────────────────────────────────────────
    function startLockEntrance() {
        if (!root.lock || !root.lock.contentReady || root.entranceStarted)
            return;
        root.canMorphClock = root.prepareClockMorph();
        if (root.canMorphClock) {
            lockClock.x = root.morphDx;
            lockClock.y = root.morphDy;
            lockClock.scale = root.morphScale;
            lockClock.opacity = 1.0;
            LockState.lockClockVisible = true;
        } else {
            lockClock.x = 0;
            lockClock.y = -20;
            lockClock.scale = 0.95;
            lockClock.opacity = 0.0;
            LockState.lockClockVisible = false;
        }
        root.morphReady = root.canMorphClock;
        root.entranceStarted = true;
        entranceAnim.start();
    }

    Connections {
        target: root.lock
        function onContentReadyChanged() {
            if (root.lock && root.lock.contentReady)
                Qt.callLater(root.startLockEntrance);
        }
        function onUnlockingChanged() {
            if (root.lock && root.lock.unlocking) {
                root.showNotifDrawer = false;
                mediaOverlay.close(cmdMiniMediaPill, commandBar);
                entranceAnim.stop();
                errorShakeAnim.stop();
                authShakeTrans.x = 0;
                root.canMorphClock = root.prepareClockMorph();
                exitAnim.start();
            } else if (root.lock && root.lock.locked) {
                exitAnim.stop();
                errorShakeAnim.stop();
                authShakeTrans.x = 0;
                root.morphReady = false;
                root.canMorphClock = false;
                root.entranceStarted = false;
                LockState.lockClockVisible = false;
                lockClock.x = 0;
                lockClock.y = 0;
                lockClock.scale = 1.0;
                lockClock.opacity = 1.0;
                topCtxTrans.y = 0;
                topContextPill.opacity = 1;
                cmdTrans.y = 0;
                commandBar.opacity = 1;
                commandBar.scale = 1;
            }
        }
    }

    ParallelAnimation {
        id: entranceAnim

        SequentialAnimation {
            PauseAnimation { duration: 40 }
            ParallelAnimation {
                NumberAnimation {
                    target: lockClock; property: "x"; to: 0; duration: 680
                    easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: lockClock; property: "y"; to: 0; duration: 680
                    easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: lockClock; property: "scale"; to: 1.0; duration: 680
                    easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: lockClock; property: "opacity"; to: 1.0; duration: 260
                    easing.type: Easing.OutCubic
                }
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 60 }
            ParallelAnimation {
                NumberAnimation {
                    target: topCtxTrans; property: "y"; from: -24; to: 0
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: topContextPill; property: "opacity"; from: 0; to: 1
                    duration: 280
                    easing: Tokens.anim.emphasizedDecel
                }
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 75 }
            ParallelAnimation {
                NumberAnimation {
                    target: cmdTrans; property: "y"; from: 32; to: 0
                    duration: 500
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: commandBar; property: "scale"; from: 0.92; to: 1.0
                    duration: 500
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: commandBar; property: "opacity"; from: 0; to: 1
                    duration: 320
                    easing: Tokens.anim.emphasizedDecel
                }
            }
        }
    }

    ParallelAnimation {
        id: exitAnim

        ParallelAnimation {
            NumberAnimation {
                target: lockClock; property: "x"; to: root.morphDx; duration: 300
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: lockClock; property: "y"; to: root.morphDy; duration: 300
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: lockClock; property: "scale"; to: root.morphScale; duration: 300
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: lockClock; property: "opacity"; to: root.canMorphClock ? 1.0 : 0.0; duration: 220
                easing.type: Easing.OutCubic
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: topCtxTrans; property: "y"; to: -24
                duration: 240
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: topContextPill; property: "opacity"; to: 0
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: cmdTrans; property: "y"; to: 36
                duration: 280
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: commandBar; property: "scale"; to: 0.94
                duration: 280
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: commandBar; property: "opacity"; to: 0
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
    }

    // Dismissal area when notification drawer or media card is open
    MouseArea {
        anchors.fill: parent
        z: 10
        enabled: root.showNotifDrawer || mediaOverlay.active
        onClicked: {
            root.showNotifDrawer = false;
            mediaOverlay.close(cmdMiniMediaPill, commandBar);
        }
    }

    // ── Top-Left Standalone SharedClock ──────────────────────────────────────
    Item {
        id: clockSlot
        z: 15
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: Tokens.padding.large * 2
        anchors.leftMargin: Tokens.padding.large * 2
        implicitWidth: lockClock.implicitWidth
        implicitHeight: lockClock.implicitHeight
        onXChanged: root.syncClockToDesktop()
        onYChanged: root.syncClockToDesktop()
        onWidthChanged: root.syncClockToDesktop()
        onHeightChanged: root.syncClockToDesktop()

        SharedClock {
            id: lockClock
            x: 0
            y: 0
            transformOrigin: Item.Center
            opacity: root.morphReady ? 1 : 0
            syncFromLockState: true
            lockScreenName: root.screen ? root.screen.name : (root.lock && root.lock.screen ? root.lock.screen.name : "")
            wallpaper: (root.lock && root.lock.wallpaperItem) ? root.lock.wallpaperItem : null
            parentUiScale: (root.lock && root.lock.uiScale !== undefined) ? root.lock.uiScale : 1.0
            readonly property point _wpPos: {
                const _dep = x + y + width + height + scale + clockSlot.x + clockSlot.y + root.x + root.y;
                return (wallpaper && width > 0 && height > 0)
                    ? mapToItem(wallpaper, width * (1 - scale) / 2, height * (1 - scale) / 2)
                    : Qt.point(0, 0);
            }
            absX: _wpPos.x
            absY: _wpPos.y
            blurEnabled: Boolean(Config.background && Config.background.desktopClock && Config.background.desktopClock.background && Config.background.desktopClock.background.blur) && !GameMode.enabled
            clockScale: (Config.background && Config.background.desktopClock && Config.background.desktopClock.scale !== undefined)
                ? Config.background.desktopClock.scale
                : 1.0
            dateDetailFormat: "d MMMM yyyy"
            shadowEnabled: true
            shadowOpacity: 0.35
            shadowBlur: 0.6
        }
    }

    // ── Top-Right Quiet Ambient Weather & System Status Pill ──────────────────
    Item {
        id: topContextPill
        z: 15
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Tokens.padding.large * 2
        anchors.rightMargin: Tokens.padding.large * 2
        implicitWidth: topContextRow.implicitWidth + 24
        implicitHeight: 36
        width: implicitWidth
        height: implicitHeight
        property real radius: 18
        property real motionOffset: topCtxTrans.y
        opacity: 0
        transform: Translate { id: topCtxTrans; y: -24 }

        BlurPlate {
            targetItem: topContextPill
            plateRadius: topContextPill.radius
        }

        Rectangle {
            anchors.fill: parent
            radius: topContextPill.radius
            border.width: 0
            border.color: "transparent"
            color: root.barSurfaceColor
            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
        }

        Row {
            id: topContextRow
            anchors.centerIn: parent
            spacing: 10

            // Weather snippet
            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: Weather.hasData
                spacing: 5

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.icon
                    iconPointSize: 15
                    color: Colours.palette.m3primary
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.temp
                    color: Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.small
                    font.weight: Font.Medium
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: Weather.hasData
                width: 4
                height: 4
                radius: 2
                border.width: 0
                border.color: "transparent"
                color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.45)
            }

            // Bluetooth
            Item {
                anchors.verticalCenter: parent.verticalCenter
                visible: Bluetooth.defaultAdapter !== null
                width: visible ? cmdBtRow.implicitWidth : 0
                height: 18

                Row {
                    id: cmdBtRow
                    anchors.centerIn: parent
                    spacing: 2
                    readonly property var connectedDevices: Bluetooth.devices.values.filter(d => d.state !== BluetoothDeviceState.Disconnected) // qmllint disable unresolved-type

                    BluetoothLottieIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: cmdBtRow.connectedDevices.length === 0
                        size: 17
                        connected: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                        color: Colours.palette.m3onSurfaceVariant
                        disabledColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                    }

                    Repeater {
                        model: ScriptModel {
                            values: cmdBtRow.connectedDevices
                        }
                        BluetoothDeviceBatteryIcon {
                            required property BluetoothDevice modelData
                            anchors.verticalCenter: parent.verticalCenter
                            device: modelData
                            size: 17
                            color: Colours.palette.m3primary
                            trackColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.25)
                            lowBatteryColor: Colours.palette.m3error
                        }
                    }
                }
            }

            // Network
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18

                MaterialIcon {
                    anchors.centerIn: parent
                    visible: Network.ethernetConnected
                    animate: true
                    text: "settings_ethernet"
                    iconPointSize: 15
                    color: Colours.palette.m3primary
                }

                WifiLottieIcon {
                    anchors.centerIn: parent
                    visible: !Network.ethernetConnected
                    size: 18
                    wifiEnabled: Nmcli.wifiEnabled
                    connected: Boolean(Nmcli.active)
                    signalStrength: (Nmcli.active?.strength ?? 0) / 100.0
                    color: Nmcli.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    disabledColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                }
            }

            // Battery
            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: UPower.displayDevice.isLaptopBattery
                spacing: 4

                readonly property real pct: UPower.displayDevice.percentage
                readonly property bool charging: [
                    UPowerDeviceState.Charging,
                    UPowerDeviceState.FullyCharged,
                    UPowerDeviceState.PendingCharge
                ].includes(UPower.displayDevice.state)

                BatteryLottieIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 18
                    level: parent.pct
                    charging: parent.charging
                    color: (!UPower.onBattery || parent.pct > 0.2)
                        ? Colours.palette.m3onSurfaceVariant
                        : Colours.palette.m3error
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${Math.round(parent.pct * 100)}%`
                    textPointSize: Math.max(10, Tokens.font.size.small - 1)
                    font.family: Tokens.font.family.mono
                    font.weight: Font.Medium
                    color: Colours.palette.m3onSurface
                }
            }
        }
    }

    // ── Centerpiece: Raycast × M3 Expressive Spotlight Command Palette ──────
    Item {
        id: commandBar
        z: 20
        anchors.centerIn: parent
        width: Math.min(608, parent.width - Tokens.padding.large * 2)
        implicitHeight: cmdCol.implicitHeight + 32
        height: implicitHeight
        property real radius: 28
        property real motionOffset: cmdTrans.y + authShakeTrans.x
        opacity: 0
        transform: [
            Translate { id: cmdTrans; y: 28 },
            Translate { id: authShakeTrans; x: 0 }
        ]

        BlurPlate {
            targetItem: commandBar
            plateRadius: commandBar.radius
        }

        Rectangle {
            anchors.fill: parent
            radius: commandBar.radius
            border.width: 0
            border.color: "transparent"
            color: root.barSurfaceColor
            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
        }

        ColumnLayout {
            id: cmdCol
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Row 1: Identity & Live PAM Status Header
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                spacing: 10

                // Left Identity (Cookie9Sided avatar + user + OS)
                RowLayout {
                    spacing: 10

                    Item {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28

                        MaterialShape {
                            anchors.fill: parent
                            z: 0
                            implicitSize: 28
                            shape: MaterialShape.Cookie9Sided
                            color: Colours.palette.m3primaryContainer
                            antialiasing: true
                            smooth: true
                            textureSize: Qt.size(144, 144)
                        }

                        Item {
                            id: avatarMaskWrap
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true

                            MaterialShape {
                                implicitSize: 28
                                shape: MaterialShape.Cookie9Sided
                                color: "white"
                                antialiasing: true
                                smooth: true
                                textureSize: Qt.size(144, 144)
                            }
                        }

                        Item {
                            anchors.fill: parent
                            visible: cmdAvatar.status !== Image.Ready
                            z: 1
                            layer.enabled: visible && avatarMaskWrap.Window.window !== null
                            layer.effect: Mask { maskSource: avatarMaskWrap }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "person"
                                iconPointSize: 15
                                color: Colours.palette.m3onPrimaryContainer
                            }
                        }

                        CachingImage {
                            id: cmdAvatar
                            anchors.fill: parent
                            z: 1
                            path: `${Paths.home}/.face`
                            sourceSize: Qt.size(56, 56)
                            layer.enabled: visible && avatarMaskWrap.Window.window !== null
                            layer.effect: Mask { maskSource: avatarMaskWrap }
                        }
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        text: root.displayUserName
                        color: Colours.palette.m3onSurface
                        textPointSize: Tokens.font.size.normal
                        font.weight: Font.DemiBold
                    }
                }

                Item { Layout.fillWidth: true }

                // Right Live Auth / Error Status Badge
                StyledRect {
                    id: authStatusPill
                    readonly property bool isError: {
                        const p = root.pam;
                        return p.state === "error" || p.state === "fail"
                            || p.fprintState === "error" || p.fprintState === "fail";
                    }

                    Layout.preferredHeight: 28
                    Layout.preferredWidth: Math.min(260, statusBadgeTxt.implicitWidth + 20)
                    radius: 14
                    border.width: 0
                    border.color: "transparent"
                    color: isError
                        ? Colours.palette.m3errorContainer
                        : (root.pam.isVerifying
                            ? Colours.palette.m3tertiaryContainer
                            : Qt.alpha(Colours.palette.m3onSurface, 0.08))

                    Behavior on color { CAnim {} }

                    StyledText {
                        id: statusBadgeTxt
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 240)
                        text: {
                            const p = root.pam;
                            if (p.fprintState === "error")
                                return qsTr("FP Error: %1").arg(p.fprint.message);
                            if (p.state === "error")
                                return qsTr("Error: %1").arg(p.passwd.message);
                            if (p.lockMessage)
                                return p.lockMessage;
                            if (p.state === "fail")
                                return p.fprint.available ? qsTr("Wrong password · Try FP") : qsTr("Incorrect password");
                            if (p.fprintState === "fail")
                                return qsTr("Fingerprint failed");
                            if (p.isVerifying)
                                return qsTr("Verifying...");
                            return p.fprint.available ? qsTr("Touch sensor or type") : qsTr("Locked");
                        }
                        color: authStatusPill.isError
                            ? Colours.palette.m3onErrorContainer
                            : (root.pam.isVerifying
                                ? Colours.palette.m3onTertiaryContainer
                                : Colours.palette.m3onSurfaceVariant)
                        textPointSize: Tokens.font.size.smaller
                        font.weight: authStatusPill.isError ? Font.DemiBold : Font.Medium
                        elide: Text.ElideRight
                        Behavior on color { CAnim {} }
                    }
                }
            }

            // Row 2: Prominent 58px Command Input (r=20 -> 6px pad -> r=14 inner controls)
            StyledRect {
                id: cmdInputRow
                Layout.fillWidth: true
                implicitHeight: 58
                radius: 20
                border.width: 0
                border.color: "transparent"
                color: passInputHover.hovered
                    ? Qt.alpha(Colours.palette.m3surfaceContainerLowest, root.blurActive ? 0.84 : 0.96)
                    : Qt.alpha(Colours.palette.m3surfaceContainerLowest, root.blurActive ? 0.72 : 0.90)
                Behavior on color { CAnim {} }

                HoverHandler {
                    id: passInputHover
                    cursorShape: Qt.IBeamCursor
                }

                TapHandler {
                    onTapped: root.forceActiveFocus()
                    cursorShape: Qt.IBeamCursor
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 10

                    // Leading 42x42 M3 Expressive Shape Prompt Badge
                    Item {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 42

                        MaterialShape {
                            anchors.fill: parent
                            shape: authStatusPill.isError
                                ? MaterialShape.SoftBurst
                                : (root.pam.fprint.active ? MaterialShape.Clover4Leaf : MaterialShape.Cookie7Sided)
                            color: authStatusPill.isError
                                ? Colours.palette.m3errorContainer
                                : Colours.palette.m3secondaryContainer
                            antialiasing: true
                            smooth: true
                            textureSize: Qt.size(144, 144)
                            animationDuration: Tokens.anim.durations.expressiveFastSpatial
                            animationEasing: Tokens.anim.expressiveFastSpatial

                            Behavior on color { CAnim {} }
                        }

                        StateLayer {
                            radius: 21
                            interactive: root.pam.fprint.available
                            color: authStatusPill.isError
                                ? Colours.palette.m3onErrorContainer
                                : Colours.palette.m3onSecondaryContainer
                            onClicked: {
                                if (root.pam.fprint.available)
                                    root.pam.fprint.checkAvail();
                            }
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            animate: true
                            iconPointSize: 18
                            text: {
                                if (authStatusPill.isError)
                                    return "error";
                                if (root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries)
                                    return "fingerprint_off";
                                if (root.pam.fprint.active || root.pam.fprint.available)
                                    return "fingerprint";
                                return "lock";
                            }
                            color: authStatusPill.isError
                                ? Colours.palette.m3onErrorContainer
                                : Colours.palette.m3onSecondaryContainer
                            opacity: root.pam.isVerifying ? 0 : 1
                            Behavior on opacity { Anim {} }
                        }

                        LoadingIndicator {
                            anchors.centerIn: parent
                            implicitSize: 18
                            color: Colours.palette.m3onSecondaryContainer
                            animated: root.pam.isVerifying
                            opacity: root.pam.isVerifying ? 1 : 0
                            Behavior on opacity { Anim {} }
                        }
                    }

                    // M3 Expressive Password Dots Input
                    InputField {
                        id: inputField
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        pam: root.pam
                    }

                    // Trailing Expressive Unlock Button (44px tall, r=14 concentric with 20 - 6 = 14)
                    StyledRect {
                        Layout.preferredHeight: 44
                        Layout.preferredWidth: unlockRow.implicitWidth + 28
                        radius: 14
                        border.width: 0
                        border.color: "transparent"
                        color: root.pam.buffer ? Colours.palette.m3primary : Colours.palette.m3primaryContainer
                        scale: root.pam.buffer ? 1.03 : 1.0
                        Behavior on color { CAnim {} }
                        Behavior on scale {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveFastSpatial
                                easing: Tokens.anim.expressiveFastSpatial
                            }
                        }

                        StateLayer {
                            radius: 14
                            color: root.pam.buffer ? Colours.palette.m3onPrimary : Colours.palette.m3onPrimaryContainer
                            onClicked: root.pam.submit()
                        }

                        Row {
                            id: unlockRow
                            anchors.centerIn: parent
                            spacing: 6

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr("Unlock")
                                textPointSize: Tokens.font.size.small
                                font.weight: Font.DemiBold
                                color: root.pam.buffer ? Colours.palette.m3onPrimary : Colours.palette.m3onPrimaryContainer
                            }

                            MaterialIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "arrow_forward"
                                iconPointSize: 16
                                color: root.pam.buffer ? Colours.palette.m3onPrimary : Colours.palette.m3onPrimaryContainer
                            }
                        }
                    }
                }
            }

            // Row 3: Optional Expandable Notifications Drawer
            StyledClippingRect {
                id: notifDrawer
                Layout.fillWidth: true
                Layout.preferredHeight: root.showNotifDrawer
                    ? (Notifs.notClosed.length > 0 && !GlobalConfig.lock.hideNotifs ? Math.min(220, Notifs.notClosed.length * 70 + 16) : 56)
                    : 0
                visible: Layout.preferredHeight > 2
                radius: 16
                color: Colours.palette.m3surfaceContainer

                Behavior on Layout.preferredHeight {
                    NumberAnimation { duration: Tokens.anim.durations.expressiveDefaultSpatial; easing: Tokens.anim.expressiveDefaultSpatial }
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: GlobalConfig.lock.hideNotifs || Notifs.notClosed.length === 0
                    text: GlobalConfig.lock.hideNotifs ? qsTr("Notifications hidden while locked") : qsTr("No notifications")
                    color: Colours.palette.m3onSurfaceVariant
                    textPointSize: Tokens.font.size.small
                }

                StyledListView {
                    anchors.fill: parent
                    anchors.margins: 8
                    visible: !GlobalConfig.lock.hideNotifs && Notifs.notClosed.length > 0
                    spacing: Tokens.spacing.small
                    clip: true
                    model: ScriptModel {
                        values: {
                            const list = Notifs.notClosed.map(n => [n.appName, null]);
                            return [...new Map(list).keys()];
                        }
                    }
                    delegate: NotifGroup {
                        width: ListView.view.width
                    }
                }
            }

            // Row 4: Spacious Command Action Footer (4 Power Pills + Media Morph Pill + Notifs Chip)
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                spacing: 10

                // Left: 4 Power Pills
                Row {
                    spacing: 6

                    CommandPowerPill {
                        iconName: Config.powermenu.icons.suspend || "bedtime"
                        label: qsTr("Sleep")
                        command: Config.powermenu.commands.suspend || ["systemctl", "suspend"]
                    }
                    CommandPowerPill {
                        iconName: Config.powermenu.icons.reboot || "restart_alt"
                        label: qsTr("Reboot")
                        command: Config.powermenu.commands.reboot || ["systemctl", "reboot"]
                    }
                    CommandPowerPill {
                        iconName: Config.powermenu.icons.logout || "logout"
                        label: qsTr("Logout")
                        command: Config.powermenu.commands.logout || ["hyprctl", "dispatch", "exit"]
                    }
                    CommandPowerPill {
                        iconName: Config.powermenu.icons.shutdown || "power_settings_new"
                        label: qsTr("Power")
                        command: Config.powermenu.commands.shutdown || ["systemctl", "poweroff"]
                        destructive: true
                    }
                }

                // Center: Olvex Media Pill (or subtle CatScene peek)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36

                    StyledClippingRect {
                        anchors.centerIn: parent
                        visible: !root.hasActiveMedia
                        width: Math.min(220, Math.max(80, parent.width - 4))
                        height: 36
                        radius: 18
                        color: Qt.alpha(Colours.palette.m3surfaceContainerHigh, root.blurActive ? 0.55 : 0.80)

                        Loader {
                            anchors.fill: parent
                            active: !root.hasActiveMedia
                            sourceComponent: Component {
                                CatScene {
                                    lock: root.lock
                                    layout: "peek"
                                    running: !root.lock || (root.lock.contentReady && !root.lock.unlocking)
                                }
                            }
                        }
                    }

                    // Active Media Pill (morphs via DockMediaMorphOverlay)
                    StyledClippingRect {
                        id: cmdMiniMediaPill
                        anchors.centerIn: parent
                        visible: root.hasActiveMedia
                        width: Math.min(264, Math.max(160, parent.width - 4))
                        height: 36
                        radius: 18
                        color: root.barSurfaceColor
                        border.width: 0
                        opacity: mediaOverlay.morphProgress > 0.001 ? 0 : 1

                        Behavior on color { CAnim {} }

                        ShaderEffect {
                            anchors.fill: parent
                            z: 0
                            visible: root.hasActiveMedia
                            property color uAccentColor: Players.musicVisualizerAccent
                            property vector2d uLightPos: Qt.vector2d(18, 18)
                            property vector2d uSize: Qt.vector2d(cmdMiniMediaPill.width, cmdMiniMediaPill.height)
                            property real uRadius: cmdMiniMediaPill.radius
                            fragmentShader: Quickshell.shellPath("assets/shaders/music_pill_glow.frag.qsb")
                        }

                        Loader {
                            anchors.fill: parent
                            z: 1
                            active: root.hasActiveMedia && mediaOverlay.morphProgress <= 0.001
                            opacity: 0.65
                            sourceComponent: Component {
                                NeonWaveVisualizer {
                                    anchors.fill: parent
                                    accentColor: Players.musicVisualizerAccent
                                    numBands: 18
                                    maxHeightRatio: 0.65
                                    topFadeRatio: 0.15
                                    valueMultiplier: 1.25
                                    active: root.hasActiveMedia && (!root.lock || (root.lock.contentReady && !root.lock.unlocking))
                                    frameInterval: 33
                                    externallyDriven: false
                                }
                            }
                        }

                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        StateLayer {
                            z: 2
                            radius: 18
                            color: Players.musicOnSurfaceColor
                            onClicked: mediaOverlay.toggle(cmdMiniMediaPill, commandBar)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            z: 3
                            spacing: 6

                            StyledClippingRect {
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                radius: 12
                                color: Qt.alpha(Players.musicOnSurfaceColor, 0.12)

                                Image {
                                    id: cmdArt
                                    anchors.fill: parent
                                    source: root.hasActiveMedia ? Players.getArtUrl(Players.active) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    sourceSize: Qt.size(48, 48)
                                    opacity: status === Image.Ready && source !== "" ? 1 : 0
                                }

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    visible: cmdArt.status !== Image.Ready
                                    text: "music_note"
                                    iconPointSize: 13
                                    color: Players.musicOnSurfaceColor
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: Players.active ? (Players.active.trackTitle || qsTr("Playing")) : ""
                                color: Players.musicOnSurfaceColor
                                textPointSize: Tokens.font.size.small - 1
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Row {
                                spacing: 2

                                MorphControlButton {
                                    width: 24
                                    height: 24
                                    elevated: false
                                    iconSize: 13
                                    iconName: "skip_previous"
                                    balancedSkipIcon: true
                                    secondaryShape: MaterialShape.Circle
                                    secondaryProgress: 1
                                    onClicked: Players.previous()
                                }

                                MorphControlButton {
                                    width: 24
                                    height: 24
                                    emphasized: true
                                    elevated: false
                                    iconSize: 13
                                    iconName: root.isPlaying ? "pause" : "play_arrow"
                                    onClicked: Players.togglePlaying()
                                }

                                MorphControlButton {
                                    width: 24
                                    height: 24
                                    elevated: false
                                    iconSize: 13
                                    iconName: "skip_next"
                                    balancedSkipIcon: true
                                    secondaryShape: MaterialShape.Circle
                                    secondaryProgress: 1
                                    onClicked: Players.next()
                                }
                            }
                        }
                    }
                }

                // Right: Notifications Toggle Chip (36px tall, r=14)
                StyledRect {
                    Layout.preferredHeight: 36
                    Layout.preferredWidth: root.unreadNotifs ? (notifChipRow.implicitWidth + 20) : 36
                    radius: 14
                    border.width: 0
                    border.color: "transparent"
                    color: root.showNotifDrawer
                        ? Colours.palette.m3primaryContainer
                        : Qt.alpha(Colours.palette.m3onSurface, 0.08)
                    Behavior on color { CAnim {} }

                    StateLayer {
                        radius: 14
                        color: root.showNotifDrawer ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                        onClicked: root.showNotifDrawer = !root.showNotifDrawer
                    }

                    Row {
                        id: notifChipRow
                        anchors.centerIn: parent
                        spacing: root.unreadNotifs ? 5 : 0

                        BellLottieIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 17
                            muted: Notifs.dnd
                            color: root.showNotifDrawer
                                ? Colours.palette.m3onPrimaryContainer
                                : (root.unreadNotifs && !Notifs.dnd
                                    ? Colours.palette.m3primary
                                    : Colours.palette.m3onSurfaceVariant)
                            activeMutedColor: Colours.palette.m3error
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.unreadNotifs
                            text: `${Notifs.notClosed.length}`
                            textPointSize: Tokens.font.size.smaller
                            font.family: Tokens.font.family.mono
                            font.weight: Font.DemiBold
                            color: root.showNotifDrawer
                                ? Colours.palette.m3onPrimaryContainer
                                : Colours.palette.m3primary
                        }
                    }
                }
            }
        }

        Connections {
            target: root.pam
            function onFlashMsg() {
                errorShakeAnim.restart();
            }
        }

        SequentialAnimation {
            id: errorShakeAnim
            NumberAnimation { target: authShakeTrans; property: "x"; to: -10; duration: 45; easing.type: Easing.OutCubic }
            NumberAnimation { target: authShakeTrans; property: "x"; to: 10; duration: 55; easing.type: Easing.InOutCubic }
            NumberAnimation { target: authShakeTrans; property: "x"; to: -6; duration: 50; easing.type: Easing.InOutCubic }
            NumberAnimation { target: authShakeTrans; property: "x"; to: 6; duration: 45; easing.type: Easing.InOutCubic }
            NumberAnimation { target: authShakeTrans; property: "x"; to: 0; duration: 45; easing.type: Easing.OutCubic }
        }
    }

    // ── Detached M3 Shared-Element Media Morph Overlay ─────────────────────────
    DockMediaMorphOverlay {
        id: mediaOverlay
        z: 25
        expandBelow: true
        lock: root.lock
        elementOpacity: root.elementOpacity
        blurActive: root.blurActive
        sourceColor: root.barSurfaceColor
        targetColor: root.barSurfaceColor
    }
}
