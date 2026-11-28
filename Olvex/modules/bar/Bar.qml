
import "popouts" as BarPopouts
import "components"
import "components/workspaces"
import "../olvex/bar" as OlvexBar
import QtQuick
import QtQuick.Layouts
import Quickshell
import Olvex.Config
import qs.components
import qs.services

ColumnLayout {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen
    property real workspacePush: 0
    property real wsPushForce: 0
    property real notifPushForce: 0
    property real audioPushForce: 0
    readonly property real downwardPushForce: {
        const ws = (typeof root.wsPushForce === "number" && !isNaN(root.wsPushForce)) ? root.wsPushForce : 0;
        const notif = (typeof root.notifPushForce === "number" && !isNaN(root.notifPushForce)) ? root.notifPushForce : 0;
        const audio = (typeof root.audioPushForce === "number" && !isNaN(root.audioPushForce)) ? root.audioPushForce : 0;
        return ws + notif + audio;
    }
    readonly property real cascadeForce: Math.min(22, root.downwardPushForce)
    property var mediaMorph
    property var notificationMorph
    property var audioBrightnessMorph
    readonly property int vPadding: Tokens.padding.large
    readonly property alias osIcon: osIconWrapper

    function expandMediaMorphFromPill(pill, art, controls,
                                      accent, buttonSize) {
        const morph = root.mediaMorph;
        if (!morph || !pill || pill.width <= 0 || pill.height <= 0)
            return;

        const anchor = morph.parent ?? morph;
        const pos = pill.mapToItem(anchor, 0, 0);
        const artPos = art.mapToItem(anchor, 0, 0);
        const b1 = controls.children[0].mapToItem(anchor, 0, 0);
        const b2 = controls.children[1].mapToItem(anchor, 0, 0);
        const b3 = controls.children[2].mapToItem(anchor, 0, 0);

        morph.start(
            pos.x, pos.y, pill.width, pill.height, accent,
            artPos.x - pos.x, artPos.y - pos.y, art.width, art.height,
            b1.x - pos.x, b1.y - pos.y,
            b2.x - pos.x, b2.y - pos.y,
            b3.x - pos.x, b3.y - pos.y,
            buttonSize
        );
    }

    function expandNotificationMorphFromPill(pill, iconItem, contentItem, notifData) {
        const morph = root.notificationMorph;
        if (!morph || !pill || pill.width <= 0 || pill.height <= 0)
            return;

        const anchor = morph.parent ?? morph;
        const pos = pill.mapToItem(anchor, 0, 0);
        const iconPos = iconItem ? iconItem.mapToItem(anchor, 0, 0) : pos;
        const iW = iconItem ? iconItem.width : pill.width;
        const iH = iconItem ? iconItem.height : pill.height;

        morph.start(
            pos.x, pos.y, pill.width, pill.height,
            iconPos.x - pos.x, iconPos.y - pos.y, iW, iH,
            notifData
        );
    }

    function expandAudioBrightnessMorphFromPill(pill, iconItem, metric) {
        const morph = root.audioBrightnessMorph;
        if (!morph || !pill || pill.width <= 0 || pill.height <= 0)
            return;

        const anchor = morph.parent ?? morph;
        const pos = pill.mapToItem(anchor, 0, 0);
        const iconPos = iconItem ? iconItem.mapToItem(anchor, 0, 0) : pos;
        const iW = iconItem ? iconItem.width : pill.width;
        const iH = iconItem ? iconItem.height : pill.height;

        morph.start(
            pos.x, pos.y, pill.width, pill.height,
            iconPos.x - pos.x, iconPos.y - pos.y, iW, iH,
            metric
        );
    }
    // OS/launcher icon is pinned to the bar bottom — never part of reorderable entries.
    readonly property var barEntries: (Config.bar.entries ?? []).filter(entry => entry && entry.id !== "logo")

    readonly property bool isMusicMode: {
        if (Notifs.hasBarNotif)
            return false;
        for (let i = 0; i < repeater.count; i++) {
            const loader = repeater.itemAt(i);
            if (loader && loader.enabled && loader.id === "activeWindow") {
                const aw = loader.item;
                return aw ? (aw.playerActive || aw.isMusicClosing) : false;
            }
        }
        return false;
    }

    function getElementKineticShift(elementId, isSubElement) {
        const force = (typeof root.cascadeForce === "number" && !isNaN(root.cascadeForce)) ? root.cascadeForce : 0;
        if (force <= 0) return 0;

        let order = 0;
        let foundAw = false;
        if (!repeater) return 0;

        for (let i = 0; i < repeater.count; i++) {
            const it = repeater.itemAt(i);
            if (!it) continue;
            if (it.id === "activeWindow") {
                foundAw = true;
                continue;
            }
            if (foundAw && it.visible && it.width > 0 && it.height > 0) {
                if (it.id === elementId) {
                    if (elementId === "systemPill") {
                        const idx = isSubElement ? (order + 1) : order;
                        return force * 0.50 * Math.pow(0.72, idx);
                    }
                    return force * 0.50 * Math.pow(0.72, order);
                }
                if (it.id === "systemPill") {
                    order += 2;
                } else {
                    order += 1;
                }
            }
        }

        if (elementId === "osIcon") {
            return force * 0.50 * Math.pow(0.72, order);
        }
        return 0;
    }

    function closeTray() {
        if (popouts.hasCurrent && !popouts.currentName.startsWith("traymenu")) {
            popouts.hasCurrent = false;
        }
    }

    function checkPopout(y) {
        if (popouts.hasCurrent && popouts.currentName.startsWith("traymenu"))
            return;

        const ch = childAt(width / 2, y) as WrappedLoader;

        if (ch && ch.id !== "tray")
            closeTray();
    }

    function handleWheel(y, angleDelta) {
        const ch = childAt(width / 2, y) as WrappedLoader;
        if (ch && ch.id === "workspaces" && Config.bar.scrollActions.workspaces) {
            // Workspace scroll
            const mon = (GlobalConfig.bar.workspaces.perMonitorWorkspaces ? Hypr.monitorFor(screen) : Hypr.focusedMonitor);
            const specialWs = (mon && mon.lastIpcObject && mon.lastIpcObject.specialWorkspace) ? mon.lastIpcObject.specialWorkspace.name : "";
            if (specialWs && specialWs.length > 0)
                Hypr.dispatch(`togglespecialworkspace ${specialWs.slice(8)}`);
            else if (angleDelta.y < 0 || (GlobalConfig.bar.workspaces.perMonitorWorkspaces ? (mon && mon.activeWorkspace ? mon.activeWorkspace.id : 1) : Hypr.activeWsId) > 1)
                Hypr.dispatch(`workspace r${angleDelta.y > 0 ? "-" : "+"}1`);
        } else if (y < height / 2 && Config.bar.scrollActions.brightness) {
            // Brightness scroll on top half (top corner / top region)
            const monitor = Brightness.getMonitorForScreen(screen);
            if (angleDelta.y > 0)
                monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
            else if (angleDelta.y < 0)
                monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
        } else if (Config.bar.scrollActions.volume) {
            // Sound / Volume scroll on bottom half (bottom corner / bottom region)
            if (angleDelta.y > 0)
                Audio.incrementVolume();
            else if (angleDelta.y < 0)
                Audio.decrementVolume();
        }
    }

    spacing: Tokens.spacing.normal

    Repeater {
        id: repeater

        model: root.barEntries

        DelegateChooser {
            role: "id"

            DelegateChoice {
                roleValue: "spacer"
                delegate: WrappedLoader {
                    visible: false
                    Layout.fillHeight: false
                    active: false
                }
            }
            DelegateChoice {
                roleValue: "workspaces"
                delegate: WrappedLoader {
                    sourceComponent: Workspaces {
                        bar: root
                        screen: root.screen
                        fullscreen: root.fullscreen
                    }
                }
            }
            DelegateChoice {
                roleValue: "activeWindow"
                delegate: WrappedLoader {
                    visible: !root.fullscreen
                    Layout.fillHeight: true
                    Layout.minimumHeight: 64
                    sourceComponent: ActiveWindow {
                        bar: root
                        monitor: Brightness.getMonitorForScreen(root.screen)
                    }
                }
            }
            DelegateChoice {
                roleValue: "tray"
                delegate: WrappedLoader {
                    visible: !root.fullscreen && (TrayService.hasItems || (item && item.implicitHeight > 0.5))
                    sourceComponent: Tray {
                        bar: root
                        popouts: root.popouts
                    }
                }
            }

            DelegateChoice {
                roleValue: "clock"
                delegate: WrappedLoader {
                    visible: !root.fullscreen
                    sourceComponent: Clock {}
                }
            }
            DelegateChoice {
                roleValue: "systemPill"
                delegate: WrappedLoader {
                    visible: !root.fullscreen
                    sourceComponent: Item {
                        id: sysPillContainer
                        implicitWidth: Tokens.sizes.bar.innerWidth
                        implicitHeight: netSpeedWidget.implicitHeight + Tokens.spacing.normal + statusIcons.implicitHeight

                        readonly property alias item: statusIcons.items
                        readonly property alias statusIcons: statusIcons
                        readonly property alias netSpeedWidget: netSpeedWidget

                        readonly property real innerKineticShift: {
                            const netShift = root.getElementKineticShift("systemPill", false);
                            const statusShift = root.getElementKineticShift("systemPill", true);
                            return statusShift - netShift;
                        }
                        property real animatedInnerShift: innerKineticShift
                        Behavior on animatedInnerShift {
                            NumberAnimation {
                                duration: 260
                                easing.type: Easing.OutCubic
                            }
                        }

                        OlvexBar.NetSpeedWidget {
                            id: netSpeedWidget
                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        StatusIcons {
                            id: statusIcons
                            anchors.top: netSpeedWidget.bottom
                            anchors.topMargin: Tokens.spacing.normal
                            anchors.horizontalCenter: parent.horizontalCenter

                            transform: Translate {
                                y: sysPillContainer.animatedInnerShift
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                onClicked: {
                                    if (root.visibilities) {
                                        root.visibilities.qspanel = !root.visibilities.qspanel;
                                    }
                                }
                            }
                        }
                    }
                }
            }
            DelegateChoice {
                roleValue: "power"
                delegate: WrappedLoader {
                    // Force disable power button completely
                    active: false
                    visible: false
                    width: 0
                    height: 0
                }
            }
        }
    }

    component WrappedLoader: Loader {
        id: wrapperItem
        required enabled
        required property string id
        required property int index

        function findFirstEnabled() {
            const count = repeater.count;
            for (let i = 0; i < count; i++) {
                const item = repeater.itemAt(i);
                if (item && item.enabled)
                    return item;
            }
            return null;
        }

        asynchronous: true
        Layout.alignment: Qt.AlignHCenter

        // Top padding on first entry; bottom padding is on the hardcoded OsIcon below.
        Layout.topMargin: findFirstEnabled() === this ? root.vPadding : 0

        visible: enabled
        active: enabled

        readonly property real kineticShiftY: {
            if (wrapperItem.id === "workspaces" || wrapperItem.id === "activeWindow" || wrapperItem.id === "spacer")
                return 0;
            return root.getElementKineticShift(wrapperItem.id, false);
        }

        property real animatedShiftY: kineticShiftY
        Behavior on animatedShiftY {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }

        readonly property int cascadeDelay: {
            const bottomUp = LockState.lastUnlockedStyle === "unified-dock" || LockState.lastUnlockedStyle === "command-bar";
            const idx = bottomUp ? Math.max(0, root.barEntries.length - 1 - wrapperItem.index) : wrapperItem.index;
            return idx * 14;
        }

        property real entryXOffset: -24
        opacity: 0
        scale: 1.0
        transform: [
            Translate { x: wrapperItem.entryXOffset },
            Translate { y: wrapperItem.animatedShiftY }
        ]

        Component.onCompleted: {
            if (enabled) {
                entryAnim.start();
            }
        }

        Connections {
            target: LockState
            function onLockedChanged() {
                if (LockState.locked) {
                    entryAnim.stop();
                    wrapperItem.entryXOffset = 0;
                    wrapperItem.scale = 0.94;
                    wrapperItem.opacity = 0;
                }
            }
            function onDesktopReveal(style, originNorm) {
                if (wrapperItem.enabled) {
                    entryAnim.stop();
                    wrapperItem.entryXOffset = 0;
                    wrapperItem.scale = 0.94;
                    wrapperItem.opacity = 0;
                    entryAnim.restart();
                }
            }
        }

        SequentialAnimation {
            id: entryAnim
            PauseAnimation { duration: wrapperItem.cascadeDelay }
            ParallelAnimation {
                NumberAnimation {
                    target: wrapperItem
                    property: "entryXOffset"
                    to: 0
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: wrapperItem
                    property: "scale"
                    to: 1.0
                    duration: 380
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: wrapperItem
                    property: "opacity"
                    to: 1
                    duration: 380
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1, 1]
                }
            }
        }
    }

    Item {
        id: osIconWrapper
        Layout.alignment: Qt.AlignHCenter
        Layout.bottomMargin: root.vPadding
        implicitWidth: osIconLoader.implicitWidth
        implicitHeight: osIconLoader.implicitHeight

        readonly property real kineticShiftY: root.getElementKineticShift("osIcon", false)
        property real animatedShiftY: kineticShiftY
        Behavior on animatedShiftY {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }

        readonly property int cascadeDelay: {
            const bottomUp = LockState.lastUnlockedStyle === "unified-dock" || LockState.lastUnlockedStyle === "command-bar";
            return bottomUp ? 0 : (root.barEntries.length * 14);
        }

        property real entryXOffset: -24
        opacity: 0
        scale: 1.0
        transform: [
            Translate { x: osIconWrapper.entryXOffset },
            Translate { y: osIconWrapper.animatedShiftY }
        ]

        Component.onCompleted: {
            entryAnim.start();
        }

        Connections {
            target: LockState
            function onLockedChanged() {
                if (LockState.locked) {
                    entryAnim.stop();
                    osIconWrapper.entryXOffset = 0;
                    osIconWrapper.scale = 0.94;
                    osIconWrapper.opacity = 0;
                }
            }
            function onDesktopReveal(style, originNorm) {
                entryAnim.stop();
                osIconWrapper.entryXOffset = 0;
                osIconWrapper.scale = 0.94;
                osIconWrapper.opacity = 0;
                entryAnim.restart();
            }
        }

        SequentialAnimation {
            id: entryAnim
            PauseAnimation { duration: osIconWrapper.cascadeDelay }
            ParallelAnimation {
                NumberAnimation {
                    target: osIconWrapper
                    property: "entryXOffset"
                    to: 0
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
                NumberAnimation {
                    target: osIconWrapper
                    property: "scale"
                    to: 1.0
                    duration: 380
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1, 1]
                }
                NumberAnimation {
                    target: osIconWrapper
                    property: "opacity"
                    to: 1
                    duration: 380
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1, 1]
                }
            }
        }

        Loader {
            id: osIconLoader

            anchors.centerIn: parent
            asynchronous: true
            sourceComponent: OsIcon {
                visibilities: root.visibilities
            }
        }
    }
}
