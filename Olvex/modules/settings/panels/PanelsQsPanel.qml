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

Item {
    id: root

    property Session session
    readonly property bool isSeparateMode: Boolean(Config.qspanel && Config.qspanel.panelMode === "separate")

    opacity: 0
    y: 10
    Component.onCompleted: cascadeIn.start()

    ParallelAnimation {
        id: cascadeIn
        NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: Tokens.anim.durations.large; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "y"; to: 0; duration: Tokens.anim.durations.large; easing.type: Easing.OutCubic }
    }

    implicitHeight: (col ? col.implicitHeight : 0) + Tokens.padding.large * 2

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Tokens.padding.large
        anchors.rightMargin: Tokens.padding.large
        anchors.topMargin: Tokens.padding.large
        spacing: Tokens.spacing.large

        Section {
            Layout.fillWidth: true
            title: qsTr("Panel Mode & Position")
            description: qsTr("Choose combined or separate panels and control vertical placement")
            icon: "view_sidebar"
            accentColor: Colours.palette.m3primary

            SettingRow {
                title: qsTr("Panel mode")
                description: qsTr("Combine notifications with Quick Settings or split into a dedicated notification panel")
                divider: true
                Segmented {
                    minSegmentWidth: 84
                    model: [
                        { label: qsTr("Combined") },
                        { label: qsTr("Separate") }
                    ]
                    currentIndex: root.isSeparateMode ? 1 : 0
                    onSelected: i => {
                        if (GlobalConfig.qspanel) {
                            GlobalConfig.qspanel.panelMode = (i === 1) ? "separate" : "combined";
                            GlobalConfig.save();
                        }
                    }
                }
            }

            SettingRow {
                title: root.isSeparateMode ? qsTr("Vertical position") : qsTr("Card order")
                description: root.isSeparateMode
                    ? qsTr("Place Quick Settings at the top or bottom and Notifications on the opposite vertical corner")
                    : qsTr("Place Quick Settings above Notifications or Notifications above Quick Settings")
                divider: root.isSeparateMode
                Segmented {
                    minSegmentWidth: 84
                    model: [
                        { label: qsTr("QS Top") },
                        { label: qsTr("Notif Top") }
                    ]
                    currentIndex: (Config.qspanel && Config.qspanel.togglesPosition === "top") ? 0 : 1
                    onSelected: i => {
                        if (GlobalConfig.qspanel) {
                            GlobalConfig.qspanel.togglesPosition = (i === 0) ? "top" : "bottom";
                            GlobalConfig.save();
                        }
                    }
                }
            }

            SettingRow {
                visible: root.isSeparateMode
                title: qsTr("Notification panel")
                description: qsTr("Enable the dedicated notification drawer")
                divider: false
                StyledSwitch {
                    checked: (Config.notificationcenter && Config.notificationcenter.enabled !== undefined) ? Config.notificationcenter.enabled : true
                    onToggled: {
                        if (GlobalConfig.notificationcenter) {
                            GlobalConfig.notificationcenter.enabled = checked;
                            GlobalConfig.save();
                        }
                    }
                }
            }
        }

        Section {
            Layout.fillWidth: true
            title: qsTr("Quick Settings Grid")
            description: qsTr("Configure the number of columns and rows per page")
            icon: "grid_view"
            accentColor: Colours.palette.m3primary

            SettingRow {
                title: qsTr("Columns")
                description: qsTr("Number of tile columns in the Quick Settings grid")
                divider: true
                CustomSpinBox {
                    value: (Config.qspanel && Config.qspanel.gridCols !== undefined) ? Config.qspanel.gridCols : 4
                    min: 2
                    max: 6
                    step: 1
                    onValueModified: v => {
                        if (GlobalConfig.qspanel) {
                            GlobalConfig.qspanel.gridCols = v;
                            GlobalConfig.save();
                        }
                    }
                }
            }

            SettingRow {
                title: qsTr("Rows")
                description: qsTr("Maximum number of tile rows per page")
                divider: true
                CustomSpinBox {
                    value: (Config.qspanel && Config.qspanel.gridRows !== undefined) ? Config.qspanel.gridRows : 4
                    min: 1
                    max: 6
                    step: 1
                    onValueModified: v => {
                        if (GlobalConfig.qspanel) {
                            GlobalConfig.qspanel.gridRows = v;
                            GlobalConfig.save();
                        }
                    }
                }
            }

            SettingRow {
                title: qsTr("M3 expressive shapes")
                description: qsTr("Use expressive Material 3 shapes for active 1×2 tile icons")
                divider: false
                StyledSwitch {
                    checked: (Config.qspanel && Config.qspanel.useM3Shapes !== undefined) ? Config.qspanel.useM3Shapes : true
                    onToggled: {
                        if (GlobalConfig.qspanel) {
                            GlobalConfig.qspanel.useM3Shapes = checked;
                            GlobalConfig.save();
                        }
                    }
                }
            }
        }

        Section {
            Layout.fillWidth: true
            title: qsTr("Sliders")
            description: qsTr("Control brightness and volume sliders inside the Quick Settings card")
            icon: "tune"
            accentColor: Colours.palette.m3secondary

            SettingRow {
                title: qsTr("Brightness slider")
                description: qsTr("Show display brightness slider")
                divider: true
                StyledSwitch {
                    checked: (Config.qspanel && Config.qspanel.showBrightnessSlider !== undefined) ? Config.qspanel.showBrightnessSlider : true
                    onToggled: {
                        if (GlobalConfig.qspanel) {
                            GlobalConfig.qspanel.showBrightnessSlider = checked;
                            GlobalConfig.save();
                        }
                    }
                }
            }

            SettingRow {
                title: qsTr("Volume slider")
                description: qsTr("Show master audio volume slider")
                divider: true
                StyledSwitch {
                    checked: (Config.qspanel && Config.qspanel.showVolumeSlider !== undefined) ? Config.qspanel.showVolumeSlider : true
                    onToggled: {
                        if (GlobalConfig.qspanel) {
                            GlobalConfig.qspanel.showVolumeSlider = checked;
                            GlobalConfig.save();
                        }
                    }
                }
            }

            SettingRow {
                title: qsTr("Slider position")
                description: qsTr("Place sliders at the top or bottom of the toggles card")
                divider: false
                enabled: ((Config.qspanel && Config.qspanel.showBrightnessSlider !== undefined) ? Config.qspanel.showBrightnessSlider : true)
                    || ((Config.qspanel && Config.qspanel.showVolumeSlider !== undefined) ? Config.qspanel.showVolumeSlider : true)
                opacity: enabled ? 1.0 : 0.45
                Segmented {
                    minSegmentWidth: 72
                    model: [
                        { label: qsTr("Top") },
                        { label: qsTr("Bottom") }
                    ]
                    currentIndex: (Config.qspanel && Config.qspanel.sliderPosition === "top") ? 0 : 1
                    onSelected: i => {
                        if (GlobalConfig.qspanel) {
                            GlobalConfig.qspanel.sliderPosition = (i === 0) ? "top" : "bottom";
                            GlobalConfig.save();
                        }
                    }
                }
            }
        }
    }
}
