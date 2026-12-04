
import QtQuick
import Olvex.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property var content
    required property DrawerVisibilities visibilities
    required property var panels
    required property real maxHeight
    property real maxWidth: 590
    required property int padding
    required property int rounding

    readonly property int appsPaneHeight: appList.appsPaneHeight
    readonly property var currentList: appList

    function suspendLists() {
        if (appList.suspend)
            appList.suspend();
    }

    function resumeLists() {
        if (appList.resume)
            appList.resume();
    }

    Connections {
        target: visibilities
        function onLauncherChanged() {
            if (visibilities.launcher)
                resumeLists();
        }
    }

    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom

    implicitWidth: appList.implicitWidth ?? 590
    implicitHeight: appsPaneHeight

    width: implicitWidth
    height: implicitHeight

    clip: true

    AppList {
        id: appList

        anchors.fill: parent
        visibilities: root.visibilities
        panels: root.panels
        maxHeight: root.maxHeight
        maxWidth: root.maxWidth
    }

    Item {
        id: empty

        visible: root.currentList ? root.currentList.count === 0 : false
        opacity: visible ? 1 : 0

        implicitWidth: row.implicitWidth + Tokens.padding.large * 2
        implicitHeight: row.implicitHeight + Tokens.padding.large * 2

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter

        Row {
            id: row

            spacing: Tokens.spacing.normal
            anchors.centerIn: parent

            MaterialIcon {
                text: "manage_search"
                color: Colours.palette.m3onSurfaceVariant
                iconPointSize: Tokens.font.size.extraLarge

                anchors.verticalCenter: parent.verticalCenter
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter

                StyledText {
                    text: qsTr("No results")
                    color: Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.larger
                    font.weight: Font.DemiBold
                }

                StyledText {
                    text: qsTr("Try searching for something else")
                    color: Colours.palette.m3onSurfaceVariant
                    textPointSize: Tokens.font.size.normal
                }
            }
        }
    }
}