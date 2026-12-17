import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Olvex.Config
import qs.components
import qs.components.controls
import qs.components.containers
import qs.services
import "../../settings/ui"
import ".."

// Step 5: Drawer transition style (Pill Morph vs Classic Floating/Hugging) & QS layout.
Item {
    id: root

    required property var wiz
    required property var backend

    readonly property var _barCfg: GlobalConfig.bar ?? Config.bar
    readonly property var _secCfg: (_barCfg && _barCfg.secondaryPanel) ? _barCfg.secondaryPanel : null
    readonly property var _qsCfg: GlobalConfig.qspanel ?? Config.qspanel

    readonly property string drawerStyle: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle)
        ? String(GlobalConfig.appearance.anim.drawerStyle)
        : "morph"
    readonly property bool isFloating: Boolean(GlobalConfig.border && GlobalConfig.border.floating)
    readonly property bool isSeparate: !_qsCfg || _qsCfg.panelMode !== "combined"

    // Exact DrawerPillMorph.qml physics
    readonly property real speedScale: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations)
        ? Math.max(0.05, GlobalConfig.appearance.anim.durations.scale)
        : 1.0
    readonly property int openDur: Math.max(1, Math.round(420 * speedScale))
    readonly property int closeDur: Math.max(1, Math.round(320 * speedScale))
    readonly property var openCurve: [0.32, 1.07, 0.36, 1.015, 1.0, 1.0]
    readonly property var closeCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]

    // Mirror StepTaskbar configuration live from GlobalConfig.bar
    readonly property string barPos: (_barCfg && _barCfg.position) ? String(_barCfg.position) : "left"
    readonly property bool barPersistent: (_barCfg && _barCfg.persistent !== undefined) ? _barCfg.persistent : true
    readonly property bool secEnabled: (_secCfg && _secCfg.enabled !== undefined) ? _secCfg.enabled : true
    readonly property string secPos: {
        const rawPos = (_secCfg && _secCfg.position) ? String(_secCfg.position) : "";
        if (rawPos && rawPos !== root.barPos)
            return rawPos;
        return root.barPos === "bottom" ? "top" : "bottom";
    }
    readonly property string secVisMode: (_secCfg && _secCfg.visibilityMode) ? String(_secCfg.visibilityMode) : "smarthide"
    readonly property bool secDockBg: Visibilities.secondaryPanelDockBackground

    // Exact Panels.qml edgeLayout solver
    readonly property var edgeLayout: {
        const occupied = root.secEnabled ? [root.barPos, root.secPos] : [root.barPos];
        let qsEdge = "right";
        if (occupied.indexOf("right") === -1)
            qsEdge = "right";
        else if (occupied.indexOf("left") === -1)
            qsEdge = "left";
        else
            qsEdge = "right";

        const dashOrder = ["top", "left", "right", "bottom"];
        let dashboardEdge = "top";
        for (let i = 0; i < dashOrder.length; i++) {
            const e = dashOrder[i];
            if (occupied.indexOf(e) === -1 && e !== qsEdge) {
                dashboardEdge = e;
                break;
            }
        }
        return { qsEdge: qsEdge, dashboardEdge: dashboardEdge };
    }

    property bool dashOpen: true
    property bool qsOpen: true

    readonly property var modePresets: [
        { id: "morph", title: qsTr("Pill Morph"), style: "morph", floating: false, caption: qsTr("Morphs from taskbar pills") },
        { id: "floating", title: qsTr("Classic · Floating"), style: "classic", floating: true, caption: qsTr("Slides in with edge gap") },
        { id: "hugging", title: qsTr("Classic · Hugging"), style: "classic", floating: false, caption: qsTr("Sticks flush to screen edge") }
    ]

    function triggerReplay() {
        replayTimer.stop();
        root.dashOpen = false;
        root.qsOpen = false;
        replayTimer.restart();
    }

    function selectDrawerPreset(style, floating) {
        if (GlobalConfig.appearance && GlobalConfig.appearance.anim)
            GlobalConfig.appearance.anim.drawerStyle = style;
        if (GlobalConfig.border)
            GlobalConfig.border.floating = floating;
        GlobalConfig.save();
        root.triggerReplay();
    }

    // 90-degree inverted concave corner fillet matching Hugging blobGroup junctions
    // corner: 0=topLeft, 1=topRight, 2=bottomLeft, 3=bottomRight
    component ConcaveFillet: Shape {
        id: fillet

        property real size: 8
        property color fillColor: Colours.palette.m3surfaceContainerLowest
        property int corner: 0

        width: size
        height: size
        z: 3
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: fillet.fillColor
            startX: (fillet.corner === 1 || fillet.corner === 3) ? fillet.size : 0
            startY: (fillet.corner === 2 || fillet.corner === 3) ? fillet.size : 0

            PathLine {
                x: (fillet.corner === 0 || fillet.corner === 3) ? fillet.size : 0
                y: (fillet.corner === 2) ? 0 : (fillet.corner === 3 ? 0 : 0)
            }
            PathArc {
                x: (fillet.corner === 1 || fillet.corner === 2) ? fillet.size : 0
                y: (fillet.corner === 0 || fillet.corner === 3) ? fillet.size : fillet.size
                radiusX: fillet.size
                radiusY: fillet.size
                direction: (fillet.corner === 1 || fillet.corner === 3) ? PathArc.Clockwise : PathArc.Counterclockwise
            }
            PathLine {
                x: (fillet.corner === 1 || fillet.corner === 3) ? fillet.size : 0
                y: (fillet.corner === 2 || fillet.corner === 3) ? fillet.size : 0
            }
        }
    }

    Timer {
        id: replayTimer
        interval: Math.max(220, Math.round(root.closeDur * 0.85))
        repeat: false
        onTriggered: {
            root.dashOpen = true;
            root.qsOpen = true;
        }
    }

    VerticalFadeFlickable {
        id: flick
        anchors.fill: parent
        anchors.margins: 32
        clip: true
        contentWidth: width
        contentHeight: contentCol.implicitHeight
        flickableDirection: Flickable.VerticalFlick

        ColumnLayout {
            id: contentCol
            width: flick.width
            spacing: 16

            StepHeader {
                order: 0
                title: qsTr("Drawer style")
                subtitle: qsTr("Choose how panels open from the taskbar and how Quick Settings is laid out.")
            }

            // Larger Interactive 16:9 Live Shell Preview Card
            Stagger {
                order: 1
                Layout.fillWidth: true

                StyledRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 232
                radius: 20
                color: root.wiz.cardColor(2)
                border.width: 0
                border.color: "transparent"

                Behavior on color { CAnim {} }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.topMargin: 12
                    anchors.bottomMargin: 10
                    spacing: 8

                    StyledRect {
                        id: miniScreen
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 332
                        Layout.preferredHeight: 186
                        radius: 14
                        color: Colours.palette.m3surfaceContainerLowest
                        clip: true
                        border.width: 0
                        border.color: "transparent"

                        readonly property real barThick: 18
                        readonly property real secThick: root.secEnabled ? 16 : 0
                        readonly property real framePad: 4
                        readonly property real leftInset: (root.barPos === "left" ? barThick : 0) + (root.secEnabled && root.secPos === "left" ? secThick : 0)
                        readonly property real rightInset: (root.barPos === "right" ? barThick : 0) + (root.secEnabled && root.secPos === "right" ? secThick : 0)
                        readonly property real topInset: (root.barPos === "top" ? barThick : 0) + (root.secEnabled && root.secPos === "top" ? secThick : 0)
                        readonly property real bottomInset: (root.barPos === "bottom" ? barThick : 0) + (root.secEnabled && root.secPos === "bottom" ? secThick : 0)

                        readonly property real safeLeft: Math.max(framePad, leftInset)
                        readonly property real safeRight: Math.max(framePad, rightInset)
                        readonly property real safeTop: Math.max(framePad, topInset)
                        readonly property real safeBottom: Math.max(framePad, bottomInset)
                        readonly property real desktopW: width - safeLeft - safeRight
                        readonly property real desktopH: height - safeTop - safeBottom

                        readonly property bool isMorph: root.drawerStyle === "morph"
                        readonly property bool isHugging: !isMorph && !root.isFloating
                        readonly property real floatGap: isHugging ? 0 : 6
                        readonly property string qsEdge: root.edgeLayout.qsEdge
                        readonly property string dashEdge: root.edgeLayout.dashboardEdge
                        readonly property bool qsOnLeft: qsEdge === "left"
                        readonly property color drawerBg: isHugging
                            ? Colours.palette.m3surfaceContainerLowest
                            : Colours.palette.m3surfaceContainerHigh

                        // 1:1 port of DrawerPillMorph.qml resolvePillAdjacentRect & resolveNonOverlappingRect
                        function pillAdjacentRect(px, py, pw, ph, w, h) {
                            const minX = safeLeft + 6;
                            const maxX = Math.max(minX, width - safeRight - w - 6);
                            const minY = safeTop + 6;
                            const maxY = Math.max(minY, height - safeBottom - h - 6);
                            const pillRightHalf = (px + pw * 0.5) > (width * 0.5);
                            let ex = minX;
                            let ey = maxY;
                            if (root.barPos === "right") {
                                ex = Math.max(minX, Math.min(maxX, px - w - 6));
                                ey = Math.max(minY, Math.min(maxY, py + ph - h));
                            } else if (root.barPos === "top") {
                                ex = Math.max(minX, Math.min(maxX, pillRightHalf ? (px + pw - w) : px));
                                ey = Math.max(minY, Math.min(maxY, py + ph + 6));
                            } else if (root.barPos === "bottom") {
                                ex = Math.max(minX, Math.min(maxX, pillRightHalf ? (px + pw - w) : px));
                                ey = Math.max(minY, Math.min(maxY, py - h - 6));
                            } else {
                                ex = Math.max(minX, Math.min(maxX, px + pw + 6));
                                ey = Math.max(minY, Math.min(maxY, py + ph - h));
                            }
                            return { x: Math.round(ex), y: Math.round(ey), w: w, h: h };
                        }

                        function nonOverlappingRect(px, py, pw, ph, w, h, occupied) {
                            const ideal = pillAdjacentRect(px, py, pw, ph, w, h);
                            if (!occupied || occupied.length === 0)
                                return ideal;
                            const minX = safeLeft + 6;
                            const maxX = Math.max(minX, width - safeRight - w - 6);
                            const minY = safeTop + 6;
                            const maxY = Math.max(minY, height - safeBottom - h - 6);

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

                            if (overlapAreaWithGap(ideal.x, ideal.y, w, h, 6) === 0)
                                return ideal;

                            const gaps = [6, 3, 0];
                            let bestZero = null;
                            let bestZeroDist = Infinity;
                            let fallbackBest = ideal;
                            let fallbackArea = overlapAreaWithGap(ideal.x, ideal.y, w, h, 0);
                            let fallbackDist = 0;

                            for (let gIdx = 0; gIdx < gaps.length; gIdx++) {
                                const gap = gaps[gIdx];
                                const xs = [ideal.x, minX, maxX];
                                const ys = [ideal.y, minY, maxY];
                                for (let i = 0; i < occupied.length; i++) {
                                    const o = occupied[i];
                                    xs.push(o.x + o.w + gap, o.x - w - gap);
                                    ys.push(o.y + o.h + gap, o.y - h - gap);
                                }
                                for (let xi = 0; xi < xs.length; xi++) {
                                    const cx = Math.round(Math.max(minX, Math.min(maxX, xs[xi])));
                                    for (let yi = 0; yi < ys.length; yi++) {
                                        const cy = Math.round(Math.max(minY, Math.min(maxY, ys[yi])));
                                        const dx = cx - ideal.x;
                                        const dy = cy - ideal.y;
                                        const dist = dx * dx + dy * dy;
                                        const area = overlapAreaWithGap(cx, cy, w, h, gap);
                                        if (area === 0) {
                                            if (dist < bestZeroDist) {
                                                bestZeroDist = dist;
                                                bestZero = { x: cx, y: cy, w: w, h: h };
                                            }
                                        } else if (gap === 0 && (area < fallbackArea || (area === fallbackArea && dist < fallbackDist))) {
                                            fallbackArea = area;
                                            fallbackDist = dist;
                                            fallbackBest = { x: cx, y: cy, w: w, h: h };
                                        }
                                    }
                                }
                                if (bestZero)
                                    return bestZero;
                            }
                            return fallbackBest;
                        }

                        readonly property var morphLayout: {
                            const isHoriz = root.barPos === "top" || root.barPos === "bottom";
                            const bx = root.barPos === "right" ? (width - barThick) : 0;
                            const by = root.barPos === "bottom" ? (height - barThick) : 0;
                            const qw = isHoriz ? 20 : 10;
                            const qh = isHoriz ? 10 : 20;
                            const qx = bx + (isHoriz ? (width - 66) : Math.round((barThick - qw) / 2));
                            const qy = by + (isHoriz ? Math.round((barThick - qh) / 2) : (height - 62));
                            const dw = isHoriz ? 20 : 10;
                            const dh = isHoriz ? 10 : 20;
                            const dx = bx + (isHoriz ? (width - 42) : Math.round((barThick - dw) / 2));
                            const dy = by + (isHoriz ? Math.round((barThick - dh) / 2) : (height - 38));

                            const qsW = 84;
                            const qsH = root.isSeparate ? Math.min(76, Math.round((desktopH - 12) * 0.54)) : Math.max(82, desktopH - 12);
                            const notifW = 84;
                            const notifH = Math.max(42, Math.round((desktopH - 12) * 0.36));
                            const dashW = Math.min(116, Math.max(82, desktopW - qsW - 18));
                            const dashH = Math.min(80, Math.max(64, desktopH - 12));

                            const qsRect = pillAdjacentRect(qx, qy, qw, qh, qsW, qsH);
                            const notifRect = nonOverlappingRect(qx, qy, qw, qh, notifW, notifH, root.qsOpen ? [qsRect] : []);
                            const occForDash = [];
                            if (root.qsOpen) {
                                occForDash.push(qsRect);
                                if (root.isSeparate)
                                    occForDash.push(notifRect);
                            }
                            const dashRect = nonOverlappingRect(dx, dy, dw, dh, dashW, dashH, occForDash);
                            return { qs: qsRect, notif: notifRect, dash: dashRect };
                        }

                        // Rounded Inner Desktop Canvas (bounded by bar / secondary / frame border)
                        StyledRect {
                            id: miniDesktop
                            x: miniScreen.safeLeft
                            y: miniScreen.safeTop
                            width: miniScreen.desktopW
                            height: miniScreen.desktopH
                            radius: 10
                            color: Qt.tint(Colours.palette.m3surfaceContainerHighest, Qt.alpha(Colours.palette.m3primary, 0.22))
                            clip: true
                            border.width: 0
                            border.color: "transparent"

                            Behavior on x { Anim { type: Anim.DefaultSpatial } }
                            Behavior on y { Anim { type: Anim.DefaultSpatial } }
                            Behavior on width { Anim { type: Anim.DefaultSpatial } }
                            Behavior on height { Anim { type: Anim.DefaultSpatial } }
                        }

                        // Full-Edge Main Taskbar (mirrored from StepTaskbar)
                        Item {
                            id: miniBar
                            z: 4
                            opacity: root.barPersistent ? 1.0 : 0.45

                            readonly property bool isHoriz: root.barPos === "top" || root.barPos === "bottom"
                            width: isHoriz ? miniScreen.width : miniScreen.barThick
                            height: isHoriz ? miniScreen.barThick : miniScreen.height
                            x: root.barPos === "right" ? (miniScreen.width - width) : 0
                            y: root.barPos === "bottom" ? (miniScreen.height - height) : 0

                            Behavior on x { Anim { type: Anim.DefaultSpatial } }
                            Behavior on y { Anim { type: Anim.DefaultSpatial } }
                            Behavior on width { Anim { type: Anim.DefaultSpatial } }
                            Behavior on height { Anim { type: Anim.DefaultSpatial } }
                            Behavior on opacity { Anim { type: Anim.FastEffects } }

                            // Workspaces Pill (Start)
                            StyledRect {
                                width: miniBar.isHoriz ? 24 : 10
                                height: miniBar.isHoriz ? 10 : 24
                                x: miniBar.isHoriz ? 10 : Math.round((parent.width - width) / 2)
                                y: miniBar.isHoriz ? Math.round((parent.height - height) / 2) : 10
                                radius: 5
                                color: Colours.palette.m3surfaceContainerHigh
                                border.width: 0
                                border.color: "transparent"

                                GridLayout {
                                    anchors.centerIn: parent
                                    columns: miniBar.isHoriz ? 3 : 1
                                    columnSpacing: 2
                                    rowSpacing: 2

                                    Repeater {
                                        model: 3
                                        delegate: Rectangle {
                                            required property int index
                                            width: 3
                                            height: 3
                                            radius: 1.5
                                            color: index === 0 ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.55)
                                        }
                                    }
                                }
                            }

                            // Center Media Pill
                            Rectangle {
                                anchors.centerIn: parent
                                width: miniBar.isHoriz ? 20 : 7
                                height: miniBar.isHoriz ? 7 : 20
                                radius: 3.5
                                color: Qt.alpha(Colours.palette.m3primary, 0.52)
                            }

                            // Interactive System + Notif Pill -> morphs/opens QS + Notif
                            StyledRect {
                                id: qsOriginPill
                                width: miniBar.isHoriz ? 20 : 10
                                height: miniBar.isHoriz ? 10 : 20
                                x: miniBar.isHoriz ? (parent.width - 66) : Math.round((parent.width - width) / 2)
                                y: miniBar.isHoriz ? Math.round((parent.height - height) / 2) : (parent.height - 62)
                                radius: 5
                                color: Colours.palette.m3secondary
                                opacity: (root.qsOpen && miniScreen.isMorph) ? 0.0 : 1.0
                                scale: qsPillMa.pressed ? 0.90 : (qsPillMa.containsMouse ? 1.08 : 1.0)
                                border.width: 0
                                border.color: "transparent"

                                Behavior on scale { Anim { type: Anim.FastSpatial } }
                                Behavior on opacity { Anim { type: Anim.FastEffects } }

                                GridLayout {
                                    anchors.centerIn: parent
                                    columns: miniBar.isHoriz ? 2 : 1
                                    columnSpacing: 2
                                    rowSpacing: 2

                                    Repeater {
                                        model: 2
                                        delegate: Rectangle {
                                            width: 3
                                            height: 3
                                            radius: 1.5
                                            color: Colours.palette.m3onSecondary
                                        }
                                    }
                                }

                                MouseArea {
                                    id: qsPillMa
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.qsOpen = !root.qsOpen
                                }
                            }

                            // Interactive TimeDate + Netspeed Pill -> morphs/opens Dashboard
                            StyledRect {
                                id: dashOriginPill
                                width: miniBar.isHoriz ? 20 : 10
                                height: miniBar.isHoriz ? 10 : 20
                                x: miniBar.isHoriz ? (parent.width - 42) : Math.round((parent.width - width) / 2)
                                y: miniBar.isHoriz ? Math.round((parent.height - height) / 2) : (parent.height - 38)
                                radius: 5
                                color: Colours.palette.m3primary
                                opacity: (root.dashOpen && miniScreen.isMorph) ? 0.0 : 1.0
                                scale: dashPillMa.pressed ? 0.90 : (dashPillMa.containsMouse ? 1.08 : 1.0)
                                border.width: 0
                                border.color: "transparent"

                                Behavior on scale { Anim { type: Anim.FastSpatial } }
                                Behavior on opacity { Anim { type: Anim.FastEffects } }

                                GridLayout {
                                    anchors.centerIn: parent
                                    columns: miniBar.isHoriz ? 2 : 1
                                    columnSpacing: 2
                                    rowSpacing: 2

                                    Repeater {
                                        model: 2
                                        delegate: Rectangle {
                                            width: 3
                                            height: 3
                                            radius: 1.5
                                            color: Colours.palette.m3onPrimary
                                        }
                                    }
                                }

                                MouseArea {
                                    id: dashPillMa
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.dashOpen = !root.dashOpen
                                }
                            }

                            // Launcher Dot (End)
                            Rectangle {
                                width: 6
                                height: 6
                                radius: 3
                                color: Colours.palette.m3primary
                                x: miniBar.isHoriz ? (parent.width - width - 8) : Math.round((parent.width - width) / 2)
                                y: miniBar.isHoriz ? Math.round((parent.height - height) / 2) : (parent.height - height - 8)
                            }
                        }

                        // Full-Edge Secondary Panel (mirrored from StepTaskbar)
                        Item {
                            id: miniSecondary
                            z: 4
                            visible: opacity > 0.01
                            opacity: !root.secEnabled ? 0.0 : (root.secVisMode === "always" ? 1.0 : (root.secVisMode === "smarthide" ? 0.68 : 0.38))

                            readonly property bool isHoriz: root.secPos === "top" || root.secPos === "bottom"
                            width: isHoriz ? miniScreen.width : miniScreen.secThick
                            height: isHoriz ? miniScreen.secThick : miniScreen.height
                            x: root.secPos === "right" ? (miniScreen.width - width) : 0
                            y: root.secPos === "bottom" ? (miniScreen.height - height) : 0

                            Behavior on x { Anim { type: Anim.DefaultSpatial } }
                            Behavior on y { Anim { type: Anim.DefaultSpatial } }
                            Behavior on width { Anim { type: Anim.DefaultSpatial } }
                            Behavior on height { Anim { type: Anim.DefaultSpatial } }
                            Behavior on opacity { Anim { type: Anim.FastEffects } }

                            StyledRect {
                                anchors.centerIn: parent
                                width: miniSecondary.isHoriz ? (dockGrid.implicitWidth + 8) : 12
                                height: miniSecondary.isHoriz ? 12 : (dockGrid.implicitHeight + 8)
                                radius: 5
                                color: root.secDockBg ? Colours.palette.m3surfaceContainerHighest : "transparent"
                                border.width: 0
                                border.color: "transparent"

                                Behavior on color { CAnim {} }

                                GridLayout {
                                    id: dockGrid
                                    anchors.centerIn: parent
                                    columns: miniSecondary.isHoriz ? 5 : 1
                                    columnSpacing: 3
                                    rowSpacing: 3

                                    Repeater {
                                        model: [
                                            Colours.palette.m3primary,
                                            Colours.palette.m3secondary,
                                            Colours.palette.m3tertiary,
                                            Colours.palette.m3primary,
                                            Colours.palette.m3secondary
                                        ]
                                        delegate: Rectangle {
                                            required property color modelData
                                            width: 7
                                            height: 7
                                            radius: 2
                                            color: modelData
                                        }
                                    }
                                }
                            }
                        }

                        // 1. Mini Dashboard Drawer (follows edgeLayout.dashboardEdge & 1:1 PillMorph solver)
                        StyledRect {
                            id: miniDashboard
                            z: 2
                            readonly property bool isHorizDash: miniScreen.dashEdge === "top" || miniScreen.dashEdge === "bottom"
                            readonly property real classicW: isHorizDash
                                ? Math.min(126, Math.max(86, miniScreen.desktopW - 84 - (miniScreen.isHugging ? 10 : 18)))
                                : Math.min(112, Math.max(82, Math.round((miniScreen.desktopW - 84 - (miniScreen.isHugging ? 10 : 18)))))
                            readonly property real classicH: isHorizDash ? 84 : Math.min(92, miniScreen.desktopH - miniScreen.floatGap * 2)
                            readonly property real openW: miniScreen.isMorph ? miniScreen.morphLayout.dash.w : classicW
                            readonly property real openH: miniScreen.isMorph ? miniScreen.morphLayout.dash.h : classicH

                            readonly property real openX: {
                                if (miniScreen.isMorph)
                                    return miniScreen.morphLayout.dash.x;
                                if (miniScreen.dashEdge === "left")
                                    return miniScreen.safeLeft + miniScreen.floatGap;
                                if (miniScreen.dashEdge === "right")
                                    return miniScreen.width - miniScreen.safeRight - openW - miniScreen.floatGap;
                                const center = miniScreen.safeLeft + Math.round((miniScreen.desktopW - openW) / 2);
                                return miniScreen.qsOnLeft
                                    ? Math.max(miniScreen.safeLeft + 90 + miniScreen.floatGap, Math.min(miniScreen.width - miniScreen.safeRight - openW - miniScreen.floatGap, center))
                                    : Math.max(miniScreen.safeLeft + miniScreen.floatGap, Math.min(miniScreen.width - miniScreen.safeRight - 90 - miniScreen.floatGap - openW, center));
                            }
                            readonly property real openY: {
                                if (miniScreen.isMorph)
                                    return miniScreen.morphLayout.dash.y;
                                if (miniScreen.dashEdge === "top")
                                    return miniScreen.safeTop + miniScreen.floatGap;
                                if (miniScreen.dashEdge === "bottom")
                                    return miniScreen.height - miniScreen.safeBottom - openH - miniScreen.floatGap;
                                return miniScreen.safeTop + Math.round((miniScreen.desktopH - openH) / 2);
                            }
                            readonly property real closedX: {
                                if (miniScreen.isMorph)
                                    return miniBar.x + dashOriginPill.x;
                                if (miniScreen.dashEdge === "left")
                                    return miniScreen.safeLeft - openW - 4;
                                if (miniScreen.dashEdge === "right")
                                    return miniScreen.width - miniScreen.safeRight + 4;
                                return openX;
                            }
                            readonly property real closedY: {
                                if (miniScreen.isMorph)
                                    return miniBar.y + dashOriginPill.y;
                                if (miniScreen.dashEdge === "top")
                                    return miniScreen.safeTop - openH - 4;
                                if (miniScreen.dashEdge === "bottom")
                                    return miniScreen.height - miniScreen.safeBottom + 4;
                                return openY;
                            }
                            readonly property real freeR: miniScreen.isHugging ? 8 : 10

                            x: root.dashOpen ? openX : closedX
                            y: root.dashOpen ? openY : closedY
                            width: root.dashOpen ? openW : (miniScreen.isMorph ? dashOriginPill.width : openW)
                            height: root.dashOpen ? openH : (miniScreen.isMorph ? dashOriginPill.height : openH)
                            topLeftRadius: (!root.dashOpen && miniScreen.isMorph) ? dashOriginPill.radius : (miniScreen.isHugging && (miniScreen.dashEdge === "top" || miniScreen.dashEdge === "left") ? 0 : freeR)
                            topRightRadius: (!root.dashOpen && miniScreen.isMorph) ? dashOriginPill.radius : (miniScreen.isHugging && (miniScreen.dashEdge === "top" || miniScreen.dashEdge === "right") ? 0 : freeR)
                            bottomLeftRadius: (!root.dashOpen && miniScreen.isMorph) ? dashOriginPill.radius : (miniScreen.isHugging && (miniScreen.dashEdge === "bottom" || miniScreen.dashEdge === "left") ? 0 : freeR)
                            bottomRightRadius: (!root.dashOpen && miniScreen.isMorph) ? dashOriginPill.radius : (miniScreen.isHugging && (miniScreen.dashEdge === "bottom" || miniScreen.dashEdge === "right") ? 0 : freeR)
                            opacity: root.dashOpen ? 1.0 : 0.0
                            visible: opacity > 0.01
                            clip: true
                            color: miniScreen.drawerBg
                            border.width: 0
                            border.color: "transparent"

                            Behavior on x { NumberAnimation { duration: root.dashOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.dashOpen ? root.openCurve : root.closeCurve } }
                            Behavior on y { NumberAnimation { duration: root.dashOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.dashOpen ? root.openCurve : root.closeCurve } }
                            Behavior on width { NumberAnimation { duration: root.dashOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.dashOpen ? root.openCurve : root.closeCurve } }
                            Behavior on height { NumberAnimation { duration: root.dashOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.dashOpen ? root.openCurve : root.closeCurve } }
                            Behavior on topLeftRadius { NumberAnimation { duration: root.dashOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.dashOpen ? root.openCurve : root.closeCurve } }
                            Behavior on topRightRadius { NumberAnimation { duration: root.dashOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.dashOpen ? root.openCurve : root.closeCurve } }
                            Behavior on bottomLeftRadius { NumberAnimation { duration: root.dashOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.dashOpen ? root.openCurve : root.closeCurve } }
                            Behavior on bottomRightRadius { NumberAnimation { duration: root.dashOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.dashOpen ? root.openCurve : root.closeCurve } }
                            Behavior on opacity { NumberAnimation { duration: Math.round(root.closeDur * 0.55); easing.type: Easing.OutCubic } }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 4
                                opacity: root.dashOpen ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 160 } }

                                StyledRect {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 50
                                    Layout.preferredHeight: 8
                                    radius: 4
                                    color: Colours.palette.m3primaryContainer
                                    border.width: 0
                                    border.color: "transparent"
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 4

                                    StyledRect {
                                        Layout.preferredWidth: 20
                                        Layout.fillHeight: true
                                        radius: 5
                                        color: Colours.palette.m3surfaceContainerHigh
                                        border.width: 0
                                        border.color: "transparent"
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        spacing: 4

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: 4

                                            StyledRect {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: 5
                                                color: Colours.palette.m3surfaceContainerHigh
                                                border.width: 0
                                                border.color: "transparent"
                                            }
                                            StyledRect {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: 5
                                                color: Qt.alpha(Colours.palette.m3secondaryContainer, 0.7)
                                                border.width: 0
                                                border.color: "transparent"
                                            }
                                        }

                                        StyledRect {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 16
                                            radius: 5
                                            color: Colours.palette.m3surfaceContainerHigh
                                            border.width: 0
                                            border.color: "transparent"
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                enabled: root.dashOpen
                                onClicked: root.dashOpen = false
                            }
                        }

                        // Dashboard Hugging Concave Fillets
                        ConcaveFillet {
                            visible: miniScreen.isHugging && miniDashboard.visible
                            opacity: miniDashboard.opacity
                            corner: miniScreen.dashEdge === "top" ? 1 : (miniScreen.dashEdge === "bottom" ? 3 : (miniScreen.dashEdge === "left" ? 2 : 3))
                            x: miniDashboard.isHorizDash ? (miniDashboard.x - size) : (miniScreen.dashEdge === "left" ? miniDashboard.x : (miniDashboard.x + miniDashboard.width - size))
                            y: miniDashboard.isHorizDash ? (miniScreen.dashEdge === "top" ? miniDashboard.y : (miniDashboard.y + miniDashboard.height - size)) : (miniDashboard.y - size)
                        }
                        ConcaveFillet {
                            visible: miniScreen.isHugging && miniDashboard.visible
                            opacity: miniDashboard.opacity
                            corner: miniScreen.dashEdge === "top" ? 0 : (miniScreen.dashEdge === "bottom" ? 2 : (miniScreen.dashEdge === "left" ? 0 : 1))
                            x: miniDashboard.isHorizDash ? (miniDashboard.x + miniDashboard.width) : (miniScreen.dashEdge === "left" ? miniDashboard.x : (miniDashboard.x + miniDashboard.width - size))
                            y: miniDashboard.isHorizDash ? (miniScreen.dashEdge === "top" ? miniDashboard.y : (miniDashboard.y + miniDashboard.height - size)) : (miniDashboard.y + miniDashboard.height)
                        }

                        // 2. Mini QS Panel Drawer (follows edgeLayout.qsEdge & 1:1 PillMorph solver)
                        StyledRect {
                            id: miniQsPanel
                            z: 3
                            readonly property real availH: Math.max(82, miniScreen.desktopH - miniScreen.floatGap * 2)
                            readonly property real classicW: 84
                            readonly property real classicH: root.isSeparate ? Math.min(82, Math.round(availH * 0.54)) : availH
                            readonly property real openW: miniScreen.isMorph ? miniScreen.morphLayout.qs.w : classicW
                            readonly property real openH: miniScreen.isMorph ? miniScreen.morphLayout.qs.h : classicH
                            readonly property real openX: miniScreen.isMorph
                                ? miniScreen.morphLayout.qs.x
                                : (miniScreen.qsOnLeft ? (miniScreen.safeLeft + miniScreen.floatGap) : (miniScreen.width - miniScreen.safeRight - openW - miniScreen.floatGap))
                            readonly property real openY: miniScreen.isMorph
                                ? miniScreen.morphLayout.qs.y
                                : (miniScreen.safeTop + miniScreen.floatGap)
                            readonly property real closedX: miniScreen.isMorph
                                ? (miniBar.x + qsOriginPill.x)
                                : (miniScreen.qsOnLeft ? (miniScreen.safeLeft - openW - 4) : (miniScreen.width - miniScreen.safeRight + 4))
                            readonly property real closedY: miniScreen.isMorph ? (miniBar.y + qsOriginPill.y) : openY
                            readonly property real freeR: miniScreen.isHugging ? 8 : 10

                            x: root.qsOpen ? openX : closedX
                            y: root.qsOpen ? openY : closedY
                            width: root.qsOpen ? openW : (miniScreen.isMorph ? qsOriginPill.width : openW)
                            height: root.qsOpen ? openH : (miniScreen.isMorph ? qsOriginPill.height : openH)
                            topLeftRadius: (!root.qsOpen && miniScreen.isMorph) ? qsOriginPill.radius : (miniScreen.isHugging ? 0 : freeR)
                            topRightRadius: (!root.qsOpen && miniScreen.isMorph) ? qsOriginPill.radius : (miniScreen.isHugging ? 0 : freeR)
                            bottomLeftRadius: (!root.qsOpen && miniScreen.isMorph) ? qsOriginPill.radius : (miniScreen.isHugging && (miniScreen.qsOnLeft || !root.isSeparate) ? 0 : freeR)
                            bottomRightRadius: (!root.qsOpen && miniScreen.isMorph) ? qsOriginPill.radius : (miniScreen.isHugging && (!miniScreen.qsOnLeft || !root.isSeparate) ? 0 : freeR)
                            opacity: root.qsOpen ? 1.0 : 0.0
                            visible: opacity > 0.01
                            clip: true
                            color: miniScreen.drawerBg
                            border.width: 0
                            border.color: "transparent"

                            Behavior on x { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on y { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on width { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on height { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on topLeftRadius { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on topRightRadius { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on bottomLeftRadius { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on bottomRightRadius { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on opacity { NumberAnimation { duration: Math.round(root.closeDur * 0.55); easing.type: Easing.OutCubic } }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 4
                                opacity: root.qsOpen ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 160 } }

                                StyledRect {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    visible: !root.isSeparate
                                    radius: 5
                                    color: Qt.alpha(Colours.palette.m3tertiaryContainer, 0.72)
                                    border.width: 0
                                    border.color: "transparent"
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    columns: 2
                                    columnSpacing: 4
                                    rowSpacing: 4

                                    Repeater {
                                        model: 4
                                        delegate: StyledRect {
                                            required property int index
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 5
                                            color: (index === 0 || index === 2)
                                                ? Colours.palette.m3primaryContainer
                                                : Colours.palette.m3surfaceContainerHighest
                                            border.width: 0
                                            border.color: "transparent"
                                        }
                                    }
                                }

                                Repeater {
                                    model: 2
                                    delegate: StyledRect {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 6
                                        radius: Tokens.rounding.full
                                        color: Colours.palette.m3surfaceContainerHighest
                                        border.width: 0
                                        border.color: "transparent"

                                        StyledRect {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: parent.width * 0.62
                                            radius: Tokens.rounding.full
                                            color: Colours.palette.m3primary
                                            border.width: 0
                                            border.color: "transparent"
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                enabled: root.qsOpen
                                onClicked: root.qsOpen = false
                            }
                        }

                        // QS Panel Hugging Concave Fillets (Top junction + Bottom junction)
                        ConcaveFillet {
                            visible: miniScreen.isHugging && miniQsPanel.visible
                            opacity: miniQsPanel.opacity
                            corner: miniScreen.qsOnLeft ? 0 : 1
                            x: miniScreen.qsOnLeft ? (miniQsPanel.x + miniQsPanel.width) : (miniQsPanel.x - size)
                            y: miniQsPanel.y
                        }
                        ConcaveFillet {
                            visible: miniScreen.isHugging && miniQsPanel.visible
                            opacity: miniQsPanel.opacity
                            corner: root.isSeparate ? (miniScreen.qsOnLeft ? 0 : 1) : (miniScreen.qsOnLeft ? 2 : 3)
                            x: root.isSeparate
                                ? (miniScreen.qsOnLeft ? miniQsPanel.x : (miniQsPanel.x + miniQsPanel.width - size))
                                : (miniScreen.qsOnLeft ? (miniQsPanel.x + miniQsPanel.width) : (miniQsPanel.x - size))
                            y: root.isSeparate
                                ? (miniQsPanel.y + miniQsPanel.height)
                                : (miniQsPanel.y + miniQsPanel.height - size)
                        }

                        // 3. Mini Notification Panel (Bottom of qsEdge or 1:1 PillMorph solver)
                        StyledRect {
                            id: miniNotifPanel
                            z: 3
                            readonly property bool activeVisible: root.qsOpen && root.isSeparate
                            readonly property real classicW: 84
                            readonly property real classicH: Math.max(44, Math.round((miniScreen.desktopH - miniScreen.floatGap * 2) * 0.36))
                            readonly property real openW: miniScreen.isMorph ? miniScreen.morphLayout.notif.w : classicW
                            readonly property real openH: miniScreen.isMorph ? miniScreen.morphLayout.notif.h : classicH
                            readonly property real openX: miniScreen.isMorph
                                ? miniScreen.morphLayout.notif.x
                                : (miniScreen.qsOnLeft ? (miniScreen.safeLeft + miniScreen.floatGap) : (miniScreen.width - miniScreen.safeRight - openW - miniScreen.floatGap))
                            readonly property real openY: miniScreen.isMorph
                                ? miniScreen.morphLayout.notif.y
                                : (miniScreen.height - miniScreen.safeBottom - openH - miniScreen.floatGap)
                            readonly property real closedX: miniScreen.isMorph
                                ? (miniBar.x + qsOriginPill.x)
                                : (miniScreen.qsOnLeft ? (miniScreen.safeLeft - openW - 4) : (miniScreen.width - miniScreen.safeRight + 4))
                            readonly property real closedY: miniScreen.isMorph ? (miniBar.y + qsOriginPill.y) : openY
                            readonly property real freeR: miniScreen.isHugging ? 8 : 10

                            x: activeVisible ? openX : closedX
                            y: activeVisible ? openY : closedY
                            width: activeVisible ? openW : (miniScreen.isMorph ? qsOriginPill.width : openW)
                            height: activeVisible ? openH : (miniScreen.isMorph ? qsOriginPill.height : openH)
                            topLeftRadius: (!activeVisible && miniScreen.isMorph) ? qsOriginPill.radius : (miniScreen.isHugging && miniScreen.qsOnLeft ? 0 : freeR)
                            topRightRadius: (!activeVisible && miniScreen.isMorph) ? qsOriginPill.radius : (miniScreen.isHugging && !miniScreen.qsOnLeft ? 0 : freeR)
                            bottomLeftRadius: (!activeVisible && miniScreen.isMorph) ? qsOriginPill.radius : (miniScreen.isHugging ? 0 : freeR)
                            bottomRightRadius: (!activeVisible && miniScreen.isMorph) ? qsOriginPill.radius : (miniScreen.isHugging ? 0 : freeR)
                            opacity: activeVisible ? 1.0 : 0.0
                            visible: opacity > 0.01
                            clip: true
                            color: miniScreen.drawerBg
                            border.width: 0
                            border.color: "transparent"

                            Behavior on x { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on y { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on width { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on height { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on topLeftRadius { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on topRightRadius { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on bottomLeftRadius { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on bottomRightRadius { NumberAnimation { duration: root.qsOpen ? root.openDur : root.closeDur; easing.type: Easing.BezierSpline; easing.bezierCurve: root.qsOpen ? root.openCurve : root.closeCurve } }
                            Behavior on opacity { NumberAnimation { duration: Math.round(root.closeDur * 0.55); easing.type: Easing.OutCubic } }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 4
                                opacity: miniNotifPanel.activeVisible ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 160 } }

                                StyledRect {
                                    Layout.preferredWidth: 42
                                    Layout.preferredHeight: 5
                                    radius: Tokens.rounding.full
                                    color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.55)
                                    border.width: 0
                                    border.color: "transparent"
                                }

                                Repeater {
                                    model: 2
                                    delegate: StyledRect {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 5
                                        color: Colours.palette.m3surfaceContainerHighest
                                        border.width: 0
                                        border.color: "transparent"
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                enabled: miniNotifPanel.activeVisible
                                onClicked: root.qsOpen = false
                            }
                        }

                        // Notif Panel Hugging Concave Fillets (Top qsEdge junction + Bottom inner junction)
                        ConcaveFillet {
                            visible: miniScreen.isHugging && miniNotifPanel.visible
                            opacity: miniNotifPanel.opacity
                            corner: miniScreen.qsOnLeft ? 2 : 3
                            x: miniScreen.qsOnLeft ? miniNotifPanel.x : (miniNotifPanel.x + miniNotifPanel.width - size)
                            y: miniNotifPanel.y - size
                        }
                        ConcaveFillet {
                            visible: miniScreen.isHugging && miniNotifPanel.visible
                            opacity: miniNotifPanel.opacity
                            corner: miniScreen.qsOnLeft ? 2 : 3
                            x: miniScreen.qsOnLeft ? (miniNotifPanel.x + miniNotifPanel.width) : (miniNotifPanel.x - size)
                            y: miniNotifPanel.y + miniNotifPanel.height - size
                        }
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.drawerStyle === "morph"
                            ? qsTr("Click taskbar pills or drawers to morph")
                            : qsTr("Click taskbar pills or drawers to toggle")
                        textPointSize: Tokens.font.size.smaller
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
            }

            // 3 Drawer Mode Cards
            Stagger {
                order: 2
                Layout.fillWidth: true

                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                columnSpacing: 12
                rowSpacing: 12

                Repeater {
                    model: root.modePresets

                    delegate: StyledRect {
                        id: modeCard
                        required property var modelData

                        readonly property bool isActive: root.drawerStyle === modelData.style
                            && (modelData.style === "morph" || root.isFloating === modelData.floating)

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 68
                        radius: 16
                        color: isActive ? Colours.palette.m3primaryContainer : root.wiz.cardColor(2)
                        border.width: 0
                        border.color: "transparent"

                        Behavior on color { CAnim {} }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            anchors.topMargin: 10
                            anchors.bottomMargin: 10
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                Layout.rightMargin: modeCard.isActive ? 22 : 0
                                text: modeCard.modelData.title
                                elide: Text.ElideRight
                                font.weight: Font.DemiBold
                                textPointSize: Tokens.font.size.small
                                color: modeCard.isActive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: modeCard.modelData.caption
                                elide: Text.ElideRight
                                textPointSize: Tokens.font.size.smaller
                                color: modeCard.isActive
                                    ? Qt.alpha(Colours.palette.m3onPrimaryContainer, 0.78)
                                    : Colours.palette.m3onSurfaceVariant
                            }
                        }

                        CookieCheckBadge {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 8
                            anchors.rightMargin: 8
                            visible: modeCard.isActive
                            badgeSize: 20
                            iconSize: 12
                        }

                        StateLayer {
                            radius: modeCard.radius
                            color: modeCard.isActive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3primary
                            onClicked: root.selectDrawerPreset(modeCard.modelData.style, modeCard.modelData.floating)
                        }
                    }
                }
            }
            }

            // Quick Settings Layout Toggle
            Stagger {
                order: 3
                Layout.fillWidth: true

                Section {
                    Layout.fillWidth: true
                title: qsTr("Quick Settings")
                description: qsTr("Panel grouping inside the Quick Settings drawer")
                icon: "tune"

                SettingRow {
                    title: qsTr("Quick Settings layout")
                    description: qsTr("Separate keeps Quick Settings compact; Combined merges notifications and media")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)
                    divider: false

                    Segmented {
                        model: [qsTr("Separate"), qsTr("Combined")]
                        currentIndex: root.isSeparate ? 0 : 1
                        onSelected: i => {
                            if (GlobalConfig.qspanel) {
                                GlobalConfig.qspanel.panelMode = (i === 0) ? "separate" : "combined";
                                GlobalConfig.save();
                                root.triggerReplay();
                            }
                        }
                    }
                }
            }
            }
        }
    }
}
