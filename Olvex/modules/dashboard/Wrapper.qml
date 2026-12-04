
import QtQuick
import Quickshell
import Olvex
import Olvex.Config
import qs.components
import qs.components.filedialog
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

    readonly property real nonAnimHeight: (content.item as Content)?.nonAnimHeight ?? 480
    readonly property bool dashboardEnabled: Config.dashboard.enabled
    readonly property bool shouldBeActive: visibilities.dashboard && dashboardEnabled
    readonly property bool dashboardActive: root.shouldBeActive || closeGrace.running || root.visible
    readonly property bool contentReady: content.status === Loader.Ready
    property bool _warmedUp: false
    property real offsetScale: (shouldBeActive && contentReady) ? 0 : 1
    property bool hovered: false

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

    clip: true
    visible: offsetScale < 1 || (peekOffset > 0 && Config.dashboard.enabled)

    // Top margin defaults to fully hiding the panel (-implicitHeight - 10)
    // If hovered and inactive, we peek 7px by adding 17 (10 + 7) to the top margin
    property real peekOffset: (hovered && !shouldBeActive) ? 17 : 0

    Behavior on peekOffset {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    // Stabilize dimensions to prevent jitter during first load
    implicitHeight: Math.min(parent ? Math.max(320, parent.height - 24) : 1000, Math.max(480, content.implicitHeight))
    implicitWidth: Math.min(parent ? Math.max(480, parent.width - 24) : 1900, Math.max(854, content.implicitWidth))
    width: implicitWidth
    height: implicitHeight
    property real animatedDockedX: targetDockedX >= 0 ? targetDockedX : (parent ? ((parent.width - width) / 2 + centerOffsetX) : 0)
    property real animatedDockedY: targetDockedY >= 0 ? targetDockedY : (parent ? Math.max(0, (parent.height - height) / 2) : 0)
    Behavior on animatedDockedX {
        enabled: root.visible && !root.isHorizontalSlide
        Anim {
            type: Anim.DefaultSpatial
        }
    }
    Behavior on animatedDockedY {
        enabled: root.visible && root.isHorizontalSlide
        Anim {
            type: Anim.DefaultSpatial
        }
    }
    x: slideEdge === "left"
        ? ((-implicitWidth - 10) * offsetScale + peekOffset * offsetScale)
        : (slideEdge === "right"
            ? ((parent ? parent.width : 0) - implicitWidth + (implicitWidth + 10) * offsetScale - peekOffset * offsetScale)
            : animatedDockedX)
    y: slideEdge === "top"
        ? ((-implicitHeight - 10) * offsetScale + peekOffset * offsetScale)
        : (slideEdge === "bottom"
            ? ((parent ? parent.height : 0) - implicitHeight + (implicitHeight + 10) * offsetScale - peekOffset * offsetScale)
            : animatedDockedY)
    // Match QS panel: quadratic 1 - (offsetScale * offsetScale)
    property bool collisionSuppressed: false
    property real collisionFade: collisionSuppressed ? 0 : 1
    Behavior on collisionFade {
        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
    }
    opacity: ((hovered || peekOffset > 0) ? 1 : 1 - (offsetScale * offsetScale)) * collisionFade

    Behavior on offsetScale {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Loader {
        id: content

        anchors.centerIn: parent

        asynchronous: true
        active: Config.dashboard.enabled && (root._warmedUp || root.dashboardActive || root.hovered)

        sourceComponent: Content {
            dashboardActive: root.dashboardActive
            visibilities: root.visibilities
            dashState: root.dashState
            facePicker: root.facePicker
        }
    }
}
