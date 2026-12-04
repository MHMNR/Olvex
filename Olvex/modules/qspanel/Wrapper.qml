import QtQuick
import Quickshell
import Olvex.Config
import qs.components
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

        reloadableId: "utilities"
    }

    readonly property bool qspanelEnabled: Config.qspanel.enabled
    readonly property bool isSeparateMode: Boolean(Config.qspanel && Config.qspanel.panelMode === "separate")
    readonly property real compactHeight: (content.item ? content.item.cardContentHeight : 420) + Tokens.padding.large * 2
    readonly property bool shouldBeActive: visibilities.qspanel && qspanelEnabled && !(visibilities.powermenu && Config.powermenu.enabled)
    readonly property bool contentReady: content.status === Loader.Ready
    property bool _warmedUp: false
    property real offsetScale: (shouldBeActive && contentReady) ? 0 : 1
    property real sidebarLerp
    readonly property bool needsKeyboard: (content.item as Content)?.needsKeyboard ?? false

    Timer {
        id: warmupTimer
        interval: 1200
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

    visible: offsetScale < 1 || (peekOffset > 0 && Config.qspanel.enabled)
    // Slide from left or right edge: offsetScale 1 = fully off-screen, 0 = docked
    // peekOffset pulls a thin strip into view while closed
    x: slideFromLeft
        ? ((-implicitWidth - 6) * offsetScale + peekOffset * offsetScale)
        : ((parent ? parent.width - implicitWidth : 0) + (implicitWidth + 6) * offsetScale - peekOffset * offsetScale)
    width: implicitWidth
    implicitWidth: Math.min(parent ? Math.max(300, parent.width - 24) : Tokens.sizes.qspanel.width, Tokens.sizes.qspanel.width)
    // Fallback when not yet anchored
    implicitHeight: parent ? parent.height : ((content.item?.implicitHeight || 0) + content.anchors.margins * 2)
    property bool collisionSuppressed: false
    property real collisionFade: collisionSuppressed ? 0 : 1
    Behavior on collisionFade {
        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
    }
    opacity: ((hovered || peekOffset > 0) ? 1 : 1 - (offsetScale * offsetScale)) * collisionFade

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
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Loader {
        id: content

        anchors.fill: parent
        anchors.margins: Tokens.padding.large

        asynchronous: true
        active: root.contentActive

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
