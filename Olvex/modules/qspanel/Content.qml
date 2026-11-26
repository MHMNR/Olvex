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

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    readonly property bool needsKeyboard: expansionOverlay.needsKeyboard

    Item {
        id: contentContainer
        anchors.fill: parent

        ColumnLayout {
            id: layout

            anchors.fill: parent
            spacing: Tokens.spacing.normal

            // Notification tile grows to fill free space above Expressive QS Card
            StyledRect {
                id: notifWrapper

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: qsCard.editMode ? 48 : 110
                visible: true
                clip: true

                Behavior on Layout.minimumHeight {
                    Anim { type: Anim.DefaultSpatial }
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
                Layout.fillWidth: true
                Layout.fillHeight: false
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
