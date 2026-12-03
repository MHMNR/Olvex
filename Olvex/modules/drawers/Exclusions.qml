
import QtQuick
import Quickshell
import Olvex.Config
import qs.components.containers
import qs.modules.bar as Bar
import qs.utils
import "../setup"

Scope {
    id: root

    required property ShellScreen screen
    required property Bar.BarWrapper bar
    readonly property real uiScale: UiScale.forScreen(root.screen)

    readonly property int borderThicknessSetting: GlobalConfig.border ? GlobalConfig.border.thickness : 0
    readonly property int secondaryPanelExclusion: {
        const sec = GlobalConfig.bar ? GlobalConfig.bar.secondaryPanel : null;
        const enabled = sec ? sec.enabled : true;
        const mode = sec ? sec.visibilityMode : "always";
        return (enabled && mode === "always") ? 80 : borderThicknessSetting;
    }

    ExclusionZone {
        id: leftZone
        anchors.left: true
        anchors.top: true
        anchors.bottom: true
        exclusiveZone: SetupFactory.active ? 0 : Math.round((root.bar.position === "left" ? root.bar.exclusiveZone : root.borderThicknessSetting) * root.uiScale)
        implicitWidth: Math.max(1, exclusiveZone)
        visible: true
    }

    ExclusionZone {
        id: topZone
        anchors.top: true
        anchors.left: true
        anchors.right: true
        exclusiveZone: {
            if (SetupFactory.active)
                return 0;
            const z = root.bar.isTop ? root.bar.exclusiveZone : (root.bar.isBottom ? root.secondaryPanelExclusion : root.borderThicknessSetting);
            return Math.round(z * root.uiScale);
        }
        implicitHeight: Math.max(1, exclusiveZone)
        visible: true
    }

    ExclusionZone {
        id: rightZone
        anchors.right: true
        anchors.top: true
        anchors.bottom: true
        exclusiveZone: SetupFactory.active ? 0 : Math.round((root.bar.isRight ? root.bar.exclusiveZone : root.borderThicknessSetting) * root.uiScale)
        implicitWidth: Math.max(1, exclusiveZone)
        visible: true
    }

    ExclusionZone {
        id: bottomZone
        anchors.bottom: true
        anchors.left: true
        anchors.right: true
        exclusiveZone: {
            if (SetupFactory.active)
                return 0;
            const z = root.bar.isBottom ? root.bar.exclusiveZone : root.secondaryPanelExclusion;
            return Math.round(z * root.uiScale);
        }
        implicitHeight: Math.max(1, exclusiveZone)
        visible: true
    }

    component ExclusionZone: StyledWindow {
        screen: root.screen
        name: "border-exclusion"
        exclusiveZone: SetupFactory.active ? 0 : Math.round(root.borderThicknessSetting * root.uiScale)
        visible: exclusiveZone > 0
        mask: Region {}
        implicitWidth: 1
        implicitHeight: 1
    }
}
