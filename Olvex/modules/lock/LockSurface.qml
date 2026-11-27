
import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import Olvex.Config
import "../olvex/background" as OlvexBg
import "../drawers"
import qs.components
import qs.services
import qs.utils

WlSessionLockSurface {
    id: root

    required property WlSessionLock lock
    required property Pam pam

    readonly property real uiScale: UiScale.forScreen(root.screen)
    readonly property alias unlocking: unlockAnim.running
    readonly property var validStyles: ["card", "minimal", "command-bar", "diagonal-cascade", "split-curtain", "unified-dock"]
    readonly property string configuredStyle: validStyles.includes(GlobalConfig.lock.style) ? GlobalConfig.lock.style : "card"
    property string effectiveStyle: configuredStyle
    // Triggers directional slides in Content.qml and Center.qml
    property bool contentReady: false
    // Pointer position in surface coordinates + presence (fed by cursorTracker).
    property point cursorPos: Qt.point(-1, -1)
    property bool cursorInside: false

    // screen can briefly be null right at lock-surface creation, before the
    // compositor assigns it — guard instead of dereferencing .name directly.
    contentItem.Config.screen: screen ? screen.name : ""
    contentItem.Tokens.screen: screen ? screen.name : ""

    // Transparent — wallpaper renders directly, no flash
    color: "transparent"

    // Fades in shortly after load to prevent desktop bleed-through under the blur
    Rectangle {
        id: solidBackdrop
        anchors.fill: parent
        color: "black"
        z: -2
        opacity: 0
    }

    // ── Wallpaper with optional blur/dim ─────────────────────────────────────
    readonly property alias wallpaperItem: wallpaper

    OlvexBg.BackgroundWallpaper {
        id: wallpaper
        anchors.fill: parent
        screen: root.screen
        immediateVideo: true
        z: -2
        scale: 1.0
    }

    readonly property bool wallEffectActive: GlobalConfig.lock.blurBackground || GlobalConfig.lock.dimWallpaper

    ShaderEffectSource {
        id: wallBlurSource
        anchors.fill: parent
        sourceItem: root.wallEffectActive ? wallpaper : null
        live: root.wallEffectActive
        visible: false
        textureSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
        smooth: true
    }

    MultiEffect {
        id: wallEffect
        anchors.fill: parent
        z: -1
        source: wallBlurSource
        visible: root.wallEffectActive
        autoPaddingEnabled: false
        blurEnabled: GlobalConfig.lock.blurBackground
        blur: GlobalConfig.lock.blurBackground ? 1.0 : 0.0
        blurMax: Math.max(1, Math.min(64, GlobalConfig.lock.blurRadius || 48))
        saturation: GlobalConfig.lock.blurBackground ? -0.15 : 0.0
        contrast: GlobalConfig.lock.blurBackground ? 0.05 : 0.0
        colorizationColor: "black"
        colorization: GlobalConfig.lock.dimWallpaper ? 0.40 : 0.0
        layer.enabled: root.wallEffectActive
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
    }

    // ── Shared Card Backdrop Blur Buffer ────────────────────────────────────
    // Downsampled 2x + single-pass MultiEffect for zero frame drops on iGPU/dGPU.
    // Idle GPU cost is 0% when using static wallpaper.
    readonly property bool cardBlurActive: (GlobalConfig.appearance.transparency.blur !== false) && (GlobalConfig.lock.cardBlur !== false) && !GlobalConfig.lock.blurBackground
    readonly property bool wallpaperLive: wallpaper.liveWallpaperActive

    ShaderEffectSource {
        id: cardBlurSource
        anchors.fill: parent
        sourceItem: root.cardBlurActive ? wallpaper : null
        live: root.wallpaperLive
        visible: false
        textureSize: Qt.size(Math.max(1, Math.round(width / 3)), Math.max(1, Math.round(height / 3)))
        smooth: true
    }

    MultiEffect {
        id: cardBlurEffect
        anchors.fill: parent
        source: cardBlurSource
        visible: root.cardBlurActive
        z: -99
        autoPaddingEnabled: false
        blurEnabled: root.cardBlurActive
        blur: 1.0
        blurMax: Math.max(1, Math.min(64, GlobalConfig.lock.blurRadius || 48))
        saturation: -0.12
        contrast: 0.05
        layer.enabled: root.cardBlurActive
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
    }

    // Blurred wallpaper exposed to cards: if wallpaper is already blurred, use it directly.
    // Otherwise use cardBlurEffect if card blur is active.
    readonly property Item blurredWallpaper: GlobalConfig.lock.blurBackground ? wallEffect : (root.cardBlurActive ? cardBlurEffect : null)
    readonly property alias rootItem: lockContent

    Connections {
        target: wallpaper
        function onSourceChanged() {
            if (root.cardBlurActive)
                cardBlurSource.scheduleUpdate();
        }
    }

    // ── Appear once Wayland configure geometry + Loader layout are ready ─────
    function tryStartEntrance() {
        if (root.contentReady || root.width <= 0 || root.height <= 0 || content.status !== Loader.Ready)
            return;
        Qt.callLater(() => {
            if (!root.contentReady && root.width > 0 && root.height > 0 && content.status === Loader.Ready)
                root.contentReady = true;
        });
    }

    onWidthChanged: tryStartEntrance()
    onHeightChanged: tryStartEntrance()

    Component.onCompleted: {
        lockContent.opacity = 1
        statusBar.opacity = 1
        backdropFadeIn.start()
        if (root.cardBlurActive)
            cardBlurSource.scheduleUpdate()
        tryStartEntrance()
    }

    NumberAnimation {
        id: backdropFadeIn
        target: solidBackdrop; property: "opacity"
        from: 0; to: 1
        duration: 400
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: backdropFadeOut
        target: solidBackdrop; property: "opacity"
        from: 1; to: 0
        duration: 400
        easing.type: Easing.InCubic
    }

    function useCardFallback() {
        if (effectiveStyle !== "card")
            effectiveStyle = "card";
    }

    Connections {
        target: root.lock
        function onUnlock() { unlockAnim.start() }
    }

    Connections {
        target: GlobalConfig.lock
        function onStyleChanged() { root.effectiveStyle = root.configuredStyle }
    }

    // ── EXIT: fire wallpaper zoom-out, wait for cards+zoom to finish, unlock ──
    SequentialAnimation {
        id: unlockAnim

        ScriptAction {
            script: {
                LockState.unlocking = true;
                backdropFadeOut.start();
            }
        }

        // Wait for all staggered card exits + reverse clock morph to finish (~860ms)
        PauseAnimation { duration: 860 }

        // Reveal DesktopClock on the desktop layer before unmapping LockSurface
        // so the compositor swaps seamlessly with zero blink.
        ScriptAction {
            script: {
                LockState.lockClockVisible = false;
            }
        }

        PauseAnimation { duration: 35 }

        ScriptAction {
            script: {
                root.lock.locked = false;
                LockState.locked = false;
                LockState.unlocking = false;
            }
        }
    }

    // ── Content ───────────────────────────────────────────────────────────────
    Item {
        id: lockContent
        x: 0
        y: 0
        transformOrigin: Item.TopLeft
        scale: root.uiScale
        width: UiScale.virtualWidth(root.width, root.uiScale)
        height: UiScale.virtualHeight(root.height, root.uiScale)
        opacity: 0  // set to 1 in onCompleted

        // Passive pointer tracker (does not consume events). Used by the idle cat.
        HoverHandler {
            id: cursorTracker
            onPointChanged: root.cursorPos = point.position
            onHoveredChanged: root.cursorInside = hovered
        }

        Loader {
            id: content
            anchors.fill: parent
            asynchronous: false
            sourceComponent: {
                switch (root.effectiveStyle) {
                case "minimal": return minimalContentComponent;
                case "command-bar": return commandBarContentComponent;
                case "diagonal-cascade": return diagonalCascadeContentComponent;
                case "split-curtain": return splitCurtainContentComponent;
                case "unified-dock": return unifiedDockContentComponent;
                default: return cardContentComponent;
                }
            }

            onStatusChanged: {
                if (status === Loader.Error) root.useCardFallback()
                if (status === Loader.Ready) {
                    item.forceActiveFocus()
                    root.tryStartEntrance()
                }
            }
        }

        // ── Charging Ripple Effect (Android 16/17 style) ──────────────────────────
        ChargingRipple {
            id: chargingRipple
            anchors.fill: parent
            z: 9999
        }
    }

    // ── Bottom status bar ─────────────────────────────────────────────────────
    Item {
        id: statusBar

        anchors {
            left: parent.left; right: parent.right; bottom: parent.bottom
            leftMargin: Tokens.padding.large * 3
            rightMargin: Tokens.padding.large * 3
            bottomMargin: Tokens.padding.large * 2
        }
        implicitHeight: leftRow.implicitHeight
        visible: false
        opacity: 0  // set to 1 in onCompleted

        Row {
            id: leftRow
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.spacing.large * 2

            Row {
                spacing: Tokens.spacing.small
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    width: 6; height: 6; radius: 3
                    color: Colours.palette.m3secondary
                    anchors.verticalCenter: parent.verticalCenter

                    // Only run while the status bar is actually shown (card style).
                    // In minimal style statusBar is invisible, so this infinite blink
                    // would otherwise keep the animation driver awake for nothing.
                    SequentialAnimation on opacity {
                        running: root.lock.locked && statusBar.visible && root.contentReady && !root.unlocking; loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 800 }
                        NumberAnimation { to: 1.0; duration: 800 }
                    }
                }

                StyledText {
                    text: qsTr("Network Active")
                    color: Colours.palette.m3outline
                    font.family: Tokens.font.family.mono
                    textPointSize: Tokens.font.size.smaller
                    font.weight: 500
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        StyledText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Olvex v1.0"
            color: Qt.alpha(Colours.palette.m3outline, 0.5)
            font.family: Tokens.font.family.mono
            textPointSize: Tokens.font.size.smaller
        }
    }

    Component {
        id: cardContentComponent
        Content { lock: root }
    }

    Component {
        id: minimalContentComponent
        MinimalLockContent {
            lock: root
            pam: root.pam
            screen: root.screen
        }
    }

    Component {
        id: commandBarContentComponent
        CommandBarLockContent {
            lock: root
            pam: root.pam
            screen: root.screen
        }
    }

    Component {
        id: diagonalCascadeContentComponent
        DiagonalCascadeLockContent {
            lock: root
            pam: root.pam
            screen: root.screen
        }
    }

    Component {
        id: splitCurtainContentComponent
        SplitCurtainLockContent {
            lock: root
            pam: root.pam
            screen: root.screen
        }
    }

    Component {
        id: unifiedDockContentComponent
        UnifiedDockLockContent {
            lock: root
            pam: root.pam
            screen: root.screen
        }
    }
}
