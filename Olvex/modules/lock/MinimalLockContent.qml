import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import M3Shapes
import Olvex.Components
import Olvex.Config
import Olvex.Services
import qs.components
import qs.components.controls
import qs.components.effects
import qs.components.icons
import qs.components.images
import qs.components.widgets
import qs.services
import qs.utils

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

    readonly property real elementOpacity: {
        const v = GlobalConfig.lock.minimalOpacity;
        if (v === undefined || v === null || Number.isNaN(v))
            return 1;
        return Math.max(0.05, Math.min(1, v));
    }
    readonly property bool blurActive: (GlobalConfig.appearance.transparency.blur !== false)
        && (GlobalConfig.lock.cardBlur !== false)
        && !!(root.lock && root.lock.blurredWallpaper)

    readonly property color pillSurfaceColor: Qt.alpha(
        Colours.palette.m3surfaceContainerHigh,
        root.blurActive ? Math.min(1.0, root.elementOpacity * 0.68) : root.elementOpacity
    )

    readonly property int vOffset: 84
    readonly property int authOffset: 44
    readonly property bool isTransitioning: entranceAnim.running || exitAnim.running
    property bool morphReady: false
    property bool canMorphClock: false
    property bool entranceStarted: false
    property real morphDx: 0
    property real morphDy: -20
    property real morphScale: 0.95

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
                root.morphScale = (srcScale > 0 && minimalClock.clockScale > 0)
                    ? Math.max(0.4, Math.min(2.2, srcScale / minimalClock.clockScale))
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
            minimalClock.x = root.morphDx;
            minimalClock.y = root.morphDy;
            minimalClock.scale = root.morphScale;
            root.morphReady = true;
            root.canMorphClock = true;
            LockState.lockClockVisible = true;
        }
    }

    // ── Safe Frosted Glass Backdrop Plate ────────────────────────────────────
    component MinimalBlurPlate: StyledClippingRect {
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
        if (event.key === Qt.Key_Escape && (statusPill.expanded || mediaPill.expanded)) {
            statusPill.expanded = false;
            mediaPill.expanded = false;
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
            minimalClock.x = root.morphDx;
            minimalClock.y = root.morphDy;
            minimalClock.scale = root.morphScale;
            minimalClock.opacity = 1.0;
            LockState.lockClockVisible = true;
        } else {
            minimalClock.x = 0;
            minimalClock.y = -20;
            minimalClock.scale = 0.95;
            minimalClock.opacity = 0.0;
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
                statusPill.expanded = false;
                mediaPill.expanded = false;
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
                minimalClock.x = 0;
                minimalClock.y = 0;
                minimalClock.scale = 1.0;
                minimalClock.opacity = 1.0;
                topBarTrans.y = 0;
                clockMetaTrans.y = 0;
                weatherGlance.opacity = 1;
                authTrans.y = 0;
                bottomBarTrans.y = 0;
                authStack.opacity = 1;
            }
        }
    }

    ParallelAnimation {
        id: entranceAnim

        NumberAnimation {
            target: topBarTrans
            property: "y"
            from: -root.vOffset
            to: 0
            duration: Tokens.anim.durations.expressiveDefaultSpatial
            easing: Tokens.anim.expressiveDefaultSpatial
        }

        // Clock hero-morphs from desktop clock rect
        SequentialAnimation {
            PauseAnimation { duration: 40 }
            ParallelAnimation {
                NumberAnimation {
                    target: minimalClock
                    property: "x"
                    to: 0
                    duration: 680
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: minimalClock
                    property: "y"
                    to: 0
                    duration: 680
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: minimalClock
                    property: "scale"
                    to: 1.0
                    duration: 680
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: minimalClock
                    property: "opacity"
                    to: 1.0
                    duration: 260
                    easing.type: Easing.OutCubic
                }
            }
        }

        // Weather glance chip settles below clock
        SequentialAnimation {
            PauseAnimation { duration: 110 }
            ParallelAnimation {
                NumberAnimation {
                    target: clockMetaTrans
                    property: "y"
                    from: -12
                    to: 0
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: weatherGlance
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Tokens.anim.durations.normal
                    easing: Tokens.anim.standardDecel
                }
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 90 }
            ParallelAnimation {
                NumberAnimation {
                    target: authTrans
                    property: "y"
                    from: root.authOffset
                    to: 0
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: authStack
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Tokens.anim.durations.normal
                    easing: Tokens.anim.standardDecel
                }
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 120 }
            NumberAnimation {
                target: bottomBarTrans
                property: "y"
                from: root.vOffset
                to: 0
                duration: Tokens.anim.durations.expressiveDefaultSpatial
                easing: Tokens.anim.expressiveDefaultSpatial
            }
        }
    }

    ParallelAnimation {
        id: exitAnim

        NumberAnimation {
            target: topBarTrans
            property: "y"
            to: -root.vOffset
            duration: 280
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
        }

        // Clock reverse-morphs back to desktop clock
        ParallelAnimation {
            NumberAnimation {
                target: minimalClock
                property: "x"
                to: root.morphDx
                duration: 300
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: minimalClock
                property: "y"
                to: root.morphDy
                duration: 300
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: minimalClock
                property: "scale"
                to: root.morphScale
                duration: 300
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: minimalClock
                property: "opacity"
                to: root.canMorphClock ? 1.0 : 0.0
                duration: 220
                easing.type: Easing.OutCubic
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: clockMetaTrans
                property: "y"
                to: -12
                duration: 220
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: weatherGlance
                property: "opacity"
                to: 0
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: authTrans
                property: "y"
                to: root.authOffset
                duration: 280
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: authStack
                property: "opacity"
                to: 0
                duration: 210
                easing.type: Easing.OutCubic
            }
        }

        NumberAnimation {
            target: bottomBarTrans
            property: "y"
            to: root.vOffset
            duration: 280
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
        }
    }

    // ── Dismissal Layer (collapses expanded pills on background tap) ─────────
    MouseArea {
        anchors.fill: parent
        z: 10
        enabled: statusPill.expanded || mediaPill.expanded
        onClicked: {
            statusPill.expanded = false;
            mediaPill.expanded = false;
        }
    }

    // ── Top-Right Whisper-Quiet Status & Notification Pill ──────────────────
    Item {
        id: topBar
        z: 20

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Tokens.padding.large
        }
        height: 36
        transform: Translate { id: topBarTrans; y: -root.vOffset }

        Item {
            id: statusPill
            anchors.top: parent.top
            anchors.right: parent.right
            clip: true

            property bool expanded: false
            readonly property bool canShowNotifs: !GlobalConfig.lock.hideNotifs && Notifs.notClosed.length > 0
            readonly property int expandDur: 420
            readonly property int collapseDur: 260
            readonly property var spatialEasing: Tokens.anim.legacyMorphSpatial
            readonly property var spatialEasingDecel: Tokens.anim.emphasizedDecel

            readonly property int compactW: statusHeaderRow.implicitWidth + Tokens.padding.normal * 2
            readonly property int compactH: 36
            readonly property int expandedW: 340
            readonly property int expandedH: canShowNotifs
                ? Math.min(360, Math.max(150, Notifs.notClosed.length * 64 + 62))
                : 132

            width: compactW
            height: compactH
            property real radius: 18
            property real motionOffset: topBarTrans.y

            state: expanded ? "expanded" : "compact"

            states: [
                State {
                    name: "compact"
                    PropertyChanges {
                        target: statusPill
                        width: statusPill.compactW
                        height: statusPill.compactH
                        radius: 18
                    }
                    PropertyChanges {
                        target: statusExpandedTitle
                        opacity: 0
                        x: Tokens.padding.normal + 10
                    }
                    PropertyChanges {
                        target: notifBody
                        opacity: 0
                    }
                    PropertyChanges {
                        target: notifBodyTrans
                        y: 12
                    }
                },
                State {
                    name: "expanded"
                    PropertyChanges {
                        target: statusPill
                        width: statusPill.expandedW
                        height: statusPill.expandedH
                        radius: 24
                    }
                    PropertyChanges {
                        target: statusExpandedTitle
                        opacity: 1
                        x: Tokens.padding.normal
                    }
                    PropertyChanges {
                        target: notifBody
                        opacity: 1
                    }
                    PropertyChanges {
                        target: notifBodyTrans
                        y: 0
                    }
                }
            ]

            transitions: [
                Transition {
                    from: "compact"
                    to: "expanded"
                    ParallelAnimation {
                        NumberAnimation {
                            target: statusPill
                            properties: "width,height"
                            duration: statusPill.expandDur
                            easing: statusPill.spatialEasing
                        }
                        NumberAnimation {
                            target: statusPill
                            property: "radius"
                            duration: Math.round(statusPill.expandDur * 0.75)
                            easing: statusPill.spatialEasing
                        }
                        NumberAnimation {
                            target: statusExpandedTitle
                            properties: "opacity,x"
                            duration: statusPill.expandDur - 130
                            easing: statusPill.spatialEasingDecel
                        }
                        NumberAnimation {
                            target: notifBody
                            property: "opacity"
                            duration: statusPill.expandDur - 150
                            easing: statusPill.spatialEasingDecel
                        }
                        NumberAnimation {
                            target: notifBodyTrans
                            property: "y"
                            duration: statusPill.expandDur - 150
                            easing: statusPill.spatialEasingDecel
                        }
                    }
                },
                Transition {
                    from: "expanded"
                    to: "compact"
                    ParallelAnimation {
                        NumberAnimation {
                            target: statusPill
                            properties: "width,height,radius"
                            duration: statusPill.collapseDur
                            easing: statusPill.spatialEasing
                        }
                        NumberAnimation {
                            target: statusExpandedTitle
                            properties: "opacity,x"
                            duration: Math.round(statusPill.collapseDur * 0.45)
                            easing: statusPill.spatialEasing
                        }
                        NumberAnimation {
                            target: notifBody
                            property: "opacity"
                            duration: Math.round(statusPill.collapseDur * 0.45)
                            easing: statusPill.spatialEasing
                        }
                        NumberAnimation {
                            target: notifBodyTrans
                            property: "y"
                            duration: Math.round(statusPill.collapseDur * 0.45)
                            easing: statusPill.spatialEasing
                        }
                    }
                }
            ]

            MinimalBlurPlate {
                targetItem: statusPill
                plateRadius: statusPill.radius
            }

            Rectangle {
                anchors.fill: parent
                radius: statusPill.radius
                border.width: 0
                border.color: "transparent"
                color: root.pillSurfaceColor
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            // Header strip (pinned top-right of statusPill)
            Item {
                id: statusHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 36

                TapHandler {
                    onTapped: statusPill.expanded = !statusPill.expanded
                }

                // Expanded title (left side when expanded)
                StyledText {
                    id: statusExpandedTitle
                    x: Tokens.padding.normal + 10
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: 0
                    visible: opacity > 0.01
                    text: GlobalConfig.lock.hideNotifs
                        ? qsTr("Notifications Hidden")
                        : (Notifs.notClosed.length > 0
                            ? qsTr("%1 Notifications").arg(Notifs.notClosed.length)
                            : qsTr("Notifications"))
                    color: Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.small
                    font.weight: Font.DemiBold
                }

                // Olvex Status Icons Row (pinned right)
                Row {
                    id: statusHeaderRow
                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.padding.normal
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Tokens.spacing.small

                    // Notifications icon + badge
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: 20

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: Notifs.dnd
                                ? "notifications_off"
                                : (Notifs.notClosed.length > 0 && !GlobalConfig.lock.hideNotifs ? "notifications_active" : "notifications")
                            color: (Notifs.notClosed.length > 0 && !Notifs.dnd && !GlobalConfig.lock.hideNotifs)
                                ? Colours.palette.m3primary
                                : Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.9)
                            iconPointSize: 16
                            fill: (Notifs.notClosed.length > 0 && !Notifs.dnd && !GlobalConfig.lock.hideNotifs) ? 1 : 0
                        }

                        Rectangle {
                            visible: !GlobalConfig.lock.hideNotifs && Notifs.notClosed.length > 0 && !statusPill.expanded
                            width: 7
                            height: 7
                            radius: 3.5
                            border.width: 0
                            border.color: "transparent"
                            color: Colours.palette.m3primary
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 1
                            anchors.rightMargin: 1
                        }
                    }

                    // Olvex Bluetooth Icon(s)
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Bluetooth.defaultAdapter !== null
                        width: visible ? btContentRow.implicitWidth : 0
                        height: 20

                        Row {
                            id: btContentRow
                            anchors.centerIn: parent
                            spacing: 2

                            readonly property var connectedDevices: Bluetooth.devices.values.filter(d => d.state !== BluetoothDeviceState.Disconnected) // qmllint disable unresolved-type

                            BluetoothLottieIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: btContentRow.connectedDevices.length === 0
                                size: 18
                                connected: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                                color: Colours.palette.m3onSurfaceVariant
                                disabledColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                            }

                            Repeater {
                                model: ScriptModel {
                                    values: btContentRow.connectedDevices
                                }
                                BluetoothDeviceBatteryIcon {
                                    required property BluetoothDevice modelData
                                    anchors.verticalCenter: parent.verticalCenter
                                    device: modelData
                                    size: 18
                                    color: Colours.palette.m3primary
                                    trackColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.25)
                                    lowBatteryColor: Colours.palette.m3error
                                }
                            }
                        }
                    }

                    // Olvex Network Icon (Ethernet / WifiLottieIcon)
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18

                        MaterialIcon {
                            anchors.centerIn: parent
                            visible: Network.ethernetConnected
                            animate: true
                            text: "settings_ethernet"
                            color: Colours.palette.m3onSurfaceVariant
                            iconPointSize: 16
                        }

                        WifiLottieIcon {
                            anchors.centerIn: parent
                            visible: !Network.ethernetConnected
                            size: 18
                            wifiEnabled: Nmcli.wifiEnabled
                            connected: Boolean(Nmcli.active)
                            signalStrength: (Nmcli.active?.strength ?? 0) / 100.0
                            color: Nmcli.active
                                ? Colours.palette.m3onSurfaceVariant
                                : Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                            disabledColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                        }
                    }

                    // Olvex Battery Icon + %
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        visible: UPower.displayDevice.isLaptopBattery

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
                            text: Math.round(parent.pct * 100) + "%"
                            color: Qt.alpha(Colours.palette.m3onSurface, 0.9)
                            textPointSize: Tokens.font.size.small
                            font.family: Tokens.font.family.mono
                            font.weight: Font.Medium
                        }
                    }
                }
            }

            // Expanded Notification Body
            Item {
                id: notifBody
                x: Tokens.padding.normal
                y: 36 + Tokens.spacing.small
                width: statusPill.expandedW - Tokens.padding.normal * 2
                height: statusPill.expandedH - 36 - Tokens.padding.normal - Tokens.spacing.small
                opacity: 0
                visible: opacity > 0.01
                transform: Translate { id: notifBodyTrans; y: 12 }

                // Empty / Locked state
                Column {
                    anchors.centerIn: parent
                    spacing: 6
                    visible: !statusPill.canShowNotifs

                    MaterialIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: GlobalConfig.lock.hideNotifs ? "lock" : "notifications_none"
                        color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.65)
                        iconPointSize: 24
                    }

                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: GlobalConfig.lock.hideNotifs
                            ? qsTr("Unlock to view notifications")
                            : qsTr("No notifications")
                        color: Colours.palette.m3onSurfaceVariant
                        textPointSize: Tokens.font.size.small
                    }
                }

                // Grouped Notification List
                ListView {
                    anchors.fill: parent
                    visible: statusPill.canShowNotifs
                    spacing: 8
                    clip: true
                    interactive: true
                    boundsBehavior: Flickable.DragAndOvershootBounds
                    model: ScriptModel {
                        values: {
                            if (!statusPill.canShowNotifs) return [];
                            const list = Notifs.notClosed.map(n => [n.appName, null]);
                            return [...new Map(list).keys()];
                        }
                    }

                    delegate: NotifGroup {
                        width: ListView.view.width
                    }
                }
            }
        }
    }

    // ── Center Stage: Unified Editorial Horizon Spine ───────────────────────
    Item {
        id: centerArea
        anchors {
            top: topBar.bottom
            bottom: bottomBar.top
            left: parent.left
            right: parent.right
            leftMargin: Tokens.padding.large
            rightMargin: Tokens.padding.large
        }

        // Upper-Center SharedClock (Hero Morph Slot)
        Item {
            id: clockSlot
            anchors.top: parent.top
            anchors.topMargin: Math.max(36, Math.round(centerArea.height * 0.09))
            anchors.horizontalCenter: parent.horizontalCenter
            implicitWidth: minimalClock.implicitWidth
            implicitHeight: minimalClock.implicitHeight
            onXChanged: root.syncClockToDesktop()
            onYChanged: root.syncClockToDesktop()
            onWidthChanged: root.syncClockToDesktop()
            onHeightChanged: root.syncClockToDesktop()

            SharedClock {
                id: minimalClock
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

        // Live Weather Glance Chip directly below clock (M3 Expressive shape icon)
        Item {
            id: weatherGlance
            anchors.top: clockSlot.bottom
            anchors.topMargin: 14
            anchors.horizontalCenter: parent.horizontalCenter
            visible: Weather.hasData
            implicitWidth: Math.min(centerArea.width - 48, weatherRow.implicitWidth + 20)
            implicitHeight: 36
            width: implicitWidth
            height: implicitHeight
            property real radius: 18
            property real motionOffset: clockMetaTrans.y
            opacity: 0
            transform: Translate { id: clockMetaTrans; y: -12 }

            MinimalBlurPlate {
                targetItem: weatherGlance
                plateRadius: weatherGlance.radius
            }

            Rectangle {
                anchors.fill: parent
                radius: weatherGlance.radius
                border.width: 0
                border.color: "transparent"
                color: root.pillSurfaceColor
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            RowLayout {
                id: weatherRow
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 14
                spacing: 8

                Item {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    Layout.alignment: Qt.AlignVCenter

                    MaterialShape {
                        anchors.fill: parent
                        shape: Weather.isDay ? MaterialShape.Sunny : MaterialShape.Cookie7Sided
                        color: Colours.palette.m3primaryContainer
                        antialiasing: true
                        smooth: true
                        textureSize: Qt.size(144, 144)
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: Weather.icon
                        iconPointSize: 14
                        color: Colours.palette.m3onPrimaryContainer
                    }
                }

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.maximumWidth: 260
                    text: Weather.city
                        ? `${Weather.temp} · ${Weather.description} · ${Weather.city}`
                        : `${Weather.temp} · ${Weather.description}`
                    color: Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.small
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
            }
        }

        // Lower-Center Signature Sculpted Auth Assembly
        ColumnLayout {
            id: authStack
            readonly property real mediaLift: mediaPill.visible ? Math.max(0, mediaPill.height - 44) : 0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.max(24, Math.round(centerArea.height * 0.05)) + mediaLift
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(368, centerArea.width - 32)
            spacing: 12
            opacity: 0
            transform: Translate { id: authTrans; y: root.authOffset }

            // 72x72 Avatar Crest + Live Status Clover Micro-Badge
            Item {
                id: avatarHost
                Layout.preferredWidth: 72
                Layout.preferredHeight: 72
                Layout.alignment: Qt.AlignHCenter

                property real spin: 0

                Timer {
                    id: spinTimer
                    interval: 33
                    repeat: true
                    running: root.visible && (!root.lock || (root.lock.contentReady && !root.lock.unlocking)) && !entranceAnim.running && !exitAnim.running
                    onTriggered: {
                        avatarHost.spin = (avatarHost.spin <= 0.6) ? 360 : (avatarHost.spin - 0.6);
                    }
                }

                // Spinning 12-sided M3 Expressive backing ring
                MaterialShape {
                    anchors.fill: parent
                    z: 0
                    implicitSize: 72
                    shape: MaterialShape.Cookie12Sided
                    color: Colours.layer(Colours.palette.m3primaryContainer, 1)
                    rotation: avatarHost.spin
                }

                // Spinning mask source for clipping
                Item {
                    id: avatarMaskWrap
                    anchors.fill: parent
                    visible: false
                    z: 0
                    layer.enabled: true

                    MaterialShape {
                        implicitSize: 72
                        shape: MaterialShape.Cookie12Sided
                        color: "white"
                        rotation: avatarHost.spin
                    }
                }

                // Fallback avatar (when no ~/.face image)
                Item {
                    anchors.fill: parent
                    visible: faceImage.status !== Image.Ready
                    z: 1
                    layer.enabled: visible && avatarMaskWrap.Window.window !== null
                    layer.effect: Mask {
                        maskSource: avatarMaskWrap
                    }

                    MaterialShape {
                        anchors.centerIn: parent
                        implicitSize: 52
                        shape: MaterialShape.Circle
                        color: Qt.alpha(Colours.palette.m3secondaryContainer, 0.65)
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "person"
                        color: Colours.palette.m3onPrimaryContainer
                        iconPointSize: 26
                    }
                }

                // Actual user face image
                CachingImage {
                    id: faceImage
                    anchors.fill: parent
                    z: 1
                    path: `${Paths.home}/.face`
                    layer.enabled: visible && avatarMaskWrap.Window.window !== null
                    layer.effect: Mask {
                        maskSource: avatarMaskWrap
                    }
                }

                // Live Auth Status Clover4Leaf Micro-Badge
                Item {
                    id: statusCrestBadge
                    z: 2
                    width: 22
                    height: 22
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: -1
                    anchors.bottomMargin: -1

                    MaterialShape {
                        anchors.fill: parent
                        shape: MaterialShape.Clover4Leaf
                        color: hintText.isError
                            ? Colours.palette.m3error
                            : (root.pam.isVerifying ? Colours.palette.m3tertiary : Colours.palette.m3primary)
                        antialiasing: true
                        smooth: true
                        textureSize: Qt.size(144, 144)

                        Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        iconPointSize: 12
                        text: hintText.isError
                            ? "priority_high"
                            : (root.pam.fprint.active ? "fingerprint" : "lock")
                        color: hintText.isError
                            ? Colours.palette.m3onError
                            : (root.pam.isVerifying ? Colours.palette.m3onTertiary : Colours.palette.m3onPrimary)
                    }
                }
            }

            // Editorial Greeting + Dynamic Hint/Error Chip
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                StyledText {
                    Layout.fillWidth: true
                    text: {
                        const h = Time.hours;
                        const greet = (h >= 5 && h < 12) ? qsTr("Good morning")
                            : (h >= 12 && h < 17) ? qsTr("Good afternoon")
                            : (h >= 17 && h < 21) ? qsTr("Good evening")
                            : qsTr("Good night");
                        return `${greet}, ${root.displayUserName}`;
                    }
                    color: Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.extraLarge
                    font.weight: Font.Bold
                    font.letterSpacing: -0.3
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }

                StyledRect {
                    id: hintChip
                    Layout.alignment: Qt.AlignHCenter
                    implicitHeight: 26
                    implicitWidth: Math.min(340, hintText.implicitWidth + (hintText.isError ? 24 : 8))
                    radius: 13
                    border.width: 0
                    border.color: "transparent"
                    color: hintText.isError ? Colours.palette.m3errorContainer : "transparent"

                    Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }
                    Behavior on implicitWidth {
                        NumberAnimation { duration: Tokens.anim.durations.small; easing.type: Easing.OutCubic }
                    }

                    StyledText {
                        id: hintText
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 316)

                        readonly property string defaultMsg: root.pam.fprint.available
                            ? qsTr("Enter password or touch sensor")
                            : qsTr("Enter password to unlock")
                        readonly property bool isError: {
                            const p = root.pam;
                            return p.state === "error" || p.state === "fail"
                                || p.fprintState === "error" || p.fprintState === "fail";
                        }

                        text: {
                            const p = root.pam;
                            if (p.fprintState === "error")
                                return qsTr("FP Error: %1").arg(p.fprint.message);
                            if (p.state === "error")
                                return qsTr("Error: %1").arg(p.passwd.message);
                            if (p.lockMessage)
                                return p.lockMessage;
                            if (p.state === "fail")
                                return p.fprint.available
                                    ? qsTr("Incorrect password. Try fingerprint.")
                                    : qsTr("Incorrect password. Try again.");
                            if (p.fprintState === "fail")
                                return qsTr("Fingerprint not recognized.");
                            return defaultMsg;
                        }

                        color: isError ? Colours.palette.m3onErrorContainer : Qt.alpha(Colours.palette.m3onSurface, 0.78)
                        textPointSize: Tokens.font.size.small
                        font.weight: isError ? Font.Medium : Font.Normal
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight

                        Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }
                    }
                }
            }

            // Signature Sculpted Password Pill (54px tall, r=27 -> 6px pad -> 42px inner controls, r=21)
            Item {
                id: authPill
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(356, centerArea.width - 48)
                Layout.preferredHeight: 54
                property real radius: 27
                property real motionOffset: authTrans.y + authShakeTrans.x + authStack.y
                transform: Translate { id: authShakeTrans; x: 0 }

                MinimalBlurPlate {
                    targetItem: authPill
                    plateRadius: authPill.radius
                }

                Rectangle {
                    anchors.fill: parent
                    radius: authPill.radius
                    border.width: 0
                    border.color: "transparent"
                    color: passInputHover.hovered
                        ? Qt.alpha(Colours.palette.m3surfaceContainerHigh, root.blurActive ? Math.min(1.0, root.elementOpacity * 0.78) : Math.min(1.0, root.elementOpacity + 0.08))
                        : root.pillSurfaceColor

                    Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }
                }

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
                    spacing: 8

                    // Leading 42x42 M3 Expressive Shape Badge (Cookie7Sided / Clover4Leaf / SoftBurst)
                    Item {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 42

                        MaterialShape {
                            anchors.fill: parent
                            shape: hintText.isError
                                ? MaterialShape.SoftBurst
                                : (root.pam.fprint.active ? MaterialShape.Clover4Leaf : MaterialShape.Cookie7Sided)
                            color: hintText.isError
                                ? Colours.palette.m3errorContainer
                                : Colours.palette.m3secondaryContainer
                            antialiasing: true
                            smooth: true
                            textureSize: Qt.size(144, 144)
                            animationDuration: Tokens.anim.durations.expressiveFastSpatial
                            animationEasing: Tokens.anim.expressiveFastSpatial

                            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }
                        }

                        MaterialIcon {
                            id: fprintIcon
                            anchors.centerIn: parent
                            animate: true
                            iconPointSize: 18
                            text: {
                                if (hintText.isError)
                                    return "error";
                                if (root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries)
                                    return "fingerprint_off";
                                if (root.pam.fprint.active)
                                    return "fingerprint";
                                return "lock";
                            }
                            color: hintText.isError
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

                    InputField {
                        id: inputField
                        Layout.fillWidth: true
                        pam: root.pam
                    }

                    // Trailing 42x42 Expressive Submit Button (r=21 concentric with 27 - 6 = 21)
                    StyledRect {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 42
                        radius: 21
                        border.width: 0
                        border.color: "transparent"
                        color: root.pam.buffer
                            ? Colours.palette.m3primary
                            : Colours.palette.m3surfaceContainerHighest
                        scale: root.pam.buffer ? 1.04 : 1.0

                        Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }
                        Behavior on scale {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveFastSpatial
                                easing: Tokens.anim.expressiveFastSpatial
                            }
                        }

                        StateLayer {
                            radius: 21
                            color: root.pam.buffer
                                ? Colours.palette.m3onPrimary
                                : Colours.palette.m3onSurface
                            onClicked: root.pam.submit()
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "arrow_forward"
                            iconPointSize: 18
                            color: root.pam.buffer
                                ? Colours.palette.m3onPrimary
                                : Colours.palette.m3onSurfaceVariant
                            font.weight: Font.Medium
                        }
                    }
                }
            }

            Connections {
                target: root.pam
                function onFlashMsg() {
                    flashAnim.restart();
                    errorShakeAnim.restart();
                }
            }

            SequentialAnimation {
                id: flashAnim
                loops: 2
                NumberAnimation { target: hintText; property: "opacity"; to: 0.2; duration: 80 }
                NumberAnimation { target: hintText; property: "opacity"; to: 1.0; duration: 80 }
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
    }

    // ── Bottom-Center Cohesive Utility Rail (Media Pill + Power Pill) ────────
    Item {
        id: bottomBar
        z: 20

        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
            margins: Tokens.padding.large
            bottomMargin: 22
        }
        height: 44
        transform: Translate { id: bottomBarTrans; y: root.vOffset }

        Row {
            id: utilityRail
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            spacing: 10

            // Native Olvex LockMediaMorphPill (auto-hides cleanly when inactive, grows upward from bottom)
            Item {
                id: mediaSlot
                visible: mediaPill.visible
                width: mediaPill.width
                height: 44
                anchors.bottom: parent.bottom
                clip: false

                Item {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    width: mediaPill.width
                    height: mediaPill.height

                    LockMediaMorphPill {
                        id: mediaPill
                        lock: root.lock
                        elementOpacity: root.elementOpacity
                        blurActive: root.blurActive
                        surfaceColor: root.pillSurfaceColor
                        motionOffsetY: bottomBarTrans.y
                        compactWidthOverride: 256
                        showCatWhenInactive: false
                    }
                }
            }

            // Concentric Power Pill (44px outer r=22 -> 6px pad -> 32px btns r=16)
            Item {
                id: powerPill
                anchors.bottom: parent.bottom
                implicitWidth: powerRow.implicitWidth + 12
                implicitHeight: 44
                property real radius: 22
                property real motionOffset: bottomBarTrans.y

                MinimalBlurPlate {
                    targetItem: powerPill
                    plateRadius: powerPill.radius
                }

                Rectangle {
                    anchors.fill: parent
                    radius: powerPill.radius
                    border.width: 0
                    border.color: "transparent"
                    color: root.pillSurfaceColor
                    Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
                }

                Row {
                    id: powerRow
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    PowerActionBtn {
                        icon: Config.powermenu.icons.suspend || "bedtime"
                        label: qsTr("Sleep")
                        command: Config.powermenu.commands.suspend
                    }
                    PowerActionBtn {
                        icon: Config.powermenu.icons.reboot || "restart_alt"
                        label: qsTr("Reboot")
                        command: Config.powermenu.commands.reboot
                    }
                    PowerActionBtn {
                        icon: Config.powermenu.icons.logout || "logout"
                        label: qsTr("Logout")
                        command: Config.powermenu.commands.logout
                    }
                    PowerActionBtn {
                        icon: Config.powermenu.icons.shutdown || "power_settings_new"
                        label: qsTr("Power")
                        command: Config.powermenu.commands.shutdown
                    }
                }
            }
        }
    }

    component PowerActionBtn: Item {
        id: powerBtnRoot
        required property string icon
        required property string label
        required property var command

        implicitWidth: hov.hovered ? btnRow.implicitWidth + 24 : 32
        implicitHeight: 32

        Behavior on implicitWidth {
            NumberAnimation { duration: 400; easing.type: Easing.OutQuint }
        }

        Rectangle {
            id: btnBg
            anchors.fill: parent
            radius: 16
            border.width: 0
            border.color: "transparent"
            color: hov.hovered ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.06)

            Behavior on color { ColorAnimation { duration: 300 } }
        }

        Row {
            id: btnRow
            anchors.centerIn: parent
            spacing: hov.hovered ? 7 : 0

            Behavior on spacing {
                NumberAnimation { duration: 350; easing.type: Easing.OutQuint }
            }

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: powerBtnRoot.icon
                color: hov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                iconPointSize: 17
                animate: true

                Behavior on color { ColorAnimation { duration: 300 } }
            }

            Item {
                width: hov.hovered ? btnLabel.implicitWidth : 0
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                clip: true

                Behavior on width {
                    NumberAnimation { duration: 350; easing.type: Easing.OutQuint }
                }

                StyledText {
                    id: btnLabel
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: powerBtnRoot.label
                    color: hov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.small - 1
                    font.weight: hov.hovered ? Font.Bold : Font.DemiBold
                    font.letterSpacing: 0.8
                    opacity: hov.hovered ? 1.0 : 0.0

                    Behavior on opacity {
                        NumberAnimation { duration: 250 }
                    }
                }
            }
        }

        StateLayer {
            radius: btnBg.radius
            color: hov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
            onClicked: {
                const cmd = powerBtnRoot.command;
                if (!cmd) return;
                if (typeof cmd === "string") {
                    if (cmd.trim().length > 0) Quickshell.execDetached(["sh", "-c", cmd]);
                } else if (cmd.length !== undefined && cmd.length > 0) {
                    const args = [];
                    for (let i = 0; i < cmd.length; i++) args.push(String(cmd[i]));
                    Quickshell.execDetached(args);
                }
            }
        }

        HoverHandler {
            id: hov
        }
    }
}
