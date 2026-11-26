import QtQuick
import QtQuick.Shapes
import qs.components
import qs.services

Item {
    id: root

    property color color: Colours.palette.m3onSurface
    property color activeMutedColor: Colours.palette.m3onPrimary
    property color knockoutColor: Colours.palette.m3surfaceContainerHigh
    property bool muted: false      // false = Normal alerts (Filled bell), true = Silent mode (Outlined + diagonal slash)
    property bool swinging: false
    property real size: 24
    property real animDuration: 300
    property bool _ready: false

    readonly property color resolvedColor: root.muted ? root.activeMutedColor : root.color
    readonly property real unitScale: size / 24.0

    property real slashProgress: muted ? 1.0 : 0.0
    property real bellFill: muted ? 0.0 : 1.0
    property real waveOpacity: 0.0
    property real waveScale: 0.85

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    Behavior on bellFill {
        enabled: root._ready
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    // Trigger damped pendulum ring + scale pop + sound-wave pulse
    function triggerRing() {
        muteSettleAnim.stop();
        resetRotAnim.stop();
        unmuteSequence.stop();
        bellRingGroup.stop();
        iconContainer.ringRotation = 0.0;
        root.waveOpacity = 0.0;
        bellRingGroup.restart();
    }

    onMutedChanged: {
        if (!root._ready) {
            slashProgress = muted ? 1.0 : 0.0;
            bellFill = muted ? 0.0 : 1.0;
            return;
        }
        if (muted) {
            // Normal -> Silent: interrupt ring cleanly, draw 45 deg slash + subtle scale settle
            unmuteSequence.stop();
            bellRingGroup.stop();
            root.waveOpacity = 0.0;
            resetRotAnim.restart();
            muteSettleAnim.restart();
            slashDrawAnim.restart();
        } else {
            // Silent -> Normal: erase slash first, then pendulum swing + scale pop + sound waves
            slashDrawAnim.stop();
            muteSettleAnim.stop();
            resetRotAnim.stop();
            unmuteSequence.stop();
            bellRingGroup.stop();
            iconContainer.ringRotation = 0.0;
            root.waveOpacity = 0.0;
            unmuteSequence.restart();
        }
    }

    // Normal -> Silent: diagonal slash grows 0.0 -> 1.0 (180ms OutCubic)
    NumberAnimation {
        id: slashDrawAnim
        target: root
        property: "slashProgress"
        to: 1.0
        duration: 180
        easing.type: Easing.OutCubic
    }

    // Silent -> Normal: erase slash (140ms InCubic), then swing bell + scale pop + sound waves
    SequentialAnimation {
        id: unmuteSequence

        NumberAnimation {
            id: slashEraseAnim
            target: root
            property: "slashProgress"
            to: 0.0
            duration: 140
            easing.type: Easing.InCubic
        }

        ParallelAnimation {
            id: bellRingGroup

            SequentialAnimation {
                id: bellRingAnim
                NumberAnimation { target: iconContainer; property: "ringRotation"; to: 18;  duration: 75; easing.type: Easing.OutSine }
                NumberAnimation { target: iconContainer; property: "ringRotation"; to: -15; duration: 95; easing.type: Easing.InOutSine }
                NumberAnimation { target: iconContainer; property: "ringRotation"; to: 10;  duration: 90; easing.type: Easing.InOutSine }
                NumberAnimation { target: iconContainer; property: "ringRotation"; to: -5;  duration: 80; easing.type: Easing.InOutSine }
                NumberAnimation { target: iconContainer; property: "ringRotation"; to: 0;   duration: 80; easing.type: Easing.OutCubic }
            }

            SequentialAnimation {
                id: unmuteScalePop
                NumberAnimation {
                    target: iconContainer
                    property: "popScale"
                    to: 1.12
                    duration: 110
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.4
                }
                NumberAnimation {
                    target: iconContainer
                    property: "popScale"
                    to: 1.0
                    duration: 110
                    easing.type: Easing.OutCubic
                }
            }

            ParallelAnimation {
                id: soundWavePulse

                SequentialAnimation {
                    NumberAnimation {
                        target: root
                        property: "waveOpacity"
                        from: 0.0
                        to: 0.85
                        duration: 90
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: root
                        property: "waveOpacity"
                        from: 0.85
                        to: 0.0
                        duration: 230
                        easing.type: Easing.OutCubic
                    }
                }

                NumberAnimation {
                    target: root
                    property: "waveScale"
                    from: 0.85
                    to: 1.15
                    duration: 320
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    // Subtle compress settle on mute (1.0 -> 0.88 -> 1.0 over 160ms, no ring)
    SequentialAnimation {
        id: muteSettleAnim
        NumberAnimation { target: iconContainer; property: "popScale"; to: 0.88; duration: 80; easing.type: Easing.OutQuad }
        NumberAnimation { target: iconContainer; property: "popScale"; to: 1.00; duration: 80; easing.type: Easing.OutCubic }
    }

    // Smoothly reset tilt if interrupted mid-swing
    NumberAnimation {
        id: resetRotAnim
        target: iconContainer
        property: "ringRotation"
        to: 0.0
        duration: 120
        easing.type: Easing.OutCubic
    }

    Component.onCompleted: {
        slashProgress = muted ? 1.0 : 0.0;
        bellFill = muted ? 0.0 : 1.0;
        Qt.callLater(() => root._ready = true);
    }

    // Pulsing left/right acoustic wave arcs on unmute (clipped: false so waves radiate cleanly)
    Shape {
        id: soundWaveShape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true
        layer.smooth: true
        opacity: root.waveOpacity
        visible: root.waveOpacity > 0.005
        z: 2

        transform: Scale {
            origin.x: soundWaveShape.width / 2
            origin.y: soundWaveShape.height / 2
            xScale: root.waveScale
            yScale: root.waveScale
        }

        ShapePath {
            strokeWidth: 1.7 * root.unitScale
            strokeColor: root.resolvedColor
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            startX: 2.2 * root.unitScale
            startY: 6.4 * root.unitScale
            PathQuad {
                x: 2.2 * root.unitScale
                y: 17.6 * root.unitScale
                controlX: -2.2 * root.unitScale
                controlY: 12.0 * root.unitScale
            }
        }

        ShapePath {
            strokeWidth: 1.7 * root.unitScale
            strokeColor: root.resolvedColor
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            startX: 21.8 * root.unitScale
            startY: 6.4 * root.unitScale
            PathQuad {
                x: 21.8 * root.unitScale
                y: 17.6 * root.unitScale
                controlX: 26.2 * root.unitScale
                controlY: 12.0 * root.unitScale
            }
        }
    }

    Item {
        id: iconContainer
        anchors.fill: parent
        antialiasing: true

        property real ringRotation: 0.0
        property real popScale: 1.0

        transform: [
            Rotation {
                id: bellPivotRotation
                origin.x: iconContainer.width / 2
                origin.y: iconContainer.height * 0.15
                angle: iconContainer.ringRotation
            },
            Scale {
                id: iconScale
                origin.x: iconContainer.width / 2
                origin.y: iconContainer.height / 2
                xScale: iconContainer.popScale
                yScale: iconContainer.popScale
            }
        ]

        MaterialIcon {
            id: bellGlyph
            anchors.centerIn: parent
            text: "notifications"
            iconPointSize: root.size * 0.75
            fill: root.bellFill
            color: root.resolvedColor
            renderType: Text.QtRendering
            antialiasing: true
        }

        // Animated 45 deg diagonal mute slash with 1.5px background knockout border
        Shape {
            id: slashShape
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true
            layer.smooth: true
            visible: root.slashProgress > 0.005

            readonly property real startPt: 3.8 * root.unitScale
            readonly property real endPt: (3.8 + 16.4 * root.slashProgress) * root.unitScale

            ShapePath {
                strokeWidth: 4.9 * root.unitScale
                strokeColor: root.knockoutColor
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"

                startX: slashShape.startPt
                startY: slashShape.startPt
                PathLine {
                    x: slashShape.endPt
                    y: slashShape.endPt
                }
            }

            ShapePath {
                strokeWidth: 1.9 * root.unitScale
                strokeColor: root.resolvedColor
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"

                startX: slashShape.startPt
                startY: slashShape.startPt
                PathLine {
                    x: slashShape.endPt
                    y: slashShape.endPt
                }
            }
        }
    }
}
