
import QtQuick
import QtQuick.Window
import Quickshell
import Olvex
import Olvex.Config
import qs.components
import qs.services
import qs.utils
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
    property bool _warmed: false

    Timer {
        id: prewarmTimer
        interval: 1200
        running: GlobalConfig.launcher.enabled
        repeat: false
        onTriggered: root._warmed = true
    }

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
        return availableMaxWidth > 0 ? Math.min(baseW, availableMaxWidth) : Math.min(baseW, 630);
    }

    property real offsetScale: shouldBeActive ? 0 : 1
    property bool morphActive: false
    property bool morphAnimating: false
    property real morphX: 0
    property real morphY: 0
    property real morphW: 630
    property real morphH: 590
    property real morphRadius: 24
    property real morphTargetX: 0
    property real morphTargetY: 0
    property real morphTargetW: 630
    property real morphTargetH: 590
    property real morphStartW: 40
    property real morphStartH: 40
    property real morphPillOpacity: 0
    property real morphContentOpacity: 1.0
    property color morphPillColor: Colours.tileSurface
    property string morphOriginCorner: "bottomLeft"
    property Item morphSourceItem: null
    property var drawerPillMorph: null
    readonly property real classicBottomMargin: (-implicitHeight - 6) * offsetScale
    property real cachedImplicitHeight: 526 + Tokens.padding.large * 2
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

    visible: morphActive || offsetScale < 1
    layer.enabled: offsetScale > 0 && offsetScale < 1 && !morphActive
    layer.smooth: true
    implicitHeight: Math.min(parent ? Math.max(300, parent.height - 24) : 1000, closingAnimationActive ? cachedImplicitHeight : (content.implicitHeight || cachedImplicitHeight))
    implicitWidth: Math.min(parent ? Math.max(320, parent.width - 24) : 1900, closingAnimationActive ? cachedImplicitWidth : (content.implicitWidth || cachedImplicitWidth))
    property bool collisionSuppressed: false
    property real collisionFade: collisionSuppressed ? 0 : 1
    Behavior on collisionFade {
        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
    }
    opacity: morphActive ? 1.0 : ((1 - offsetScale) * collisionFade)

    Behavior on offsetScale {
        enabled: !root.morphActive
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

    StyledClippingRect {
        id: morphClip
        anchors.fill: parent
        isReady: false
        Component.onCompleted: isReady = false
        radius: root.morphActive ? root.morphRadius : 0
        color: root.morphActive ? Qt.alpha(Colours.shellTintDrawer, (Colours.transparencyEnabled ? Colours.transparencyBase : 1.0) * Math.max(0, 1 - root.morphPillOpacity)) : "transparent"
        clip: root.morphActive && root.morphAnimating

        Loader {
            id: content

            x: (morphClip.width - width) / 2
            y: root.morphActive ? (morphClip.height - height) / 2 : 0

            asynchronous: !root.morphActive && !root.shouldBeActive
            active: root._warmed || root.contentActive || root.morphActive
            sourceComponent: contentComponent
            opacity: root.morphActive ? root.morphContentOpacity : 1.0
            scale: root.morphActive ? (0.82 + 0.18 * root.morphContentOpacity) : 1.0
            transformOrigin: Item.Center

            onImplicitHeightChanged: root.syncCachedSize()
            onImplicitWidthChanged: root.syncCachedSize()
        }

        // Physical source-pill echo locked to center with live GPU capture so pill morphs directly with zero swap/pop
        Rectangle {
            id: pillEcho
            anchors.fill: parent
            radius: morphClip.radius
            color: (pillEchoSource.sourceItem !== null) ? "transparent" : root.morphPillColor
            border.width: 0
            border.color: "transparent"
            opacity: root.morphActive ? root.morphPillOpacity : 0
            visible: opacity > 0.001

            Item {
                anchors.centerIn: parent
                width: (root.morphSourceItem && root.morphSourceItem.width > 0) ? root.morphSourceItem.width : root.morphStartW
                height: (root.morphSourceItem && root.morphSourceItem.height > 0) ? root.morphSourceItem.height : root.morphStartH
                scale: 0.94 + 0.06 * root.morphPillOpacity

                ShaderEffectSource {
                    id: pillEchoSource
                    anchors.fill: parent
                    sourceItem: (root.Window.window !== null && root.morphActive && root.morphAnimating) ? root.morphSourceItem : null
                    hideSource: sourceItem !== null
                    live: true
                    smooth: true
                    Component.onDestruction: sourceItem = null
                }
            }
        }

        // In-flight press absorber: allows interrupting close or pill click even when Panels z > BarWrapper
        MouseArea {
            z: 99
            anchors.fill: parent
            enabled: root.morphActive && root.morphAnimating
            acceptedButtons: Qt.LeftButton
            onPressed: mouse => {
                if (root.drawerPillMorph) {
                    const pt = mapToItem(root.drawerPillMorph, mouse.x, mouse.y);
                    mouse.accepted = root.drawerPillMorph.handleInFlightPress("launcher", pt.x, pt.y);
                } else {
                    mouse.accepted = false;
                }
            }
        }
    }
}
