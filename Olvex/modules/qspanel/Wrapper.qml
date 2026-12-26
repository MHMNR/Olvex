import QtQuick
import QtQuick.Window
import Quickshell
import Olvex.Config
import qs.components
import qs.services
import qs.modules.bar.popouts as BarPopouts

Item {
    id: root

    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts
    property bool slideFromLeft: false
    property real panelSpaceAbove: 0
    property real panelSpaceBelow: 0
    property real panelSpaceInward: 0
    property real horizontalStretch
    property matrix4x4 deformMatrix

    readonly property real expansionExtraTop: content.item ? content.item.expansionExtraTop : 0
    readonly property real expansionExtraBottom: content.item ? content.item.expansionExtraBottom : 0
    readonly property real expansionExtraLeft: content.item ? content.item.expansionExtraLeft : 0
    readonly property real expansionExtraRight: content.item ? content.item.expansionExtraRight : 0
    readonly property real expansionVisualExtraTop: content.item ? content.item.expansionVisualExtraTop : 0
    readonly property real expansionVisualExtraBottom: content.item ? content.item.expansionVisualExtraBottom : 0
    readonly property real expansionVisualExtraLeft: content.item ? content.item.expansionVisualExtraLeft : 0
    readonly property real expansionVisualExtraRight: content.item ? content.item.expansionVisualExtraRight : 0

    readonly property PersistentProperties props: PersistentProperties {
        property bool recordingListExpanded: false
        property string recordingConfirmDelete
        property string recordingMode
        property string recordingFps: "60"
        property bool recordingDeviceAudio: false
        property bool recordingMicAudio: false
        property string recordingQuality: "high"
        property bool recordingRegion: false
        property string recordingLastRes: ""

        property string expansionActive: ""
        property bool isTransitioning: false
        property rect expansionSource: Qt.rect(0, 0, 0, 0)
        property point expansionLocalSource: Qt.point(0, 0)
        property Item expansionSourceItem
        
        property real expansionYOffset: 40
        property real expansionBgOpacity: 0.3
        property real expansionBgBlur: 1.0
        property real expansionCardOpacity: 1.0
        property real expansionCardScale: 1.0
        property real lastKnownCardHeight: 420

        reloadableId: "utilities"
    }

    readonly property bool qspanelEnabled: Config.qspanel.enabled
    readonly property bool isSeparateMode: Boolean(Config.qspanel && Config.qspanel.panelMode === "separate")
    readonly property real outerPad: root.isSeparateMode ? 0 : Tokens.padding.large
    readonly property real _liveCardHeight: content.item ? content.item.cardContentHeight : 0
    on_LiveCardHeightChanged: {
        if (_liveCardHeight > 100)
            props.lastKnownCardHeight = _liveCardHeight;
    }
    readonly property real compactHeight: (_liveCardHeight > 100 ? _liveCardHeight : props.lastKnownCardHeight) + outerPad * 2
    readonly property bool shouldBeActive: visibilities.qspanel && qspanelEnabled && !(visibilities.powermenu && Config.powermenu.enabled)
    readonly property bool contentReady: content.status === Loader.Ready
    property bool _warmedUp: false
    property real offsetScale: (shouldBeActive && contentReady) ? 0 : 1
    property bool morphActive: false
    property bool morphAnimating: false
    property real morphX: 0
    property real morphY: 0
    property real morphW: 420
    property real morphH: 520
    property real morphRadius: 24
    property real morphTargetX: 0
    property real morphTargetY: 0
    property real morphTargetW: 420
    property real morphTargetH: 520
    property real morphStartW: 40
    property real morphStartH: 40
    property real morphPillOpacity: 0
    property real morphContentOpacity: 1.0
    property color morphPillColor: Colours.tileSurface
    property string morphOriginCorner: "bottomLeft"
    property Item morphSourceItem: null
    property var drawerPillMorph: null
    property real sidebarLerp
    readonly property bool needsKeyboard: (content.item as Content)?.needsKeyboard ?? false

    Timer {
        id: warmupTimer
        interval: 250
        running: root.qspanelEnabled && !root._warmedUp
        onTriggered: root._warmedUp = true
    }

    readonly property bool contentActive: qspanelEnabled && (root._warmedUp || root.shouldBeActive || root.hovered || root.visible)

    // Peek: when hovered while closed and secondary panel is off, slide a strip in from the right
    property bool hovered: false
    readonly property bool secondaryPanelOff: !(Config.bar.secondaryPanel?.enabled ?? true)
    property real peekOffset: (hovered && !shouldBeActive && secondaryPanelOff) ? 17 : 0

    Behavior on peekOffset {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    visible: morphActive || offsetScale < 1 || (peekOffset > 0 && Config.qspanel.enabled)
    // Slide from left or right edge, or morph from bar pill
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
            ? ((-implicitWidth - 6) * offsetScale + peekOffset * offsetScale)
            : ((parent ? parent.width - implicitWidth : 0) + (implicitWidth + 6) * offsetScale - peekOffset * offsetScale);
    }
    width: (morphActive && morphAnimating) ? morphW : implicitWidth
    implicitWidth: Math.min(parent ? Math.max(300, parent.width - 24) : Tokens.sizes.qspanel.width, Tokens.sizes.qspanel.width)
    // Fallback when not yet anchored
    implicitHeight: parent ? parent.height : ((content.item?.implicitHeight || 0) + content.anchors.margins * 2)
    property bool collisionSuppressed: false
    property real collisionFade: collisionSuppressed ? 0 : 1
    Behavior on collisionFade {
        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
    }
    opacity: morphActive ? 1.0 : (((hovered || peekOffset > 0) ? 1 : 1 - (offsetScale * offsetScale)) * collisionFade)

    states: State {
        name: "attachedToSidebar"
        when: root.visibilities.notificationcenter

        PropertyChanges {
            root.sidebarLerp: 1
        }
    }

    transitions: [
        Transition {
            from: ""

            Anim {
                property: "sidebarLerp"
                duration: Tokens.anim.durations.expressiveDefaultSpatial / 2
                easing: Tokens.anim.standardAccel
            }
        },
        Transition {
            to: ""

            Anim {
                property: "sidebarLerp"
                duration: Tokens.anim.durations.expressiveDefaultSpatial / 2
                easing: Tokens.anim.standardDecel
            }
        }
    ]

    Behavior on offsetScale {
        enabled: !root.morphActive
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    readonly property real visualExtraTop: (root.isSeparateMode || (root.morphActive && root.morphAnimating)) ? 0 : root.expansionVisualExtraTop
    readonly property real visualExtraBottom: (root.isSeparateMode || (root.morphActive && root.morphAnimating)) ? 0 : root.expansionVisualExtraBottom
    readonly property real visualExtraLeft: (root.isSeparateMode || (root.morphActive && root.morphAnimating)) ? 0 : root.expansionVisualExtraLeft
    readonly property real visualExtraRight: (root.isSeparateMode || (root.morphActive && root.morphAnimating)) ? 0 : root.expansionVisualExtraRight

    StyledRect {
        id: morphClip
        x: -root.visualExtraLeft
        y: -root.visualExtraTop
        width: parent.width + root.visualExtraLeft + root.visualExtraRight
        height: parent.height + root.visualExtraTop + root.visualExtraBottom
        isReady: false
        Component.onCompleted: isReady = false
        radius: root.morphActive ? root.morphRadius : 0
        color: {
            if (!root.morphActive)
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

            x: (root.morphActive && root.morphAnimating) ? (morphClip.width - width) / 2 : (root.outerPad + root.visualExtraLeft)
            y: (root.morphActive && root.morphAnimating) ? (morphClip.height - height) / 2 : (root.outerPad + root.visualExtraTop)
            width: Math.max(100, (root.morphActive && root.morphAnimating ? root.morphTargetW : root.width) - root.outerPad * 2)
            height: Math.max(100, (root.morphActive && root.morphAnimating ? root.morphTargetH : root.height) - root.outerPad * 2)

            asynchronous: !root.morphActive && !root.shouldBeActive
            active: root.contentActive || root.morphActive
            opacity: root.morphActive ? root.morphContentOpacity : 1.0
            scale: root.morphActive ? (0.82 + 0.18 * root.morphContentOpacity) : 1.0
            transformOrigin: Item.Center

            sourceComponent: Content {
                // Fill the loader so ColumnLayout can expand the notification tile
                width: content.width
                height: content.height
                props: root.props
                visibilities: root.visibilities
                popouts: root.popouts
                deformMatrix: root.deformMatrix
                slideFromLeft: root.slideFromLeft
                panelSpaceAbove: root.panelSpaceAbove
                panelSpaceBelow: root.panelSpaceBelow
                panelSpaceInward: root.panelSpaceInward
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
                    mouse.accepted = root.drawerPillMorph.handleInFlightPress("qspanel", pt.x, pt.y);
                } else {
                    mouse.accepted = false;
                }
            }
        }
    }

    Connections {
        target: root.visibilities
        function onQspanelChanged() {
            if (root.visibilities.qspanel) {
                root._warmedUp = true;
            } else {
                root.props.expansionActive = "";
                root.props.recordingListExpanded = false;
            }
        }
    }
}
