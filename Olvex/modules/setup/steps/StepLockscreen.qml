import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.components.controls
import qs.components.containers
import qs.services
import "../../settings/ui"
import ".."

// Step 6: Lock screen layout style (3x2 visual skeletons) + essential behavior toggles.
Item {
    id: root

    required property var wiz
    required property var backend

    readonly property var lockStyles: [
        { id: "card", label: qsTr("Card"), subtitle: qsTr("3-column Bento") },
        { id: "minimal", label: qsTr("Minimal"), subtitle: qsTr("Clean & centered") },
        { id: "command-bar", label: qsTr("Command Bar"), subtitle: qsTr("Spotlight input bar") },
        { id: "diagonal-cascade", label: qsTr("Diagonal Cascade"), subtitle: qsTr("4-corner cascade") },
        { id: "split-curtain", label: qsTr("Split Curtain"), subtitle: qsTr("70/30 side curtain") },
        { id: "unified-dock", label: qsTr("Unified Dock"), subtitle: qsTr("Bottom dock bar") }
    ]

    readonly property string currentLockStyle: (GlobalConfig.lock && GlobalConfig.lock.style)
        ? String(GlobalConfig.lock.style)
        : "card"

    VerticalFadeFlickable {
        id: flick
        anchors.fill: parent
        anchors.leftMargin: 28
        anchors.rightMargin: 28
        anchors.topMargin: 8
        anchors.bottomMargin: 12
        clip: true
        contentWidth: width
        contentHeight: contentCol.implicitHeight
        flickableDirection: Flickable.VerticalFlick

        ColumnLayout {
            id: contentCol
            width: flick.width
            spacing: 12

            StepHeader {
                order: 0
                title: qsTr("Lock screen")
                subtitle: qsTr("Pick a lock screen layout and configure quick unlock behavior.")
            }

            // 3x2 Visual Lockscreen Layout Skeleton Grid
            Stagger {
                order: 1
                Layout.fillWidth: true

                GridLayout {
                    id: styleGrid
                    Layout.fillWidth: true
                    columns: 3
                columnSpacing: 12
                rowSpacing: 10

                readonly property real cardW: Math.max(140, Math.floor((contentCol.width - 24) / 3))
                readonly property real thumbH: Math.round(Math.max(76, (cardW - 16) * 0.50))

                Repeater {
                    model: root.lockStyles

                    delegate: StyledRect {
                        id: styleCard
                        required property var modelData

                        readonly property bool isSelected: root.currentLockStyle === modelData.id
                        readonly property color hiCol: isSelected ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                        readonly property color blockCol: isSelected ? Qt.alpha(Colours.palette.m3primary, 0.24) : Colours.palette.m3surfaceContainerHigh
                        readonly property color softCol: isSelected ? Qt.alpha(Colours.palette.m3primary, 0.45) : Colours.palette.m3surfaceContainerHighest

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: cardInnerCol.implicitHeight + 16
                        implicitHeight: cardInnerCol.implicitHeight + 16
                        radius: 16
                        color: isSelected ? Qt.alpha(Colours.palette.m3primary, 0.24) : root.wiz.cardColor(2)
                        border.width: 0
                        border.color: "transparent"

                        Behavior on color { CAnim {} }

                        ColumnLayout {
                            id: cardInnerCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            spacing: 6

                            // Miniature 16:9 Screen Skeleton Preview (concentric: 16 - 8 = 8)
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: styleGrid.thumbH
                                radius: 8
                                border.width: 0
                                border.color: "transparent"
                                color: Colours.palette.m3surfaceContainerLowest
                                clip: true

                                // 1) CARD: 4 left cards + center clock/auth + 2 right cards
                                Item {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    visible: styleCard.modelData.id === "card"

                                    ColumnLayout {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: parent.width * 0.22
                                        spacing: 3
                                        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: styleCard.blockCol }
                                        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: styleCard.blockCol }
                                        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: styleCard.blockCol }
                                        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: styleCard.blockCol }
                                    }

                                    Column {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 6
                                        spacing: 2
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 8; radius: 2.5; color: styleCard.hiCol }
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 18; height: 3; radius: 1.5; color: styleCard.softCol }
                                    }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 2
                                        width: parent.width * 0.28
                                        height: 18
                                        radius: 4
                                        color: styleCard.blockCol

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 6
                                            spacing: 3
                                            Row {
                                                spacing: 3
                                                Rectangle { width: 5; height: 5; radius: 2.5; color: styleCard.hiCol }
                                                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 3; radius: 1.5; color: styleCard.hiCol }
                                            }
                                            Rectangle { width: parent.width; height: 5; radius: 2.5; color: styleCard.softCol }
                                        }
                                    }

                                    ColumnLayout {
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: parent.width * 0.22
                                        spacing: 3

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.preferredHeight: parent.height * 0.54
                                            radius: 3
                                            color: styleCard.blockCol
                                            Rectangle {
                                                anchors.centerIn: parent
                                                anchors.verticalCenterOffset: -3
                                                width: 12
                                                height: 12
                                                radius: 6
                                                color: styleCard.softCol

                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: 7
                                                    height: 7
                                                    radius: 3.5
                                                    color: styleCard.blockCol
                                                }
                                            }
                                        }
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.preferredHeight: parent.height * 0.44
                                            radius: 3
                                            color: styleCard.blockCol
                                        }
                                    }
                                }

                                // 2) MINIMAL: Top-right status + centered clock + avatar/password + bottom rail
                                Item {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    visible: styleCard.modelData.id === "minimal"

                                    Rectangle { anchors.right: parent.right; anchors.top: parent.top; width: 16; height: 5; radius: 2.5; color: styleCard.blockCol }

                                    Column {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 6
                                        spacing: 2
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 8; radius: 2.5; color: styleCard.hiCol }
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 18; height: 3; radius: 1.5; color: styleCard.softCol }
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 24; height: 4.5; radius: 2.25; color: styleCard.blockCol }
                                    }

                                    Column {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: bottomRailSkel.top
                                        anchors.bottomMargin: 4
                                        spacing: 2

                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 9
                                            height: 9
                                            radius: 4.5
                                            color: styleCard.hiCol
                                        }
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 24
                                            height: 3
                                            radius: 1.5
                                            color: styleCard.softCol
                                        }
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: parent.parent.width * 0.38
                                            height: 8
                                            radius: 4
                                            color: styleCard.blockCol
                                        }
                                    }

                                    Row {
                                        id: bottomRailSkel
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        spacing: 3

                                        Rectangle { width: 22; height: 6; radius: 3; color: styleCard.blockCol }
                                        Rectangle { width: 16; height: 6; radius: 3; color: styleCard.blockCol }
                                    }
                                }

                                // 3) COMMAND BAR: Top-left clock + top-right status + center Spotlight bar
                                Item {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    visible: styleCard.modelData.id === "command-bar"

                                    Column {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        spacing: 2
                                        Rectangle { width: 24; height: 7; radius: 2; color: styleCard.hiCol }
                                        Rectangle { width: 16; height: 3; radius: 1.5; color: styleCard.softCol }
                                    }

                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        width: 18
                                        height: 5
                                        radius: 2.5
                                        color: styleCard.blockCol
                                    }

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: parent.width * 0.56
                                        height: 30
                                        radius: 7
                                        color: styleCard.blockCol

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            spacing: 3

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 3
                                                Rectangle { width: 5; height: 5; radius: 2.5; color: styleCard.hiCol }
                                                Rectangle { width: 16; height: 3; radius: 1.5; color: styleCard.hiCol }
                                                Item { Layout.fillWidth: true }
                                                Rectangle { width: 14; height: 4; radius: 2; color: styleCard.softCol }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 3
                                                Rectangle { width: 6; height: 6; radius: 3; color: styleCard.hiCol }
                                                Rectangle { Layout.fillWidth: true; height: 6; radius: 2.5; color: styleCard.softCol }
                                                Rectangle { width: 14; height: 6; radius: 2.5; color: styleCard.hiCol }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 3
                                                Rectangle { width: 16; height: 5; radius: 2; color: styleCard.softCol }
                                                Rectangle { Layout.fillWidth: true; height: 5; radius: 2.5; color: styleCard.hiCol }
                                                Rectangle { width: 7; height: 5; radius: 2; color: styleCard.softCol }
                                            }
                                        }
                                    }
                                }

                                // 4) DIAGONAL CASCADE: 4-corner layout
                                Item {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    visible: styleCard.modelData.id === "diagonal-cascade"

                                    Column {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        spacing: 2
                                        Rectangle { width: 24; height: 7; radius: 2; color: styleCard.hiCol }
                                        Rectangle { width: 16; height: 3; radius: 1.5; color: styleCard.softCol }
                                        Rectangle { width: 20; height: 4.5; radius: 2.25; color: styleCard.blockCol }
                                    }

                                    Column {
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        spacing: 2.5
                                        Rectangle { anchors.right: parent.right; width: 30; height: 7; radius: 3.5; color: styleCard.blockCol }
                                        Rectangle { anchors.right: parent.right; width: 20; height: 5; radius: 2.5; color: styleCard.blockCol }
                                    }

                                    Column {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        spacing: 2.5
                                        Rectangle { width: 22; height: 5; radius: 2.5; color: styleCard.blockCol }
                                        Rectangle { width: 20; height: 6; radius: 3; color: styleCard.blockCol }
                                    }

                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        width: parent.width * 0.36
                                        height: 20
                                        radius: 5
                                        color: styleCard.blockCol

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            spacing: 2.5

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 3
                                                Rectangle { width: 6; height: 6; radius: 3; color: styleCard.hiCol }
                                                Rectangle { Layout.fillWidth: true; height: 3; radius: 1.5; color: styleCard.softCol }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                height: 5.5
                                                radius: 2
                                                color: styleCard.softCol
                                            }
                                        }
                                    }
                                }

                                // 5) SPLIT CURTAIN: Left canvas + Right 32% curtain
                                Item {
                                    anchors.fill: parent
                                    visible: styleCard.modelData.id === "split-curtain"

                                    Column {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.margins: 7
                                        spacing: 2
                                        Rectangle { width: 24; height: 7; radius: 2; color: styleCard.hiCol }
                                        Rectangle { width: 16; height: 3; radius: 1.5; color: styleCard.softCol }
                                    }

                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: parent.width * 0.32
                                        topRightRadius: 8
                                        bottomRightRadius: 8
                                        color: styleCard.blockCol

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 5
                                            spacing: 4

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Rectangle { width: 10; height: 3; radius: 1.5; color: styleCard.softCol }
                                                Item { Layout.fillWidth: true }
                                                Rectangle { width: 10; height: 3; radius: 1.5; color: styleCard.softCol }
                                            }

                                            Item { Layout.fillHeight: true }

                                            Rectangle { Layout.alignment: Qt.AlignHCenter; width: 11; height: 11; radius: 5.5; color: styleCard.hiCol }
                                            Rectangle { Layout.fillWidth: true; height: 6; radius: 3; color: styleCard.softCol }

                                            Item { Layout.fillHeight: true }

                                            Rectangle { Layout.fillWidth: true; height: 12; radius: 3; color: Qt.alpha(Colours.palette.m3surfaceContainerLowest, 0.5) }
                                            Rectangle { Layout.fillWidth: true; height: 6; radius: 2.5; color: Qt.alpha(Colours.palette.m3surfaceContainerLowest, 0.5) }
                                        }
                                    }
                                }

                                // 6) UNIFIED DOCK: Top-center clock + bottom full dock bar
                                Item {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    visible: styleCard.modelData.id === "unified-dock"

                                    Column {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 6
                                        spacing: 2
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 8; radius: 2.5; color: styleCard.hiCol }
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 18; height: 3; radius: 1.5; color: styleCard.softCol }
                                    }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 2
                                        width: parent.width * 0.56
                                        height: 11
                                        radius: 5.5
                                        color: styleCard.blockCol

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 3
                                            anchors.rightMargin: 4
                                            spacing: 3
                                            Rectangle { width: 6; height: 6; radius: 3; color: styleCard.hiCol }
                                            Rectangle { Layout.fillWidth: true; height: 4; radius: 2; color: styleCard.softCol }
                                            Rectangle { width: 5; height: 5; radius: 2.5; color: styleCard.hiCol }
                                            Rectangle { width: 14; height: 3.5; radius: 1.75; color: styleCard.softCol }
                                        }
                                    }
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: styleCard.modelData.label
                                elide: Text.ElideRight
                                font.weight: Font.Medium
                                textPointSize: Tokens.font.size.small
                                color: styleCard.isSelected ? Colours.palette.m3primary : Colours.palette.m3onSurface
                            }
                        }

                        CookieCheckBadge {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 8
                            anchors.rightMargin: 8
                            visible: styleCard.isSelected
                            badgeSize: 20
                            iconSize: 12
                        }

                        StateLayer {
                            radius: styleCard.radius
                            color: styleCard.isSelected ? Colours.palette.m3primary : Colours.palette.m3onSurface
                            onClicked: {
                                if (GlobalConfig.lock) {
                                    GlobalConfig.lock.style = styleCard.modelData.id;
                                    GlobalConfig.save();
                                }
                            }
                        }
                    }
                }
            }
            }

            // Lockscreen Behavior
            Stagger {
                order: 2
                Layout.fillWidth: true

                Section {
                    Layout.fillWidth: true
                title: qsTr("Lock screen behavior")
                description: qsTr("Startup lock and biometric unlock options")
                icon: "lock"

                SettingRow {
                    title: qsTr("Lock on startup")
                    description: qsTr("Show the lock screen immediately when the shell launches")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)

                    StyledSwitch {
                        checked: GlobalConfig.lock ? GlobalConfig.lock.showOnStartup : false
                        onToggled: {
                            if (GlobalConfig.lock) {
                                GlobalConfig.lock.showOnStartup = checked;
                                GlobalConfig.save();
                            }
                        }
                    }
                }

                SettingRow {
                    title: qsTr("Fingerprint unlock")
                    description: qsTr("Allow unlocking using fprintd fingerprint scanner")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)
                    divider: false

                    StyledSwitch {
                        checked: GlobalConfig.lock ? GlobalConfig.lock.enableFprint : true
                        onToggled: {
                            if (GlobalConfig.lock) {
                                GlobalConfig.lock.enableFprint = checked;
                                GlobalConfig.save();
                            }
                        }
                    }
                }
            }
            }
        }
    }
}
