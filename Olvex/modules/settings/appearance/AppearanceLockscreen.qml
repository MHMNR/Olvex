

import ".."
import "../ui"
import "../components"
import "../../../components"
import "../../../components/controls"
import "../../../components/containers"
import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.services

ColumnLayout {
    id: root
    
    property Session session
    spacing: Tokens.spacing.large
    opacity: 0.0
    transform: Translate { y: 20; id: yTrans }

    readonly property var lockStyles: [
        { id: "card", label: qsTr("Card"), subtitle: qsTr("3-column Bento") },
        { id: "minimal", label: qsTr("Minimal"), subtitle: qsTr("Clean & centered") },
        { id: "command-bar", label: qsTr("Command Bar"), subtitle: qsTr("Spotlight input bar") },
        { id: "diagonal-cascade", label: qsTr("Diagonal Cascade"), subtitle: qsTr("4-corner cascade") },
        { id: "split-curtain", label: qsTr("Split Curtain"), subtitle: qsTr("70/30 side curtain") },
        { id: "unified-dock", label: qsTr("Unified Dock"), subtitle: qsTr("Bottom dock bar") }
    ]

    readonly property string currentLockStyle: GlobalConfig.lock.style || "card"
    property bool styleExpanded: false

    function labelForStyle(styleId) {
        const hit = lockStyles.find(s => s.id === styleId);
        return hit ? hit.label : lockStyles[0].label;
    }

    Component.onCompleted: {
        revealAnim.start();
    }

    ParallelAnimation {
        id: revealAnim
        NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: 400; easing.type: Easing.OutCubic }
        NumberAnimation { target: yTrans; property: "y"; to: 0; duration: 400; easing.type: Easing.OutCubic }
    }

    Section {
        Layout.fillWidth: true
        title: qsTr("Lock screen")
        description: qsTr("Layout of the lock screen")
        icon: "screen_lock_portrait"

        // Collapsible Lockscreen Layout Style Picker Card
        StyledRect {
            id: lockStyleCard
            Layout.fillWidth: true
            implicitWidth: parent ? parent.width : 0
            width: parent ? parent.width : implicitWidth

            property bool isFirstInGroup: false
            property bool isLastInGroup: false
            property bool isSingleInGroup: true

            readonly property real topR: (isSingleInGroup || isFirstInGroup) ? 16 : 4
            readonly property real bottomR: (isSingleInGroup || isLastInGroup) ? 16 : 4
            topLeftRadius: topR
            topRightRadius: topR
            bottomLeftRadius: bottomR
            bottomRightRadius: bottomR

            color: Colours.palette.m3surfaceContainerHigh
            border.width: 0
            border.color: "transparent"
            clip: true

            implicitHeight: Math.max(68, cardContentLayout.implicitHeight + 28)

            ColumnLayout {
                id: cardContentLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 14
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 0

                Item {
                    id: styleToggleRow
                    Layout.fillWidth: true
                    implicitHeight: Math.max(40, styleHeaderCol.implicitHeight)

                    StateLayer {
                        anchors.fill: parent
                        anchors.topMargin: -14
                        anchors.bottomMargin: -14
                        anchors.leftMargin: -20
                        anchors.rightMargin: -20
                        radius: 16
                        color: Colours.palette.m3onSurface
                        onClicked: root.styleExpanded = !root.styleExpanded
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: Tokens.spacing.normal

                        ColumnLayout {
                            id: styleHeaderCol
                            Layout.fillWidth: true
                            spacing: 4

                            StyledText {
                                text: qsTr("Style")
                                font.weight: Font.Medium
                                textPointSize: Tokens.font.size.normal
                                color: Colours.palette.m3onSurface
                            }

                            StyledText {
                                text: qsTr("Choose visual layout skeleton (%1 presets)").arg(root.lockStyles.length)
                                textPointSize: Tokens.font.size.small
                                color: Colours.light
                                    ? Qt.alpha(Colours.palette.m3onSurface, 0.76)
                                    : Colours.palette.m3onSurfaceVariant
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        StyledRect {
                            implicitWidth: activeStyleTxt.implicitWidth + 24
                            implicitHeight: 30
                            radius: height / 2
                            border.width: 0
                            border.color: "transparent"
                            color: Colours.palette.m3secondaryContainer

                            StyledText {
                                id: activeStyleTxt
                                anchors.centerIn: parent
                                text: root.labelForStyle(root.currentLockStyle)
                                textPointSize: Tokens.font.size.small
                                font.weight: Font.Medium
                                color: Colours.palette.m3onSecondaryContainer
                            }
                        }

                        StyledRect {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            Layout.alignment: Qt.AlignVCenter
                            radius: Tokens.rounding.full
                            color: Colours.palette.m3surfaceContainerHighest
                            border.width: 0

                            StateLayer {
                                radius: parent.radius
                                color: Colours.palette.m3onSurface
                                onClicked: root.styleExpanded = !root.styleExpanded
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "expand_more"
                                iconPointSize: 20
                                color: Colours.palette.m3onSurfaceVariant
                                rotation: root.styleExpanded ? 180 : 0
                                Behavior on rotation { Anim { type: Anim.DefaultSpatial } }
                            }
                        }
                    }
                }

                Item {
                    id: styleReveal
                    Layout.fillWidth: true
                    clip: true
                    implicitHeight: root.styleExpanded ? (styleGrid.implicitHeight + 16) : 0
                    opacity: root.styleExpanded ? 1.0 : 0.0
                    visible: implicitHeight > 0

                    Behavior on implicitHeight { Anim { type: Anim.Emphasized } }
                    Behavior on opacity { Anim { type: Anim.FastEffects } }

                    GridLayout {
                        id: styleGrid
                        y: 16
                        width: parent.width
                        columns: 3
                        columnSpacing: Tokens.spacing.normal
                        rowSpacing: Tokens.spacing.normal

                        readonly property real cardWidth: Math.max(140, Math.floor((lockStyleCard.width - 40 - columnSpacing * 2) / 3))
                        readonly property real thumbH: Math.round((cardWidth - 24) * 9 / 16)

                        Repeater {
                            model: root.lockStyles

                            StyledRect {
                                id: styleCard
                                required property var modelData
                                required property int index

                                readonly property bool isSelected: root.currentLockStyle === modelData.id
                                readonly property color hiCol: isSelected ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                                readonly property color blockCol: isSelected ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHigh
                                readonly property color softCol: Qt.alpha(hiCol, 0.28)

                                Layout.fillWidth: false
                                Layout.preferredWidth: styleGrid.cardWidth
                                Layout.maximumWidth: styleGrid.cardWidth
                                Layout.minimumWidth: styleGrid.cardWidth
                                Layout.preferredHeight: styleGrid.thumbH + 68
                                radius: 12
                                border.width: 0
                                border.color: "transparent"
                                color: isSelected
                                    ? Qt.alpha(Colours.palette.m3primary, 0.14)
                                    : (cardHover.hovered ? Colours.layer(Colours.palette.m3surfaceContainerHighest, 1) : Colours.palette.m3surfaceContainer)

                                Behavior on color { CAnim { duration: Tokens.anim.durations.small } }
                                HoverHandler { id: cardHover }

                                StateLayer {
                                    anchors.fill: parent
                                    radius: styleCard.radius
                                    color: styleCard.isSelected ? Colours.palette.m3primary : Colours.palette.m3onSurface
                                    onClicked: {
                                        GlobalConfig.lock.style = styleCard.modelData.id;
                                        GlobalConfig.save();
                                    }
                                }

                                CookieCheckBadge {
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.topMargin: 10
                                    anchors.rightMargin: 10
                                    z: 2
                                    opacity: styleCard.isSelected ? 1.0 : 0.0
                                    scale: styleCard.isSelected ? 1.0 : 0.6
                                    visible: opacity > 0.01
                                    badgeSize: 20
                                    iconSize: 12
                                    Behavior on opacity { Anim { type: Anim.FastEffects } }
                                    Behavior on scale { Anim { type: Anim.DefaultSpatial } }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: Tokens.spacing.small

                                    // Miniature 16:9 Screen Skeleton Preview (matches real lockscreen layouts)
                                    StyledRect {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: styleGrid.thumbH
                                        radius: 8
                                        border.width: 0
                                        border.color: "transparent"
                                        color: Colours.palette.m3surfaceContainerLowest
                                        clip: true

                                        // 1) CARD: 4 stacked left cards + center clock/bottom auth + 2 stacked right cards
                                        Item {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            visible: styleCard.modelData.id === "card"

                                            // Left column (4 cards: weather, fetch, media, power)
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

                                            // Center top clock
                                            Column {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.top: parent.top
                                                anchors.topMargin: 6
                                                spacing: 2
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 8; radius: 2.5; color: styleCard.hiCol }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 18; height: 3; radius: 1.5; color: styleCard.softCol }
                                            }

                                            // Center bottom user + password card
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

                                            // Right column (2 cards: tall resources + notifs)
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

                                        // 2) MINIMAL: Editorial Horizon — top-right status pill + clock & weather chip + greeting auth pill + bottom utility rail
                                        Item {
                                            anchors.fill: parent
                                            anchors.margins: 5
                                            visible: styleCard.modelData.id === "minimal"

                                            // Top-right quiet status pill
                                            Rectangle { anchors.right: parent.right; anchors.top: parent.top; width: 16; height: 5; radius: 2.5; color: styleCard.blockCol }

                                            // Upper-center clock + weather glance chip
                                            Column {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.top: parent.top
                                                anchors.topMargin: 7
                                                spacing: 2
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 8; radius: 2.5; color: styleCard.hiCol }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 18; height: 3; radius: 1.5; color: styleCard.softCol }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 24; height: 4.5; radius: 2.25; color: styleCard.blockCol }
                                            }

                                            // Lower-center sculpted avatar crest + greeting + wide pill input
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

                                            // Bottom-center cohesive utility rail (media + power)
                                            Row {
                                                id: bottomRailSkel
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.bottom: parent.bottom
                                                spacing: 3

                                                Rectangle { width: 22; height: 6; radius: 3; color: styleCard.blockCol }
                                                Rectangle { width: 16; height: 6; radius: 3; color: styleCard.blockCol }
                                            }
                                        }

                                        // 3) COMMAND BAR: Top-left clock + top-right status pill + center 3-row Spotlight palette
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

                                        // 4) DIAGONAL CASCADE: Top-left clock + weather + top-right media/notifs + bottom-left status/power + bottom-right 2-tier auth card
                                        Item {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            visible: styleCard.modelData.id === "diagonal-cascade"

                                            // Top-left clock + weather pill
                                            Column {
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                spacing: 2
                                                Rectangle { width: 24; height: 7; radius: 2; color: styleCard.hiCol }
                                                Rectangle { width: 16; height: 3; radius: 1.5; color: styleCard.softCol }
                                                Rectangle { width: 20; height: 4.5; radius: 2.25; color: styleCard.blockCol }
                                            }

                                            // Top-right media + notif pills
                                            Column {
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                spacing: 2.5
                                                Rectangle { anchors.right: parent.right; width: 30; height: 7; radius: 3.5; color: styleCard.blockCol }
                                                Rectangle { anchors.right: parent.right; width: 20; height: 5; radius: 2.5; color: styleCard.blockCol }
                                            }

                                            // Bottom-left status + power pills
                                            Column {
                                                anchors.left: parent.left
                                                anchors.bottom: parent.bottom
                                                spacing: 2.5
                                                Rectangle { width: 22; height: 5; radius: 2.5; color: styleCard.blockCol }
                                                Rectangle { width: 20; height: 6; radius: 3; color: styleCard.blockCol }
                                            }

                                            // Bottom-right 2-tier sculpted auth card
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

                                        // 5) SPLIT CURTAIN: Left 68% wallpaper/top-left clock + Right 32% edge-to-edge panel
                                        Item {
                                            anchors.fill: parent
                                            visible: styleCard.modelData.id === "split-curtain"

                                            // Top-left clock on open canvas
                                            Column {
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.margins: 7
                                                spacing: 2
                                                Rectangle { width: 24; height: 7; radius: 2; color: styleCard.hiCol }
                                                Rectangle { width: 16; height: 3; radius: 1.5; color: styleCard.softCol }
                                            }

                                            // Right full-height flush curtain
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

                                        // 6) UNIFIED DOCK: Top-center clock + Bottom-center single full dock pill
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

                                    // Title + Subtitle
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: styleCard.modelData.label
                                            textPointSize: Tokens.font.size.normal
                                            font.weight: Font.Medium
                                            color: styleCard.isSelected ? Colours.palette.m3primary : Colours.palette.m3onSurface
                                            elide: Text.ElideRight
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: styleCard.modelData.subtitle
                                            textPointSize: Tokens.font.size.small
                                            color: Colours.palette.m3onSurfaceVariant
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Section {
        Layout.fillWidth: true
        title: qsTr("Background")
        description: qsTr("How the wallpaper looks while locked")
        icon: "blur_on"

        SettingRow {
            title: qsTr("Blur wallpaper")
            description: qsTr("Apply a blur to the locked background")
            StyledSwitch {
                checked: GlobalConfig.lock.blurBackground
                onToggled: {
                    GlobalConfig.lock.blurBackground = checked;
                    GlobalConfig.save();
                }
            }
        }

        SettingRow {
            title: qsTr("Glass blur")
            description: qsTr("Frosted glass effect on lock cards and elements")
            StyledSwitch {
                checked: GlobalConfig.lock.cardBlur
                onToggled: {
                    GlobalConfig.lock.cardBlur = checked;
                    GlobalConfig.save();
                }
            }
        }

        SettingRow {
            title: qsTr("Blur radius")
            description: qsTr("Intensity and radius of the blur effect")
            StyledSlider {
                implicitWidth: 220
                from: 8
                to: 80
                stepSize: 2
                value: GlobalConfig.lock.blurRadius || 48
                defaultValue: 80
                showResetButton: true
                onMoved: {
                    GlobalConfig.lock.blurRadius = Math.round(value);
                    GlobalConfig.save();
                }
            }
        }
        
        SettingRow {
            title: qsTr("Dim wallpaper")
            description: qsTr("Darken the background for readability")
            StyledSwitch {
                checked: GlobalConfig.lock.dimWallpaper
                onToggled: {
                    GlobalConfig.lock.dimWallpaper = checked;
                    GlobalConfig.save();
                }
            }
        }
        
        SettingRow {
            title: qsTr("Background opacity")
            description: qsTr("Card and pill background opacity")
            divider: false
            StyledSlider {
                implicitWidth: 220
                from: 0.2
                to: 1.0
                stepSize: 0.01
                value: GlobalConfig.lock.minimalOpacity
                defaultValue: 1.0
                showResetButton: true
                onMoved: {
                    GlobalConfig.lock.minimalOpacity = value;
                    GlobalConfig.save();
                }
            }
        }
    }

    Section {
        Layout.fillWidth: true
        title: qsTr("Behavior")
        description: qsTr("When and how the screen locks")
        icon: "policy"

        SettingRow {
            title: qsTr("Lock on startup")
            description: qsTr("Require unlock right after logging in")
            StyledSwitch {
                checked: GlobalConfig.lock.showOnStartup
                onToggled: {
                    GlobalConfig.lock.showOnStartup = checked;
                    GlobalConfig.save();
                }
            }
        }
        
        SettingRow {
            title: qsTr("Hide notifications")
            description: qsTr("Don't reveal notification content while locked")
            divider: false
            StyledSwitch {
                checked: GlobalConfig.lock.hideNotifs
                onToggled: {
                    GlobalConfig.lock.hideNotifs = checked;
                    GlobalConfig.save();
                }
            }
        }
    }

    Section {
        Layout.fillWidth: true
        title: qsTr("Fingerprint")
        description: qsTr("Biometric unlock")
        icon: "fingerprint"

        SettingRow {
            title: qsTr("Enable fingerprint")
            description: qsTr("Allow unlocking with a fingerprint reader")
            divider: false
            StyledSwitch {
                checked: GlobalConfig.lock.enableFprint
                onToggled: {
                    GlobalConfig.lock.enableFprint = checked;
                    GlobalConfig.save();
                }
            }
        }
    }
}
