
import QtQuick
import QtQuick.Window
import Quickshell
import Olvex
import Olvex.Config
import qs.components
import qs.components.filedialog
import qs.services
import qs.utils

Item {
    id: root

    required property DrawerVisibilities visibilities
    property string slideEdge: "top"
    readonly property bool slideFromLeft: slideEdge === "left"
    readonly property bool isHorizontalSlide: slideEdge === "left" || slideEdge === "right"
    property real centerOffsetX: 0
    property real targetDockedX: -1
    property real targetDockedY: -1
    readonly property bool needsKeyboard: (content.item as Content)?.needsKeyboard ?? false
    readonly property DashboardState dashState: DashboardState {
        reloadableId: "dashboardState"
    }

    readonly property FileDialog facePicker: FileDialog {
        title: qsTr("Select a profile picture")
        filterLabel: qsTr("Image files")
        filters: Images.validImageExtensions
        readonly property list<string> faceRoot: AccountFaces.bundledRoot ? [AccountFaces.bundledRoot] : ["Home"]
        initialCwd: faceRoot
        cwd: faceRoot
        resetCwdOnOpen: true

        onAccepted: path => {
            if (CUtils.copyFile(Qt.resolvedUrl(path), Qt.resolvedUrl(AccountFaces.customPath))) {
                AccountFaces.faceRevision++;
                AccountFaces.faceChanged();
                Quickshell.execDetached(["notify-send", "-a", "olvex-shell", "-u", "low", "-h", `STRING:image-path:${path}`, qsTr("Profile picture changed"), qsTr("Profile picture changed to %1").arg(Paths.shortenHome(path))]);
            } else
                Quickshell.execDetached(["notify-send", "-a", "olvex-shell", "-u", "critical", qsTr("Unable to change profile picture"), qsTr("Failed to change profile picture to %1").arg(Paths.shortenHome(path))]);
        }
    }

    readonly property real nonAnimHeight: (content.item as Content)?.nonAnimHeight ?? 640
    readonly property bool dashboardEnabled: Config.dashboard.enabled
    readonly property bool shouldBeActive: visibilities.dashboard && dashboardEnabled
    readonly property bool dashboardActive: root.shouldBeActive || closeGrace.running || root.visible
    readonly property bool contentReady: content.status === Loader.Ready
    property bool _warmedUp: false
    property real offsetScale: (shouldBeActive && contentReady) ? 0 : 1
    property bool hovered: false
    property bool morphActive: false
    property bool morphAnimating: false
    property real morphX: 0
    property real morphY: 0
    property real morphW: 854
    property real morphH: 480
    property real morphRadius: 24
    property real morphTargetX: 0
    property real morphTargetY: 0
    property real morphTargetW: 854
    property real morphTargetH: 480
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
        interval: 1800
        running: root.dashboardEnabled && !root._warmedUp
        onTriggered: root._warmedUp = true
    }

    Connections {
        target: visibilities
        function onDashboardChanged() {
            if (root.visibilities.dashboard) {
                root._warmedUp = true;
                closeGrace.stop();
            } else {
                closeGrace.restart();
                root.dashState.currentDate = new Date();
            }
        }
    }

    Timer {
        id: closeGrace

        interval: Math.max(Tokens.anim.durations.large, Tokens.anim.durations.expressiveDefaultSpatial) + 120
    }

    clip: !morphActive
    visible: morphActive || offsetScale < 1 || (peekOffset > 0 && Config.dashboard.enabled)

    // Top margin defaults to fully hiding the panel (-implicitHeight - 10)
    // If hovered and inactive, we peek 7px by adding 17 (10 + 7) to the top margin
    property real peekOffset: (hovered && !shouldBeActive) ? 17 : 0

    Behavior on peekOffset {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    // Stabilize dimensions and scale uniformly to prevent bottom overflow into exclusive zone
    readonly property real _morphMargin: (parent && parent.morphPad !== undefined) ? parent.morphPad * 2 : 32
    readonly property real _availW: parent ? Math.max(480, parent.width - _morphMargin) : 1900
    readonly property real _availH: parent ? Math.max(320, parent.height - _morphMargin) : 1000
    readonly property real _rawW: Math.max(854, content.implicitWidth)
    readonly property real _rawH: Math.max(480, content.implicitHeight)
    readonly property real fitScale: Math.min(1.0, _availW / _rawW, _availH / _rawH)

    implicitHeight: Math.round(_rawH * fitScale)
    implicitWidth: Math.round(_rawW * fitScale)
    width: (morphActive && morphAnimating) ? morphW : implicitWidth
    height: (morphActive && morphAnimating) ? morphH : implicitHeight
    property real animatedDockedX: targetDockedX >= 0 ? targetDockedX : (parent ? ((parent.width - width) / 2 + centerOffsetX) : 0)
    property real animatedDockedY: targetDockedY >= 0 ? targetDockedY : (parent ? Math.max(0, (parent.height - height) / 2) : 0)
    Behavior on animatedDockedX {
        enabled: root.visible && !root.isHorizontalSlide && !root.morphActive
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveDefaultSpatial
            easing: Tokens.anim.emphasizedDecel
        }
    }
    Behavior on animatedDockedY {
        enabled: root.visible && root.isHorizontalSlide && !root.morphActive
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveDefaultSpatial
            easing: Tokens.anim.emphasizedDecel
        }
    }
    property real settledMorphX: {
        const pad = (parent && parent.morphPad !== undefined) ? parent.morphPad : 16;
        const hPad = (parent && parent.bar && parent.bar.isHorizontal) ? Math.max(pad, 24) : pad;
        const sx = (parent && parent.targetSafeX !== undefined) ? parent.targetSafeX : (parent ? parent.x : 0);
        const sw = (parent && parent.targetSafeW !== undefined) ? parent.targetSafeW : (parent ? parent.width : 1920);
        return Math.max(sx + hPad, Math.min(sx + sw - width - hPad, morphX));
    }
    Behavior on settledMorphX {
        enabled: root.morphActive && !root.morphAnimating
        Anim { type: Anim.DefaultSpatial }
    }
    property real settledMorphY: {
        const pad = (parent && parent.morphPad !== undefined) ? parent.morphPad : 16;
        const sy = (parent && parent.targetSafeY !== undefined) ? parent.targetSafeY : (parent ? parent.y : 0);
        const sh = (parent && parent.targetSafeH !== undefined) ? parent.targetSafeH : (parent ? parent.height : 1080);
        return Math.max(sy + pad, Math.min(sy + sh - height - pad, morphY));
    }
    Behavior on settledMorphY {
        enabled: root.morphActive && !root.morphAnimating
        Anim { type: Anim.DefaultSpatial }
    }
    x: {
        if (morphActive) {
            const px = parent ? parent.x : 0;
            if (morphAnimating)
                return morphX - px;
            return Math.round(settledMorphX - px);
        }
        return slideEdge === "left"
            ? ((-implicitWidth - 10) * offsetScale + peekOffset * offsetScale)
            : (slideEdge === "right"
                ? ((parent ? parent.width : 0) - implicitWidth + (implicitWidth + 10) * offsetScale - peekOffset * offsetScale)
                : Math.round(animatedDockedX));
    }
    y: {
        if (morphActive) {
            const py = parent ? parent.y : 0;
            if (morphAnimating)
                return morphY - py;
            return Math.round(settledMorphY - py);
        }
        return slideEdge === "top"
            ? ((-implicitHeight - 10) * offsetScale + peekOffset * offsetScale)
            : (slideEdge === "bottom"
                ? ((parent ? parent.height : 0) - implicitHeight + (implicitHeight + 10) * offsetScale - peekOffset * offsetScale)
                : Math.round(animatedDockedY));
    }
    // Match QS panel: quadratic 1 - (offsetScale * offsetScale)
    property bool collisionSuppressed: false
    property real collisionFade: collisionSuppressed ? 0 : 1
    Behavior on collisionFade {
        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
    }
    opacity: morphActive ? 1.0 : (((hovered || peekOffset > 0) ? 1 : 1 - (offsetScale * offsetScale)) * collisionFade)

    Behavior on offsetScale {
        enabled: !root.morphActive
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    StyledClippingRect {
        id: morphClip
        anchors.fill: parent
        isReady: false
        Component.onCompleted: isReady = false
        radius: root.morphActive ? root.morphRadius : 0
        color: root.morphActive ? Qt.alpha(Colours.shellTintDrawer, (Colours.transparencyEnabled ? Colours.transparencyBase : 1.0) * Math.max(0, 1 - root.morphPillOpacity)) : "transparent"
        clip: root.morphActive

        Loader {
            id: content

            anchors.centerIn: parent

            asynchronous: true
            active: Config.dashboard.enabled && (root._warmedUp || root.dashboardActive || root.hovered)
            opacity: root.morphActive ? root.morphContentOpacity : 1.0
            scale: root.fitScale * (root.morphActive ? (0.82 + 0.18 * root.morphContentOpacity) : 1.0)
            transformOrigin: Item.Center

            sourceComponent: Content {
                dashboardActive: root.dashboardActive
                visibilities: root.visibilities
                dashState: root.dashState
                facePicker: root.facePicker
            }
        }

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
                    mouse.accepted = root.drawerPillMorph.handleInFlightPress("dashboard", pt.x, pt.y);
                } else {
                    mouse.accepted = false;
                }
            }
        }
    }
}
