import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.services

Item {
    id: root

    property bool paused: false

    property int variant: 0 // 0: Orbit Arc, 1: Dual Track
    property real clockScale: 1.0
    property color primaryColor: Colours.palette.m3primary
    property color secondaryColor: Colours.palette.m3secondary
    property color tertiaryColor: Colours.palette.m3tertiary
    property color onSurfaceColor: Colours.palette.m3onSurface
    property color surfaceColor: Colours.palette.m3surfaceContainerHigh
    property color surfaceHighColor: Colours.palette.m3surfaceContainerHighest
    property bool showDatePill: true

    readonly property real dialSize: Math.round(172 * clockScale)
    property real smoothSeconds: 0

    function syncSeconds() {
        const now = new Date();
        smoothSeconds = now.getSeconds() + now.getMilliseconds() / 1000.0;
    }

    Component.onCompleted: syncSeconds()

    FrameAnimation {
        running: root.visible && !root.paused
        onTriggered: root.syncSeconds()
    }

    implicitWidth: dialSize
    implicitHeight: dialSize

    StyledRect {
        anchors.fill: parent
        radius: width / 2
        color: root.surfaceColor

        Canvas {
            id: ringCanvas
            anchors.fill: parent
            property real secVal: root.smoothSeconds
            property int minVal: Time.minutes
            property int varIdx: root.variant
            property color colTrack: root.onSurfaceColor
            property color colSec: root.tertiaryColor
            property color colMin: root.primaryColor

            function cssRgba(c, a) {
                return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + (a !== undefined ? a : c.a) + ")";
            }

            onSecValChanged: requestPaint()
            onMinValChanged: requestPaint()
            onVarIdxChanged: requestPaint()
            onColTrackChanged: requestPaint()
            onColSecChanged: requestPaint()
            onColMinChanged: requestPaint()
            onWidthChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const w = width, h = height;
                if (w <= 8 || h <= 8)
                    return;

                const cx = w / 2;
                const cy = h / 2;
                const startA = -Math.PI / 2;
                const secFrac = Math.min(1.0, Math.max(0.0, secVal / 60.0));
                const secSpan = secFrac * Math.PI * 2;
                const secAngle = startA + secSpan;

                // Outer second track
                const rOuter = w * 0.435;
                const lwOuter = Math.max(2, w * 0.032);
                const gapOuter = (lwOuter * 1.45) / rOuter;
                ctx.lineCap = "round";

                if (varIdx === 0) {
                    const effGapOuter = secSpan < gapOuter * 2 ? Math.min(gapOuter, secSpan * 0.5) : gapOuter;
                    const remOuter = Math.PI * 2 - secSpan;
                    ctx.strokeStyle = cssRgba(colTrack, 0.16);
                    ctx.lineWidth = lwOuter;
                    if (secSpan <= 0.002) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                        ctx.stroke();
                    } else if (remOuter > effGapOuter * 2) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, rOuter, secAngle + effGapOuter, startA + Math.PI * 2 - effGapOuter);
                        ctx.stroke();
                    }

                    if (secSpan > 0.002) {
                        ctx.strokeStyle = cssRgba(colSec, 1.0);
                        ctx.lineWidth = lwOuter;
                        ctx.beginPath();
                        ctx.arc(cx, cy, rOuter, startA, secAngle);
                        ctx.stroke();
                    }
                } else {
                    // Variant 1: Outer subtle orbit track + inner M3 segmented minute progress ring
                    ctx.strokeStyle = cssRgba(colTrack, 0.16);
                    ctx.lineWidth = lwOuter;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                    ctx.stroke();

                    const rInner = w * 0.375;
                    const lwInner = Math.max(2, w * 0.026);
                    const minFrac = Math.min(1.0, Math.max(0.0, (minVal + secVal / 60.0) / 60.0));
                    const minSpan = minFrac * Math.PI * 2;
                    const minAngle = startA + minSpan;
                    const gapInner = (lwInner * 1.45) / rInner;
                    const effGapInner = minSpan < gapInner * 2 ? Math.min(gapInner, minSpan * 0.5) : gapInner;
                    const remInner = Math.PI * 2 - minSpan;

                    ctx.strokeStyle = cssRgba(colTrack, 0.16);
                    ctx.lineWidth = lwInner;
                    if (minSpan <= 0.002) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                        ctx.stroke();
                    } else if (remInner > effGapInner * 2) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, rInner, minAngle + effGapInner, startA + Math.PI * 2 - effGapInner);
                        ctx.stroke();
                    }

                    if (minSpan > 0.002) {
                        ctx.strokeStyle = cssRgba(colMin, 1.0);
                        ctx.lineWidth = lwInner;
                        ctx.beginPath();
                        ctx.arc(cx, cy, rInner, startA, minAngle);
                        ctx.stroke();
                    }
                }

                // Orbiting second dot
                const dotX = cx + Math.cos(secAngle) * rOuter;
                const dotY = cy + Math.sin(secAngle) * rOuter;
                ctx.fillStyle = cssRgba(colSec, 1.0);
                ctx.beginPath();
                ctx.arc(dotX, dotY, Math.max(3, w * 0.036), 0, Math.PI * 2);
                ctx.fill();
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Math.round(4 * root.clockScale)

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Time.hourStr + ":" + Time.minuteStr
                color: root.primaryColor
                textPointSize: Math.max(12, Math.round(30 * root.clockScale))
                font.family: Tokens.font.family.clock
                font.weight: Font.Bold
                font.letterSpacing: -0.5 * root.clockScale
            }

            StyledRect {
                visible: root.showDatePill
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Math.round(dateBadge.implicitWidth + 14 * root.clockScale)
                implicitHeight: Math.round(dateBadge.implicitHeight + 4 * root.clockScale)
                radius: height / 2
                color: root.surfaceHighColor

                StyledText {
                    id: dateBadge
                    anchors.centerIn: parent
                    text: Time.format("ddd d").toUpperCase()
                    color: root.onSurfaceColor
                    textPointSize: Math.max(6, Math.round(8.5 * root.clockScale))
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.8 * root.clockScale
                }
            }
        }
    }
}

