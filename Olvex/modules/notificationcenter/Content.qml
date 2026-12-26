import QtQuick
import Olvex.Config
import qs.components
import qs.services

Item {
    id: root

    required property Props props
    required property DrawerVisibilities visibilities
    property bool isMorphActive: false
    readonly property real naturalContentHeight: Math.max(200, notifDock.implicitHeight + Tokens.padding.large * 2 + Tokens.padding.small)

    StyledRect {
        anchors.fill: parent
        radius: (typeof Config !== "undefined" && Config && Config.border) ? Config.border.drawerRounding : Tokens.rounding.normal
        color: ((Config.border ? Config.border.floating : true) || root.isMorphActive)
            ? Qt.alpha(Colours.shellTint, Colours.darkBaseAlpha)
            : "transparent"
        clip: true
        border.width: 0
        border.color: "transparent"

        NotifDock {
            id: notifDock
            props: root.props
            visibilities: root.visibilities
            anchors.fill: parent
            anchors.margins: Tokens.padding.large
        }
    }
}
