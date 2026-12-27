
import "popouts" as BarPopouts
import "components"
import "components/workspaces"
import "../olvex/bar" as OlvexBar
import QtQuick
import QtQuick.Layouts
import Quickshell
import Olvex.Config
import qs.components
import qs.components.controls as Controls
import qs.services

GridLayout {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen
    property string position: "left"
    property bool isHorizontal: false
    readonly property int tooltipSide: position === "right" ? Controls.Tooltip.Left : (position === "top" ? Controls.Tooltip.Bottom : (position === "bottom" ? Controls.Tooltip.Top : Controls.Tooltip.Right))

    columns: isHorizontal ? -1 : 1
    rows: isHorizontal ? 1 : -1
    flow: isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
    rowSpacing: Tokens.spacing.normal
    columnSpacing: Tokens.spacing.normal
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
    property var trayMorph
    property var workspaceMorph
    property var drawerPillMorph
    property Item clockPillItem: null
    property Item statusPillItem: null
    property Item notifPillItem: null
    readonly property int vPadding: Tokens.padding.large
    readonly property alias osIcon: osIconWrapper

    function getPillRect(drawerName, targetItem) {
        const anchor = targetItem ?? root;
        let pill = null;
        if (drawerName === "launcher")
            pill = osIconWrapper;
        else if (drawerName === "dashboard")
            pill = clockPillItem;
        else if (drawerName === "qspanel")
            pill = statusPillItem;
        else if (drawerName === "notificationcenter")
            pill = notifPillItem;
        if (pill && pill.width > 0 && pill.height > 0) {
            const p = pill.mapToItem(anchor, 0, 0);
            const p2 = pill.mapToItem(anchor, pill.width, pill.height);
            const s = (typeof pill.scale === "number" && pill.scale > 0.01) ? pill.scale : 1.0;
            const cx = (p.x + p2.x) * 0.5;
            const cy = (p.y + p2.y) * 0.5;
            const w = Math.max(1, (p2.x - p.x) / s);
            const h = Math.max(1, (p2.y - p.y) / s);
            return {
                x: cx - w * 0.5,
                y: cy - h * 0.5,
                w: w,
                h: h,
                radius: Tokens.rounding.full,
                color: (pill.color !== undefined) ? pill.color : Colours.tileSurface,
                item: pill
            };
        }
        return null;
    }

    function expandMediaMorphFromPill(pill, art, controls,
                                      accent, buttonSize) {
        const morph = root.mediaMorph;
        if (!morph || !pill || pill.width <= 0 || pill.height <= 0)
            return;

        const anchor = morph.parent ?? morph;
        const pos = pill.mapToItem(anchor, 0, 0);
        const pos2 = pill.mapToItem(anchor, pill.width, pill.height);
        const liveW = Math.max(1, pos2.x - pos.x);
        const liveH = Math.max(1, pos2.y - pos.y);
        const sx = liveW / Math.max(1, pill.width);
        const sy = liveH / Math.max(1, pill.height);
        const artPos = art.mapToItem(anchor, 0, 0);
        const b1 = controls.children[0].mapToItem(anchor, 0, 0);
        const b2 = controls.children[1].mapToItem(anchor, 0, 0);
        const b3 = controls.children[2].mapToItem(anchor, 0, 0);

        morph.start(
            pos.x, pos.y, liveW, liveH, accent,
            artPos.x - pos.x, artPos.y - pos.y, art.width * sx, art.height * sy,
            b1.x - pos.x, b1.y - pos.y,
            b2.x - pos.x, b2.y - pos.y,
            b3.x - pos.x, b3.y - pos.y,
            buttonSize * sx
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
            notifData, pill, iconItem
        );
    }

    function expandAudioBrightnessMorphFromPill(pill, iconItem, metric) {
        const morph = root.audioBrightnessMorph;
        if (!morph || !pill || pill.width <= 0 || pill.height <= 0)
            return;

        if ((!morph.active || morph.phase === "closing") && root.visibilities && root.visibilities.qspanel)
            root.visibilities.qspanel = false;

        const anchor = morph.parent ?? morph;
        const pos = pill.mapToItem(anchor, 0, 0);
        const pos2 = pill.mapToItem(anchor, pill.width, pill.height);
        const launchW = Math.max(1, pos2.x - pos.x);
        const launchH = Math.max(1, pos2.y - pos.y);
        const restX = (pos.x + pos2.x - pill.width) * 0.5;
        const restY = (pos.y + pos2.y - pill.height) * 0.5;
        const iconPos = iconItem ? iconItem.mapToItem(anchor, 0, 0) : pos;
        const iW = iconItem ? iconItem.width : pill.width;
        const iH = iconItem ? iconItem.height : pill.height;

        morph.start(
            restX, restY, pill.width, pill.height,
            iconPos.x - pos.x, iconPos.y - pos.y, iW, iH,
            metric,
            pos.x, pos.y, launchW, launchH
        );
    }
    // OS/launcher icon is pinned to the bar bottom — never part of reorderable entries.
    readonly property var barEntries: (Config.bar.entries ?? []).filter(entry => entry && entry.id !== "logo" && entry.id !== "spacer" && entry.id !== "power")

    readonly property int visibleEntryCount: {
        let count = 0;
        for (let i = 0; i < repeater.count; i++) {
            const it = repeater.itemAt(i);
            if (it && it.visible)
                count += 1;
        }
        return count;
    }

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
                    return force * 0.50 * Math.pow(0.72, order);
                }
                order += 1;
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

    function toggleTrayMorph(pill) {
        if (!pill || !root.trayMorph || typeof root.trayMorph.toggle !== "function")
            return;
        if (popouts.hasCurrent)
            popouts.hasCurrent = false;
        if (audioBrightnessMorph && audioBrightnessMorph.active && !audioBrightnessMorph.closingDown)
            audioBrightnessMorph.collapse();
        root.trayMorph.toggle(pill);
    }

    function hasItemAt(posX, posY) {
        for (let i = 0; i < repeater.count; i++) {
            const it = repeater.itemAt(i);
            if (!it || !it.visible || it.width <= 0 || it.height <= 0)
                continue;
            if (it.id === "activeWindow" && !it.item)
                continue;
            const pt = it.mapToItem(root, 0, 0);
            if (posX >= pt.x && posX <= pt.x + it.width && posY >= pt.y && posY <= pt.y + it.height) {
                if (it.id === "activeWindow") {
                    if (!it.item || !it.item.hasPillAt)
                        return false;
                    const lp = it.item.mapFromItem(root, posX, posY);
                    return it.item.hasPillAt(lp.x, lp.y);
                }
                return true;
            }
        }
        if (osIconWrapper.visible && osIconWrapper.width > 0 && osIconWrapper.height > 0) {
            const op = osIconWrapper.mapToItem(root, 0, 0);
            if (posX >= op.x && posX <= op.x + osIconWrapper.width && posY >= op.y && posY <= op.y + osIconWrapper.height)
                return true;
        }
        return false;
    }

    function checkPopout(pos) {
        if (popouts.hasCurrent && popouts.currentName.startsWith("traymenu"))
            return;

        const ch = childAt(root.isHorizontal ? pos : width / 2, root.isHorizontal ? height / 2 : pos) as WrappedLoader;

        if (ch && ch.id !== "tray")
            closeTray();
    }

    function handleWheel(pos, angleDelta) {
        const ch = childAt(root.isHorizontal ? pos : width / 2, root.isHorizontal ? height / 2 : pos) as WrappedLoader;
        const span = root.isHorizontal ? width : height;
        if (ch && ch.id === "workspaces" && Config.bar.scrollActions.workspaces) {
            // Workspace scroll
            const mon = (GlobalConfig.bar.workspaces.perMonitorWorkspaces ? Hypr.monitorFor(screen) : Hypr.focusedMonitor);
            const specialWs = (mon && mon.lastIpcObject && mon.lastIpcObject.specialWorkspace) ? mon.lastIpcObject.specialWorkspace.name : "";
            if (specialWs && specialWs.length > 0) {
                const defaultSpecials = ["special", "music", "communication", "sysmon", "todo"];
                const names = defaultSpecials.slice();
                const liveWs = Hypr.workspaces.values || [];
                for (let i = 0; i < liveWs.length; i++) {
                    const w = liveWs[i];
                    if (!w || !w.name || !w.name.startsWith("special:"))
                        continue;
                    if (GlobalConfig.bar.workspaces.perMonitorWorkspaces && w.monitor !== mon)
                        continue;
                    const shortName = w.name.slice(8);
                    if (shortName && names.indexOf(shortName) === -1)
                        names.push(shortName);
                }
                const curShort = specialWs.startsWith("special:") ? specialWs.slice(8) : specialWs;
                const idx = names.indexOf(curShort);
                const step = angleDelta.y > 0 ? -1 : 1;
                const nextIdx = ((idx < 0 ? 0 : idx) + step + names.length) % names.length;
                if (names[nextIdx] !== curShort)
                    Hypr.dispatch(`togglespecialworkspace ${names[nextIdx]}`);
            }
            else if (angleDelta.y < 0 || (GlobalConfig.bar.workspaces.perMonitorWorkspaces ? (mon && mon.activeWorkspace ? mon.activeWorkspace.id : 1) : Hypr.activeWsId) > 1)
                Hypr.dispatch(`workspace r${angleDelta.y > 0 ? "-" : "+"}1`);
        } else if (pos < span / 2 && Config.bar.scrollActions.brightness) {
            // Brightness scroll on first half
            const monitor = Brightness.getMonitorForScreen(screen);
            if (angleDelta.y > 0)
                monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
            else if (angleDelta.y < 0)
                monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
        } else if (Config.bar.scrollActions.volume) {
            // Sound / Volume scroll on second half
            if (angleDelta.y > 0)
                Audio.incrementVolume();
            else if (angleDelta.y < 0)
                Audio.decrementVolume();
        }
    }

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
                    Layout.fillWidth: false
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
                        workspaceMorph: root.workspaceMorph
                    }
                }
            }
            DelegateChoice {
                roleValue: "activeWindow"
                delegate: WrappedLoader {
                    visible: !root.fullscreen
                    Layout.fillHeight: !root.isHorizontal
                    Layout.fillWidth: root.isHorizontal
                    Layout.minimumHeight: root.isHorizontal ? Tokens.sizes.bar.innerWidth : 64
                    Layout.minimumWidth: root.isHorizontal ? 64 : Tokens.sizes.bar.innerWidth
                    sourceComponent: ActiveWindow {
                        bar: root
                        monitor: Brightness.getMonitorForScreen(root.screen)
                    }
                }
            }
            DelegateChoice {
                roleValue: "tray"
                delegate: WrappedLoader {
                    visible: !root.fullscreen && (TrayService.hasItems || (item && (root.isHorizontal ? item.implicitWidth : item.implicitHeight) > 0.5))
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
                    sourceComponent: StyledRect {
                        id: clockPillContainer

                        readonly property bool showBg: ((Config.bar ? Config.bar.clock.background : GlobalConfig.bar.clock.background) ?? true) || netSpeedWidget.visible

                        implicitWidth: root.isHorizontal ? (clockPillLayout.implicitWidth + Tokens.padding.normal * 2) : Tokens.sizes.bar.innerWidth
                        implicitHeight: root.isHorizontal ? Tokens.sizes.bar.innerWidth : (clockPillLayout.implicitHeight + Tokens.padding.normal * 2)

                        color: showBg ? Colours.tileSurface : "transparent"
                        radius: Tokens.rounding.full
                        border.width: 0
                        border.color: "transparent"
                        transformOrigin: Item.Center
                        property real pressScale: 1.0
                        readonly property real _pressSpan: Math.max(40, Math.max(width, height))
                        readonly property real _pressFirstTarget: Math.max(0.95, 1.0 - 4.0 / _pressSpan)
                        readonly property real _pressHoldTarget: Math.max(0.91, 1.0 - 7.0 / _pressSpan)
                        scale: pressScale
                        opacity: (root.drawerPillMorph && root.drawerPillMorph.isPillHidden("dashboard")) ? 0 : 1
                        Component.onCompleted: root.clockPillItem = clockPillContainer

                        SequentialAnimation {
                            id: clockPressDownAnim
                            NumberAnimation {
                                target: clockPillContainer
                                property: "pressScale"
                                to: clockPillContainer._pressFirstTarget
                                duration: 85
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: clockPillContainer
                                property: "pressScale"
                                to: clockPillContainer._pressHoldTarget
                                duration: 580
                                easing.type: Easing.OutExpo
                            }
                        }

                        NumberAnimation {
                            id: clockPressReleaseAnim
                            target: clockPillContainer
                            property: "pressScale"
                            to: 1.0
                            duration: 240
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.25
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: Colours.palette.m3onSurface
                            opacity: clockPillHover.pressed ? 0.14 : (clockPillHover.containsMouse ? 0.08 : 0)
                            visible: clockPillContainer.showBg && opacity > 0.001
                            border.width: 0
                            border.color: "transparent"
                            antialiasing: true
                            smooth: true

                            Behavior on opacity {
                                NumberAnimation { duration: 120 }
                            }
                        }

                        MouseArea {
                            id: clockPillHover
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.PointingHandCursor
                            onPressedChanged: {
                                if (pressed) {
                                    clockPressReleaseAnim.stop();
                                    clockPressDownAnim.restart();
                                } else {
                                    clockPressDownAnim.stop();
                                    clockPressReleaseAnim.restart();
                                }
                            }
                            onClicked: {
                                if (root.drawerPillMorph && root.drawerPillMorph.morphEnabled) {
                                    clockPressDownAnim.stop();
                                    clockPressReleaseAnim.stop();
                                    clockPillContainer.pressScale = 1.0;
                                    root.drawerPillMorph.toggle("dashboard", clockPillContainer, clockPillContainer.radius, Colours.tileSurface);
                                    return;
                                }
                                const vis = root.visibilities ?? Visibilities.getForActive();
                                if (vis)
                                    vis.dashboard = !vis.dashboard;
                            }
                        }

                        Controls.Tooltip {
                            target: clockPillHover
                            side: root.tooltipSide
                            text: Time.format("dddd, MMMM d, yyyy")
                        }

                        GridLayout {
                            id: clockPillLayout

                            anchors.centerIn: parent
                            columns: root.isHorizontal ? -1 : 1
                            rows: root.isHorizontal ? 1 : -1
                            flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
                            rowSpacing: Tokens.spacing.small
                            columnSpacing: Tokens.spacing.small

                            OlvexBar.NetSpeedWidget {
                                id: netSpeedWidget
                                bar: root
                                embedded: true
                                Layout.alignment: Qt.AlignCenter
                            }

                            Rectangle {
                                visible: netSpeedWidget.visible
                                Layout.alignment: Qt.AlignCenter
                                Layout.preferredWidth: root.isHorizontal ? 1 : 22
                                Layout.preferredHeight: root.isHorizontal ? 20 : 1
                                implicitWidth: Layout.preferredWidth
                                implicitHeight: Layout.preferredHeight
                                radius: 1
                                color: Qt.alpha(Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant, Colours.light ? 0.35 : 0.22)
                            }

                            Clock {
                                id: clockWidget
                                bar: root
                                embedded: true
                                Layout.alignment: Qt.AlignCenter
                            }
                        }
                    }
                }
            }
            DelegateChoice {
                roleValue: "systemPill"
                delegate: WrappedLoader {
                    visible: !root.fullscreen
                    sourceComponent: StatusIcons {
                        id: statusIcons
                        bar: root
                        transformOrigin: Item.Center
                        property real pressScale: 1.0
                        readonly property real _pressSpan: Math.max(40, Math.max(width, height))
                        readonly property real _pressFirstTarget: Math.max(0.95, 1.0 - 4.0 / _pressSpan)
                        readonly property real _pressHoldTarget: Math.max(0.91, 1.0 - 7.0 / _pressSpan)
                        scale: pressScale
                        opacity: (root.drawerPillMorph && root.drawerPillMorph.isPillHidden("qspanel")) ? 0 : 1
                        Component.onCompleted: root.statusPillItem = statusIcons

                        SequentialAnimation {
                            id: qsPressDownAnim
                            NumberAnimation {
                                target: statusIcons
                                property: "pressScale"
                                to: statusIcons._pressFirstTarget
                                duration: 85
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: statusIcons
                                property: "pressScale"
                                to: statusIcons._pressHoldTarget
                                duration: 580
                                easing.type: Easing.OutExpo
                            }
                        }

                        NumberAnimation {
                            id: qsPressReleaseAnim
                            target: statusIcons
                            property: "pressScale"
                            to: 1.0
                            duration: 240
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.25
                        }

                        HoverHandler {
                            id: qsPillHover
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: Colours.palette.m3onSurface
                            opacity: statusIcons.hiddenByNotifMorph ? 0 : (qsPillMouse.pressed ? 0.14 : (qsPillHover.hovered ? 0.08 : 0))
                            visible: opacity > 0.001
                            border.width: 0
                            border.color: "transparent"
                            antialiasing: true
                            smooth: true

                            Behavior on opacity {
                                NumberAnimation { duration: 120 }
                            }
                        }

                        MouseArea {
                            id: qsPillMouse
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.PointingHandCursor
                            onPressedChanged: {
                                if (pressed) {
                                    qsPressReleaseAnim.stop();
                                    qsPressDownAnim.restart();
                                } else {
                                    qsPressDownAnim.stop();
                                    qsPressReleaseAnim.restart();
                                }
                            }
                            onClicked: {
                                if (root.drawerPillMorph && root.drawerPillMorph.morphEnabled) {
                                    qsPressDownAnim.stop();
                                    qsPressReleaseAnim.stop();
                                    statusIcons.pressScale = 1.0;
                                    root.drawerPillMorph.toggle("qspanel", statusIcons, statusIcons.radius, Colours.tileSurface);
                                    return;
                                }
                                if (root.visibilities) {
                                    root.visibilities.qspanel = !root.visibilities.qspanel;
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

        function findLastEnabled() {
            for (let i = repeater.count - 1; i >= 0; i--) {
                const item = repeater.itemAt(i);
                if (item && item.enabled)
                    return item;
            }
            return null;
        }

        readonly property int visibleSlot: {
            let slot = 0;
            for (let i = 0; i < wrapperItem.index; i++) {
                const it = repeater.itemAt(i);
                if (it && it.visible)
                    slot += 1;
            }
            return slot;
        }

        asynchronous: true
        Layout.row: root.isHorizontal ? 0 : (wrapperItem.visible ? wrapperItem.visibleSlot : (repeater.count + 1 + wrapperItem.index))
        Layout.column: root.isHorizontal ? (wrapperItem.visible ? (wrapperItem.visibleSlot + 1) : (repeater.count + 2 + wrapperItem.index)) : 0
        Layout.alignment: root.isHorizontal ? Qt.AlignVCenter : Qt.AlignHCenter

        // Vertical: start padding on first entry, bottom padding on OsIcon.
        // Horizontal: left padding on OsIcon (col 0), right padding on last entry.
        Layout.topMargin: !root.isHorizontal && findFirstEnabled() === this ? root.vPadding : 0
        Layout.leftMargin: 0
        Layout.rightMargin: root.isHorizontal && findLastEnabled() === this ? root.vPadding : 0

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

        property real entryXOffset: 0
        opacity: 0
        scale: 1.0
        transform: [
            Translate {
                x: root.isHorizontal ? wrapperItem.animatedShiftY : wrapperItem.entryXOffset
                y: root.isHorizontal ? wrapperItem.entryXOffset : wrapperItem.animatedShiftY
            }
        ]

        Component.onCompleted: {
            if (enabled) {
                entryXOffset = root.isHorizontal ? (root.position === "bottom" ? 24 : -24) : (root.position === "right" ? 24 : -24);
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
        Layout.row: root.isHorizontal ? 0 : root.visibleEntryCount
        Layout.column: 0
        Layout.alignment: root.isHorizontal ? Qt.AlignVCenter : Qt.AlignHCenter
        Layout.bottomMargin: !root.isHorizontal ? root.vPadding : 0
        Layout.leftMargin: root.isHorizontal ? root.vPadding : 0
        Layout.rightMargin: 0
        implicitWidth: osIconLoader.implicitWidth
        implicitHeight: osIconLoader.implicitHeight

        readonly property real kineticShiftY: root.isHorizontal ? 0 : root.getElementKineticShift("osIcon", false)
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

        property real entryXOffset: 0
        opacity: 0
        scale: 1.0
        transform: [
            Translate {
                x: root.isHorizontal ? osIconWrapper.animatedShiftY : osIconWrapper.entryXOffset
                y: root.isHorizontal ? osIconWrapper.entryXOffset : osIconWrapper.animatedShiftY
            }
        ]

        Component.onCompleted: {
            entryXOffset = root.isHorizontal ? (root.position === "bottom" ? 24 : -24) : (root.position === "right" ? 24 : -24);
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
                bar: root
                visibilities: root.visibilities
            }
        }
    }
}
