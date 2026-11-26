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
                divider: false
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
        }

        Section {
            Layout.fillWidth: true
            title: qsTr("Sliders & Card Layout")
            description: qsTr("Control brightness/volume sliders and card ordering inside the Quick Settings panel")
            icon: "tune"
            accentColor: Colours.palette.m3secondary

            SettingRow {
                title: qsTr("Show sliders")
                description: qsTr("Display brightness and volume sliders in the Quick Settings card")
                divider: true
                StyledSwitch {
                    checked: (Config.qspanel && Config.qspanel.showSliders !== undefined) ? Config.qspanel.showSliders : true
                    onToggled: {
                        if (GlobalConfig.qspanel) {
                            GlobalConfig.qspanel.showSliders = checked;
                            GlobalConfig.save();
                        }
                    }
                }
            }

            SettingRow {
                title: qsTr("Brightness slider")
                description: qsTr("Show display brightness slider")
                divider: true
                enabled: (Config.qspanel && Config.qspanel.showSliders !== undefined) ? Config.qspanel.showSliders : true
                opacity: enabled ? 1.0 : 0.45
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
                enabled: (Config.qspanel && Config.qspanel.showSliders !== undefined) ? Config.qspanel.showSliders : true
                opacity: enabled ? 1.0 : 0.45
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
                divider: true
                enabled: ((Config.qspanel && Config.qspanel.showSliders !== undefined) ? Config.qspanel.showSliders : true)
                    && (((Config.qspanel && Config.qspanel.showBrightnessSlider !== undefined) ? Config.qspanel.showBrightnessSlider : true)
                        || ((Config.qspanel && Config.qspanel.showVolumeSlider !== undefined) ? Config.qspanel.showVolumeSlider : true))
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

            SettingRow {
                title: qsTr("Toggles card position")
                description: qsTr("Place the toggles card above or below the notification card")
                divider: false
                Segmented {
                    minSegmentWidth: 72
                    model: [
                        { label: qsTr("Top") },
                        { label: qsTr("Bottom") }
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
        }
    }
}
