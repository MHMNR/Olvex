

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
    readonly property bool noAnimations: GlobalConfig.appearance.anim.durations.scale <= 0.0
    spacing: Tokens.spacing.large
    opacity: 1.0
    transform: Translate { y: 0; id: yTrans }

    Component.onCompleted: {
        if (!root.noAnimations) {
            root.opacity = 0.0;
            yTrans.y = 20;
            revealAnim.start();
        }
    }

    ParallelAnimation {
        id: revealAnim
        NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: root.noAnimations ? 0 : 400; easing.type: Easing.OutCubic }
        NumberAnimation { target: yTrans; property: "y"; to: 0; duration: root.noAnimations ? 0 : 400; easing.type: Easing.OutCubic }
    }

    Section {
        Layout.fillWidth: true
        title: qsTr("Motion")
        description: qsTr("Animation timing across the shell")
        icon: "animation"

        SettingRow {
            enabled: !root.noAnimations
            title: qsTr("Animation speed")
            description: root.noAnimations
                ? qsTr("Disabled while Reduce Motion is active")
                : qsTr("Multiplier for all durations — lower is faster")
            StyledSlider {
                width: 220
                from: 0.1
                to: 3.0
                value: root.noAnimations ? 0.1 : GlobalConfig.appearance.anim.durations.scale
                formatValue: v => root.noAnimations ? qsTr("Off") : Number(v).toFixed(1)
                defaultValue: 1.0
                showResetButton: true
                onMoved: {
                    if (!root.noAnimations) {
                        GlobalConfig.appearance.anim.durations.scale = value;
                        GlobalConfig.save();
                    }
                }
            }
        }

        SettingRow {
            title: qsTr("Reduce Motion")
            description: qsTr("Disable all animations globally")
            divider: false
            StyledSwitch {
                checked: root.noAnimations
                onToggled: {
                    if (checked) {
                        GlobalConfig.appearance.anim.durations.scale = 0.0;
                    } else {
                        GlobalConfig.appearance.anim.durations.scale = 1.0;
                    }
                    GlobalConfig.save();
                }
            }
        }
    }
}
