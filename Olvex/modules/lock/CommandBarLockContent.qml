import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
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

    readonly property color barSurfaceColor: Qt.alpha(
        Colours.palette.m3surfaceContainerLow,
        root.blurActive ? Math.min(1.0, root.elementOpacity * 0.64) : root.elementOpacity
    )

    readonly property bool isTransitioning: entranceAnim.running || exitAnim.running
    property bool morphReady: false
    property bool entranceStarted: false
    property real morphDx: 0
    property real morphDy: -24
    property real morphScale: 1.0

    function executePower(cmd) {
        if (Array.isArray(cmd) && cmd.length > 0)
            Quickshell.execDetached(cmd);
        else if (typeof cmd === "string" && cmd.length > 0)
            Quickshell.execDetached(["sh", "-c", cmd]);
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
        root.morphDy = -24;
        root.morphScale = 1.0;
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

        implicitWidth: pRow.implicitWidth + Tokens.padding.normal * 2
        implicitHeight: 28

        StyledRect {
            anchors.fill: parent
            radius: height / 2
            color: {
                if (pBtn.destructive && pHov.hovered)
                    return Colours.palette.m3errorContainer;
                if (pHov.hovered)
                    return Colours.palette.m3surfaceContainerHigh;
                return Colours.palette.m3surfaceContainer;
            }
            Behavior on color { CAnim {} }

            StateLayer {
                radius: parent.radius
                color: (pBtn.destructive && pHov.hovered) ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                onClicked: root.executePower(pBtn.command)
            }

            HoverHandler {
                id: pHov
                cursorShape: Qt.PointingHandCursor
            }

            Row {
                id: pRow
                anchors.centerIn: parent
                spacing: 5

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pBtn.iconName
                    iconPointSize: 14
                    color: (pBtn.destructive && pHov.hovered)
                        ? Colours.palette.m3onErrorContainer
                        : (pHov.hovered ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant)
                    Behavior on color { CAnim {} }
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pBtn.label
                    textPointSize: Math.max(10, Tokens.font.size.small - 1)
                    font.weight: Font.Medium
                    color: (pBtn.destructive && pHov.hovered)
                        ? Colours.palette.m3onErrorContainer
                        : (pHov.hovered ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant)
                    Behavior on color { CAnim {} }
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
        if (event.key === Qt.Key_Escape && (notifDrawer.visible || mediaPill.expanded)) {
            root.showNotifDrawer = false;
            mediaPill.expanded = false;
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
        root.prepareClockMorph();
        lockClock.x = root.morphDx;
        lockClock.y = root.morphDy;
        lockClock.scale = root.morphScale;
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
                root.showNotifDrawer = false;
                mediaPill.expanded = false;
                entranceAnim.stop();
                root.prepareClockMorph();
                exitAnim.start();
            } else if (root.lock && root.lock.locked) {
                exitAnim.stop();
                root.morphReady = false;
                root.entranceStarted = false;
                LockState.lockClockVisible = false;
                lockClock.x = 0;
                lockClock.y = 0;
                lockClock.scale = 1.0;
                cmdTrans.y = 0;
                commandBar.opacity = 1;
                commandBar.scale = 1;
                mediaTrans.y = 0;
                mediaSlot.opacity = 1;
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
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 70 }
            ParallelAnimation {
                NumberAnimation {
                    target: cmdTrans; property: "y"; from: 28; to: 0
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: commandBar; property: "scale"; from: 0.94; to: 1.0
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: commandBar; property: "opacity"; from: 0; to: 1
                    duration: Tokens.anim.durations.normal
                    easing: Tokens.anim.standardDecel
                }
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 120 }
            ParallelAnimation {
                NumberAnimation {
                    target: mediaTrans; property: "y"; from: 36; to: 0
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: mediaSlot; property: "opacity"; from: 0; to: 1
                    duration: Tokens.anim.durations.normal
                    easing: Tokens.anim.standardDecel
                }
            }
        }
    }

    ParallelAnimation {
        id: exitAnim

        SequentialAnimation {
            PauseAnimation { duration: 60 }
            ParallelAnimation {
                NumberAnimation {
                    target: lockClock; property: "x"; to: root.morphDx; duration: 780
                    easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: lockClock; property: "y"; to: root.morphDy; duration: 780
                    easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: lockClock; property: "scale"; to: root.morphScale; duration: 780
                    easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1, 1]
                }
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: cmdTrans; property: "y"; to: 28
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standardAccel
            }
            NumberAnimation {
                target: commandBar; property: "scale"; to: 0.94
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standardAccel
            }
            NumberAnimation {
                target: commandBar; property: "opacity"; to: 0
                duration: Tokens.anim.durations.small
                easing: Tokens.anim.standardAccel
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: mediaTrans; property: "y"; to: 36
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standardAccel
            }
            NumberAnimation {
                target: mediaSlot; property: "opacity"; to: 0
                duration: Tokens.anim.durations.small
                easing: Tokens.anim.standardAccel
            }
        }
    }

    // Subtle Wallpaper Scrim
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Colours.palette.m3scrim, 0.30)
    }

    // Dismissal area when notification drawer or media card is open
    MouseArea {
        anchors.fill: parent
        z: 10
        enabled: root.showNotifDrawer || mediaPill.expanded
        onClicked: {
            root.showNotifDrawer = false;
            mediaPill.expanded = false;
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
                radius: 20
                color: passInputHover.hovered
                    ? Qt.alpha(Colours.palette.m3surfaceContainerLowest, root.blurActive ? 0.88 : 0.98)
                    : Qt.alpha(Colours.palette.m3surfaceContainerLowest, root.blurActive ? 0.78 : 0.94)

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
                    anchors.leftMargin: Tokens.padding.small
                    anchors.rightMargin: Tokens.padding.small
                    spacing: Tokens.spacing.small

                    // Inline User Chip
                    StyledRect {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: chipRow.implicitWidth + Tokens.padding.small * 2
                        radius: height / 2
                        color: Colours.palette.m3surfaceContainerHigh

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
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 18
                        color: fpHov.hovered ? Colours.palette.m3surfaceContainerHigh : Colours.palette.m3surfaceContainer

                        HoverHandler {
                            id: fpHov
                            cursorShape: Qt.PointingHandCursor
                        }

                        StateLayer {
                            radius: 18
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

                Item { Layout.fillWidth: true }

                Row {
                    spacing: 8

                    readonly property bool isError: root.pam.state === "error" || root.pam.state === "fail"
                        || root.pam.fprintState === "error" || root.pam.fprintState === "fail"
                    readonly property string statusStr: {
                        if (root.pam.isVerifying) return qsTr("VERIFYING...");
                        if (root.pam.fprintState === "error") return qsTr("FP ERROR");
                        if (root.pam.state === "error") return qsTr("AUTH ERROR");
                        if (root.pam.lockMessage) return root.pam.lockMessage.toUpperCase();
                        if (root.pam.state === "fail") return qsTr("WRONG PASSWORD");
                        if (root.pam.fprintState === "fail") return qsTr("RETRY FINGER");
                        if (UPower.displayDevice.isLaptopBattery)
                            return `${Math.round(UPower.displayDevice.percentage * 100)}%`;
                        return "";
                    }

                    StyledText {
                        id: footerStatusTxt
                        anchors.verticalCenter: parent.verticalCenter
                        visible: text !== ""
                        text: parent.statusStr
                        textPointSize: Math.max(10, Tokens.font.size.small - 1)
                        font.family: Tokens.font.family.mono
                        font.weight: Font.Medium
                        color: parent.isError ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant

                        Connections {
                            target: root.pam
                            function onFlashMsg() { footerFlash.restart() }
                        }

                        SequentialAnimation {
                            id: footerFlash
                            loops: 2
                            NumberAnimation { target: footerStatusTxt; property: "opacity"; to: 0.25; duration: 80 }
                            NumberAnimation { target: footerStatusTxt; property: "opacity"; to: 1.0; duration: 80 }
                        }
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

    // ── Bottom-Left MediaMorphOverlay-Matched Music Pill -> Card ──────────────
    Item {
        id: mediaSlot
        z: 20
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.bottomMargin: Tokens.padding.large * 2
        anchors.leftMargin: Tokens.padding.large * 2
        width: mediaPill.width
        height: mediaPill.height
        visible: opacity > 0.01
        opacity: 0
        transform: Translate { id: mediaTrans; y: 36 }

        LockMediaMorphPill {
            id: mediaPill
            lock: root.lock
            elementOpacity: root.elementOpacity
            blurActive: root.blurActive
            surfaceColor: root.barSurfaceColor
            motionOffset: mediaTrans.y
        }
    }
}
