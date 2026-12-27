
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
            title: qsTr("Secondary Panel & Quick Settings")
            description: qsTr("Auxiliary controls panel below or opposite the main taskbar")
            icon: "view_sidebar"
            accentColor: Colours.palette.m3secondary

            SettingRow {
                Layout.fillWidth: true
                title: qsTr("Enable Secondary Panel")
                description: qsTr("Show the quick settings and mini-dock panel")
                
                StyledSwitch {
                    checked: (Config.bar.secondaryPanel.enabled !== undefined) ? Config.bar.secondaryPanel.enabled : true
                    onToggled: {
                        GlobalConfig.bar.secondaryPanel.enabled = checked;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                Layout.fillWidth: true
                title: qsTr("Dock Background")
                description: qsTr("Show a container background behind pinned applications")
                enabled: (Config.bar.secondaryPanel.enabled !== undefined) ? Config.bar.secondaryPanel.enabled : true
                
                StyledSwitch {
                    enabled: (Config.bar.secondaryPanel.enabled !== undefined) ? Config.bar.secondaryPanel.enabled : true
                    checked: Visibilities.secondaryPanelDockBackground
                    onToggled: {
                        Visibilities.setSecondaryPanelDockBackground(checked);
                        if (GlobalConfig.bar && GlobalConfig.bar.secondaryPanel) {
                            GlobalConfig.bar.secondaryPanel.dockBackground = checked;
                        }
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                Layout.fillWidth: true
                title: qsTr("Position")
                description: qsTr("Screen edge where the secondary panel is docked")
                enabled: (Config.bar.secondaryPanel.enabled !== undefined) ? Config.bar.secondaryPanel.enabled : true

                OptionPicker {
                    enabled: (Config.bar.secondaryPanel.enabled !== undefined) ? Config.bar.secondaryPanel.enabled : true
                    readonly property string barPos: (Config.bar && Config.bar.position) ? Config.bar.position : "left"
                    readonly property var allPosOptions: [
                        { label: qsTr("Left"), val: "left" },
                        { label: qsTr("Right"), val: "right" },
                        { label: qsTr("Top"), val: "top" },
                        { label: qsTr("Bottom"), val: "bottom" }
                    ]
                    model: allPosOptions.filter(o => o.val !== barPos)
                    currentIndex: {
                        const rawPos = (Config.bar.secondaryPanel && Config.bar.secondaryPanel.position) ? String(Config.bar.secondaryPanel.position) : "";
                        const effPos = (rawPos && rawPos !== barPos) ? rawPos : (barPos === "bottom" ? "top" : "bottom");
                        const idx = model.findIndex(o => o.val === effPos);
                        return idx >= 0 ? idx : 0;
                    }
                    onSelected: i => {
                        if (i >= 0 && i < model.length) {
                            GlobalConfig.bar.secondaryPanel.position = model[i].val;
                            GlobalConfig.save();
                        }
                    }
                }
            }

            SettingRow {
                Layout.fillWidth: true
                title: qsTr("Visibility Mode")
                description: qsTr("Choose auto-hide or persistent state for the secondary panel")
                enabled: (Config.bar.secondaryPanel.enabled !== undefined) ? Config.bar.secondaryPanel.enabled : true
                
                Segmented {
                    enabled: (Config.bar.secondaryPanel.enabled !== undefined) ? Config.bar.secondaryPanel.enabled : true
                    model: [qsTr("Always Show"), qsTr("Auto Hide"), qsTr("Smart Hide")]
                    currentIndex: {
                        const act = Config.bar.secondaryPanel.visibilityMode || "always";
                        if (act === "autohide") return 1;
                        if (act === "smarthide") return 2;
                        return 0;
                    }
                    onSelected: i => {
                        if (i === 0) GlobalConfig.bar.secondaryPanel.visibilityMode = "always";
                        else if (i === 1) GlobalConfig.bar.secondaryPanel.visibilityMode = "autohide";
                        else if (i === 2) GlobalConfig.bar.secondaryPanel.visibilityMode = "smarthide";
                        GlobalConfig.save();
                    }
                }
            }
        }

        Section {
            Layout.fillWidth: true
            title: qsTr("Display Assignment")
            description: qsTr("Choose which connected monitors display the secondary panel")
            icon: "monitor"
            accentColor: Colours.palette.m3secondary
            enabled: (Config.bar.secondaryPanel.enabled !== undefined) ? Config.bar.secondaryPanel.enabled : true
            opacity: enabled ? 1.0 : 0.38
            Behavior on opacity { Anim { type: Anim.FastEffects } }

            SettingRow {
                Layout.fillWidth: true
                title: qsTr("Monitors")
                description: qsTr("Toggle displays on which the secondary panel should appear")
                divider: false

                Flow {
                    spacing: Tokens.spacing.small
                    Repeater {
                        model: Hypr.monitorNames()
                        delegate: StyledRect {
                            required property string modelData
                            implicitWidth: lbl.implicitWidth + Tokens.padding.large * 2
                            implicitHeight: 32
                            radius: Tokens.rounding.full
                            border.width: 0
                            border.color: "transparent"

                            readonly property bool isIncluded: !(Config.bar.secondaryPanel.excludedScreens || []).includes(modelData)

                            color: isIncluded ? Colours.palette.m3primary : Colours.palette.m3surfaceContainerHighest

                            Behavior on color { CAnim {} }

                            StyledText {
                                id: lbl
                                anchors.centerIn: parent
                                text: modelData
                                color: isIncluded ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                                font.weight: Font.Medium
                                textPointSize: Tokens.font.size.small
                            }

                            StateLayer {
                                radius: parent.radius
                                onClicked: {
                                    let excl = [...(Config.bar.secondaryPanel.excludedScreens || [])];
                                    const idx = excl.indexOf(modelData);
                                    if (idx !== -1) {
                                        excl.splice(idx, 1);
                                    } else {
                                        excl.push(modelData);
                                    }
                                    GlobalConfig.bar.secondaryPanel.excludedScreens = excl;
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