import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.services

Item {
    id: root

    property bool paused: false

    property int variant: 0 // 0: Horizon Card, 1: Tonal Split
    property real clockScale: 1.0
    property color primaryColor: Colours.palette.m3primary
    property color secondaryColor: Colours.palette.m3secondary
    property color tertiaryColor: Colours.palette.m3tertiary
    property color onSurfaceColor: Colours.palette.m3onSurface
    property color surfaceColor: Colours.palette.m3surfaceContainerHigh
    property color surfaceHighColor: Colours.palette.m3surfaceContainerHighest
    property color secondaryContainerColor: Colours.palette.m3secondaryContainer
    property bool showDatePill: true

    readonly property real s: 0.90 * clockScale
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

    implicitWidth: Math.round(236 * s)
    implicitHeight: Math.round(118 * s)

    StyledRect {
        anchors.fill: parent
        radius: Math.round(28 * root.s)
        color: root.variant === 0
            ? root.surfaceColor
            : root.secondaryContainerColor

        RowLayout {
            anchors.fill: parent
            anchors.margins: Math.round(14 * root.s)
            spacing: Math.round(12 * root.s)

            // Left: Semi-circle horizon seconds gauge
            Canvas {
                Layout.alignment: Qt.AlignVCenter
                width: Math.round(78 * root.s)
                height: Math.round(78 * root.s)
                property real secVal: root.smoothSeconds
                property color trackCol: root.variant === 0 ? root.onSurfaceColor : Colours.palette.m3onSecondaryContainer
                property color arcCol: root.variant === 0 ? root.primaryColor : Colours.palette.m3onSecondaryContainer
                property color dotCol: root.tertiaryColor

                function cssRgba(c, a) {
                    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + (a !== undefined ? a : c.a) + ")";
                }

                onSecValChanged: requestPaint()
                onTrackColChanged: requestPaint()
                onArcColChanged: requestPaint()
                onDotColChanged: requestPaint()
                onWidthChanged: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const w = width, h = height;
                    if (w <= 4 || h <= 4)
                        return;

                    const cx = w / 2, cy = h * 0.68;
                    const r = w * 0.41;
                    const lw = Math.max(4, w * 0.095);
                    ctx.lineCap = "round";

                    const frac = Math.min(1.0, Math.max(0.0, secVal / 60.0));
                    const activeSpan = frac * Math.PI;
                    const endA = Math.PI + activeSpan;
                    const gapAngle = (lw * 1.45) / r;
                    const effGap = activeSpan < gapAngle * 2 ? Math.min(gapAngle, activeSpan * 0.5) : gapAngle;

                    ctx.strokeStyle = cssRgba(trackCol, 0.18);
                    ctx.lineWidth = lw;
                    if (activeSpan <= 0.002) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, Math.PI, Math.PI * 2);
                        ctx.stroke();
                    } else if (Math.PI - activeSpan > effGap) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, endA + effGap, Math.PI * 2);
                        ctx.stroke();
                    }

                    if (activeSpan > 0.002) {
                        ctx.strokeStyle = cssRgba(arcCol, 1.0);
                        ctx.lineWidth = lw;
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, Math.PI, endA);
                        ctx.stroke();
                    }

                    if (Math.PI - activeSpan > effGap) {
                        ctx.fillStyle = cssRgba(dotCol, 1.0);
                        ctx.beginPath();
                        ctx.arc(cx + r, cy, lw * 0.36, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                spacing: Math.round(2 * root.s)

                StyledText {
                    text: Time.hourStr + ":" + Time.minuteStr
                    color: root.variant === 0 ? root.primaryColor : Colours.palette.m3onSecondaryContainer
                    textPointSize: Math.max(14, Math.round(30 * root.s))
                    font.family: Tokens.font.family.clock
                    font.weight: Font.Black
                }

                StyledText {
                    visible: root.showDatePill
                    text: (Time.format("ddd") + " • " + Time.format("d MMM")).toUpperCase()
                    color: root.variant === 0 ? root.secondaryColor : Qt.alpha(Colours.palette.m3onSecondaryContainer, 0.78)
                    textPointSize: Math.max(6, Math.round(9 * root.s))
                    font.family: Tokens.font.family.sans
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.9 * root.s
                }
            }
        }
    }
}

