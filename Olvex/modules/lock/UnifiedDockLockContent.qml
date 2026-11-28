import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Olvex.Config
import qs.components
import qs.components.controls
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
    readonly property real elementOpacity: {
        const v = GlobalConfig.lock.minimalOpacity;
        if (v === undefined || v === null || Number.isNaN(v))
            return 1;
        return Math.max(0.05, Math.min(1, v));
    }
    readonly property bool blurActive: (GlobalConfig.appearance.transparency.blur !== false)
        && (GlobalConfig.lock.cardBlur !== false)
        && !!(root.lock && root.lock.blurredWallpaper)

    readonly property color dockSurface: Qt.alpha(
        Colours.palette.m3surfaceContainerLow,
        root.blurActive ? Math.min(1.0, root.elementOpacity * 0.64) : root.elementOpacity
    )

    readonly property bool hasActiveMedia: !!Players.active && Players.active.playbackStatus !== "Stopped"
    readonly property bool isPlaying: Players.active !== null && Players.activeIsPlaying
    readonly property bool mediaExpanded: mediaOverlay.active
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

    component DockPowerBtn: Item {
        id: dBtn
        required property string iconName
        required property string label
        required property var command
        property bool destructive: false

        implicitWidth: dHov.hovered ? dRow.implicitWidth + 20 : 32
        implicitHeight: 32

        Behavior on implicitWidth {
            NumberAnimation { duration: 400; easing.type: Easing.OutQuint }
        }

        Rectangle {
            id: dBg
            anchors.fill: parent
            radius: height / 2
            color: {
                if (dBtn.destructive && dHov.hovered)
                    return Colours.palette.m3errorContainer;
                if (dHov.hovered)
                    return Colours.palette.m3primary;
                return Colours.palette.m3surfaceContainerHigh;
            }
            Behavior on color { ColorAnimation { duration: 300 } }
        }

        Row {
            id: dRow
            anchors.centerIn: parent
            spacing: dHov.hovered ? 5 : 0
            Behavior on spacing {
                NumberAnimation { duration: 350; easing.type: Easing.OutQuint }
            }

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: dBtn.iconName
                iconPointSize: 16
                animate: true
                color: {
                    if (dBtn.destructive && dHov.hovered)
                        return Colours.palette.m3onErrorContainer;
                    if (dHov.hovered)
                        return Colours.palette.m3onPrimary;
                    return Colours.palette.m3onSurfaceVariant;
                }
                Behavior on color { ColorAnimation { duration: 300 } }
            }

            Item {
                width: dHov.hovered ? dLabel.implicitWidth : 0
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                Behavior on width {
                    NumberAnimation { duration: 350; easing.type: Easing.OutQuint }
                }

                StyledText {
                    id: dLabel
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: dBtn.label
                    textPointSize: Tokens.font.size.small - 1
                    font.weight: dHov.hovered ? Font.Bold : Font.DemiBold
                    font.letterSpacing: 0.7
                    color: (dBtn.destructive && dHov.hovered)
                        ? Colours.palette.m3onErrorContainer
                        : (dHov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface)
                    opacity: dHov.hovered ? 1.0 : 0.0
                    Behavior on opacity {
                        NumberAnimation { duration: 250 }
                    }
                }
            }
        }

        StateLayer {
            radius: dBg.radius
            color: (dBtn.destructive && dHov.hovered)
                ? Colours.palette.m3onErrorContainer
                : (dHov.hovered ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface)
            onClicked: root.executePower(dBtn.command)
        }

        HoverHandler {
            id: dHov
            cursorShape: Qt.PointingHandCursor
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
        if (event.key === Qt.Key_Escape && root.mediaExpanded) {
            mediaOverlay.close(dockMiniMediaPill, unifiedDock);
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
                mediaOverlay.close(dockMiniMediaPill, unifiedDock);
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
                dockTrans.y = 0;
                unifiedDock.opacity = 1;
                unifiedDock.scale = 1.0;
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
            PauseAnimation { duration: 80 }
            ParallelAnimation {
                NumberAnimation {
                    target: dockTrans; property: "y"; from: 42; to: 0
                    duration: 500
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: unifiedDock; property: "scale"; from: 0.94; to: 1.0
                    duration: 500
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: unifiedDock; property: "opacity"; from: 0; to: 1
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
                target: dockTrans; property: "y"; to: 48
                duration: 280
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: unifiedDock; property: "scale"; to: 0.94
                duration: 280
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.72, 0.0, 1.0, 1, 1]
            }
            NumberAnimation {
                target: unifiedDock; property: "opacity"; to: 0
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
    }

    // Outside click dismisses expanded media card
    MouseArea {
        anchors.fill: parent
        z: 10
        enabled: root.mediaExpanded
        onClicked: mediaOverlay.close(dockMiniMediaPill, unifiedDock)
    }

    // ── Upper-Center Standalone SharedClock (Unobstructed Center Vista) ──────
    Item {
        id: clockSlot
        z: 15
        anchors.top: parent.top
        anchors.topMargin: 44
        anchors.horizontalCenter: parent.horizontalCenter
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

    // ── Floating PAM Status Banner Above Dock (only when needed) ─────────────
    StyledRect {
        id: dockStatusChip
        z: 20
        anchors.bottom: unifiedDock.top
        anchors.bottomMargin: Tokens.spacing.small
        anchors.horizontalCenter: parent.horizontalCenter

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
        implicitWidth: dockErrTxt.implicitWidth + Tokens.padding.normal * 2
        implicitHeight: 28
        radius: 14
        color: isError ? Colours.palette.m3errorContainer : Colours.palette.m3surfaceContainerHigh

        StyledText {
            id: dockErrTxt
            anchors.centerIn: parent
            text: dockStatusChip.msg
            color: dockStatusChip.isError ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
            textPointSize: Tokens.font.size.small
            font.weight: Font.Medium
        }

        Connections {
            target: root.pam
            function onFlashMsg() { dockFlash.restart() }
        }

        SequentialAnimation {
            id: dockFlash
            loops: 2
            NumberAnimation { target: dockStatusChip; property: "opacity"; to: 0.25; duration: 80 }
            NumberAnimation { target: dockStatusChip; property: "opacity"; to: 1.0; duration: 80 }
        }
    }

    // ── Detached M3 Shared-Element Media Morph Overlay ─────────────────────────
    DockMediaMorphOverlay {
        id: mediaOverlay
        lock: root.lock
        elementOpacity: root.elementOpacity
        blurActive: root.blurActive
        sourceColor: root.dockSurface
        targetColor: root.dockSurface
    }

    // ── Bottom-Center Single Unified Floating Dock ───────────────────────────
    Item {
        id: unifiedDock
        z: 20
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 32
        anchors.horizontalCenter: parent.horizontalCenter

        implicitWidth: Math.min(parent.width - Tokens.padding.large * 2, dockRow.implicitWidth + 16)
        implicitHeight: 54
        width: implicitWidth
        height: implicitHeight
        property real radius: height / 2
        opacity: 0
        transform: Translate { id: dockTrans; y: 56 }

        StyledClippingRect {
            anchors.fill: parent
            radius: unifiedDock.radius
            visible: root.blurActive
            color: "transparent"

            ShaderEffectSource {
                anchors.fill: parent
                sourceItem: root.blurActive ? root.lock.blurredWallpaper : null
                sourceRect: {
                    if (!root.blurActive || !root.lock || !root.lock.rootItem)
                        return Qt.rect(0, 0, 0, 0);
                    const _track = dockTrans.y + unifiedDock.x + unifiedDock.y + unifiedDock.width + unifiedDock.height;
                    const pt = unifiedDock.mapToItem(root.lock.rootItem, 0, 0);
                    if (!pt || pt.x === undefined || pt.y === undefined || Number.isNaN(pt.x) || Number.isNaN(pt.y))
                        return Qt.rect(0, 0, 0, 0);
                    const s = (root.lock && root.lock.uiScale !== undefined) ? root.lock.uiScale : 1.0;
                    return Qt.rect(
                        Math.max(0, pt.x * s),
                        Math.max(0, pt.y * s),
                        unifiedDock.width * s,
                        unifiedDock.height * s
                    );
                }
                live: true
                smooth: true
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: unifiedDock.radius
            color: root.dockSurface
            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.normal } }
        }

        RowLayout {
            id: dockRow
            anchors.centerIn: parent
            spacing: Tokens.spacing.normal

            // Auth Capsule Segment: Avatar + Recessed Password Pill
            RowLayout {
                spacing: Tokens.spacing.small

                StyledClippingRect {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    radius: 18
                    color: Colours.palette.m3secondaryContainer

                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: dockAvatar.status !== Image.Ready
                        text: "person"
                        iconPointSize: 18
                        color: Colours.palette.m3onSecondaryContainer
                    }

                    CachingImage {
                        id: dockAvatar
                        anchors.fill: parent
                        path: `${Paths.home}/.face`
                        sourceSize: Qt.size(72, 72)
                    }
                }

                StyledRect {
                    Layout.preferredWidth: 236
                    Layout.preferredHeight: 38
                    radius: 19
                    color: dockPassHover.hovered
                        ? Qt.alpha(Colours.palette.m3surfaceContainerHighest, root.blurActive ? Math.min(1.0, root.elementOpacity * 0.72) : Math.min(1.0, root.elementOpacity * 0.92))
                        : Qt.alpha(Colours.palette.m3surfaceContainerHigh, root.blurActive ? Math.min(1.0, root.elementOpacity * 0.58) : Math.min(1.0, root.elementOpacity * 0.85))
                    Behavior on color { CAnim {} }

                    HoverHandler {
                        id: dockPassHover
                        cursorShape: Qt.IBeamCursor
                    }

                    TapHandler {
                        onTapped: root.forceActiveFocus()
                        cursorShape: Qt.IBeamCursor
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 5
                        anchors.rightMargin: 5
                        spacing: 6

                        Item {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28

                            StateLayer {
                                radius: 14
                                color: Colours.palette.m3primary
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
                                implicitSize: 16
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
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: root.pam.buffer ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.12)

                            StateLayer {
                                radius: 14
                                color: root.pam.buffer ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                onClicked: root.pam.submit()
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "arrow_forward"
                                iconPointSize: 16
                                color: root.pam.buffer ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 24
                color: Colours.palette.m3outlineVariant
            }

            // Mini Cat Peek (when no media is active)
            StyledClippingRect {
                visible: !root.hasActiveMedia
                Layout.preferredWidth: 72
                Layout.preferredHeight: 32
                radius: 16
                color: Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.55)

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

            // Mini Media Pill (fixed-size static anchor; hides instantaneously while overlay morphs)
            StyledRect {
                id: dockMiniMediaPill
                visible: root.hasActiveMedia
                Layout.preferredWidth: 74
                Layout.preferredHeight: 38
                implicitWidth: 74
                implicitHeight: 38
                radius: 19
                color: miniMediaHover.hovered
                    ? Qt.alpha(Colours.palette.m3surfaceContainerHighest, root.blurActive ? 0.72 : 0.92)
                    : Qt.alpha(Colours.palette.m3surfaceContainerHigh, root.blurActive ? 0.62 : 0.86)
                border.width: 0
                opacity: mediaOverlay.morphProgress > 0.001 ? 0 : 1

                Behavior on color { CAnim {} }

                HoverHandler {
                    id: miniMediaHover
                    cursorShape: Qt.PointingHandCursor
                }

                StateLayer {
                    radius: 19
                    color: Players.musicOnSurfaceColor
                    onClicked: mediaOverlay.toggle(dockMiniMediaPill, unifiedDock)
                }

                RowLayout {
                    id: miniMediaRow
                    anchors.centerIn: parent
                    spacing: 6

                    StyledClippingRect {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: 15
                        color: Qt.alpha(Players.musicOnSurfaceColor, 0.12)

                        Image {
                            id: dockArt
                            anchors.fill: parent
                            source: root.hasActiveMedia ? Players.getArtUrl(Players.active) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            sourceSize: Qt.size(60, 60)
                            opacity: status === Image.Ready && source !== "" ? 1 : 0
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            visible: dockArt.status !== Image.Ready
                            text: "music_note"
                            iconPointSize: 15
                            color: Players.musicOnSurfaceColor
                        }
                    }

                    MorphControlButton {
                        width: 30
                        height: 30
                        emphasized: true
                        elevated: false
                        iconSize: 14
                        iconName: root.isPlaying ? "pause" : "play_arrow"
                        onClicked: Players.togglePlaying()
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 24
                color: Colours.palette.m3outlineVariant
            }

            // Status & Compact Power Segment
            RowLayout {
                spacing: Tokens.spacing.small

                // Animated Bluetooth Icon(s)
                Item {
                    visible: Bluetooth.defaultAdapter !== null
                    Layout.preferredWidth: visible ? dockBtRow.implicitWidth : 0
                    Layout.preferredHeight: 18

                    Row {
                        id: dockBtRow
                        anchors.centerIn: parent
                        spacing: 2
                        readonly property var connectedDevices: Bluetooth.devices.values.filter(d => d.state !== BluetoothDeviceState.Disconnected) // qmllint disable unresolved-type

                        BluetoothLottieIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: dockBtRow.connectedDevices.length === 0
                            size: 17
                            connected: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                            color: Colours.palette.m3onSurfaceVariant
                            disabledColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                        }

                        Repeater {
                            model: ScriptModel {
                                values: dockBtRow.connectedDevices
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
                    visible: Network.ethernetConnected
                    text: "settings_ethernet"
                    iconPointSize: 16
                    color: Colours.palette.m3primary
                }

                WifiLottieIcon {
                    visible: !Network.ethernetConnected
                    size: 18
                    wifiEnabled: Nmcli.wifiEnabled
                    connected: Boolean(Nmcli.active)
                    signalStrength: (Nmcli.active?.strength ?? 0) / 100.0
                    color: Nmcli.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    disabledColor: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.42)
                }

                BatteryLottieIcon {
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
                    visible: UPower.displayDevice.isLaptopBattery
                    text: `${Math.round(UPower.displayDevice.percentage * 100)}%`
                    color: Colours.palette.m3onSurface
                    font.family: Tokens.font.family.mono
                    textPointSize: Tokens.font.size.small
                    font.weight: Font.Medium
                }

                Row {
                    spacing: 6

                    DockPowerBtn {
                        iconName: Config.powermenu.icons.suspend || "bedtime"
                        label: qsTr("Sleep")
                        command: Config.powermenu.commands.suspend || ["systemctl", "suspend"]
                    }
                    DockPowerBtn {
                        iconName: Config.powermenu.icons.reboot || "restart_alt"
                        label: qsTr("Reboot")
                        command: Config.powermenu.commands.reboot || ["systemctl", "reboot"]
                    }
                    DockPowerBtn {
                        iconName: Config.powermenu.icons.shutdown || "power_settings_new"
                        label: qsTr("Power")
                        command: Config.powermenu.commands.shutdown || ["systemctl", "poweroff"]
                        destructive: true
                    }
                }
            }
        }
    }
}
