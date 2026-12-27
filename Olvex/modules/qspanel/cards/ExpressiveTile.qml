import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import M3Shapes
import Olvex.Config
import qs.components
import qs.components.controls as Controls
import qs.components.icons
import qs.services

// Android 16 / Material 3 Expressive Quick Settings Tile
// Supports 4 behaviors cleanly:
//   1. 1x1 Compact (centered icon, tap toggles + flashes footer label)
//   2. 2x1 Single-Target (icon + title + subtitle capsule/squircle)
//   3. 2x1 Dual-Target Split (capsule outer shell + morphing inner icon button on left + detail area on right)
//   4. 2x1 Power Slider Pill (3-icon sliding switcher for Power Saver / Balanced / Performance)
StyledRect {
    id: root

    // ── Tile Identity & State ───────────────────────────────────────────────
    property string tileId: ""
    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property int colSpan: 1 // 1 or 2
    property bool active: false
    property bool splitTarget: false
    property bool hasDialog: false
    property bool disabled: false
    property bool deviceConnected: false
    property real wifiStrength: 1.0
    property bool isExpanding: false
    property bool isPanelVisible: true

    // Compatibility surface read by ExpansionOverlay.qml
    readonly property bool isExpressiveTile: true
    property alias checked: root.active
    property alias label: root.title
    property alias stateText: root.subtitle
    property color stateTextColour: Colours.palette.m3onSurfaceVariant

    // ── Grid & Edit Mode Metrics ────────────────────────────────────────────
    property bool editMode: false
    property bool selected: false
    property real cellW: 78
    property real cellH: 62
    property real gap: 8
    property real slotX: 0
    property real slotY: 0
    property real dragWidthOverride: -1
    property real morphWidth: -1
    property bool snapPos: false
    readonly property bool isResizing: root.dragWidthOverride >= 0

    // Material 3 Expressive Neighbor Squeeze offsets (animated smoothly outside Edit Mode)
    property real squeezeXTarget: 0
    property real squeezeWTarget: 0
    property real squeezeXOffset: root.editMode ? 0 : root.squeezeXTarget
    property real squeezeWOffset: root.editMode ? 0 : root.squeezeWTarget

    // Live drag-and-drop reorder state (active only in Edit Mode)
    property bool isDraggingReorder: false
    property real dragX: 0
    property real dragY: 0

    // Modes outside Edit Mode when colSpan === 2
    readonly property bool isSplit: root.colSpan === 2 && !root.isPowerSlider && !root.editMode
    readonly property bool isDualTarget: root.isSplit && root.hasDialog
    readonly property bool isPowerSlider: root.tileId === "powerProfile" && root.colSpan === 2 && !root.editMode

    // Smooth 0..1 factor tracking width transition between 1x1 and 2x1
    readonly property real targetW: root.colSpan === 2 ? (root.cellW * 2 + root.gap) : root.cellW
    readonly property real spanProgress: Math.max(0, Math.min(1, (root.width - root.cellW) / Math.max(1, root.cellW + root.gap)))

    property bool _powerBtnPressed: false
    readonly property bool isTilePressed: !root.editMode && (root.isDualTarget
        ? (leftMouse.pressed || rightState.pressed)
        : (root.isPowerSlider ? root._powerBtnPressed : fullState.pressed))
    onIsTilePressedChanged: root.pressStateChanged(root.isTilePressed)

    readonly property bool tileHovered: !root.editMode && !root.isExpanding && root.isPanelVisible && !root.isTilePressed && (
        root.isPowerSlider
            ? powerHoverHandler.hovered
            : (root.isDualTarget ? (leftMouse.isHovered || rightState.isHovered) : fullState.isHovered)
    )

    readonly property real baseRadius: {
        if (root.editMode || root.isPowerSlider)
            return root.height / 2;
        return root.active ? Math.round(root.height * 0.30) : (root.height / 2);
    }
    readonly property real innerWellRadius: {
        if (root.editMode || root.disabled)
            return innerWell.height / 2;
        const base = root.active ? Math.round(innerWell.height * 0.28) : (innerWell.height / 2);
        return leftMouse.pressed ? Math.max(10, base - 3) : base;
    }

    property bool _layoutReady: false
    Component.onCompleted: Qt.callLater(() => root._layoutReady = true)

    onEditModeChanged: {
        if (!editMode) {
            isDraggingReorder = false;
            dragWidthOverride = -1;
            selected = false;
            fullState.dragMoved = false;
        }
    }

    signal toggled
    signal detailRequested
    signal selectRequested
    signal removeRequested
    signal colSpanPreview(int newSpan)
    signal colSpanCommitted(int newSpan)
    signal tappedCompact(string labelText)
    signal dragReorderStarted
    signal dragReorderMoved(real centerX, real centerY)
    signal dragReorderEnded
    signal pressStateChanged(bool isPressed)

    // ── Outer Box Geometry & Morph Physics ──────────────────────────────────
    x: root.isDraggingReorder ? root.dragX : (root.slotX + root.squeezeXOffset)
    y: root.isDraggingReorder ? root.dragY : root.slotY
    z: root.isDraggingReorder ? 100 : (root.isTilePressed ? 10 : (root.selected ? 20 : 1))
    width: root.isResizing ? root.dragWidthOverride : (root.morphWidth >= 0 ? root.morphWidth : (root.targetW + root.squeezeWOffset))
    height: root.cellH
    opacity: root.isDraggingReorder ? 0.92 : (root.isExpanding ? 0 : 1)

    radius: (!root.editMode && !root.isPowerSlider && root.isTilePressed)
        ? Math.max(12, root.baseRadius - (root.active ? 3 : 8))
        : root.baseRadius

    scale: root.isDraggingReorder
        ? 1.04
        : (root.editMode
            ? (root.selected ? 1.0 : (fullState.pressed ? 0.94 : 1.0))
            : 1.0)

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        yScale: (root.isTilePressed && root.colSpan === 1) ? 0.96 : 1.0
        Behavior on yScale {
            Anim { type: Anim.FastEffects }
        }
    }

    readonly property real tileAlpha: Colours.transparencyEnabled
        ? (Colours.light
            ? Math.max(0.62, Math.min(0.82, Colours.transparencyLayers + 0.38))
            : Math.max(0.52, Math.min(0.76, Colours.transparencyLayers + 0.28)))
        : 1.0
    readonly property real activeTileAlpha: Colours.transparencyEnabled ? 0.92 : 1.0

    readonly property color inactiveTileColor: Qt.alpha(
        Colours.light
            ? Colours.tintContainer(Colours.containerAtLevel(2), 0.16)
            : Colours.opaqueDarkContainer(3),
        root.tileAlpha
    )
    readonly property color inactiveWellColor: Colours.light
        ? Colours.palette.m3secondaryContainer
        : Qt.tint(Colours.opaqueDarkContainer(4), Qt.alpha(Colours.palette.m3onSurface, 0.08))

    color: {
        if (root.editMode)
            return Qt.alpha(Colours.palette.m3surfaceContainerHigh, root.tileAlpha);
        if (root.isSplit || root.isPowerSlider)
            return root.inactiveTileColor;
        if (root.disabled)
            return Qt.alpha(Colours.palette.m3surfaceContainer, root.tileAlpha);
        return root.active ? Qt.alpha(Colours.palette.m3primary, root.activeTileAlpha) : root.inactiveTileColor;
    }

    // Strict zero border in normal mode; 2px selection outline in Edit Mode
    border.width: (root.editMode && (root.selected || root.isDraggingReorder)) ? 2 : 0
    border.color: (root.editMode && (root.selected || root.isDraggingReorder)) ? Colours.palette.m3primary : "transparent"

    Behavior on squeezeXOffset {
        enabled: root._layoutReady && !root.editMode
        NumberAnimation { duration: Math.round(Tokens.anim.durations.expressiveFastSpatial * 0.6); easing: Tokens.anim.expressiveDefaultSpatial }
    }
    Behavior on squeezeWOffset {
        enabled: root._layoutReady && !root.editMode
        NumberAnimation { duration: Math.round(Tokens.anim.durations.expressiveFastSpatial * 0.6); easing: Tokens.anim.expressiveDefaultSpatial }
    }
    Behavior on x {
        enabled: root._layoutReady && (root.editMode || root.morphWidth >= 0) && !root.isDraggingReorder && !root.snapPos
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }
    Behavior on y {
        enabled: root._layoutReady && !root.isDraggingReorder && !root.snapPos
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }
    Behavior on width {
        enabled: root._layoutReady && (root.editMode || root.morphWidth >= 0) && !root.isResizing && !root.snapPos
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }
    Behavior on radius {
        enabled: root._layoutReady && !root.snapPos
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on scale {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on color {
        enabled: root._layoutReady && !root.snapPos
        CAnim {}
    }
    Behavior on opacity {
        enabled: root.editMode
        Anim { type: Anim.FastEffects }
    }

    // ── Resolved Foreground Colors ──────────────────────────────────────────
    readonly property color iconColor: {
        if (root.disabled)
            return Qt.alpha(Colours.palette.m3onSurface, 0.38);
        if (root.editMode)
            return Colours.palette.m3onSurface;
        if (root.isSplit)
            return root.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface;
        return root.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface;
    }

    readonly property color titleColor: {
        if (root.disabled)
            return Qt.alpha(Colours.palette.m3onSurface, 0.38);
        if (root.editMode || root.isSplit)
            return Colours.palette.m3onSurface;
        return root.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface;
    }

    readonly property color subtitleColor: {
        if (root.disabled)
            return Qt.alpha(Colours.palette.m3onSurface, 0.38);
        if (root.editMode || root.isSplit)
            return Colours.palette.m3onSurfaceVariant;
        return root.active ? Qt.alpha(Colours.palette.m3onPrimary, 0.80) : Colours.palette.m3onSurfaceVariant;
    }

    HoverHandler {
        id: powerHoverHandler
        enabled: root.isPowerSlider && !root.editMode && root.isPanelVisible
    }

    Item {
        id: tooltipTarget
        anchors.fill: parent
        readonly property bool hovered: root.tileHovered
    }

    Controls.Tooltip {
        target: tooltipTarget
        side: Controls.Tooltip.Top
        delay: 450
        bgColor: Qt.rgba(Colours.tileSurface.r, Colours.tileSurface.g, Colours.tileSurface.b, 1.0)
        text: root.subtitle !== "" ? (root.title + " • " + root.subtitle) : root.title
    }

    // ── Hit Surfaces ────────────────────────────────────────────────────────
    // Seamless full-tile hover + click ripple for 2x1 split tiles (follows outer radius)
    StateLayer {
        id: splitFullState
        anchors.fill: parent
        radius: root.radius
        visible: root.isDualTarget && !root.editMode
        disabled: root.disabled
        acceptedButtons: Qt.NoButton
        hoverEnabled: false
        cursorShape: Qt.ArrowCursor
        manualPressOverride: leftMouse.pressed || rightState.pressed
        color: Colours.palette.m3onSurface
        stateOpacity: (visible && !root.disabled && (leftMouse.isHovered || rightState.isHovered))
            ? ((leftMouse.pressed || rightState.pressed) ? 0.12 : 0.08)
            : 0
    }

    // Single-target full tile hit layer (non-dual-target/non-power-slider or edit mode)
    StateLayer {
        id: fullState
        anchors.fill: parent
        radius: root.radius
        visible: (!root.isDualTarget && !root.isPowerSlider) || root.editMode
        disabled: root.disabled && !root.editMode
        preventStealing: root.editMode
        color: (!root.editMode && !root.isSplit && root.active) ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface

        property real pressParentX: 0
        property real pressParentY: 0
        property real startSlotX: 0
        property real startSlotY: 0
        property bool dragMoved: false

        onPressed: mouse => {
            if (!root.editMode || !root.parent) {
                dragMoved = false;
                return;
            }
            const pt = mapToItem(root.parent, mouse.x, mouse.y);
            pressParentX = pt.x;
            pressParentY = pt.y;
            startSlotX = root.x;
            startSlotY = root.y;
            dragMoved = false;
        }

        onPositionChanged: mouse => {
            if (!pressed || !root.editMode || !root.parent)
                return;
            const pt = mapToItem(root.parent, mouse.x, mouse.y);
            const dx = pt.x - pressParentX;
            const dy = pt.y - pressParentY;
            if (!dragMoved && (dx * dx + dy * dy) > 100) {
                dragMoved = true;
                root.dragX = startSlotX + dx;
                root.dragY = startSlotY + dy;
                root.isDraggingReorder = true;
                root.dragReorderStarted();
            } else if (dragMoved) {
                root.dragX = startSlotX + dx;
                root.dragY = startSlotY + dy;
                root.dragReorderMoved(root.dragX + root.width / 2, root.dragY + root.height / 2);
            }
        }

        onReleased: {
            if (dragMoved) {
                dragMoved = false;
                root.isDraggingReorder = false;
                root.dragReorderEnded();
            }
        }

        onCanceled: {
            if (dragMoved) {
                dragMoved = false;
                root.isDraggingReorder = false;
                root.dragReorderEnded();
            }
        }

        onClicked: mouse => {
            if (mouse.wasHeld || dragMoved)
                return;
            if (root.editMode) {
                root.selectRequested();
                return;
            }
            if (root.hasDialog && root.colSpan === 2 && !root.splitTarget) {
                root.detailRequested();
                return;
            }
            root.toggled();
            if (root.colSpan === 1)
                root.tappedCompact(root.title);
        }

        onPressAndHold: {
            if (!root.editMode)
                root.detailRequested();
        }

        TapHandler {
            enabled: !root.editMode && root.hasDialog
            acceptedButtons: Qt.RightButton
            onTapped: root.detailRequested()
        }
    }

    // Dual-target Split Tile Right Hit Layer (Detail Dialog)
    Item {
        id: splitRightZone
        visible: root.isDualTarget && !root.editMode
        anchors.left: innerWell.right
        anchors.leftMargin: 4
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        StateLayer {
            id: rightState
            anchors.fill: parent
            showHoverBackground: false
            showPressBackground: false
            showRipple: false
            radius: 0
            topLeftRadius: 0
            bottomLeftRadius: 0
            topRightRadius: root.radius
            bottomRightRadius: root.radius
            disabled: root.disabled
            preventStealing: false
            color: Colours.palette.m3onSurface
            onPressed: mouse => {
                const pt = mapToItem(splitFullState, mouse.x, mouse.y);
                splitFullState.press(pt.x, pt.y);
            }
            onClicked: mouse => {
                if (mouse.wasHeld)
                    return;
                root.detailRequested();
            }
            onPressAndHold: root.detailRequested()
        }
    }

    // ── 3-Icon Sliding Power Profile Pill (when powerProfile is 2x1 normal) ─
    Item {
        id: powerSliderRow
        visible: root.isPowerSlider
        anchors.fill: parent
        anchors.margins: 6

        readonly property int activeIndex: {
            const p = PowerProfiles.profile;
            if (p === PowerProfile.PowerSaver)
                return 0;
            if (p === PowerProfile.Performance)
                return 2;
            return 1;
        }
        readonly property real pillBtnSize: height
        property real indicatorFrac: activeIndex === 0 ? 0.0 : (activeIndex === 2 ? 1.0 : 0.5)
        Behavior on indicatorFrac {
            enabled: root._layoutReady && !root.snapPos
            Anim { type: Anim.DefaultSpatial }
        }

        MaterialShape {
            id: powerIndicator
            shape: MaterialShape.Cookie12Sided
            width: powerSliderRow.pillBtnSize
            height: powerSliderRow.pillBtnSize
            y: 0
            x: Math.max(0, (powerSliderRow.width - powerSliderRow.pillBtnSize) * powerSliderRow.indicatorFrac)
            color: Colours.palette.m3primary
            rotation: x * (180 / (Math.PI * Math.max(1, width * 0.5))) * 0.55
        }

        ProfileBtn {
            x: 0
            y: 0
            width: powerSliderRow.pillBtnSize
            height: powerSliderRow.pillBtnSize
            btnIndex: 0
            profileValue: PowerProfile.PowerSaver
            iconName: "energy_savings_leaf"
            isActive: powerSliderRow.activeIndex === 0
        }

        ProfileBtn {
            x: Math.max(0, (powerSliderRow.width - powerSliderRow.pillBtnSize) / 2)
            y: 0
            width: powerSliderRow.pillBtnSize
            height: powerSliderRow.pillBtnSize
            btnIndex: 1
            profileValue: PowerProfile.Balanced
            iconName: "balance"
            isActive: powerSliderRow.activeIndex === 1
        }

        ProfileBtn {
            x: Math.max(0, powerSliderRow.width - powerSliderRow.pillBtnSize)
            y: 0
            width: powerSliderRow.pillBtnSize
            height: powerSliderRow.pillBtnSize
            btnIndex: 2
            profileValue: PowerProfile.Performance
            iconName: "rocket_launch"
            isActive: powerSliderRow.activeIndex === 2
        }
    }

    component ProfileBtn: Item {
        id: profBtn
        required property int btnIndex
        required property int profileValue
        required property string iconName
        required property bool isActive

        readonly property real btnFrac: btnIndex === 0 ? 0.0 : (btnIndex === 2 ? 1.0 : 0.5)
        readonly property bool suppressHighlight: isActive || Math.abs(powerSliderRow.indicatorFrac - btnFrac) < 0.25

        StateLayer {
            anchors.fill: parent
            radius: parent.height / 2
            preventStealing: false
            showHoverBackground: !profBtn.suppressHighlight
            showPressBackground: !profBtn.suppressHighlight
            showRipple: !profBtn.suppressHighlight
            color: profBtn.isActive ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
            onPressedChanged: root._powerBtnPressed = pressed
            onClicked: PowerProfiles.profile = profBtn.profileValue
            onPressAndHold: root.detailRequested()
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: profBtn.iconName
            iconPointSize: Tokens.font.size.normal + 3
            color: profBtn.isActive ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
            fill: profBtn.isActive ? 1 : 0

            Behavior on fill {
                Anim {}
            }
        }
    }

    // ── Inner Icon Well (Always centered at 1x1, left-aligned at 2x1) ────────
    readonly property real wellSize: Math.max(36, root.height - 12)
    readonly property real iconCenterX: (root.width - wellSize) / 2
    readonly property real iconLeftX: root.isSplit ? 6 : 8

    readonly property bool useM3Shapes: (Config.qspanel && Config.qspanel.useM3Shapes !== undefined) ? Config.qspanel.useM3Shapes : true
    readonly property bool isEthernetActive: root.tileId === "wifi" && Boolean(Nmcli.hasEthernetHw && Nmcli.activeEthernet && Nmcli.activeEthernet.connected)

    readonly property int wellTargetShape: {
        if (!root.useM3Shapes)
            return root.active ? MaterialShape.Square : MaterialShape.Circle;
        switch (root.tileId) {
        case "wifi":
            return root.active ? (root.isEthernetActive ? MaterialShape.Slanted : MaterialShape.Fan) : MaterialShape.Circle;
        case "dnd":
            return root.active ? MaterialShape.Arch : MaterialShape.Ghostish;
        case "airplane":
            return root.active ? MaterialShape.Arrow : MaterialShape.Circle;
        case "nightLight":
            return root.active ? MaterialShape.Sunny : MaterialShape.Circle;
        case "themeMode":
            return root.active ? MaterialShape.VerySunny : MaterialShape.Circle;
        case "doNotDisturb":
            return root.active ? MaterialShape.SemiCircle : MaterialShape.Circle;
        case "bluetooth":
            return root.active ? MaterialShape.Gem : MaterialShape.Circle;
        case "warp":
        case "vpn":
            return root.active ? MaterialShape.Pentagon : MaterialShape.Circle;
        case "gameMode":
            return root.active ? MaterialShape.Clover4Leaf : MaterialShape.Circle;
        case "recorder":
            return root.active ? MaterialShape.Cookie9Sided : MaterialShape.Circle;
        case "mic":
            return root.active ? MaterialShape.Bun : MaterialShape.Circle;
        case "idleInhibit":
            return root.active ? MaterialShape.Puffy : MaterialShape.Circle;
        case "displayProjection":
        case "osk":
            return root.active ? MaterialShape.Square : MaterialShape.Circle;
        default:
            return root.active ? MaterialShape.Square : MaterialShape.Circle;
        }
    }

    readonly property real wellTargetRotation: {
        if (!root.useM3Shapes || !root.active)
            return 0;
        if (root.tileId === "wifi" && !root.isEthernetActive)
            return -45;
        if (root.tileId === "doNotDisturb")
            return -35;
        return 0;
    }

    readonly property real wellShapeSize: {
        if (root.useM3Shapes && root.active && ((root.tileId === "wifi" && !root.isEthernetActive) || root.tileId === "doNotDisturb"))
            return Math.round(root.wellSize * 0.70);
        return root.wellSize;
    }

    readonly property real wellShapeYOffset: {
        if (root.useM3Shapes && root.isSplit && root.active && root.tileId === "wifi" && !root.isEthernetActive)
            return -3.5;
        return 0;
    }

    readonly property real wellIconYOffset: {
        if (root.useM3Shapes && root.isSplit && root.active && root.tileId === "wifi" && !root.isEthernetActive)
            return -1;
        return 0;
    }

    readonly property color wellFillColor: {
        if (root.disabled)
            return Qt.alpha(Colours.palette.m3onSurface, 0.08);
        const base = root.active ? Colours.palette.m3primary : root.inactiveWellColor;
        if (root.isDualTarget && leftMouse.pressed)
            return Qt.tint(base, Qt.alpha(root.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface, 0.14));
        return base;
    }

    StyledRect {
        id: innerWell

        visible: !root.isPowerSlider
        y: (parent.height - height) / 2
        x: root.iconCenterX * (1 - root.spanProgress) + root.iconLeftX * root.spanProgress
        width: root.wellSize
        height: root.wellSize
        radius: root.innerWellRadius
        border.width: 0
        border.color: "transparent"
        color: "transparent"

        scale: (root.isDualTarget && leftMouse.pressed) ? 0.92 : 1.0

        Behavior on radius {
            enabled: root._layoutReady
            Anim { type: Anim.DefaultSpatial }
        }
        Behavior on scale {
            Anim { type: Anim.FastEffects }
        }

        MaterialShape {
            id: wellShape
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.wellShapeYOffset
            visible: root.isSplit
            implicitSize: root.wellShapeSize
            antialiasing: true
            smooth: true
            shape: root.wellTargetShape
            rotation: root.wellTargetRotation
            color: root.wellFillColor
            strokeColor: "transparent"
            strokeWidth: 0
            animationDuration: Tokens.anim.durations.expressiveFastSpatial
            animationEasing: Tokens.anim.expressiveFastSpatial

            Behavior on color {
                enabled: root._layoutReady
                CAnim {}
            }
            Behavior on rotation {
                enabled: root._layoutReady
                Anim { type: Anim.DefaultSpatial }
            }
        }

        StateLayer {
            id: leftMouse
            anchors.fill: parent
            radius: innerWell.radius
            showHoverBackground: false
            showRipple: false
            visible: root.isDualTarget && !root.editMode
            disabled: root.disabled
            preventStealing: false
            color: "transparent"
            onClicked: mouse => {
                if (mouse.wasHeld)
                    return;
                root.toggled();
            }
            onPressAndHold: root.detailRequested()
        }

        Loader {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.wellIconYOffset
            sourceComponent: {
                if (root.tileId === "wifi" && !root.isEthernetActive)
                    return wifiIconComp;
                if (root.tileId === "bluetooth")
                    return btIconComp;
                if (root.tileId === "dnd")
                    return bellIconComp;
                if (root.tileId === "mic")
                    return micIconComp;
                return materialIconComp;
            }
        }
    }

    Component {
        id: wifiIconComp
        WifiLottieIcon {
            size: 22
            wifiEnabled: !root.disabled && root.active
            connected: !root.disabled && root.active
            signalStrength: root.wifiStrength
            color: root.iconColor
        }
    }

    Component {
        id: btIconComp
        BluetoothLottieIcon {
            size: 22
            connected: !root.disabled && root.active
            deviceConnected: !root.disabled && root.deviceConnected
            color: root.iconColor
        }
    }

    Component {
        id: bellIconComp
        BellLottieIcon {
            size: 24
            muted: !root.editMode && root.active
            color: root.iconColor
            activeMutedColor: root.iconColor
            knockoutColor: root.isSplit ? root.wellFillColor : root.color
        }
    }

    Component {
        id: micIconComp
        MicLottieIcon {
            size: 22
            muted: !root.active
            inputLevel: (typeof Audio !== "undefined" && Audio.source) ? (Audio.sourceVolume ?? 0.0) : 0.0
            color: root.iconColor
            activeMutedColor: root.iconColor
        }
    }

    Component {
        id: materialIconComp
        MaterialIcon {
            text: root.icon
            fill: (!root.editMode && root.active) ? 1 : 0
            color: root.iconColor
            iconPointSize: Tokens.font.size.normal + 3
        }
    }

    // ── Text Block (Clips + fades in cleanly across 1x1 -> 2x1 morph) ───────
    Item {
        id: labelClip

        anchors.left: innerWell.right
        anchors.leftMargin: root.isSplit ? 8 : 4
        anchors.right: parent.right
        anchors.rightMargin: (root.editMode && root.selected) ? 16 : 12
        anchors.verticalCenter: parent.verticalCenter
        height: textCol.implicitHeight
        clip: root.spanProgress > 0 && root.spanProgress < 1
        opacity: root.isPowerSlider
            ? 0
            : Math.max(0, Math.min(1, (root.width - root.cellW * 1.25) / Math.max(1, root.cellW * 0.45)))
        visible: !root.isPowerSlider && opacity > 0.01 && width > 8

        ColumnLayout {
            id: textCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 1

            StyledText {
                Layout.fillWidth: true
                text: root.title
                color: root.titleColor
                textPointSize: Tokens.font.size.small
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: root.subtitle
                visible: text !== ""
                color: root.subtitleColor
                textPointSize: Math.max(10, Tokens.font.size.smaller)
                elide: Text.ElideRight
            }
        }
    }

    // ── Edit Mode Morphing Action Handle ('−' Remove Badge <-> Resize Thumb) ─
    Rectangle {
        id: actionHandle

        visible: root.editMode && !root.isDraggingReorder
        z: 22
        antialiasing: true
        smooth: true

        property real morphT: root.selected ? 1.0 : 0.0
        Behavior on morphT {
            enabled: root._layoutReady && root.editMode && !root.snapPos
            NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        }

        property real pressStretch: root.isResizing ? 1.0 : 0.0
        Behavior on pressStretch {
            enabled: root._layoutReady && root.editMode
            NumberAnimation { duration: 140; easing.type: Easing.OutBack }
        }

        readonly property real selectedW: 14 + 2 * pressStretch
        readonly property real selectedH: 38 + 4 * pressStretch

        width: 22 + (selectedW - 22) * morphT
        height: 22 + (selectedH - 22) * morphT
        radius: Math.max(0, 11 + (width / 2 - 11) * morphT)
        x: (root.width - 18) + ((root.width - width / 2) - (root.width - 18)) * morphT
        y: -4 + (((root.height - height) / 2) - (-4)) * morphT
        color: Colours.palette.m3primary
        border.width: root.selected ? 0 : 1.5
        border.color: root.selected ? "transparent" : Colours.palette.m3surfaceContainerLow

        Rectangle {
            id: actionDash
            anchors.centerIn: parent
            width: 10 + 4 * actionHandle.morphT
            height: 2.2 + 0.3 * actionHandle.morphT
            radius: 1.5
            rotation: 90 * actionHandle.morphT
            color: Colours.palette.m3onPrimary
            antialiasing: true
        }

        MouseArea {
            id: handleDragMouse
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            preventStealing: true
            cursorShape: root.selected ? Qt.SizeHorCursor : Qt.PointingHandCursor

            property real pressParentX: 0
            property real startW: 0
            property int _initialSpan: 1
            property int _lastPreviewSpan: 1

            onPressed: mouse => {
                mouse.accepted = true;
                if (!root.selected)
                    return;
                startW = root.width;
                _initialSpan = root.colSpan;
                _lastPreviewSpan = root.colSpan;
                pressParentX = mapToItem(root.parent, mouse.x, 0).x;
            }

            onPositionChanged: mouse => {
                if (!pressed || !root.selected)
                    return;
                const curParentX = mapToItem(root.parent, mouse.x, 0).x;
                const minW = root.cellW;
                const maxW = root.cellW * 2 + root.gap;
                const nextW = Math.max(minW, Math.min(maxW, startW + (curParentX - pressParentX)));
                root.dragWidthOverride = nextW;
                const targetSpan = nextW < (root.cellW * 1.5) ? 1 : 2;
                if (targetSpan !== _lastPreviewSpan) {
                    _lastPreviewSpan = targetSpan;
                    root.colSpanPreview(targetSpan);
                }
            }

            onReleased: {
                if (!root.selected)
                    return;
                const previewWidth = root.dragWidthOverride >= 0 ? root.dragWidthOverride : root.width;
                const targetSpan = previewWidth < (root.cellW * 1.5) ? 1 : 2;
                if (targetSpan !== _initialSpan)
                    root.colSpanCommitted(targetSpan);
                root.dragWidthOverride = -1;
            }

            onCanceled: {
                if (root.selected && _lastPreviewSpan !== _initialSpan)
                    root.colSpanPreview(_initialSpan);
                root.dragWidthOverride = -1;
            }

            onClicked: {
                if (!root.selected)
                    root.removeRequested();
            }
        }
    }
}
