import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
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
        root.blurActive ? Math.min(1.0, root.elementOpacity * 0.64) : root.elementOpacity
    )

    readonly property int vOffset: 84
    readonly property int authOffset: 48
    readonly property bool isTransitioning: entranceAnim.running || exitAnim.running
    property bool morphReady: false
    property bool entranceStarted: false
    property real morphDx: 0
    property real morphDy: -24
    property real morphScale: 1.0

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
        root.morphDy = -24;
        root.morphScale = 1.0;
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
            LockState.lockClockVisible = true;
        }
    }

    // ── Reusable Minimal Glass Plate ─────────────────────────────────────────
    component MinimalBlurPlate: StyledClippingRect {
        id: plate
        required property Item targetItem
        property real plateRadius: targetItem ? targetItem.radius : Tokens.rounding.large
        property real motionOffset: targetItem && targetItem.motionOffset !== undefined ? targetItem.motionOffset : 0
        readonly property bool blurActive: root.blurActive

        anchors.fill: parent
        radius: plateRadius
        visible: blurActive
        color: "transparent"

        ShaderEffectSource {
            anchors.fill: parent
            sourceItem: plate.blurActive ? root.lock.blurredWallpaper : null
            textureSize: Qt.size(128, 64)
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
            live: true
            smooth: true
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
        root.prepareClockMorph();
        minimalClock.x = root.morphDx;
        minimalClock.y = root.morphDy;
        minimalClock.scale = root.morphScale;
        root.morphReady = true;
        root.entranceStarted = true;
        LockState.lockClockVisible = true;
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
                root.prepareClockMorph();
                exitAnim.start();
            } else if (root.lock && root.lock.locked) {
                exitAnim.stop();
                root.morphReady = false;
                root.entranceStarted = false;
                LockState.lockClockVisible = false;
                minimalClock.x = 0;
                minimalClock.y = 0;
                minimalClock.scale = 1.0;
                topBarTrans.y = 0;
                authTrans.y = 0;
                bottomBarTrans.y = 0;
                authCapsule.opacity = 1;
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
                    target: authCapsule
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
            duration: Tokens.anim.durations.normal
            easing: Tokens.anim.standardAccel
        }

        // Clock reverse-morphs back to desktop clock
        SequentialAnimation {
            PauseAnimation { duration: 60 }
            ParallelAnimation {
                NumberAnimation {
                    target: minimalClock
                    property: "x"
                    to: root.morphDx
                    duration: 780
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: minimalClock
                    property: "y"
                    to: root.morphDy
                    duration: 780
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: minimalClock
                    property: "scale"
                    to: root.morphScale
                    duration: 780
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: authTrans
                property: "y"
                to: root.authOffset
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standardAccel
            }
            NumberAnimation {
                target: authCapsule
                property: "opacity"
                to: 0
                duration: Tokens.anim.durations.small
                easing: Tokens.anim.standardAccel
            }
        }

        NumberAnimation {
            target: bottomBarTrans
            property: "y"
            to: root.vOffset
            duration: Tokens.anim.durations.normal
            easing: Tokens.anim.standardAccel
        }
    }

    // ── Subtle Wallpaper Scrim ───────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Colours.palette.m3scrim, 0.25)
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

    // ── Top Whisper-Quiet Status Strip ───────────────────────────────────────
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

        // Left OS Pill
        Item {
            id: osPill
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: osLabel.implicitWidth + Tokens.padding.large * 2
            implicitHeight: 34
            property real radius: height / 2
            property real motionOffset: topBarTrans.y

            MinimalBlurPlate {
                targetItem: osPill
                plateRadius: osPill.radius
            }

            Rectangle {
                anchors.fill: parent
                radius: osPill.radius
                color: root.pillSurfaceColor
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            StyledText {
                id: osLabel
                anchors.centerIn: parent
                text: SysInfo.osName || SysInfo.osPrettyName || "Arch Linux"
                color: Qt.alpha(Colours.palette.m3onSurface, 0.9)
                textPointSize: Tokens.font.size.small
                font.weight: Font.Medium
            }
        }

        // Right Status & Notification Pill (MediaMorphOverlay-matched Container Transform)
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
                ? Math.min(340, Math.max(150, Notifs.notClosed.length * 64 + 62))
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
                color: root.pillSurfaceColor
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            // Header strip (always pinned top-right of statusPill)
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

                // Notification List
                ListView {
                    anchors.fill: parent
                    visible: statusPill.canShowNotifs
                    spacing: 8
                    clip: true
                    interactive: true
                    boundsBehavior: Flickable.DragAndOvershootBounds
                    model: statusPill.canShowNotifs ? Notifs.notClosed : []

                    delegate: Item {
                        required property var modelData
                        width: ListView.view.width
                        height: 56

                        Rectangle {
                            anchors.fill: parent
                            radius: Tokens.rounding.normal
                            color: Qt.alpha(Colours.palette.m3onSurface, 0.07)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            StyledClippingRect {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: 16
                                color: Qt.alpha(Colours.palette.m3onSurface, 0.10)

                                Image {
                                    id: notifItemImg
                                    anchors.fill: parent
                                    visible: Boolean(modelData.image && modelData.image.length > 0)
                                    source: (modelData.image && modelData.image.length > 0) ? Qt.resolvedUrl(modelData.image) : ""
                                    sourceSize: Qt.size(64, 64)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                }

                                ColouredIcon {
                                    id: notifItemAppIcon
                                    anchors.fill: parent
                                    readonly property string resolvedSource: {
                                        let icon = modelData.appIcon || "";
                                        let s = icon ? Icons.resolveIcon(icon, "") : "";
                                        if (!s && modelData.desktopEntry)
                                            s = Icons.getAppIcon(modelData.desktopEntry, "") || Icons.resolveIcon(modelData.desktopEntry, "");
                                        if (!s && modelData.appName)
                                            s = Icons.getAppIcon(modelData.appName, "") || Icons.resolveIcon(modelData.appName, "");
                                        return s;
                                    }
                                    visible: !notifItemImg.visible && resolvedSource.length > 0
                                    source: resolvedSource
                                    colour: Colours.palette.m3onSurface
                                    layer.enabled: (modelData.appIcon && modelData.appIcon.endsWith("symbolic")) || String(source).indexOf("symbolic") >= 0
                                }

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    visible: !notifItemImg.visible && !notifItemAppIcon.visible
                                    text: "notifications"
                                    color: Colours.palette.m3onSurfaceVariant
                                    iconPointSize: 15
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    text: modelData.summary || qsTr("Notification")
                                    color: Colours.palette.m3onSurface
                                    textPointSize: Tokens.font.size.small
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: modelData.body || ""
                                    color: Colours.palette.m3onSurfaceVariant
                                    textPointSize: Math.max(10, Tokens.font.size.small - 1)
                                    elide: Text.ElideRight
                                    visible: text !== ""
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Center Column: SharedClock (Upper) + Frosted Auth Capsule (Lower) ───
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

        // SharedClock (Upper-Center Hero Morph Slot)
        Item {
            id: clockSlot
            anchors.top: parent.top
            anchors.topMargin: 28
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

        // Compact Frosted Auth Capsule
        Item {
            id: authCapsule
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 24
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(336, parent.width - Tokens.padding.large * 2)
            implicitHeight: authCol.implicitHeight + Tokens.padding.large * 2
            property real radius: Tokens.rounding.large
            property real motionOffset: authTrans.y
            opacity: 0
            transform: Translate { id: authTrans; y: root.authOffset }

            MinimalBlurPlate {
                targetItem: authCapsule
                plateRadius: authCapsule.radius
            }

            Rectangle {
                anchors.fill: parent
                radius: authCapsule.radius
                color: Qt.alpha(
                    Colours.palette.m3surfaceContainerHigh,
                    root.blurActive ? Math.min(1.0, root.elementOpacity * 0.70) : root.elementOpacity
                )
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            ColumnLayout {
                id: authCol
                anchors {
                    fill: parent
                    margins: Tokens.padding.large
                }
                spacing: Tokens.spacing.normal

                // User Avatar + Name + Auth Status
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.normal

                    // Avatar with spinning M3 Cookie12Sided shape mask
                    Item {
                        id: avatarHost
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 48
                        Layout.alignment: Qt.AlignVCenter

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

                        // Spinning 12-sided ring
                        MaterialShape {
                            anchors.fill: parent
                            z: 0
                            implicitSize: 48
                            shape: MaterialShape.Cookie12Sided
                            color: Colours.layer(Colours.palette.m3primaryContainer, 1)
                            rotation: avatarHost.spin
                        }

                        // Spinning mask for clipping
                        Item {
                            id: avatarMaskWrap
                            anchors.fill: parent
                            visible: false
                            z: 0
                            layer.enabled: true

                            MaterialShape {
                                implicitSize: 48
                                shape: MaterialShape.Cookie12Sided
                                color: "white"
                                rotation: avatarHost.spin
                            }
                        }

                        // Fallback avatar (when no image)
                        Item {
                            anchors.fill: parent
                            visible: faceImage.status !== Image.Ready
                            z: 1
                            layer.enabled: true
                            layer.effect: Mask {
                                maskSource: avatarMaskWrap
                            }

                            MaterialShape {
                                anchors.centerIn: parent
                                implicitSize: 36
                                shape: MaterialShape.Circle
                                color: Qt.alpha(Colours.palette.m3secondaryContainer, 0.55)
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "person"
                                color: Colours.palette.m3onPrimaryContainer
                                iconPointSize: 18
                            }
                        }

                        // Actual user face image
                        CachingImage {
                            id: faceImage
                            anchors.fill: parent
                            z: 1
                            path: `${Paths.home}/.face`
                            layer.enabled: true
                            layer.effect: Mask {
                                maskSource: avatarMaskWrap
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            text: root.userName
                            color: Colours.palette.m3onSurface
                            textPointSize: Tokens.font.size.normal
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        StyledText {
                            id: hintText
                            Layout.fillWidth: true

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

                            color: isError ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                            textPointSize: Tokens.font.size.small
                            elide: Text.ElideRight

                            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.small } }
                        }
                    }
                }

                // Pill Password Bar
                StyledRect {
                    id: inputRow
                    Layout.fillWidth: true
                    implicitHeight: 44
                    radius: Tokens.rounding.full
                    color: passInputHover.hovered
                        ? Qt.alpha(Colours.palette.m3surfaceContainerLowest, root.blurActive ? 0.84 : 0.98)
                        : Qt.alpha(Colours.palette.m3surfaceContainerLowest, root.blurActive ? 0.72 : 0.90)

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
                        spacing: Tokens.spacing.small

                        // Fingerprint / Lock Cue
                        Item {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32

                            MaterialIcon {
                                id: fprintIcon
                                anchors.centerIn: parent
                                animate: true
                                iconPointSize: 18
                                text: {
                                    if (root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries)
                                        return "fingerprint_off";
                                    if (root.pam.fprint.active)
                                        return "fingerprint";
                                    return "lock";
                                }
                                color: root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries
                                    ? Colours.palette.m3error
                                    : Colours.palette.m3onSurfaceVariant
                                opacity: root.pam.isVerifying ? 0 : 1
                                Behavior on opacity { Anim {} }
                            }

                            LoadingIndicator {
                                anchors.centerIn: parent
                                implicitSize: 18
                                color: Colours.palette.m3primary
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

                        // Circular Submit Button
                        StyledRect {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: 16
                            color: root.pam.buffer
                                ? Colours.palette.m3primary
                                : Qt.alpha(Colours.palette.m3onSurface, 0.12)

                            StateLayer {
                                radius: 16
                                color: root.pam.buffer
                                    ? Colours.palette.m3onPrimary
                                    : Colours.palette.m3onSurface
                                onClicked: root.pam.submit()
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "arrow_forward"
                                iconPointSize: 17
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
                    }
                }

                SequentialAnimation {
                    id: flashAnim
                    loops: 2
                    NumberAnimation { target: hintText; property: "opacity"; to: 0.2; duration: 80 }
                    NumberAnimation { target: hintText; property: "opacity"; to: 1.0; duration: 80 }
                }
            }
        }
    }

    // ── Bottom Corner Controls ───────────────────────────────────────────────
    Item {
        id: bottomBar
        z: 20

        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
            margins: Tokens.padding.large
        }
        height: 44
        transform: Translate { id: bottomBarTrans; y: root.vOffset }

        // Bottom-Left: Olvex MediaMorphOverlay-Matched Shared-Element Morph Pill -> Card
        Item {
            id: mediaPill
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            clip: false

            property bool expanded: false
            property real compactFade: 1.0
            readonly property bool morphAnimating: mediaExpandTrans.running || mediaCollapseTrans.running
            readonly property bool hasActiveMedia: !!Players.active && Players.active.playbackStatus !== "Stopped"
            readonly property bool isPlaying: Players.active !== null && Players.activeIsPlaying
            readonly property bool ownsVisualizer: VisualizerState.isOwnerActive("lockPill") || VisualizerState.visibleOwner === "lockPill"
            readonly property int visualizerFrameInterval: 33
            property bool visualizerLoaded: hasActiveMedia

            // MediaMorphOverlay exact timing & easing tokens
            readonly property int expandDur: 420
            readonly property int collapseDur: 260
            readonly property var spatialEasing: Tokens.anim.legacyMorphSpatial
            readonly property var spatialEasingDecel: Tokens.anim.emphasizedDecel
            readonly property int contentRevealDelay: 130
            readonly property int progressRevealDelay: 150

            readonly property real titleW: Math.min(compactTitleMetric.implicitWidth, 144)
            readonly property real compactW: 8 + 28 + 8 + titleW + 8 + 28 + 6 + 28 + 8
            readonly property real compactH: 44
            readonly property real expandedW: 360
            readonly property real expandedH: 148

            property real seekPreview: -1
            readonly property real displayProgress: {
                const p = seekPreview >= 0 ? seekPreview : Players.interpolatedProgress;
                return p < 0.004 ? 0 : p;
            }
            readonly property real displayPosition: seekPreview >= 0 && Players.interpolatedLength > 0
                ? seekPreview * Players.interpolatedLength
                : Players.interpolatedPosition
            readonly property bool canSeek: Players.active !== null && ((Players.active.canSeek ?? false) || (Players.interpolatedLength > 0))

            function lengthStr(length) {
                if (length < 0) return "-1:-1";
                let l = length;
                if (l > 1000000) l /= 1000000;
                const hours = Math.floor(l / 3600);
                const mins = Math.floor((l % 3600) / 60);
                const secs = Math.floor(l % 60).toString().padStart(2, "0");
                if (hours > 0) return `${hours}:${mins.toString().padStart(2, "0")}:${secs}`;
                return `${mins}:${secs}`;
            }

            function syncVisualizerOwner() {
                VisualizerState.request("lockPill", 40, hasActiveMedia);
            }

            onHasActiveMediaChanged: {
                syncVisualizerOwner();
                if (!hasActiveMedia)
                    expanded = false;
                if (hasActiveMedia) {
                    visualizerUnloadTimer.stop();
                    visualizerLoaded = true;
                } else if (visualizerLoaded) {
                    visualizerUnloadTimer.restart();
                }
            }

            Component.onCompleted: syncVisualizerOwner()
            Component.onDestruction: VisualizerState.release("lockPill")

            Timer {
                id: visualizerUnloadTimer
                interval: 900
                repeat: false
                onTriggered: mediaPill.visualizerLoaded = false
            }

            // Hidden metric for compact title width without causing layout loop
            StyledText {
                id: compactTitleMetric
                visible: false
                text: Players.active ? (Players.active.trackTitle || qsTr("Playing")) : ""
                textPointSize: Tokens.font.size.small
                font.weight: Font.Medium
            }

            visible: opacity > 0.01
            opacity: hasActiveMedia ? 1 : 0
            width: compactW
            height: compactH
            property real radius: 22
            property real motionOffset: bottomBarTrans.y

            Behavior on opacity { Anim {} }

            state: expanded ? "expanded" : "compact"

            states: [
                State {
                    name: "compact"
                    PropertyChanges {
                        target: mediaPill
                        width: mediaPill.compactW
                        height: mediaPill.compactH
                        radius: 22
                        compactFade: 1.0
                    }
                    PropertyChanges {
                        target: sharedArt
                        x: 8
                        y: 8
                        width: 28
                        height: 28
                        radius: 14
                    }
                    PropertyChanges {
                        target: trackInfoCol
                        opacity: 0
                        y: 24
                    }
                    PropertyChanges {
                        target: progressWrap
                        opacity: 0
                    }
                    PropertyChanges {
                        target: prevBtn
                        x: mediaPill.compactW - 102
                        y: 8
                        width: 28
                        height: 28
                        iconSize: 15
                        opacity: 0
                    }
                    PropertyChanges {
                        target: playBtn
                        x: mediaPill.compactW - 70
                        y: 8
                        width: 28
                        height: 28
                        iconSize: 16
                    }
                    PropertyChanges {
                        target: nextBtn
                        x: mediaPill.compactW - 36
                        y: 8
                        width: 28
                        height: 28
                        iconSize: 15
                    }
                },
                State {
                    name: "expanded"
                    PropertyChanges {
                        target: mediaPill
                        width: mediaPill.expandedW
                        height: mediaPill.expandedH
                        radius: 25
                        compactFade: 0.0
                    }
                    PropertyChanges {
                        target: sharedArt
                        x: 14
                        y: 12
                        width: 72
                        height: 72
                        radius: 16
                    }
                    PropertyChanges {
                        target: trackInfoCol
                        opacity: 1
                        y: 14
                    }
                    PropertyChanges {
                        target: progressWrap
                        opacity: 1
                    }
                    PropertyChanges {
                        target: prevBtn
                        x: 158
                        y: 62
                        width: 32
                        height: 32
                        iconSize: 16
                        opacity: 1
                    }
                    PropertyChanges {
                        target: playBtn
                        x: 202
                        y: 58
                        width: 40
                        height: 40
                        iconSize: 22
                    }
                    PropertyChanges {
                        target: nextBtn
                        x: 254
                        y: 62
                        width: 32
                        height: 32
                        iconSize: 16
                    }
                }
            ]

            transitions: [
                Transition {
                    id: mediaExpandTrans
                    from: "compact"
                    to: "expanded"
                    ParallelAnimation {
                        NumberAnimation {
                            target: mediaPill
                            properties: "width,height"
                            duration: mediaPill.expandDur
                            easing: mediaPill.spatialEasing
                        }
                        NumberAnimation {
                            target: mediaPill
                            property: "radius"
                            duration: Math.round(mediaPill.expandDur * 0.75)
                            easing: mediaPill.spatialEasing
                        }
                        NumberAnimation {
                            targets: [sharedArt, prevBtn, playBtn, nextBtn]
                            properties: "x,y,width,height,iconSize"
                            duration: mediaPill.expandDur
                            easing: mediaPill.spatialEasing
                        }
                        NumberAnimation {
                            target: sharedArt
                            property: "radius"
                            duration: Math.round(mediaPill.expandDur * 0.75)
                            easing: mediaPill.spatialEasing
                        }
                        NumberAnimation {
                            target: prevBtn
                            property: "opacity"
                            to: 1
                            duration: mediaPill.expandDur - mediaPill.contentRevealDelay
                            easing: mediaPill.spatialEasingDecel
                        }
                        NumberAnimation {
                            target: mediaPill
                            property: "compactFade"
                            to: 0.0
                            duration: 110
                            easing: Tokens.anim.expressiveFastSpatial
                        }
                        NumberAnimation {
                            target: trackInfoCol
                            properties: "opacity,y"
                            duration: mediaPill.expandDur - mediaPill.contentRevealDelay
                            easing: mediaPill.spatialEasingDecel
                        }
                        NumberAnimation {
                            target: progressWrap
                            property: "opacity"
                            to: 1
                            duration: mediaPill.expandDur - mediaPill.progressRevealDelay
                            easing: mediaPill.spatialEasingDecel
                        }
                    }
                },
                Transition {
                    id: mediaCollapseTrans
                    from: "expanded"
                    to: "compact"
                    ParallelAnimation {
                        NumberAnimation {
                            targets: [mediaPill, sharedArt, prevBtn, playBtn, nextBtn]
                            properties: "x,y,width,height,radius,iconSize"
                            duration: mediaPill.collapseDur
                            easing: mediaPill.spatialEasing
                        }
                        NumberAnimation {
                            targets: [trackInfoCol, progressWrap, prevBtn]
                            property: "opacity"
                            duration: Math.round(mediaPill.collapseDur * 0.4)
                            easing: mediaPill.spatialEasing
                        }
                        NumberAnimation {
                            target: trackInfoCol
                            property: "y"
                            to: 24
                            duration: Math.round(mediaPill.collapseDur * 0.4)
                            easing: mediaPill.spatialEasing
                        }
                        SequentialAnimation {
                            PauseAnimation {
                                duration: Math.round(mediaPill.collapseDur * 0.3)
                            }
                            NumberAnimation {
                                target: mediaPill
                                property: "compactFade"
                                to: 1.0
                                duration: Math.round(mediaPill.collapseDur * 0.7)
                                easing: Tokens.anim.expressiveDefaultSpatial
                            }
                        }
                    }
                }
            ]

            MinimalBlurPlate {
                targetItem: mediaPill
                plateRadius: mediaPill.radius
            }

            Rectangle {
                anchors.fill: parent
                radius: mediaPill.radius
                color: root.pillSurfaceColor
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            // Olvex M3 Surface Tonal Overlay
            Rectangle {
                anchors.fill: parent
                radius: mediaPill.radius
                antialiasing: true
                color: Qt.alpha(Colours.palette.m3surfaceTint, mediaPill.expanded ? 0.08 : 0.04)
            }

            // Olvex Thumbnail Ambient Glow (tracks sharedArt center smoothly during morph)
            ShaderEffect {
                id: glowShader
                anchors.fill: parent
                z: 1
                visible: opacity > 0.01
                opacity: mediaPill.hasActiveMedia ? 1 : 0
                Behavior on opacity { Anim { type: Anim.DefaultEffects } }

                property color uAccentColor: Players.musicVisualizerAccent
                property vector2d uLightPos: Qt.vector2d(sharedArt.x + sharedArt.width / 2, sharedArt.y + sharedArt.height / 2)
                property vector2d uSize: Qt.vector2d(mediaPill.width, mediaPill.height)
                property real uRadius: mediaPill.radius

                fragmentShader: Quickshell.shellPath("assets/shaders/music_pill_glow.frag.qsb")
            }

            // Olvex Background Neon Wave Visualizer (hardware-clipped via StyledClippingRect, zero FBO mask)
            StyledClippingRect {
                anchors.fill: parent
                z: 2
                radius: mediaPill.radius
                color: "transparent"
                visible: opacity > 0.01
                opacity: (mediaPill.hasActiveMedia && !mediaPill.morphAnimating) ? (mediaPill.expanded ? 1 : 0.65) : 0
                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                Loader {
                    anchors.fill: parent
                    active: mediaPill.visualizerLoaded
                    asynchronous: true
                    sourceComponent: Component {
                        NeonWaveVisualizer {
                            anchors.fill: parent
                            accentColor: Players.musicVisualizerAccent
                            numBands: mediaPill.expanded ? 32 : 18
                            maxHeightRatio: mediaPill.expanded ? 0.44 : 0.65
                            topFadeRatio: mediaPill.expanded ? 0.28 : 0.15
                            valueMultiplier: 1.25
                            active: mediaPill.hasActiveMedia && !mediaPill.morphAnimating && mediaPill.ownsVisualizer && (!root.lock || (root.lock.contentReady && !root.lock.unlocking))
                            frameInterval: mediaPill.visualizerFrameInterval
                            externallyDriven: false
                        }
                    }
                }
            }

            // Background tap to toggle expand/collapse
            TapHandler {
                enabled: mediaPill.hasActiveMedia
                onTapped: mediaPill.expanded = !mediaPill.expanded
            }

            // ── Shared Hero Art (single StyledClippingRect morphing 28x28 -> 72x72, zero FBO mask) ──
            StyledClippingRect {
                id: sharedArt
                z: 5
                x: 8
                y: 8
                width: 28
                height: 28
                radius: 14
                color: Qt.alpha(Players.musicOnSurfaceColor, 0.12)

                Image {
                    id: sharedArtImage
                    anchors.fill: parent
                    source: mediaPill.hasActiveMedia ? Players.getArtUrl(Players.active) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    // Fixed at expanded size so decoder never re-samples mid-morph
                    sourceSize: Qt.size(80, 80)
                    opacity: status === Image.Ready && source !== "" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 240 } }
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    visible: !mediaPill.hasActiveMedia || sharedArtImage.status !== Image.Ready
                    text: "music_note"
                    iconPointSize: sharedArt.width * 0.45
                    color: Players.musicOnSurfaceColor
                }
            }

            // ── Compact Title (fades fast via compactFade) ───────────────────
            StyledText {
                id: compactTitleText
                z: 5
                x: 44
                anchors.verticalCenter: sharedArt.verticalCenter
                width: mediaPill.titleW
                text: Players.active ? (Players.active.trackTitle || qsTr("Playing")) : ""
                color: Players.musicOnSurfaceColor
                textPointSize: Tokens.font.size.small
                font.weight: Font.Medium
                elide: Text.ElideRight
                opacity: mediaPill.compactFade
                visible: opacity > 0.01
            }

            // ── Expanded Track Info (title + artist) ─────────────────────────
            ColumnLayout {
                id: trackInfoCol
                z: 5
                x: 100
                y: 24
                width: mediaPill.expandedW - 114
                spacing: 3
                opacity: 0
                visible: opacity > 0.01

                MarqueeText {
                    Layout.fillWidth: true
                    text: mediaPill.hasActiveMedia
                        ? (Players.active && Players.active.trackTitle ? Players.active.trackTitle : qsTr("Unknown Title"))
                        : qsTr("No Active Media")
                    color: Players.musicOnSurfaceColor
                    textPointSize: 14.5
                    font.family: Tokens.font.family.sans
                    font.weight: 760
                    font.letterSpacing: 0.12
                    running: mediaPill.expanded && mediaPill.hasActiveMedia && (!root.lock || (root.lock.contentReady && !root.lock.unlocking))
                }

                StyledText {
                    Layout.fillWidth: true
                    text: mediaPill.hasActiveMedia
                        ? (Players.active && Players.active.trackArtist ? Players.active.trackArtist : qsTr("Unknown Artist"))
                        : ""
                    color: Qt.alpha(Players.musicOnSurfaceColor, 0.48)
                    font.family: Tokens.font.family.sans
                    textPointSize: 11
                    font.weight: 500
                    font.letterSpacing: 0.08
                    elide: Text.ElideRight
                }
            }

            // ── Shared MorphControlButtons (travel smoothly compact <-> expanded) ──
            MorphControlButton {
                id: prevBtn
                z: 6
                iconName: "skip_previous"
                balancedSkipIcon: true
                elevated: false
                secondaryShape: MaterialShape.Circle
                secondaryProgress: 1
                visible: opacity > 0.01
                onClicked: Players.previous()
            }

            MorphControlButton {
                id: playBtn
                z: 6
                emphasized: true
                elevated: mediaPill.expanded
                iconName: mediaPill.isPlaying ? "pause" : "play_arrow"
                onClicked: Players.togglePlaying()
            }

            MorphControlButton {
                id: nextBtn
                z: 6
                iconName: "skip_next"
                balancedSkipIcon: true
                elevated: false
                secondaryShape: MaterialShape.Circle
                secondaryProgress: 1
                onClicked: Players.next()
            }

            // ── Expanded Wavy Seekbar ────────────────────────────────────────
            Item {
                id: progressWrap
                z: 5
                x: 14
                y: mediaPill.expandedH - 30
                width: mediaPill.expandedW - 28
                height: 20
                opacity: 0
                visible: opacity > 0.01

                    Text {
                        id: timeElapsed
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: mediaPill.lengthStr(mediaPill.displayPosition)
                        color: Qt.alpha(Players.musicOnSurfaceColor, 0.58)
                        font.pixelSize: 11
                        font.family: Tokens.font.family.mono
                        font.weight: Font.Medium
                    }

                    Text {
                        id: timeTotal
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: mediaPill.lengthStr(Players.interpolatedLength > 0 ? Players.interpolatedLength : -1)
                        color: Qt.alpha(Players.musicOnSurfaceColor, 0.58)
                        font.pixelSize: 11
                        font.family: Tokens.font.family.mono
                        font.weight: Font.Medium
                    }

                    Item {
                        id: progressTrackRow
                        anchors.left: timeElapsed.right
                        anchors.right: timeTotal.left
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        height: 20

                        readonly property real activeThickness: 3.5
                        readonly property real inactiveThickness: 3.5
                        readonly property real thumbW: dragging ? 2 : 4
                        readonly property real thumbH: 20
                        readonly property real gap: 5
                        readonly property color activeColor: Players.musicPlayButtonBg
                        property bool dragging: false
                        readonly property real fillW: Math.max(0, Math.min(width, width * mediaPill.displayProgress))
                        readonly property real thumbX: fillW
                        readonly property bool waveActive: mediaPill.seekPreview < 0 && mediaPill.isPlaying

                        WavyLine {
                            id: waveIndicator
                            z: 1
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: progressTrackRow.height
                            visible: amplitudeMultiplier > 0.001

                            lineWidth: progressTrackRow.activeThickness
                            color: progressTrackRow.activeColor
                            frequency: 7
                            startX: 0
                            fullLength: progressTrackRow.width
                            value: progressTrackRow.width > 0 ? Math.max(0, (progressTrackRow.fillW - progressTrackRow.gap) / progressTrackRow.width) : 0
                            amplitudeMultiplier: progressTrackRow.waveActive ? 1.5 : 0

                            Behavior on amplitudeMultiplier {
                                NumberAnimation {
                                    duration: Tokens.anim.durations.expressiveDefaultEffects
                                    easing: Tokens.anim.emphasizedDecel
                                }
                            }
                            Behavior on value {
                                NumberAnimation {
                                    duration: 60
                                    easing.type: Easing.OutCubic
                                }
                            }

                            NumberAnimation on waveProgress {
                                running: waveIndicator.amplitudeMultiplier > 0.001 && mediaPill.expanded && (!root.lock || (root.lock.contentReady && !root.lock.unlocking))
                                from: 0
                                to: 1
                                duration: 1400
                                easing.type: Easing.Linear
                                loops: Animation.Infinite
                            }
                        }

                        Rectangle {
                            z: 2
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, progressTrackRow.fillW - progressTrackRow.gap)
                            height: progressTrackRow.activeThickness
                            radius: height / 2
                            color: progressTrackRow.activeColor
                            visible: waveIndicator.amplitudeMultiplier <= 0.001

                            Behavior on width {
                                enabled: !progressTrackRow.dragging
                                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }
                        }

                        Rectangle {
                            z: 0
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.round(progressTrackRow.thumbX + progressTrackRow.gap)
                            width: Math.max(0, progressTrackRow.width - x)
                            height: progressTrackRow.inactiveThickness
                            radius: height / 2
                            color: Qt.alpha(Players.musicOnSurfaceColor, 0.18)
                            visible: width > 0

                            Behavior on x {
                                enabled: !progressTrackRow.dragging
                                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }
                        }

                        Rectangle {
                            id: seekThumb
                            z: 20
                            visible: mediaPill.canSeek
                            x: Math.round(progressTrackRow.thumbX - width / 2)
                            anchors.verticalCenter: parent.verticalCenter
                            width: progressTrackRow.thumbW
                            height: progressTrackRow.thumbH
                            radius: width / 2
                            color: progressTrackRow.activeColor
                            antialiasing: true

                            Behavior on x {
                                enabled: !progressTrackRow.dragging
                                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }
                            Behavior on width {
                                NumberAnimation { duration: 250; easing.type: Easing.OutQuint }
                            }
                        }

                        MouseArea {
                            id: hoverArea
                            anchors.fill: parent
                            anchors.topMargin: -8
                            anchors.bottomMargin: -8
                            hoverEnabled: true
                            enabled: mediaPill.canSeek && mediaPill.expanded
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            preventStealing: true
                            z: 25

                            function fractionAt(mouseX) {
                                const w = progressTrackRow.width;
                                if (w <= 0) return 0;
                                return Math.max(0, Math.min(1, mouseX / w));
                            }

                            onPressed: mouse => {
                                progressTrackRow.dragging = true;
                                mediaPill.seekPreview = fractionAt(mouse.x);
                                mouse.accepted = true;
                            }
                            onReleased: mouse => {
                                progressTrackRow.dragging = false;
                                if (mediaPill.seekPreview >= 0) {
                                    Players.seekTo(mediaPill.seekPreview);
                                    mediaPill.seekPreview = -1;
                                }
                                mouse.accepted = true;
                            }
                            onPositionChanged: mouse => {
                                if (pressed)
                                    mediaPill.seekPreview = fractionAt(mouse.x);
                            }
                            onCanceled: {
                                progressTrackRow.dragging = false;
                                mediaPill.seekPreview = -1;
                            }
                        }
                    }
                }
            }

        // Bottom-Right: Compact Power Pill (with expanding label hover animation)
        Item {
            id: powerPill
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: powerRow.implicitWidth + 12
            implicitHeight: 44
            property real radius: height / 2
            property real motionOffset: bottomBarTrans.y

            MinimalBlurPlate {
                targetItem: powerPill
                plateRadius: powerPill.radius
            }

            Rectangle {
                anchors.fill: parent
                radius: powerPill.radius
                color: root.pillSurfaceColor
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            Row {
                id: powerRow
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                PowerActionBtn {
                    icon: Config.powermenu.icons.shutdown || "power_settings_new"
                    label: qsTr("Power")
                    command: Config.powermenu.commands.shutdown
                }
                PowerActionBtn {
                    icon: Config.powermenu.icons.reboot || "restart_alt"
                    label: qsTr("Reboot")
                    command: Config.powermenu.commands.reboot
                }
                PowerActionBtn {
                    icon: Config.powermenu.icons.suspend || "bedtime"
                    label: qsTr("Sleep")
                    command: Config.powermenu.commands.suspend
                }
                PowerActionBtn {
                    icon: Config.powermenu.icons.logout || "logout"
                    label: qsTr("Logout")
                    command: Config.powermenu.commands.logout
                }
            }
        }
    }

    component PowerActionBtn: Item {
        id: powerBtnRoot
        required property string icon
        required property string label
        required property var command

        implicitWidth: hov.hovered ? btnRow.implicitWidth + 24 : 34
        implicitHeight: 34

        Behavior on implicitWidth {
            NumberAnimation { duration: 400; easing.type: Easing.OutQuint }
        }

        Rectangle {
            id: btnBg
            anchors.fill: parent
            radius: height / 2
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
                height: 34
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
            onClicked: Quickshell.execDetached(powerBtnRoot.command)
        }

        HoverHandler {
            id: hov
        }
    }

    // ── Marquee Title Helper (from Media.qml) ────────────────────────────────
    component MarqueeText: Item {
        id: marqueeRoot

        required property string text
        property color color: Colours.palette.m3onSurface
        property real textPointSize: Tokens.font.size.normal
        property alias font: primaryLabel.font
        property bool running: true

        height: primaryLabel.implicitHeight
        clip: true

        readonly property real speed: 26
        readonly property real overflow: Math.max(0, primaryLabel.implicitWidth - width)
        readonly property bool needsMarquee: width > 0 && overflow > 1
        property real scroll: 0

        layer.enabled: needsMarquee
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: ShaderEffectSource {
                sourceItem: Rectangle {
                    width: marqueeRoot.width
                    height: marqueeRoot.height
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.05; color: "black" }
                        GradientStop { position: 0.95; color: "black" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }
        }

        StyledText {
            id: primaryLabel
            text: marqueeRoot.text
            color: marqueeRoot.color
            textPointSize: marqueeRoot.textPointSize
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideNone
            x: marqueeRoot.needsMarquee ? marqueeRoot.scroll : 0
        }

        SequentialAnimation {
            id: marqueeAnim
            loops: Animation.Infinite

            PauseAnimation { duration: 2000 }
            NumberAnimation {
                target: marqueeRoot
                property: "scroll"
                from: 0
                to: -marqueeRoot.overflow
                duration: Math.max(1400, marqueeRoot.overflow * 1000 / marqueeRoot.speed)
                easing.type: Easing.InOutQuad
            }
            PauseAnimation { duration: 2000 }
            NumberAnimation {
                target: marqueeRoot
                property: "scroll"
                from: -marqueeRoot.overflow
                to: 0
                duration: Math.max(1400, marqueeRoot.overflow * 1000 / marqueeRoot.speed)
                easing.type: Easing.InOutQuad
            }
        }

        function restartMarquee() {
            marqueeAnim.stop();
            marqueeRoot.scroll = 0;
            if (needsMarquee && running && visible && width > 0)
                marqueeAnim.start();
        }

        onTextChanged: Qt.callLater(restartMarquee)
        onWidthChanged: Qt.callLater(restartMarquee)
        onNeedsMarqueeChanged: Qt.callLater(restartMarquee)
        onRunningChanged: Qt.callLater(restartMarquee)
        Component.onCompleted: Qt.callLater(restartMarquee)
    }
}
