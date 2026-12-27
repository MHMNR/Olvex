
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Window
import Quickshell
import M3Shapes
import Olvex
import Olvex.Config
import Olvex.Services
import qs.components
import qs.components.images
import qs.services
import qs.utils
import "../../../components/effects"

Item {
    id: root

    readonly property color pillColor: root.playerActive ? Players.musicSurfaceColor : Colours.tileSurface
    readonly property real pillRadius: root.musicPillRadius

    required property var bar
    required property Brightness.Monitor monitor
    readonly property bool isHorizontal: Boolean(bar && bar.isHorizontal)
    readonly property var mediaMorph: {
        if (root.bar && root.bar.mediaMorph)
            return root.bar.mediaMorph;
        const screenName = (root.bar && root.bar.screen) ? root.bar.screen.name : "";
        return Players.mediaMorphForScreen(screenName);
    }
    property color colour: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3primary

    readonly property bool hasMusicPlayer: !!Players.active
    readonly property bool isMusicPlaying: Players.active && (Players.activeIsPlaying || Players.isPlaying)
    // Pill stays mounted permanently — it just collapses to activewindow height
    // when no player is running instead of disappearing.
    readonly property bool showMusicPill: true
    // Internal: gates morph, visualizer, accent — needs actual player
    readonly property bool playerActive: hasMusicPlayer
    readonly property bool mediaMorphOwnsPill: root.playerActive && !!(root.mediaMorph && root.mediaMorph.dockLayoutReady)
    readonly property bool mediaMorphCollapsing: root.playerActive && !!(root.mediaMorph && root.mediaMorph.closingDown)
    readonly property bool mediaMorphRendering: root.playerActive && !!(root.mediaMorph && (root.mediaMorph.active || root.mediaMorph.morphAnimating))
    readonly property bool mediaVisualizerWarm: root.playerActive
    readonly property bool mediaVisualizerActive: root.playerActive && root.isMusicPlaying
    readonly property string visualizerOwnerId: "pill:" + ((root.bar && root.bar.screen && root.bar.screen.name) ? root.bar.screen.name : "default")
    readonly property bool ownsVisualizer: VisualizerState.isOwnerActive(root.visualizerOwnerId) || VisualizerState.visibleOwner === "pill"
    property bool mediaVisualizerLoaded: mediaVisualizerActive
    readonly property string musicArtUrl: Players.currentArtUrl
    property string barArtSource: ""
    readonly property bool barArtIsLocal: root.musicArtUrl.startsWith("file:") || root.musicArtUrl.startsWith("/")
    readonly property bool hasMusicArt: root.musicArtUrl !== ""
    readonly property color musicAccent: root.showMusicPill ? Players.musicVisualizerAccent : Colours.palette.m3primaryContainer
    readonly property color musicOnAccent: Players.musicOnAccent
    readonly property color playButtonBg: root.playerActive ? Players.musicPlayButtonBg : Colours.palette.m3primary
    readonly property color playIconColor: root.playerActive ? Players.musicPlayIconColor : Colours.palette.m3onPrimary
    property bool isLoaded: false
    readonly property int musicPillWidth: 48
    readonly property int musicPillHeight: 160
    readonly property bool isSeparateNotifPanel: Boolean(Config.qspanel && Config.qspanel.panelMode === "separate")
    readonly property bool showNotifAnchor: isSeparateNotifPanel && Notifs.notClosed.length > 0
    property real animatedNotifAnchorProgress: showNotifAnchor ? 1.0 : 0.0
    Behavior on animatedNotifAnchorProgress {
        Anim { type: Anim.DefaultSpatial }
    }
    readonly property real notifAnchorSize: Tokens.sizes.bar.innerWidth
    readonly property real notifReserve: (notifAnchorSize + Tokens.spacing.normal) * animatedNotifAnchorProgress
    readonly property int musicArtSize: 40
    readonly property int musicButtonSize: 30
    readonly property int pillSideMargin: (root.musicPillWidth - root.musicArtSize) / 2
    readonly property real musicPillRadius: root.musicPillWidth / 2
    // Experiment: match the monitor's native refresh rate instead of a fixed
    // 60fps cap, now that the play-button spin/wavy-line pinning is removed.
    readonly property real _screenHz: (root.bar && root.bar.screen && root.bar.screen.refreshRate > 0) ? root.bar.screen.refreshRate : (Screen.refreshRate > 0 ? Screen.refreshRate : 60)
    readonly property int visualizerFrameInterval: Math.max(1, Math.round(1000 / root._screenHz))
    property real _lastMorphDockX: -1
    property real _lastMorphDockY: -1
    property real _lastMorphDockW: -1
    property real _lastMorphDockH: -1

    function updateBarArtSource() {
        const url = root.musicArtUrl;
        if (!url) {
            root.barArtSource = "";
            return;
        }
        root.barArtSource = "";
        Qt.callLater(() => {
            if (root.musicArtUrl === url)
                root.barArtSource = url + "#olvex-art=" + Players.artReloadNonce;
        });
    }

    function getMorphTargetDock() {
        const morph = root.mediaMorph;
        if (!morph)
            return null;
        const anchor = morph.parent ?? morph;
        if (!anchor)
            return null;
        if (root.width <= 0 || root.height <= 0)
            return null;
        const rootPos = root.mapToItem(anchor, 0, 0);
        if (!rootPos)
            return null;

        const isCircle = root.isNotificationPushed;
        const pillW = root.isHorizontal ? (isCircle ? root.musicPillWidth : root.musicPillHeight) : root.musicPillWidth;
        const pillH = root.isHorizontal ? root.musicPillWidth : (isCircle ? root.musicPillWidth : root.musicPillHeight);
        const pillX = rootPos.x + musicPill.x;
        const pillY = rootPos.y + musicPill.y;

        const artSize = root.musicArtSize;
        const artX = root.isHorizontal ? (isCircle ? (pillW - artSize) / 2 : 4) : (pillW - artSize) / 2;
        const artY = root.isHorizontal ? (pillH - artSize) / 2 : (isCircle ? (pillH - artSize) / 2 : 4);

        const btnSize = root.musicButtonSize;
        const btnX = (pillW - btnSize) / 2;
        const btnY = (pillH - btnSize) / 2;
        const b1X = root.isHorizontal ? (isCircle ? (pillW - btnSize) / 2 : 50) : btnX;
        const b2X = root.isHorizontal ? (isCircle ? (pillW - btnSize) / 2 : 86) : btnX;
        const b3X = root.isHorizontal ? (isCircle ? (pillW - btnSize) / 2 : 122) : btnX;
        const b1Y = root.isHorizontal ? btnY : (isCircle ? (pillH - btnSize) / 2 : 50);
        const b2Y = root.isHorizontal ? btnY : (isCircle ? (pillH - btnSize) / 2 : 86);
        const b3Y = root.isHorizontal ? btnY : (isCircle ? (pillH - btnSize) / 2 : 122);

        return {
            x: pillX,
            y: pillY,
            w: pillW,
            h: pillH,
            artX: artX,
            artY: artY,
            artW: artSize,
            artH: artSize,
            b1X: b1X,
            b1Y: b1Y,
            b2X: b2X,
            b2Y: b2Y,
            b3X: b3X,
            b3Y: b3Y,
            btnSize: btnSize
        };
    }

    function syncMorphDock(immediate) {
        if (!root.playerActive || !root.mediaMorph)
            return;

        if (root.mediaMorph.active) {
            applyMorphDock();
            return;
        }
        if (immediate) {
            dockSyncDebounce.stop();
            applyMorphDock();
        } else {
            dockSyncDebounce.restart();
        }
    }

    function applyMorphDock() {
        if (!root.mediaMorph || !root.playerActive)
            return;

        const morph = root.mediaMorph;

        if (morph.active) {
            const t = getMorphTargetDock();
            if (!t)
                return;
            morph.updateDockTarget(t.x, t.y, t.w, t.h, t.artX, t.artY, t.artW, t.artH, t.b1X, t.b1Y, t.b2X, t.b2Y, t.b3X, t.b3Y, t.btnSize);
            root._lastMorphDockX = t.x;
            root._lastMorphDockY = t.y;
            root._lastMorphDockW = t.w;
            root._lastMorphDockH = t.h;
            return;
        }

        if (musicPill.width <= 0 || musicPill.height <= 0)
            return;

        const anchor = morph.parent ?? morph;
        const pos = musicPill.mapToItem(anchor, 0, 0);
        if (Math.abs(pos.x - root._lastMorphDockX) < 0.5 && Math.abs(pos.y - root._lastMorphDockY) < 0.5 && Math.abs(musicPill.width - root._lastMorphDockW) < 0.5 && Math.abs(musicPill.height - root._lastMorphDockH) < 0.5 && morph.dockLayoutReady) {
            return;
        }

        CpuProfile.bump("syncMorphDock");
        const artPos = artFrame.mapToItem(anchor, 0, 0);
        const b1 = prevSkipBtn.mapToItem(anchor, 0, 0);
        const b2 = playPillBtn.mapToItem(anchor, 0, 0);
        const b3 = nextSkipBtn.mapToItem(anchor, 0, 0);

        morph.syncDock(pos.x, pos.y, musicPill.width, musicPill.height, root.musicAccent, artPos.x - pos.x, artPos.y - pos.y, artFrame.width, artFrame.height, b1.x - pos.x, b1.y - pos.y, b2.x - pos.x, b2.y - pos.y, b3.x - pos.x, b3.y - pos.y, root.musicButtonSize);
        root._lastMorphDockX = pos.x;
        root._lastMorphDockY = pos.y;
        root._lastMorphDockW = musicPill.width;
        root._lastMorphDockH = musicPill.height;
    }

    Timer {
        id: dockSyncDebounce
        interval: 80
        repeat: false
        onTriggered: root.applyMorphDock()
    }

    Timer {
        id: visualizerUnloadTimer
        interval: Math.max(root.visualizerFrameInterval * 28, 900)
        repeat: false
        onTriggered: root.mediaVisualizerLoaded = false
    }

    function syncVisualizerOwner() {
        VisualizerState.request(root.visualizerOwnerId, 20, root.mediaVisualizerActive);
    }

    onWidthChanged: if (root.playerActive) syncMorphDock(false)
    onHeightChanged: if (root.playerActive) syncMorphDock(false)
    onXChanged: if (root.playerActive) syncMorphDock(false)
    onYChanged: if (root.playerActive) syncMorphDock(false)

    function kickDockSync() {
        if (!root.playerActive || !root.mediaMorph)
            return;
        root._lastMorphDockX = -1;
        root._lastMorphDockY = -1;
        root._lastMorphDockW = -1;
        root._lastMorphDockH = -1;
        dockSyncTimer.attempts = 0;
        dockSyncTimer.start();
    }

    property real awPushOffset: 0
    SequentialAnimation {
        id: awPushAnim
        NumberAnimation {
            target: root
            property: "awPushOffset"
            from: 0
            to: 15
            duration: Math.round(430 * 0.4)
            easing: Tokens.anim.emphasizedDecel
        }
        NumberAnimation {
            target: root
            property: "awPushOffset"
            from: 15
            to: 0
            duration: Math.round(430 * 0.6)
            easing: Tokens.anim.expressiveSubtleSpatial
        }
    }

    function triggerPillExpand() {
        if (!root.playerActive)
            return;
        dockSyncDebounce.stop();
        dockSyncTimer.stop();
        pillPressSpring.start();
        root.expandMusicMorph();
    }

    function expandMusicMorph() {
        if (!root.playerActive)
            return;

        const morph = (root.bar && root.bar.mediaMorph) ? root.bar.mediaMorph : Players.mediaMorphForScreen((root.bar && root.bar.screen) ? root.bar.screen.name : "");
        if (!morph || !morph.start)
            return;

        dockSyncDebounce.stop();
        dockSyncTimer.stop();

        const anchor = morph.parent ?? morph;
        const pos = musicPill.mapToItem(anchor, 0, 0);
        const artPos = artFrame.mapToItem(anchor, 0, 0);
        const b1 = prevSkipBtn.mapToItem(anchor, 0, 0);
        const b2 = playPillBtn.mapToItem(anchor, 0, 0);
        const b3 = nextSkipBtn.mapToItem(anchor, 0, 0);

        morph.start(pos.x, pos.y, musicPill.width, musicPill.height, root.musicAccent, artPos.x - pos.x, artPos.y - pos.y, artFrame.width, artFrame.height, b1.x - pos.x, b1.y - pos.y, b2.x - pos.x, b2.y - pos.y, b3.x - pos.x, b3.y - pos.y, root.musicButtonSize);
    }

    onMediaVisualizerActiveChanged: {
        root.syncVisualizerOwner();
        if (mediaVisualizerActive) {
            visualizerUnloadTimer.stop();
            mediaVisualizerLoaded = true;
        } else if (mediaVisualizerLoaded) {
            visualizerUnloadTimer.restart();
        }
    }

    property bool isMusicClosing: false
    Timer {
        id: musicCloseTimer
        interval: Tokens.anim.durations.expressiveDefaultSpatial
        onTriggered: root.isMusicClosing = false
    }

    Timer {
        id: dockSyncTimer
        interval: 80
        repeat: true
        property int attempts: 0

        onTriggered: {
            CpuProfile.bump("dockSyncTimer");
            if (!root.playerActive || !root.mediaMorph) {
                stop();
                attempts = 0;
                return;
            }
            root.applyMorphDock();
            attempts++;
            if (root.mediaMorph.dockLayoutReady)
                stop();
            else if (attempts >= 16)
                stop();
        }
    }

    onPlayerActiveChanged: {
        root.kickDockSync();
        
        if (!root.playerActive) {
            root.isMusicClosing = true;
            musicCloseTimer.restart();
        } else {
            root.isMusicClosing = false;
            musicCloseTimer.stop();
        }
    }

    onIsNotificationPushedChanged: {
        root.applyMorphDock();
        if (!root.isNotificationPushed) {
            awPushAnim.restart();
        }
    }

    Component.onCompleted: {
        root.animatedMorphProgress = Qt.binding(() => root.morphProgress);
        root.animatedNotifProgress = Qt.binding(() => root.notifProgress);
        root.updateBarArtSource();
        root.kickDockSync();
        root.syncVisualizerOwner();

        Qt.callLater(() => root.isLoaded = true);
    }

    Component.onDestruction: {
        VisualizerState.release(root.visualizerOwnerId);
    }

    Connections {
        target: Players
        function onCurrentArtUrlChanged() {
            root.updateBarArtSource();
        }
        function onCurrentTrackKeyChanged() {
            root.updateBarArtSource();
        }
        function onArtReloadNonceChanged() {
            root.updateBarArtSource();
        }
        function onIsPlayingChanged() {
            root.syncVisualizerOwner();
        }
        function onActiveIsPlayingChanged() {
            root.syncVisualizerOwner();
        }
        function onActiveChanged() {
            root.syncVisualizerOwner();
            if (Players.active)
                root.kickDockSync();
        }
    }

    Connections {
        target: root.mediaMorph
        enabled: root.mediaMorph !== null
        function onActiveChanged() {
            if (root.mediaMorph.active) {
                dockSyncDebounce.stop();
                dockSyncTimer.stop();
            } else {
                Qt.callLater(() => root.syncMorphDock(true));
            }
        }
        function onRequestDockSync() {
            root.applyMorphDock();
        }
    }

    readonly property string windowTitle: {
        const title = (Hypr.activeToplevel) ? Hypr.activeToplevel.title : "";
        if (!title)
            return qsTr("Desktop");
        if (Config.bar.activeWindow.compact) {
            const parts = title.split(/\s+[\-\u2013\u2014]\s+/);
            if (parts.length > 1)
                return parts[parts.length - 1].trim();
        }
        return title;
    }

    readonly property int preferredTitleHeight: Math.max(64, Math.round((bar ? (root.isHorizontal ? bar.width : bar.height) : 0) * 0.18))
    // Non-music pill is flex-sized by Bar.qml (Layout.fillHeight/Width), so
    // the title spans whatever the pill actually rendered, not a calc against
    // the full bar extent. 64px floor keeps the title legible if the bar is
    // crushed by a fully-expanded workspace pill.
    readonly property int titleSlotHeight: Math.max(64, (root.isHorizontal ? (root.width - icon.width) : (root.height - icon.height)) - Tokens.spacing.small * 4 - (musicPill ? musicPill.effectiveTrailing : root.notifReserve))

    function hasPillAt(px, py) {
        if (notifPill && notifPill.visible && notifPill.opacity > 0.01) {
            const np = notifPill.mapToItem(root, 0, 0);
            if (px >= np.x && px <= np.x + notifPill.width && py >= np.y && py <= np.y + notifPill.height)
                return true;
        }
        if (musicPill && musicPill.visible && musicPill.opacity > 0.01) {
            const mp = musicPill.mapToItem(root, 0, 0);
            if (px >= mp.x && px <= mp.x + musicPill.width && py >= mp.y && py <= mp.y + musicPill.height)
                return true;
        }
        return false;
    }

    readonly property bool isNotificationPushed: isSeparateNotifPanel && Notifs.hasBarNotif && !(root.bar && root.bar.visibilities && root.bar.visibilities.notificationcenter)

    clip: false
    anchors.fill: parent
    implicitWidth: root.isHorizontal
        ? (root.playerActive ? (root.musicPillHeight + root.notifReserve) : (icon.implicitWidth + root.preferredTitleHeight + Tokens.spacing.small + root.notifReserve))
        : (root.playerActive ? root.musicPillWidth : Tokens.sizes.bar.innerWidth)

    implicitHeight: root.isHorizontal
        ? (root.playerActive ? root.musicPillWidth : Tokens.sizes.bar.innerWidth)
        : (root.playerActive ? (root.musicPillHeight + root.notifReserve) : (icon.implicitHeight + root.preferredTitleHeight + Tokens.spacing.small + root.notifReserve))
    
    readonly property real morphProgress: root.playerActive ? 1.0 : 0.0
    property real animatedMorphProgress: 0.0

    Behavior on animatedMorphProgress {
        enabled: root.isLoaded
        Anim {
            duration: root.playerActive ? 420 : 260
            easing: root.playerActive ? Tokens.anim.expressiveDefaultSpatial : Tokens.anim.expressiveSubtleSpatial
            onRunningChanged: {
                if (!running)
                    Qt.callLater(() => root.applyMorphDock());
            }
        }
    }

    readonly property real notifProgress: root.isNotificationPushed ? 1.0 : 0.0
    property real animatedNotifProgress: 0.0

    Behavior on animatedNotifProgress {
        enabled: root.isLoaded
        Anim {
            duration: 420
            easing: Tokens.anim.expressiveDefaultSpatial
            onRunningChanged: {
                if (!running)
                    Qt.callLater(() => root.applyMorphDock());
            }
        }
    }

    // Dynamically tracks the visual overshoot push into adjacent items
    readonly property real upwardPush: {
        let push = root.awPushOffset;
        if (root.isNotificationPushed && notifPill) {
            push = Math.max(push, (typeof notifPill.upwardPush === "number") ? notifPill.upwardPush : 0);
        }
        return push;
    }

    Binding {
        target: root.bar
        property: "workspacePush"
        value: root.upwardPush
        when: root.bar !== undefined && root.bar !== null
    }

    Loader {
        asynchronous: true
        anchors.fill: parent
        active: false
    }



    // Trailing: Notification Pill (+ Notification Anchor Circle when notifications exist in separate panelMode)
    NotificationPill {
        id: notifPill
        bar: root.bar
        readonly property real anchorSpan: root.notifAnchorSize * root.animatedNotifAnchorProgress
        readonly property real pillLeadingEnd: (root.isHorizontal ? (musicPill.x + musicPill.width) : (musicPill.y + musicPill.height)) + Tokens.spacing.normal
        readonly property real circleLeadingEnd: musicPill.availSpan + Tokens.spacing.normal
        readonly property real leadingEnd: pillLeadingEnd * (1.0 - musicPill.c) + circleLeadingEnd * musicPill.c
        readonly property real availableSpan: Math.max(anchorSpan, (root.isHorizontal ? root.width : root.height) - musicPill.audioReservedSpace - leadingEnd)
        readonly property real activeSpan: root.animatedNotifAnchorProgress > 0.001
            ? Math.max(anchorSpan, anchorSpan + (availableSpan - anchorSpan) * root.animatedNotifProgress)
            : (root.isNotificationPushed ? (availableSpan * root.animatedNotifProgress) : (notifPill.isDismissingLast ? notifPill.lastDismissHeight : 0))

        x: root.isHorizontal ? Math.max(0, (root.width - musicPill.audioReservedSpace) - width) : (parent.width - width) / 2
        y: root.isHorizontal ? (parent.height - height) / 2 : Math.max(0, (root.height - musicPill.audioReservedSpace) - height)
        width: root.isHorizontal ? activeSpan : root.musicPillWidth
        height: root.isHorizontal ? root.musicPillWidth : activeSpan
        opacity: (root.animatedNotifAnchorProgress > 0.001 || root.isNotificationPushed || notifPill.isDismissingLast) ? 1 : 0
        visible: opacity > 0.01
        z: 3
    }

    Binding {
        target: root.bar
        property: "notifPushForce"
        value: notifPill.notifDownwardForce
        when: root.bar !== undefined && root.bar !== null
    }

    // Audio / Brightness Reactive Circle (pops up at end of ActiveWindow pill on volume/brightness change)
    AudioBrightnessCircle {
        id: audioCircle
        bar: root.bar
        monitor: root.monitor
        circleSize: root.musicPillWidth
        x: root.isHorizontal ? (parent.width - width) : (parent.width - width) / 2
        y: root.isHorizontal ? (parent.height - height) / 2 : (parent.height - height)
        z: 4
    }

    Binding {
        target: root.bar
        property: "audioPushForce"
        value: audioCircle.audioDownwardForce
        when: root.bar !== undefined && root.bar !== null
    }

    // Bottom: Active Window / Music Pill (shrinks symmetrically from top/bottom to center capsule, expands back to full height)
    StyledRect {
        id: musicPill

        color: root.pillColor
        radius: Math.min(width / 2, height / 2)
        opacity: root.mediaMorphRendering ? 0 : 1
        visible: true
        transformOrigin: Item.Center
        property real pressScale: 1.0
        readonly property real _pressSpan: Math.max(40, Math.max(width, height))
        readonly property real _pressFirstTarget: Math.max(0.95, 1.0 - 4.0 / _pressSpan)
        readonly property real _pressHoldTarget: Math.max(0.91, 1.0 - 7.0 / _pressSpan)
        scale: pressScale

        SequentialAnimation {
            id: mediaPressDownAnim
            NumberAnimation {
                target: musicPill
                property: "pressScale"
                to: musicPill._pressFirstTarget
                duration: 85
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: musicPill
                property: "pressScale"
                to: musicPill._pressHoldTarget
                duration: 580
                easing.type: Easing.OutExpo
            }
        }

        NumberAnimation {
            id: mediaPressReleaseAnim
            target: musicPill
            property: "pressScale"
            to: 1.0
            duration: 240
            easing.type: Easing.OutBack
            easing.overshoot: 1.25
        }

        Behavior on color {
            CAnim {
                duration: Tokens.anim.durations.expressiveDefaultSpatial
                easing: Tokens.anim.expressiveDefaultSpatial
            }
        }

        readonly property real kineticShift: {
            if (!root.bar) return 0;
            const force = (typeof root.bar.cascadeForce === "number" && !isNaN(root.bar.cascadeForce)) ? root.bar.cascadeForce : 0;
            return force * 0.65;
        }

        property real animatedKineticShift: kineticShift
        Behavior on animatedKineticShift {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }

        readonly property real audioGap: Tokens.spacing.normal
        readonly property real audioReservedSpace: (audioCircle.circleSize + audioGap) * audioCircle.animatedRevealProgress
        readonly property real trailingReserved: audioReservedSpace + root.notifReserve
        readonly property real p: root.animatedMorphProgress
        readonly property real n: root.animatedNotifProgress
        readonly property real mainSpan: root.isHorizontal ? root.width : root.height
        readonly property real activeNotifMinNeeded: Math.max(root.notifReserve, Math.min(256, notifPill.animatedMainSpan) + Tokens.spacing.normal)
        property real latchedNotifMinNeeded: root.isNotificationPushed ? activeNotifMinNeeded : root.notifReserve
        onActiveNotifMinNeededChanged: {
            if (root.isNotificationPushed)
                latchedNotifMinNeeded = activeNotifMinNeeded;
        }
        Connections {
            target: root
            function onIsNotificationPushedChanged() {
                if (root.isNotificationPushed)
                    musicPill.latchedNotifMinNeeded = musicPill.activeNotifMinNeeded;
            }
        }
        readonly property real notifMinNeeded: root.isNotificationPushed ? activeNotifMinNeeded : latchedNotifMinNeeded
        readonly property real effectiveTrailing: trailingReserved + Math.max(0, notifMinNeeded - root.notifReserve) * n
        readonly property real availSpan: Math.max(root.musicPillWidth, mainSpan - effectiveTrailing)
        readonly property bool isSpaceConstrained: root.playerActive ? (availSpan < root.musicPillHeight - 4) : (availSpan < 96)
        property real animatedCompactProgress: isSpaceConstrained ? 1.0 : 0.0
        Behavior on animatedCompactProgress {
            NumberAnimation {
                duration: 380
                easing: Tokens.anim.expressiveDefaultSpatial
            }
        }
        readonly property bool isCompactCircle: isSpaceConstrained
        readonly property real c: animatedCompactProgress
        readonly property real clampedMusicH: Math.min(root.musicPillHeight, availSpan)

        readonly property real rawBaseH: Math.max(root.musicPillWidth, availSpan * (1.0 - p) + clampedMusicH * p) + (animatedKineticShift * (1.0 - c) * (1.0 - p))
        readonly property real baseH: Math.max(root.musicPillWidth, Math.min(availSpan, rawBaseH))
        readonly property real maxBaseY: Math.max(0, availSpan - baseH)
        readonly property real baseY: Math.max(0, Math.min(maxBaseY, (p * Math.max(0, (availSpan - clampedMusicH) / 2)) + (animatedKineticShift * (p * 0.65))))
        readonly property real finalMainSize: baseH * (1.0 - c) + root.musicPillWidth * c
        readonly property real circleCenterPos: Math.max(0, Math.min(Math.max(0, availSpan - root.musicPillWidth), (availSpan - root.musicPillWidth) / 2 + (root.isNotificationPushed ? 0 : animatedKineticShift * 0.385)))
        readonly property real finalMainPos: baseY * (1.0 - c) + circleCenterPos * c
        readonly property real crossSize: parent
            ? (root.isHorizontal ? parent.height : parent.width)
            : (root.playerActive ? root.musicPillWidth : Tokens.sizes.bar.innerWidth)

        x: root.isHorizontal ? finalMainPos : (parent ? (parent.width - width) / 2 : 0)
        y: root.isHorizontal ? (parent ? (parent.height - height) / 2 : 0) : finalMainPos
        width: root.isHorizontal ? finalMainSize : crossSize
        height: root.isHorizontal ? crossSize : finalMainSize

        property real pillAlpha: 1



        // ── Ambient Glow (Single-Pass Analytical SDF ShaderEffect) ────────
        ShaderEffect {
            id: glowShader
            anchors.fill: parent
            z: 0
            visible: opacity > 0.01
            opacity: root.playerActive ? 1 : 0
            Behavior on opacity {
                SequentialAnimation {
                    PauseAnimation { duration: root.playerActive ? Tokens.anim.durations.expressiveFastEffects : 0 }
                    NumberAnimation {
                        duration: Tokens.anim.durations.expressiveDefaultEffects
                        easing: Tokens.anim.emphasizedDecel
                    }
                }
            }

            property color uAccentColor: root.musicAccent
            property vector2d uLightPos: Qt.vector2d(artFrame.x + artFrame.width / 2, artFrame.y + artFrame.height / 2)
            property vector2d uSize: Qt.vector2d(musicPill.width, musicPill.height)
            property real uRadius: musicPill.radius

            fragmentShader: Quickshell.shellPath("assets/shaders/music_pill_glow.frag.qsb")
        }

        Item {
            id: visualizerContainer
            anchors.fill: parent
            
            // Fades in/out smoothly without destroying the item
            visible: opacity > 0.01
            opacity: root.mediaVisualizerActive ? 1 : 0
            Behavior on opacity {
                SequentialAnimation {
                    PauseAnimation { duration: root.mediaVisualizerActive ? Tokens.anim.durations.expressiveFastEffects : 0 }
                    Anim { type: root.mediaVisualizerActive ? Anim.DefaultEffects : Anim.FastEffects }
                }
            }

            // Keeps the mask active during the fade-out, fixing the clipping leak!
            layer.enabled: visible
            layer.smooth: true
            layer.effect: OpacityMask {
                maskSource: visualizerMask
            }

            Item {
                id: visualizerMask
                anchors.fill: parent
                layer.enabled: true
                layer.smooth: true
                visible: false

                Rectangle {
                    anchors.fill: parent
                    radius: musicPill.radius
                    color: "black"
                    antialiasing: true
                    smooth: true
                }
            }

            NeonWaveVisualizer {
                anchors.fill: parent
                accentColor: root.musicAccent
                numBands: 32
                maxHeightRatio: 0.76
                topFadeRatio: 0.12
                valueMultiplier: 1.42
                active: root.mediaVisualizerActive && (root.ownsVisualizer || root.mediaMorphCollapsing)
                frameInterval: root.visualizerFrameInterval
            }
        }

        // ── Tap-to-expand — z:0, buttons are z:2 so they get events first ──
        Rectangle {
            anchors.fill: parent
            radius: musicPill.radius
            color: Colours.palette.m3onSurface
            opacity: musicPillMouse.pressed ? 0.12 : (musicPillMouse.containsMouse ? 0.06 : 0)
            visible: opacity > 0.001
            border.width: 0
            border.color: "transparent"
            antialiasing: true
            smooth: true
            z: 1

            Behavior on opacity {
                NumberAnimation { duration: 120 }
            }
        }

        MouseArea {
            id: musicPillMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            z: 0
            onPressedChanged: {
                if (pressed) {
                    mediaPressReleaseAnim.stop();
                    mediaPressDownAnim.restart();
                } else {
                    mediaPressDownAnim.stop();
                    mediaPressReleaseAnim.restart();
                }
            }
            onClicked: mouse => {
                mouse.accepted = true;
                root.triggerPillExpand();
            }
        }

            // ── Art + controls — z:2 guarantees events hit buttons first ──
            Item {
                id: controlsRow
                z: 2
                anchors.fill: parent
                clip: true
                opacity: Math.max(0, Math.min(1, (root.animatedMorphProgress - 0.2) / 0.8))
                visible: opacity > 0.01

                Item {
                    id: controlsContainer
                    anchors.centerIn: parent
                    width: root.isHorizontal ? (musicPill.isCompactCircle ? root.musicPillWidth : root.musicPillHeight) : parent.width
                    height: root.isHorizontal ? parent.height : (musicPill.isCompactCircle ? root.musicPillWidth : root.musicPillHeight)

                    Item {
                        id: artFrame
                        x: root.isHorizontal ? (musicPill.isCompactCircle ? ((parent.width - width) / 2) : 4) : ((parent.width - width) / 2)
                        y: root.isHorizontal ? ((parent.height - height) / 2) : (musicPill.isCompactCircle ? ((parent.height - height) / 2) : 4)
                        width: root.musicArtSize
                        height: root.musicArtSize

                        Behavior on x {
                            enabled: root.isHorizontal
                            Anim {
                                type: Anim.DefaultSpatial
                            }
                        }

                        Behavior on y {
                            enabled: !root.isHorizontal
                            Anim {
                                type: Anim.DefaultSpatial
                            }
                        }

                        // Ambient glow moved to StyledClippingRect at musicPill level

                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: 1
                            radius: width / 2
                            color: Qt.alpha(Colours.palette.m3shadow, 0.26)
                            antialiasing: true
                            opacity: root.hasMusicArt ? 0.46 : 0.0
                            layer.enabled: opacity > 0.01
                            layer.effect: MultiEffect {
                                shadowEnabled: true
                                shadowColor: Qt.alpha(Colours.palette.m3shadow, 0.42)
                                shadowOpacity: 0.34
                                shadowBlur: 0.55
                                shadowHorizontalOffset: 0
                                shadowVerticalOffset: 2
                            }
                        }

                        Item {
                            id: barArtContainer
                            anchors.fill: parent

                            layer.enabled: true
                            layer.effect: CircleMask {}

                            Rectangle {
                                anchors.fill: parent
                                color: root.hasMusicArt ? Qt.alpha(Players.musicOnSurfaceColor, 0.10) : Qt.alpha(root.musicAccent, 0.22)
                            }

                            Image {
                                id: barArtImage
                                anchors.fill: parent
                                source: root.barArtSource
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize: Qt.size(root.musicArtSize, root.musicArtSize)
                                opacity: status === Image.Ready && source !== "" ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "music_note"
                                color: root.hasMusicArt ? (Colours.light ? Players.musicOnSurfaceColor : Qt.alpha(Players.musicOnSurfaceColor, 0.4)) : root.musicOnAccent
                                iconPointSize: Tokens.font.size.normal
                                fill: 1
                                visible: !root.hasMusicArt || barArtImage.status !== Image.Ready
                            }
                        }
                    }

                    // Transport controls — smooth slide & fade during circle ↔ pill morph
                    GridLayout {
                        id: transportControls
                        columns: root.isHorizontal ? 3 : 1
                        rows: root.isHorizontal ? 1 : 3
                        rowSpacing: 6
                        columnSpacing: 6
                        x: root.isHorizontal ? 50 : (parent.width - width) / 2
                        y: root.isHorizontal ? (parent.height - height) / 2 : 50
                        opacity: musicPill.isCompactCircle ? 0 : 1
                        visible: opacity > 0.01

                        Behavior on opacity {
                            Anim { type: transportControls.opacity === 0 ? Anim.FastEffects : Anim.DefaultEffects }
                        }

                        transform: Translate {
                            x: root.isHorizontal ? (musicPill.isCompactCircle ? 18 : 0) : 0
                            y: root.isHorizontal ? 0 : (musicPill.isCompactCircle ? 18 : 0)
                            Behavior on x {
                                enabled: root.isHorizontal
                                Anim {
                                    duration: 300
                                    easing: Tokens.anim.expressiveDefaultSpatial
                                }
                            }
                            Behavior on y {
                                enabled: !root.isHorizontal
                                Anim {
                                    duration: 300
                                    easing: Tokens.anim.expressiveDefaultSpatial
                                }
                            }
                        }

                        // prev
                        MorphControlButton {
                            id: prevSkipBtn
                            iconName: "skip_previous"
                            balancedSkipIcon: true
                            skipIconScale: 0.86
                            iconSize: Tokens.font.size.large
                            onClicked: Players.previous()
                        }

                        // play
                        MorphControlButton {
                            id: playPillBtn
                            emphasized: true
                            iconName: root.isMusicPlaying ? "pause" : "play_arrow"
                            iconSize: Tokens.font.size.larger
                            onClicked: Players.togglePlaying()
                        }

                        // next
                        MorphControlButton {
                            id: nextSkipBtn
                            iconName: "skip_next"
                            balancedSkipIcon: true
                            skipIconScale: 0.86
                            iconSize: Tokens.font.size.large
                            onClicked: Players.next()
                        }
                    }
                }
            }
            // ── Window info — shown when no music player is active ──
            Item {
                id: windowInfoContainer
                anchors.fill: parent
                clip: true
                opacity: Math.max(0, Math.min(1, (1.0 - root.animatedMorphProgress * 2.0)))
                visible: opacity > 0.01

                Item {
                    id: windowInfoContent
                    anchors.centerIn: parent
                    width: root.isHorizontal ? (musicPill.isCompactCircle ? root.musicPillWidth : (icon.width + Tokens.spacing.small + windowTitleText.width)) : parent.width
                    height: root.isHorizontal ? parent.height : (musicPill.isCompactCircle ? root.musicPillWidth : (icon.height + Tokens.spacing.small + windowTitleText.height))

                    MaterialIcon {
                        id: icon
                        x: root.isHorizontal ? (musicPill.isCompactCircle ? ((parent.width - width) / 2) : 0) : ((parent.width - width) / 2)
                        y: root.isHorizontal ? ((parent.height - height) / 2) : (musicPill.isCompactCircle ? ((parent.height - height) / 2) : 0)
                        animate: false
                        text: root.isMusicPlaying ? "music_note" : Icons.getAppCategoryIcon((Hypr.activeToplevel && Hypr.activeToplevel.lastIpcObject) ? Hypr.activeToplevel.lastIpcObject.class : "", "desktop_windows")
                        color: root.colour

                        Behavior on x {
                            enabled: root.isHorizontal
                            Anim {
                                type: Anim.DefaultSpatial
                            }
                        }

                        Behavior on y {
                            enabled: !root.isHorizontal
                            Anim {
                                type: Anim.DefaultSpatial
                            }
                        }
                    }

                    StyledText {
                        id: windowTitleText
                        x: root.isHorizontal ? (icon.x + icon.width + Tokens.spacing.small) : ((parent.width - width) / 2)
                        y: root.isHorizontal ? ((parent.height - height) / 2) : (icon.y + icon.height + Tokens.spacing.small)
                        textPointSize: Tokens.font.size.smaller
                        font.family: Tokens.font.family.mono
                        color: root.colour
                        width: root.isHorizontal ? implicitWidth : implicitHeight
                        height: root.isHorizontal ? implicitHeight : implicitWidth
                        visible: opacity > 0.01
                        opacity: (root.playerActive || musicPill.isCompactCircle) ? 0 : 1

                        Behavior on opacity {
                            Anim { type: windowTitleText.opacity === 0 ? Anim.FastEffects : Anim.DefaultEffects }
                        }

                        transform: [
                            Translate {
                                x: (!root.isHorizontal && root.Config.bar.activeWindow.inverted) ? (-windowTitleText.implicitWidth + windowTitleText.implicitHeight) : 0
                            },
                            Rotation {
                                angle: root.isHorizontal ? 0 : (root.Config.bar.activeWindow.inverted ? 270 : 90)
                                origin.x: windowTitleText.implicitHeight / 2
                                origin.y: windowTitleText.implicitHeight / 2
                            }
                        ]

                        TextMetrics {
                            id: metrics
                            text: root.windowTitle
                            font.pointSize: Tokens.font.size.smaller
                            font.family: Tokens.font.family.mono
                            elide: Qt.ElideRight
                            elideWidth: root.titleSlotHeight
                            onTextChanged: windowTitleText.text = elidedText
                            onElideWidthChanged: windowTitleText.text = elidedText
                        }
                    }
                }
            }

        property real pillScale: 1.0
        transform: [
            Scale {
                origin.x: musicPill.width / 2
                origin.y: musicPill.height / 2
                xScale: musicPill.pillScale
                yScale: musicPill.pillScale
            }
        ]

        SequentialAnimation {
            id: pillPressSpring
            NumberAnimation {
                target: musicPill
                property: "pillScale"
                to: 0.94
                duration: Tokens.anim.durations.expressiveFastEffects
                easing: Tokens.anim.expressiveFastSpatial
            }
            NumberAnimation {
                target: musicPill
                property: "pillScale"
                to: 1.0
                duration: Tokens.anim.durations.expressiveFastSpatial
                easing: Tokens.anim.expressiveDefaultSpatial
            }
        }
    }

    Behavior on implicitWidth {
        enabled: !root.isHorizontal
        Anim {
            duration: root.playerActive ? 420 : 260
            easing: root.playerActive ? Tokens.anim.expressiveDefaultSpatial : Tokens.anim.expressiveSubtleSpatial
        }
    }

    Behavior on implicitHeight {
        enabled: root.isHorizontal
        Anim {
            duration: root.playerActive ? 420 : 260
            easing: root.playerActive ? Tokens.anim.expressiveDefaultSpatial : Tokens.anim.expressiveSubtleSpatial
        }
    }
}
