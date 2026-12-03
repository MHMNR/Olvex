
import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.components.controls as Controls
import qs.services

StyledRect {
    id: root

    property var bar: null
    property bool embedded: false
    readonly property bool isHorizontal: Boolean(bar && bar.isHorizontal)

    readonly property bool showBackground: (Config.bar ? Config.bar.clock.background : GlobalConfig.bar.clock.background) ?? false
    readonly property color accentColour: Colours.palette.m3primary
    readonly property color mutedColour: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant

    implicitWidth: embedded ? layout.implicitWidth : (isHorizontal ? (layout.implicitWidth + Tokens.padding.normal * 2) : Tokens.sizes.bar.innerWidth)
    implicitHeight: embedded ? layout.implicitHeight : (isHorizontal ? Tokens.sizes.bar.innerWidth : (layout.implicitHeight + Tokens.padding.normal * 2))

    color: (!embedded && showBackground) ? Colours.tileSurface : "transparent"
    radius: Tokens.rounding.full

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        visible: !root.embedded
        enabled: !root.embedded
        hoverEnabled: !root.embedded
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            const visibilities = Visibilities.getForActive();
            if (visibilities) {
                visibilities.dashboard = !visibilities.dashboard;
            }
        }
    }

    Loader {
        active: !root.embedded
        sourceComponent: Controls.Tooltip {
            target: hoverArea
            side: root.bar ? root.bar.tooltipSide : Controls.Tooltip.Right
            text: Time.format("dddd, MMMM d, yyyy")
        }
    }

    GridLayout {
        id: layout

        columns: root.isHorizontal ? -1 : 1
        rows: root.isHorizontal ? 1 : -1
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        rowSpacing: 0
        columnSpacing: 0

        anchors.centerIn: parent

        // Date
        StyledText {
            Layout.alignment: Qt.AlignCenter

            visible: Config.bar.clock.showDate

            horizontalAlignment: StyledText.AlignHCenter
            text: root.isHorizontal ? Time.format("ddd d") : Time.format("ddd\nd")
            textPointSize: Tokens.font.size.small
            font.family: Tokens.font.family.sans
            font.letterSpacing: 0.4
            color: root.mutedColour
        }

        // Simple divider
        Item {
            Layout.alignment: Qt.AlignCenter
            visible: Config.bar.clock.showDate
            Layout.preferredWidth: root.isHorizontal ? (Tokens.spacing.small + 3) : 24
            Layout.preferredHeight: root.isHorizontal ? 20 : Tokens.spacing.normal
            implicitWidth: Layout.preferredWidth
            implicitHeight: Layout.preferredHeight
            
            Rectangle {
                anchors.centerIn: parent
                width: root.isHorizontal ? 3 : 16
                height: root.isHorizontal ? 3 : 2
                radius: root.isHorizontal ? 1.5 : 1
                color: Qt.alpha(root.mutedColour, Colours.light ? 0.75 : 0.4)
            }
        }

        // Time
        StyledText {
            Layout.alignment: Qt.AlignCenter

            animate: true
            horizontalAlignment: StyledText.AlignHCenter
            text: root.isHorizontal
                ? Time.format(GlobalConfig.services.useTwelveHourClock ? "hh:mm A" : "hh:mm")
                : Time.format(GlobalConfig.services.useTwelveHourClock ? "hh\nmm\nA" : "hh\nmm")
            textPointSize: Tokens.font.size.normal
            font.family: Tokens.font.family.mono
            font.weight: Font.DemiBold
            color: Colours.palette.m3onSurface
        }
    }
}

