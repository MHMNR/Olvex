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
import "cat"

Item {
    id: root

    anchors.fill: parent

    required property var lock
    required property var pam
    required property var screen

    readonly property string userName: Paths.home.split("/").pop() || "user"
    readonly property bool hasActiveMedia: !!Players.active && Players.active.playbackStatus !== "Stopped"
    readonly property bool isPlaying: Players.active !== null && Players.activeIsPlaying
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
        root.blurActive ? Math.min(1.0, root.elementOpacity * 0.64) : root.elementOpacity
    )

    readonly property bool isTransitioning: entranceAnim.running || exitAnim.running
    property bool morphReady: false
    property bool canMorphClock: false
    property bool entranceStarted: false
    property real morphDx: 0
    property real morphDy: -20
    property real morphScale: 0.95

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

    component BlurPlate: StyledClippingRect {
        id: plate
        required property Item targetItem
        property real plateRadius: targetItem ? targetItem.radius : Tokens.rounding.large
        property real motionOffset: targetItem && targetItem.motionOffset !== undefined ? targetItem.motionOffset : 0

        anchors.fill: parent
        radius: plateRadius
        visible: root.blurActive
        color: "transparent"

        ShaderEffectSource {
            anchors.fill: parent
            sourceItem: root.blurActive ? root.lock.blurredWallpaper : null
            sourceRect: {
                if (!root.blurActive || !root.lock || !root.lock.rootItem || !plate.targetItem)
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

    component CommandPowerPill: Item {
        id: pBtn
        required property string iconName
        required property string label
        required property var command
        property bool destructive: false

        implicitWidth: pHov.hovered ? pRow.implicitWidth + 20 : 30
        implicitHeight: 30

        Behavior on implicitWidth {
            NumberAnimation { duration: 400; easing.type: Easing.OutQuint }
        }

        StyledRect {
            anchors.fill: parent
            radius: height / 2
            color: {
                if (pBtn.destructive && pHov.hovered)
                    return Colours.palette.m3errorContainer;
                if (pHov.hovered)
                    return Colours.palette.m3primary;
                return Qt.alpha(Colours.palette.m3onSurface, 0.08);
            }
            Behavior on color { CAnim {} }

            StateLayer {
                radius: parent.radius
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
                    iconPointSize: 15
                    color: (pBtn.destructive && pHov.hovered)
                        ? Colours.palette.m3onErrorContainer
                        : (pHov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant)
                    Behavior on color { CAnim {} }
                }

                Item {
                    width: pHov.hovered ? pLabel.implicitWidth : 0
                    height: 30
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

    property bool showNotifDrawer: false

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
            PauseAnimation { duration: 70 }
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

    // ── Centerpiece: Raycast / Spotlight-Style Command Bar ───────────────────
    Item {
        id: commandBar
        z: 20
        anchors.centerIn: parent
        width: Math.min(540, parent.width - Tokens.padding.large * 2)
        implicitHeight: cmdCol.implicitHeight + Tokens.padding.normal * 2
        height: implicitHeight
        property real radius: 28
        property real motionOffset: cmdTrans.y
        opacity: 0
        transform: Translate { id: cmdTrans; y: 28 }

        BlurPlate {
            targetItem: commandBar
            plateRadius: commandBar.radius
        }

        Rectangle {
            anchors.fill: parent
            radius: commandBar.radius
            color: root.barSurfaceColor
            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
        }

        ColumnLayout {
            id: cmdCol
            anchors.fill: parent
            anchors.margins: Tokens.padding.normal
            spacing: Tokens.spacing.small

            // Inner Command Input Row
            StyledRect {
                id: cmdInputRow
                Layout.fillWidth: true
                implicitHeight: 54
                radius: height / 2
                color: passInputHover.hovered
                    ? Qt.alpha(Colours.palette.m3surfaceContainerHighest, root.blurActive ? Math.min(1.0, root.elementOpacity * 0.72) : Math.min(1.0, root.elementOpacity * 0.92))
                    : Qt.alpha(Colours.palette.m3surfaceContainerHigh, root.blurActive ? Math.min(1.0, root.elementOpacity * 0.58) : Math.min(1.0, root.elementOpacity * 0.85))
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
                    anchors.leftMargin: 9
                    anchors.rightMargin: 9
                    spacing: Tokens.spacing.smaller

                    // Inline User Chip
                    StyledRect {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: chipRow.implicitWidth + Tokens.padding.smaller * 2
                        radius: height / 2
                        color: Qt.alpha(Colours.palette.m3surfaceContainerHighest, root.blurActive ? 0.68 : 0.92)

                        RowLayout {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 6

                            StyledClippingRect {
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                radius: 12
                                color: Colours.palette.m3secondaryContainer

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    visible: cmdAvatar.status !== Image.Ready
                                    text: "person"
                                    iconPointSize: 14
                                    color: Colours.palette.m3onSecondaryContainer
                                }

                                CachingImage {
                                    id: cmdAvatar
                                    anchors.fill: parent
                                    path: `${Paths.home}/.face`
                                    sourceSize: Qt.size(48, 48)
                                }
                            }

                            StyledText {
                                text: root.userName
                                color: Colours.palette.m3onSurface
                                textPointSize: Tokens.font.size.small
                                font.weight: Font.DemiBold
                                rightPadding: 2
                            }
                        }
                    }

                    // M3 Expressive Password Dots Input
                    InputField {
                        id: inputField
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        pam: root.pam
                    }

                    // Fingerprint / Verify Button
                    StyledRect {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: 16
                        color: "transparent"

                        HoverHandler {
                            id: fpHov
                            cursorShape: root.pam.fprint.available ? Qt.PointingHandCursor : Qt.ArrowCursor
                        }

                        StateLayer {
                            radius: 16
                            interactive: root.pam.fprint.available
                            color: Colours.palette.m3primary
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
                                if (root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries)
                                    return "fingerprint_off";
                                if (root.pam.fprint.active || root.pam.fprint.available)
                                    return "fingerprint";
                                return "lock";
                            }
                            color: root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries
                                ? Colours.palette.m3error
                                : Colours.palette.m3primary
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

                    // Unlock Pill Button
                    StyledRect {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: unlockRow.implicitWidth + Tokens.padding.normal * 2
                        radius: 18
                        color: root.pam.buffer ? Colours.palette.m3primary : Colours.palette.m3primaryContainer
                        Behavior on color { CAnim {} }

                        StateLayer {
                            radius: 18
                            color: root.pam.buffer ? Colours.palette.m3onPrimary : Colours.palette.m3onPrimaryContainer
                            onClicked: root.pam.submit()
                        }

                        Row {
                            id: unlockRow
                            anchors.centerIn: parent
                            spacing: 5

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

            // Optional expandable notifications panel inside Command Bar
            StyledClippingRect {
                id: notifDrawer
                Layout.fillWidth: true
                Layout.preferredHeight: root.showNotifDrawer
                    ? (Notifs.notClosed.length > 0 && !GlobalConfig.lock.hideNotifs ? Math.min(220, Notifs.notClosed.length * 70 + 16) : 56)
                    : 0
                visible: Layout.preferredHeight > 2
                radius: Tokens.rounding.normal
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

            // Command Footer: Inline Power Pills + Status
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                Layout.topMargin: 2
                spacing: Tokens.spacing.small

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
                        iconName: Config.powermenu.icons.shutdown || "power_settings_new"
                        label: qsTr("Power")
                        command: Config.powermenu.commands.shutdown || ["systemctl", "poweroff"]
                        destructive: true
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34

                    // Mini Cat Peek (when no media active)
                    StyledClippingRect {
                        anchors.centerIn: parent
                        visible: !root.hasActiveMedia
                        width: Math.min(220, Math.max(80, parent.width - 8))
                        height: 34
                        radius: 17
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

                    // Normal Media Pill (thumbnail, title, 3 buttons, visualizer; morphs via mediaOverlay)
                    StyledClippingRect {
                        id: cmdMiniMediaPill
                        anchors.centerIn: parent
                        visible: root.hasActiveMedia
                        width: Math.min(248, Math.max(160, parent.width - 8))
                        height: 34
                        radius: 17
                        color: root.barSurfaceColor
                        border.width: 0
                        opacity: mediaOverlay.morphProgress > 0.001 ? 0 : 1

                        Behavior on color { CAnim {} }

                        // Thumbnail Ambient Glow (matches expanded card)
                        ShaderEffect {
                            anchors.fill: parent
                            z: 0
                            visible: root.hasActiveMedia
                            property color uAccentColor: Players.musicVisualizerAccent
                            property vector2d uLightPos: Qt.vector2d(17, 17)
                            property vector2d uSize: Qt.vector2d(cmdMiniMediaPill.width, cmdMiniMediaPill.height)
                            property real uRadius: cmdMiniMediaPill.radius
                            fragmentShader: Quickshell.shellPath("assets/shaders/music_pill_glow.frag.qsb")
                        }

                        // Background Neon Wave Visualizer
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
                            id: cmdMediaHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        StateLayer {
                            z: 2
                            radius: 17
                            color: Players.musicOnSurfaceColor
                            onClicked: mediaOverlay.toggle(cmdMiniMediaPill, commandBar)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 5
                            anchors.rightMargin: 5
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

                Row {
                    spacing: 8

                    readonly property string statusStr: UPower.displayDevice.isLaptopBattery
                        ? `${Math.round(UPower.displayDevice.percentage * 100)}%`
                        : ""

                    StyledText {
                        id: footerStatusTxt
                        anchors.verticalCenter: parent.verticalCenter
                        visible: text !== ""
                        text: parent.statusStr
                        textPointSize: Math.max(10, Tokens.font.size.small - 1)
                        font.family: Tokens.font.family.mono
                        font.weight: Font.Medium
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    // Animated Bluetooth Icon(s)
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

                    MaterialIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Network.ethernetConnected
                        text: "settings_ethernet"
                        iconPointSize: 15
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

                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22

                        StateLayer {
                            radius: 11
                            color: Colours.palette.m3onSurface
                            onClicked: root.showNotifDrawer = !root.showNotifDrawer
                        }

                        BellLottieIcon {
                            anchors.centerIn: parent
                            size: 17
                            muted: Notifs.dnd
                            color: (Notifs.notClosed.length > 0 && !Notifs.dnd && !GlobalConfig.lock.hideNotifs)
                                ? Colours.palette.m3primary
                                : Colours.palette.m3onSurfaceVariant
                            activeMutedColor: Colours.palette.m3error
                        }

                        Rectangle {
                            visible: !GlobalConfig.lock.hideNotifs && Notifs.notClosed.length > 0 && !Notifs.dnd && !root.showNotifDrawer
                            width: 6
                            height: 6
                            radius: 3
                            color: Colours.palette.m3primary
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 2
                            anchors.rightMargin: 2
                        }
                    }
                }
            }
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
