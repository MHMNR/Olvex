import "cards"
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Olvex.Config
import qs.components
import qs.modules.bar.popouts as BarPopouts
import qs.modules.notificationcenter as Sidebar
import qs.services

Item {
    id: root

    required property var props
    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts
    required property matrix4x4 deformMatrix

    readonly property Sidebar.Props sidebarProps: Sidebar.Props {}

    implicitWidth: Tokens.sizes.qspanel.width
    implicitHeight: (qsCard.editMode ? 0 : (110 + Tokens.spacing.normal)) + qsCard.implicitHeight

    readonly property bool needsKeyboard: expansionOverlay.needsKeyboard

    Item {
        id: contentContainer
        anchors.fill: parent

        Item {
            id: layout

            anchors.fill: parent
            readonly property bool togglesOnTop: Boolean(Config.qspanel && Config.qspanel.togglesPosition === "top")
            readonly property real gap: qsCard.editMode ? 0 : Tokens.spacing.normal

            // Notification tile grows/shrinks to fill free space above/below Expressive QS Card
            StyledRect {
                id: notifWrapper

                x: 0
                y: layout.togglesOnTop ? (qsCard.height + layout.gap) : 0
                width: layout.width
                height: qsCard.editMode ? 0 : Math.max(110, layout.height - qsCard.height - layout.gap)
                opacity: qsCard.editMode ? 0 : 1
                visible: opacity > 0.01 && height > 1
                clip: true

                Behavior on opacity {
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }

                color: Colours.tileSurface
                radius: (typeof Config !== "undefined" && Config && Config.border) ? Config.border.drawerRounding : Tokens.rounding.normal

                border.width: 0
                border.color: "transparent"

                Sidebar.NotifDock {
                    id: notifDock

                    props: root.sidebarProps
                    visibilities: root.visibilities

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.large
                }
            }

            ExpressiveQsCard {
                id: qsCard
                x: 0
                y: Math.max(0, layout.togglesOnTop ? 0 : (layout.height - height))
                width: layout.width
                height: Math.min(layout.height, implicitHeight)
                props: root.props
                visibilities: root.visibilities
                popouts: root.popouts
                contentRoot: root
                expansionMorphProgress: expansionOverlay.morphProgress
                activeDialogTileId: expansionOverlay.activeDialogTileId
                expansionTileHidden: expansionOverlay.isTileHidden
            }
        }
    }

    // M3 Container Transform Scrim: dims entire QS panel background (cards + gaps) behind expanded sheet
    Rectangle {
        id: expansionScrim
        anchors.fill: parent
        anchors.margins: -Tokens.padding.large
        radius: (typeof Config !== "undefined" && Config && Config.border) ? Config.border.drawerRounding : Tokens.rounding.normal
        color: Colours.palette.m3scrim
        opacity: 0.45 * Math.max(0.0, Math.min(1.0, expansionOverlay.morphProgress))
        visible: opacity > 0.001
        z: 50
    }

    ExpansionOverlay {
        id: expansionOverlay
        anchors.fill: parent
        props: root.props
        visibilities: root.visibilities
        z: 60
    }

    RecordingDeleteModal {
        props: root.props
        deformMatrix: root.deformMatrix
    }
}
