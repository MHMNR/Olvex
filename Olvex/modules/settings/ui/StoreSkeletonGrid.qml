import QtQuick
import QtQuick.Layouts
import Olvex.Config
import "../../../components"
import qs.services

GridLayout {
    id: root

    property bool active: false
    property real containerWidth: 600
    property int minCardWidth: 210
    property int cardHeight: 236
    property int rowCount: 2

    readonly property int computedColumns: Math.max(1, Math.floor((containerWidth + columnSpacing) / (minCardWidth + columnSpacing)))
    readonly property real cardWidth: Math.max(100, Math.floor((containerWidth - columnSpacing * (computedColumns - 1)) / computedColumns))
    readonly property int itemCount: computedColumns * rowCount

    property real pulsePhase: 0.0

    visible: active
    Layout.fillWidth: true
    columnSpacing: Tokens.spacing.normal
    rowSpacing: Tokens.spacing.normal
    columns: computedColumns

    NumberAnimation on pulsePhase {
        from: 0.0
        to: 1.0
        duration: 1300
        loops: Animation.Infinite
        running: root.active && root.visible
    }

    Repeater {
        model: root.itemCount

        delegate: StyledRect {
            id: skeletonCard
            required property int index

            readonly property real wave: 0.5 + 0.5 * Math.sin((root.pulsePhase * Math.PI * 2) - (index * 0.55))
            readonly property real boneOpacity: 0.38 + (0.44 * wave)

            Layout.fillWidth: false
            Layout.preferredWidth: root.cardWidth
            Layout.minimumWidth: root.cardWidth
            Layout.maximumWidth: root.cardWidth
            Layout.preferredHeight: root.cardHeight
            implicitHeight: root.cardHeight

            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainer
            border.width: 0
            border.color: "transparent"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Tokens.padding.small
                spacing: Tokens.spacing.small

                // Preview image bone
                StyledRect {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Tokens.rounding.normal
                    color: Colours.palette.m3surfaceContainerHighest
                    opacity: skeletonCard.boneOpacity
                    border.width: 0
                    border.color: "transparent"
                }

                // Title bone
                StyledRect {
                    Layout.fillWidth: true
                    Layout.rightMargin: Math.round(root.cardWidth * 0.25)
                    Layout.preferredHeight: 14
                    radius: Tokens.rounding.full
                    color: Colours.palette.m3surfaceContainerHighest
                    opacity: skeletonCard.boneOpacity
                    border.width: 0
                    border.color: "transparent"
                }

                // Subtitle + action pill row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledRect {
                        Layout.fillWidth: true
                        Layout.rightMargin: Math.round(root.cardWidth * 0.2)
                        Layout.preferredHeight: 11
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surfaceContainerHigh
                        opacity: skeletonCard.boneOpacity
                        border.width: 0
                        border.color: "transparent"
                    }

                    StyledRect {
                        Layout.preferredWidth: 58
                        Layout.preferredHeight: 26
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surfaceContainerHighest
                        opacity: skeletonCard.boneOpacity
                        border.width: 0
                        border.color: "transparent"
                    }
                }
            }
        }
    }
}
