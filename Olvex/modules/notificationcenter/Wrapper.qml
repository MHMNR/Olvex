
import QtQuick
import QtQuick.Window
import Olvex.Config
import qs.components
import qs.services

Item {
    id: root

    required property DrawerVisibilities visibilities
    property bool slideFromLeft: false
    readonly property Props props: Props {}

    readonly property bool isSeparateMode: Boolean(Config.qspanel && Config.qspanel.panelMode === "separate")
    readonly property bool enabled: Config.notificationcenter.enabled && isSeparateMode
    readonly property bool shouldBeActive: visibilities.notificationcenter && enabled && !(visibilities.powermenu && Config.powermenu.enabled)
    readonly property bool contentReady: content.status === Loader.Ready
    property bool _warmedUp: false
    property real offsetScale: (shouldBeActive && contentReady) ? 0 : 1
    property bool morphActive: false
    property bool morphAnimating: false
    property bool morphFadeOut: false
    property real morphX: 0
    property real morphY: 0
    property real morphW: 380
    property real morphH: 320
    property real morphRadius: 24
    property real morphTargetX: 0
    property real morphTargetY: 0
    property real morphTargetW: 380
    property real morphTargetH: 320
    property real morphStartW: 40
    property real morphStartH: 40
    property real morphPillOpacity: 0
    property real morphContentOpacity: 1.0
    property color morphPillColor: Colours.tileSurface
    property string morphOriginCorner: "bottomLeft"
    property Item morphSourceItem: null
    property var drawerPillMorph: null

    Timer {
        id: warmupTimer
        interval: 1200
        running: root.enabled && !root._warmedUp
        onTriggered: root._warmedUp = true
    }

    visible: morphActive || offsetScale < 1
    property real settledMorphX: {
        const pad = (parent && parent.morphPad !== undefined) ? parent.morphPad : 16;
        const sx = (parent && parent.targetSafeX !== undefined) ? parent.targetSafeX : (parent ? parent.x : 0);
        const sw = (parent && parent.targetSafeW !== undefined) ? parent.targetSafeW : (parent ? parent.width : 1920);
        return Math.max(sx + pad, Math.min(sx + sw - width - pad, morphX));
    }
    Behavior on settledMorphX {
        enabled: root.morphActive && !root.morphAnimating
        Anim { type: Anim.DefaultSpatial }
    }
    x: {
        if (morphActive) {
            const px = parent ? parent.x : 0;
            if (morphAnimating)
                return morphX - px;
            return settledMorphX - px;
        }
        return slideFromLeft
            ? ((-implicitWidth - 6) * offsetScale)
            : ((parent ? parent.width - implicitWidth : 0) + (implicitWidth + 6) * offsetScale);
    }
    width: (morphActive && morphAnimating) ? morphW : implicitWidth
    readonly property real outerPad: root.isSeparateMode ? 0 : Tokens.padding.large
    property real _lastKnownNaturalHeight: 220
    readonly property real _liveNaturalHeight: content.item ? content.item.naturalContentHeight : 0
    on_LiveNaturalHeightChanged: {
        if (_liveNaturalHeight > 100)
            _lastKnownNaturalHeight = _liveNaturalHeight;
    }
    readonly property real desiredHeight: (_liveNaturalHeight > 100 ? _liveNaturalHeight : _lastKnownNaturalHeight) + outerPad * 2
    property real animatedHeight: desiredHeight
    Behavior on animatedHeight {
        enabled: !root.morphAnimating
        Anim {
            type: Anim.DefaultSpatial
        }
    }
    implicitWidth: Math.min(parent ? Math.max(300, parent.width - 24) : Tokens.sizes.qspanel.width, Tokens.sizes.qspanel.width)
    implicitHeight: Math.min(parent ? parent.height : 480, animatedHeight)
    property bool collisionSuppressed: false
    property real collisionFade: collisionSuppressed ? 0 : 1
    Behavior on collisionFade {
        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
    }
    opacity: morphActive ? 1.0 : ((1 - (offsetScale * offsetScale)) * collisionFade)

    Behavior on offsetScale {
        enabled: !root.morphActive
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    StyledRect {
        id: morphClip
        anchors.fill: parent
        isReady: false
        Component.onCompleted: isReady = false
        radius: root.morphActive ? root.morphRadius : 0
        color: {
            if (!root.morphActive || root.morphFadeOut)
                return "transparent";
            if (root.isSeparateMode) {
                if (!root.morphAnimating)
                    return "transparent";
                const baseCol = Qt.alpha(Colours.shellTint, Colours.darkBaseAlpha);
                return Qt.alpha(baseCol, baseCol.a * Math.max(0, 1 - root.morphContentOpacity) * Math.max(0, 1 - root.morphPillOpacity));
            }
            return Qt.alpha(Colours.shellTintDrawer, (Colours.transparencyEnabled ? Colours.transparencyBase : 1.0) * Math.max(0, 1 - root.morphPillOpacity));
        }
        border.width: 0
        border.color: "transparent"
        clip: root.morphActive && root.morphAnimating

        Loader {
            id: content

            x: (root.morphActive && root.morphAnimating) ? (morphClip.width - width) / 2 : root.outerPad
            y: (root.morphActive && root.morphAnimating) ? (morphClip.height - height) / 2 : root.outerPad
            width: Math.max(100, (root.morphActive && root.morphAnimating ? root.morphTargetW : root.width) - root.outerPad * 2)
            height: Math.max(100, (root.morphActive && root.morphAnimating ? root.morphTargetH : root.height) - root.outerPad * 2)

            asynchronous: !root.morphActive && !root.shouldBeActive
            active: root.enabled && (root._warmedUp || root.shouldBeActive || root.morphActive || root.visible)
            opacity: root.morphActive ? root.morphContentOpacity : 1.0
            scale: root.morphActive
                ? (root.morphFadeOut ? (0.92 + 0.08 * root.morphContentOpacity) : (0.82 + 0.18 * root.morphContentOpacity))
                : 1.0
            transformOrigin: Item.Center

            sourceComponent: Content {
                width: content.width
                height: content.height
                props: root.props
                visibilities: root.visibilities
                isMorphActive: root.morphActive
            }
        }

        Rectangle {
            id: pillEcho
            anchors.fill: parent
            radius: morphClip.radius
            color: (pillEchoSource.sourceItem !== null) ? "transparent" : root.morphPillColor
            border.width: 0
            border.color: "transparent"
            opacity: (root.morphActive && !root.morphFadeOut) ? root.morphPillOpacity : 0
            visible: opacity > 0.001

            Item {
                anchors.centerIn: parent
                width: (root.morphSourceItem && root.morphSourceItem.width > 0) ? root.morphSourceItem.width : root.morphStartW
                height: (root.morphSourceItem && root.morphSourceItem.height > 0) ? root.morphSourceItem.height : root.morphStartH
                scale: 0.94 + 0.06 * root.morphPillOpacity

                ShaderEffectSource {
                    id: pillEchoSource
                    anchors.fill: parent
                    sourceItem: (root.Window.window !== null && root.morphActive && root.morphAnimating && !root.morphFadeOut) ? root.morphSourceItem : null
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
                    mouse.accepted = root.drawerPillMorph.handleInFlightPress("notificationcenter", pt.x, pt.y);
                } else {
                    mouse.accepted = false;
                }
            }
        }
    }

    Connections {
        target: root.visibilities
        function onNotificationcenterChanged() {
            if (root.visibilities.notificationcenter) {
                root._warmedUp = true;
            }
        }
    }
}
