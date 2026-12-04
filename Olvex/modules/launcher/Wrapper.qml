
import QtQuick
import Quickshell
import Olvex.Config
import qs.components
import qs.modules.launcher.services

Item {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property var panels

    property real availableMaxHeight: -1
    property real availableMaxWidth: -1
    readonly property bool shouldBeActive: visibilities.launcher && Config.launcher.enabled
    readonly property bool contentActive: root.shouldBeActive || teardownGrace.running

    readonly property real maxHeight: {
        let max = ((parent && parent.height > 0) ? parent.height : screen.height) - ((Config && ((typeof Config !== "undefined" && Config && Config.border) ? Config.border : {
                        thickness: 0,
                        rounding: 0,
                        minThickness: 0,
                        floating: false,
                        smoothing: 0,
                        clampedThickness: 0
                    })) ? ((typeof Config !== "undefined" && Config && Config.border) ? Config.border : {
                    thickness: 0,
                    rounding: 0,
                    minThickness: 0,
                    floating: false,
                    smoothing: 0,
                    clampedThickness: 0
                }) : ({
                    thickness: 0,
                    rounding: 0,
                    minThickness: 0,
                    floating: false,
                    smoothing: 0,
                    clampedThickness: 0
                })).thickness * 2 - Tokens.spacing.large;
        if (availableMaxHeight > 0)
            max = Math.min(max, availableMaxHeight);
        return max;
    }

    readonly property real maxWidth: {
        const baseW = Math.max(370, (parent && parent.width > 0 ? parent.width : screen.width) - 24);
        return availableMaxWidth > 0 ? Math.min(baseW, availableMaxWidth) : baseW;
    }

    property real offsetScale: shouldBeActive ? 0 : 1
    property real cachedImplicitHeight: 590
    property real cachedImplicitWidth: 630
    readonly property bool closingAnimationActive: !shouldBeActive && teardownGrace.running

    function syncCachedSize() {
        if (content.implicitHeight > 0)
            cachedImplicitHeight = content.implicitHeight;
        if (content.implicitWidth > 0)
            cachedImplicitWidth = content.implicitWidth;
    }

    Timer {
        id: teardownGrace

        interval: Tokens.anim.durations.large + 100
        onTriggered: {
            if (!root.shouldBeActive && content.item && content.item.suspendLists)
                content.item.suspendLists();
        }
    }

    onShouldBeActiveChanged: {
        if (shouldBeActive) {
            teardownGrace.stop();
            Qt.callLater(() => {
                if (content.item && content.item.resumeLists)
                    content.item.resumeLists();
            });
        } else {
            teardownGrace.restart();
        }
    }

    function navigateUp() {
        if (content.item && content.item.navigateUp)
            content.item.navigateUp();
    }
    function navigateDown() {
        if (content.item && content.item.navigateDown)
            content.item.navigateDown();
    }
    function navigateLeft() {
        if (content.item && content.item.navigateLeft)
            content.item.navigateLeft();
    }
    function navigateRight() {
        if (content.item && content.item.navigateRight)
            content.item.navigateRight();
    }
    function navigateEnter() {
        if (content.item && content.item.navigateEnter)
            content.item.navigateEnter();
    }

    visible: offsetScale < 1
    layer.enabled: offsetScale > 0 && offsetScale < 1
    layer.smooth: true
    anchors.bottomMargin: (-implicitHeight - 6) * offsetScale
    implicitHeight: Math.min(parent ? Math.max(300, parent.height - 24) : 1000, closingAnimationActive ? cachedImplicitHeight : (content.implicitHeight || cachedImplicitHeight))
    implicitWidth: Math.min(parent ? Math.max(320, parent.width - 24) : 1900, closingAnimationActive ? cachedImplicitWidth : (content.implicitWidth || cachedImplicitWidth))
    property bool collisionSuppressed: false
    property real collisionFade: collisionSuppressed ? 0 : 1
    Behavior on collisionFade {
        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
    }
    opacity: (1 - offsetScale) * collisionFade

    Behavior on offsetScale {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Component {
        id: contentComponent

        Content {
            visibilities: root.visibilities
            panels: root.panels
            maxHeight: root.maxHeight
            maxWidth: root.maxWidth
        }
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        asynchronous: true
        active: root.contentActive
        sourceComponent: contentComponent

        onImplicitHeightChanged: root.syncCachedSize()
        onImplicitWidthChanged: root.syncCachedSize()
    }
}
