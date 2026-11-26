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
            : (root.isDualTarget ? (leftMouse.containsMouse || rightState.containsMouse) : fullState.containsMouse)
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

    signal toggled
    signal detailRequested
    signal selectRequested
    signal removeRequested
    signal colSpanCommitted(int newSpan)
    signal tappedCompact(string labelText)
    signal dragReorderStarted
    signal dragReorderMoved(real centerX, real centerY)
    signal dragReorderEnded
    signal pressStateChanged(bool isPressed)

    // ── Outer Box Geometry & Morph Physics ──────────────────────────────────
    x: root.isDraggingReorder ? root.dragX : (root.slotX + root.squeezeXOffset)
    y: root.isDraggingReorder ? root.dragY : root.slotY
    z: root.isDraggingReorder ? 50 : (root.isTilePressed ? 10 : (root.selected ? 20 : 1))
    width: root.isResizing ? root.dragWidthOverride : (root.morphWidth >= 0 ? root.morphWidth : (root.targetW + root.squeezeWOffset))
    height: root.cellH
    opacity: root.isDraggingReorder ? 0.92 : (root.isExpanding ? 0 : 1)

    radius: (!root.editMode && !root.isPowerSlider && root.isTilePressed)
        ? Math.max(12, root.baseRadius - (root.active ? 3 : 8))
        : root.baseRadius

    scale: root.isDraggingReorder
        ? 1.05
        : (root.editMode
            ? (root.selected ? 1.0 : (fullState.pressed ? 0.94 : 1.0))
            : 1.0)

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        yScale: root.isTilePressed ? 0.96 : 1.0
        Behavior on yScale {
            Anim { type: Anim.FastEffects }
        }
    }

    readonly property color inactiveTileColor: Colours.light
        ? Colours.tintContainer(Colours.containerAtLevel(2), 0.16)
        : Colours.opaqueDarkContainer(3)
    readonly property color inactiveWellColor: Colours.light
        ? Colours.palette.m3secondaryContainer
        : Qt.tint(Colours.opaqueDarkContainer(4), Qt.alpha(Colours.palette.m3onSurface, 0.08))

    color: {
        if (root.editMode) {
            if (root.disabled)
                return Colours.palette.m3surfaceContainer;
            return root.active
                ? Qt.tint(root.inactiveTileColor, Qt.alpha(Colours.palette.m3primary, 0.22))
                : root.inactiveTileColor;
        }
        if (root.isSplit || root.isPowerSlider)
            return root.inactiveTileColor;
        if (root.disabled)
            return Colours.palette.m3surfaceContainer;
        return root.active ? Colours.palette.m3primary : root.inactiveTileColor;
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
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on y {
        enabled: root._layoutReady && !root.isDraggingReorder && !root.snapPos
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on width {
        enabled: root._layoutReady && (root.editMode || root.morphWidth >= 0) && !root.isResizing && !root.snapPos
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on radius {
        enabled: root._layoutReady && !root.snapPos
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on scale {
        Anim { type: Anim.FastEffects }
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
        stateOpacity: (visible && !root.disabled && (leftMouse.containsMouse || rightState.containsMouse))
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
            if (!dragMoved && (dx * dx + dy * dy) > 64) {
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

        onClicked: {
            if (dragMoved)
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
            if (!root.editMode && root.hasDialog)
                root.detailRequested();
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
            onClicked: root.detailRequested()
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
        readonly property real indicatorTargetX: {
            if (activeIndex === 0)
                return 0;
            if (activeIndex === 2)
                return Math.max(0, width - pillBtnSize);
            return Math.max(0, (width - pillBtnSize) / 2);
        }

        MaterialShape {
            id: powerIndicator
            shape: MaterialShape.Cookie12Sided
            width: powerSliderRow.pillBtnSize
            height: powerSliderRow.pillBtnSize
            y: 0
            x: powerSliderRow.indicatorTargetX
            color: Colours.palette.m3primary
            rotation: x * (180 / (Math.PI * Math.max(1, width * 0.5))) * 0.55

            Behavior on x {
                enabled: root._layoutReady
                Anim { type: Anim.DefaultSpatial }
            }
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

        StateLayer {
            anchors.fill: parent
            radius: parent.height / 2
            preventStealing: false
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

    readonly property int wellTargetShape: {
        switch (root.tileId) {
        case "wifi":
            return root.active ? MaterialShape.Fan : MaterialShape.Circle;
        case "dnd":
            return root.active ? MaterialShape.Arch : MaterialShape.Ghostish;
        case "airplane":
            return root.active ? MaterialShape.Arrow : MaterialShape.Circle;
        case "nightLight":
            return root.active ? MaterialShape.Sunny : MaterialShape.Circle;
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
        if (!root.active)
            return 0;
        if (root.tileId === "wifi")
            return -45;
        if (root.tileId === "doNotDisturb")
            return -35;
        return 0;
    }

    readonly property real wellShapeSize: {
        if (root.active && (root.tileId === "wifi" || root.tileId === "doNotDisturb"))
            return Math.round(root.wellSize * 0.70);
        return root.wellSize;
    }

    readonly property real wellShapeYOffset: {
        if (root.isSplit && root.active && root.tileId === "wifi")
            return -3.5;
        return 0;
    }

    readonly property real wellIconYOffset: {
        if (root.isSplit && root.active && root.tileId === "wifi")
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
            onClicked: root.toggled()
        }

        Loader {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.wellIconYOffset
            sourceComponent: {
                if (root.tileId === "wifi")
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
        anchors.rightMargin: (root.editMode && root.selected) ? 20 : (root.editMode ? 16 : 12)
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

    // ── Edit Mode Circular Quick-Remove Badge ('−' when unselected) ─────────
    StyledRect {
        id: removeBadge
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: -4
        anchors.rightMargin: -4
        width: 20
        height: 20
        radius: 10
        z: 18
        color: Colours.palette.m3surfaceContainerHighest
        border.width: 0
        border.color: "transparent"
        opacity: (root.editMode && !root.selected && !root.isDraggingReorder) ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            Anim { type: Anim.FastEffects }
        }

        StateLayer {
            anchors.fill: parent
            radius: 10
            preventStealing: true
            color: Colours.palette.m3onSurface
            onClicked: root.removeRequested()
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: "remove"
            iconPointSize: 13
            color: Colours.palette.m3onSurface
        }
    }

    // ── Edit Mode Right-Edge Pill Drag Handle (1x1 <-> 2x1 Live Resize) ─────
    Item {
        id: resizeHandleWrap

        visible: root.editMode && root.selected && !root.isDraggingReorder
        anchors.verticalCenter: parent.verticalCenter
        x: root.width - width / 2
        width: 24
        height: parent.height
        z: 22

        StyledRect {
            anchors.centerIn: parent
            width: handleDragMouse.pressed ? 14 : 12
            height: 38
            radius: width / 2
            color: Colours.palette.m3primary
            border.width: 0
            border.color: "transparent"

            Behavior on width {
                Anim { type: Anim.FastEffects }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 2.5
                height: 14
                radius: 1.25
                color: Colours.palette.m3onPrimary
            }
        }

        MouseArea {
            id: handleDragMouse
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.SizeHorCursor

            property real pressParentX: 0
            property real startW: 0

            onPressed: mouse => {
                mouse.accepted = true;
                startW = root.width;
                pressParentX = mapToItem(root.parent, mouse.x, 0).x;
            }

            onPositionChanged: mouse => {
                if (!pressed)
                    return;
                const curParentX = mapToItem(root.parent, mouse.x, 0).x;
                const minW = root.cellW;
                const maxW = root.cellW * 2 + root.gap;
                root.dragWidthOverride = Math.max(minW, Math.min(maxW, startW + (curParentX - pressParentX)));
            }

            onReleased: {
                const previewWidth = root.dragWidthOverride >= 0 ? root.dragWidthOverride : root.width;
                const targetSpan = previewWidth < (root.cellW * 1.5) ? 1 : 2;
                if (targetSpan !== root.colSpan)
                    root.colSpanCommitted(targetSpan);
                root.dragWidthOverride = -1;
            }

            onCanceled: {
                root.dragWidthOverride = -1;
            }
        }
    }
}
