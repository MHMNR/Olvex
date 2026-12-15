import QtQuick
import Olvex.Config
import qs.components
import qs.services

Item {
    id: root

    property bool paused: false

    property int variant: 0 // 0: Card, 1: Frameless
    property real clockScale: 1.0
    property color primaryColor: Colours.palette.m3primary
    property color secondaryColor: Colours.palette.m3secondary
    property color tertiaryColor: Colours.palette.m3tertiary
    property color onSurfaceColor: Colours.palette.m3onSurface
    property color surfaceColor: Colours.palette.m3surfaceContainerHigh
    property color surfaceHighColor: Colours.palette.m3surfaceContainerHighest
    property color tertiaryContainerColor: Colours.palette.m3tertiaryContainer
    property bool showDatePill: true

    readonly property real s: 0.90 * clockScale
    property real smoothSeconds: 0

    function syncSeconds() {
        const now = new Date();
        smoothSeconds = now.getSeconds() + now.getMilliseconds() / 1000.0;
    }

    Component.onCompleted: {
        Time.secondsRefCount++;
        syncSeconds();
    }
    Component.onDestruction: Time.secondsRefCount--

    FrameAnimation {
        running: root.visible && !root.paused
        onTriggered: root.syncSeconds()
    }

    implicitWidth: Math.round(156 * s)
    implicitHeight: Math.round(184 * s)

    StyledRect {
        anchors.fill: parent
        radius: Math.round(30 * root.s)
        border.width: 0
        border.color: "transparent"
        color: root.variant === 0 ? root.surfaceColor : "transparent"

        Item {
            anchors.fill: parent
            anchors.margins: root.variant === 0 ? Math.round(16 * root.s) : Math.round(4 * root.s)

            // Center Meridian Spine: Live 60fps Vertical Seconds Progress Bar
            Item {
                id: spine
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(4, Math.round(5 * root.s))

                readonly property real gapPx: Math.max(4, Math.round(5 * root.s))

                StyledRect {
                    id: activeFill
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: Math.max(width, parent.height * (root.smoothSeconds / 60.0))
                    radius: width / 2
                    color: Colours.palette.m3tertiary
                }

                StyledRect {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: Math.max(0, parent.height - activeFill.height - spine.gapPx)
                    visible: height >= width
                    radius: width / 2
                    color: Qt.alpha(root.onSurfaceColor, 0.16)
                }
            }

            // Left Half: Top-aligned Hours + Day, Bottom Date
            Item {
                anchors.left: parent.left
                anchors.right: spine.left
                anchors.rightMargin: Math.round(10 * root.s)
                anchors.top: parent.top
                anchors.bottom: parent.bottom

                Column {
                    anchors.top: parent.top
                    anchors.topMargin: Math.round(4 * root.s)
                    anchors.right: parent.right
                    spacing: Math.round(4 * root.s)

                    StyledText {
                        anchors.right: parent.right
                        text: Time.hourStr
                        color: root.primaryColor
                        textPixelSize: Math.max(18, Math.round(44 * root.s))
                        font.family: Tokens.font.family.clock
                        font.weight: Font.Black
                        font.letterSpacing: -1.5 * root.s
                    }

                    StyledText {
                        visible: root.showDatePill
                        anchors.right: parent.right
                        text: Time.format("ddd").toUpperCase()
                        color: root.secondaryColor
                        textPixelSize: Math.max(8, Math.round(10 * root.s))
                        font.family: Tokens.font.family.sans
                        font.weight: Font.Bold
                        font.letterSpacing: 1.4 * root.s
                    }
                }

                StyledText {
                    visible: root.showDatePill
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.round(6 * root.s)
                    anchors.right: parent.right
                    text: Time.format("d MMM").toUpperCase()
                    color: Qt.alpha(root.onSurfaceColor, 0.62)
                    textPixelSize: Math.max(7, Math.round(9 * root.s))
                    font.family: Tokens.font.family.mono
                    font.weight: Font.DemiBold
                }
            }

            // Right Half: Top AM/PM Pill, Bottom-aligned Seconds + Minutes
            Item {
                anchors.left: spine.right
                anchors.leftMargin: Math.round(10 * root.s)
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom

                StyledRect {
                    anchors.top: parent.top
                    anchors.topMargin: Math.round(8 * root.s)
                    anchors.left: parent.left
                    implicitWidth: apTxt.implicitWidth + Math.round(14 * root.s)
                    implicitHeight: apTxt.implicitHeight + Math.round(6 * root.s)
                    radius: height / 2
                    border.width: 0
                    border.color: "transparent"
                    color: root.tertiaryContainerColor

                    StyledText {
                        id: apTxt
                        anchors.centerIn: parent
                        text: Time.amPmStr || Time.format("AP")
                        color: Colours.palette.m3onTertiaryContainer
                        textPixelSize: Math.max(7, Math.round(9.5 * root.s))
                        font.family: Tokens.font.family.sans
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8 * root.s
                    }
                }

                Column {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.round(4 * root.s)
                    anchors.left: parent.left
                    spacing: Math.round(2 * root.s)

                    StyledText {
                        text: String(Time.seconds).padStart(2, "0") + "S"
                        color: root.tertiaryColor
                        textPixelSize: Math.max(7, Math.round(9 * root.s))
                        font.family: Tokens.font.family.mono
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8 * root.s
                    }

                    StyledText {
                        text: Time.minuteStr
                        color: root.onSurfaceColor
                        textPixelSize: Math.max(18, Math.round(44 * root.s))
                        font.family: Tokens.font.family.clock
                        font.weight: Font.Black
                        font.letterSpacing: -1.5 * root.s
                    }
                }
            }
        }
    }
}
