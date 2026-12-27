import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import Olvex.Config
import qs.components
import qs.components.icons
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    required property var bar
    required property Brightness.Monitor monitor
    readonly property bool isHorizontal: Boolean(bar && bar.isHorizontal)

    property string activeMetric: "volume" // "volume" | "brightness" | "mic"
    property bool isAutoRevealed: false
    property bool isHovered: false
    readonly property bool isOverlayRendering: Boolean(root.bar && root.bar.audioBrightnessMorph && (root.bar.audioBrightnessMorph.active || root.bar.audioBrightnessMorph.morphAnimating))
    readonly property bool shouldBeVisible: isOverlayRendering || (root.Config.bar.quickOrb.enabled && (isAutoRevealed || isHovered))

    property real circleSize: 48
    readonly property real circleRadius: circleSize / 2

    property real lastVolume: Audio.volume
    property bool lastMuted: Audio.muted
    property real lastSourceVolume: Audio.sourceVolume
    property bool lastSourceMuted: Audio.sourceMuted
    property real lastBrightness: (root.monitor && typeof root.monitor.brightness === "number") ? root.monitor.brightness : 0

    property bool showPercentage: false

    readonly property int percentVal: {
        if (root.activeMetric === "brightness") {
            const b = (root.monitor && typeof root.monitor.brightness === "number") ? root.monitor.brightness : 0;
            return Math.round(Math.max(0, Math.min(1.0, b)) * 100);
        } else if (root.activeMetric === "mic") {
            return Audio.sourceMuted ? 0 : Math.round(Math.max(0, Math.min(1.0, Audio.sourceVolume / (GlobalConfig.services.maxVolume || 1.0))) * 100);
        } else {
            return Audio.muted ? 0 : Math.round(Math.max(0, Math.min(1.0, Audio.volume / (GlobalConfig.services.maxVolume || 1.0))) * 100);
        }
    }

    Timer {
        id: percentageTimer
        interval: 1300
        repeat: false
        onTriggered: {
            root.showPercentage = false;
        }
    }

    function triggerReveal(metric, isChanging) {
        if (metric)
            root.activeMetric = metric;
        root.isAutoRevealed = true;
        autoHideTimer.restart();
        if (isChanging !== false && root.Config.bar.quickOrb.showPercentage) {
            root.showPercentage = true;
            percentageTimer.restart();
        }
    }

    Timer {
        id: autoHideTimer
        interval: root.Config.bar.quickOrb.autoHideDelay
        repeat: false
        onTriggered: {
            if (!root.isHovered && !root.isOverlayRendering) {
                root.isAutoRevealed = false;
            }
        }
    }

    Connections {
        target: Audio
        function onVolumeChanged() {
            if (Math.abs(Audio.volume - root.lastVolume) > 0.001) {
                root.lastVolume = Audio.volume;
                if (root.Config.bar.quickOrb.autoRevealVolume)
                    root.triggerReveal("volume", true);
            }
        }
        function onMutedChanged() {
            if (Audio.muted !== root.lastMuted) {
                root.lastMuted = Audio.muted;
                if (root.Config.bar.quickOrb.autoRevealVolume)
                    root.triggerReveal("volume", true);
            }
        }
        function onSourceVolumeChanged() {
            if (Math.abs(Audio.sourceVolume - root.lastSourceVolume) > 0.001) {
                root.lastSourceVolume = Audio.sourceVolume;
                if (root.Config.bar.quickOrb.autoRevealMic)
                    root.triggerReveal("mic", true);
            }
        }
        function onSourceMutedChanged() {
            if (Audio.sourceMuted !== root.lastSourceMuted) {
                root.lastSourceMuted = Audio.sourceMuted;
                if (root.Config.bar.quickOrb.autoRevealMic)
                    root.triggerReveal("mic", true);
            }
        }
    }

    Connections {
        target: root.monitor
        function onBrightnessChanged() {
            const b = (root.monitor && typeof root.monitor.brightness === "number") ? root.monitor.brightness : 0;
            if (Math.abs(b - root.lastBrightness) > 0.001) {
                root.lastBrightness = b;
                if (root.Config.bar.quickOrb.autoRevealBrightness)
                    root.triggerReveal("brightness", true);
            }
        }
    }

    Component.onCompleted: {
        root.lastVolume = Audio.volume;
        root.lastMuted = Audio.muted;
        root.lastSourceVolume = Audio.sourceVolume;
        root.lastSourceMuted = Audio.sourceMuted;
        root.lastBrightness = (root.monitor && typeof root.monitor.brightness === "number") ? root.monitor.brightness : 0;
    }

    readonly property var gentleSpringCurve: [0.32, 1.07, 0.36, 1.015, 1.0, 1.0]
    readonly property real revealProgress: root.shouldBeVisible ? 1.0 : 0.0
    property real animatedRevealProgress: revealProgress

    Behavior on animatedRevealProgress {
        NumberAnimation {
            duration: root.shouldBeVisible ? 360 : 220
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.shouldBeVisible ? root.gentleSpringCurve : [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
        }
    }

    property real audioDownwardForce: 0
    SequentialAnimation {
        id: audioPulseAnim
        NumberAnimation {
            target: root
            property: "audioDownwardForce"
            from: 0
            to: 16
            duration: 110
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "audioDownwardForce"
            from: 16
            to: 0
            duration: 220
            easing.type: Easing.OutCubic
        }
    }
    onShouldBeVisibleChanged: {
        if (shouldBeVisible)
            audioPulseAnim.restart();
    }

    readonly property real kineticShift: {
        if (!root.bar) return 0;
        const force = (typeof root.bar.cascadeForce === "number" && !isNaN(root.bar.cascadeForce)) ? root.bar.cascadeForce : 0;
        return force * 0.55;
    }

    property real animatedKineticShift: kineticShift
    Behavior on animatedKineticShift {
        NumberAnimation {
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    implicitWidth: isHorizontal ? Math.max(0, (circleSize + 8) * animatedRevealProgress) : circleSize
    implicitHeight: isHorizontal ? circleSize : Math.max(0, (circleSize + 8) * animatedRevealProgress)
    visible: animatedRevealProgress > 0.005

    function expand() {
        if (root.bar && typeof root.bar.expandAudioBrightnessMorphFromPill === "function") {
            autoHideTimer.stop();
            root.bar.expandAudioBrightnessMorphFromPill(circleBox, centerIcon, root.activeMetric);
        }
    }

    Item {
        id: circleBox
        width: root.circleSize
        height: root.circleSize
        x: root.isHorizontal ? (parent.width - width) : (parent.width - width) / 2
        y: root.isHorizontal ? (parent.height - height) / 2 : (parent.height - height)
        transformOrigin: Item.Center
        opacity: root.isOverlayRendering ? 0 : Math.min(1.0, root.animatedRevealProgress * 2.0)
        visible: !root.isOverlayRendering && root.animatedRevealProgress > 0.005
        enabled: !root.isOverlayRendering && root.shouldBeVisible
        property real pressScale: 1.0
        readonly property real _pressSpan: Math.max(40, Math.max(width, height))
        readonly property real _pressFirstTarget: Math.max(0.95, 1.0 - 4.0 / _pressSpan)
        readonly property real _pressHoldTarget: Math.max(0.91, 1.0 - 7.0 / _pressSpan)
        scale: (0.88 + 0.12 * root.animatedRevealProgress) * pressScale

        SequentialAnimation {
            id: orbPressDownAnim
            NumberAnimation {
                target: circleBox
                property: "pressScale"
                to: circleBox._pressFirstTarget
                duration: 85
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: circleBox
                property: "pressScale"
                to: circleBox._pressHoldTarget
                duration: 580
                easing.type: Easing.OutExpo
            }
        }

        NumberAnimation {
            id: orbPressReleaseAnim
            target: circleBox
            property: "pressScale"
            to: 1.0
            duration: 240
            easing.type: Easing.OutBack
            easing.overshoot: 1.25
        }

        readonly property real slideOffset: root.animatedKineticShift + (1.0 - root.animatedRevealProgress) * 4

        transform: Translate {
            x: root.isHorizontal ? circleBox.slideOffset : 0
            y: root.isHorizontal ? 0 : circleBox.slideOffset
        }

        // Clean M3 Surface (Border-free, Shadow-free)
        Rectangle {
            id: bg
            anchors.fill: parent
            radius: root.circleRadius
            color: Colours.tileSurface
            border.width: 0
            border.color: "transparent"
            antialiasing: true
            smooth: true
        }

        Rectangle {
            anchors.fill: parent
            radius: root.circleRadius
            color: Colours.palette.m3onSurface
            opacity: orbMouseArea.pressed ? 0.14 : (root.isHovered ? 0.08 : 0)
            visible: opacity > 0.001
            border.width: 0
            border.color: "transparent"
            antialiasing: true
            smooth: true

            Behavior on opacity {
                NumberAnimation { duration: 120 }
            }
        }

        // Circular Gauge Progress Ring
        Shape {
            id: progressShape
            anchors.fill: parent
            anchors.margins: 3
            preferredRendererType: Shape.CurveRenderer
            asynchronous: true

            readonly property real currentVal: {
                if (root.activeMetric === "brightness") {
                    const b = (root.monitor && typeof root.monitor.brightness === "number") ? root.monitor.brightness : 0;
                    return Math.max(0, Math.min(1.0, b));
                } else if (root.activeMetric === "mic") {
                    return Audio.sourceMuted ? 0 : Math.max(0, Math.min(1.0, Audio.sourceVolume / (GlobalConfig.services.maxVolume || 1.0)));
                } else {
                    return Audio.muted ? 0 : Math.max(0, Math.min(1.0, Audio.volume / (GlobalConfig.services.maxVolume || 1.0)));
                }
            }

            property real animVal: currentVal
            Behavior on animVal {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: root.gentleSpringCurve
                }
            }

            readonly property color ringAccent: {
                if (root.activeMetric === "brightness") {
                    return Colours.palette.m3tertiary;
                } else if (root.activeMetric === "mic") {
                    return Audio.sourceMuted ? Colours.palette.m3error : Colours.palette.m3secondary;
                } else {
                    return Audio.muted ? Colours.palette.m3error : Colours.palette.m3primary;
                }
            }

            readonly property real strokeW: 3
            readonly property real arcR: (width - strokeW) / 2
            readonly property real cX: width / 2
            readonly property real cY: height / 2

            // Inactive Track
            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.alpha(Colours.palette.m3onSurface, 0.14)
                strokeWidth: progressShape.strokeW
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    startAngle: -90
                    sweepAngle: 360
                    radiusX: progressShape.arcR
                    radiusY: progressShape.arcR
                    centerX: progressShape.cX
                    centerY: progressShape.cY
                }
            }

            // Active Track
            ShapePath {
                fillColor: "transparent"
                strokeColor: progressShape.ringAccent
                strokeWidth: progressShape.strokeW
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    startAngle: -90
                    sweepAngle: Math.max(0.1, 360 * progressShape.animVal)
                    radiusX: progressShape.arcR
                    radiusY: progressShape.arcR
                    centerX: progressShape.cX
                    centerY: progressShape.cY
                }

                Behavior on strokeColor {
                    CAnim {
                        duration: Tokens.anim.durations.expressiveFastEffects
                    }
                }
            }
        }

        // Center Animated Lottie Icon (Larger size & smooth crossfade)
        Loader {
            id: centerIcon
            anchors.centerIn: parent
            opacity: root.showPercentage ? 0 : 1
            scale: root.showPercentage ? 0.65 : 1.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: Tokens.anim.durations.expressiveFastEffects
                    easing: Tokens.anim.emphasizedDecel
                }
            }

            Behavior on scale {
                NumberAnimation {
                    duration: Tokens.anim.durations.expressiveFastEffects
                    easing: Tokens.anim.emphasizedDecel
                }
            }

            sourceComponent: {
                if (root.activeMetric === "brightness") return brightComp;
                if (root.activeMetric === "mic") return micComp;
                return volComp;
            }

            Component {
                id: volComp
                VolumeLottieIcon {
                    size: 20
                    volumeLevel: Audio.volume
                    muted: Audio.muted
                    color: Audio.muted ? Colours.palette.m3error : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3primary)
                    activeMutedColor: Colours.palette.m3error
                }
            }

            Component {
                id: micComp
                MicLottieIcon {
                    size: 20
                    muted: Audio.sourceMuted
                    inputLevel: Audio.sourceVolume
                    color: Audio.sourceMuted ? Colours.palette.m3error : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3secondary)
                    activeMutedColor: Colours.palette.m3error
                }
            }

            Component {
                id: brightComp
                BrightnessLottieIcon {
                    size: 20
                    brightness: (root.monitor && typeof root.monitor.brightness === "number") ? root.monitor.brightness : 0
                    color: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3tertiary
                }
            }
        }

        // Live Value Number Indicator (shown on value change, returning to icon after timeout)
        StyledText {
            id: percentText
            anchors.centerIn: parent
            text: {
                if (root.activeMetric === "mic" && Audio.sourceMuted)
                    return "0";
                if (root.activeMetric === "volume" && Audio.muted)
                    return "0";
                return String(root.percentVal);
            }
            textPointSize: Tokens.font.size.normal
            font.weight: 700
            font.letterSpacing: -0.3
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            color: {
                if (root.activeMetric === "brightness") {
                    return Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3tertiary;
                } else if (root.activeMetric === "mic") {
                    return Audio.sourceMuted ? Colours.palette.m3error : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3secondary);
                } else {
                    return Audio.muted ? Colours.palette.m3error : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3primary);
                }
            }

            opacity: root.showPercentage ? 1 : 0
            scale: root.showPercentage ? 1.0 : 0.65
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: Tokens.anim.durations.expressiveFastEffects
                    easing: Tokens.anim.emphasizedDecel
                }
            }

            Behavior on scale {
                NumberAnimation {
                    duration: Tokens.anim.durations.expressiveFastEffects
                    easing: Tokens.anim.emphasizedDecel
                }
            }

            Behavior on color {
                CAnim {
                    duration: Tokens.anim.durations.expressiveFastEffects
                }
            }
        }
    }

    // Interaction MouseArea (active on bar circle area during resting & in-flight transitions)
    MouseArea {
        id: orbMouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        z: 10

        onPressedChanged: {
            if (pressed) {
                orbPressReleaseAnim.stop();
                orbPressDownAnim.restart();
            } else {
                orbPressDownAnim.stop();
                orbPressReleaseAnim.restart();
            }
        }

        onEntered: {
            root.isHovered = true;
        }
        onExited: {
            root.isHovered = false;
            if (root.isAutoRevealed)
                autoHideTimer.restart();
        }

        onClicked: mouse => {
            mouse.accepted = true;
            root.expand();
        }

        onWheel: event => {
            event.accepted = true;
            if (root.activeMetric === "brightness") {
                if (root.monitor) {
                    const curB = typeof root.monitor.brightness === "number" ? root.monitor.brightness : 0;
                    if (event.angleDelta.y > 0)
                        root.monitor.setBrightness(Math.min(1.0, curB + GlobalConfig.services.brightnessIncrement));
                    else if (event.angleDelta.y < 0)
                        root.monitor.setBrightness(Math.max(0, curB - GlobalConfig.services.brightnessIncrement));
                }
                root.triggerReveal("brightness", true);
            } else {
                if (event.angleDelta.y > 0)
                    Audio.incrementVolume();
                else if (event.angleDelta.y < 0)
                    Audio.decrementVolume();
                root.triggerReveal("volume", true);
            }
        }
    }
}
