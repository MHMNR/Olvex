import QtQuick
import QtQuick.Layouts
import Quickshell
import M3Shapes
import Olvex.Components
import Olvex.Config
import Olvex.Services
import qs.components
import qs.components.controls
import qs.components.effects
import qs.services

Item {
    id: root

    anchors.fill: parent
    z: 22

    required property var lock
    property real elementOpacity: 1.0
    property bool blurActive: false
    property color sourceColor: Qt.alpha(Colours.palette.m3surfaceContainerHigh, blurActive ? 0.62 : 0.86)
    property color targetColor: Qt.alpha(Colours.palette.m3surfaceContainerHigh, blurActive ? 0.82 : 0.96)

    property bool active: false
    property bool expandBelow: false
    property real morphProgress: 0.0
    readonly property bool morphAnimating: morphAnim.running
    readonly property bool hasActiveMedia: !!Players.active && Players.active.playbackStatus !== "Stopped"
    readonly property bool isPlaying: Players.active !== null && Players.activeIsPlaying

    // Captured source pill geometry in root coordinates
    property real srcX: 0
    property real srcY: 0
    property real srcW: 74
    property real srcH: 38
    property real srcRadius: 19

    // Target floating card geometry
    readonly property real tgtW: 360
    readonly property real tgtH: 148
    readonly property real tgtRadius: 24
    property real tgtX: Math.round((width - tgtW) / 2)
    property real tgtY: Math.round(height - tgtH - 110)

    // Visualizer & seek state
    readonly property bool ownsVisualizer: VisualizerState.isOwnerActive("lockPill") || VisualizerState.visibleOwner === "lockPill"
    readonly property real _screenHz: 60
    readonly property int visualizerFrameInterval: 33
    property real seekPreview: -1
    readonly property real displayProgress: {
        const p = seekPreview >= 0 ? seekPreview : Players.interpolatedProgress;
        return p < 0.004 ? 0 : p;
    }
    readonly property real displayPosition: seekPreview >= 0 && Players.interpolatedLength > 0
        ? seekPreview * Players.interpolatedLength
        : Players.interpolatedPosition
    readonly property bool canSeek: Players.active !== null && ((Players.active.canSeek ?? false) || (Players.interpolatedLength > 0))

    function lerp(a: real, b: real, t: real): real {
        return a + (b - a) * t;
    }

    function lerpColor(c1: color, c2: color, t: real): color {
        return Qt.rgba(
            lerp(c1.r, c2.r, t),
            lerp(c1.g, c2.g, t),
            lerp(c1.b, c2.b, t),
            lerp(c1.a, c2.a, t)
        );
    }

    function lengthStr(length: real): string {
        if (length < 0) return "--:--";
        let l = length;
        if (l > 1000000) l /= 1000000;
        const hours = Math.floor(l / 3600);
        const mins = Math.floor((l % 3600) / 60);
        const secs = Math.floor(l % 60).toString().padStart(2, "0");
        if (hours > 0) return `${hours}:${mins.toString().padStart(2, "0")}:${secs}`;
        return `${mins}:${secs}`;
    }

    function captureSource(pillItem, dockItem) {
        if (pillItem) {
            const p = pillItem.mapToItem(root, 0, 0);
            if (p && Number.isFinite(p.x) && Number.isFinite(p.y)) {
                srcX = p.x;
                srcY = p.y;
            }
            if (pillItem.width > 0) srcW = pillItem.width;
            if (pillItem.height > 0) {
                srcH = pillItem.height;
                srcRadius = pillItem.height / 2;
            }
        }
        tgtX = Math.round((root.width - tgtW) / 2);
        if (dockItem) {
            tgtY = expandBelow
                ? Math.round(dockItem.y + dockItem.height + 14)
                : Math.round(dockItem.y - tgtH - 14);
        }
    }

    function open(pillItem, dockItem) {
        if (!hasActiveMedia) return;
        captureSource(pillItem, dockItem);
        active = true;
        morphAnim.stop();
        morphAnim.to = 1.0;
        morphAnim.duration = 400;
        morphAnim.easing.type = Easing.OutQuint;
        morphAnim.start();
    }

    function close(pillItem, dockItem) {
        captureSource(pillItem, dockItem);
        active = false;
        morphAnim.stop();
        morphAnim.to = 0.0;
        morphAnim.duration = 320;
        morphAnim.easing.type = Easing.OutQuart;
        morphAnim.start();
    }

    function toggle(pillItem, dockItem) {
        if (active)
            close(pillItem, dockItem);
        else
            open(pillItem, dockItem);
    }

    function syncVisualizerOwner() {
        VisualizerState.request("lockPill", 40, root.hasActiveMedia);
    }

    Component.onCompleted: syncVisualizerOwner()
    Component.onDestruction: VisualizerState.release("lockPill")

    onActiveChanged: syncVisualizerOwner()

    onHasActiveMediaChanged: {
        syncVisualizerOwner();
        if (!hasActiveMedia && (active || morphProgress > 0.001)) {
            active = false;
            morphAnim.stop();
            morphProgress = 0.0;
        }
    }

    NumberAnimation {
        id: morphAnim
        target: root
        property: "morphProgress"
        onStopped: {
            if (root.morphProgress <= 0.001) {
                root.morphProgress = 0.0;
                root.active = false;
            }
        }
    }

    // Transparent click-outside backdrop
    MouseArea {
        anchors.fill: parent
        enabled: root.active
        visible: root.active
        onClicked: root.close(null, null)
    }

    // Detached Morphing Container
    StyledClippingRect {
        id: morphCard

        visible: root.morphProgress > 0.001
        clip: true
        x: root.lerp(root.srcX, root.tgtX, root.morphProgress)
        y: root.lerp(root.srcY, root.tgtY, root.morphProgress)
        width: root.lerp(root.srcW, root.tgtW, root.morphProgress)
        height: root.lerp(root.srcH, root.tgtH, root.morphProgress)
        radius: root.lerp(root.srcRadius, root.tgtRadius, root.morphProgress)
        color: "transparent"
        border.width: 0
        border.color: "transparent"

        // Frosted wallpaper backdrop plate
        ShaderEffectSource {
            anchors.fill: parent
            z: 0
            visible: root.blurActive && root.lock && root.lock.blurredWallpaper !== null
            sourceItem: (root.blurActive && root.lock) ? root.lock.blurredWallpaper : null
            textureSize: Qt.size(256, 128)
            sourceRect: {
                if (!root.blurActive || !root.lock || !root.lock.rootItem)
                    return Qt.rect(0, 0, 0, 0);
                const _track = morphCard.x + morphCard.y + morphCard.width + morphCard.height;
                const pt = morphCard.mapToItem(root.lock.rootItem, 0, 0);
                if (!pt || pt.x === undefined || pt.y === undefined || Number.isNaN(pt.x) || Number.isNaN(pt.y))
                    return Qt.rect(0, 0, 0, 0);
                const s = (root.lock && root.lock.uiScale !== undefined) ? root.lock.uiScale : 1.0;
                return Qt.rect(
                    Math.max(0, pt.x * s),
                    Math.max(0, pt.y * s),
                    morphCard.width * s,
                    morphCard.height * s
                );
            }
            live: true
            smooth: true
        }

        // Translucent M3 surface tint over blur plate
        Rectangle {
            anchors.fill: parent
            z: 0
            radius: morphCard.radius
            color: root.lerpColor(root.sourceColor, root.targetColor, root.morphProgress)
        }

        // Absorb clicks on card so backdrop doesn't dismiss
        MouseArea {
            anchors.fill: parent
            onClicked: mouse => mouse.accepted = true
        }

        // Ambient Album Art Glow (matches pill + card continuously)
        ShaderEffect {
            anchors.fill: parent
            z: 1
            visible: root.hasActiveMedia

            property color uAccentColor: Players.musicVisualizerAccent
            property vector2d uLightPos: Qt.vector2d(sharedArt.x + sharedArt.width / 2, sharedArt.y + sharedArt.height / 2)
            property vector2d uSize: Qt.vector2d(morphCard.width, morphCard.height)
            property real uRadius: morphCard.radius

            fragmentShader: Quickshell.shellPath("assets/shaders/music_pill_glow.frag.qsb")
        }

        // Neon Wave Visualizer
        Loader {
            anchors.fill: parent
            z: 2
            active: root.hasActiveMedia && root.active
            opacity: Math.max(0.0, Math.min(1.0, (root.morphProgress - 0.35) / 0.45))
            sourceComponent: Component {
                NeonWaveVisualizer {
                    anchors.fill: parent
                    accentColor: Players.musicVisualizerAccent
                    numBands: 32
                    maxHeightRatio: 0.44
                    topFadeRatio: 0.28
                    valueMultiplier: 1.25
                    active: root.hasActiveMedia && root.ownsVisualizer && (!root.lock || (root.lock.contentReady && !root.lock.unlocking))
                    frameInterval: root.visualizerFrameInterval
                    externallyDriven: false
                }
            }
        }

        // 1. Shared-Element Album Art (interpolates directly via morphProgress)
        StyledClippingRect {
            id: sharedArt
            z: 5
            readonly property real compactArtSize: root.srcW >= 150 ? 24 : 30
            readonly property real compactArtPad: root.srcW >= 150 ? 5 : 4
            x: root.lerp(compactArtPad, 14, root.morphProgress)
            y: root.lerp(compactArtPad, 12, root.morphProgress)
            width: root.lerp(compactArtSize, 72, root.morphProgress)
            height: root.lerp(compactArtSize, 72, root.morphProgress)
            radius: root.lerp(compactArtSize / 2, 16, root.morphProgress)
            color: Qt.alpha(Players.musicOnSurfaceColor, 0.12)

            Image {
                id: sharedArtImage
                anchors.fill: parent
                source: root.hasActiveMedia ? Players.getArtUrl(Players.active) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize: Qt.size(160, 160)
                opacity: status === Image.Ready && source !== "" ? 1 : 0
            }

            MaterialIcon {
                anchors.centerIn: parent
                visible: !root.hasActiveMedia || sharedArtImage.status !== Image.Ready
                text: "music_note"
                iconPointSize: sharedArt.width * 0.45
                color: Players.musicOnSurfaceColor
            }
        }

        // 2. Compact Pill Controls Layer (anchored to sourceRect, fades out 0 -> 0.25)
        Item {
            id: compactLayer
            z: 6
            x: 0
            y: 0
            width: root.srcW
            height: root.srcH
            opacity: Math.max(0.0, 1.0 - (root.morphProgress / 0.25))
            visible: opacity > 0.01

            readonly property bool isWidePill: root.srcW >= 150
            readonly property int btnSize: isWidePill ? 24 : 30

            StyledText {
                visible: compactLayer.isWidePill
                x: 35
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(20, compactLayer.width - 122)
                text: Players.active ? (Players.active.trackTitle || qsTr("Playing")) : ""
                color: Players.musicOnSurfaceColor
                textPointSize: Tokens.font.size.small - 1
                font.weight: Font.Medium
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            MorphControlButton {
                visible: compactLayer.isWidePill
                x: compactLayer.width - 81
                anchors.verticalCenter: parent.verticalCenter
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
                x: compactLayer.isWidePill ? (compactLayer.width - 55) : (compactLayer.width - 34)
                anchors.verticalCenter: parent.verticalCenter
                width: compactLayer.btnSize
                height: compactLayer.btnSize
                emphasized: true
                elevated: false
                iconSize: compactLayer.isWidePill ? 13 : 14
                iconName: root.isPlaying ? "pause" : "play_arrow"
                onClicked: Players.togglePlaying()
            }

            MorphControlButton {
                visible: compactLayer.isWidePill
                x: compactLayer.width - 29
                anchors.verticalCenter: parent.verticalCenter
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

        // 3. Expanded Card Controls Layer (locked to targetRect width/height — zero squash/distortion)
        Item {
            id: expandedLayer
            z: 6
            x: 0
            y: 0
            width: root.tgtW
            height: root.tgtH
            opacity: Math.max(0.0, Math.min(1.0, (root.morphProgress - 0.28) / 0.45))
            visible: opacity > 0.01
            transform: Translate {
                y: (1.0 - Math.min(1.0, root.morphProgress / 0.8)) * 8
            }

            // Tap expanded card header/empty area to collapse
            MouseArea {
                anchors.fill: parent
                onClicked: root.close(null, null)
            }

            // Track title & artist
            Column {
                x: 98
                y: 12
                width: root.tgtW - 114
                spacing: 2

                StyledText {
                    width: parent.width
                    text: root.hasActiveMedia
                        ? (Players.active && Players.active.trackTitle ? Players.active.trackTitle : qsTr("Unknown Title"))
                        : qsTr("No Active Media")
                    color: Players.musicOnSurfaceColor
                    textPointSize: Tokens.font.size.normal
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                StyledText {
                    width: parent.width
                    text: root.hasActiveMedia
                        ? (Players.active && Players.active.trackArtist ? Players.active.trackArtist : qsTr("Unknown Artist"))
                        : ""
                    color: Qt.alpha(Players.musicOnSurfaceColor, 0.72)
                    textPointSize: Tokens.font.size.small
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }

            // Transport controls row
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 16
                y: 56
                spacing: 6

                MorphControlButton {
                    width: 36
                    height: 36
                    iconSize: 18
                    iconName: "skip_previous"
                    balancedSkipIcon: true
                    elevated: false
                    secondaryShape: MaterialShape.Circle
                    secondaryProgress: 1
                    onClicked: Players.previous()
                }

                MorphControlButton {
                    width: 40
                    height: 36
                    iconSize: 20
                    emphasized: true
                    elevated: true
                    iconName: root.isPlaying ? "pause" : "play_arrow"
                    onClicked: Players.togglePlaying()
                }

                MorphControlButton {
                    width: 36
                    height: 36
                    iconSize: 18
                    iconName: "skip_next"
                    balancedSkipIcon: true
                    elevated: false
                    secondaryShape: MaterialShape.Circle
                    secondaryProgress: 1
                    onClicked: Players.next()
                }
            }

            // Wavy Seek bar + timestamps
            Item {
                x: 16
                y: 112
                width: root.tgtW - 32
                height: 20

                Text {
                    id: posText
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.lengthStr(root.displayPosition)
                    color: Qt.alpha(Players.musicOnSurfaceColor, 0.58)
                    font.pixelSize: 11
                    font.family: Tokens.font.family.mono
                    font.weight: Font.Medium
                }

                Text {
                    id: lenText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.lengthStr(Players.interpolatedLength > 0 ? Players.interpolatedLength : -1)
                    color: Qt.alpha(Players.musicOnSurfaceColor, 0.58)
                    font.pixelSize: 11
                    font.family: Tokens.font.family.mono
                    font.weight: Font.Medium
                }

                Item {
                    id: progressTrackRow
                    anchors.left: posText.right
                    anchors.right: lenText.left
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
                    readonly property real fillW: Math.max(0, Math.min(width, width * root.displayProgress))
                    readonly property real thumbX: fillW
                    readonly property bool waveActive: root.seekPreview < 0 && root.isPlaying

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
                            running: waveIndicator.amplitudeMultiplier > 0.001 && root.active && (!root.lock || (root.lock.contentReady && !root.lock.unlocking))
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
                        visible: root.canSeek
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
                        enabled: root.canSeek && root.active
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
                            root.seekPreview = fractionAt(mouse.x);
                            mouse.accepted = true;
                        }
                        onReleased: mouse => {
                            progressTrackRow.dragging = false;
                            if (root.seekPreview >= 0) {
                                Players.seekTo(root.seekPreview);
                                root.seekPreview = -1;
                            }
                            mouse.accepted = true;
                        }
                        onPositionChanged: mouse => {
                            if (pressed)
                                root.seekPreview = fractionAt(mouse.x);
                        }
                        onCanceled: {
                            progressTrackRow.dragging = false;
                            root.seekPreview = -1;
                        }
                    }
                }
            }
        }
    }
}
