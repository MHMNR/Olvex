pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import Olvex
import Olvex.Config
import qs.components
import qs.components.icons
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    anchors.fill: parent

    required property ShellScreen screen
    property var bar: null

    readonly property alias morphCard: morphCard
    readonly property real cardScreenX: classicClip.x + morphCard.x
    readonly property real cardScreenY: classicClip.y + morphCard.y

    property Item sourcePillItem: null
    property bool active: false
    property string phase: "idle" // "idle" | "opening" | "closing"
    property int animGeneration: 0
    property int _runningGen: 0
    property bool isInterrupt: false
    readonly property bool morphAnimating: phase !== "idle"
    readonly property bool closingDown: phase === "closing"

    property string viewMode: "grid" // "grid" | "menu"
    property var activeTrayItem: null
    property var menuStack: [] // [{ handle: QsMenuHandle, title: string }]
    readonly property var currentMenuEntry: menuStack.length > 0 ? menuStack[menuStack.length - 1] : null

    // ── Shared-Element Container Transform (Tile <-> Menu) ──
    property real viewMorphProgress: 0.0 // 0 = grid, 1 = menu
    readonly property bool viewMorphing: viewMorphAnim.running || (viewMorphProgress > 0.001 && viewMorphProgress < 0.999)
    property real tileStartX: 0
    property real tileStartY: 0
    property real tileStartW: 80
    property real tileStartH: 78
    property real tileStartR: 14
    property real tileIconX: 28
    property real tileIconY: 10
    property real tileIconW: 22
    property real tileIconH: 22

    function lerp(a, b, t) {
        return a + (b - a) * t;
    }

    function lerpColor(c1, c2, t) {
        const k = Math.max(0.0, Math.min(1.0, t));
        return Qt.rgba(
            c1.r + (c2.r - c1.r) * k,
            c1.g + (c2.g - c1.g) * k,
            c1.b + (c2.b - c1.b) * k,
            c1.a + (c2.a - c1.a) * k
        );
    }

    property real startX: 0
    property real startY: 0
    property real startW: 40
    property real startH: 40

    readonly property real endRadius: (Config && Config.border) ? Config.border.drawerRounding : Tokens.rounding.large
    readonly property real startRadius: Math.min(startW, startH) / 2

    property real morphX: 0
    property real morphY: 0
    property real morphW: 40
    property real morphH: 40
    property real morphRadius: 20
    property real morphPillOpacity: 0.0
    property real morphContentOpacity: 1.0
    property real morphProgress: 0.0

    property real targetX: 0
    property real targetY: 0
    property real targetW: 312
    property real targetH: 200
    property real targetR: endRadius

    property real closeFromX: 0
    property real closeFromY: 0
    property real closeFromW: 312
    property real closeFromH: 200
    property real closeFromR: endRadius
    property real closeT: 0.0

    readonly property real speedScale: (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.durations)
        ? Math.max(0.05, GlobalConfig.appearance.anim.durations.scale)
        : 1.0
    readonly property int openDur: Math.max(1, Math.round(420 * speedScale))
    readonly property int closeDur: Math.max(1, Math.round(320 * speedScale))
    readonly property var openCurve: [0.32, 1.07, 0.36, 1.015, 1.0, 1.0]
    readonly property var closeCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]

    readonly property bool trayBackground: Config.bar ? Config.bar.tray.background : (GlobalConfig.bar.tray.background ?? false)
    readonly property bool recolour: Config.bar ? Config.bar.tray.recolour : (GlobalConfig.bar.tray.recolour ?? true)
    readonly property int gridColumns: Math.max(2, Math.min(3, Math.max(2, TrayService.count)))
    readonly property real gridCardW: 312
    readonly property real menuCardW: Math.max(276, (Tokens.sizes.bar ? Tokens.sizes.bar.trayMenuWidth : 240) + 28)
    readonly property real targetEndW: lerp(gridCardW, menuCardW, viewMorphProgress)
    readonly property real gridDesiredH: Math.max(132, Math.min(root.height - 32, gridHeader.implicitHeight + trayGrid.implicitHeight + 38))
    readonly property real rawMenuDesiredH: Math.max(140, Math.min(root.height - 32, menuHeader.implicitHeight + Math.min(340, menuContentCol.implicitHeight) + 38))
    property real menuDesiredH: rawMenuDesiredH
    Behavior on menuDesiredH {
        enabled: root.active && !root.morphAnimating && !root.viewMorphing && root.viewMode === "menu"
        NumberAnimation {
            duration: Math.max(1, Math.round(220 * root.speedScale))
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
    }
    readonly property real targetEndH: lerp(gridDesiredH, menuDesiredH, viewMorphProgress)

    readonly property real animatedCardW: targetEndW
    readonly property real animatedCardH: targetEndH

    readonly property string barPosition: (Config.bar && Config.bar.position) ? Config.bar.position : "left"
    readonly property bool isClassicMode: Boolean(GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle === "classic")
    readonly property bool isHuggingMode: isClassicMode && !(Config.border ? Config.border.floating : true)
    readonly property bool isHorizontalBar: barPosition === "top" || barPosition === "bottom"
    readonly property bool opensRight: startX < root.width / 2

    readonly property real endX: {
        if (isHuggingMode && !isHorizontalBar) {
            return opensRight
                ? (bar ? bar.implicitWidth : (startX + startW))
                : ((bar ? (root.width - bar.implicitWidth) : startX) - animatedCardW);
        }
        return Math.max(
            16,
            Math.min(
                root.width - animatedCardW - 16,
                isHorizontalBar
                    ? (startX + (startW - animatedCardW) / 2)
                    : (opensRight ? startX + startW + 14 : startX - animatedCardW - 14)
            )
        );
    }
    readonly property real endY: {
        if (isHuggingMode && isHorizontalBar) {
            return barPosition === "top"
                ? (bar ? bar.implicitHeight : (startY + startH))
                : ((bar ? (root.height - bar.implicitHeight) : startY) - animatedCardH);
        }
        return Math.max(
            16,
            Math.min(
                root.height - animatedCardH - 16,
                isHorizontalBar
                    ? (barPosition === "top" ? (startY + startH + 14) : (startY - animatedCardH - 14))
                    : (startY + (startH - animatedCardH) / 2)
            )
        );
    }
    readonly property real slideHiddenX: isHorizontalBar ? endX : (opensRight ? (endX - animatedCardW - 6) : (endX + animatedCardW + 6))
    readonly property real slideHiddenY: isHorizontalBar ? (barPosition === "top" ? (endY - animatedCardH - 6) : (endY + animatedCardH + 6)) : endY

    visible: active || morphAnimating
    z: 2000

    function syncSourceGeometry(): bool {
        if (!sourcePillItem || sourcePillItem.width <= 0 || sourcePillItem.height <= 0)
            return false;
        const anchor = root.parent ?? root;
        const p1 = sourcePillItem.mapToItem(anchor, 0, 0);
        const p2 = sourcePillItem.mapToItem(anchor, sourcePillItem.width, sourcePillItem.height);
        const s = (typeof sourcePillItem.scale === "number" && sourcePillItem.scale > 0.01) ? sourcePillItem.scale : 1.0;
        const w = Math.max(1, (p2.x - p1.x) / s);
        const h = Math.max(1, (p2.y - p1.y) / s);
        startW = w;
        startH = h;
        startX = (p1.x + p2.x) * 0.5 - w * 0.5;
        startY = (p1.y + p2.y) * 0.5 - h * 0.5;
        return true;
    }

    function open(pillItem) {
        if (root.active && root.phase !== "closing")
            return;

        if (pillItem)
            sourcePillItem = pillItem;
        if (!syncSourceGeometry())
            return;

        const fromMidClose = root.phase === "closing";

        animGeneration++;
        openAnim.stop();
        closeAnim.stop();
        _runningGen = animGeneration;

        if (fromMidClose) {
            morphX = classicClip.x + morphCard.x;
            morphY = classicClip.y + morphCard.y;
            morphW = morphCard.width;
            morphH = morphCard.height;
            morphRadius = morphCard.radius;
        } else {
            viewMorphAnim.stop();
            viewMorphProgress = 0.0;
            viewMode = "grid";
            activeTrayItem = null;
            menuStack = [];
            if (isClassicMode) {
                morphX = slideHiddenX;
                morphY = slideHiddenY;
                morphW = animatedCardW;
                morphH = animatedCardH;
                morphRadius = endRadius;
                morphPillOpacity = 0.0;
                morphContentOpacity = 1.0;
            } else {
                morphX = startX;
                morphY = startY;
                morphW = startW;
                morphH = startH;
                morphRadius = startRadius;
                morphPillOpacity = 1.0;
                morphContentOpacity = 0.0;
            }
            morphProgress = 0.0;
        }

        isInterrupt = fromMidClose;
        targetX = root.endX;
        targetY = root.endY;
        targetW = root.animatedCardW;
        targetH = root.animatedCardH;
        targetR = root.endRadius;

        active = true;
        phase = "opening";
        openAnim.restart();
    }

    function toggle(pillItem) {
        if (root.active && root.phase !== "closing")
            collapse();
        else
            open(pillItem);
    }

    function collapse() {
        if ((!root.active && root.phase === "idle") || root.phase === "closing")
            return;

        syncSourceGeometry();
        const fromMidOpen = root.phase === "opening";

        animGeneration++;
        openAnim.stop();
        closeAnim.stop();
        _runningGen = animGeneration;

        closeFromX = fromMidOpen ? morphX : (classicClip.x + morphCard.x);
        closeFromY = fromMidOpen ? morphY : (classicClip.y + morphCard.y);
        closeFromW = fromMidOpen ? morphW : morphCard.width;
        closeFromH = fromMidOpen ? morphH : morphCard.height;
        closeFromR = fromMidOpen ? morphRadius : morphCard.radius;
        closeT = 0.0;

        if (!fromMidOpen) {
            morphX = classicClip.x + morphCard.x;
            morphY = classicClip.y + morphCard.y;
            morphW = morphCard.width;
            morphH = morphCard.height;
            morphRadius = morphCard.radius;
            morphContentOpacity = 1.0;
            morphPillOpacity = 0.0;
            morphProgress = 1.0;
        }

        isInterrupt = fromMidOpen;
        targetX = root.startX;
        targetY = root.startY;
        targetW = root.startW;
        targetH = root.startH;
        targetR = root.startRadius;

        phase = "closing";
        closeAnim.restart();
    }

    function close() {
        collapse();
    }

    function openItemMenu(trayItem, title, tileItem, iconItem) {
        if (!trayItem)
            return;
        if (trayItem.hasMenu && trayItem.menu) {
            if (tileItem && tileItem.width > 0 && tileItem.height > 0) {
                const tp = tileItem.mapToItem(morphCard, 0, 0);
                tileStartX = tp.x;
                tileStartY = tp.y;
                tileStartW = tileItem.width;
                tileStartH = tileItem.height;
                tileStartR = tileItem.radius;
            }
            if (iconItem && iconItem.width > 0 && iconItem.height > 0) {
                const ip = iconItem.mapToItem(morphCard, 0, 0);
                tileIconX = ip.x;
                tileIconY = ip.y;
                tileIconW = iconItem.width;
                tileIconH = iconItem.height;
            }
            activeTrayItem = trayItem;
            menuStack = [{
                handle: trayItem.menu,
                title: title || trayItem.tooltipTitle || trayItem.title || trayItem.id
            }];
            viewMode = "menu";
            viewMorphAnim.stop();
            viewMorphAnim.to = 1.0;
            viewMorphAnim.duration = Math.max(1, Math.round(380 * root.speedScale));
            viewMorphAnim.easing.bezierCurve = root.openCurve;
            viewMorphAnim.start();
        } else {
            TrayService.activate(trayItem);
            collapse();
        }
    }

    function goBack() {
        if (menuStack.length > 1) {
            menuStack = menuStack.slice(0, menuStack.length - 1);
        } else {
            viewMode = "grid";
            viewMorphAnim.stop();
            viewMorphAnim.to = 0.0;
            viewMorphAnim.duration = Math.max(1, Math.round(310 * root.speedScale));
            viewMorphAnim.easing.bezierCurve = root.closeCurve;
            viewMorphAnim.start();
        }
    }

    NumberAnimation {
        id: viewMorphAnim
        target: root
        property: "viewMorphProgress"
        easing.type: Easing.BezierSpline
        onStopped: {
            if (root.viewMorphProgress <= 0.001 && root.viewMode === "grid") {
                root.menuStack = [];
                root.activeTrayItem = null;
            }
        }
    }

    Connections {
        target: TrayService
        function onItemsChanged(): void {
            if (root.active && !TrayService.hasItems)
                root.collapse();
        }
    }

    ParallelAnimation {
        id: openAnim

        NumberAnimation {
            target: root
            property: "morphX"
            to: root.targetX
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphY"
            to: root.targetY
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphW"
            to: root.targetW
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphH"
            to: root.targetH
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphRadius"
            to: root.targetR
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphProgress"
            to: 1.0
            duration: root.openDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.openCurve
        }
        NumberAnimation {
            target: root
            property: "morphPillOpacity"
            to: 0.0
            duration: Math.max(1, Math.round(110 * root.speedScale))
            easing.type: Easing.OutQuad
        }
        SequentialAnimation {
            PauseAnimation { duration: root.isInterrupt ? 0 : Math.max(0, Math.round(105 * root.speedScale)) }
            NumberAnimation {
                target: root
                property: "morphContentOpacity"
                to: 1.0
                duration: Math.max(1, Math.round(250 * root.speedScale))
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
            }
        }

        onFinished: {
            if (root._runningGen !== root.animGeneration || root.phase !== "opening")
                return;
            root.morphPillOpacity = 0.0;
            root.morphContentOpacity = 1.0;
            root.morphProgress = 1.0;
            root.morphRadius = root.endRadius;
            root.isInterrupt = false;
            root.phase = "idle";
        }
    }

    FrameAnimation {
        running: root.closingDown
        onTriggered: root.syncSourceGeometry()
    }

    ParallelAnimation {
        id: closeAnim

        NumberAnimation {
            target: root
            property: "closeT"
            from: 0.0
            to: 1.0
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphProgress"
            to: 0.0
            duration: root.closeDur
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.closeCurve
        }
        NumberAnimation {
            target: root
            property: "morphContentOpacity"
            to: root.isClassicMode ? 1.0 : 0.0
            duration: Math.max(1, Math.round(120 * root.speedScale))
            easing.type: Easing.InCubic
        }
        SequentialAnimation {
            PauseAnimation { duration: root.isInterrupt ? 0 : Math.max(0, Math.round(50 * root.speedScale)) }
            NumberAnimation {
                target: root
                property: "morphPillOpacity"
                to: root.isClassicMode ? 0.0 : 1.0
                duration: Math.max(1, Math.round(190 * root.speedScale))
                easing.type: Easing.OutCubic
            }
        }

        onFinished: {
            if (root._runningGen !== root.animGeneration || root.phase !== "closing")
                return;
            root.isInterrupt = false;
            root.phase = "idle";
            root.active = false;
            root.morphProgress = 0.0;
            viewMorphAnim.stop();
            root.viewMorphProgress = 0.0;
            root.viewMode = "grid";
            root.menuStack = [];
            root.activeTrayItem = null;
        }
    }

    // Outside click dismiss
    MouseArea {
        anchors.fill: parent
        enabled: root.active && !root.closingDown
        z: 0
        onClicked: mouse => {
            const cardX = classicClip.x + morphCard.x;
            const cardY = classicClip.y + morphCard.y;
            const insideCard = mouse.x >= cardX && mouse.x <= cardX + morphCard.width
                && mouse.y >= cardY && mouse.y <= cardY + morphCard.height;
            if (!insideCard)
                root.collapse();
        }
    }

    // Source tray circle hit-target: allows clicking bar circle anytime (mid-open, open, mid-close) to toggle/interrupt
    MouseArea {
        x: root.startX
        y: root.startY
        width: root.startW
        height: root.startH
        z: 100
        enabled: root.active || root.morphAnimating
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            mouse.accepted = true;
            root.toggle(root.sourcePillItem);
        }
    }

    // Clip slide origin to exclusive-zone + gap boundary in classic mode
    Item {
        id: classicClip

        x: (root.isClassicMode && !root.isHorizontalBar && root.opensRight) ? root.endX : 0
        y: (root.isClassicMode && root.isHorizontalBar && root.barPosition === "top") ? root.endY : 0
        width: (root.isClassicMode && !root.isHorizontalBar)
            ? (root.opensRight ? Math.max(0, root.width - x) : Math.max(0, root.endX + root.animatedCardW))
            : root.width
        height: (root.isClassicMode && root.isHorizontalBar)
            ? (root.barPosition === "top" ? Math.max(0, root.height - y) : Math.max(0, root.endY + root.animatedCardH))
            : root.height
        clip: root.isClassicMode
        z: 1

    // Morphing Tray Container (plain Rectangle avoids StyledRect's Behavior on color fighting per-frame lerp)
    Rectangle {
        id: morphCard

        x: (root.closingDown ? root.lerp(root.closeFromX, root.isClassicMode ? root.slideHiddenX : root.startX, root.closeT) : (root.morphAnimating ? root.morphX : root.endX)) - classicClip.x
        y: (root.closingDown ? root.lerp(root.closeFromY, root.isClassicMode ? root.slideHiddenY : root.startY, root.closeT) : (root.morphAnimating ? root.morphY : root.endY)) - classicClip.y
        width: root.closingDown ? root.lerp(root.closeFromW, root.isClassicMode ? root.closeFromW : root.startW, root.closeT) : (root.morphAnimating ? root.morphW : root.animatedCardW)
        height: root.closingDown ? root.lerp(root.closeFromH, root.isClassicMode ? root.closeFromH : root.startH, root.closeT) : (root.morphAnimating ? root.morphH : root.animatedCardH)
        radius: root.closingDown ? root.lerp(root.closeFromR, root.isClassicMode ? root.endRadius : root.startRadius, root.closeT) : (root.morphAnimating ? root.morphRadius : root.endRadius)
        opacity: root.isClassicMode ? Math.max(0.0, Math.min(1.0, root.morphProgress * 1.35)) : 1.0
        color: {
            if (root.isHuggingMode)
                return "transparent";
            const startCol = root.trayBackground ? Colours.tileSurface : Qt.alpha(Colours.shellTint, 0.0);
            const endCol = Qt.alpha(Colours.shellTint, Colours.darkBaseAlpha);
            const t = root.isClassicMode
                ? 1.0
                : Math.max(0.0, Math.min(1.0, root.morphAnimating ? root.morphProgress : 1.0));
            return root.lerpColor(startCol, endCol, t);
        }
        border.width: 0
        border.color: "transparent"
        clip: true
        z: 1

        // Swallow card background clicks so outside-click backdrop doesn't dismiss
        MouseArea {
            anchors.fill: parent
            z: 0
        }

        // In-flight click absorber: clicking shrinking card during collapse interrupts and re-opens
        MouseArea {
            z: 99
            anchors.fill: parent
            enabled: root.closingDown
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                mouse.accepted = true;
                root.open(root.sourcePillItem);
            }
        }

        // Source tray circle glyph (used when closing from menu view)
        Item {
            anchors.fill: parent
            visible: root.morphPillOpacity > 0.01 && (!root.morphAnimating || root.viewMorphProgress >= 0.05)
            opacity: root.morphPillOpacity
            z: 1

            Item {
                anchors.centerIn: parent
                width: 20
                height: 20
                scale: 0.85 + 0.15 * root.morphPillOpacity

                MaterialIcon {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 1
                    text: "grid_view"
                    iconPointSize: 17
                    color: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                }
            }
        }

        // Shared-element flying tray icon (physically moves between taskbar circle and grid header)
        Item {
            id: flyingHeaderIcon
            readonly property real k: Math.max(0.0, Math.min(1.0, root.morphProgress))
            readonly property real centerX: (morphCard.width - width) * 0.5
            readonly property real centerY: (morphCard.height - height) * 0.5
            visible: root.morphAnimating && root.viewMorphProgress < 0.05
            x: root.lerp(centerX, 14, k)
            y: root.lerp(centerY, 14, k)
            width: 22
            height: 22
            z: 3

            MaterialIcon {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1
                text: "grid_view"
                iconPointSize: 17
                color: root.lerpColor(
                    Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant,
                    Colours.palette.m3primary,
                    flyingHeaderIcon.k
                )
            }
        }

        // Expanded Card Content
        Item {
            id: contentHost
            anchors.fill: parent
            visible: root.morphContentOpacity > 0.01
            opacity: root.morphContentOpacity
            transformOrigin: Item.Center
            scale: root.closingDown ? 1.0 : (0.95 + 0.05 * root.morphContentOpacity)
            transform: Translate {
                y: root.closingDown ? 0 : (1.0 - root.morphContentOpacity) * 6
            }
            z: 2

            // ── VIEW 1: Tray App Grid ──
            Item {
                id: gridView
                anchors.fill: parent
                anchors.margins: 14
                readonly property real t: root.viewMorphProgress
                opacity: Math.max(0.0, 1.0 - t * 2.4)
                visible: opacity > 0.01
                enabled: root.viewMode === "grid" && !root.viewMorphing && !root.closingDown
                transformOrigin: Item.Center
                scale: 1.0 - 0.03 * t

                RowLayout {
                    id: gridHeader
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: Tokens.spacing.small

                    Item {
                        id: gridHeaderIconBadge
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        opacity: (root.morphAnimating && root.viewMorphProgress < 0.05) ? 0.0 : 1.0

                        MaterialIcon {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 1
                            text: "grid_view"
                            iconPointSize: 17
                            color: Colours.palette.m3primary
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("System Tray")
                        textPointSize: Tokens.font.size.normal
                        font.weight: Font.DemiBold
                        color: Colours.palette.m3onSurface
                        elide: Text.ElideRight
                    }

                    StyledRect {
                        visible: TrayService.count > 0
                        Layout.preferredHeight: 22
                        Layout.preferredWidth: Math.max(24, countLbl.implicitWidth + 12)
                        radius: Tokens.rounding.full
                        color: Colours.tileFill
                        border.width: 0
                        border.color: "transparent"

                        StyledText {
                            id: countLbl
                            anchors.centerIn: parent
                            text: String(TrayService.count)
                            textPointSize: Tokens.font.size.smaller
                            font.family: Tokens.font.family.mono
                            font.weight: Font.Bold
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }
                }

                GridLayout {
                    id: trayGrid
                    anchors.top: gridHeader.bottom
                    anchors.topMargin: 10
                    anchors.left: parent.left
                    anchors.right: parent.right
                    columns: root.gridColumns
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: TrayService.items

                        delegate: StyledRect {
                            id: tileRoot
                            required property SystemTrayItem modelData
                            readonly property string itemTitle: modelData
                                ? ((modelData.tooltipTitle && modelData.tooltipTitle.length > 0)
                                    ? modelData.tooltipTitle
                                    : ((modelData.title && modelData.title.length > 0) ? modelData.title : (modelData.id ?? "")))
                                : ""
                            readonly property bool needsAttention: !!modelData && ((modelData.status === "NeedsAttention") || (!!modelData.attentionIcon && modelData.attentionIcon !== ""))

                            Layout.fillWidth: true
                            implicitHeight: 78
                            radius: Math.max(10, root.endRadius - 10)
                            color: Colours.tileFill
                            border.width: 0
                            border.color: "transparent"
                            clip: true
                            opacity: (tileRoot.modelData && root.activeTrayItem === tileRoot.modelData && root.viewMorphProgress > 0.001) ? 0.0 : 1.0

                            StateLayer {
                                anchors.fill: parent
                                radius: tileRoot.radius
                                color: Colours.palette.m3onSurface
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                onClicked: mouse => {
                                    if (!tileRoot.modelData)
                                        return;
                                    if (mouse.button === Qt.MiddleButton) {
                                        TrayService.secondaryActivate(tileRoot.modelData);
                                        root.collapse();
                                        return;
                                    }
                                    root.openItemMenu(tileRoot.modelData, tileRoot.itemTitle, tileRoot, tileIcon);
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 26
                                    height: 26

                                    IconImage {
                                        id: tileIcon
                                        anchors.centerIn: parent
                                        width: 22
                                        height: 22
                                        smooth: true
                                        asynchronous: true
                                        source: tileRoot.modelData ? Icons.getTrayIcon(tileRoot.modelData.id, tileRoot.modelData.icon || tileRoot.modelData.attentionIcon) : ""

                                        layer.enabled: root.recolour
                                        layer.smooth: true
                                        layer.effect: MultiEffect {
                                            colorization: 1.0
                                            colorizationColor: Colours.palette.m3secondary
                                        }
                                    }

                                    Rectangle {
                                        visible: tileRoot.needsAttention
                                        width: 6
                                        height: 6
                                        radius: 3
                                        color: Colours.palette.m3primary
                                        border.width: 0
                                        border.color: "transparent"
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                    }
                                }

                                TrayMarqueeText {
                                    Layout.fillWidth: true
                                    text: tileRoot.itemTitle
                                    running: root.active && !root.morphAnimating && !root.closingDown && root.viewMode === "grid" && !root.viewMorphing
                                }
                            }
                        }
                    }
                }
            }

            // ── Shared-Element Container Transform Layer (Tile <-> Menu Card Morph) ──
            StyledRect {
                id: tileMorphLayer
                readonly property real t: root.viewMorphProgress
                visible: root.viewMorphing && root.activeTrayItem !== null
                z: 3
                x: root.lerp(root.tileStartX, 0, t)
                y: root.lerp(root.tileStartY, 0, t)
                width: root.lerp(root.tileStartW, morphCard.width, t)
                height: root.lerp(root.tileStartH, morphCard.height, t)
                radius: root.lerp(root.tileStartR, morphCard.radius, t)
                color: root.lerpColor(Colours.tileFill, Colours.tileSurface, t)
                border.width: 0
                border.color: "transparent"
                clip: true

                IconImage {
                    id: heroTrayIcon
                    readonly property real t: tileMorphLayer.t
                    readonly property real targetIconX: 14 + 32 + (Tokens.spacing ? Tokens.spacing.small : 8)
                    readonly property real targetIconY: 14 + 7
                    x: root.lerp(root.tileIconX, targetIconX, t) - tileMorphLayer.x
                    y: root.lerp(root.tileIconY, targetIconY, t) - tileMorphLayer.y
                    width: root.lerp(root.tileIconW, 18, t)
                    height: root.lerp(root.tileIconH, 18, t)
                    smooth: true
                    asynchronous: true
                    source: root.activeTrayItem ? Icons.getTrayIcon(root.activeTrayItem.id, root.activeTrayItem.icon || root.activeTrayItem.attentionIcon) : ""

                    layer.enabled: root.recolour
                    layer.smooth: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: Colours.palette.m3secondary
                    }
                }
            }

            // ── VIEW 2: App Menu w/ Top Back Button ──
            Item {
                id: menuView
                anchors.fill: parent
                anchors.margins: 14
                z: 4
                readonly property real revealT: Math.max(0.0, Math.min(1.0, (root.viewMorphProgress - 0.25) / 0.65))
                opacity: revealT
                visible: opacity > 0.01
                enabled: root.viewMode === "menu" && !root.viewMorphing && !root.closingDown

                transform: Translate { y: (1.0 - menuView.revealT) * 8 }

                QsMenuOpener {
                    id: menuOpener
                    menu: root.currentMenuEntry ? root.currentMenuEntry.handle : null
                }

                RowLayout {
                    id: menuHeader
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: Tokens.spacing.small

                    IconButton {
                        id: menuBackBtn
                        implicitWidth: 32
                        implicitHeight: 32
                        type: IconButton.Tonal
                        icon: "arrow_back"
                        iconPointSize: Tokens.font.size.normal
                        onClicked: root.goBack()
                    }

                    IconImage {
                        id: menuHeaderIcon
                        visible: Boolean(root.activeTrayItem)
                        opacity: root.viewMorphing ? 0.0 : 1.0
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        smooth: true
                        asynchronous: true
                        source: root.activeTrayItem ? Icons.getTrayIcon(root.activeTrayItem.id, root.activeTrayItem.icon || root.activeTrayItem.attentionIcon) : ""

                        layer.enabled: root.recolour
                        layer.smooth: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: Colours.palette.m3secondary
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.currentMenuEntry ? root.currentMenuEntry.title : ""
                        textPointSize: Tokens.font.size.normal
                        font.weight: Font.DemiBold
                        color: Colours.palette.m3onSurface
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                }

                Flickable {
                    id: menuScroll
                    anchors.top: menuHeader.bottom
                    anchors.topMargin: 10
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    clip: true
                    contentWidth: width
                    contentHeight: menuContentCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: menuContentCol
                        width: menuScroll.width
                        spacing: 2

                        Repeater {
                            model: menuOpener.children

                            delegate: Item {
                                id: menuRow
                                required property QsMenuEntry modelData

                                visible: !!modelData
                                Layout.fillWidth: true
                                implicitHeight: !modelData ? 0 : (modelData.isSeparator ? 9 : Math.max(34, rowLabel.implicitHeight + Tokens.padding.small * 2))

                                Rectangle {
                                    visible: !!menuRow.modelData && menuRow.modelData.isSeparator
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    height: 1
                                    color: Qt.alpha(Colours.palette.m3outlineVariant, 0.32)
                                }

                                StyledRect {
                                    visible: !!menuRow.modelData && !menuRow.modelData.isSeparator
                                    anchors.fill: parent
                                    radius: Tokens.rounding.small
                                    color: "transparent"
                                    border.width: 0
                                    border.color: "transparent"

                                    StateLayer {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        disabled: !menuRow.modelData || !menuRow.modelData.enabled
                                        onClicked: {
                                            const entry = menuRow.modelData;
                                            if (!entry)
                                                return;
                                            if (entry.hasChildren) {
                                                const nextStack = root.menuStack.slice();
                                                nextStack.push({
                                                    handle: entry,
                                                    title: entry.text || (root.currentMenuEntry ? root.currentMenuEntry.title : "")
                                                });
                                                root.menuStack = nextStack;
                                            } else {
                                                entry.triggered();
                                                root.collapse();
                                            }
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: Tokens.spacing.small

                                        IconImage {
                                            visible: !!menuRow.modelData && menuRow.modelData.icon !== ""
                                            Layout.preferredWidth: 16
                                            Layout.preferredHeight: 16
                                            smooth: true
                                            asynchronous: true
                                            opacity: (menuRow.modelData && menuRow.modelData.enabled) ? 1.0 : 0.38
                                            source: (menuRow.modelData && menuRow.modelData.icon) ? menuRow.modelData.icon : ""
                                        }

                                        StyledText {
                                            id: rowLabel
                                            Layout.fillWidth: true
                                            text: menuRow.modelData ? menuRow.modelData.text : ""
                                            textPointSize: Tokens.font.size.small
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            color: (menuRow.modelData && menuRow.modelData.enabled)
                                                ? Colours.palette.m3onSurface
                                                : Qt.alpha(Colours.palette.m3onSurface, 0.38)
                                        }

                                        MaterialIcon {
                                            visible: !!menuRow.modelData && menuRow.modelData.hasChildren
                                            text: "chevron_right"
                                            iconPointSize: 16
                                            color: (menuRow.modelData && menuRow.modelData.enabled)
                                                ? Colours.palette.m3onSurfaceVariant
                                                : Qt.alpha(Colours.palette.m3onSurface, 0.38)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    }

    component TrayMarqueeText: Item {
        id: mRoot

        required property string text
        property color color: Colours.palette.m3onSurface
        property real textPointSize: Tokens.font.size.smaller
        property bool running: true

        implicitHeight: mPrimary.implicitHeight
        height: implicitHeight
        clip: true

        readonly property real speed: 26
        readonly property real loopSpacing: 20
        readonly property bool needsMarquee: width > 0 && mPrimary.implicitWidth > width + 2
        readonly property real loopDistance: mPrimary.implicitWidth + loopSpacing

        function syncMarquee() {
            mAnim.stop();
            mRow.scrollX = 0;
            if (mRoot.running && mRoot.needsMarquee && mRoot.visible && mRoot.width > 0)
                mAnim.start();
        }

        onTextChanged: syncMarquee()
        onNeedsMarqueeChanged: syncMarquee()
        onRunningChanged: syncMarquee()
        onVisibleChanged: syncMarquee()

        Row {
            id: mRow
            spacing: mRoot.loopSpacing
            property real scrollX: 0

            x: mRoot.needsMarquee ? scrollX : Math.max(0, Math.round((mRoot.width - mPrimary.implicitWidth) * 0.5))
            height: parent.height

            StyledText {
                id: mPrimary
                text: mRoot.text
                color: mRoot.color
                textPointSize: mRoot.textPointSize
                font.weight: Font.Medium
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideNone
            }

            StyledText {
                text: mRoot.text
                color: mRoot.color
                textPointSize: mRoot.textPointSize
                font.weight: Font.Medium
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                visible: mRoot.needsMarquee
                elide: Text.ElideNone
            }
        }

        SequentialAnimation {
            id: mAnim
            running: mRoot.running && mRoot.needsMarquee && mRoot.visible && mRoot.width > 0
            loops: Animation.Infinite

            PauseAnimation { duration: 1200 }
            NumberAnimation {
                target: mRow
                property: "scrollX"
                to: -mRoot.loopDistance
                duration: Math.max(1200, mRoot.loopDistance * 1000 / mRoot.speed)
                easing.type: Easing.Linear
            }
            PropertyAction {
                target: mRow
                property: "scrollX"
                value: 0
            }
        }
    }
}
