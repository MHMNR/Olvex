
import QtQuick
import Olvex.Config
import qs.components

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

    Timer {
        id: warmupTimer
        interval: 1200
        running: root.enabled && !root._warmedUp
        onTriggered: root._warmedUp = true
    }

    visible: offsetScale < 1
    x: slideFromLeft
        ? ((-implicitWidth - 6) * offsetScale)
        : ((parent ? parent.width - implicitWidth : 0) + (implicitWidth + 6) * offsetScale)
    width: implicitWidth
    readonly property real desiredHeight: (content.item ? content.item.naturalContentHeight : 220) + Tokens.padding.large * 2
    property real animatedHeight: desiredHeight
    Behavior on animatedHeight {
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
    opacity: (1 - (offsetScale * offsetScale)) * collisionFade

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
        active: root.enabled && (root._warmedUp || root.shouldBeActive || root.visible)

        sourceComponent: Content {
            width: content.width
            height: content.height
            props: root.props
            visibilities: root.visibilities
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
