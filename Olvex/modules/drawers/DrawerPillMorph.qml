import QtQuick
import Olvex.Config
import qs.components
import qs.services

// True physical container-transform controller: morphs the real bar pill directly
// into the real drawer item (and back) next to the pill, matching M3 Expressive motion.
Item {
    id: root

    required property var panels
    required property var bar
    required property DrawerVisibilities visibilities
    required property real drawerRounding

    anchors.fill: parent
    z: 55

    property string activeDrawer: ""
    property Item activeTarget: null
    property string phase: "idle" // "idle" | "opening" | "closing"
    property int animGeneration: 0
    property int _runningGen: 0
    property bool isInterrupt: false
    readonly property bool animating: phase !== "idle"
    readonly property bool morphEnabled: ((GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle) ? String(GlobalConfig.appearance.anim.drawerStyle) : "morph") === "morph"
        && ((GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations) ? GlobalConfig.appearance.anim.durations.scale > 0.0 : true)

    readonly property real speedScale: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations)
        ? Math.max(0.05, GlobalConfig.appearance.anim.durations.scale)
        : 1.0
    readonly property int openDur: Math.max(1, Math.round(420 * speedScale))
    readonly property int closeDur: Math.max(1, Math.round(320 * speedScale))
    readonly property var openCurve: [0.32, 1.07, 0.36, 1.015, 1.0, 1.0]
    readonly property var closeCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]

    // Map<string, bool> tracking drawers opened from their bar pill
    property var openedFromPill: ({})

    property real targetX: 0
    property real targetY: 0
    property real targetW: 630
    property real targetH: 590
    property real targetR: drawerRounding

    function drawerFor(name) {
        if (!panels)
            return null;
        if (name === "launcher")
            return panels.launcher;
        if (name === "dashboard")
            return panels.dashboard;
        if (name === "qspanel")
            return panels.qspanel;
        if (name === "notificationcenter")
            return panels.notificationcenter;
        return null;
    }

    function isMorphing(name) {
        return activeDrawer === name && animating;
    }

    function isPillHidden(name) {
        const d = drawerFor(name);
        return Boolean(d && d.morphActive && !d.morphAnimating);
    }

    function setFromPillFlag(name, value) {
        const next = Object.assign({}, openedFromPill);
        if (value)
            next[name] = true;
        else
            delete next[name];
        openedFromPill = next;
    }

    function resetDrawerVisualState(drawer) {
        if (!drawer)
            return;
        drawer.morphActive = false;
        drawer.morphAnimating = false;
        drawer.morphPillOpacity = 0.0;
        drawer.morphContentOpacity = 1.0;
        drawer.morphSourceItem = null;
    }

    function resolvePillAdjacentRect(name, sx, sy, sw, sh) {
        const d = drawerFor(name);
        const pad = (panels && panels.morphPad !== undefined) ? panels.morphPad : 16;
        const scrW = root.width > 0 ? root.width : 1920;
        const scrH = root.height > 0 ? root.height : 1080;
        const barPos = (bar && bar.position) ? bar.position : "left";
        const barExcl = bar ? Math.max(bar.exclusiveZone ?? 0, bar.shouldBeVisible ? (bar.isHorizontal ? bar.implicitHeight : bar.implicitWidth) : 0) : 48;

        const sec = (GlobalConfig.bar && GlobalConfig.bar.secondaryPanel) ? GlobalConfig.bar.secondaryPanel : null;
        const secEnabled = sec ? (sec.enabled !== false) : true;
        const secMode = sec ? (sec.visibilityMode || "always") : "always";
        const secEdge = (panels && panels.edgeLayout && panels.edgeLayout.secondaryEdge) ? panels.edgeLayout.secondaryEdge : "";
        const borderT = GlobalConfig.border ? (GlobalConfig.border.thickness ?? 0) : 0;
        const secExcl = (secEnabled && secMode === "always") ? 80 : borderT;

        const exclLeft = Math.max((barPos === "left") ? barExcl : ((secEdge === "left") ? secExcl : borderT), panels ? (panels.targetLeftMargin ?? panels.leftMargin) : 0);
        const exclRight = Math.max((barPos === "right") ? barExcl : ((secEdge === "right") ? secExcl : borderT), panels ? (panels.targetRightMargin ?? panels.rightMargin) : 0);
        const exclTop = Math.max((barPos === "top") ? barExcl : ((secEdge === "top") ? secExcl : borderT), panels ? (panels.targetTopMargin ?? panels.topMargin) : 0);
        const exclBottom = Math.max((barPos === "bottom") ? barExcl : ((secEdge === "bottom") ? secExcl : borderT), panels ? (panels.targetBottomMargin ?? panels.bottomMargin) : 0);

        const maxAvailW = Math.max(300, scrW - exclLeft - exclRight - pad * 2);
        const maxAvailH = Math.max(240, scrH - exclTop - exclBottom - pad * 2);

        let endW = 630;
        let endH = 566;
        if (name === "dashboard") {
            endW = d ? Math.max(854, d.implicitWidth > 0 ? d.implicitWidth : 854) : 854;
            endH = d ? Math.max(480, d.implicitHeight > 0 ? d.implicitHeight : 480) : 480;
        } else if (name === "qspanel") {
            endW = d ? Math.max(300, d.implicitWidth > 0 ? d.implicitWidth : Tokens.sizes.qspanel.width) : Tokens.sizes.qspanel.width;
            endH = (d && d.isSeparateMode) ? Math.min(maxAvailH, d.compactHeight > 0 ? d.compactHeight : 460) : maxAvailH;
        } else if (name === "notificationcenter") {
            endW = d ? Math.max(300, d.implicitWidth > 0 ? d.implicitWidth : Tokens.sizes.qspanel.width) : Tokens.sizes.qspanel.width;
            endH = Math.min(maxAvailH, d ? Math.max(220, d.desiredHeight > 0 ? d.desiredHeight : (d.implicitHeight > 0 ? d.implicitHeight : 320)) : 320);
        } else {
            endW = d ? Math.max(320, d.cachedImplicitWidth > 0 ? d.cachedImplicitWidth : (d.implicitWidth > 0 ? d.implicitWidth : 630)) : 630;
            endH = d ? Math.max(240, d.cachedImplicitHeight > 0 ? d.cachedImplicitHeight : (d.implicitHeight > 0 ? d.implicitHeight : 566)) : 566;
        }

        const clampedW = Math.round(Math.min(endW, maxAvailW));
        const clampedH = Math.round(Math.min(endH, maxAvailH));

        const minX = exclLeft + pad;
        const maxX = Math.max(minX, scrW - exclRight - pad - clampedW);
        const minY = exclTop + pad;
        const maxY = Math.max(minY, scrH - exclBottom - pad - clampedH);

        let ex = minX;
        let ey = maxY;
        const pillRightHalf = (sx + sw * 0.5) > (scrW * 0.5);
        if (barPos === "right") {
            ex = Math.max(minX, Math.min(maxX, sx - clampedW - 14));
            ey = Math.max(minY, Math.min(maxY, sy + sh - clampedH));
        } else if (barPos === "top") {
            ex = Math.max(minX, Math.min(maxX, pillRightHalf ? (sx + sw - clampedW) : sx));
            ey = Math.max(minY, Math.min(maxY, sy + sh + 14));
        } else if (barPos === "bottom") {
            ex = Math.max(minX, Math.min(maxX, pillRightHalf ? (sx + sw - clampedW) : sx));
            ey = Math.max(minY, Math.min(maxY, sy - clampedH - 14));
        } else {
            // left bar: flush with pill bottom (clamped out of exclusive zones), 14px beside bar
            ex = Math.max(minX, Math.min(maxX, sx + sw + 14));
            ey = Math.max(minY, Math.min(maxY, sy + sh - clampedH));
        }

        return {
            x: Math.round(ex),
            y: Math.round(ey),
            w: clampedW,
            h: clampedH
        };
    }

    onMorphEnabledChanged: {
        if (!morphEnabled) {
            animGeneration++;
            openAnim.stop();
            closeAnim.stop();
            if (activeDrawer)
                resetDrawerVisualState(drawerFor(activeDrawer));
            resetDrawerVisualState(drawerFor("launcher"));
            resetDrawerVisualState(drawerFor("dashboard"));
            resetDrawerVisualState(drawerFor("qspanel"));
            resetDrawerVisualState(drawerFor("notificationcenter"));
            openedFromPill = ({});
            activeTarget = null;
            isInterrupt = false;
            phase = "idle";
            activeDrawer = "";
        }
    }

    function handleInFlightPress(name, rx, ry) {
        if (activeDrawer !== name || !animating)
            return false;
        if (phase === "closing") {
            startOpen(name, null, null, null, true);
            return true;
        }
        if (phase === "opening") {
            const pr = (bar && bar.getPillRect) ? bar.getPillRect(name, root) : null;
            if (pr && rx >= pr.x - 4 && rx <= pr.x + pr.w + 4 && ry >= pr.y - 4 && ry <= pr.y + pr.h + 4) {
                startClose(name, true);
                return true;
            }
        }
        return false;
    }

    function toggle(name, pillItem, pillRadius, pillColor) {
        const drawer = drawerFor(name);
        if (!drawer || !visibilities)
            return;

        if (!morphEnabled) {
            setFromPillFlag(name, false);
            resetDrawerVisualState(drawer);
            visibilities[name] = !visibilities[name];
            return;
        }

        // Mid-flight interruption: reverse smoothly from live drawer rect
        if (activeDrawer === name && phase === "opening") {
            startClose(name, true);
            return;
        }
        if (activeDrawer === name && phase === "closing") {
            startOpen(name, pillItem, pillRadius, pillColor, true);
            return;
        }

        if (visibilities[name]) {
            visibilities[name] = false;
        } else {
            startOpen(name, pillItem, pillRadius, pillColor, false);
        }
    }

    function startOpen(name, pillItem, pillRadius, pillColor, fromMidClose) {
        const d = drawerFor(name);
        if (!d || !visibilities)
            return;

        animGeneration++;
        openAnim.stop();
        closeAnim.stop();

        if (activeDrawer && activeDrawer !== name)
            resetDrawerVisualState(drawerFor(activeDrawer));

        _runningGen = animGeneration;
        activeTarget = d;
        isInterrupt = Boolean(fromMidClose);

        let sx = 0;
        let sy = 0;
        let sw = 40;
        let sh = 40;
        let sr = Tokens.rounding.full;
        if (pillItem && pillItem.width > 0 && pillItem.height > 0) {
            const pt = pillItem.mapToItem(root, 0, 0);
            const pt2 = pillItem.mapToItem(root, pillItem.width, pillItem.height);
            sx = pt.x;
            sy = pt.y;
            sw = Math.max(1, pt2.x - pt.x);
            sh = Math.max(1, pt2.y - pt.y);
            sr = Math.min(pillRadius ?? Tokens.rounding.full, Math.min(sw, sh) / 2);
            d.morphPillColor = pillColor ?? Colours.tileSurface;
            d.morphSourceItem = pillItem;
        } else if (bar && bar.getPillRect) {
            const pr = bar.getPillRect(name, root);
            if (pr) {
                sx = pr.x;
                sy = pr.y;
                sw = pr.w;
                sh = pr.h;
                sr = Math.min(pr.radius ?? Tokens.rounding.full, Math.min(sw, sh) / 2);
                d.morphPillColor = pr.color ?? Colours.tileSurface;
                d.morphSourceItem = pr.item ?? null;
            }
        }

        const tr = (fromMidClose && d.morphTargetW > 0)
            ? { x: d.morphTargetX, y: d.morphTargetY, w: d.morphTargetW, h: d.morphTargetH }
            : resolvePillAdjacentRect(name, sx, sy, sw, sh);

        d.morphTargetX = tr.x;
        d.morphTargetY = tr.y;
        d.morphTargetW = tr.w;
        d.morphTargetH = tr.h;
        if (d.morphOriginCorner !== undefined) {
            const barPos = (bar && bar.position) ? bar.position : "left";
            const rightSide = (sx + sw * 0.5) > ((root.width > 0 ? root.width : 1920) * 0.5);
            d.morphOriginCorner = (barPos === "right")
                ? "bottomRight"
                : (barPos === "top" ? (rightSide ? "topRight" : "topLeft") : (barPos === "bottom" && rightSide ? "bottomRight" : "bottomLeft"));
        }

        if (!fromMidClose) {
            d.morphStartW = sw;
            d.morphStartH = sh;
            d.morphX = sx;
            d.morphY = sy;
            d.morphW = sw;
            d.morphH = sh;
            d.morphRadius = sr;
            d.morphPillOpacity = 1.0;
            d.morphContentOpacity = 0.0;
        }

        d.morphActive = true;
        d.morphAnimating = true;

        activeDrawer = name;
        phase = "opening";
        setFromPillFlag(name, true);

        targetX = tr.x;
        targetY = tr.y;
        targetW = tr.w;
        targetH = tr.h;
        targetR = root.drawerRounding;

        visibilities[name] = true;
        openAnim.restart();
    }

    function startClose(name, fromMidOpen) {
        const d = drawerFor(name);
        if (!d || !visibilities)
            return;

        animGeneration++;
        openAnim.stop();
        closeAnim.stop();

        setFromPillFlag(name, false);

        const pr = (bar && bar.shouldBeVisible && bar.getPillRect) ? bar.getPillRect(name, root) : null;
        if (!pr) {
            if (visibilities[name])
                visibilities[name] = false;
            resetDrawerVisualState(d);
            activeTarget = null;
            isInterrupt = false;
            phase = "idle";
            activeDrawer = "";
            return;
        }

        _runningGen = animGeneration;
        activeTarget = d;
        isInterrupt = Boolean(fromMidOpen);

        if (!fromMidOpen) {
            const dw = d.width > 0 ? d.width : (d.implicitWidth > 0 ? d.implicitWidth : d.morphW);
            const dh = d.height > 0 ? d.height : (d.implicitHeight > 0 ? d.implicitHeight : d.morphH);
            d.morphX = panels ? (panels.x + d.x) : d.x;
            d.morphY = panels ? (panels.y + d.y) : d.y;
            d.morphW = dw;
            d.morphH = dh;
            d.morphRadius = root.drawerRounding;
            d.morphContentOpacity = 1.0;
            d.morphPillOpacity = 0.0;
        }

        d.morphSourceItem = pr.item ?? null;
        d.morphStartW = pr.w;
        d.morphStartH = pr.h;
        d.morphPillColor = pr.color ?? Colours.tileSurface;
        if (d.morphOriginCorner !== undefined) {
            const barPos = (bar && bar.position) ? bar.position : "left";
            const rightSide = (pr.x + pr.w * 0.5) > ((root.width > 0 ? root.width : 1920) * 0.5);
            d.morphOriginCorner = (barPos === "right")
                ? "bottomRight"
                : (barPos === "top" ? (rightSide ? "topRight" : "topLeft") : (barPos === "bottom" && rightSide ? "bottomRight" : "bottomLeft"));
        }
        d.morphActive = true;
        d.morphAnimating = true;

        targetX = pr.x;
        targetY = pr.y;
        targetW = pr.w;
        targetH = pr.h;
        targetR = Math.min(pr.radius ?? Tokens.rounding.full, Math.min(pr.w, pr.h) / 2);

        activeDrawer = name;
        phase = "closing";

        if (visibilities[name])
            visibilities[name] = false;

        closeAnim.restart();
    }

    Connections {
        target: root.visibilities
        function handleVisibilityChange(name) {
            if (root.visibilities[name]) {
                if (root.activeDrawer === name && root.phase === "closing")
                    root.startOpen(name, null, null, null, true);
                return;
            }
            if (root.openedFromPill[name] && !(root.activeDrawer === name && root.phase === "closing")) {
                if (root.morphEnabled && root.bar && root.bar.shouldBeVisible) {
                    const fromMidOpen = (root.activeDrawer === name && root.phase === "opening");
                    root.startClose(name, fromMidOpen);
                } else {
                    root.setFromPillFlag(name, false);
                    root.resetDrawerVisualState(root.drawerFor(name));
                }
            }
        }
        function onLauncherChanged() { handleVisibilityChange("launcher"); }
        function onDashboardChanged() { handleVisibilityChange("dashboard"); }
        function onQspanelChanged() { handleVisibilityChange("qspanel"); }
        function onNotificationcenterChanged() { handleVisibilityChange("notificationcenter"); }
    }

    ParallelAnimation {
        id: openAnim

        NumberAnimation {
            target: root.activeTarget
            property: "morphX"
            to: root.targetX
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphY"
            to: root.targetY
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphW"
            to: root.targetW
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphH"
            to: root.targetH
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphRadius"
            to: root.targetR
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphPillOpacity"
            to: 0.0
            duration: Math.max(1, Math.round(110 * root.speedScale))
            easing.type: Easing.OutQuad
        }
        SequentialAnimation {
            PauseAnimation { duration: root.isInterrupt ? 0 : Math.max(0, Math.round(50 * root.speedScale)) }
            NumberAnimation {
                target: root.activeTarget
                property: "morphContentOpacity"
                to: 1.0
                duration: Math.max(1, Math.round(190 * root.speedScale))
                easing.type: Easing.OutCubic
            }
        }

        onFinished: {
            if (root._runningGen !== root.animGeneration || root.phase !== "opening")
                return;
            const d = root.activeTarget ?? root.drawerFor(root.activeDrawer);
            if (d) {
                d.morphAnimating = false;
                d.morphPillOpacity = 0.0;
                d.morphContentOpacity = 1.0;
                d.morphRadius = root.drawerRounding;
                if (root.activeDrawer === "launcher") {
                    if (d.implicitWidth > 0)
                        d.morphTargetW = d.implicitWidth;
                    if (d.implicitHeight > 0 && d.implicitHeight !== d.morphTargetH) {
                        const prevH = d.morphTargetH;
                        if (!root.bar || !root.bar.isTop)
                            d.morphY += (prevH - d.implicitHeight);
                        d.morphTargetH = d.implicitHeight;
                    }
                }
            }
            root.activeTarget = null;
            root.isInterrupt = false;
            root.phase = "idle";
            root.activeDrawer = "";
        }
    }

    ParallelAnimation {
        id: closeAnim

        NumberAnimation {
            target: root.activeTarget
            property: "morphX"
            to: root.targetX
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphY"
            to: root.targetY
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphW"
            to: root.targetW
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphH"
            to: root.targetH
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphRadius"
            to: root.targetR
            duration: Math.max(1, Math.round(root.closeDur * 0.85))
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root.activeTarget
            property: "morphContentOpacity"
            to: 0.0
            duration: Math.max(1, Math.round(root.closeDur * 0.36))
            easing.type: Easing.OutCubic
        }
        SequentialAnimation {
            PauseAnimation { duration: root.isInterrupt ? Math.max(0, Math.round(root.closeDur * 0.12)) : Math.max(0, Math.round(root.closeDur * 0.25)) }
            NumberAnimation {
                target: root.activeTarget
                property: "morphPillOpacity"
                to: 1.0
                duration: Math.max(1, Math.round(root.closeDur * 0.62))
                easing.type: Easing.OutCubic
            }
        }

        onFinished: {
            if (root._runningGen !== root.animGeneration || root.phase !== "closing")
                return;
            const d = root.activeTarget ?? root.drawerFor(root.activeDrawer);
            root.resetDrawerVisualState(d);
            root.activeTarget = null;
            root.isInterrupt = false;
            root.phase = "idle";
            root.activeDrawer = "";
        }
    }
}
