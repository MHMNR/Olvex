import QtQuick
import QtQuick.Layouts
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

    readonly property bool hasActiveMedia: !!Players.active && Players.active.playbackStatus !== "Stopped"
    readonly property bool isPlaying: Players.active !== null && Players.activeIsPlaying
    property bool notifsExpanded: false
    property bool morphReady: false
    property bool canMorphClock: false
    property bool entranceStarted: false
    property real morphDx: 0
    property real morphDy: -24
    property real morphScale: 1.0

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

    component CurtainPowerTile: Item {
        id: tileBtn
        required property string iconName
        required property string label
        required property var command
        required property string hue

        readonly property bool isHovered: tileMouse.containsMouse
        property real weight: isHovered ? 1.65 : 1.0

        Behavior on weight {
            NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
        }

        property real targetGlowX: width / 2
        property real targetGlowY: height / 2
        property real glowX: targetGlowX
        property real glowY: targetGlowY

        Behavior on glowX { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
        Behavior on glowY { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }

        readonly property color accentColor: Colours.palette[`m3${tileBtn.hue.toLowerCase()}`] || Colours.palette.m3primary

        StyledClippingRect {
            id: tileSurface
            anchors.fill: parent
            radius: tileBtn.isHovered ? Tokens.rounding.normal : Tokens.rounding.small
            color: tileBtn.isHovered
                ? Qt.alpha(tileBtn.accentColor, Colours.light ? 0.20 : 0.25)
                : Colours.palette.m3surfaceContainerHigh
            scale: tileMouse.pressed ? 0.95 : 1.0

            Behavior on color { CAnim {} }
            Behavior on radius { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            ShaderEffect {
                anchors.fill: parent
                opacity: tileBtn.isHovered ? 1.0 : 0.0
                visible: opacity > 0.005

                Behavior on opacity {
                    NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                }

                property color uAccentColor: tileBtn.accentColor
                property vector2d uLightPos: Qt.vector2d(tileBtn.glowX, tileBtn.glowY)
                property vector2d uSize: Qt.vector2d(tileSurface.width, tileSurface.height)
                property real uRadius: tileSurface.radius

                fragmentShader: Quickshell.shellPath("assets/shaders/powermenu_glow.frag.qsb")
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 2

                MaterialIcon {
                    Layout.alignment: Qt.AlignHCenter
                    text: tileBtn.iconName
                    color: tileBtn.isHovered ? tileBtn.accentColor : Colours.palette.m3onSurfaceVariant
                    iconPointSize: tileBtn.isHovered ? 19 : 17
                    animate: true

                    Behavior on color { CAnim {} }
                    Behavior on iconPointSize { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: tileBtn.label
                    color: tileBtn.isHovered ? tileBtn.accentColor : Colours.palette.m3onSurfaceVariant
                    textPointSize: Math.max(9, Tokens.font.size.small - 2)
                    font.weight: Font.Bold
                    font.letterSpacing: tileBtn.isHovered ? 1.1 : 0.2
                    opacity: tileBtn.isHovered ? 1.0 : 0.78

                    Behavior on color { CAnim {} }
                    Behavior on font.letterSpacing { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                }
            }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: mouse => {
                tileBtn.targetGlowX = mouse.x;
                tileBtn.targetGlowY = mouse.y;
            }
            onEntered: {
                tileBtn.targetGlowX = tileMouse.mouseX;
                tileBtn.targetGlowY = tileMouse.mouseY;
            }
            onExited: {
                tileBtn.targetGlowX = tileBtn.width / 2;
                tileBtn.targetGlowY = tileBtn.height / 2;
            }
            onClicked: root.executePower(tileBtn.command)
        }
    }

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
        if (event.key === Qt.Key_Escape && root.notifsExpanded) {
            root.notifsExpanded = false;
            return;
        }
        if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return)
            inputField.placeholder.animate = false;
        root.pam.handleKey(event);
    }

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
                root.notifsExpanded = false;
                entranceAnim.stop();
                root.canMorphClock = root.prepareClockMorph();
                exitAnim.start();
            } else if (root.lock && root.lock.locked) {
                exitAnim.stop();
                root.morphReady = false;
                root.canMorphClock = false;
                root.entranceStarted = false;
                LockState.lockClockVisible = false;
                lockClock.x = 0;
                lockClock.y = 0;
                lockClock.scale = 1.0;
                lockClock.opacity = 1.0;
                curtainTrans.x = 0;
                curtainPanel.scale = 1.0;
                curtainPanel.opacity = 1;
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
            PauseAnimation { duration: 40 }
            ParallelAnimation {
                NumberAnimation {
                    target: curtainTrans; property: "x"; from: curtainPanel.width; to: 0
                    duration: 520
                    easing: Tokens.anim.emphasizedDecel
                }
                NumberAnimation {
                    target: curtainPanel; property: "opacity"; from: 0; to: 1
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

        NumberAnimation {
            target: curtainTrans; property: "x"; to: 96
            duration: 300
            easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
        }

        NumberAnimation {
            target: curtainPanel; property: "scale"; to: 0.97
            duration: 300
            easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
        }

        NumberAnimation {
            target: curtainPanel; property: "opacity"; to: 0
            duration: 250
            easing.type: Easing.BezierSpline; easing.bezierCurve: [0.4, 0.0, 0.2, 1.0, 1, 1]
        }
    }

    // Outside click dismisses expanded media card or notifications
    MouseArea {
        anchors.fill: parent
        z: 10
        enabled: root.notifsExpanded
        onClicked: {
            root.notifsExpanded = false;
        }
    }

    // ── Left Open Visual Stage: SharedClock + System Caption ─────────────────
    Item {
        id: leftStage
        z: 15
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: curtainPanel.left

        Item {
            id: clockSlot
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
                    const _dep = x + y + width + height + scale + clockSlot.x + clockSlot.y + leftStage.x + leftStage.y + root.x + root.y;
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
    }

    // ── Right Full-Height Frosted Glass Curtain (Zero Border) ────────────────
    Item {
        id: curtainPanel
        z: 20
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: Math.max(400, Math.min(560, Math.round(parent.width * 0.42)))
        opacity: 0
        transform: Translate { id: curtainTrans; x: curtainPanel.width }

        ShaderEffectSource {
            anchors.fill: parent
            visible: root.blurActive
            sourceItem: root.blurActive ? root.lock.blurredWallpaper : null
            sourceRect: {
                if (!root.blurActive || !root.lock || !root.lock.rootItem)
                    return Qt.rect(0, 0, 0, 0);
                const _track = curtainTrans.x + curtainPanel.x + curtainPanel.width + curtainPanel.height;
                const pt = curtainPanel.mapToItem(root.lock.rootItem, 0, 0);
                if (!pt || pt.x === undefined || pt.y === undefined || Number.isNaN(pt.x) || Number.isNaN(pt.y))
                    return Qt.rect(0, 0, 0, 0);
                const s = (root.lock && root.lock.uiScale !== undefined) ? root.lock.uiScale : 1.0;
                return Qt.rect(
                    Math.max(0, pt.x * s),
                    Math.max(0, pt.y * s),
                    curtainPanel.width * s,
                    curtainPanel.height * s
                );
            }
            live: true
            smooth: true
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(
                Colours.palette.m3surfaceContainerLow,
                root.blurActive ? Math.min(1.0, root.elementOpacity * 0.72) : root.elementOpacity
            )
            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
        }

        // Curtain-area click outside card dismisses expanded media card / notifications
        MouseArea {
            anchors.fill: parent
            z: 0
            enabled: root.notifsExpanded
            onClicked: {
                root.notifsExpanded = false;
            }
        }

        // Morphing Notification Pill -> Card (expands in place over top of curtain)
        StyledClippingRect {
            id: curtainNotifPill
            z: 5
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.topMargin: Tokens.padding.large * 2
            anchors.leftMargin: Tokens.padding.large * 2

            readonly property bool hasNotifs: !GlobalConfig.lock.hideNotifs && Notifs.notClosed.length > 0
            readonly property real compactW: notifBtnRow.implicitWidth + Tokens.padding.normal * 2
            readonly property real expandedW: Math.min(380, curtainPanel.width - Tokens.padding.large * 4)
            readonly property real expandedH: hasNotifs ? Math.min(320, Math.max(120, Notifs.notClosed.length * 72 + 56)) : 104

            width: compactW
            height: 32
            radius: 16
            color: notifHover.hovered ? Colours.palette.m3surfaceContainerHigh : Colours.palette.m3surfaceContainer
            state: root.notifsExpanded ? "expanded" : "compact"

            states: [
                State {
                    name: "compact"
                    PropertyChanges {
                        target: curtainNotifPill
                        width: curtainNotifPill.compactW
                        height: 32
                        radius: 16
                        color: notifHover.hovered ? Colours.palette.m3surfaceContainerHigh : Colours.palette.m3surfaceContainer
                    }
                    PropertyChanges {
                        target: notifListWrap
                        opacity: 0
                        y: 48
                    }
                },
                State {
                    name: "expanded"
                    PropertyChanges {
                        target: curtainNotifPill
                        width: curtainNotifPill.expandedW
                        height: curtainNotifPill.expandedH
                        radius: 22
                        color: Colours.palette.m3surfaceContainerHigh
                    }
                    PropertyChanges {
                        target: notifListWrap
                        opacity: 1
                        y: 38
                    }
                }
            ]

            transitions: [
                Transition {
                    from: "compact"
                    to: "expanded"
                    ParallelAnimation {
                        NumberAnimation {
                            target: curtainNotifPill
                            properties: "width,height"
                            duration: 420
                            easing: Tokens.anim.legacyMorphSpatial
                        }
                        NumberAnimation {
                            target: curtainNotifPill
                            property: "radius"
                            duration: 315
                            easing: Tokens.anim.legacyMorphSpatial
                        }
                        ColorAnimation {
                            target: curtainNotifPill
                            duration: Tokens.anim.durations.normal
                        }
                        SequentialAnimation {
                            PauseAnimation { duration: 120 }
                            NumberAnimation {
                                target: notifListWrap
                                properties: "opacity,y"
                                duration: 300
                                easing: Tokens.anim.emphasizedDecel
                            }
                        }
                    }
                },
                Transition {
                    from: "expanded"
                    to: "compact"
                    ParallelAnimation {
                        NumberAnimation {
                            target: curtainNotifPill
                            properties: "width,height"
                            duration: 380
                            easing.type: Easing.OutBack
                            easing.overshoot: 0.65
                        }
                        NumberAnimation {
                            target: curtainNotifPill
                            property: "radius"
                            duration: 296
                            easing: Tokens.anim.legacyMorphSpatial
                        }
                        ColorAnimation {
                            target: curtainNotifPill
                            duration: Tokens.anim.durations.normal
                        }
                        NumberAnimation {
                            target: notifListWrap
                            property: "opacity"
                            to: 0
                            duration: 120
                            easing: Tokens.anim.legacyMorphSpatial
                        }
                        NumberAnimation {
                            target: notifListWrap
                            property: "y"
                            to: 48
                            duration: 120
                            easing: Tokens.anim.legacyMorphSpatial
                        }
                    }
                }
            ]

            Item {
                id: notifPillHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 32

                HoverHandler {
                    id: notifHover
                    cursorShape: Qt.PointingHandCursor
                }

                StateLayer {
                    radius: curtainNotifPill.radius
                    color: Colours.palette.m3onSurface
                    onClicked: root.notifsExpanded = !root.notifsExpanded
                }

                Row {
                    id: notifBtnRow
                    x: Tokens.padding.normal
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    BellLottieIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 17
                        muted: Notifs.dnd
                        color: (!GlobalConfig.lock.hideNotifs && Notifs.notClosed.length > 0 && !Notifs.dnd)
                            ? Colours.palette.m3primary
                            : Colours.palette.m3onSurfaceVariant
                        activeMutedColor: Colours.palette.m3error
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: GlobalConfig.lock.hideNotifs
                            ? qsTr("Notifications hidden")
                            : (Notifs.notClosed.length > 0
                                ? qsTr("%1 Notifications").arg(Notifs.notClosed.length)
                                : qsTr("No notifications"))
                        color: Colours.palette.m3onSurfaceVariant
                        textPointSize: Math.max(10, Tokens.font.size.small - 1)
                        font.weight: Font.Medium
                    }
                }
            }

            Item {
                id: notifListWrap
                x: 8
                y: 48
                width: curtainNotifPill.width - 16
                height: Math.max(0, curtainNotifPill.height - 46)
                opacity: 0
                visible: opacity > 0.01

                StyledText {
                    anchors.centerIn: parent
                    visible: !curtainNotifPill.hasNotifs
                    text: GlobalConfig.lock.hideNotifs ? qsTr("Unlock to view notifications") : qsTr("No notifications")
                    color: Colours.palette.m3onSurfaceVariant
                    textPointSize: Tokens.font.size.small
                }

                StyledListView {
                    anchors.fill: parent
                    visible: curtainNotifPill.hasNotifs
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
        }

        ColumnLayout {
            z: 1
            anchors.fill: parent
            anchors.margins: Tokens.padding.large * 2
            spacing: Tokens.spacing.large

            // Top Curtain Status Strip (left reserved for floating curtainNotifPill)
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.normal

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                }

                Row {
                    spacing: 8

                    // Animated Bluetooth Icon(s)
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Bluetooth.defaultAdapter !== null
                        width: visible ? splitBtRow.implicitWidth : 0
                        height: 18

                        Row {
                            id: splitBtRow
                            anchors.centerIn: parent
                            spacing: 2
                            readonly property var connectedDevices: Bluetooth.devices.values.filter(d => d.state !== BluetoothDeviceState.Disconnected) // qmllint disable unresolved-type

                            BluetoothLottieIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: splitBtRow.connectedDevices.length === 0
                                size: 17
                                connected: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                                color: Colours.palette.m3onSurfaceVariant
                                disabledColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                            }

                            Repeater {
                                model: ScriptModel {
                                    values: splitBtRow.connectedDevices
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

                    MaterialIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Network.ethernetConnected
                        text: "settings_ethernet"
                        iconPointSize: 16
                        color: Colours.palette.m3primary
                    }

                    WifiLottieIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !Network.ethernetConnected
                        size: 18
                        wifiEnabled: Nmcli.wifiEnabled
                        connected: Boolean(Nmcli.active)
                        signalStrength: (Nmcli.active?.strength ?? 0) / 100.0
                        color: Nmcli.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                        disabledColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                    }

                    BatteryLottieIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: UPower.displayDevice.isLaptopBattery
                        size: 18
                        level: UPower.displayDevice.percentage
                        charging: [
                            UPowerDeviceState.Charging,
                            UPowerDeviceState.FullyCharged,
                            UPowerDeviceState.PendingCharge
                        ].includes(UPower.displayDevice.state)
                        color: (!UPower.onBattery || UPower.displayDevice.percentage > 0.2)
                            ? Colours.palette.m3onSurfaceVariant
                            : Colours.palette.m3error
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: UPower.displayDevice.isLaptopBattery
                        text: `${Math.round(UPower.displayDevice.percentage * 100)}%`
                        color: Colours.palette.m3onSurface
                        font.family: Tokens.font.family.mono
                        textPointSize: Tokens.font.size.small
                        font.weight: Font.Medium
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Centered User Identity & Recessed Password Trough
            ColumnLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: 380
                Layout.alignment: Qt.AlignHCenter
                spacing: Tokens.spacing.large

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.normal

                    // 96px Spinning Cookie Avatar (like Card style)
                    Item {
                        id: avatarHost
                        Layout.preferredWidth: 96
                        Layout.preferredHeight: 96
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 96
                        implicitHeight: 96

                        property real spin: 0

                        Timer {
                            id: spinTimer
                            interval: 33
                            repeat: true
                            running: root.visible && (!root.lock || (root.lock.contentReady && !root.lock.unlocking)) && !entranceAnim.running && !exitAnim.running && (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) > 0.0
                            onTriggered: {
                                avatarHost.spin = (avatarHost.spin <= 0.6) ? 360 : (avatarHost.spin - 0.6);
                            }
                        }

                        MaterialShape {
                            id: avatarRing
                            anchors.fill: parent
                            z: 0
                            implicitSize: 96
                            shape: MaterialShape.Cookie12Sided
                            color: Colours.layer(Colours.palette.m3primaryContainer, 1)
                            rotation: avatarHost.spin
                        }

                        Item {
                            id: avatarMaskWrap
                            anchors.fill: parent
                            visible: false
                            z: 0
                            layer.enabled: true

                            MaterialShape {
                                anchors.fill: parent
                                implicitSize: 96
                                shape: MaterialShape.Cookie12Sided
                                color: "white"
                                rotation: avatarHost.spin
                            }
                        }

                        Item {
                            id: avatarFallback
                            anchors.fill: parent
                            visible: splitAvatar.status !== Image.Ready
                            z: 1
                            layer.enabled: true
                            layer.effect: Mask {
                                maskSource: avatarMaskWrap
                            }

                            MaterialShape {
                                anchors.centerIn: parent
                                implicitSize: 72
                                shape: MaterialShape.Circle
                                color: Qt.alpha(Colours.palette.m3surface, 0.2)
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "person"
                                color: Colours.palette.m3onSurfaceVariant
                                iconPointSize: 36
                            }
                        }

                        CachingImage {
                            id: splitAvatar
                            anchors.fill: parent
                            z: 1
                            path: `${Paths.home}/.face`
                            sourceSize: Qt.size(192, 192)
                            layer.enabled: true
                            layer.effect: Mask {
                                maskSource: avatarMaskWrap
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        StyledText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: root.userName
                            color: Colours.palette.m3onSurface
                            textPointSize: Tokens.font.size.extraLarge
                            font.weight: Font.Bold
                        }

                        StyledText {
                            id: splitHint
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter

                            readonly property bool isError: root.pam.state === "error" || root.pam.state === "fail"
                                || root.pam.fprintState === "error" || root.pam.fprintState === "fail"

                            text: {
                                const p = root.pam;
                                if (p.fprintState === "error") return qsTr("FP Error: %1").arg(p.fprint.message);
                                if (p.state === "error") return qsTr("Error: %1").arg(p.passwd.message);
                                if (p.lockMessage) return p.lockMessage;
                                if (p.state === "fail") return p.fprint.available ? qsTr("Incorrect password. Try fingerprint.") : qsTr("Incorrect password. Try again.");
                                if (p.fprintState === "fail") return qsTr("Fingerprint not recognized.");
                                return p.fprint.available ? qsTr("Enter password or touch sensor") : qsTr("Enter password to unlock");
                            }

                            color: isError ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                            textPointSize: Tokens.font.size.small
                            elide: Text.ElideRight

                            Connections {
                                target: root.pam
                                function onFlashMsg() { splitFlash.restart() }
                            }

                            SequentialAnimation {
                                id: splitFlash
                                loops: 2
                                NumberAnimation { target: splitHint; property: "opacity"; to: 0.2; duration: 80 }
                                NumberAnimation { target: splitHint; property: "opacity"; to: 1.0; duration: 80 }
                            }
                        }
                    }
                }

                // Recessed Password Trough
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: 50
                    radius: 25
                    color: splitPassHover.hovered
                        ? Qt.alpha(Colours.palette.m3surfaceContainerHighest, 0.80)
                        : Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.68)
                    Behavior on color { CAnim {} }

                    HoverHandler {
                        id: splitPassHover
                        cursorShape: Qt.IBeamCursor
                    }

                    TapHandler {
                        onTapped: root.forceActiveFocus()
                        cursorShape: Qt.IBeamCursor
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 7
                        spacing: Tokens.spacing.small

                        Item {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "lock"
                                iconPointSize: 18
                                color: Colours.palette.m3onSurfaceVariant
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
                            Layout.fillHeight: true
                            pam: root.pam
                        }

                        StyledRect {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: 18
                            color: root.pam.buffer ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.12)

                            StateLayer {
                                radius: 18
                                color: root.pam.buffer ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                onClicked: root.pam.submit()
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "arrow_forward"
                                iconPointSize: 18
                                color: root.pam.buffer ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                            }
                        }
                    }
                }

                // Fingerprint Ready Chip
                StyledRect {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.pam.fprint.available
                    implicitWidth: fpRow.implicitWidth + Tokens.padding.normal * 2
                    implicitHeight: 30
                    radius: 15
                    color: fpChipHov.hovered ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh

                    HoverHandler {
                        id: fpChipHov
                        cursorShape: Qt.PointingHandCursor
                    }

                    StateLayer {
                        radius: 15
                        color: Colours.palette.m3primary
                        onClicked: root.pam.fprint.checkAvail()
                    }

                    Row {
                        id: fpRow
                        anchors.centerIn: parent
                        spacing: 6

                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries ? "fingerprint_off" : "fingerprint"
                            iconPointSize: 17
                            color: root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries
                                ? Colours.palette.m3error
                                : Colours.palette.m3primary
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries
                                ? qsTr("Fingerprint disabled")
                                : qsTr("Fingerprint ready")
                            color: Colours.palette.m3onSurfaceVariant
                            textPointSize: Math.max(10, Tokens.font.size.small - 1)
                            font.weight: Font.Medium
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Bottom Curtain Footer: MediaMorphOverlay Pill->Card + 4-Way Power Bar
            ColumnLayout {
                id: curtainFooter
                Layout.fillWidth: true
                Layout.maximumWidth: 360
                Layout.alignment: Qt.AlignHCenter
                spacing: Tokens.spacing.large * 2

                // Direct Media / Cat Card
                StyledClippingRect {
                    id: mediaCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 164
                    radius: 24
                    color: Qt.alpha(Colours.palette.m3surfaceContainer, root.elementOpacity)
                    border.width: 0

                    Media {
                        lock: root.lock
                    }
                }

                // 4-Way Power Bar (Card-style accordion + cursor radial glow)
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: 60
                    radius: Tokens.rounding.normal
                    color: Colours.palette.m3surfaceContainer

                    Row {
                        id: powerBarRow
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 6

                        readonly property real totalWeight: sleepTile.weight + rebootTile.weight + logoutTile.weight + shutdownTile.weight

                        CurtainPowerTile {
                            id: sleepTile
                            height: powerBarRow.height
                            width: ((powerBarRow.width - 3 * powerBarRow.spacing) / powerBarRow.totalWeight) * weight
                            iconName: Config.powermenu.icons.suspend || "bedtime"
                            label: qsTr("Sleep")
                            command: Config.powermenu.commands.suspend || ["systemctl", "suspend"]
                            hue: "Primary"
                        }
                        CurtainPowerTile {
                            id: rebootTile
                            height: powerBarRow.height
                            width: ((powerBarRow.width - 3 * powerBarRow.spacing) / powerBarRow.totalWeight) * weight
                            iconName: Config.powermenu.icons.reboot || "restart_alt"
                            label: qsTr("Reboot")
                            command: Config.powermenu.commands.reboot || ["systemctl", "reboot"]
                            hue: "Secondary"
                        }
                        CurtainPowerTile {
                            id: logoutTile
                            height: powerBarRow.height
                            width: ((powerBarRow.width - 3 * powerBarRow.spacing) / powerBarRow.totalWeight) * weight
                            iconName: Config.powermenu.icons.logout || "logout"
                            label: qsTr("Logout")
                            command: Config.powermenu.commands.logout || ["loginctl", "terminate-user", ""]
                            hue: "Tertiary"
                        }
                        CurtainPowerTile {
                            id: shutdownTile
                            height: powerBarRow.height
                            width: ((powerBarRow.width - 3 * powerBarRow.spacing) / powerBarRow.totalWeight) * weight
                            iconName: Config.powermenu.icons.shutdown || "power_settings_new"
                            label: qsTr("Off")
                            command: Config.powermenu.commands.shutdown || ["systemctl", "poweroff"]
                            hue: "Error"
                        }
                    }
                }
            }
        }
    }
}
