import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.services

Item {
    id: root

    property bool paused: false

    property int variant: 0 // 0: Wavy Ring, 1: Progress Wave
    property real clockScale: 1.0
    property color primaryColor: Colours.palette.m3primary
    property color secondaryColor: Colours.palette.m3secondary
    property color tertiaryColor: Colours.palette.m3tertiary
    property color onSurfaceColor: Colours.palette.m3onSurface
    property color surfaceColor: Colours.palette.m3surfaceContainerHigh
    property color surfaceHighColor: Colours.palette.m3surfaceContainerHighest
    property bool showDatePill: true

    readonly property real dialSize: Math.round(176 * clockScale)
    property real wavePhase: 0
    property real smoothSeconds: 0

    function tick(dt) {
        wavePhase += dt * 3.2;
        const now = new Date();
        smoothSeconds = now.getSeconds() + now.getMilliseconds() / 1000.0;
    }

    Component.onCompleted: tick(0)

    FrameAnimation {
        running: root.visible && !root.paused
        onTriggered: root.tick(frameTime)
    }

    implicitWidth: dialSize
    implicitHeight: dialSize

    StyledRect {
        anchors.fill: parent
        radius: width / 2
        color: root.surfaceColor

        Canvas {
            anchors.fill: parent
            property real phase: root.wavePhase
            property real secVal: root.smoothSeconds
            property int varIdx: root.variant
            property color colWave: root.primaryColor
            property color colTrack: root.onSurfaceColor
            property color colAccent: root.tertiaryColor

            function cssRgba(c, a) {
                return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + (a !== undefined ? a : c.a) + ")";
            }

            onPhaseChanged: requestPaint()
            onSecValChanged: requestPaint()
            onVarIdxChanged: requestPaint()
            onColWaveChanged: requestPaint()
            onColTrackChanged: requestPaint()
            onColAccentChanged: requestPaint()
            onWidthChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const w = width, h = height;
                if (w <= 8 || h <= 8)
                    return;

                const cx = w / 2;
                const cy = h / 2;
                const baseR = w * 0.415;
                const amp = w * 0.018;
                const waves = 12;
                const lw = Math.max(3, w * 0.032);
                ctx.lineCap = "round";
                ctx.lineJoin = "round";

                const maxFrac = varIdx === 0 ? 1.0 : Math.min(1.0, Math.max(0.0, secVal / 60.0));
                const startAngle = -Math.PI / 2;
                const activeSpan = maxFrac * Math.PI * 2;
                const activeEndAngle = startAngle + activeSpan;
                const gapAngle = (lw * 1.45) / baseR;
                const effGap = activeSpan < gapAngle * 2 ? Math.min(gapAngle, activeSpan * 0.5) : gapAngle;

                if (varIdx === 1) {
                    const rem = Math.PI * 2 - activeSpan;
                    ctx.strokeStyle = cssRgba(colTrack, 0.18);
                    ctx.lineWidth = lw;
                    if (activeSpan <= 0.002) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, baseR, 0, Math.PI * 2);
                        ctx.stroke();
                    } else if (rem > effGap * 2) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, baseR, activeEndAngle + effGap, startAngle + Math.PI * 2 - effGap);
                        ctx.stroke();
                    }
                }

                if (varIdx === 0 || activeSpan > 0.002) {
                    const steps = 200;
                    const totalSteps = Math.max(2, Math.ceil(steps * maxFrac));

                    ctx.strokeStyle = cssRgba(varIdx === 0 ? colWave : colAccent, 1.0);
                    ctx.lineWidth = lw;
                    ctx.beginPath();
                    for (let i = 0; i <= totalSteps; i++) {
                        const u = i / totalSteps;
                        const angle = startAngle + u * activeSpan;
                        let env = 1.0;
                        if (varIdx === 1) {
                            const fade = Math.min(u / 0.1, (1.0 - u) / 0.1);
                            env = Math.max(0.0, Math.min(1.0, fade));
                        }
                        const r = baseR + Math.sin(angle * waves + phase) * amp * env;
                        const x = cx + Math.cos(angle) * r;
                        const y = cy + Math.sin(angle) * r;
                        if (i === 0)
                            ctx.moveTo(x, y);
                        else
                            ctx.lineTo(x, y);
                    }
                    if (varIdx === 0)
                        ctx.closePath();
                    ctx.stroke();
                }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Math.round(2 * root.clockScale)

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Time.hourStr + ":" + Time.minuteStr
                color: root.primaryColor
                textPointSize: Math.max(12, Math.round(28 * root.clockScale))
                font.family: Tokens.font.family.clock
                font.weight: Font.Black
            }

            StyledText {
                visible: root.showDatePill
                Layout.alignment: Qt.AlignHCenter
                text: Time.format("ddd d").toUpperCase()
                color: root.secondaryColor
                textPointSize: Math.max(6, Math.round(9 * root.clockScale))
                font.family: Tokens.font.family.sans
                font.weight: Font.DemiBold
                font.letterSpacing: 1.0 * root.clockScale
            }
        }
    }
}

