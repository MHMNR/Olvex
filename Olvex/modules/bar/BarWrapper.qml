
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
    property var trayMorph
    property var workspaceMorph
    property var drawerPillMorph

    readonly property bool disabled: Strings.testRegexList(Config.bar.excludedScreens, screen.name)
    readonly property string position: (Config.bar && Config.bar.position) ? Config.bar.position : "left"
    readonly property bool isRight: position === "right"
    readonly property bool isTop: position === "top"
    readonly property bool isBottom: position === "bottom"
    readonly property bool isHorizontal: isTop || isBottom
    readonly property real insetLeft: position === "left" ? implicitWidth : safeBorder.thickness
    readonly property real insetRight: isRight ? implicitWidth : safeBorder.thickness
    readonly property real insetTop: isTop ? implicitHeight : safeBorder.thickness
    readonly property real insetBottom: isBottom ? implicitHeight : safeBorder.thickness

    readonly property int clampedWidth: Math.max(safeBorder.minThickness, isHorizontal ? implicitHeight : implicitWidth)
    readonly property int padding: Tokens.padding.smaller
    readonly property int contentWidth: Tokens.sizes.bar.innerWidth + padding * 2
    readonly property int exclusiveZone: !disabled && (Config.bar.persistent || visibilities.bar) ? contentWidth : safeBorder.thickness
    readonly property bool shouldBeVisible: !fullscreen && !disabled && (Config.bar.persistent || visibilities.bar || isHovered || (Visibilities.areaPickerActive && (isHorizontal ? implicitHeight : implicitWidth) > safeBorder.thickness))
    property bool isHovered
    readonly property Item osIcon: content.item ? content.item.osIcon : null

    function closeTray() {
        if (content.item && content.item.closeTray)
            content.item.closeTray();
    }

    function hasItemAt(globalItem, gx: real, gy: real): bool {
        if (!content.item || !content.item.hasItemAt)
            return false;
        const p = content.item.mapFromItem(globalItem, gx, gy);
        return content.item.hasItemAt(p.x, p.y);
    }

    function checkPopout(pos: real) {
        if (content.item && content.item.checkPopout)
            content.item.checkPopout(pos);
    }

    function handleWheel(pos: real, angleDelta: point) {
        if (content.item && content.item.handleWheel)
            content.item.handleWheel(pos, angleDelta);
    }

    function getPillRect(drawerName: string, targetItem) {
        if (content.item && content.item.getPillRect)
            return content.item.getPillRect(drawerName, targetItem);
        return null;
    }

    clip: true
    visible: width > 0 && height > 0
    property real animatedThickness: fullscreen ? 0 : (shouldBeVisible ? contentWidth : safeBorder.thickness)
    Behavior on animatedThickness {
        Anim {
            type: root.shouldBeVisible ? Anim.DefaultSpatial : Anim.Emphasized
        }
    }
    implicitWidth: isHorizontal ? (parent ? parent.width : screen.width) : animatedThickness
    implicitHeight: isHorizontal ? animatedThickness : (parent ? parent.height : screen.height)

    property real unlockSlideX: 0
    property real unlockSlideY: 0
    transform: Translate {
        x: root.unlockSlideX
        y: root.unlockSlideY
    }

    ParallelAnimation {
        id: unlockSlideAnim
        NumberAnimation {
            target: root
            property: "unlockSlideX"
            to: 0
            duration: 520
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1, 1]
        }
        NumberAnimation {
            target: root
            property: "unlockSlideY"
            to: 0
            duration: 520
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1, 1]
        }
    }

    Connections {
        target: LockState
        function onLockedChanged() {
            if (LockState.locked) {
                unlockSlideAnim.stop();
                root.unlockSlideX = root.isHorizontal ? 0 : (root.isRight ? 20 : -20);
                root.unlockSlideY = root.isHorizontal ? (root.isBottom ? 20 : -20) : 0;
            }
        }
        function onDesktopReveal(style, originNorm) {
            unlockSlideAnim.stop();
            root.unlockSlideX = root.isHorizontal ? 0 : (root.isRight ? 20 : -20);
            root.unlockSlideY = root.isHorizontal ? (root.isBottom ? 20 : -20) : 0;
            unlockSlideAnim.restart();
        }
    }

    onIsHorizontalChanged: {
        if (content.active) {
            content.active = false;
            Qt.callLater(() => {
                content.active = Qt.binding(() => root.shouldBeVisible || root.visible);
            });
        }
    }

    Loader {
        id: content

        x: root.isHorizontal ? 0 : (root.isRight ? 0 : (parent.width - width))
        y: root.isHorizontal ? (root.isBottom ? 0 : (parent.height - height)) : 0
        width: root.isHorizontal ? parent.width : root.contentWidth
        height: root.isHorizontal ? root.contentWidth : parent.height

        active: root.shouldBeVisible || root.visible

        sourceComponent: barComp

        Component {
            id: barComp
            Bar {
                width: root.isHorizontal ? content.width : root.contentWidth
                height: root.isHorizontal ? root.contentWidth : content.height
                position: root.position
                isHorizontal: root.isHorizontal
                screen: root.screen
                visibilities: root.visibilities
                popouts: root.popouts // qmllint disable incompatible-type
                fullscreen: root.fullscreen
                mediaMorph: root.mediaMorph
                notificationMorph: root.notificationMorph
                audioBrightnessMorph: root.audioBrightnessMorph
                trayMorph: root.trayMorph
                workspaceMorph: root.workspaceMorph
                drawerPillMorph: root.drawerPillMorph
            }
        }
    }
}
