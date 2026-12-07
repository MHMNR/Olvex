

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
        title: qsTr("Shape & spacing")
        description: qsTr("Corner rounding and UI density")
        icon: "aspect_ratio"

        SettingRow {
            title: qsTr("Rounding scale")
            description: qsTr("Multiplier for all corner radii")
            StyledSlider {
                width: 220
                from: 0.5
                to: 1.5
                value: GlobalConfig.appearance.rounding.scale
                onMoved: {
                    GlobalConfig.appearance.rounding.scale = value;
                    GlobalConfig.save();
                }
            }
        }

        SettingRow {
            title: qsTr("Spacing scale")
            description: qsTr("Multiplier for gaps between elements")
            StyledSlider {
                width: 220
                from: 0.5
                to: 1.5
                value: GlobalConfig.appearance.spacing.scale
                onMoved: {
                    GlobalConfig.appearance.spacing.scale = value;
                    GlobalConfig.save();
                }
            }
        }

        SettingRow {
            title: qsTr("Padding scale")
            description: qsTr("Multiplier for padding inside elements")
            divider: false
            StyledSlider {
                width: 220
                from: 0.5
                to: 1.5
                value: GlobalConfig.appearance.padding.scale
                onMoved: {
                    GlobalConfig.appearance.padding.scale = value;
                    GlobalConfig.save();
                }
            }
        }
    }

    Section {
        Layout.fillWidth: true
        title: qsTr("Drawers")
        description: qsTr("Drawer placement, transition style, and border rounding")
        icon: "view_sidebar"

        SettingRow {
            title: qsTr("Drawer mode")
            enabled: Boolean(GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle === "classic")
            description: qsTr("Hugging sticks panels to screen edges; Floating leaves a gap")
            Segmented {
                enabled: parent.enabled
                minSegmentWidth: 100
                implicitHeight: 42
                model: [{
                        label: qsTr("Hugging")
                    }, {
                        label: qsTr("Floating")
                    }]
                currentIndex: GlobalConfig.border.floating ? 1 : 0
                onSelected: i => {
                    GlobalConfig.border.floating = (i === 1);
                    GlobalConfig.save();
                }
            }
        }

        SettingRow {
            title: qsTr("Drawer transition")
            description: qsTr("Slide drawers from screen edges or morph directly from taskbar pills")
            OptionPicker {
                readonly property var styleOptions: [
                    { label: qsTr("Classic"), val: "classic" },
                    { label: qsTr("Pill Morph"), val: "morph" }
                ]
                model: styleOptions
                currentIndex: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle === "classic") ? 0 : 1
                onSelected: i => {
                    if (GlobalConfig.appearance && GlobalConfig.appearance.anim && i >= 0 && i < styleOptions.length) {
                        GlobalConfig.appearance.anim.drawerStyle = styleOptions[i].val;
                        GlobalConfig.save();
                    }
                }
            }
        }

        SettingRow {
            title: qsTr("Border rounding")
            description: qsTr("Corner radius of the screen border")
            divider: false
            CustomSpinBox {
                value: GlobalConfig.border.rounding
                min: 0
                max: 40
                step: 2
                onValueModified: v => {
                    GlobalConfig.border.rounding = v;
                    GlobalConfig.save();
                }
            }
        }
    }
}
