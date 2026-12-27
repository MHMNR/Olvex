
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Olvex.Config
import qs.components
import qs.services

StyledRect {
    id: root
    clip: true

    required property ShellScreen screen
    required property bool fullscreen
    property var workspaceMorph: null
    property bool _wsPressed: false
    onWorkspaceMorphChanged: if (workspaceMorph) workspaceMorph.sourcePillItem = root
    readonly property bool morphActive: Boolean(root.workspaceMorph && !root.workspaceMorph.isClassicMode && (root.workspaceMorph.active || root.workspaceMorph.morphAnimating))

    opacity: morphActive ? 0.0 : 1.0
    property real pressScale: 1.0
    scale: pressScale
    transformOrigin: Item.Center

    on_WsPressedChanged: {
        if (_wsPressed) {
            wsPressReleaseAnim.stop();
            wsPressDownAnim.restart();
        } else {
            wsPressDownAnim.stop();
            wsPressReleaseAnim.restart();
        }
    }

    readonly property real _pressSpan: Math.max(40, Math.max(width, height))
    readonly property real _pressFirstTarget: Math.max(0.95, 1.0 - 4.0 / _pressSpan)
    readonly property real _pressHoldTarget: Math.max(0.91, 1.0 - 7.0 / _pressSpan)

    SequentialAnimation {
        id: wsPressDownAnim
        NumberAnimation {
            target: root
            property: "pressScale"
            to: root._pressFirstTarget
            duration: 85
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "pressScale"
            to: root._pressHoldTarget
            duration: 580
            easing.type: Easing.OutExpo
        }
    }

    NumberAnimation {
        id: wsPressReleaseAnim
        target: root
        property: "pressScale"
        to: 1.0
        duration: 240
        easing.type: Easing.OutBack
        easing.overshoot: 1.25
    }

    readonly property bool onSpecial: {
        const mon = GlobalConfig.bar.workspaces.perMonitorWorkspaces ? Hypr.monitorFor(screen) : Hypr.focusedMonitor;
        return mon && mon.lastIpcObject && mon.lastIpcObject.specialWorkspace ? mon.lastIpcObject.specialWorkspace.name !== "" : false;
    }
    readonly property int activeWsId: {
        if (GlobalConfig.bar.workspaces.perMonitorWorkspaces) {
            const mon = Hypr.monitorFor(screen);
            return mon && mon.activeWorkspace ? mon.activeWorkspace.id : 1;
        }
        return Hypr.activeWsId;
    }

    property var occupied: ({})

    function updateOccupied() {
        let changed = false;
        const next = {};
        const values = Hypr.workspaces.values || [];
        for (let i = 0; i < values.length; i++) {
            const ws = values[i];
            const hasWin = (ws && ws.lastIpcObject && ws.lastIpcObject.windows ? ws.lastIpcObject.windows : 0) > 0;
            if (ws && ws.id !== undefined)
                next[ws.id] = hasWin;
        }

        const toplevels = (Hypr.toplevels && Hypr.toplevels.values) ? Hypr.toplevels.values : [];
        for (let i = 0; i < toplevels.length; i++) {
            const t = toplevels[i];
            const wsId = (t && t.workspace) ? t.workspace.id : undefined;
            if (wsId !== undefined && wsId !== null) {
                next[wsId] = true;
            }
        }

        for (const k in next) {
            if (root.occupied[k] !== next[k]) {
                changed = true;
                break;
            }
        }
        if (!changed) {
            for (const k in root.occupied) {
                if (root.occupied[k] !== next[k]) {
                    changed = true;
                    break;
                }
            }
        }

        if (changed || Object.keys(next).length !== Object.keys(root.occupied).length) {
            root.occupied = next;
        }
    }

    Connections {
        target: Hypr.workspaces
        function onValuesChanged() {
            root.updateOccupied();
        }
    }

    Connections {
        target: Hypr
        function onToplevelUpdateCounterChanged() {
            root.updateOccupied();
        }
    }

    Component.onCompleted: {
        root.updateOccupied();
        if (workspaceMorph)
            workspaceMorph.sourcePillItem = root;
    }
    readonly property int groupOffset: Math.floor((activeWsId - 1) / Config.bar.workspaces.shown) * Config.bar.workspaces.shown

    // Debounced rather than a direct binding to hoverArea.containsMouse —
    // tolerates brief hover-loss blips (edge of the hit-region, a frame where
    // the animating layout hasn't quite caught up yet) instead of instantly
    // snapping collapsed the moment the cursor grazes outside.
    property bool expanded: false
    onExpandedChanged: if (!expanded) collapseTimer.stop()

    Timer {
        id: collapseTimer
        interval: 220
        onTriggered: root.expanded = false
    }

    // Full potential height if every slot were showing detail right now —
    // NOT the animated/springy visual height. The hover hit-region below is
    // sized off this (not off the lagging animated height) so moving the
    // cursor toward not-yet-expanded slots never outruns the hit-test area
    // mid-animation and snaps back collapsed.
    readonly property int expandedContentHeight: {
        let h = 0;
        for (let i = 0; i < wsRepeater.count; i++) {
            const item = wsRepeater.itemAt(i);
            h += item ? item.detailHeight : 0;
        }
        return h + Math.max(0, wsRepeater.count - 1) * layout.spacing;
    }

    property real blur: onSpecial ? 1 : 0

    property var bar: null
    readonly property bool isHorizontal: Boolean(bar && bar.isHorizontal)
    readonly property real pushOffset: {
        const p = (root.bar && typeof root.bar.workspacePush === "number") ? root.bar.workspacePush : 0;
        return Math.max(0, p);
    }

    readonly property real expansionDelta: {
        let baseH = 0;
        for (let i = 0; i < wsRepeater.count; i++) {
            const item = wsRepeater.itemAt(i);
            baseH += item ? (item.isCurrent ? item.detailHeight : item.collapsedHeight) : 0;
        }
        baseH += Math.max(0, wsRepeater.count - 1) * layout.spacing + Tokens.padding.small * 2;
        const mainSize = root.isHorizontal ? root.width : root.height;
        return Math.max(0, mainSize - baseH);
    }

    property real wsPulseForce: 0
    SequentialAnimation {
        id: wsPulseAnim
        NumberAnimation {
            target: root
            property: "wsPulseForce"
            from: 0
            to: 16
            duration: 110
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "wsPulseForce"
            from: 16
            to: 0
            duration: 200
            easing.type: Easing.OutCubic
        }
    }

    onActiveWsIdChanged: wsPulseAnim.restart()
    onOnSpecialChanged: wsPulseAnim.restart()

    readonly property real wsKineticImpulse: {
        const delta = (!root.onSpecial && typeof root.expansionDelta === "number" && !isNaN(root.expansionDelta)) ? root.expansionDelta : 0;
        return Math.min(24, Math.max(root.wsPulseForce, delta * 0.28));
    }

    Binding {
        target: root.bar
        property: "wsPushForce"
        value: root.wsKineticImpulse
        when: root.bar !== null
    }

    property real specialMorphProgress: root.onSpecial ? 1.0 : 0.0
    Behavior on specialMorphProgress {
        Anim { type: Anim.DefaultSpatial }
    }

    readonly property real normalMainSize: (root.isHorizontal ? layout.implicitWidth : layout.implicitHeight) + Tokens.padding.small * 2
    readonly property real targetSpecialMainSize: {
        if (!specialWs.item)
            return normalMainSize;
        const raw = (root.isHorizontal ? specialWs.item.totalContentWidth : specialWs.item.totalContentHeight) + Tokens.padding.small * 2;
        return Math.max(normalMainSize, Math.min(raw, 480));
    }
    property real liveSpecialMainSize: targetSpecialMainSize
    Behavior on liveSpecialMainSize {
        enabled: root.onSpecial && root.specialMorphProgress > 0.99
        Anim { type: Anim.FastSpatial }
    }

    readonly property real effectiveMainSize: normalMainSize + (liveSpecialMainSize - normalMainSize) * specialMorphProgress

    implicitWidth: isHorizontal ? effectiveMainSize : Tokens.sizes.bar.innerWidth
    implicitHeight: isHorizontal ? Tokens.sizes.bar.innerWidth : effectiveMainSize
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight
    width: implicitWidth
    height: implicitHeight

    color: Colours.tileSurface
    radius: Tokens.rounding.full

    transform: Translate {
        x: root.isHorizontal ? -root.pushOffset : 0
        y: root.isHorizontal ? 0 : -root.pushOffset
    }

    MouseArea {
        id: hoverArea
        x: 0
        y: 0
        width: root.isHorizontal ? ((!root.onSpecial && root.expanded) ? Math.max(parent.width, root.expandedContentHeight + Tokens.padding.small * 2) : parent.width) : parent.width
        height: root.isHorizontal ? parent.height : ((!root.onSpecial && root.expanded) ? Math.max(parent.height, root.expandedContentHeight + Tokens.padding.small * 2) : parent.height)
        hoverEnabled: !root.onSpecial
        acceptedButtons: Qt.NoButton
        propagateComposedEvents: true

        onContainsMouseChanged: {
            if (containsMouse) {
                collapseTimer.stop();
                root.expanded = true;
            } else {
                collapseTimer.restart();
            }
        }
    }

    Item {
        anchors.fill: parent
        scale: 1.0 - 0.2 * root.specialMorphProgress
        opacity: 1.0 - 0.5 * root.specialMorphProgress
        visible: !root.fullscreen

        layer.enabled: root.blur > 0
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: root.blur
            blurMax: 32
        }

        GridLayout {
            id: layout

            readonly property int spacing: Tokens.spacing.small
            columns: root.isHorizontal ? -1 : 1
            rows: root.isHorizontal ? 1 : -1
            flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
            rowSpacing: Tokens.spacing.small
            columnSpacing: Tokens.spacing.small

            x: root.isHorizontal ? Tokens.padding.small : (parent.width - width) / 2
            y: root.isHorizontal ? (parent.height - height) / 2 : Tokens.padding.small

            Repeater {
                id: wsRepeater

                model: Config.bar.workspaces.shown

                Workspace {
                    isHorizontal: root.isHorizontal
                    activeWsId: root.activeWsId
                    occupied: root.occupied
                    groupOffset: root.groupOffset
                    expanded: root.expanded
                }
            }
        }

        Loader {
            asynchronous: true
            x: 0
            y: 0
            active: Config.bar.workspaces.activeIndicator

            sourceComponent: ActiveIndicator {
                isHorizontal: root.isHorizontal
                activeWsId: root.activeWsId
                workspaces: wsRepeater
                mask: layout
                fullscreen: root.fullscreen
            }
        }

        MouseArea {
            anchors.fill: layout
            enabled: !root.onSpecial
            pressAndHoldInterval: 320
            property bool _longPressed: false

            onPressed: {
                _longPressed = false;
                root._wsPressed = true;
            }
            onReleased: root._wsPressed = false
            onCanceled: root._wsPressed = false
            onPressAndHold: {
                _longPressed = true;
                root._wsPressed = false;
                if (root.workspaceMorph && typeof root.workspaceMorph.toggle === "function")
                    root.workspaceMorph.toggle(root);
            }
            onClicked: event => {
                if (_longPressed)
                    return;
                const child = layout.childAt(event.x, event.y);
                const ws = child ? child.ws : undefined;
                if (ws !== undefined) {
                    if (Hypr.activeWsId !== ws)
                        Hypr.dispatch(`workspace ${ws}`);
                    else
                        Hypr.dispatch("togglespecialworkspace special");
                }
            }
            onWheel: wheel => {
                if (wheel.angleDelta.y > 0)
                    Hypr.dispatch("workspace r-1");
                else if (wheel.angleDelta.y < 0)
                    Hypr.dispatch("workspace r+1");
            }
        }
    }

    Loader {
        id: specialWs

        asynchronous: false

        anchors.fill: parent
        anchors.margins: Tokens.padding.small

        active: root.onSpecial || root.specialMorphProgress > 0.001
        enabled: root.onSpecial
        visible: root.specialMorphProgress > 0.001

        transformOrigin: root.isHorizontal ? Item.Left : Item.Top
        scale: 0.5 + 0.5 * root.specialMorphProgress
        opacity: root.specialMorphProgress

        sourceComponent: SpecialWorkspaces {
            screen: root.screen
            isHorizontal: root.isHorizontal
            workspaceMorph: root.workspaceMorph
            pillItem: root
        }
    }

    Behavior on blur {
        Anim {
            type: Anim.StandardSmall
        }
    }
}
