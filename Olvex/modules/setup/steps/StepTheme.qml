import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.components.controls
import qs.components.containers
import qs.services
import "../../settings/ui"
import ".."

// Step 2: theme mode + wallpaper + palette preview (local mock palette).
Item {
    id: root

    required property var wiz
    required property var backend

    readonly property var currentWallpaper: (wiz.wallpaperIdx >= 0 && wiz.wallpaperIdx < wiz.wallpapers.length) ? wiz.wallpapers[wiz.wallpaperIdx] : null
    readonly property var currentPalette: [
        { label: qsTr("Primary"), color: Colours.palette.m3primary },
        { label: qsTr("Secondary"), color: Colours.palette.m3secondary },
        { label: qsTr("Tertiary"), color: Colours.palette.m3tertiary },
        { label: qsTr("Surface"), color: Colours.palette.m3surface }
    ]

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 28
        anchors.rightMargin: 28
        anchors.topMargin: 8
        anchors.bottomMargin: 12
        spacing: 11

        StepHeader {
            order: 0
            title: qsTr("Choose your look")
            subtitle: qsTr("Pick a theme mode and a wallpaper. Olvex builds the colors from it.")
        }

        Stagger {
            order: 1
            Layout.fillWidth: true

            Segmented {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                model: root.wiz.themeModeNames.map(n => ({ label: n }))
                currentIndex: root.wiz.themeMode
                onSelected: index => {
                    root.wiz.themeMode = index;
                    root.backend.applyThemeMode(root.wiz.themeModeIds[index]);
                }
            }
        }

        Stagger {
            order: 2
            Layout.fillWidth: true

            SettingRow {
                Layout.fillWidth: true
                implicitHeight: 66
                title: qsTr("Transparency")
                description: qsTr("See-through panels and dialogs with background blur")
                isSingleInGroup: true
                clickable: true
                customCardColor: root.wiz.cardColor(2)
                customCardHoverColor: root.wiz.cardHoverColor(3)
                onClicked: swTransparency.toggle()

                StyledSwitch {
                    id: swTransparency
                    checked: root.wiz.transparency
                    onToggled: {
                        root.wiz.transparency = checked;
                        root.backend.applyTransparency(checked);
                    }
                }
            }
        }

        Stagger {
            order: 3
            Layout.fillWidth: true
            Layout.fillHeight: true

            GridView {
                id: wallGrid
                visible: root.wiz.wallpapers.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 310
                Layout.maximumHeight: 310
                implicitWidth: 844
                implicitHeight: 310
                cellWidth: Math.max(200, Math.floor(width / 3))
                cellHeight: Math.round(Math.max(120, (cellWidth - 10) * 9 / 16)) + 8
                clip: true
                cacheBuffer: cellHeight
                boundsBehavior: Flickable.DragAndOvershootBounds
                flickDeceleration: 2200
                maximumFlickVelocity: 3200
                model: root.wiz.wallpapers

                StyledScrollBar.vertical: StyledScrollBar {
                    flickable: wallGrid
                }

                delegate: Item {
                    id: cellItem

                    required property var modelData
                    required property int index
                    readonly property bool selected: root.wiz.wallpaperApplied && root.wiz.wallpaperIdx === index

                    width: wallGrid.cellWidth
                    height: wallGrid.cellHeight

                    StyledClippingRect {
                        id: tile

                        anchors.fill: parent
                        anchors.leftMargin: (cellItem.index % 3 === 0) ? 0 : 5
                        anchors.rightMargin: (cellItem.index % 3 === 2) ? 0 : 5
                        anchors.topMargin: 0
                        anchors.bottomMargin: 8
                        radius: 16
                        border.width: cellItem.selected ? 2.5 : (tileMouse.containsMouse ? 1.5 : 0)
                        border.color: cellItem.selected ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3primary, 0.5)
                        color: "transparent"

                        Behavior on border.color { CAnim {} }

                        Image {
                            anchors.fill: parent
                            source: {
                                const p = cellItem.modelData.path;
                                if (!p) return "";
                                return p.startsWith("file:") ? p : ("file://" + p);
                            }
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                            antialiasing: true
                            mipmap: true
                            sourceSize.width: 480
                            sourceSize.height: 300
                        }

                        // Gradient scrim for consistent white text legibility
                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.42; color: "transparent" }
                                GradientStop { position: 1.0; color: Qt.alpha("black", 0.72) }
                            }
                        }

                        StyledText {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 10
                            text: cellItem.modelData.name
                            font.weight: Font.DemiBold
                            textPointSize: Tokens.font.size.smaller
                            color: "white"
                            elide: Text.ElideRight
                        }

                        CookieCheckBadge {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 8
                            badgeSize: 24
                            iconSize: 15
                            opacity: cellItem.selected ? 1.0 : 0.0
                            scale: cellItem.selected ? 1.0 : 0.75

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 160
                                }
                            }

                            Behavior on scale {
                                Anim {
                                    type: Anim.FastSpatial
                                }
                            }
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            onClicked: {
                                if (root.wiz.wallpaperIdx !== cellItem.index || !root.wiz.wallpaperApplied) {
                                    root.wiz.wallpaperIdx = cellItem.index;
                                    root.wiz.wallpaperApplied = true;
                                    SetupFactory.wallpaperRevealed = true;
                                    root.backend.applyWallpaper(cellItem.modelData.path);
                                }
                            }
                        }
                    }
                }
            }

            StyledRect {
                visible: root.wiz.wallpapers.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 310
                Layout.maximumHeight: 310
                radius: 16
                color: root.wiz.cardColor(2)
                border.width: 0
                border.color: "transparent"

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    MaterialIcon {
                        text: "wallpaper"
                        iconPointSize: 32
                        color: Colours.palette.m3onSurfaceVariant
                        Layout.alignment: Qt.AlignHCenter
                    }

                    StyledText {
                        text: qsTr("No wallpapers found")
                        font.weight: Font.DemiBold
                        textPointSize: Tokens.font.size.normal
                        color: Colours.palette.m3onSurface
                        Layout.alignment: Qt.AlignHCenter
                    }

                    StyledText {
                        text: qsTr("Install wallpapers from the Store or add images manually to your wallpaper folder after setup completes.")
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        Layout.maximumWidth: 380
                        textPointSize: Tokens.font.size.small
                        color: Colours.palette.m3onSurfaceVariant
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }

        Stagger {
            order: 4
            visible: root.wiz.wallpapers.length > 0
            Layout.fillWidth: true

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                StyledText {
                    text: qsTr("Generated palette")
                    textPointSize: Tokens.font.size.smaller
                    font.weight: Font.Medium
                    color: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.82) : Colours.palette.m3onSurfaceVariant
                }

                Repeater {
                    model: root.currentPalette

                    delegate: RowLayout {
                        required property var modelData

                        spacing: 6

                        Rectangle {
                            implicitWidth: 22
                            implicitHeight: 22
                            radius: 11
                            color: modelData.color
                            border.width: 0
                            border.color: "transparent"

                            Behavior on color {
                                ColorAnimation {
                                    duration: 400
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        StyledText {
                            text: modelData.label
                            textPointSize: Tokens.font.size.smaller
                            color: Colours.palette.m3onSurface
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                }
            }
        }
    }
}

