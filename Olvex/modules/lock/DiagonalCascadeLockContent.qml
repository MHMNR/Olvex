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

    readonly property color cascadeSurface: Qt.alpha(
        Colours.palette.m3surfaceContainerLow,
        root.blurActive ? Math.min(1.0, root.elementOpacity * 0.66) : root.elementOpacity
    )

    readonly property bool hasActiveMedia: !!Players.active && Players.active.playbackStatus !== "Stopped"
    readonly property bool isPlaying: Players.active !== null && Players.activeIsPlaying
    property bool notifsExpanded: false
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

    // ── Safe Frosted Glass Backdrop Plate ────────────────────────────────────
    component BlurPlate: StyledClippingRect {
        id: plate
        required property Item targetItem
        property real plateRadius: targetItem ? targetItem.radius : Tokens.rounding.large
        property real motionOffsetX: 0
        property real motionOffsetY: 0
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
                const _track = plate.motionOffsetX + plate.motionOffsetY + plate.targetItem.x + plate.targetItem.y + plate.targetItem.width + plate.targetItem.height;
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

    // ── Concentric Circular Power Pill (32x32 -> r=16 inside 44px r=22 dock) ──
    component CirclePowerBtn: Item {
        id: cBtn
        required property string iconName
        required property string label
        required property var command
        property bool destructive: false

        implicitWidth: cHov.hovered ? cRow.implicitWidth + 20 : 32
        implicitHeight: 32

        Behavior on implicitWidth {
            NumberAnimation { duration: 400; easing.type: Easing.OutQuint }
        }

        Rectangle {
            id: cBg
            anchors.fill: parent
            radius: 16
            border.width: 0
            border.color: "transparent"
            color: {
                if (cBtn.destructive && cHov.hovered)
                    return Colours.palette.m3errorContainer;
                if (cHov.hovered)
                    return Colours.palette.m3primary;
                return Qt.alpha(Colours.palette.m3onSurface, 0.06);
            }
            Behavior on color { ColorAnimation { duration: 300 } }
        }

        Row {
            id: cRow
            anchors.centerIn: parent
            spacing: cHov.hovered ? 6 : 0
            Behavior on spacing {
                NumberAnimation { duration: 350; easing.type: Easing.OutQuint }
            }

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: cBtn.iconName
                iconPointSize: 16
                animate: true
                color: {
                    if (cBtn.destructive && cHov.hovered)
                        return Colours.palette.m3onErrorContainer;
                    if (cHov.hovered)
                        return Colours.palette.m3onPrimary;
                    return Colours.palette.m3onSurfaceVariant;
                }
                Behavior on color { ColorAnimation { duration: 300 } }
            }

            Item {
                width: cHov.hovered ? cLabel.implicitWidth : 0
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                Behavior on width {
                    NumberAnimation { duration: 350; easing.type: Easing.OutQuint }
                }

                StyledText {
                    id: cLabel
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: cBtn.label
                    textPointSize: Tokens.font.size.small - 1
                    font.weight: cHov.hovered ? Font.Bold : Font.DemiBold
                    font.letterSpacing: 0.8
                    color: (cBtn.destructive && cHov.hovered)
                        ? Colours.palette.m3onErrorContainer
                        : (cHov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface)
                    opacity: cHov.hovered ? 1.0 : 0.0
                    Behavior on opacity {
                        NumberAnimation { duration: 250 }
                    }
                }
            }
        }

        StateLayer {
            radius: 16
            color: (cBtn.destructive && cHov.hovered)
                ? Colours.palette.m3onErrorContainer
                : (cHov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface)
            onClicked: root.executePower(cBtn.command)
        }

        HoverHandler {
            id: cHov
            cursorShape: Qt.PointingHandCursor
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
        if (event.key === Qt.Key_Escape && (root.notifsExpanded || mediaPill.expanded)) {
            root.notifsExpanded = false;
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
                lockClock.x = 0;
                lockClock.y = 0;
                lockClock.scale = 1.0;
                lockClock.opacity = 1.0;
                weatherTrans.y = 0;
                weatherPill.opacity = 1;
                topRightTrans.x = 0;
                topRightStack.opacity = 1;
                bottomLeftTrans.y = 0;
                bottomLeftStack.opacity = 1;
                authTrans.x = 0;
                authCard.opacity = 1;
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
            PauseAnimation { duration: 100 }
            ParallelAnimation {
                NumberAnimation {
                    target: weatherTrans; property: "y"; from: -14; to: 0
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: weatherPill; property: "opacity"; from: 0; to: 1
                    duration: 280
                    easing: Tokens.anim.emphasizedDecel
                }
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 60 }
            ParallelAnimation {
                NumberAnimation {
                    target: topRightTrans; property: "x"; from: 40; to: 0
                    duration: 500
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: topRightStack; property: "opacity"; from: 0; to: 1
                    duration: 320
                    easing: Tokens.anim.emphasizedDecel
                }
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 95 }
            ParallelAnimation {
                NumberAnimation {
                    target: bottomLeftTrans; property: "y"; from: 40; to: 0
                    duration: 500
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: bottomLeftStack; property: "opacity"; from: 0; to: 1
                    duration: 320
                    easing: Tokens.anim.emphasizedDecel
                }
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 130 }
            ParallelAnimation {
                NumberAnimation {
                    target: authTrans; property: "x"; from: 48; to: 0
                    duration: 520
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: authCard; property: "opacity"; from: 0; to: 1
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
                target: weatherTrans; property: "y"; to: -14
                duration: 220; easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: weatherPill; property: "opacity"; to: 0
                duration: 180; easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: topRightTrans; property: "x"; to: 36
                duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: topRightStack; property: "opacity"; to: 0
                duration: 200; easing.type: Easing.OutCubic
            }
            SequentialAnimation {
                PauseAnimation { duration: 20 }
                ParallelAnimation {
                    NumberAnimation {
                        target: bottomLeftTrans; property: "y"; to: 36
                        duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
                    }
                    NumberAnimation {
                        target: bottomLeftStack; property: "opacity"; to: 0
                        duration: 200; easing.type: Easing.OutCubic
                    }
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: 35 }
                ParallelAnimation {
                    NumberAnimation {
                        target: authTrans; property: "x"; to: 44
                        duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
                    }
                    NumberAnimation {
                        target: authCard; property: "opacity"; to: 0
                        duration: 200; easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 10
        enabled: root.notifsExpanded || mediaPill.expanded
        onClicked: {
            root.notifsExpanded = false;
            mediaPill.expanded = false;
        }
    }

    // ── Top-Left Editorial Anchor: Standalone SharedClock + Weather Pill ────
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

    Item {
        id: weatherPill
        z: 15
        anchors.top: clockSlot.bottom
        anchors.left: clockSlot.left
        anchors.topMargin: 12
        visible: Weather.hasData
        implicitWidth: Math.min(340, weatherRow.implicitWidth + 20)
        implicitHeight: 36
        width: implicitWidth
        height: implicitHeight
        property real radius: 18
        opacity: 0
        transform: Translate { id: weatherTrans; y: -14 }

        BlurPlate {
            targetItem: weatherPill
            plateRadius: weatherPill.radius
            motionOffsetY: weatherTrans.y
        }

        Rectangle {
            anchors.fill: parent
            radius: weatherPill.radius
            border.width: 0
            border.color: "transparent"
            color: root.cascadeSurface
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
                Layout.maximumWidth: 276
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

    // ── Top-Right Live Activity Stack: Media Card + Expandable Notifications ─
    Column {
        id: topRightStack
        z: 20
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Tokens.padding.large * 2
        anchors.rightMargin: Tokens.padding.large * 2
        width: Math.max(mediaPill.visible ? mediaPill.width : 0, notifPill.width)
        spacing: Tokens.spacing.small
        opacity: 0
        transform: Translate { id: topRightTrans; x: 48 }

        LockMediaMorphPill {
            id: mediaPill
            x: topRightStack.width - width
            lock: root.lock
            elementOpacity: root.elementOpacity
            blurActive: root.blurActive
            surfaceColor: root.cascadeSurface
            motionOffsetX: topRightTrans.x
            compactWidthOverride: 288
            showCatWhenInactive: false
        }

        // Expandable Notification Pill (36px -> 336px card)
        Item {
            id: notifPill
            x: topRightStack.width - width
            readonly property bool hasNotifs: !GlobalConfig.lock.hideNotifs && Notifs.notClosed.length > 0
            width: implicitWidth
            height: implicitHeight
            implicitWidth: root.notifsExpanded ? 336 : notifHeaderRow.implicitWidth + Tokens.padding.normal * 2
            implicitHeight: root.notifsExpanded
                ? (hasNotifs ? Math.min(280, Math.max(110, Notifs.notClosed.length * 72 + 48)) : 96)
                : 36
            property real radius: root.notifsExpanded ? 24 : 18
            clip: true

            Behavior on implicitWidth {
                NumberAnimation { duration: Tokens.anim.durations.expressiveDefaultSpatial; easing: Tokens.anim.expressiveDefaultSpatial }
            }
            Behavior on implicitHeight {
                NumberAnimation { duration: Tokens.anim.durations.expressiveDefaultSpatial; easing: Tokens.anim.expressiveDefaultSpatial }
            }
            Behavior on radius {
                NumberAnimation { duration: Tokens.anim.durations.expressiveDefaultSpatial; easing: Tokens.anim.expressiveDefaultSpatial }
            }

            BlurPlate {
                targetItem: notifPill
                plateRadius: notifPill.radius
                motionOffsetX: topRightTrans.x
            }

            Rectangle {
                anchors.fill: parent
                radius: notifPill.radius
                border.width: 0
                border.color: "transparent"
                color: root.cascadeSurface
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            Item {
                id: notifHeaderArea
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 36

                StateLayer {
                    radius: notifPill.radius
                    color: Colours.palette.m3onSurface
                    onClicked: root.notifsExpanded = !root.notifsExpanded
                }

                Row {
                    id: notifHeaderRow
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.small

                    BellLottieIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 17
                        muted: Notifs.dnd
                        color: notifPill.hasNotifs && !Notifs.dnd ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                        activeMutedColor: Colours.palette.m3error
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: GlobalConfig.lock.hideNotifs
                            ? qsTr("Notifications hidden")
                            : (Notifs.notClosed.length > 0 ? qsTr("%1 Notifications").arg(Notifs.notClosed.length) : qsTr("No notifications"))
                        color: Colours.palette.m3onSurfaceVariant
                        textPointSize: Math.max(10, Tokens.font.size.small - 1)
                        font.weight: Font.Medium
                    }
                }
            }

            Item {
                anchors.top: notifHeaderArea.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 8
                visible: root.notifsExpanded

                StyledText {
                    anchors.centerIn: parent
                    visible: !notifPill.hasNotifs
                    text: GlobalConfig.lock.hideNotifs ? qsTr("Unlock to view") : qsTr("All caught up")
                    color: Colours.palette.m3onSurfaceVariant
                    textPointSize: Tokens.font.size.small
                }

                StyledListView {
                    anchors.fill: parent
                    visible: notifPill.hasNotifs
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
    }

    // ── Bottom-Left Hardware Status & Concentric Power Dock ─────────────────
    ColumnLayout {
        id: bottomLeftStack
        z: 20
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.bottomMargin: Tokens.padding.large * 2
        anchors.leftMargin: Tokens.padding.large * 2
        spacing: Tokens.spacing.small
        opacity: 0
        transform: Translate { id: bottomLeftTrans; y: 48 }

        // Quiet Hardware Status Pill (Bluetooth / Network / Battery — no distro text)
        Item {
            id: sysPill
            implicitWidth: sysRow.implicitWidth + 24
            implicitHeight: 36
            property real radius: 18

            BlurPlate {
                targetItem: sysPill
                plateRadius: sysPill.radius
                motionOffsetY: bottomLeftTrans.y
            }

            Rectangle {
                anchors.fill: parent
                radius: sysPill.radius
                border.width: 0
                border.color: "transparent"
                color: root.cascadeSurface
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            Row {
                id: sysRow
                anchors.centerIn: parent
                spacing: 10

                // Bluetooth
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Bluetooth.defaultAdapter !== null
                    width: visible ? diagBtRow.implicitWidth : 0
                    height: 18

                    Row {
                        id: diagBtRow
                        anchors.centerIn: parent
                        spacing: 2
                        readonly property var connectedDevices: Bluetooth.devices.values.filter(d => d.state !== BluetoothDeviceState.Disconnected) // qmllint disable unresolved-type

                        BluetoothLottieIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: diagBtRow.connectedDevices.length === 0
                            size: 17
                            connected: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                            color: Colours.palette.m3onSurfaceVariant
                            disabledColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                        }

                        Repeater {
                            model: ScriptModel {
                                values: diagBtRow.connectedDevices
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
                        color: Colours.palette.m3onSurface
                        font.family: Tokens.font.family.mono
                        textPointSize: Tokens.font.size.small
                        font.weight: Font.Medium
                    }
                }
            }
        }

        // 4-Button Concentric Power Dock (44px outer r=22 -> 6px pad -> 32px r=16)
        Item {
            id: powerCluster
            implicitWidth: powerClusterRow.implicitWidth + 12
            implicitHeight: 44
            property real radius: 22

            BlurPlate {
                targetItem: powerCluster
                plateRadius: powerCluster.radius
                motionOffsetY: bottomLeftTrans.y
            }

            Rectangle {
                anchors.fill: parent
                radius: powerCluster.radius
                border.width: 0
                border.color: "transparent"
                color: root.cascadeSurface
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            Row {
                id: powerClusterRow
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                CirclePowerBtn {
                    iconName: Config.powermenu.icons.suspend || "bedtime"
                    label: qsTr("Sleep")
                    command: Config.powermenu.commands.suspend || ["systemctl", "suspend"]
                }
                CirclePowerBtn {
                    iconName: Config.powermenu.icons.reboot || "restart_alt"
                    label: qsTr("Reboot")
                    command: Config.powermenu.commands.reboot || ["systemctl", "reboot"]
                }
                CirclePowerBtn {
                    iconName: Config.powermenu.icons.logout || "logout"
                    label: qsTr("Logout")
                    command: Config.powermenu.commands.logout || ["loginctl", "terminate-user", ""]
                }
                CirclePowerBtn {
                    iconName: Config.powermenu.icons.shutdown || "power_settings_new"
                    label: qsTr("Power")
                    command: Config.powermenu.commands.shutdown || ["systemctl", "poweroff"]
                    destructive: true
                }
            }
        }
    }

    // ── Bottom-Right Sculpted 2-Tier Auth Card ───────────────────────────────
    ColumnLayout {
        id: authCorner
        z: 20
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.bottomMargin: Tokens.padding.large * 2
        anchors.rightMargin: Tokens.padding.large * 2
        spacing: Tokens.spacing.small
        opacity: authCard.opacity
        transform: [
            Translate { id: authTrans; x: 56 },
            Translate { id: authShakeTrans; x: 0 }
        ]

        // Floating feedback chip (appears on PAM/fprint error or lockout)
        StyledRect {
            id: diagStatusChip
            Layout.alignment: Qt.AlignRight
            readonly property bool isError: root.pam.state === "error" || root.pam.state === "fail"
                || root.pam.fprintState === "error" || root.pam.fprintState === "fail"
            readonly property string msg: {
                if (root.pam.fprintState === "error") return qsTr("FP Error: %1").arg(root.pam.fprint.message);
                if (root.pam.state === "error") return qsTr("Error: %1").arg(root.pam.passwd.message);
                if (root.pam.lockMessage) return root.pam.lockMessage;
                if (root.pam.state === "fail") return root.pam.fprint.available ? qsTr("Incorrect password · Try fingerprint") : qsTr("Incorrect password");
                if (root.pam.fprintState === "fail") return qsTr("Fingerprint not recognized");
                return "";
            }
            visible: msg !== ""
            implicitWidth: diagErrTxt.implicitWidth + Tokens.padding.normal * 2
            implicitHeight: 28
            radius: 14
            border.width: 0
            border.color: "transparent"
            color: isError ? Colours.palette.m3errorContainer : Colours.palette.m3surfaceContainerHigh

            StyledText {
                id: diagErrTxt
                anchors.centerIn: parent
                text: diagStatusChip.msg
                color: diagStatusChip.isError ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                textPointSize: Tokens.font.size.small
                font.weight: Font.Medium
            }

            Connections {
                target: root.pam
                function onFlashMsg() {
                    diagFlash.restart();
                    errorShakeAnim.restart();
                }
            }

            SequentialAnimation {
                id: diagFlash
                loops: 2
                NumberAnimation { target: diagStatusChip; property: "opacity"; to: 0.25; duration: 80 }
                NumberAnimation { target: diagStatusChip; property: "opacity"; to: 1.0; duration: 80 }
            }
        }

        // Sculpted 2-Tier Auth Card (392px max, r=26, 14px padding)
        Item {
            id: authCard
            implicitWidth: Math.min(392, root.width > 0 ? (root.width - 64) : 392)
            implicitHeight: authCol.implicitHeight + 28
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight
            property real radius: 26
            opacity: 0

            BlurPlate {
                targetItem: authCard
                plateRadius: authCard.radius
                motionOffsetX: authTrans.x + authShakeTrans.x
            }

            Rectangle {
                anchors.fill: parent
                radius: authCard.radius
                border.width: 0
                border.color: "transparent"
                color: root.cascadeSurface
                Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
            }

            ColumnLayout {
                id: authCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                // Row 1: Cookie12Sided Avatar + Display Name & Greeting + Auth Badge
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Item {
                        id: avatarHost
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44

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

                        MaterialShape {
                            anchors.fill: parent
                            z: 0
                            implicitSize: 44
                            shape: MaterialShape.Cookie12Sided
                            color: Colours.palette.m3primaryContainer
                            rotation: avatarHost.spin
                        }

                        Item {
                            id: avatarMaskWrap
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true

                            MaterialShape {
                                implicitSize: 44
                                shape: MaterialShape.Cookie12Sided
                                color: "white"
                                rotation: avatarHost.spin
                            }
                        }

                        Item {
                            anchors.fill: parent
                            visible: diagAvatar.status !== Image.Ready
                            z: 1
                            layer.enabled: visible && avatarMaskWrap.Window.window !== null
                            layer.effect: Mask { maskSource: avatarMaskWrap }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "person"
                                iconPointSize: 20
                                color: Colours.palette.m3onPrimaryContainer
                            }
                        }

                        CachingImage {
                            id: diagAvatar
                            anchors.fill: parent
                            z: 1
                            path: `${Paths.home}/.face`
                            sourceSize: Qt.size(88, 88)
                            layer.enabled: visible && avatarMaskWrap.Window.window !== null
                            layer.effect: Mask { maskSource: avatarMaskWrap }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        StyledText {
                            Layout.fillWidth: true
                            text: root.displayUserName
                            color: Colours.palette.m3onSurface
                            textPointSize: Tokens.font.size.large
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: {
                                const h = Time.hours;
                                return (h >= 5 && h < 12) ? qsTr("Good morning")
                                    : (h >= 12 && h < 17) ? qsTr("Good afternoon")
                                    : (h >= 17 && h < 21) ? qsTr("Good evening")
                                    : qsTr("Good night");
                            }
                            color: Colours.palette.m3onSurfaceVariant
                            textPointSize: Tokens.font.size.small
                            elide: Text.ElideRight
                        }
                    }

                    // Right 38x38 M3 Expressive Auth Shape Badge
                    Item {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38

                        MaterialShape {
                            anchors.fill: parent
                            shape: diagStatusChip.isError
                                ? MaterialShape.SoftBurst
                                : (root.pam.fprint.active ? MaterialShape.Clover4Leaf : MaterialShape.Cookie7Sided)
                            color: diagStatusChip.isError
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
                            radius: 19
                            interactive: root.pam.fprint.available
                            color: diagStatusChip.isError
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
                            iconPointSize: 17
                            text: {
                                if (diagStatusChip.isError)
                                    return "error";
                                if (root.pam.fprint.tries >= GlobalConfig.lock.maxFprintTries)
                                    return "fingerprint_off";
                                if (root.pam.fprint.active || root.pam.fprint.available)
                                    return "fingerprint";
                                return "lock";
                            }
                            color: diagStatusChip.isError
                                ? Colours.palette.m3onErrorContainer
                                : Colours.palette.m3onSecondaryContainer
                            opacity: root.pam.isVerifying ? 0 : 1
                            Behavior on opacity { Anim {} }
                        }

                        LoadingIndicator {
                            anchors.centerIn: parent
                            implicitSize: 16
                            color: Colours.palette.m3onSecondaryContainer
                            animated: root.pam.isVerifying
                            opacity: root.pam.isVerifying ? 1 : 0
                            Behavior on opacity { Anim {} }
                        }
                    }
                }

                // Row 2: Recessed Concentric Password Bar (48px tall, r=16 -> 6px pad -> 36px r=12 submit)
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: 48
                    radius: 16
                    border.width: 0
                    border.color: "transparent"
                    color: passHover.hovered
                        ? Qt.alpha(Colours.palette.m3surfaceContainerLowest, root.blurActive ? 0.84 : 0.96)
                        : Qt.alpha(Colours.palette.m3surfaceContainerLowest, root.blurActive ? 0.72 : 0.90)
                    Behavior on color { CAnim {} }

                    HoverHandler {
                        id: passHover
                        cursorShape: Qt.IBeamCursor
                    }

                    TapHandler {
                        onTapped: root.forceActiveFocus()
                        cursorShape: Qt.IBeamCursor
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 6
                        spacing: 8

                        InputField {
                            id: inputField
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            pam: root.pam
                        }

                        StyledRect {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: 12
                            border.width: 0
                            border.color: "transparent"
                            color: root.pam.buffer
                                ? Colours.palette.m3primary
                                : Colours.palette.m3surfaceContainerHighest
                            scale: root.pam.buffer ? 1.04 : 1.0
                            Behavior on color { CAnim {} }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: Tokens.anim.durations.expressiveFastSpatial
                                    easing: Tokens.anim.expressiveFastSpatial
                                }
                            }

                            StateLayer {
                                radius: 12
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
}
