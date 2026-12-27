import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Pipewire
import Olvex.Config
import qs.components
import qs.components.icons
import qs.components.controls
import qs.components.containers
import qs.components.images
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    anchors.fill: parent

    required property ShellScreen screen

    readonly property Brightness.Monitor activeMonitor: {
        const mon = Brightness.getMonitorForScreen(root.screen);
        return mon ? mon : Brightness.getMonitor("active");
    }

    readonly property bool hasBrightnessSupport: {
        if (!activeMonitor)
            return false;
        const b = activeMonitor.brightness;
        return typeof b === "number" && !isNaN(b) && isFinite(b) && b >= 0;
    }

    readonly property alias morphCard: morphCard

    property bool active: false
    property string phase: "idle" // "idle" | "opening" | "closing"
    property int animGeneration: 0
    property int _runningGen: 0
    property bool isInterrupt: false
    readonly property bool morphAnimating: phase !== "idle"
    readonly property bool closingDown: phase === "closing"
    property string activeMetric: "volume" // "volume" | "brightness" | "mic"

    property real startX: 0
    property real startY: 0
    property real startW: 48
    property real startH: 48
    property real realIconX: 0
    property real realIconY: 0
    property real realIconW: 48
    property real realIconH: 48

    readonly property real endRadius: (Config && Config.border) ? Config.border.drawerRounding : Tokens.rounding.normal
    readonly property real startRadius: Math.min(startW, startH) / 2

    // Live physical morph state (matches DrawerPillMorph physics)
    property real morphX: 0
    property real morphY: 0
    property real morphW: 48
    property real morphH: 48
    property real morphRadius: 24
    property real morphPillOpacity: 0.0
    property real morphContentOpacity: 1.0
    property real morphProgress: 0.0

    property real targetX: 0
    property real targetY: 0
    property real targetW: 380
    property real targetH: 260
    property real targetR: endRadius

    // ── M3 Expressive Motion Tokens (identical to DrawerPillMorph) ──
    readonly property bool noAnimations: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations)
        ? (GlobalConfig.appearance.anim.durations.scale <= 0.0)
        : false
    readonly property real speedScale: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations)
        ? Math.max(0.05, GlobalConfig.appearance.anim.durations.scale)
        : 1.0
    readonly property int openDur: noAnimations ? 0 : Math.max(1, Math.round(420 * speedScale))
    readonly property int closeDur: noAnimations ? 0 : Math.max(1, Math.round(350 * speedScale))
    readonly property var openCurve: [0.32, 1.07, 0.36, 1.015, 1.0, 1.0]
    readonly property var closeCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]

    readonly property real endW: 380
    readonly property real contentInnerW: endW - 36
    readonly property real targetEndH: Math.max(260, Math.min(root.height - 32, cardLayout.implicitHeight + 36))

    property real endH: targetEndH
    Behavior on endH {
        enabled: root.active && !root.morphAnimating && !root.noAnimations
        NumberAnimation {
            duration: root.noAnimations ? 0 : Math.max(1, Math.round(280 * root.speedScale))
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
    }

    readonly property string barPosition: (Config.bar && Config.bar.position) ? Config.bar.position : "left"
    readonly property bool isHorizontalBar: barPosition === "top" || barPosition === "bottom"
    readonly property bool opensRight: startX < root.width / 2
    readonly property real targetEndX: isHorizontalBar ? (startX + (startW - endW) / 2) : (opensRight ? startX + startW + 14 : startX - endW - 14)
    readonly property real endX: Math.max(16, Math.min(root.width - root.endW - 16, targetEndX))

    readonly property real targetEndY: Math.max(
        16,
        Math.min(
            root.height - targetEndH - 32,
            isHorizontalBar
                ? (barPosition === "top" ? (startY + startH + 14) : (startY - targetEndH - 14))
                : (startY + (startH - targetEndH) / 2)
        )
    )
    property real endY: targetEndY
    Behavior on endY {
        enabled: root.active && !root.morphAnimating && !root.noAnimations
        NumberAnimation {
            duration: root.noAnimations ? 0 : Math.max(1, Math.round(280 * root.speedScale))
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
    }

    visible: active || morphAnimating
    z: 2000

    function start(x, y, w, h, iconX, iconY, iconW, iconH, metric, launchX, launchY, launchW, launchH) {
        // Already open or opening (and not mid-close): toggle collapse smoothly
        if (root.active && root.phase !== "closing") {
            root.collapse();
            return;
        }

        const fromMidClose = root.phase === "closing";

        animGeneration++;
        openAnim.stop();
        closeAnim.stop();
        _runningGen = animGeneration;

        startX = x;
        startY = y;
        startW = w;
        startH = h;
        realIconX = iconX;
        realIconY = iconY;
        realIconW = iconW;
        realIconH = iconH;
        if (metric)
            activeMetric = metric;

        if (!fromMidClose) {
            const lx = (launchX !== undefined) ? launchX : startX;
            const ly = (launchY !== undefined) ? launchY : startY;
            const lw = (launchW !== undefined && launchW > 0) ? launchW : startW;
            const lh = (launchH !== undefined && launchH > 0) ? launchH : startH;
            morphX = lx;
            morphY = ly;
            morphW = lw;
            morphH = lh;
            morphRadius = Math.min(lw, lh) / 2;
            morphPillOpacity = 1.0;
            morphContentOpacity = 0.0;
            morphProgress = 0.0;
        }

        isInterrupt = fromMidClose;
        targetX = root.endX;
        targetY = root.endY;
        targetW = root.endW;
        targetH = root.endH;
        targetR = root.endRadius;

        if (root.noAnimations) {
            morphX = targetX;
            morphY = targetY;
            morphW = targetW;
            morphH = targetH;
            morphRadius = targetR;
            morphPillOpacity = 0.0;
            morphContentOpacity = 1.0;
            morphProgress = 1.0;
            active = true;
            phase = "idle";
            return;
        }

        active = true;
        phase = "opening";
        openAnim.restart();
    }

    function collapse() {
        if ((!root.active && root.phase === "idle") || root.phase === "closing")
            return;

        const fromMidOpen = root.phase === "opening";

        animGeneration++;
        openAnim.stop();
        closeAnim.stop();
        _runningGen = animGeneration;

        if (!fromMidOpen) {
            morphX = morphCard.x;
            morphY = morphCard.y;
            morphW = morphCard.width;
            morphH = morphCard.height;
            morphRadius = morphCard.radius;
            morphContentOpacity = 1.0;
            morphPillOpacity = 0.0;
            morphProgress = 1.0;
        }

        isInterrupt = fromMidOpen;
        targetX = root.startX;
        targetY = root.startY;
        targetW = root.startW;
        targetH = root.startH;
        targetR = root.startRadius;

        if (root.noAnimations) {
            active = false;
            phase = "idle";
            morphProgress = 0.0;
            morphContentOpacity = 0.0;
            morphPillOpacity = 0.0;
            return;
        }

        phase = "closing";
        closeAnim.restart();
    }

    function close() {
        collapse();
    }

    ParallelAnimation {
        id: openAnim

        NumberAnimation {
            target: root
            property: "morphX"
            to: root.targetX
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphY"
            to: root.targetY
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphW"
            to: root.targetW
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphH"
            to: root.targetH
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphRadius"
            to: root.targetR
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphProgress"
            to: 1.0
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphPillOpacity"
            to: 0.0
            duration: Math.max(1, Math.round(130 * root.speedScale))
            easing.type: Easing.OutQuad
        }
        SequentialAnimation {
            PauseAnimation { duration: root.isInterrupt ? 0 : Math.max(0, Math.round(115 * root.speedScale)) }
            NumberAnimation {
                target: root
                property: "morphContentOpacity"
                to: 1.0
                duration: Math.max(1, Math.round(240 * root.speedScale))
                easing.type: Easing.OutCubic
            }
        }

        onFinished: {
            if (root._runningGen !== root.animGeneration || root.phase !== "opening")
                return;
            root.morphPillOpacity = 0.0;
            root.morphContentOpacity = 1.0;
            root.morphProgress = 1.0;
            root.morphRadius = root.endRadius;
            root.isInterrupt = false;
            root.phase = "idle";
        }
    }

    ParallelAnimation {
        id: closeAnim

        NumberAnimation {
            target: root
            property: "morphX"
            to: root.targetX
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphY"
            to: root.targetY
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphW"
            to: root.targetW
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphH"
            to: root.targetH
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphRadius"
            to: root.targetR
            duration: Math.max(1, Math.round(root.closeDur * 0.92))
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphProgress"
            to: 0.0
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphContentOpacity"
            to: 0.0
            duration: Math.max(1, Math.round(root.closeDur * 0.34))
            easing.type: Easing.InCubic
        }
        SequentialAnimation {
            PauseAnimation { duration: root.isInterrupt ? 0 : Math.max(0, Math.round(root.closeDur * 0.14)) }
            NumberAnimation {
                target: root
                property: "morphPillOpacity"
                to: 1.0
                duration: Math.max(1, Math.round(root.closeDur * 0.56))
                easing.type: Easing.OutCubic
            }
        }

        onFinished: {
            if (root._runningGen !== root.animGeneration || root.phase !== "closing")
                return;
            root.active = false;
            root.isInterrupt = false;
            root.phase = "idle";
            root.morphProgress = 0.0;
        }
    }

    Keys.onEscapePressed: collapse()

    // Backdrop Tap-outside to collapse
    MouseArea {
        anchors.fill: parent
        z: 0
        enabled: root.active && !root.closingDown
        onClicked: root.collapse()
    }

    // Source QuickOrb hit-target: allows clicking orb anytime (mid-open, open, mid-close) to toggle/interrupt
    MouseArea {
        x: root.startX
        y: root.startY
        width: root.startW
        height: root.startH
        z: 100
        enabled: root.active || root.morphAnimating
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            mouse.accepted = true;
            if (root.active && !root.closingDown)
                root.collapse();
            else
                root.start(root.startX, root.startY, root.startW, root.startH, root.realIconX, root.realIconY, root.realIconW, root.realIconH, root.activeMetric);
        }
    }

    // Material 3 Physical Morphing Card Container
    Rectangle {
        id: morphCard

        x: root.morphAnimating ? root.morphX : root.endX
        y: root.morphAnimating ? root.morphY : root.endY
        width: root.morphAnimating ? root.morphW : root.endW
        height: root.morphAnimating ? root.morphH : root.endH
        radius: root.morphAnimating ? root.morphRadius : root.endRadius
        color: "transparent"
        clip: root.morphAnimating
        z: 1

        readonly property color drawerBg: Qt.alpha(Colours.shellTintDrawer, Colours.transparencyEnabled ? Colours.transparencyBase : 1.0)

        // Clean Tonal M3 Surface Background (Zero Borders, Zero Shadows; translucent for compositor blur + crossfade out on close)
        Rectangle {
            id: cardBg
            anchors.fill: parent
            radius: morphCard.radius
            color: Qt.alpha(morphCard.drawerBg, morphCard.drawerBg.a * Math.max(0, 1 - root.morphPillOpacity))
            border.width: 0
            border.color: "transparent"
            antialiasing: true
            smooth: true
        }

        // In-flight click absorber: allows clicking card during collapse to interrupt and re-expand
        MouseArea {
            z: 99
            anchors.fill: parent
            enabled: root.closingDown
            onClicked: mouse => {
                mouse.accepted = true;
                root.start(root.startX, root.startY, root.startW, root.startH, root.realIconX, root.realIconY, root.realIconW, root.realIconH, root.activeMetric);
            }
        }

        // Pill Echo: solid orb surface + centered resting dial crossfading with expanded card content
        Rectangle {
            id: pillEcho
            anchors.fill: parent
            radius: morphCard.radius
            color: Colours.tileSurface
            border.width: 0
            border.color: "transparent"
            opacity: root.morphPillOpacity
            visible: opacity > 0.001
            z: 5

            Item {
                id: collapsedPillContent
                anchors.centerIn: parent
                width: root.startW
                height: root.startH
                transformOrigin: Item.Center
                scale: (0.90 + 0.10 * root.morphPillOpacity) * (1.0 - 0.14 * root.morphProgress)
                transform: Translate {
                    x: -(morphCard.width * 0.5 - 38) * root.morphProgress
                    y: -(morphCard.height * 0.5 - 34) * root.morphProgress
                }

            // Circular Gauge Progress Ring
            Shape {
                id: morphProgressShape
                anchors.fill: parent
                anchors.margins: 3
                preferredRendererType: Shape.CurveRenderer
                asynchronous: true

                readonly property real currentVal: {
                    if (root.activeMetric === "brightness") {
                        const b = (root.activeMonitor && typeof root.activeMonitor.brightness === "number") ? root.activeMonitor.brightness : 0;
                        return Math.max(0, Math.min(1.0, b));
                    } else if (root.activeMetric === "mic") {
                        return Audio.sourceMuted ? 0 : Math.max(0, Math.min(1.0, Audio.sourceVolume / (GlobalConfig.services.maxVolume || 1.0)));
                    } else {
                        return Audio.muted ? 0 : Math.max(0, Math.min(1.0, Audio.volume / (GlobalConfig.services.maxVolume || 1.0)));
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
                    strokeWidth: morphProgressShape.strokeW
                    capStyle: ShapePath.RoundCap

                    PathAngleArc {
                        startAngle: -90
                        sweepAngle: 360
                        radiusX: morphProgressShape.arcR
                        radiusY: morphProgressShape.arcR
                        centerX: morphProgressShape.cX
                        centerY: morphProgressShape.cY
                    }
                }

                // Active Track
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: morphProgressShape.ringAccent
                    strokeWidth: morphProgressShape.strokeW
                    capStyle: ShapePath.RoundCap

                    PathAngleArc {
                        startAngle: -90
                        sweepAngle: Math.max(0.1, 360 * morphProgressShape.currentVal)
                        radiusX: morphProgressShape.arcR
                        radiusY: morphProgressShape.arcR
                        centerX: morphProgressShape.cX
                        centerY: morphProgressShape.cY
                    }
                }
            }

            MaterialIcon {
                anchors.centerIn: parent
                iconPointSize: Tokens.font.size.large
                fill: 1

                text: {
                    if (root.activeMetric === "brightness") {
                        const b = (root.activeMonitor && typeof root.activeMonitor.brightness === "number") ? root.activeMonitor.brightness : 0;
                        return `brightness_${Math.max(1, Math.min(7, Math.round(b * 6) + 1))}`;
                    } else if (root.activeMetric === "mic") {
                        return Icons.getMicVolumeIcon(Audio.sourceVolume, Audio.sourceMuted);
                    } else {
                        return Icons.getVolumeIcon(Audio.volume, Audio.muted);
                    }
                }

                color: {
                    if (root.activeMetric === "brightness") {
                        return Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3tertiary;
                    } else if (root.activeMetric === "mic") {
                        return Audio.sourceMuted ? Colours.palette.m3error : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3secondary);
                    } else {
                        return Audio.muted ? Colours.palette.m3error : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3primary);
                    }
                }
            }
            }
        }

        // Expanded Rich Content (Olvex Clean Element Design — centered & scaled inside clipped morphCard like DrawerPillMorph)
        StyledFlickable {
            id: cardContent
            x: root.morphAnimating ? (morphCard.width - width) / 2 : 18
            y: root.morphAnimating ? (morphCard.height - height) / 2 : 18
            width: root.contentInnerW
            height: Math.max(100, (root.morphAnimating ? root.endH : morphCard.height) - 36)
            contentWidth: root.contentInnerW
            contentHeight: cardLayout.implicitHeight
            clip: true
            opacity: root.morphContentOpacity
            scale: root.morphAnimating ? (0.93 + 0.07 * root.morphContentOpacity) : 1.0
            transformOrigin: Item.Center
            transform: Translate {
                y: root.morphAnimating ? (1.0 - root.morphContentOpacity) * 8 : 0
            }

            ColumnLayout {
                id: cardLayout
                width: root.contentInnerW
                spacing: 14

                // ── 1. Header Bar ──
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 12
                    Layout.rightMargin: 12
                    spacing: 10

                    Rectangle {
                        width: 34
                        height: 34
                        radius: 17
                        color: Qt.alpha(Colours.palette.m3primary, 0.16)

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "tune"
                            color: Colours.palette.m3primary
                            iconPointSize: Tokens.font.size.normal
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            text: root.hasBrightnessSupport ? qsTr("Sound & Display") : qsTr("Sound & Audio")
                            font.weight: 600
                            textPointSize: Tokens.font.size.normal
                            color: Colours.palette.m3onSurface
                        }

                        StyledText {
                            text: {
                                const sinkName = (Audio.sink && Audio.sink.description) ? Audio.sink.description : ((Audio.sink && Audio.sink.name) ? Audio.sink.name : qsTr("Default Output"));
                                return sinkName;
                            }
                            textPointSize: Tokens.font.size.smaller
                            font.weight: 400
                            color: Qt.alpha(Colours.palette.m3onSurface, 0.60)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Close Button
                    IconButton {
                        icon: "close"
                        type: IconButton.Text
                        inactiveOnColour: Qt.alpha(Colours.palette.m3onSurface, 0.70)
                        onClicked: root.collapse()
                    }
                }

                // Subtle Divider
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Qt.alpha(Colours.palette.m3outlineVariant, 0.25)
                }

                // ── 2. UNIFIED AUDIO HUB CONTAINER ──
                Rectangle {
                    id: audioHubCard
                    Layout.fillWidth: true
                    radius: Tokens.rounding.normal
                    color: Colours.tileSurface
                    implicitHeight: audioHubCol.implicitHeight + 24
                    visible: Config.bar.quickOrb.showMediaVolume || Config.bar.quickOrb.showUiSounds || Config.bar.quickOrb.showMicrophone

                    Behavior on color {
                        CAnim { duration: Tokens.anim.durations.normal }
                    }

                    ColumnLayout {
                        id: audioHubCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12

                        // A. Master Media Volume
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: Config.bar.quickOrb.showMediaVolume

                            RowLayout {
                                Layout.fillWidth: true

                                StyledText {
                                    text: qsTr("Media Volume")
                                    font.weight: 500
                                    textPointSize: Tokens.font.size.smaller
                                    color: Colours.palette.m3onSurface
                                }

                                Item { Layout.fillWidth: true }

                                StyledText {
                                    text: Audio.muted ? qsTr("Muted") : `${Math.round(Audio.volume * 100)}%`
                                    font.weight: 600
                                    textPointSize: Tokens.font.size.smaller
                                    color: Audio.muted ? Colours.palette.m3error : Colours.palette.m3primary
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                // M3 Morphing Square/Circle Button (GPU-rendered crisp HD)
                                Rectangle {
                                    id: volBtn
                                    width: 34
                                    height: 34
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 34

                                    readonly property bool isVolActive: !Audio.muted && Audio.volume > 0.001

                                    radius: isVolActive ? Tokens.rounding.small : height / 2
                                    color: isVolActive ? Colours.palette.m3primary : (Audio.muted ? Colours.palette.m3error : Qt.alpha(Colours.palette.m3onSurface, 0.12))

                                    Behavior on radius {
                                        Anim { type: Anim.FastSpatial }
                                    }

                                    Behavior on color {
                                        CAnim { duration: Tokens.anim.durations.normal }
                                    }

                                    HoverHandler {
                                        id: volBtnHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    StateLayer {
                                        color: volBtn.isVolActive ? Colours.palette.m3onPrimary : (Audio.muted ? Colours.palette.m3onError : Colours.palette.m3primary)
                                    }

                                    VolumeLottieIcon {
                                        anchors.centerIn: parent
                                        size: 20
                                        volumeLevel: Audio.volume
                                        muted: Audio.muted
                                        color: volBtn.isVolActive ? Colours.palette.m3onPrimary : (Audio.muted ? Colours.palette.m3onError : Qt.alpha(Colours.palette.m3onSurface, 0.70))
                                        activeMutedColor: Colours.palette.m3onError
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (Audio.sink && Audio.sink.audio)
                                                Audio.sink.audio.muted = !Audio.sink.audio.muted;
                                        }
                                    }
                                }

                                StyledSlider {
                                    Layout.fillWidth: true
                                    showValue: false
                                    from: 0
                                    to: GlobalConfig.services.maxVolume || 1.0
                                    value: Audio.volume
                                    activeTrackColor: Audio.muted ? Colours.palette.m3error : Colours.palette.m3primary
                                    thumbColor: Audio.muted ? Colours.palette.m3error : Colours.palette.m3primary
                                    inactiveTrackColor: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.12) : Qt.alpha(Colours.palette.m3onSurface, 0.16)
                                    onMoved: Audio.setVolume(value)
                                }
                            }
                        }

                        // Hairline Divider 1
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.18)
                            visible: Config.bar.quickOrb.showMediaVolume && (Config.bar.quickOrb.showUiSounds || Config.bar.quickOrb.showMicrophone)
                        }

                        // B. Notification & Alerts Sound Volume
                        ColumnLayout {
                            id: notifSoundSection
                            Layout.fillWidth: true
                            spacing: 8
                            visible: Config.bar.quickOrb.showUiSounds

                            readonly property bool isNotifSoundEnabled: (GlobalConfig.services.uiSounds && GlobalConfig.services.uiSounds.enabled !== undefined) ? GlobalConfig.services.uiSounds.enabled : true
                            readonly property real notifVol: (GlobalConfig.services.uiSounds && typeof GlobalConfig.services.uiSounds.volume === "number") ? GlobalConfig.services.uiSounds.volume : 0.8
                            readonly property bool isEffectivelyMuted: !notifSoundSection.isNotifSoundEnabled || notifSoundSection.notifVol <= 0.001

                            Timer {
                                id: notifPreviewDebounce
                                interval: 250
                                repeat: false
                                onTriggered: {
                                    GlobalConfig.save();
                                    if (UiSounds && typeof UiSounds.preview === "function") {
                                        const soundFile = (GlobalConfig.services.uiSounds && GlobalConfig.services.uiSounds.notificationsSound) ? GlobalConfig.services.uiSounds.notificationsSound : "notif.mp3";
                                        UiSounds.preview(soundFile);
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true

                                StyledText {
                                    text: qsTr("Notification & Alerts")
                                    font.weight: 500
                                    textPointSize: Tokens.font.size.smaller
                                    color: Colours.palette.m3onSurface
                                }

                                Item { Layout.fillWidth: true }

                                StyledText {
                                    text: notifSoundSection.isEffectivelyMuted ? qsTr("Muted") : `${Math.round(notifSoundSection.notifVol * 100)}%`
                                    font.weight: 600
                                    textPointSize: Tokens.font.size.smaller
                                    color: notifSoundSection.isEffectivelyMuted ? Colours.palette.m3error : Colours.palette.m3secondary
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                // M3 Morphing Square/Circle Button (GPU-rendered crisp HD)
                                Rectangle {
                                    id: notifSoundBtn
                                    width: 34
                                    height: 34
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 34

                                    readonly property bool isNotifActive: !notifSoundSection.isEffectivelyMuted

                                    radius: isNotifActive ? Tokens.rounding.small : height / 2
                                    color: isNotifActive ? Colours.palette.m3primary : Colours.palette.m3error

                                    Behavior on radius {
                                        Anim { type: Anim.FastSpatial }
                                    }

                                    Behavior on color {
                                        CAnim { duration: Tokens.anim.durations.normal }
                                    }

                                    HoverHandler {
                                        id: notifSoundBtnHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    StateLayer {
                                        color: notifSoundBtn.isNotifActive ? Colours.palette.m3onPrimary : (notifSoundSection.isEffectivelyMuted ? Colours.palette.m3onError : Colours.palette.m3primary)
                                    }

                                    BellLottieIcon {
                                        anchors.centerIn: parent
                                        size: 20
                                        muted: !notifSoundBtn.isNotifActive
                                        color: notifSoundBtn.isNotifActive ? Colours.palette.m3onPrimary : Colours.palette.m3onError
                                        activeMutedColor: Colours.palette.m3onError
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (GlobalConfig.services.uiSounds) {
                                                if (notifSoundSection.isEffectivelyMuted) {
                                                    GlobalConfig.services.uiSounds.enabled = true;
                                                    if (notifSoundSection.notifVol <= 0.001)
                                                        GlobalConfig.services.uiSounds.volume = 0.8;
                                                    GlobalConfig.save();
                                                    notifPreviewDebounce.restart();
                                                } else {
                                                    GlobalConfig.services.uiSounds.enabled = false;
                                                    GlobalConfig.save();
                                                }
                                            }
                                        }
                                    }
                                }

                                StyledSlider {
                                    Layout.fillWidth: true
                                    showValue: false
                                    from: 0
                                    to: 1.0
                                    value: notifSoundSection.isNotifSoundEnabled ? notifSoundSection.notifVol : 0
                                    activeTrackColor: notifSoundSection.isEffectivelyMuted ? Colours.palette.m3error : Colours.palette.m3secondary
                                    thumbColor: notifSoundSection.isEffectivelyMuted ? Colours.palette.m3error : Colours.palette.m3secondary
                                    inactiveTrackColor: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.12) : Qt.alpha(Colours.palette.m3onSurface, 0.16)
                                    onMoved: {
                                        if (GlobalConfig.services.uiSounds) {
                                            if (!GlobalConfig.services.uiSounds.enabled)
                                                GlobalConfig.services.uiSounds.enabled = true;
                                            GlobalConfig.services.uiSounds.volume = value;
                                            notifPreviewDebounce.restart();
                                        }
                                    }
                                }
                            }
                        }

                        // Hairline Divider 2
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.18)
                            visible: (Config.bar.quickOrb.showMediaVolume || Config.bar.quickOrb.showUiSounds) && Config.bar.quickOrb.showMicrophone
                        }

                        // C. Microphone Input Volume
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: Config.bar.quickOrb.showMicrophone

                            RowLayout {
                                Layout.fillWidth: true

                                StyledText {
                                    text: qsTr("Microphone Input")
                                    font.weight: 500
                                    textPointSize: Tokens.font.size.smaller
                                    color: Colours.palette.m3onSurface
                                }

                                Item { Layout.fillWidth: true }

                                StyledText {
                                    text: Audio.sourceMuted ? qsTr("Muted") : `${Math.round(Audio.sourceVolume * 100)}%`
                                    font.weight: 600
                                    textPointSize: Tokens.font.size.smaller
                                    color: Audio.sourceMuted ? Colours.palette.m3error : Colours.palette.m3secondary
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                // M3 Morphing Square/Circle Button (GPU-rendered crisp HD)
                                Rectangle {
                                    id: micBtn
                                    width: 34
                                    height: 34
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 34

                                    readonly property bool isMicActive: !Audio.sourceMuted && Audio.sourceVolume > 0.001

                                    radius: isMicActive ? Tokens.rounding.small : height / 2
                                    color: isMicActive ? Colours.palette.m3primary : (Audio.sourceMuted ? Colours.palette.m3error : Qt.alpha(Colours.palette.m3onSurface, 0.12))

                                    Behavior on radius {
                                        Anim { type: Anim.FastSpatial }
                                    }

                                    Behavior on color {
                                        CAnim { duration: Tokens.anim.durations.normal }
                                    }

                                    HoverHandler {
                                        id: micBtnHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    StateLayer {
                                        color: micBtn.isMicActive ? Colours.palette.m3onPrimary : (Audio.sourceMuted ? Colours.palette.m3onError : Colours.palette.m3primary)
                                    }

                                    MicLottieIcon {
                                        anchors.centerIn: parent
                                        size: 20
                                        muted: Audio.sourceMuted
                                        inputLevel: Audio.sourceVolume
                                        color: micBtn.isMicActive ? Colours.palette.m3onPrimary : (Audio.sourceMuted ? Colours.palette.m3onError : Qt.alpha(Colours.palette.m3onSurface, 0.70))
                                        activeMutedColor: Colours.palette.m3onError
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (Audio.source && Audio.source.audio)
                                                Audio.source.audio.muted = !Audio.source.audio.muted;
                                        }
                                    }
                                }

                                StyledSlider {
                                    Layout.fillWidth: true
                                    showValue: false
                                    from: 0
                                    to: GlobalConfig.services.maxVolume || 1.0
                                    value: Audio.sourceVolume
                                    activeTrackColor: Audio.sourceMuted ? Colours.palette.m3error : Colours.palette.m3secondary
                                    thumbColor: Audio.sourceMuted ? Colours.palette.m3error : Colours.palette.m3secondary
                                    inactiveTrackColor: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.12) : Qt.alpha(Colours.palette.m3onSurface, 0.16)
                                    onMoved: Audio.setSourceVolume(value)
                                }
                            }
                        }
                    }
                }

                // ── 3. COMPACT DEVICE SWITCHERS ──
                Rectangle {
                    id: devicesCard
                    Layout.fillWidth: true
                    radius: Tokens.rounding.normal
                    color: Colours.tileSurface
                    implicitHeight: devicesCol.implicitHeight + 24
                    visible: Config.bar.quickOrb.showDeviceSwitchers && ((Audio.sinks && Audio.sinks.length > 1) || (Audio.sources && Audio.sources.length > 1))

                    Behavior on color {
                        CAnim { duration: Tokens.anim.durations.normal }
                    }

                    ColumnLayout {
                        id: devicesCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Output Devices section
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: Audio.sinks && Audio.sinks.length > 1

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                StyledText {
                                    text: qsTr("Playback Output")
                                    font.weight: 600
                                    textPointSize: Tokens.font.size.smaller - 1
                                    color: Qt.alpha(Colours.palette.m3onSurface, 0.70)
                                }
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: Audio.sinks

                                    Rectangle {
                                        id: sinkChip
                                        required property PwNode modelData
                                        readonly property bool isSelected: Boolean(Audio.sink && Audio.sink.id === modelData.id)
                                        readonly property string dName: modelData.description || modelData.name || qsTr("Device")
                                        readonly property string lowerName: dName.toLowerCase()

                                        height: 28
                                        width: Math.min(devicesCard.width - 20, sinkChipRow.implicitWidth + 18)
                                        radius: isSelected ? Tokens.rounding.small : height / 2
                                        color: isSelected
                                            ? Colours.palette.m3primary
                                            : (sinkChipHover.hovered ? Colours.tileFillHover : Colours.tileFill)

                                        Behavior on radius {
                                            Anim { type: Anim.FastSpatial }
                                        }

                                        Behavior on color {
                                            CAnim { duration: Tokens.anim.durations.normal }
                                        }

                                        HoverHandler {
                                            id: sinkChipHover
                                            cursorShape: Qt.PointingHandCursor
                                        }

                                        RowLayout {
                                            id: sinkChipRow
                                            anchors.centerIn: parent
                                            spacing: 5

                                            MaterialIcon {
                                                text: {
                                                    if (sinkChip.lowerName.includes("headphone") || sinkChip.lowerName.includes("headset") || sinkChip.lowerName.includes("earphone") || sinkChip.lowerName.includes("buds") || sinkChip.lowerName.includes("airpod"))
                                                        return "headphones";
                                                    if (sinkChip.lowerName.includes("hdmi") || sinkChip.lowerName.includes("tv"))
                                                        return "tv";
                                                    return "speaker";
                                                }
                                                color: sinkChip.isSelected ? Colours.palette.m3onPrimary : Qt.alpha(Colours.palette.m3onSurface, 0.75)
                                                iconPointSize: Tokens.font.size.smaller
                                            }

                                            StyledText {
                                                text: sinkChip.dName
                                                textPointSize: Tokens.font.size.smaller - 1
                                                font.weight: sinkChip.isSelected ? 600 : 400
                                                color: sinkChip.isSelected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: 150
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: Audio.setAudioSink(sinkChip.modelData)
                                        }
                                    }
                                }
                            }
                        }

                        // Subtle divider between sink & source if both exist
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.15)
                            visible: (Audio.sinks && Audio.sinks.length > 1) && (Audio.sources && Audio.sources.length > 1)
                        }

                        // Input Devices section
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: Audio.sources && Audio.sources.length > 1

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                StyledText {
                                    text: qsTr("Recording Input")
                                    font.weight: 600
                                    textPointSize: Tokens.font.size.smaller - 1
                                    color: Qt.alpha(Colours.palette.m3onSurface, 0.70)
                                }
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: Audio.sources

                                    Rectangle {
                                        id: sourceChip
                                        required property PwNode modelData
                                        readonly property bool isSelected: Boolean(Audio.source && Audio.source.id === modelData.id)
                                        readonly property string dName: modelData.description || modelData.name || qsTr("Mic Device")

                                        height: 28
                                        width: Math.min(devicesCard.width - 20, sourceChipRow.implicitWidth + 18)
                                        radius: isSelected ? Tokens.rounding.small : height / 2
                                        color: isSelected
                                            ? Colours.palette.m3primary
                                            : (sourceChipHover.hovered ? Colours.tileFillHover : Colours.tileFill)

                                        Behavior on radius {
                                            Anim { type: Anim.FastSpatial }
                                        }

                                        Behavior on color {
                                            CAnim { duration: Tokens.anim.durations.normal }
                                        }

                                        HoverHandler {
                                            id: sourceChipHover
                                            cursorShape: Qt.PointingHandCursor
                                        }

                                        RowLayout {
                                            id: sourceChipRow
                                            anchors.centerIn: parent
                                            spacing: 5

                                            MaterialIcon {
                                                text: "mic"
                                                color: sourceChip.isSelected ? Colours.palette.m3onPrimary : Qt.alpha(Colours.palette.m3onSurface, 0.75)
                                                iconPointSize: Tokens.font.size.smaller
                                            }

                                            StyledText {
                                                text: sourceChip.dName
                                                font.weight: sourceChip.isSelected ? 600 : 400
                                                textPointSize: Tokens.font.size.smaller - 1
                                                color: sourceChip.isSelected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: 150
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: Audio.setAudioSource(sourceChip.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── 4. COLLAPSIBLE APP VOLUMES ACCORDION ──
                Rectangle {
                    id: appVolumesAccordion
                    Layout.fillWidth: true
                    radius: Tokens.rounding.normal
                    color: Colours.tileSurface
                    visible: Audio.streams && Audio.streams.length > 0
                    implicitHeight: accordionCol.implicitHeight + 24

                    property bool expanded: false

                    Behavior on color {
                        CAnim { duration: Tokens.anim.durations.normal }
                    }

                    ColumnLayout {
                        id: accordionCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Accordion Header Row (Clickable)
                        Rectangle {
                            Layout.fillWidth: true
                            height: 36
                            radius: Tokens.rounding.small
                            color: headerHover.hovered ? Colours.tileFillHover : "transparent"

                            Behavior on color {
                                CAnim { duration: Tokens.anim.durations.normal }
                            }

                            HoverHandler {
                                id: headerHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            StateLayer {
                                color: Colours.palette.m3primary
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                StyledText {
                                    text: qsTr("App Volumes")
                                    font.weight: 600
                                    textPointSize: Tokens.font.size.smaller
                                    color: Colours.palette.m3onSurface
                                }

                                Rectangle {
                                    width: streamCountLabel.implicitWidth + 12
                                    height: 18
                                    radius: Tokens.rounding.full
                                    color: Qt.alpha(Colours.palette.m3primary, 0.18)

                                    StyledText {
                                        id: streamCountLabel
                                        anchors.centerIn: parent
                                        text: String(Audio.streams ? Audio.streams.length : 0)
                                        textPointSize: Tokens.font.size.smaller - 2
                                        font.weight: 600
                                        color: Colours.palette.m3primary
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                MaterialIcon {
                                    text: appVolumesAccordion.expanded ? "expand_less" : "expand_more"
                                    iconPointSize: Tokens.font.size.normal
                                    color: Qt.alpha(Colours.palette.m3onSurface, 0.65)
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: appVolumesAccordion.expanded = !appVolumesAccordion.expanded
                            }
                        }

                        // Expandable stream items list container
                        Item {
                            id: expandableStreamsContainer
                            Layout.fillWidth: true
                            clip: true
                            implicitHeight: appVolumesAccordion.expanded ? streamsInnerCol.implicitHeight : 0
                            visible: implicitHeight > 0

                            Behavior on implicitHeight {
                                NumberAnimation {
                                    duration: Tokens.anim.durations.normal
                                    easing.type: Easing.OutCubic
                                }
                            }

                            ColumnLayout {
                                id: streamsInnerCol
                                width: parent.width
                                spacing: 10

                                Repeater {
                                    model: Audio.streams

                                    ColumnLayout {
                                        id: streamItem
                                        required property PwNode modelData
                                        Layout.fillWidth: true
                                        spacing: 6

                                        readonly property string streamName: Audio.getStreamName(modelData)
                                        readonly property bool isStreamMuted: Audio.getStreamMuted(modelData)
                                        readonly property real streamVol: Audio.getStreamVolume(modelData)

                                        // Subtle separator before stream item
                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 1
                                            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.15)
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true

                                            StyledText {
                                                text: streamItem.streamName
                                                font.weight: 500
                                                textPointSize: Tokens.font.size.smaller
                                                color: Colours.palette.m3onSurface
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }

                                            StyledText {
                                                text: streamItem.isStreamMuted ? qsTr("Muted") : `${Math.round(streamItem.streamVol * 100)}%`
                                                font.weight: 600
                                                textPointSize: Tokens.font.size.smaller
                                                color: streamItem.isStreamMuted ? Colours.palette.m3error : Qt.alpha(Colours.palette.m3onSurface, 0.75)
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8

                                            // M3 Morphing App Stream Mute Button (34x34 matching all other buttons)
                                            Rectangle {
                                                id: streamBtn
                                                width: 34
                                                height: 34
                                                Layout.preferredWidth: 34
                                                Layout.preferredHeight: 34

                                                readonly property bool isStreamActive: !streamItem.isStreamMuted && streamItem.streamVol > 0.001

                                                radius: isStreamActive ? Tokens.rounding.small : height / 2
                                                color: isStreamActive ? Colours.palette.m3primary : (streamItem.isStreamMuted ? Colours.palette.m3error : Qt.alpha(Colours.palette.m3onSurface, 0.12))

                                                Behavior on radius {
                                                    Anim { type: Anim.FastSpatial }
                                                }

                                                Behavior on color {
                                                    CAnim { duration: Tokens.anim.durations.normal }
                                                }

                                                HoverHandler {
                                                    id: streamBtnHover
                                                    cursorShape: Qt.PointingHandCursor
                                                }

                                                StateLayer {
                                                    color: streamBtn.isStreamActive ? Colours.palette.m3onPrimary : (streamItem.isStreamMuted ? Colours.palette.m3onError : Colours.palette.m3primary)
                                                }

                                                MaterialIcon {
                                                    anchors.centerIn: parent
                                                    text: Icons.getVolumeIcon(streamItem.streamVol, streamItem.isStreamMuted)
                                                    iconPointSize: Tokens.font.size.large
                                                    color: streamBtn.isStreamActive ? Colours.palette.m3onPrimary : (streamItem.isStreamMuted ? Colours.palette.m3onError : Qt.alpha(Colours.palette.m3onSurface, 0.70))
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Audio.setStreamMuted(streamItem.modelData, !streamItem.isStreamMuted)
                                                }
                                            }

                                            StyledSlider {
                                                Layout.fillWidth: true
                                                showValue: false
                                                from: 0
                                                to: GlobalConfig.services.maxVolume || 1.0
                                                value: streamItem.streamVol
                                                activeTrackColor: streamItem.isStreamMuted ? Colours.palette.m3error : Colours.palette.m3primary
                                                thumbColor: streamItem.isStreamMuted ? Colours.palette.m3error : Colours.palette.m3primary
                                                inactiveTrackColor: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.12) : Qt.alpha(Colours.palette.m3onSurface, 0.16)
                                                onMoved: Audio.setStreamVolume(streamItem.modelData, value)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── 5. UNIFIED DISPLAY HUB CONTAINER ──
                Rectangle {
                    id: displayHubCard
                    Layout.fillWidth: true
                    radius: Tokens.rounding.normal
                    color: Colours.tileSurface
                    implicitHeight: displayHubCol.implicitHeight + 24
                    visible: (root.hasBrightnessSupport && Config.bar.quickOrb.showBrightness) || ((typeof NightLight !== "undefined" && NightLight) && Config.bar.quickOrb.showNightLight)

                    Behavior on color {
                        CAnim { duration: Tokens.anim.durations.normal }
                    }

                    ColumnLayout {
                        id: displayHubCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // A. Display Brightness Section
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: root.hasBrightnessSupport && Config.bar.quickOrb.showBrightness

                            RowLayout {
                                Layout.fillWidth: true

                                StyledText {
                                    text: qsTr("Display Brightness")
                                    font.weight: 500
                                    textPointSize: Tokens.font.size.smaller
                                    color: Colours.palette.m3onSurface
                                }

                                Item { Layout.fillWidth: true }

                                StyledText {
                                    text: `${Math.round(((root.activeMonitor && typeof root.activeMonitor.brightness === "number") ? root.activeMonitor.brightness : 0) * 100)}%`
                                    font.weight: 600
                                    textPointSize: Tokens.font.size.smaller
                                    color: Colours.palette.m3tertiary
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                // M3 Morphing Square/Circle Brightness Button (GPU-rendered crisp HD)
                                Rectangle {
                                    id: brightBtn
                                    width: 34
                                    height: 34
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 34

                                    readonly property real curB: (root.activeMonitor && typeof root.activeMonitor.brightness === "number") ? root.activeMonitor.brightness : 0
                                    readonly property bool isBrightActive: brightBtn.curB > 0.02

                                    radius: isBrightActive ? Tokens.rounding.small : height / 2
                                    color: isBrightActive ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.12)

                                    Behavior on radius {
                                        Anim { type: Anim.FastSpatial }
                                    }

                                    Behavior on color {
                                        CAnim { duration: Tokens.anim.durations.normal }
                                    }

                                    HoverHandler {
                                        id: brightBtnHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    StateLayer {
                                        color: brightBtn.isBrightActive ? Colours.palette.m3onPrimary : Colours.palette.m3primary
                                    }

                                    BrightnessLottieIcon {
                                        anchors.centerIn: parent
                                        size: 20
                                        brightness: brightBtn.curB
                                        color: brightBtn.isBrightActive ? Colours.palette.m3onPrimary : Qt.alpha(Colours.palette.m3onSurface, 0.70)
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.activeMonitor) {
                                                const next = root.activeMonitor.brightness < 0.5 ? 1.0 : 0.2;
                                                root.activeMonitor.setBrightness(next);
                                            }
                                        }
                                    }
                                }

                                StyledSlider {
                                    Layout.fillWidth: true
                                    showValue: false
                                    from: 0
                                    to: 1.0
                                    value: (root.activeMonitor && typeof root.activeMonitor.brightness === "number") ? root.activeMonitor.brightness : 0
                                    thumbColor: Colours.palette.m3tertiary
                                    activeTrackColor: Colours.palette.m3tertiary
                                    inactiveTrackColor: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.12) : Qt.alpha(Colours.palette.m3onSurface, 0.16)
                                    onMoved: {
                                        if (root.activeMonitor)
                                            root.activeMonitor.setBrightness(value);
                                    }
                                }
                            }
                        }

                        // Hairline Divider between Brightness and Night Light
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.18)
                            visible: (root.hasBrightnessSupport && Config.bar.quickOrb.showBrightness) && ((typeof NightLight !== "undefined" && NightLight) && Config.bar.quickOrb.showNightLight)
                        }

                        // B. Night Light Section (Warmth / Temperature Slider)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: (typeof NightLight !== "undefined" && NightLight) && Config.bar.quickOrb.showNightLight

                            RowLayout {
                                Layout.fillWidth: true

                                StyledText {
                                    text: qsTr("Night Light")
                                    font.weight: 500
                                    textPointSize: Tokens.font.size.smaller
                                    color: Colours.palette.m3onSurface
                                }

                                Item { Layout.fillWidth: true }

                                StyledText {
                                    text: NightLight.enabled ? `${NightLight.temperature}K` : qsTr("Off")
                                    font.weight: 600
                                    textPointSize: Tokens.font.size.smaller
                                    color: NightLight.enabled ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.50)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                // M3 Morphing Square/Circle Night Light Toggle Button
                                Rectangle {
                                    id: nlBtn
                                    width: 34
                                    height: 34
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 34

                                    radius: NightLight.enabled ? Tokens.rounding.small : height / 2
                                    color: NightLight.enabled ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.12)

                                    Behavior on radius {
                                        Anim { type: Anim.FastSpatial }
                                    }

                                    Behavior on color {
                                        CAnim { duration: Tokens.anim.durations.normal }
                                    }

                                    HoverHandler {
                                        id: nlBtnHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    StateLayer {
                                        color: NightLight.enabled ? Colours.palette.m3onPrimary : Colours.palette.m3primary
                                    }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: NightLight.enabled ? "nightlight" : "bedtime"
                                        iconPointSize: Tokens.font.size.large
                                        color: NightLight.enabled ? Colours.palette.m3onPrimary : Qt.alpha(Colours.palette.m3onSurface, 0.70)
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NightLight.toggle()
                                    }
                                }

                                StyledSlider {
                                    id: nlSlider
                                    Layout.fillWidth: true
                                    showValue: false
                                    enabled: NightLight.enabled
                                    from: 2500
                                    to: 6500
                                    stepSize: 50
                                    value: (typeof NightLight !== "undefined" && NightLight) ? NightLight.temperature : 4500
                                    activeTrackColor: NightLight.enabled ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.38)
                                    thumbColor: NightLight.enabled ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.38)
                                    inactiveTrackColor: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.12) : Qt.alpha(Colours.palette.m3onSurface, 0.16)
                                    opacity: NightLight.enabled ? 1.0 : 0.45

                                    Behavior on opacity {
                                        Anim { type: Anim.DefaultSpatial }
                                    }

                                    onMoved: {
                                        if (typeof NightLight !== "undefined" && NightLight)
                                            NightLight.setTemperature(Math.round(value));
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
