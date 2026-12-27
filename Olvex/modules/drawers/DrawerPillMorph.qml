import QtQuick
import Olvex.Config
import qs.components
import qs.services

// True physical container-transform controller with independent per-drawer morph
// slots so simultaneous opens/closes (e.g. Super+K showall) morph every pill
// in parallel without falling back to classic slide-in drawers.
Item {
    id: root

    required property var panels
    required property var bar
    required property DrawerVisibilities visibilities
    required property real drawerRounding

    anchors.fill: parent
    z: 55

    readonly property bool animating: launcherSlot.animating || dashboardSlot.animating || qspanelSlot.animating || notifSlot.animating
    readonly property bool noAnimations: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations)
        ? (GlobalConfig.appearance.anim.durations.scale <= 0.0)
        : false
    // Keep morphEnabled true in no-animation mode so drawer positions stay identical to morph mode
    readonly property bool morphEnabled: ((GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle) ? String(GlobalConfig.appearance.anim.drawerStyle) : "morph") === "morph"

    readonly property real speedScale: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations)
        ? Math.max(0.05, GlobalConfig.appearance.anim.durations.scale)
        : 1.0
    readonly property int openDur: noAnimations ? 0 : Math.max(1, Math.round(420 * speedScale))
    readonly property int closeDur: noAnimations ? 0 : Math.max(1, Math.round(320 * speedScale))
    readonly property var openCurve: [0.32, 1.07, 0.36, 1.015, 1.0, 1.0]
    readonly property var closeCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]

    // Map<string, bool> tracking drawers opened from their bar pill
    property var openedFromPill: ({})
    property bool bentoLayoutActive: false

    component MorphSlot: Item {
        id: slot
        visible: false

        required property string drawerName
        property string phase: "idle" // "idle" | "opening" | "closing"
        property int animGeneration: 0
        property int _runningGen: 0
        property bool isInterrupt: false
        property bool inPlaceClose: false
        property Item activeTarget: null
        readonly property bool animating: phase !== "idle"

        property real targetX: 0
        property real targetY: 0
        property real targetW: 630
        property real targetH: 590
        property real targetR: root.drawerRounding

        readonly property alias openAnim: openAnim
        readonly property alias closeAnim: closeAnim

        ParallelAnimation {
            id: openAnim

            NumberAnimation {
                target: slot.activeTarget
                property: "morphX"
                to: slot.targetX
                duration: root.openDur
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.openCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphY"
                to: slot.targetY
                duration: root.openDur
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.openCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphW"
                to: slot.targetW
                duration: root.openDur
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.openCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphH"
                to: slot.targetH
                duration: root.openDur
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.openCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphRadius"
                to: slot.targetR
                duration: root.openDur
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.openCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphPillOpacity"
                to: 0.0
                duration: Math.max(1, Math.round(110 * root.speedScale))
                easing.type: Easing.OutQuad
            }
            SequentialAnimation {
                PauseAnimation { duration: slot.isInterrupt ? 0 : Math.max(0, Math.round(50 * root.speedScale)) }
                NumberAnimation {
                    target: slot.activeTarget
                    property: "morphContentOpacity"
                    to: 1.0
                    duration: Math.max(1, Math.round(190 * root.speedScale))
                    easing.type: Easing.OutCubic
                }
            }

            onFinished: {
                if (slot._runningGen !== slot.animGeneration || slot.phase !== "opening")
                    return;
                const d = slot.activeTarget ?? root.drawerFor(slot.drawerName);
                if (d) {
                    d.morphAnimating = false;
                    d.morphPillOpacity = 0.0;
                    d.morphContentOpacity = 1.0;
                    d.morphRadius = root.drawerRounding;
                    if (slot.drawerName === "launcher" && !root.bentoLayoutActive) {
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
                slot.activeTarget = null;
                slot.isInterrupt = false;
                slot.phase = "idle";
                if (root.bentoLayoutActive)
                    Qt.callLater(root.relayoutActiveMorphs);
            }
        }

        ParallelAnimation {
            id: closeAnim

            NumberAnimation {
                target: slot.activeTarget
                property: "morphX"
                to: slot.targetX
                duration: root.closeDur
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.closeCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphY"
                to: slot.targetY
                duration: root.closeDur
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.closeCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphW"
                to: slot.targetW
                duration: root.closeDur
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.closeCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphH"
                to: slot.targetH
                duration: root.closeDur
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.closeCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphRadius"
                to: slot.targetR
                duration: Math.max(1, Math.round(root.closeDur * 0.85))
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.closeCurve
            }
            NumberAnimation {
                target: slot.activeTarget
                property: "morphContentOpacity"
                to: 0.0
                duration: slot.inPlaceClose ? Math.max(1, Math.round(root.closeDur * 0.68)) : Math.max(1, Math.round(root.closeDur * 0.36))
                easing.type: Easing.OutCubic
            }
            SequentialAnimation {
                PauseAnimation { duration: slot.isInterrupt ? Math.max(0, Math.round(root.closeDur * 0.12)) : Math.max(0, Math.round(root.closeDur * 0.25)) }
                NumberAnimation {
                    target: slot.activeTarget
                    property: "morphPillOpacity"
                    to: slot.inPlaceClose ? 0.0 : 1.0
                    duration: Math.max(1, Math.round(root.closeDur * 0.62))
                    easing.type: Easing.OutCubic
                }
            }

            onFinished: {
                if (slot._runningGen !== slot.animGeneration || slot.phase !== "closing")
                    return;
                const d = slot.activeTarget ?? root.drawerFor(slot.drawerName);
                root.resetDrawerVisualState(d);
                slot.activeTarget = null;
                slot.isInterrupt = false;
                slot.inPlaceClose = false;
                slot.phase = "idle";
            }
        }
    }

    MorphSlot { id: launcherSlot; drawerName: "launcher" }
    MorphSlot { id: dashboardSlot; drawerName: "dashboard" }
    MorphSlot { id: qspanelSlot; drawerName: "qspanel" }
    MorphSlot { id: notifSlot; drawerName: "notificationcenter" }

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

    function slotFor(name) {
        if (name === "launcher")
            return launcherSlot;
        if (name === "dashboard")
            return dashboardSlot;
        if (name === "qspanel")
            return qspanelSlot;
        if (name === "notificationcenter")
            return notifSlot;
        return null;
    }

    function isMorphing(name) {
        const s = slotFor(name);
        return Boolean(s && s.animating);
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
        if (drawer.morphFadeOut !== undefined)
            drawer.morphFadeOut = false;
        drawer.morphPillOpacity = 0.0;
        drawer.morphContentOpacity = 1.0;
        drawer.morphSourceItem = null;
    }

    function resolveDrawerBounds(name) {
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
            endH = Math.min(maxAvailH, d ? Math.round(d.desiredHeight > 0 ? d.desiredHeight : (d.implicitHeight > 0 ? d.implicitHeight : 200)) : 200);
        } else {
            endW = 630;
            endH = 526 + Tokens.padding.large * 2;
        }

        const clampedW = Math.round(Math.min(endW, maxAvailW));
        let clampedH = Math.round(Math.min(endH, maxAvailH));

        const hPad = (name === "dashboard" && (barPos === "top" || barPos === "bottom")) ? Math.max(pad, 24) : pad;
        const minX = exclLeft + hPad;
        const maxX = Math.max(minX, scrW - exclRight - hPad - clampedW);
        let minY = exclTop + pad;
        if (name === "launcher" && Visibilities.wsOrganizerBottomY > 0) {
            minY = Math.max(minY, Math.round(Visibilities.wsOrganizerBottomY + 14));
            clampedH = Math.min(clampedH, Math.max(220, scrH - exclBottom - pad - minY));
        }
        const maxY = Math.max(minY, scrH - exclBottom - pad - clampedH);

        return {
            d: d,
            scrW: scrW,
            barPos: barPos,
            clampedW: clampedW,
            clampedH: clampedH,
            minX: minX,
            maxX: maxX,
            minY: minY,
            maxY: maxY
        };
    }

    function resolvePillAdjacentRect(name, sx, sy, sw, sh) {
        const b = resolveDrawerBounds(name);
        let ex = b.minX;
        let ey = b.maxY;
        const pillRightHalf = (sx + sw * 0.5) > (b.scrW * 0.5);
        if (b.barPos === "right") {
            ex = Math.max(b.minX, Math.min(b.maxX, sx - b.clampedW - 14));
            ey = Math.max(b.minY, Math.min(b.maxY, sy + sh - b.clampedH));
        } else if (b.barPos === "top") {
            ex = Math.max(b.minX, Math.min(b.maxX, pillRightHalf ? (sx + sw - b.clampedW) : sx));
            ey = Math.max(b.minY, Math.min(b.maxY, sy + sh + 14));
        } else if (b.barPos === "bottom") {
            ex = Math.max(b.minX, Math.min(b.maxX, pillRightHalf ? (sx + sw - b.clampedW) : sx));
            ey = Math.max(b.minY, Math.min(b.maxY, sy - b.clampedH - 14));
        } else {
            // left bar: flush with pill bottom (clamped out of exclusive zones), 14px beside bar
            ex = Math.max(b.minX, Math.min(b.maxX, sx + sw + 14));
            ey = Math.max(b.minY, Math.min(b.maxY, sy + sh - b.clampedH));
        }
        if (name === "launcher" && Visibilities.wsOrganizerBottomY > 0)
            ey = b.minY;

        return {
            x: Math.round(ex),
            y: Math.round(ey),
            w: b.clampedW,
            h: b.clampedH
        };
    }

    function resolveNonOverlappingRect(name, sx, sy, sw, sh) {
        const ideal = resolvePillAdjacentRect(name, sx, sy, sw, sh);
        const b = resolveDrawerBounds(name);
        const others = ["notificationcenter", "qspanel", "launcher", "dashboard"];
        const occupied = [];
        for (let i = 0; i < others.length; i++) {
            const other = others[i];
            if (other === name || !visibilities || !visibilities[other])
                continue;
            const dOther = drawerFor(other);
            if (!dOther)
                continue;
            if (dOther.morphActive && dOther.morphTargetW > 0 && dOther.morphTargetH > 0) {
                occupied.push({
                    x: dOther.morphTargetX,
                    y: dOther.morphTargetY,
                    w: dOther.morphTargetW,
                    h: dOther.morphTargetH
                });
            } else if (dOther.width > 0 && dOther.height > 0 && panels) {
                occupied.push({
                    x: panels.x + dOther.x,
                    y: panels.y + dOther.y,
                    w: dOther.width,
                    h: dOther.height
                });
            }
        }
        if (occupied.length === 0)
            return ideal;

        function overlapAreaWithGap(cx, cy, cw, ch, gap) {
            let area = 0;
            for (let i = 0; i < occupied.length; i++) {
                const o = occupied[i];
                const ox = Math.max(0, Math.min(cx + cw, o.x + o.w + gap) - Math.max(cx, o.x - gap));
                const oy = Math.max(0, Math.min(cy + ch, o.y + o.h + gap) - Math.max(cy, o.y - gap));
                area += ox * oy;
            }
            return area;
        }

        if (overlapAreaWithGap(ideal.x, ideal.y, ideal.w, ideal.h, 12) === 0)
            return ideal;

        const gaps = [12, 6, 0];
        let bestZero = null;
        let bestZeroDist = Infinity;
        let fallbackBest = ideal;
        let fallbackArea = overlapAreaWithGap(ideal.x, ideal.y, ideal.w, ideal.h, 0);
        let fallbackDist = 0;

        for (let gIdx = 0; gIdx < gaps.length; gIdx++) {
            const gap = gaps[gIdx];
            const xs = [ideal.x, b.minX, b.maxX];
            const ys = [ideal.y, b.minY, b.maxY];
            for (let i = 0; i < occupied.length; i++) {
                const o = occupied[i];
                xs.push(o.x + o.w + gap, o.x - b.clampedW - gap);
                ys.push(o.y + o.h + gap, o.y - b.clampedH - gap);
            }
            for (let xi = 0; xi < xs.length; xi++) {
                const cx = Math.round(Math.max(b.minX, Math.min(b.maxX, xs[xi])));
                for (let yi = 0; yi < ys.length; yi++) {
                    const cy = Math.round(Math.max(b.minY, Math.min(b.maxY, ys[yi])));
                    const dx = cx - ideal.x;
                    const dy = cy - ideal.y;
                    const dist = dx * dx + dy * dy;
                    const area = overlapAreaWithGap(cx, cy, b.clampedW, b.clampedH, gap);
                    if (area === 0) {
                        if (dist < bestZeroDist) {
                            bestZeroDist = dist;
                            bestZero = { x: cx, y: cy, w: b.clampedW, h: b.clampedH };
                        }
                    } else if (gap === 0 && (area < fallbackArea || (area === fallbackArea && dist < fallbackDist))) {
                        fallbackArea = area;
                        fallbackDist = dist;
                        fallbackBest = { x: cx, y: cy, w: b.clampedW, h: b.clampedH };
                    }
                }
            }
            if (bestZero)
                return bestZero;
        }
        return fallbackBest;
    }

    function resolveBentoRect(name) {
        const bNotif = resolveDrawerBounds("notificationcenter");
        const bQs = resolveDrawerBounds("qspanel");
        const bDash = resolveDrawerBounds("dashboard");
        const bLaunch = resolveDrawerBounds("launcher");
        const gap = 16;

        const baseMinX = bDash.minX;
        const baseMinY = bDash.minY;
        const availW = Math.max(600, (bDash.maxX + bDash.clampedW) - baseMinX);
        const availH = Math.max(400, (bDash.maxY + bDash.clampedH) - baseMinY);

        const sepNotif = Boolean(bQs.d && bQs.d.isSeparateMode
            && GlobalConfig.notificationcenter && GlobalConfig.notificationcenter.enabled);
        const col1W = sepNotif ? Math.max(bNotif.clampedW, bQs.clampedW) : bQs.clampedW;
        const qsH = bQs.clampedH;
        const notifH = sepNotif ? Math.min(bNotif.clampedH, Math.max(200, availH - qsH - gap)) : 0;
        const col1H = sepNotif ? (notifH + gap + qsH) : qsH;

        const dashW = bDash.clampedW;
        const dashH = bDash.clampedH;
        const launchPrefW = bLaunch.clampedW;
        const launchH = bLaunch.clampedH;

        const rightAnchored = bDash.barPos === "right";
        const min3ColW = col1W + gap + dashW + gap + 520;

        if (availW >= min3ColW) {
            const col3W = Math.min(launchPrefW, availW - col1W - dashW - gap * 2);
            const totalW = col1W + gap + dashW + gap + col3W;
            const startX = baseMinX + Math.max(0, Math.round((availW - totalW) * 0.5));
            const bentoH = Math.max(col1H, dashH, launchH);
            const startY = baseMinY + Math.max(0, Math.round((availH - bentoH) * 0.5));
            const notifH3 = sepNotif ? Math.max(notifH, Math.min(availH - qsH - gap, bentoH - qsH - gap)) : 0;

            const col1X = rightAnchored ? (startX + col3W + gap + dashW + gap) : startX;
            const col2X = rightAnchored ? (startX + col3W + gap) : (startX + col1W + gap);
            const col3X = rightAnchored ? startX : (startX + col1W + gap + dashW + gap);

            if (name === "notificationcenter")
                return { x: col1X, y: startY, w: col1W, h: notifH3 };
            if (name === "qspanel")
                return { x: col1X, y: sepNotif ? (startY + notifH3 + gap) : startY, w: col1W, h: qsH };
            if (name === "dashboard")
                return { x: col2X, y: startY, w: dashW, h: dashH };
            return { x: col3X, y: startY, w: col3W, h: launchH };
        }

        // 2-column Bento fallback for narrower screens
        const pad2 = Tokens.padding.large * 2;
        const remainH = Math.max(160, availH - dashH - gap);
        const launchRows = Math.max(1, Math.min(4, Math.floor((remainH - pad2 - 46) / 120)));
        const launchBentoH = Math.min(remainH, Math.max(180, launchRows * 120 + 46 + pad2));

        const col2W = Math.min(Math.max(dashW, launchPrefW), Math.max(370, availW - col1W - gap));
        const totalW = col1W + gap + col2W;
        const startX = baseMinX + Math.max(0, Math.round((availW - totalW) * 0.5));
        const col2H = dashH + gap + launchBentoH;
        const notifBentoH = sepNotif ? Math.max(220, Math.min(availH - qsH - gap, col2H - qsH - gap)) : 0;
        const col1BentoH = sepNotif ? (notifBentoH + gap + qsH) : qsH;
        const bentoH = Math.min(availH, Math.max(col1BentoH, col2H));
        const startY = baseMinY + Math.max(0, Math.round((availH - bentoH) * 0.5));

        const col1X = rightAnchored ? (startX + col2W + gap) : startX;
        const col2X = rightAnchored ? startX : (startX + col1W + gap);

        if (name === "notificationcenter")
            return { x: col1X, y: startY, w: col1W, h: notifBentoH };
        if (name === "qspanel")
            return { x: col1X, y: sepNotif ? (startY + notifBentoH + gap) : startY, w: col1W, h: qsH };
        if (name === "dashboard")
            return { x: col2X, y: startY, w: col2W, h: dashH };
        return { x: col2X, y: startY + dashH + gap, w: col2W, h: launchBentoH };
    }

    function relayoutActiveMorphs() {
        if (!root.morphEnabled || !visibilities || !panels)
            return;

        const names = ["notificationcenter", "qspanel", "dashboard", "launcher"];
        if (root.bentoLayoutActive) {
            for (let i = 0; i < names.length; i++) {
                const name = names[i];
                const d = drawerFor(name);
                if (!d || !d.morphActive)
                    continue;
                const tr = resolveBentoRect(name);
                d.morphTargetX = tr.x;
                d.morphTargetY = tr.y;
                d.morphTargetW = tr.w;
                d.morphTargetH = tr.h;
                if (!d.morphAnimating) {
                    d.morphX = tr.x;
                    d.morphY = tr.y;
                }
            }
            return;
        }

        const settled = [];
        for (let i = 0; i < names.length; i++) {
            const name = names[i];
            const d = drawerFor(name);
            if (d && d.morphActive && !d.morphAnimating)
                settled.push(name);
        }
        if (settled.length === 0)
            return;

        for (let i = 0; i < settled.length; i++) {
            const name = settled[i];
            const d = drawerFor(name);
            const b = resolveDrawerBounds(name);
            const cw = d.width > 0 ? d.width : b.clampedW;
            const ch = d.height > 0 ? d.height : b.clampedH;
            const outOfBounds = d.morphX < b.minX || (d.morphX + cw) > (b.maxX + b.clampedW)
                || d.morphY < b.minY || (d.morphY + ch) > (b.maxY + b.clampedH);

            let overlapsOther = false;
            for (let j = 0; j < settled.length && !overlapsOther; j++) {
                if (i === j)
                    continue;
                const d2 = drawerFor(settled[j]);
                const ow = d2.width > 0 ? d2.width : d2.morphTargetW;
                const oh = d2.height > 0 ? d2.height : d2.morphTargetH;
                const ox = Math.max(0, Math.min(d.morphX + cw, d2.morphX + ow + 12) - Math.max(d.morphX, d2.morphX - 12));
                const oy = Math.max(0, Math.min(d.morphY + ch, d2.morphY + oh + 12) - Math.max(d.morphY, d2.morphY - 12));
                if (ox * oy > 0)
                    overlapsOther = true;
            }

            const pr = (bar && bar.getPillRect) ? bar.getPillRect(name, root) : null;
            if (!outOfBounds && !overlapsOther && !pr)
                continue;

            const tr = pr
                ? resolveNonOverlappingRect(name, pr.x, pr.y, pr.w, pr.h)
                : {
                    x: Math.max(b.minX, Math.min(b.maxX, d.morphX)),
                    y: Math.max(b.minY, Math.min(b.maxY, d.morphY)),
                    w: b.clampedW,
                    h: b.clampedH
                };
            d.morphTargetX = tr.x;
            d.morphTargetY = tr.y;
            d.morphTargetW = tr.w;
            d.morphTargetH = tr.h;
            d.morphX = tr.x;
            d.morphY = tr.y;
        }
    }

    onMorphEnabledChanged: {
        if (!morphEnabled) {
            root.bentoLayoutActive = false;
            const slots = [launcherSlot, dashboardSlot, qspanelSlot, notifSlot];
            for (let i = 0; i < slots.length; i++) {
                const s = slots[i];
                s.animGeneration++;
                s.openAnim.stop();
                s.closeAnim.stop();
                s.activeTarget = null;
                s.isInterrupt = false;
                s.inPlaceClose = false;
                s.phase = "idle";
                resetDrawerVisualState(drawerFor(s.drawerName));
            }
            openedFromPill = ({});
        }
    }

    function handleInFlightPress(name, rx, ry) {
        const s = slotFor(name);
        if (!s || !s.animating)
            return false;
        if (s.phase === "closing") {
            if (s.inPlaceClose)
                return false;
            startOpen(name, null, null, null, true);
            return true;
        }
        if (s.phase === "opening") {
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
        const s = slotFor(name);
        if (!drawer || !s || !visibilities)
            return;

        const anyOtherOpen = (name !== "launcher" && visibilities.launcher)
            || (name !== "dashboard" && visibilities.dashboard)
            || (name !== "qspanel" && visibilities.qspanel)
            || (name !== "notificationcenter" && visibilities.notificationcenter)
            || visibilities.wallpaperLauncher;
        if (!visibilities[name] && anyOtherOpen) {
            visibilities.launcher = false;
            visibilities.dashboard = false;
            visibilities.qspanel = false;
            visibilities.notificationcenter = false;
            visibilities.wallpaperLauncher = false;
            return;
        }

        if (!morphEnabled) {
            setFromPillFlag(name, false);
            resetDrawerVisualState(drawer);
            visibilities[name] = !visibilities[name];
            return;
        }

        // Mid-flight interruption: reverse smoothly from live drawer rect
        if (s.phase === "opening") {
            startClose(name, true);
            return;
        }
        if (s.phase === "closing") {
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
        const s = slotFor(name);
        if (!d || !s || !visibilities)
            return;

        s.animGeneration++;
        s.openAnim.stop();
        s.closeAnim.stop();

        s._runningGen = s.animGeneration;
        s.activeTarget = d;
        s.isInterrupt = Boolean(fromMidClose);

        let sx = 0;
        let sy = 0;
        let sw = 40;
        let sh = 40;
        let sr = Tokens.rounding.full;
        if (pillItem && pillItem.width > 0 && pillItem.height > 0) {
            const pt = pillItem.mapToItem(root, 0, 0);
            const pt2 = pillItem.mapToItem(root, pillItem.width, pillItem.height);
            const s = (typeof pillItem.scale === "number" && pillItem.scale > 0.01) ? pillItem.scale : 1.0;
            const cx = (pt.x + pt2.x) * 0.5;
            const cy = (pt.y + pt2.y) * 0.5;
            sw = Math.max(1, (pt2.x - pt.x) / s);
            sh = Math.max(1, (pt2.y - pt.y) / s);
            sx = cx - sw * 0.5;
            sy = cy - sh * 0.5;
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

        if (d._warmedUp !== undefined)
            d._warmedUp = true;
        s.inPlaceClose = false;
        if (d.morphFadeOut !== undefined)
            d.morphFadeOut = false;
        d.morphActive = true;

        if (Visibilities.bulkShowAllActive) {
            root.bentoLayoutActive = true;
        } else if (!fromMidClose) {
            const othersOpen = (visibilities.dashboard ? 1 : 0) + (visibilities.qspanel ? 1 : 0)
                + (visibilities.notificationcenter ? 1 : 0) + (visibilities.launcher ? 1 : 0);
            if (othersOpen <= 1)
                root.bentoLayoutActive = false;
        }

        const tr = (fromMidClose && d.morphTargetW > 0)
            ? { x: d.morphTargetX, y: d.morphTargetY, w: d.morphTargetW, h: d.morphTargetH }
            : (Visibilities.bulkShowAllActive ? resolveBentoRect(name) : resolveNonOverlappingRect(name, sx, sy, sw, sh));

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

        d.morphAnimating = true;

        s.phase = "opening";
        setFromPillFlag(name, true);

        s.targetX = tr.x;
        s.targetY = tr.y;
        s.targetW = tr.w;
        s.targetH = tr.h;
        s.targetR = root.drawerRounding;

        if (!visibilities[name])
            visibilities[name] = true;

        if (root.noAnimations) {
            d.morphX = tr.x;
            d.morphY = tr.y;
            d.morphW = tr.w;
            d.morphH = tr.h;
            d.morphRadius = root.drawerRounding;
            d.morphPillOpacity = 0.0;
            d.morphContentOpacity = 1.0;
            d.morphAnimating = false;
            s.activeTarget = null;
            s.isInterrupt = false;
            s.phase = "idle";
            if (root.bentoLayoutActive)
                Qt.callLater(root.relayoutActiveMorphs);
            return;
        }
        s.openAnim.restart();
    }

    function startClose(name, fromMidOpen) {
        const d = drawerFor(name);
        const s = slotFor(name);
        if (!d || !s || !visibilities)
            return;

        s.animGeneration++;
        s.openAnim.stop();
        s.closeAnim.stop();

        setFromPillFlag(name, false);

        const anyRemainingOpen = (name !== "dashboard" && visibilities.dashboard)
            || (name !== "qspanel" && visibilities.qspanel)
            || (name !== "notificationcenter" && visibilities.notificationcenter)
            || (name !== "launcher" && visibilities.launcher);
        if (!anyRemainingOpen)
            root.bentoLayoutActive = false;

        const notifEmpty = (name === "notificationcenter")
            && (!Notifs || !Notifs.list || Notifs.list.every(n => !n || n.closed));
        const pr = (bar && bar.shouldBeVisible && bar.getPillRect) ? bar.getPillRect(name, root) : null;
        if ((!pr && !notifEmpty) || root.noAnimations) {
            if (visibilities[name])
                visibilities[name] = false;
            resetDrawerVisualState(d);
            s.activeTarget = null;
            s.isInterrupt = false;
            s.inPlaceClose = false;
            s.phase = "idle";
            return;
        }

        s._runningGen = s.animGeneration;
        s.activeTarget = d;
        s.isInterrupt = Boolean(fromMidOpen);
        s.inPlaceClose = notifEmpty;
        if (d.morphFadeOut !== undefined)
            d.morphFadeOut = notifEmpty;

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

        if (notifEmpty) {
            d.morphSourceItem = null;
            d.morphAnimating = true;

            s.targetX = d.morphX;
            s.targetY = d.morphY;
            s.targetW = d.morphW;
            s.targetH = d.morphH;
            s.targetR = root.drawerRounding;
        } else {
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
            d.morphAnimating = true;

            s.targetX = pr.x;
            s.targetY = pr.y;
            s.targetW = pr.w;
            s.targetH = pr.h;
            s.targetR = Math.min(pr.radius ?? Tokens.rounding.full, Math.min(pr.w, pr.h) / 2);
        }

        s.phase = "closing";

        if (visibilities[name])
            visibilities[name] = false;

        s.closeAnim.restart();
    }

    Connections {
        target: root.visibilities
        function handleVisibilityChange(name) {
            const s = root.slotFor(name);
            if (!s)
                return;
            if (root.visibilities[name]) {
                if (s.phase === "closing") {
                    root.startOpen(name, null, null, null, true);
                } else if (root.morphEnabled && root.bar && root.bar.shouldBeVisible) {
                    const d = root.drawerFor(name);
                    const pr = root.bar.getPillRect ? root.bar.getPillRect(name, root) : null;
                    if (d && !d.morphActive && pr)
                        root.startOpen(name, null, null, null, false);
                }
                return;
            }
            if (root.openedFromPill[name] && s.phase !== "closing") {
                if (root.morphEnabled && root.bar && root.bar.shouldBeVisible) {
                    const fromMidOpen = (s.phase === "opening");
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

    Connections {
        target: root.panels
        function onTargetSafeXChanged() { root.relayoutActiveMorphs(); }
        function onTargetSafeYChanged() { root.relayoutActiveMorphs(); }
        function onTargetSafeWChanged() { root.relayoutActiveMorphs(); }
        function onTargetSafeHChanged() { root.relayoutActiveMorphs(); }
    }

    Connections {
        target: root.panels ? root.panels.dashboard : null
        function onImplicitWidthChanged() {
            if (root.bentoLayoutActive)
                root.relayoutActiveMorphs();
        }
        function onImplicitHeightChanged() {
            if (root.bentoLayoutActive)
                root.relayoutActiveMorphs();
        }
    }

    Connections {
        target: root.panels ? root.panels.qspanel : null
        function onCompactHeightChanged() {
            if (root.bentoLayoutActive)
                root.relayoutActiveMorphs();
        }
        function onIsSeparateModeChanged() {
            if (root.bentoLayoutActive)
                root.relayoutActiveMorphs();
        }
    }
}
