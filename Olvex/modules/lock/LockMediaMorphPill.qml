import QtQuick
import QtQuick.Layouts
import Quickshell
import M3Shapes
import Olvex.Components
import Olvex.Config
import Olvex.Services
import qs.components
import qs.components.effects
import qs.services
import "cat"

Item {
    id: mediaPill

    required property var lock
    property real elementOpacity: 1.0
    property bool blurActive: false
    property color surfaceColor: Qt.alpha(
        Colours.palette.m3surfaceContainerHigh,
        blurActive ? Math.min(1.0, elementOpacity * 0.64) : elementOpacity
    )
    property bool showBlurPlate: true
    property real motionOffset: 0
    property real motionOffsetX: 0
    property real motionOffsetY: 0
    property real compactWidthOverride: 0
    property real compactHeightOverride: 0
    property real expandedWidthOverride: 0
    property bool useAbsolutePos: false
    property real startX: 0
    property real startY: 0
    property real endX: 0
    property real endY: 0

    property bool expanded: false
    property bool allowTapToggle: true
    property bool showCatWhenInactive: true
    signal collapseRequested
    property real compactFade: 1.0
    readonly property bool morphAnimating: mediaExpandTrans.running || mediaCollapseTrans.running
    readonly property bool hasActiveMedia: !!Players.active && Players.active.playbackStatus !== "Stopped"
    readonly property bool isPlaying: Players.active !== null && Players.activeIsPlaying
    readonly property bool ownsVisualizer: VisualizerState.isOwnerActive("lockPill") || VisualizerState.visibleOwner === "lockPill"
    readonly property int visualizerFrameInterval: 33
    property bool visualizerLoaded: hasActiveMedia

    // MediaMorphOverlay exact timing & easing tokens
    readonly property int expandDur: 450
    readonly property int collapseDur: 360
    readonly property var spatialEasing: Tokens.anim.expressiveDefaultSpatial
    readonly property var spatialEasingDecel: Tokens.anim.emphasizedDecel
    readonly property int contentRevealDelay: 110
    readonly property int progressRevealDelay: 140

    readonly property bool showCompactPrev: compactW >= 260
    readonly property bool showCompactNext: compactW >= 120
    readonly property real titleW: compactWidthOverride > 0
        ? Math.max(40, compactWidthOverride - (showCompactPrev ? 156 : 124))
        : Math.min(compactTitleMetric.implicitWidth, 144)
    readonly property real autoCompactW: hasActiveMedia
        ? (8 + 28 + 8 + Math.min(compactTitleMetric.implicitWidth, 144) + 8 + 28 + 6 + 28 + 8)
        : 220
    readonly property real compactW: compactWidthOverride > 0 ? compactWidthOverride : autoCompactW
    readonly property real compactH: compactHeightOverride > 0 ? compactHeightOverride : 44
    readonly property real expandedW: expandedWidthOverride > 0 ? expandedWidthOverride : 360
    readonly property real expandedH: 148
    readonly property real controlsStartX: Math.round(100 + Math.max(0, (expandedW - 114 - 128) / 2))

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

    clip: false
    visible: opacity > 0.01
    opacity: (hasActiveMedia || showCatWhenInactive) ? 1 : 0
    width: compactW
    height: compactH
    implicitWidth: width
    implicitHeight: height
    property real radius: 22

    Behavior on opacity { Anim {} }

    state: expanded ? "expanded" : "compact"

    states: [
        State {
            name: "compact"
            PropertyChanges {
                target: mediaPill
                x: mediaPill.useAbsolutePos ? mediaPill.startX : mediaPill.x
                y: mediaPill.useAbsolutePos ? mediaPill.startY : mediaPill.y
                width: mediaPill.compactW
                height: mediaPill.compactH
                radius: mediaPill.compactH / 2
                compactFade: 1.0
            }
            PropertyChanges {
                target: sharedArt
                x: mediaPill.showCompactNext ? 8 : 4
                y: Math.round((mediaPill.compactH - (mediaPill.showCompactNext ? 28 : 30)) / 2)
                width: mediaPill.showCompactNext ? 28 : 30
                height: mediaPill.showCompactNext ? 28 : 30
                radius: mediaPill.showCompactNext ? 14 : 15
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
                x: mediaPill.compactW - 104
                y: 8
                width: 28
                height: 28
                iconSize: 15
                opacity: mediaPill.showCompactPrev ? 1 : 0
            }
            PropertyChanges {
                target: playBtn
                x: mediaPill.showCompactNext ? (mediaPill.compactW - 70) : (mediaPill.compactW - 34)
                y: Math.round((mediaPill.compactH - (mediaPill.showCompactNext ? 28 : 30)) / 2)
                width: mediaPill.showCompactNext ? 28 : 30
                height: mediaPill.showCompactNext ? 28 : 30
                iconSize: mediaPill.showCompactNext ? 16 : 14
            }
            PropertyChanges {
                target: nextBtn
                x: mediaPill.compactW - 36
                y: 8
                width: 28
                height: 28
                iconSize: 15
                opacity: mediaPill.showCompactNext ? 1 : 0
            }
        },
        State {
            name: "expanded"
            PropertyChanges {
                target: mediaPill
                x: mediaPill.useAbsolutePos ? mediaPill.endX : mediaPill.x
                y: mediaPill.useAbsolutePos ? mediaPill.endY : mediaPill.y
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
                x: mediaPill.controlsStartX
                y: 62
                width: 32
                height: 32
                iconSize: 16
                opacity: 1
            }
            PropertyChanges {
                target: playBtn
                x: mediaPill.controlsStartX + 44
                y: 58
                width: 40
                height: 40
                iconSize: 22
            }
            PropertyChanges {
                target: nextBtn
                x: mediaPill.controlsStartX + 96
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
                    target: mediaPill
                    property: "compactFade"
                    to: 0.0
                    duration: 110
                    easing: Tokens.anim.expressiveFastSpatial
                }
                SequentialAnimation {
                    PauseAnimation { duration: mediaPill.contentRevealDelay }
                    NumberAnimation {
                        target: prevBtn
                        property: "opacity"
                        to: 1
                        duration: mediaPill.expandDur - mediaPill.contentRevealDelay
                        easing: mediaPill.spatialEasingDecel
                    }
                }
                SequentialAnimation {
                    PauseAnimation { duration: mediaPill.contentRevealDelay }
                    NumberAnimation {
                        target: trackInfoCol
                        properties: "opacity,y"
                        duration: mediaPill.expandDur - mediaPill.contentRevealDelay
                        easing: mediaPill.spatialEasingDecel
                    }
                }
                SequentialAnimation {
                    PauseAnimation { duration: mediaPill.progressRevealDelay }
                    NumberAnimation {
                        target: progressWrap
                        property: "opacity"
                        to: 1
                        duration: mediaPill.expandDur - mediaPill.progressRevealDelay
                        easing: mediaPill.spatialEasingDecel
                    }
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
                    properties: "x,y,width,height"
                    duration: mediaPill.collapseDur
                    easing: Tokens.anim.emphasized
                }
                NumberAnimation {
                    targets: [prevBtn, playBtn, nextBtn]
                    property: "iconSize"
                    duration: Math.round(mediaPill.collapseDur * 0.65)
                    easing: mediaPill.spatialEasing
                }
                NumberAnimation {
                    targets: [mediaPill, sharedArt]
                    property: "radius"
                    duration: Math.round(mediaPill.collapseDur * 0.78)
                    easing: mediaPill.spatialEasing
                }
                NumberAnimation {
                    targets: [trackInfoCol, progressWrap]
                    property: "opacity"
                    duration: Math.round(mediaPill.collapseDur * 0.32)
                    easing: mediaPill.spatialEasing
                }
                NumberAnimation {
                    target: prevBtn
                    property: "opacity"
                    to: mediaPill.showCompactPrev ? 1 : 0
                    duration: Math.round(mediaPill.collapseDur * 0.32)
                    easing: mediaPill.spatialEasing
                }
                NumberAnimation {
                    target: nextBtn
                    property: "opacity"
                    to: mediaPill.showCompactNext ? 1 : 0
                    duration: Math.round(mediaPill.collapseDur * 0.32)
                    easing: mediaPill.spatialEasing
                }
                NumberAnimation {
                    target: trackInfoCol
                    property: "y"
                    to: 24
                    duration: Math.round(mediaPill.collapseDur * 0.32)
                    easing: mediaPill.spatialEasing
                }
                SequentialAnimation {
                    PauseAnimation {
                        duration: Math.round(mediaPill.collapseDur * 0.28)
                    }
                    NumberAnimation {
                        target: mediaPill
                        property: "compactFade"
                        to: 1.0
                        duration: Math.round(mediaPill.collapseDur * 0.55)
                        easing: Tokens.anim.expressiveDefaultSpatial
                    }
                }
            }
        }
    ]

    // Frosted wallpaper backdrop plate
    StyledClippingRect {
        anchors.fill: parent
        radius: mediaPill.radius
        visible: mediaPill.showBlurPlate && mediaPill.blurActive
        color: "transparent"

        ShaderEffectSource {
            anchors.fill: parent
            sourceItem: (mediaPill.showBlurPlate && mediaPill.blurActive && mediaPill.lock) ? mediaPill.lock.blurredWallpaper : null
            textureSize: Qt.size(256, 128)
            sourceRect: {
                if (!mediaPill.showBlurPlate || !mediaPill.blurActive || !mediaPill.lock || !mediaPill.lock.rootItem)
                    return Qt.rect(0, 0, 0, 0);
                const _track = mediaPill.motionOffset + mediaPill.motionOffsetX + mediaPill.motionOffsetY
                    + mediaPill.x + mediaPill.y + mediaPill.width + mediaPill.height;
                const pt = mediaPill.mapToItem(mediaPill.lock.rootItem, 0, 0);
                if (!pt || pt.x === undefined || pt.y === undefined || Number.isNaN(pt.x) || Number.isNaN(pt.y))
                    return Qt.rect(0, 0, 0, 0);
                const s = (mediaPill.lock && mediaPill.lock.uiScale !== undefined) ? mediaPill.lock.uiScale : 1.0;
                return Qt.rect(
                    Math.max(0, pt.x * s),
                    Math.max(0, pt.y * s),
                    mediaPill.width * s,
                    mediaPill.height * s
                );
            }
            live: true
            smooth: true
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: mediaPill.radius
        color: mediaPill.surfaceColor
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
                    active: mediaPill.hasActiveMedia && !mediaPill.morphAnimating && mediaPill.ownsVisualizer && (!mediaPill.lock || (mediaPill.lock.contentReady && !mediaPill.lock.unlocking))
                    frameInterval: mediaPill.visualizerFrameInterval
                    externallyDriven: false
                }
            }
        }
    }

    // Background tap to toggle expand/collapse
    TapHandler {
        enabled: mediaPill.hasActiveMedia
        onTapped: {
            if (mediaPill.allowTapToggle)
                mediaPill.expanded = !mediaPill.expanded;
            else
                mediaPill.collapseRequested();
        }
    }

    // Inactive Cat Peek Fallback
    StyledClippingRect {
        anchors.fill: parent
        z: 3
        radius: mediaPill.radius
        color: "transparent"
        visible: opacity > 0.01
        opacity: (!mediaPill.hasActiveMedia && mediaPill.showCatWhenInactive) ? 1 : 0
        Behavior on opacity { Anim { type: Anim.DefaultEffects } }

        Loader {
            anchors.fill: parent
            active: !mediaPill.hasActiveMedia && mediaPill.showCatWhenInactive
            sourceComponent: Component {
                CatScene {
                    lock: mediaPill.lock
                    layout: "peek"
                    running: !mediaPill.lock || (mediaPill.lock.contentReady && !mediaPill.lock.unlocking)
                }
            }
        }
    }

    // Hardware-clipped foreground stage so morphing elements never overflow rounded corners
    StyledClippingRect {
        id: foregroundStage
        anchors.fill: parent
        z: 4
        radius: mediaPill.radius
        color: "transparent"
        visible: opacity > 0.01
        opacity: mediaPill.hasActiveMedia ? 1 : 0
        Behavior on opacity { Anim { type: Anim.DefaultEffects } }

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
        visible: mediaPill.compactW >= 120 && opacity > 0.01
    }

    // ── Expanded Track Info (title + artist) ─────────────────────────
    Column {
        id: trackInfoCol
        z: 5
        x: 100
        y: 24
        width: mediaPill.expandedW - 114
        spacing: 3
        opacity: 0
        visible: opacity > 0.01

        MarqueeText {
            width: parent.width
            text: mediaPill.hasActiveMedia
                ? (Players.active && Players.active.trackTitle ? Players.active.trackTitle : qsTr("Unknown Title"))
                : qsTr("No Active Media")
            color: Players.musicOnSurfaceColor
            textPointSize: 14.5
            font.family: Tokens.font.family.sans
            font.weight: 760
            font.letterSpacing: 0.12
            running: mediaPill.expanded && mediaPill.hasActiveMedia && (!mediaPill.lock || (mediaPill.lock.contentReady && !mediaPill.lock.unlocking))
        }

        StyledText {
            width: parent.width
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
                    running: waveIndicator.amplitudeMultiplier > 0.001 && mediaPill.expanded && (!mediaPill.lock || (mediaPill.lock.contentReady && !mediaPill.lock.unlocking))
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
