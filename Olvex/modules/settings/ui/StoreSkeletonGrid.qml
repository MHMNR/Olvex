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
    property string variant: "pack" // "pack" | "wallpaper"
    readonly property int thumbHeight: variant === "wallpaper" ? 130 : 112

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
                anchors.margins: Tokens.padding.normal
                spacing: Tokens.spacing.small

                // Preview thumbnail bone + corner badge pills
                StyledRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.thumbHeight
                    Layout.fillHeight: true
                    radius: Tokens.rounding.normal
                    color: Colours.palette.m3surfaceContainerHighest
                    opacity: skeletonCard.boneOpacity
                    border.width: 0
                    border.color: "transparent"

                    StyledRect {
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        width: root.variant === "wallpaper" ? 68 : 48
                        height: 20
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surfaceContainer
                        opacity: 0.72
                        border.width: 0
                        border.color: "transparent"
                    }

                    StyledRect {
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        width: root.variant === "wallpaper" ? 56 : 52
                        height: 20
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surfaceContainer
                        opacity: 0.72
                        border.width: 0
                        border.color: "transparent"
                    }
                }

                // Pack metadata (Title + "by author")
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    visible: root.variant !== "wallpaper"

                    StyledRect {
                        Layout.fillWidth: true
                        Layout.rightMargin: Math.round(root.cardWidth * 0.28)
                        Layout.preferredHeight: 14
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surfaceContainerHighest
                        opacity: skeletonCard.boneOpacity
                        border.width: 0
                        border.color: "transparent"
                    }

                    StyledRect {
                        Layout.fillWidth: true
                        Layout.rightMargin: Math.round(root.cardWidth * 0.48)
                        Layout.preferredHeight: 11
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surfaceContainerHigh
                        opacity: skeletonCard.boneOpacity
                        border.width: 0
                        border.color: "transparent"
                    }
                }

                // Wallpaper metadata ("Category · id" + likes count)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small
                    visible: root.variant === "wallpaper"

                    StyledRect {
                        Layout.fillWidth: true
                        Layout.rightMargin: Math.round(root.cardWidth * 0.22)
                        Layout.preferredHeight: 13
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surfaceContainerHighest
                        opacity: skeletonCard.boneOpacity
                        border.width: 0
                        border.color: "transparent"
                    }

                    StyledRect {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 13
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surfaceContainerHigh
                        opacity: skeletonCard.boneOpacity
                        border.width: 0
                        border.color: "transparent"
                    }
                }

                // Full-width bottom CTA button bone
                StyledRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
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
