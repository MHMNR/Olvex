import Olvex.Config
import Olvex.Services
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    property bool isSplit: false
    property string activeLayoutName: "Default"
    property real oskScale: 1
    property bool canSplit: true
    property bool exclusiveZone: false
    property real maxImplicitHeight: Math.round(headerRow.implicitHeight + scrollContent.implicitHeight + 64) // 24 * 2 margins + 16 spacing

    signal close()

    implicitWidth: 340
    implicitHeight: maxImplicitHeight

    ColumnLayout {
        id: mainLayout

        anchors.fill: parent
        anchors.margins: 24
        spacing: 16

        // Header
        RowLayout {
            id: headerRow

            Layout.fillWidth: true
            spacing: 12

            MaterialIcon {
                text: "settings"
                color: Colours.palette.m3primary
                font.pixelSize: 24
            }

            StyledText {
                renderType: Text.QtRendering
                text: "Keyboard Settings"
                color: Colours.palette.m3onSurface
                font.pixelSize: 18
                font.weight: Font.Bold
                Layout.fillWidth: true
            }

            OskControlButton {
                icon: "close"
                onClicked: root.close()
            }

        }

        // Settings List (Scrollable)
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true

            ColumnLayout {
                id: scrollContent

                width: parent.width
                spacing: 12

                // Card 1: Keyboard Layout
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(layoutCol.implicitHeight + 28)
                    radius: 16
                    color: Colours.light ? Colours.tileFill : Colours.tPalette.m3surfaceContainer
                    border.width: 0
                    border.color: "transparent"

                    ColumnLayout {
                        id: layoutCol

                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        StyledText {
                            renderType: Text.QtRendering
                            text: "Keyboard Layout"
                            color: Colours.palette.m3onSurface
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }

                        StyledRect {
                            id: layoutSelector

                            Layout.fillWidth: true
                            implicitHeight: 42
                            radius: 21
                            color: Qt.alpha(Colours.palette.m3onSurface, 0.1)

                            StyledRect {
                                id: layoutIndicator

                                readonly property var options: ["Default", "Phone", "Traditional"]
                                readonly property int index: options.indexOf(root.activeLayoutName)

                                x: Math.round(4 + index * (layoutSelector.width - 8) / options.length)
                                y: 4
                                width: Math.round((layoutSelector.width - 8) / options.length)
                                height: 34
                                radius: 17
                                color: Colours.palette.m3primary

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 250
                                        easing.type: Easing.OutQuint
                                    }

                                }

                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 4
                                spacing: 0

                                Repeater {
                                    model: ["Default", "Phone", "Traditional"]

                                    delegate: Item {
                                        required property string modelData

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        StyledText {
                                            renderType: Text.QtRendering
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: modelData === root.activeLayoutName ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                                            font.pixelSize: 13
                                            font.weight: modelData === root.activeLayoutName ? Font.Bold : Font.Medium

                                            Behavior on color {
                                                ColorAnimation {
                                                    duration: 150
                                                }

                                            }

                                        }

                                        StateLayer {
                                            anchors.fill: parent
                                            radius: 14
                                            onClicked: root.activeLayoutName = modelData
                                        }

                                    }

                                }

                            }

                        }

                    }

                }

                // Card 2: Split Layout Toggle
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(toggleRow.implicitHeight + 28)
                    radius: 16
                    color: Colours.light ? Colours.tileFill : Colours.tPalette.m3surfaceContainer
                    border.width: 0
                    border.color: "transparent"

                    RowLayout {
                        id: toggleRow

                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12
                        opacity: root.canSplit ? 1 : 0.5

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true

                            StyledText {
                                renderType: Text.QtRendering
                                text: "Split Layout"
                                color: Colours.palette.m3onSurface
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            StyledText {
                                renderType: Text.QtRendering
                                text: root.canSplit ? "Ergonomic thumb typing" : "Not available"
                                color: Colours.palette.m3onSurfaceVariant
                                font.pixelSize: 11
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                        }

                        StyledSwitch {
                            checked: root.isSplit
                            enabled: root.canSplit
                            onClicked: root.isSplit = !root.isSplit
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        }

                    }

                }

                // Card 3: Auto-capitalization Toggle
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(autoCapRow.implicitHeight + 28)
                    radius: 16
                    color: Colours.light ? Colours.tileFill : Colours.tPalette.m3surfaceContainer
                    border.width: 0
                    border.color: "transparent"

                    RowLayout {
                        id: autoCapRow

                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true

                            StyledText {
                                renderType: Text.QtRendering
                                text: "Auto-capitalization"
                                color: Colours.palette.m3onSurface
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            StyledText {
                                renderType: Text.QtRendering
                                text: "Automatically capitalize first letter"
                                color: Colours.palette.m3onSurfaceVariant
                                font.pixelSize: 11
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                        }

                        StyledSwitch {
                            checked: Ydotool.autoCapitalizeEnabled
                            onClicked: Ydotool.autoCapitalizeEnabled = !Ydotool.autoCapitalizeEnabled
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        }

                    }

                }

                // Card 4: Exclusive Zone (Docked Mode) Toggle
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(exclusiveZoneRow.implicitHeight + 28)
                    radius: 16
                    color: Colours.light ? Colours.tileFill : Colours.tPalette.m3surfaceContainer
                    border.width: 0
                    border.color: "transparent"

                    RowLayout {
                        id: exclusiveZoneRow

                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true

                            StyledText {
                                renderType: Text.QtRendering
                                text: "Exclusive Zone"
                                color: Colours.palette.m3onSurface
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            StyledText {
                                renderType: Text.QtRendering
                                text: "Reserve screen space in docked mode"
                                color: Colours.palette.m3onSurfaceVariant
                                font.pixelSize: 11
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                        }

                        StyledSwitch {
                            checked: root.exclusiveZone
                            onClicked: root.exclusiveZone = !root.exclusiveZone
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        }

                    }

                }

                // Card 5: Keyboard Scale Slider
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(scaleRow.implicitHeight + 28)
                    radius: 16
                    color: Colours.light ? Colours.tileFill : Colours.tPalette.m3surfaceContainer
                    border.width: 0
                    border.color: "transparent"

                    ColumnLayout {
                        id: scaleRow

                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                spacing: 2
                                Layout.fillWidth: true

                                StyledText {
                                    renderType: Text.QtRendering
                                    text: "Keyboard Scale"
                                    color: Colours.palette.m3onSurface
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }

                                StyledText {
                                    renderType: Text.QtRendering
                                    text: "Adjust the size of the keyboard"
                                    color: Colours.palette.m3onSurfaceVariant
                                    font.pixelSize: 11
                                }

                            }

                            // Header-row metadata group: reset button + single tabular mono readout
                            RowLayout {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                spacing: 8

                                readonly property bool atDefault: Math.abs(scaleSlider.value - 1.0) <= 0.005

                                StyledRect {
                                    implicitWidth: 26
                                    implicitHeight: 26
                                    radius: 13
                                    border.width: 0
                                    border.color: "transparent"
                                    color: parent.atDefault
                                        ? "transparent"
                                        : (oskResetArea.containsMouse
                                            ? Qt.alpha(Colours.palette.m3primary, 0.22)
                                            : Qt.alpha(Colours.palette.m3onSurface, 0.10))
                                    opacity: parent.atDefault ? 0.35 : 1.0

                                    Behavior on opacity {
                                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on color {
                                        CAnim { duration: Tokens.anim.durations.expressiveFastEffects }
                                    }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "restart_alt"
                                        iconPointSize: 15
                                        color: parent.parent.atDefault ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3primary
                                    }

                                    MouseArea {
                                        id: oskResetArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !parent.parent.atDefault
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            scaleSlider.value = 1.0;
                                            root.oskScale = 1.0;
                                        }
                                    }
                                }

                                StyledText {
                                    renderType: Text.QtRendering
                                    text: Math.round(scaleSlider.value * 100) + "%"
                                    color: parent.atDefault ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3primary
                                    font.family: Tokens.font.family.mono
                                    font.pixelSize: 13
                                    font.weight: parent.atDefault ? Font.Medium : Font.DemiBold
                                    Layout.minimumWidth: 40
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            StyledSlider {
                                id: scaleSlider

                                Layout.fillWidth: true
                                compact: true
                                showValue: false
                                showResetButton: false
                                from: 0.7
                                to: 1.5
                                value: root.oskScale
                            }

                            StyledRect {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: 16
                                border.width: 0
                                border.color: "transparent"
                                color: Colours.palette.m3primary

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "\ue5ca" // check
                                    color: Colours.palette.m3onPrimary
                                    font.pixelSize: 18
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.oskScale = scaleSlider.value
                                }

                            }

                        }

                    }

                }

            }

        }

    }

}
