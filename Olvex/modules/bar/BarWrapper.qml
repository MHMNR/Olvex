
import QtQuick
import Quickshell
import Olvex.Config
import qs.components
import qs.utils
import qs.services
import qs.modules.bar.popouts as BarPopouts

Item {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen
    required property var safeBorder
    readonly property bool isOlvexBar: true
    property var mediaMorph
    property var notificationMorph
    property var audioBrightnessMorph

    readonly property bool disabled: Strings.testRegexList(Config.bar.excludedScreens, screen.name)

    readonly property int clampedWidth: Math.max(safeBorder.minThickness, implicitWidth)
    readonly property int padding: Math.max(Tokens.padding.smaller, safeBorder.thickness)
    readonly property int contentWidth: Tokens.sizes.bar.innerWidth + padding * 2
    readonly property int exclusiveZone: !disabled && (Config.bar.persistent || visibilities.bar) ? contentWidth : safeBorder.thickness
    readonly property bool shouldBeVisible: !fullscreen && !disabled && (Config.bar.persistent || visibilities.bar || isHovered || (Visibilities.areaPickerActive && root.implicitWidth > safeBorder.thickness))
    property bool isHovered
    readonly property Item osIcon: content.item ? content.item.osIcon : null

    function closeTray() {
        if (content.item && content.item.closeTray)
            content.item.closeTray();
    }

    function checkPopout(y: real) {
        if (content.item && content.item.checkPopout)
            content.item.checkPopout(y);
    }

    function handleWheel(y: real, angleDelta: point) {
        if (content.item && content.item.handleWheel)
            content.item.handleWheel(y, angleDelta);
    }

    clip: true
    visible: width > 0
    implicitWidth: fullscreen ? 0 : safeBorder.thickness

    property real unlockSlideX: 0
    transform: Translate {
        x: root.unlockSlideX
    }

    NumberAnimation {
        id: unlockSlideAnim
        target: root
        property: "unlockSlideX"
        to: 0
        duration: 520
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1, 1]
    }

    Connections {
        target: LockState
        function onLockedChanged() {
            if (LockState.locked) {
                unlockSlideAnim.stop();
                root.unlockSlideX = -20;
            }
        }
        function onDesktopReveal(style, originNorm) {
            unlockSlideAnim.stop();
            root.unlockSlideX = -20;
            unlockSlideAnim.restart();
        }
    }

    states: State {
        name: "visible"
        when: root.shouldBeVisible

        PropertyChanges {
            root.implicitWidth: root.contentWidth
        }
    }

    transitions: [
        Transition {
            from: ""
            to: "visible"

            Anim {
                target: root
                property: "implicitWidth"
                type: Anim.DefaultSpatial
            }
        },
        Transition {
            from: "visible"
            to: ""

            Anim {
                target: root
                property: "implicitWidth"
                type: Anim.Emphasized
            }
        }
    ]

    Loader {
        id: content

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right

        active: root.shouldBeVisible || root.visible

        sourceComponent: Bar {
            width: root.contentWidth
            screen: root.screen
            visibilities: root.visibilities
            popouts: root.popouts // qmllint disable incompatible-type
            fullscreen: root.fullscreen
            mediaMorph: root.mediaMorph
            notificationMorph: root.notificationMorph
            audioBrightnessMorph: root.audioBrightnessMorph
        }
    }
}
