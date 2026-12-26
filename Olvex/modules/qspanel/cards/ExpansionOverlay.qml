import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import M3Shapes
import Olvex.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../../bar/popouts" as Popouts
import qs.components.icons

Item {
    id: root

    focus: needsKeyboard
    Keys.forwardTo: [contentLoader]

    required property var props
    required property DrawerVisibilities visibilities
    property bool slideFromLeft: false
    property real panelSpaceAbove: 0
    property real panelSpaceBelow: 0
    property real panelSpaceInward: 0

    readonly property bool active: props.expansionActive !== ""
    property bool btEnabled: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
    property string lastActiveType: ""
    property var passwordNetwork: null
    readonly property bool needsKeyboard: dummyPopoutState.currentName === "wirelesspassword"
        || Boolean(contentLoader.item && contentLoader.item.editingSsid)

    function dismissWifiPassword() {
        if (dummyPopoutState.currentName === "wirelesspassword") {
            dummyPopoutState.currentName = "network";
        }
        if (contentLoader.item && typeof contentLoader.item.dismissEditing === "function") {
            contentLoader.item.dismissEditing();
        }
    }

    function lerp(a, b, t) {
        return a + (b - a) * t;
    }

    function lerpColor(c1, c2, t) {
        const k = Math.max(0.0, Math.min(1.0, t));
        const s = k * k * (3 - 2 * k);
        return Qt.rgba(
            c1.r + (c2.r - c1.r) * s,
            c1.g + (c2.g - c1.g) * s,
            c1.b + (c2.b - c1.b) * s,
            c1.a + (c2.a - c1.a) * s
        );
    }

    // ── Single-Driver Morph Progress ─────────────────────────────────────────
    readonly property bool noAnimations: (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) <= 0.0
    property real morphProgress: 0.0
    readonly property bool isMorphing: openMorphAnim.running || openSliderMorphAnim.running || closeMorphAnim.running

    NumberAnimation {
        id: openMorphAnim
        target: root
        property: "morphProgress"
        to: 1.0
        duration: root.noAnimations ? 0 : Tokens.anim.durations.expressiveDefaultSpatial
        easing: Tokens.anim.expressiveSubtleSpatial
    }

    NumberAnimation {
        id: openSliderMorphAnim
        target: root
        property: "morphProgress"
        to: 1.0
        duration: root.noAnimations ? 0 : 300
        easing.type: Easing.OutQuart
    }

    NumberAnimation {
        id: closeMorphAnim
        target: root
        property: "morphProgress"
        to: 0.0
        duration: root.noAnimations ? 0 : Tokens.anim.durations.expressiveFastSpatial
        easing: Tokens.anim.emphasized
        onStopped: {
            if (!root.active && !openMorphAnim.running && !openSliderMorphAnim.running && root.morphProgress <= 0.001) {
                root.props.expansionSourceItem = null;
                root.capturedTileId = "";
            }
        }
    }

    function captureRestingSourceRect(srcItem) {
        if (!srcItem)
            return;
        if (srcItem.isExpressiveTile && srcItem.parent) {
            const mapped = srcItem.parent.mapToItem(root, srcItem.slotX, srcItem.slotY);
            const w = srcItem.targetW > 0 ? srcItem.targetW : srcItem.width;
            const h = srcItem.cellH > 0 ? srcItem.cellH : srcItem.height;
            sourceRect = Qt.rect(mapped.x, mapped.y, w, h);
        } else {
            let mapped = srcItem.mapToItem(root, 0, 0);
            const s = srcItem.scale || 1.0;
            if (s !== 1.0) {
                mapped.x -= (1.0 - s) * srcItem.width / 2;
                mapped.y -= (1.0 - s) * srcItem.height / 2;
            }
            const w = srcItem.width > 0 ? srcItem.width : (props.expansionSource ? props.expansionSource.width : 160);
            const h = srcItem.height > 0 ? srcItem.height : (props.expansionSource ? props.expansionSource.height : 62);
            sourceRect = Qt.rect(mapped.x, mapped.y, w, h);
        }
    }

    // ── Source Snapshot & Lifecycle ──────────────────────────────────────────
    property rect sourceRect: Qt.rect(0, 0, 160, 62)
    property string capturedTileId: ""
    property bool capturedIsSplit: false
    property bool capturedIsCompact: false
    property bool capturedIsPowerSlider: false
    property bool capturedIsSlider: false
    property bool capturedDisabled: false
    property color capturedSourceColor: root.inactiveTileColor
    property real capturedWellSize: 50
    property string capturedTitle: ""
    property string capturedSubtitle: ""
    property string capturedIcon: ""

    readonly property string activeDialogTileId: (root.active || root.isMorphing || root.morphProgress > 0.001) ? root.capturedTileId : ""
    readonly property bool isTileHidden: root.activeDialogTileId !== "" && (root.isMorphing || root.morphProgress > 0.001)

    Binding {
        target: props
        property: "isTransitioning"
        value: root.active || root.isMorphing || root.morphProgress > 0.001
    }

    Connections {
        target: root.visibilities
        function onQspanelChanged() {
            if (!root.visibilities.qspanel) {
                openMorphAnim.stop();
                openSliderMorphAnim.stop();
                closeMorphAnim.stop();
                root.props.expansionActive = "";
                root.props.expansionSourceItem = null;
                root.capturedTileId = "";
                root.morphProgress = 0.0;
            }
        }
    }

    visible: root.active || root.isMorphing || root.morphProgress > 0.001
    opacity: 1
    z: 100

    readonly property bool isEthernetActive: Boolean(Nmcli.hasEthernetHw && Nmcli.activeEthernet && Nmcli.activeEthernet.connected)

    readonly property bool liveCurrentOn: {
        if (lastActiveType === "network")
            return (Nmcli.hasWifiHw && Nmcli.wifiEnabled) || (Nmcli.hasEthernetHw && Boolean(Nmcli.activeEthernet && Nmcli.activeEthernet.connected));
        if (lastActiveType === "bluetooth")
            return Boolean(Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled);
        if (lastActiveType === "nightlight")
            return Boolean(NightLight.enabled);
        if (lastActiveType === "recorder")
            return Recorder.running || Recorder.selecting;
        if (lastActiveType === "powerprofile")
            return PowerProfiles.profile !== PowerProfile.Balanced;
        if (lastActiveType === "displayprojection")
            return DisplayProjection.activeProjection !== "expand";
        if (props.expansionSourceItem)
            return props.expansionSourceItem.active !== undefined ? Boolean(props.expansionSourceItem.active) : Boolean(props.expansionSourceItem.checked);
        return false;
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
    readonly property color rowCardColor: Colours.palette.m3surfaceContainerHighest
    readonly property color activeRowCardColor: Colours.palette.m3primaryContainer
    readonly property color sliderInactiveTrackColor: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.10) : Qt.alpha(Colours.palette.m3onSurface, 0.14)

    readonly property color targetDialogColor: Colours.palette.m3surfaceContainerHigh
    readonly property color liveSourceColor: {
        if (root.capturedIsSplit || root.capturedIsPowerSlider || root.capturedIsSlider)
            return root.inactiveTileColor;
        if (root.capturedDisabled)
            return Qt.alpha(Colours.palette.m3surfaceContainer, root.tileAlpha);
        return root.liveCurrentOn ? Qt.alpha(Colours.palette.m3primary, root.activeTileAlpha) : root.inactiveTileColor;
    }

    readonly property real liveSourceRadius: {
        if (root.capturedIsSlider)
            return 20;
        if (root.capturedIsPowerSlider)
            return root.sourceRect.height / 2;
        return root.liveCurrentOn ? Math.round(root.sourceRect.height * 0.30) : (root.sourceRect.height / 2);
    }

    readonly property color ghostIconColor: {
        if (root.capturedDisabled)
            return Qt.alpha(Colours.palette.m3onSurface, 0.38);
        return root.liveCurrentOn ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface;
    }

    readonly property var activeBrightnessMonitor: {
        const mon = Brightness.monitors && Brightness.monitors.length > 0 ? Brightness.getMonitor("active") : null;
        return mon ? mon : (Brightness.monitors && Brightness.monitors.length > 0 ? Brightness.monitors[0] : null);
    }

    readonly property bool hasBtDeviceConnected: {
        if (!Bluetooth.defaultAdapter || !Bluetooth.defaultAdapter.enabled)
            return false;
        const devs = Bluetooth.devices ? Bluetooth.devices.values : [];
        return devs.some(d => d.connected);
    }

    // Empty-area space available beyond QS container (never expand toward screen borders)
    readonly property real emptyEdgeMargin: 24
    readonly property real availableAbove: Math.max(0, root.panelSpaceAbove - emptyEdgeMargin)
    readonly property real availableBelow: Math.max(0, root.panelSpaceBelow - emptyEdgeMargin)
    readonly property bool canOverflowVertically: (availableAbove + availableBelow) > 0

    // Target dialog dimensions (dialogContent uses targetW/targetH directly to prevent reflow)
    readonly property real maxAllowedH: canOverflowVertically
        ? Math.max(150, Math.min(root.height + availableAbove + availableBelow, Math.max(root.height, 720)))
        : Math.max(150, root.height - (root.height > 600 ? 80 : 16))
    readonly property real desiredTargetH: Math.min(
        maxAllowedH,
        Math.max(150, contentLoader.implicitHeight + (root.lastActiveType === "displayprojection" ? (dialogHeader.height + Tokens.padding.large) : 108))
    )
    property real animatedTargetH: desiredTargetH
    Behavior on animatedTargetH {
        enabled: root.morphProgress >= 0.99
        Anim { type: Anim.DefaultSpatial }
    }

    // Subtle inward horizontal expansion only if content genuinely needs more width than QS container
    readonly property real maxExtraW: Math.min(80, Math.max(0, root.panelSpaceInward))
    readonly property real contentDesiredW: contentLoader.item && contentLoader.item.implicitWidth > 0
        ? (contentLoader.item.implicitWidth + Tokens.padding.large * 2)
        : root.width
    readonly property real extraW: Math.min(maxExtraW, Math.max(0, contentDesiredW - root.width))
    readonly property real targetW: root.width + extraW
    readonly property real targetX: root.slideFromLeft ? 0 : -extraW

    readonly property real targetH: root.animatedTargetH
    readonly property real edgePad: (!canOverflowVertically && root.height > 600) ? 20 : 0
    readonly property real desiredTargetY: {
        if (root.targetH <= root.height) {
            return Math.max(edgePad, Math.min(root.sourceRect.y, root.height - root.targetH - edgePad));
        }
        // Overflow strictly toward empty area, keeping screen-border edge anchored to QS card
        if (root.availableBelow >= root.availableAbove) {
            return Math.max(-root.availableAbove, Math.min(0, root.height + root.availableBelow - root.targetH));
        }
        return Math.max(-root.availableAbove, root.height - root.targetH);
    }
    property real animatedTargetY: desiredTargetY
    Behavior on animatedTargetY {
        enabled: root.morphProgress >= 0.99
        Anim { type: Anim.DefaultSpatial }
    }
    readonly property real targetY: root.animatedTargetY

    // Per-frame visual overflow extents for scenegraph backgrounds (qsCardBg, expansionScrim, morphClip, utilsBg)
    readonly property real visualExtraTop: card.visible ? Math.max(0, -card.y) : 0
    readonly property real visualExtraBottom: card.visible ? Math.max(0, (card.y + card.height) - root.height) : 0
    readonly property real visualExtraLeft: card.visible ? Math.max(0, -card.x) : 0
    readonly property real visualExtraRight: card.visible ? Math.max(0, (card.x + card.width) - root.width) : 0

    // Stable bounding overflow extents for Wayland masks (Regions, VisibleRegions, Interactions) — avoids per-frame mask thrashing
    readonly property bool _maskActive: root.active || root.isMorphing || root.morphProgress > 0.001
    readonly property real extraTop: _maskActive ? Math.max(0, -root.desiredTargetY) : 0
    readonly property real extraBottom: _maskActive ? Math.max(0, (root.desiredTargetY + root.desiredTargetH) - root.height) : 0
    readonly property real extraLeft: (_maskActive && !root.slideFromLeft) ? Math.max(0, root.extraW) : 0
    readonly property real extraRight: (_maskActive && root.slideFromLeft) ? Math.max(0, root.extraW) : 0

    onActiveChanged: {
        if (active) {
            closeMorphAnim.stop();
            openMorphAnim.stop();
            openSliderMorphAnim.stop();

            const prevTileId = root.capturedTileId;
            const srcItem = props.expansionSourceItem;
            if (srcItem) {
                root.captureRestingSourceRect(srcItem);
                const isSliderKey = props.expansionActive === "brightness" || props.expansionActive === "audio";
                capturedIsSlider = isSliderKey && !srcItem.isExpressiveTile;
                capturedTileId = srcItem.tileId
                    ? String(srcItem.tileId)
                    : (props.expansionActive === "brightness" ? "__slider_brightness__" : (props.expansionActive === "audio" ? "__slider_audio__" : ""));
                capturedIsSplit = Boolean(srcItem.isSplit);
                capturedIsCompact = Boolean(srcItem.colSpan === 1);
                capturedIsPowerSlider = Boolean(srcItem.isPowerSlider);
                capturedDisabled = Boolean(srcItem.disabled);
                capturedSourceColor = srcItem.color ? srcItem.color : root.inactiveTileColor;
                capturedWellSize = Math.max(36, sourceRect.height - 12);
                capturedTitle = srcItem.label ? String(srcItem.label) : "";
                capturedSubtitle = srcItem.stateText !== undefined ? String(srcItem.stateText) : "";
                capturedIcon = srcItem.icon ? String(srcItem.icon) : "";
            } else {
                const fallbackW = props.expansionSource && props.expansionSource.width > 0 ? props.expansionSource.width : 160;
                const fallbackH = props.expansionSource && props.expansionSource.height > 0 ? props.expansionSource.height : 62;
                sourceRect = Qt.rect(
                    props.expansionSource ? props.expansionSource.x : 0,
                    props.expansionSource ? props.expansionSource.y : 0,
                    fallbackW,
                    fallbackH
                );
                capturedTileId = "";
                capturedIsSplit = false;
                capturedIsCompact = false;
                capturedIsPowerSlider = false;
                capturedDisabled = false;
                capturedSourceColor = root.inactiveTileColor;
                capturedWellSize = Math.max(36, fallbackH - 12);
                capturedTitle = "";
                capturedSubtitle = "";
                capturedIcon = "";
            }

            if (prevTileId !== capturedTileId)
                root.morphProgress = 0.0;

            lastActiveType = props.expansionActive;
            root.passwordNetwork = null;
            if (lastActiveType === "network") {
                dummyPopoutState.currentName = "network";
                Nmcli.rescanWifi();
            } else if (lastActiveType === "bluetooth") {
                dummyPopoutState.currentName = "bluetooth";
            } else if (lastActiveType === "powerprofile") {
                dummyPopoutState.currentName = "powerprofile";
            } else if (lastActiveType === "displayprojection") {
                dummyPopoutState.currentName = "displayprojection";
            } else if (lastActiveType === "recorder") {
                dummyPopoutState.currentName = "recorder";
            }

            btEnabled = Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false;
            if (root.capturedIsSlider)
                openSliderMorphAnim.restart();
            else
                openMorphAnim.restart();
        } else {
            openMorphAnim.stop();
            openSliderMorphAnim.stop();
            Nmcli.stopWifiScan();
            const adapter = Bluetooth.defaultAdapter;
            if (adapter)
                adapter.discovering = false;
            if (root.props.expansionSourceItem)
                root.captureRestingSourceRect(root.props.expansionSourceItem);
            if (root.morphProgress > 0.001) {
                closeMorphAnim.restart();
            } else {
                root.props.expansionSourceItem = null;
                root.capturedTileId = "";
            }
        }
    }

    // ── Bluetooth sync ───────────────────────────────────────────────────────
    Connections {
        target: Bluetooth
        function onDefaultAdapterChanged() {
            root.btEnabled = Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false;
        }
    }
    Connections {
        target: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter : null
        ignoreUnknownSignals: true
        function onEnabledChanged() {
            root.btEnabled = Bluetooth.defaultAdapter.enabled;
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -Tokens.padding.large
        enabled: root.active || root.isMorphing
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        preventStealing: true
        propagateComposedEvents: false

        onPressed: mouse => {
            mouse.accepted = true;
        }

        onWheel: wheel => {
            wheel.accepted = true;
        }

        onClicked: mouse => {
            mouse.accepted = true;
            root.dismissWifiPassword();
            const cardRect = card.mapToItem(this, 0, 0, card.width, card.height);
            if (mouse.x < cardRect.x || mouse.x > cardRect.x + cardRect.width
                || mouse.y < cardRect.y || mouse.y > cardRect.y + cardRect.height) {
                root.props.expansionActive = "";
            }
        }
    }

    // ── Shared-Element Morph Container ───────────────────────────────────────
    Rectangle {
        id: card

        visible: root.isMorphing || root.morphProgress > 0.001
        clip: true
        antialiasing: true
        smooth: true

        x: root.lerp(root.sourceRect.x, root.targetX, Math.min(1.0, root.morphProgress))
        y: Math.max(-root.availableAbove, root.lerp(root.sourceRect.y, root.targetY, root.morphProgress))
        width: Math.max(1, root.lerp(root.sourceRect.width, root.targetW, Math.min(1.0, root.morphProgress)))
        height: Math.max(1, root.lerp(root.sourceRect.height, root.targetH, root.morphProgress))
        radius: Math.max(0, root.lerp(root.liveSourceRadius, 28, Math.max(0.0, Math.min(1.0, root.morphProgress))))
        color: root.lerpColor(root.liveSourceColor, root.targetDialogColor, Math.max(0.0, Math.min(1.0, (root.morphProgress - 0.15) / 0.70)))
        border.width: 0
        border.color: "transparent"

        MouseArea {
            anchors.fill: parent
            z: -1
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true
            preventStealing: true
            onPressed: mouse => {
                mouse.accepted = true;
            }
            onWheel: wheel => {
                wheel.accepted = true;
            }
            onClicked: mouse => {
                mouse.accepted = true;
                root.dismissWifiPassword();
            }
        }

        // ── Layer A: Outgoing Tile Ghost (Fixed source dimensions, 0..35% fade) ──
        Item {
            id: tileGhost

            x: 0
            y: root.capturedIsSlider ? (card.height - height) / 2 : 0
            width: root.sourceRect.width
            height: root.sourceRect.height
            opacity: {
                if (root.capturedIsSlider)
                    return 1.0;
                const p = Math.max(0.0, root.morphProgress);
                const t = !root.active
                    ? Math.max(0.0, Math.min(1.0, (0.55 - p) / 0.40))
                    : Math.max(0.0, Math.min(1.0, 1.0 - (p / 0.35)));
                return t * t * (3 - 2 * t);
            }
            visible: root.capturedIsSlider ? (root.morphProgress < 0.35) : (opacity > 0.005)

            Rectangle {
                id: ghostIconWell

                visible: !root.capturedIsSlider
                width: root.capturedWellSize
                height: root.capturedWellSize
                y: (parent.height - height) / 2
                x: root.capturedIsCompact ? (parent.width - width) / 2 : (root.capturedIsSplit ? 6 : 8)
                radius: height / 2
                color: "transparent"
                border.width: 0
                border.color: "transparent"
                scale: 0.94 + 0.06 * tileGhost.opacity
                transformOrigin: Item.Center

                MaterialShape {
                    readonly property bool useM3Shapes: (Config.qspanel && Config.qspanel.useM3Shapes !== undefined) ? Config.qspanel.useM3Shapes : true
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: (useM3Shapes && root.liveCurrentOn && root.lastActiveType === "network" && !root.isEthernetActive) ? -3.5 : 0
                    visible: root.capturedIsSplit
                    implicitSize: (useM3Shapes && root.liveCurrentOn && root.lastActiveType === "network" && !root.isEthernetActive)
                        ? Math.round(root.capturedWellSize * 0.74)
                        : root.capturedWellSize
                    antialiasing: true
                    smooth: true
                    shape: {
                        if (!root.liveCurrentOn)
                            return MaterialShape.Circle;
                        if (!useM3Shapes)
                            return MaterialShape.Square;
                        if (root.lastActiveType === "network")
                            return root.isEthernetActive ? MaterialShape.Slanted : MaterialShape.Fan;
                        if (root.lastActiveType === "bluetooth")
                            return MaterialShape.Gem;
                        if (root.lastActiveType === "recorder")
                            return MaterialShape.Cookie9Sided;
                        if (root.lastActiveType === "displayprojection")
                            return MaterialShape.Square;
                        return MaterialShape.Square;
                    }
                    rotation: (useM3Shapes && root.liveCurrentOn && root.lastActiveType === "network" && !root.isEthernetActive) ? -45 : 0
                    readonly property color wellBaseColor: root.capturedDisabled
                        ? Qt.alpha(Colours.palette.m3onSurface, 0.08)
                        : (root.liveCurrentOn ? Colours.palette.m3primary : root.inactiveWellColor)
                    color: wellBaseColor
                    strokeColor: "transparent"
                    strokeWidth: 0
                }

                Loader {
                    anchors.centerIn: parent
                    sourceComponent: {
                        if (root.lastActiveType === "network" && !root.isEthernetActive)
                            return ghostWifiIconComp;
                        if (root.lastActiveType === "bluetooth")
                            return ghostBtIconComp;
                        return ghostMaterialIconComp;
                    }
                }
            }

            ColumnLayout {
                id: ghostTextCol

                visible: !root.capturedIsCompact && !root.capturedIsPowerSlider && !root.capturedIsSlider
                anchors.left: ghostIconWell.right
                anchors.leftMargin: root.capturedIsSplit ? 8 : 4
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textPointSize: Tokens.font.size.small
                    font.weight: Font.DemiBold
                    color: (!root.capturedIsSplit && !root.capturedDisabled && root.liveCurrentOn)
                        ? Colours.palette.m3onPrimary
                        : Colours.palette.m3onSurface
                    text: {
                        if (root.capturedTitle)
                            return root.capturedTitle;
                        if (root.lastActiveType === "network")
                            return qsTr("Internet");
                        if (root.lastActiveType === "bluetooth")
                            return qsTr("Bluetooth");
                        if (root.lastActiveType === "powerprofile")
                            return qsTr("Power");
                        if (root.lastActiveType === "displayprojection")
                            return qsTr("Displays");
                        if (root.lastActiveType === "recorder")
                            return qsTr("Recorder");
                        return "";
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textPointSize: Math.max(10, Tokens.font.size.smaller)
                    color: (!root.capturedIsSplit && !root.capturedDisabled && root.liveCurrentOn)
                        ? Qt.alpha(Colours.palette.m3onPrimary, 0.80)
                        : Colours.palette.m3onSurfaceVariant
                    text: (root.props.expansionSourceItem && root.props.expansionSourceItem.stateText !== undefined)
                        ? String(root.props.expansionSourceItem.stateText)
                        : root.capturedSubtitle
                    visible: text !== ""
                }
            }

            // Slider pill ghost replica when closing Brightness / Audio sliders
            RowLayout {
                id: ghostSliderRow

                visible: root.capturedIsSlider
                anchors.fill: parent
                anchors.leftMargin: Tokens.padding.normal
                anchors.rightMargin: 5
                spacing: 6

                Item {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    Layout.alignment: Qt.AlignVCenter

                    Loader {
                        anchors.centerIn: parent
                        sourceComponent: root.lastActiveType === "brightness" ? ghostBrightIconComp : ghostVolIconComp
                    }
                }

                StyledSlider {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    previewOnly: true
                    from: 0.0
                    to: 1.0
                    value: root.lastActiveType === "brightness"
                        ? Math.max(0, Math.min(1, root.activeBrightnessMonitor ? root.activeBrightnessMonitor.brightness : 0.75))
                        : Math.max(0, Math.min(1, Audio.volume))
                    showValue: false
                    showValuePopup: false
                    trackHeight: 36
                    activeTrackColor: Colours.palette.m3primary
                    inactiveTrackColor: root.sliderInactiveTrackColor
                    thumbColor: Colours.palette.m3primary
                }

                Item {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    Layout.alignment: Qt.AlignVCenter

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "expand_more"
                        iconPointSize: Tokens.font.size.normal
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }

                StyledRect {
                    readonly property bool isBtnOn: root.lastActiveType === "brightness"
                        ? Boolean(NightLight.enabled)
                        : !Audio.muted
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    Layout.alignment: Qt.AlignVCenter
                    radius: isBtnOn ? 14 : 22
                    color: isBtnOn ? Colours.palette.m3primary : Colours.palette.m3surfaceContainerHighest
                    border.width: 0
                    border.color: "transparent"

                    MaterialIcon {
                        visible: root.lastActiveType === "brightness"
                        anchors.centerIn: parent
                        text: "wb_twilight"
                        fill: NightLight.enabled ? 1 : 0
                        iconPointSize: Tokens.font.size.normal + 3
                        color: NightLight.enabled ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                    }

                    VolumeLottieIcon {
                        visible: root.lastActiveType === "audio"
                        anchors.centerIn: parent
                        size: 20
                        volumeLevel: Audio.volume
                        muted: Audio.muted
                        color: !Audio.muted ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                        activeMutedColor: !Audio.muted ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                    }
                }
            }
        }

        // ── Layer B: Incoming Dialog Content (Fixed targetW, 25%..85% fade) ───
        Item {
            id: dialogContent

            x: 0
            y: 0
            width: root.targetW
            height: root.targetH
            opacity: root.capturedIsSlider
                ? 1.0
                : Math.max(0.0, Math.min(1.0, (root.morphProgress - 0.25) / 0.60))
            visible: root.capturedIsSlider ? (root.morphProgress >= 0.35) : (root.isMorphing || root.morphProgress > 0.001)
            enabled: true

            MouseArea {
                anchors.fill: parent
                z: 999
                visible: !root.active || root.morphProgress <= 0.75
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true
                onPressed: mouse => mouse.accepted = true
            }

            transform: Translate {
                y: root.capturedIsSlider ? 0 : ((1.0 - Math.max(0.0, Math.min(1.0, root.morphProgress / 0.85))) * 10)
            }

            Item {
                id: dialogHeader

                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 64

                StyledText {
                    id: dialogTitle

                    anchors.left: parent.left
                    anchors.leftMargin: Tokens.padding.large
                    anchors.right: headerControls.left
                    anchors.rightMargin: Tokens.spacing.small
                    anchors.verticalCenter: parent.verticalCenter
                    textPointSize: Tokens.font.size.large
                    font.bold: true
                    color: Colours.palette.m3onSurface
                    elide: Text.ElideRight
                    text: {
                        if (root.lastActiveType === "network")
                            return qsTr("Internet");
                        if (root.lastActiveType === "bluetooth")
                            return qsTr("Bluetooth");
                        if (root.lastActiveType === "powerprofile")
                            return qsTr("Power Profile");
                        if (root.lastActiveType === "displayprojection")
                            return qsTr("Display Projection");
                        if (root.lastActiveType === "recorder")
                            return qsTr("Screen Recorder");
                        if (root.lastActiveType === "nightlight")
                            return qsTr("Night Light");
                        if (root.lastActiveType === "brightness")
                            return qsTr("Display & Brightness");
                        if (root.lastActiveType === "audio")
                            return qsTr("Sound & Audio");
                        return root.capturedTitle;
                    }
                }

                RowLayout {
                    id: headerControls

                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.padding.large
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Tokens.spacing.small

                    Item {
                        id: btScanCtl
                        visible: root.lastActiveType === "bluetooth" && root.btEnabled
                        implicitWidth: 36
                        implicitHeight: 36
                        readonly property bool scanning: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.discovering : false
                        readonly property bool canScan: root.btEnabled && (Bluetooth.defaultAdapter !== null)

                        LoadingIndicator {
                            anchors.centerIn: parent
                            implicitSize: 24
                            color: Colours.palette.m3primary
                            animated: btScanCtl.scanning
                            opacity: btScanCtl.scanning ? 1 : 0
                            scale: btScanCtl.scanning ? 1 : 0.72
                            visible: opacity > 0.01

                            Behavior on opacity { Anim { type: Anim.FastEffects } }
                            Behavior on scale { Anim { type: Anim.DefaultSpatial } }
                        }

                        IconButton {
                            anchors.centerIn: parent
                            type: IconButton.Text
                            icon: "refresh"
                            inactiveOnColour: Colours.palette.m3primary
                            disabled: !btScanCtl.canScan
                            opacity: btScanCtl.scanning ? 0 : 1
                            visible: opacity > 0.01
                            enabled: btScanCtl.canScan && !btScanCtl.scanning

                            Behavior on opacity { Anim { type: Anim.FastEffects } }
                            onClicked: {
                                const a = Bluetooth.defaultAdapter;
                                if (a)
                                    a.discovering = !a.discovering;
                            }
                        }
                    }

                    StyledSwitch {
                        id: headerSwitch
                        padding: 0
                        visible: root.lastActiveType === "bluetooth" || root.lastActiveType === "nightlight"
                        checked: root.lastActiveType === "nightlight" ? Boolean(NightLight.enabled) : root.btEnabled
                        onToggled: {
                            if (root.lastActiveType === "bluetooth") {
                                const a = Bluetooth.defaultAdapter;
                                if (a)
                                    a.enabled = checked;
                            } else if (root.lastActiveType === "nightlight") {
                                NightLight.setEnabled(checked);
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                id: expandedContent

                clip: true
                anchors.top: dialogHeader.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Tokens.padding.large
                anchors.rightMargin: Tokens.padding.large
                anchors.bottomMargin: Tokens.padding.large
                spacing: 0

                Loader {
                    id: contentLoader

                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight
                    focus: true
                    active: (root.visibilities && root.visibilities.qspanel && root.lastActiveType !== "") || root.active || root.isMorphing || root.morphProgress > 0.001

                    sourceComponent: {
                        if (root.lastActiveType === "network") {
                            if (dummyPopoutState.currentName === "wirelesspassword")
                                return wirelessPasswordComp;
                            return networkComp;
                        }
                        if (root.lastActiveType === "bluetooth")
                            return bluetoothComp;
                        if (root.lastActiveType === "powerprofile")
                            return powerProfileComp;
                        if (root.lastActiveType === "displayprojection")
                            return displayProjectionComp;
                        if (root.lastActiveType === "recorder")
                            return recorderComp;
                        if (root.lastActiveType === "nightlight")
                            return nightLightComp;
                        if (root.lastActiveType === "brightness")
                            return brightnessComp;
                        if (root.lastActiveType === "audio")
                            return audioComp;
                        return null;
                    }

                    onLoaded: {
                        if (root.needsKeyboard) {
                            Qt.callLater(() => {
                                if (item)
                                    item.forceActiveFocus();
                            });
                        }
                    }
                }
            }
        }
    }

    Component {
        id: ghostWifiIconComp
        WifiLottieIcon {
            size: 22
            wifiEnabled: !root.capturedDisabled && root.liveCurrentOn
            connected: !root.capturedDisabled && root.liveCurrentOn
            signalStrength: (typeof Nmcli !== "undefined" && Nmcli.active) ? (Nmcli.active.strength / 100.0) : 1.0
            color: root.ghostIconColor
        }
    }

    Component {
        id: ghostBtIconComp
        BluetoothLottieIcon {
            size: 22
            connected: !root.capturedDisabled && root.liveCurrentOn
            deviceConnected: !root.capturedDisabled && root.hasBtDeviceConnected
            color: root.ghostIconColor
        }
    }

    Component {
        id: ghostMaterialIconComp
        MaterialIcon {
            iconPointSize: Tokens.font.size.normal + 3
            fill: (!root.capturedDisabled && root.liveCurrentOn) ? 1 : 0
            color: root.ghostIconColor
            text: {
                if (root.lastActiveType === "powerprofile") {
                    const p = PowerProfiles.profile;
                    if (p === PowerProfile.PowerSaver)
                        return "energy_savings_leaf";
                    if (p === PowerProfile.Performance)
                        return "rocket_launch";
                    return "balance";
                }
                if (root.lastActiveType === "displayprojection") {
                    const mode = DisplayProjection.activeProjection;
                    if (mode === "primary")
                        return "laptop";
                    if (mode === "secondary")
                        return "tv";
                    if (mode === "mirror")
                        return "sync";
                    return "splitscreen";
                }
                if (root.lastActiveType === "recorder")
                    return (Recorder.running || Recorder.selecting) ? "stop_circle" : "screen_record";
                return (root.props && root.props.expansionSourceItem && root.props.expansionSourceItem.icon)
                    ? root.props.expansionSourceItem.icon
                    : root.capturedIcon;
            }
        }
    }

    Component {
        id: ghostBrightIconComp
        BrightnessLottieIcon {
            size: 20
            brightness: root.activeBrightnessMonitor ? root.activeBrightnessMonitor.brightness : 0.75
            color: Colours.palette.m3onSurface
        }
    }

    Component {
        id: ghostVolIconComp
        VolumeLottieIcon {
            size: 20
            volumeLevel: Audio.volume
            muted: Audio.muted
            color: Colours.palette.m3onSurface
            activeMutedColor: Colours.palette.m3error
        }
    }

    Component {
        id: brightnessComp
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.normal

            StyledRect {
                Layout.fillWidth: true
                implicitHeight: brightSheetCol.implicitHeight + 32
                radius: 20
                color: root.rowCardColor
                border.width: 0
                border.color: "transparent"

                ColumnLayout {
                    id: brightSheetCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    // Display Brightness
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                text: qsTr("Display Brightness")
                                font.weight: Font.Medium
                                textPointSize: Tokens.font.size.small
                                color: Colours.palette.m3onSurface
                            }

                            Item { Layout.fillWidth: true }

                            StyledText {
                                text: `${Math.round(((root.activeBrightnessMonitor && typeof root.activeBrightnessMonitor.brightness === "number") ? root.activeBrightnessMonitor.brightness : 0) * 100)}%`
                                font.family: Tokens.font.family.mono
                                font.weight: Font.DemiBold
                                textPointSize: Tokens.font.size.small
                                color: brightMainSlider.pressed ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.small

                            StyledRect {
                                readonly property real curB: (root.activeBrightnessMonitor && typeof root.activeBrightnessMonitor.brightness === "number") ? root.activeBrightnessMonitor.brightness : 0
                                width: 36
                                height: 36
                                Layout.preferredWidth: 36
                                Layout.preferredHeight: 36
                                radius: 12
                                color: Colours.palette.m3surfaceContainerHighest
                                border.width: 0
                                border.color: "transparent"

                                Behavior on color { CAnim {} }

                                StateLayer {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: Colours.palette.m3onSurface
                                    onClicked: {
                                        if (root.activeBrightnessMonitor)
                                            root.activeBrightnessMonitor.setBrightness(root.activeBrightnessMonitor.brightness < 0.5 ? 1.0 : 0.2);
                                    }
                                }

                                BrightnessLottieIcon {
                                    anchors.centerIn: parent
                                    size: 20
                                    brightness: parent.curB
                                    color: Colours.palette.m3onSurface
                                }
                            }

                            StyledSlider {
                                id: brightMainSlider
                                Layout.fillWidth: true
                                showValue: false
                                showValuePopup: false
                                from: 0.0
                                to: 1.0
                                value: (root.activeBrightnessMonitor && typeof root.activeBrightnessMonitor.brightness === "number") ? root.activeBrightnessMonitor.brightness : 0
                                activeTrackColor: Colours.palette.m3primary
                                inactiveTrackColor: root.sliderInactiveTrackColor
                                thumbColor: Colours.palette.m3primary
                                onMoved: {
                                    if (root.activeBrightnessMonitor)
                                        root.activeBrightnessMonitor.setBrightness(value);
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Qt.alpha(Colours.palette.m3outlineVariant, 0.20)
                        visible: typeof NightLight !== "undefined" && NightLight
                    }

                    // Night Light
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        visible: typeof NightLight !== "undefined" && NightLight

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                text: qsTr("Night Light")
                                font.weight: Font.Medium
                                textPointSize: Tokens.font.size.small
                                color: Colours.palette.m3onSurface
                            }

                            Item { Layout.fillWidth: true }

                            StyledText {
                                text: NightLight.enabled ? `${NightLight.temperature}K` : qsTr("Off")
                                font.family: Tokens.font.family.mono
                                font.weight: Font.DemiBold
                                textPointSize: Tokens.font.size.small
                                color: nightTempSlider.pressed
                                    ? Colours.palette.m3primary
                                    : (NightLight.enabled ? Colours.palette.m3secondary : Colours.palette.m3onSurfaceVariant)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.small

                            StyledRect {
                                width: 36
                                height: 36
                                Layout.preferredWidth: 36
                                Layout.preferredHeight: 36
                                radius: 12
                                color: NightLight.enabled ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHighest
                                border.width: 0
                                border.color: "transparent"

                                Behavior on color { CAnim {} }

                                StateLayer {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: NightLight.enabled ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                                    onClicked: NightLight.toggle()
                                }

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "wb_twilight"
                                    fill: NightLight.enabled ? 1 : 0
                                    iconPointSize: Tokens.font.size.normal + 2
                                    color: NightLight.enabled ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                                }
                            }

                            StyledSlider {
                                id: nightTempSlider
                                Layout.fillWidth: true
                                showValue: false
                                showValuePopup: false
                                enabled: NightLight.enabled
                                from: 2500
                                to: 6500
                                stepSize: 50
                                value: (typeof NightLight !== "undefined" && NightLight) ? NightLight.temperature : 4500
                                activeTrackColor: NightLight.enabled ? Colours.palette.m3secondary : Qt.alpha(Colours.palette.m3outline, 0.45)
                                inactiveTrackColor: root.sliderInactiveTrackColor
                                thumbColor: NightLight.enabled ? Colours.palette.m3secondary : Qt.alpha(Colours.palette.m3outline, 0.45)
                                opacity: NightLight.enabled ? 1.0 : 0.65
                                onMoved: {
                                    if (typeof NightLight !== "undefined" && NightLight)
                                        NightLight.setTemperature(Math.round(value));
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: audioComp
        Flickable {
            id: audioSheetFlick
            Layout.fillWidth: true
            implicitHeight: Math.min(Math.max(200, root.maxAllowedH - 116), audioSheetCol.implicitHeight)
            contentWidth: width
            contentHeight: audioSheetCol.implicitHeight
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ColumnLayout {
                id: audioSheetCol
                width: audioSheetFlick.width
                spacing: Tokens.spacing.normal

                // 1. Unified Audio Hub (Media Volume, Notification & Alerts, Microphone Input)
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: audioHubInner.implicitHeight + 32
                    radius: 20
                    color: root.rowCardColor
                    border.width: 0
                    border.color: "transparent"
                    visible: Config.bar.quickOrb.showMediaVolume || Config.bar.quickOrb.showUiSounds || Config.bar.quickOrb.showMicrophone

                    ColumnLayout {
                        id: audioHubInner
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 14

                        // A. Master Media Volume
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: Config.bar.quickOrb.showMediaVolume

                            RowLayout {
                                Layout.fillWidth: true

                                StyledText {
                                    text: qsTr("Media Volume")
                                    font.weight: Font.Medium
                                    textPointSize: Tokens.font.size.small
                                    color: Colours.palette.m3onSurface
                                }

                                Item { Layout.fillWidth: true }

                                StyledText {
                                    text: Audio.muted ? qsTr("Muted") : `${Math.round(Audio.volume * 100)}%`
                                    font.family: Tokens.font.family.mono
                                    font.weight: Font.DemiBold
                                    textPointSize: Tokens.font.size.small
                                    color: mediaVolSlider.pressed
                                        ? Colours.palette.m3primary
                                        : (Audio.muted ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Tokens.spacing.small

                                StyledRect {
                                    width: 36
                                    height: 36
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                    radius: 12
                                    color: Audio.muted ? Colours.palette.m3errorContainer : Colours.palette.m3surfaceContainerHighest
                                    border.width: 0
                                    border.color: "transparent"

                                    Behavior on color { CAnim {} }

                                    StateLayer {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Audio.muted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                                        onClicked: {
                                            if (Audio.sink && Audio.sink.audio)
                                                Audio.sink.audio.muted = !Audio.sink.audio.muted;
                                        }
                                    }

                                    VolumeLottieIcon {
                                        anchors.centerIn: parent
                                        size: 20
                                        volumeLevel: Audio.volume
                                        muted: Audio.muted
                                        color: Audio.muted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                                        activeMutedColor: Colours.palette.m3onErrorContainer
                                    }
                                }

                                StyledSlider {
                                    id: mediaVolSlider
                                    Layout.fillWidth: true
                                    showValue: false
                                    showValuePopup: false
                                    from: 0
                                    to: GlobalConfig.services.maxVolume || 1.0
                                    value: Audio.volume
                                    activeTrackColor: Audio.muted ? Qt.alpha(Colours.palette.m3outline, 0.45) : Colours.palette.m3primary
                                    inactiveTrackColor: root.sliderInactiveTrackColor
                                    thumbColor: Audio.muted ? Qt.alpha(Colours.palette.m3outline, 0.45) : Colours.palette.m3primary
                                    onMoved: Audio.setVolume(value)
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.20)
                            visible: Config.bar.quickOrb.showMediaVolume && (Config.bar.quickOrb.showUiSounds || Config.bar.quickOrb.showMicrophone)
                        }

                        // B. Notification & Alerts Sound Volume
                        ColumnLayout {
                            id: ovNotifSoundSection
                            Layout.fillWidth: true
                            spacing: 8
                            visible: Config.bar.quickOrb.showUiSounds

                            readonly property bool isNotifSoundEnabled: (GlobalConfig.services.uiSounds && GlobalConfig.services.uiSounds.enabled !== undefined) ? GlobalConfig.services.uiSounds.enabled : true
                            readonly property real notifVol: (GlobalConfig.services.uiSounds && typeof GlobalConfig.services.uiSounds.volume === "number") ? GlobalConfig.services.uiSounds.volume : 0.8
                            readonly property bool isEffectivelyMuted: !ovNotifSoundSection.isNotifSoundEnabled || ovNotifSoundSection.notifVol <= 0.001

                            Timer {
                                id: ovNotifPreviewDebounce
                                interval: 250
                                repeat: false
                                onTriggered: {
                                    GlobalConfig.save();
                                    if (UiSounds && typeof UiSounds.preview === "function") {
                                        const soundFile = (GlobalConfig.services.uiSounds && GlobalConfig.services.uiSounds.notificationsSound) ? GlobalConfig.services.uiSounds.notificationsSound : "notif.mp3";
                                        UiSounds.preview(soundFile);
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true

                                StyledText {
                                    text: qsTr("Notification & Alerts")
                                    font.weight: Font.Medium
                                    textPointSize: Tokens.font.size.small
                                    color: Colours.palette.m3onSurface
                                }

                                Item { Layout.fillWidth: true }

                                StyledText {
                                    text: ovNotifSoundSection.isEffectivelyMuted ? qsTr("Muted") : `${Math.round(ovNotifSoundSection.notifVol * 100)}%`
                                    font.family: Tokens.font.family.mono
                                    font.weight: Font.DemiBold
                                    textPointSize: Tokens.font.size.small
                                    color: notifVolSlider.pressed
                                        ? Colours.palette.m3primary
                                        : (ovNotifSoundSection.isEffectivelyMuted ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Tokens.spacing.small

                                StyledRect {
                                    width: 36
                                    height: 36
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                    radius: 12
                                    color: ovNotifSoundSection.isEffectivelyMuted ? Colours.palette.m3errorContainer : Colours.palette.m3surfaceContainerHighest
                                    border.width: 0
                                    border.color: "transparent"

                                    Behavior on color { CAnim {} }

                                    StateLayer {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: ovNotifSoundSection.isEffectivelyMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                                        onClicked: {
                                            if (GlobalConfig.services.uiSounds) {
                                                if (ovNotifSoundSection.isEffectivelyMuted) {
                                                    GlobalConfig.services.uiSounds.enabled = true;
                                                    if (ovNotifSoundSection.notifVol <= 0.001)
                                                        GlobalConfig.services.uiSounds.volume = 0.8;
                                                    GlobalConfig.save();
                                                    ovNotifPreviewDebounce.restart();
                                                } else {
                                                    GlobalConfig.services.uiSounds.enabled = false;
                                                    GlobalConfig.save();
                                                }
                                            }
                                        }
                                    }

                                    BellLottieIcon {
                                        anchors.centerIn: parent
                                        size: 20
                                        muted: ovNotifSoundSection.isEffectivelyMuted
                                        color: ovNotifSoundSection.isEffectivelyMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                                        activeMutedColor: Colours.palette.m3onErrorContainer
                                        knockoutColor: ovNotifSoundSection.isEffectivelyMuted ? Colours.palette.m3errorContainer : Colours.palette.m3surfaceContainerHighest
                                    }
                                }

                                StyledSlider {
                                    id: notifVolSlider
                                    Layout.fillWidth: true
                                    showValue: false
                                    showValuePopup: false
                                    from: 0
                                    to: 1.0
                                    value: ovNotifSoundSection.isNotifSoundEnabled ? ovNotifSoundSection.notifVol : 0
                                    activeTrackColor: ovNotifSoundSection.isEffectivelyMuted ? Qt.alpha(Colours.palette.m3outline, 0.45) : Colours.palette.m3primary
                                    inactiveTrackColor: root.sliderInactiveTrackColor
                                    thumbColor: ovNotifSoundSection.isEffectivelyMuted ? Qt.alpha(Colours.palette.m3outline, 0.45) : Colours.palette.m3primary
                                    onMoved: {
                                        if (GlobalConfig.services.uiSounds) {
                                            if (!GlobalConfig.services.uiSounds.enabled)
                                                GlobalConfig.services.uiSounds.enabled = true;
                                            GlobalConfig.services.uiSounds.volume = value;
                                            ovNotifPreviewDebounce.restart();
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.20)
                            visible: (Config.bar.quickOrb.showMediaVolume || Config.bar.quickOrb.showUiSounds) && Config.bar.quickOrb.showMicrophone
                        }

                        // C. Microphone Input Volume
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: Config.bar.quickOrb.showMicrophone

                            RowLayout {
                                Layout.fillWidth: true

                                StyledText {
                                    text: qsTr("Microphone Input")
                                    font.weight: Font.Medium
                                    textPointSize: Tokens.font.size.small
                                    color: Colours.palette.m3onSurface
                                }

                                Item { Layout.fillWidth: true }

                                StyledText {
                                    text: Audio.sourceMuted ? qsTr("Muted") : `${Math.round(Audio.sourceVolume * 100)}%`
                                    font.family: Tokens.font.family.mono
                                    font.weight: Font.DemiBold
                                    textPointSize: Tokens.font.size.small
                                    color: micVolSlider.pressed
                                        ? Colours.palette.m3primary
                                        : (Audio.sourceMuted ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Tokens.spacing.small

                                StyledRect {
                                    width: 36
                                    height: 36
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                    radius: 12
                                    color: Audio.sourceMuted ? Colours.palette.m3errorContainer : Colours.palette.m3surfaceContainerHighest
                                    border.width: 0
                                    border.color: "transparent"

                                    Behavior on color { CAnim {} }

                                    StateLayer {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Audio.sourceMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                                        onClicked: {
                                            if (Audio.source && Audio.source.audio)
                                                Audio.source.audio.muted = !Audio.source.audio.muted;
                                        }
                                    }

                                    MicLottieIcon {
                                        anchors.centerIn: parent
                                        size: 20
                                        muted: Audio.sourceMuted
                                        inputLevel: Audio.sourceVolume
                                        color: Audio.sourceMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                                        activeMutedColor: Colours.palette.m3onErrorContainer
                                    }
                                }

                                StyledSlider {
                                    id: micVolSlider
                                    Layout.fillWidth: true
                                    showValue: false
                                    showValuePopup: false
                                    from: 0
                                    to: GlobalConfig.services.maxVolume || 1.0
                                    value: Audio.sourceVolume
                                    activeTrackColor: Audio.sourceMuted ? Qt.alpha(Colours.palette.m3outline, 0.45) : Colours.palette.m3primary
                                    inactiveTrackColor: root.sliderInactiveTrackColor
                                    thumbColor: Audio.sourceMuted ? Qt.alpha(Colours.palette.m3outline, 0.45) : Colours.palette.m3primary
                                    onMoved: Audio.setSourceVolume(value)
                                }
                            }
                        }
                    }
                }

                // 2. Output & Input Device Switchers
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: devSwitchCol.implicitHeight + Tokens.padding.normal * 2
                    radius: Tokens.rounding.large
                    color: root.rowCardColor
                    border.width: 0
                    border.color: "transparent"
                    visible: Config.bar.quickOrb.showDeviceSwitchers && ((Audio.sinks && Audio.sinks.length > 1) || (Audio.sources && Audio.sources.length > 1))

                    ColumnLayout {
                        id: devSwitchCol
                        anchors.fill: parent
                        anchors.margins: Tokens.padding.normal
                        spacing: Tokens.spacing.small

                        StyledText {
                            visible: Audio.sinks && Audio.sinks.length > 1
                            text: qsTr("Playback Output")
                            font.weight: Font.DemiBold
                            textPointSize: Tokens.font.size.smaller
                            color: Colours.palette.m3onSurfaceVariant
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: Audio.sinks && Audio.sinks.length > 1

                            Repeater {
                                model: Audio.sinks
                                delegate: StyledRect {
                                    id: ovSinkChip
                                    required property PwNode modelData
                                    readonly property bool isSelected: Boolean(Audio.sink && Audio.sink.id === modelData.id)
                                    readonly property string dName: modelData.description || modelData.name || qsTr("Device")
                                    readonly property string lowerName: dName.toLowerCase()

                                    height: 28
                                    width: Math.min(devSwitchCol.width, ovSinkRow.implicitWidth + 18)
                                    radius: isSelected ? Tokens.rounding.small : height / 2
                                    color: isSelected ? Colours.palette.m3primary : root.inactiveWellColor
                                    border.width: 0
                                    border.color: "transparent"

                                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                                    Behavior on color { CAnim {} }

                                    StateLayer {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: ovSinkChip.isSelected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                        onClicked: Audio.setAudioSink(ovSinkChip.modelData)
                                    }

                                    RowLayout {
                                        id: ovSinkRow
                                        anchors.centerIn: parent
                                        spacing: 5

                                        MaterialIcon {
                                            text: {
                                                if (ovSinkChip.lowerName.includes("headphone") || ovSinkChip.lowerName.includes("headset") || ovSinkChip.lowerName.includes("earphone") || ovSinkChip.lowerName.includes("buds") || ovSinkChip.lowerName.includes("airpod"))
                                                    return "headphones";
                                                if (ovSinkChip.lowerName.includes("hdmi") || ovSinkChip.lowerName.includes("tv"))
                                                    return "tv";
                                                return "speaker";
                                            }
                                            color: ovSinkChip.isSelected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                            iconPointSize: Tokens.font.size.smaller
                                        }

                                        StyledText {
                                            text: ovSinkChip.dName
                                            textPointSize: Tokens.font.size.smaller - 1
                                            font.weight: ovSinkChip.isSelected ? Font.DemiBold : Font.Normal
                                            color: ovSinkChip.isSelected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: 160
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.20)
                            visible: (Audio.sinks && Audio.sinks.length > 1) && (Audio.sources && Audio.sources.length > 1)
                        }

                        StyledText {
                            visible: Audio.sources && Audio.sources.length > 1
                            text: qsTr("Recording Input")
                            font.weight: Font.DemiBold
                            textPointSize: Tokens.font.size.smaller
                            color: Colours.palette.m3onSurfaceVariant
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: Audio.sources && Audio.sources.length > 1

                            Repeater {
                                model: Audio.sources
                                delegate: StyledRect {
                                    id: ovSourceChip
                                    required property PwNode modelData
                                    readonly property bool isSelected: Boolean(Audio.source && Audio.source.id === modelData.id)
                                    readonly property string dName: modelData.description || modelData.name || qsTr("Mic Device")

                                    height: 28
                                    width: Math.min(devSwitchCol.width, ovSourceRow.implicitWidth + 18)
                                    radius: isSelected ? Tokens.rounding.small : height / 2
                                    color: isSelected ? Colours.palette.m3primary : root.inactiveWellColor
                                    border.width: 0
                                    border.color: "transparent"

                                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                                    Behavior on color { CAnim {} }

                                    StateLayer {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: ovSourceChip.isSelected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                        onClicked: Audio.setAudioSource(ovSourceChip.modelData)
                                    }

                                    RowLayout {
                                        id: ovSourceRow
                                        anchors.centerIn: parent
                                        spacing: 5

                                        MaterialIcon {
                                            text: "mic"
                                            color: ovSourceChip.isSelected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                            iconPointSize: Tokens.font.size.smaller
                                        }

                                        StyledText {
                                            text: ovSourceChip.dName
                                            textPointSize: Tokens.font.size.smaller - 1
                                            font.weight: ovSourceChip.isSelected ? Font.DemiBold : Font.Normal
                                            color: ovSourceChip.isSelected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: 160
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 3. App Volumes (Active Audio Streams)
                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: appVolCol.implicitHeight + 32
                    radius: 20
                    color: root.rowCardColor
                    border.width: 0
                    border.color: "transparent"
                    visible: Audio.streams && Audio.streams.length > 0

                    ColumnLayout {
                        id: appVolCol
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 14

                        StyledText {
                            text: qsTr("App Volumes")
                            font.weight: Font.DemiBold
                            textPointSize: Tokens.font.size.smaller
                            color: Colours.palette.m3onSurfaceVariant
                        }

                        Flickable {
                            id: appVolFlick
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(220, appStreamsCol.implicitHeight + 4)
                            topMargin: 4
                            contentWidth: width
                            contentHeight: appStreamsCol.implicitHeight
                            flickableDirection: Flickable.VerticalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true

                            ColumnLayout {
                                id: appStreamsCol
                                width: appVolFlick.width
                                spacing: 14

                                Repeater {
                                    model: Audio.streams
                                    delegate: ColumnLayout {
                                        id: ovStreamItem
                                        required property PwNode modelData
                                        Layout.fillWidth: true
                                        spacing: 6

                                        readonly property string streamName: {
                                            const appN = Audio.getStreamName(modelData);
                                            const mediaN = (modelData && modelData.properties && modelData.properties["media.name"])
                                                ? String(modelData.properties["media.name"])
                                                : "";
                                            return (mediaN && mediaN !== appN) ? `${appN} • ${mediaN}` : appN;
                                        }
                                        readonly property bool isStreamMuted: Audio.getStreamMuted(modelData)
                                        readonly property real streamVol: Audio.getStreamVolume(modelData)

                                        RowLayout {
                                            Layout.fillWidth: true

                                            StyledText {
                                                text: ovStreamItem.streamName
                                                font.weight: Font.Medium
                                                textPointSize: Tokens.font.size.small
                                                color: Colours.palette.m3onSurface
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }

                                            StyledText {
                                                text: ovStreamItem.isStreamMuted ? qsTr("Muted") : `${Math.round(ovStreamItem.streamVol * 100)}%`
                                                font.family: Tokens.font.family.mono
                                                font.weight: Font.DemiBold
                                                textPointSize: Tokens.font.size.small
                                                color: streamVolSlider.pressed
                                                    ? Colours.palette.m3primary
                                                    : (ovStreamItem.isStreamMuted ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant)
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: Tokens.spacing.small

                                            StyledRect {
                                                width: 36
                                                height: 36
                                                Layout.preferredWidth: 36
                                                Layout.preferredHeight: 36
                                                radius: 12
                                                color: ovStreamItem.isStreamMuted ? Colours.palette.m3errorContainer : Colours.palette.m3surfaceContainerHighest
                                                border.width: 0
                                                border.color: "transparent"

                                                Behavior on color { CAnim {} }

                                                StateLayer {
                                                    anchors.fill: parent
                                                    radius: parent.radius
                                                    color: ovStreamItem.isStreamMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                                                    onClicked: Audio.setStreamMuted(ovStreamItem.modelData, !ovStreamItem.isStreamMuted)
                                                }

                                                MaterialIcon {
                                                    anchors.centerIn: parent
                                                    text: Icons.getVolumeIcon(ovStreamItem.streamVol, ovStreamItem.isStreamMuted)
                                                    iconPointSize: Tokens.font.size.normal + 2
                                                    color: ovStreamItem.isStreamMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                                                }
                                            }

                                            StyledSlider {
                                                id: streamVolSlider
                                                compact: true
                                                Layout.fillWidth: true
                                                showValue: false
                                                showValuePopup: false
                                                from: 0
                                                to: GlobalConfig.services.maxVolume || 1.0
                                                value: ovStreamItem.streamVol
                                                activeTrackColor: ovStreamItem.isStreamMuted ? Qt.alpha(Colours.palette.m3outline, 0.45) : Colours.palette.m3primary
                                                inactiveTrackColor: root.sliderInactiveTrackColor
                                                thumbColor: ovStreamItem.isStreamMuted ? Qt.alpha(Colours.palette.m3outline, 0.45) : Colours.palette.m3primary
                                                onMoved: Audio.setStreamVolume(ovStreamItem.modelData, value)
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

    Component {
        id: recorderComp
        Record {
            embedded: true
            props: root.props
            visibilities: root.visibilities
        }
    }

    Component { 
        id: networkComp; 
        Popouts.Network { 
            popouts: dummyPopoutState
            onPasswordNetworkChanged: {
                if (passwordNetwork) {
                    if (Nmcli.active && Nmcli.active.ssid) {
                        NetworkConnection.previousSsid = Nmcli.active.ssid;
                    }
                    root.passwordNetwork = passwordNetwork;
                    dummyPopoutState.currentName = "wirelesspassword";
                }
            }
        } 
    }
    Component { 
        id: wirelessPasswordComp; 
        Popouts.WirelessPassword { 
            popouts: dummyPopoutState
            network: root.passwordNetwork
        } 
    }
    Component { id: bluetoothComp; Popouts.Bluetooth { popouts: dummyPopoutState } }
    Component {
        id: powerProfileComp
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                Layout.bottomMargin: Tokens.spacing.small
                Layout.rightMargin: Tokens.padding.small
                text: qsTr("Select power mode:")
                color: Colours.palette.m3onSurfaceVariant
                textPointSize: Tokens.font.size.small
            }

            PowerProfileItem {
                profile: PowerProfile.PowerSaver
                icon: "energy_savings_leaf"
                title: qsTr("Power Saver")
                description: qsTr("Reduces performance to save battery life.")
            }

            PowerProfileItem {
                profile: PowerProfile.Balanced
                icon: "balance"
                title: qsTr("Balanced")
                description: qsTr("Standard performance and power usage.")
            }

            PowerProfileItem {
                profile: PowerProfile.Performance
                icon: "rocket_launch"
                title: qsTr("Performance")
                description: qsTr("Maximizes system speed and responsiveness.")
            }
        }
    }

    component PowerProfileItem: StyledRect {
        id: itemRoot
        Layout.fillWidth: true
        Layout.preferredHeight: 60
        radius: Tokens.rounding.normal

        required property int profile
        required property string icon
        required property string title
        required property string description

        readonly property bool isActive: PowerProfiles.profile === profile

        color: isActive ? root.activeRowCardColor : root.rowCardColor
        border.width: 0
        border.color: "transparent"

        Behavior on color { CAnim {} }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.padding.normal
            anchors.rightMargin: Tokens.padding.normal
            spacing: Tokens.spacing.normal

            StyledRect {
                implicitWidth: 38
                implicitHeight: 38
                radius: Tokens.rounding.small
                color: itemRoot.isActive ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.08)

                MaterialIcon {
                    anchors.centerIn: parent
                    text: itemRoot.icon
                    fill: itemRoot.isActive ? 1 : 0
                    color: itemRoot.isActive ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                    iconPointSize: Tokens.font.size.normal + 2
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                StyledText {
                    text: itemRoot.title
                    font.weight: Font.DemiBold
                    color: itemRoot.isActive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.small
                    Layout.fillWidth: true
                }

                StyledText {
                    Layout.fillWidth: true
                    text: itemRoot.description
                    color: itemRoot.isActive ? Qt.alpha(Colours.palette.m3onPrimaryContainer, 0.82) : Colours.palette.m3onSurfaceVariant
                    textPointSize: Tokens.font.size.smaller - 1
                    elide: Text.ElideRight
                }
            }

            CookieCheckBadge {
                visible: itemRoot.isActive
                badgeSize: 22
                iconSize: Tokens.font.size.small + 1
                Layout.alignment: Qt.AlignVCenter
            }
        }

        StateLayer {
            anchors.fill: parent
            radius: parent.radius
            color: itemRoot.isActive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            onClicked: PowerProfiles.profile = itemRoot.profile
        }
    }

    Component {
        id: displayProjectionComp
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            Component.onCompleted: DisplayProjection.refresh()

            DisplayProjectionItem {
                mode: "primary"
                icon: "laptop"
                title: qsTr("PC screen only")
                description: qsTr("Built-in display only")
            }

            DisplayProjectionItem {
                mode: "mirror"
                icon: "sync"
                title: qsTr("Duplicate")
                description: qsTr("Mirror on both displays")
            }

            DisplayProjectionItem {
                mode: "expand"
                icon: "splitscreen"
                title: qsTr("Extend")
                description: qsTr("Span across both displays")
            }

            DisplayProjectionItem {
                mode: "secondary"
                icon: "tv"
                title: qsTr("Second screen only")
                description: qsTr("External display only")
            }
        }
    }

    component DisplayProjectionItem: StyledRect {
        id: projItemRoot
        Layout.fillWidth: true
        Layout.preferredHeight: 54
        radius: Tokens.rounding.normal

        required property string mode
        required property string icon
        required property string title
        required property string description

        readonly property bool isActive: DisplayProjection.activeProjection === mode
        readonly property bool rowEnabled: mode === "primary" || DisplayProjection.hasExternalMonitor

        opacity: rowEnabled ? 1.0 : 0.45
        color: isActive ? root.activeRowCardColor : root.rowCardColor
        border.width: 0
        border.color: "transparent"

        scale: projMa.pressed ? 0.98 : 1.0
        Behavior on scale {
            SpringAnimation {
                spring: 5.0
                damping: 0.70
            }
        }

        Behavior on color { CAnim {} }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.padding.normal
            anchors.rightMargin: Tokens.padding.normal
            spacing: Tokens.spacing.normal

            StyledRect {
                implicitWidth: 36
                implicitHeight: 36
                radius: Tokens.rounding.small
                color: projItemRoot.isActive ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurface, 0.08)

                MaterialIcon {
                    anchors.centerIn: parent
                    text: projItemRoot.icon
                    fill: projItemRoot.isActive ? 1 : 0
                    color: projItemRoot.isActive ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                    iconPointSize: Tokens.font.size.normal + 2
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 1

                StyledText {
                    text: projItemRoot.title
                    font.weight: Font.DemiBold
                    color: projItemRoot.isActive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.smaller
                    Layout.fillWidth: true
                }

                StyledText {
                    Layout.fillWidth: true
                    text: projItemRoot.description
                    color: projItemRoot.isActive ? Qt.alpha(Colours.palette.m3onPrimaryContainer, 0.80) : Colours.palette.m3onSurfaceVariant
                    textPointSize: Tokens.font.size.small - 1
                    elide: Text.ElideRight
                }
            }

            CookieCheckBadge {
                visible: projItemRoot.isActive
                badgeSize: 22
                iconSize: Tokens.font.size.small + 1
                Layout.alignment: Qt.AlignVCenter
            }
        }

        StateLayer {
            id: projMa
            anchors.fill: parent
            radius: parent.radius
            enabled: projItemRoot.rowEnabled
            color: projItemRoot.isActive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            preventStealing: false
            onClicked: DisplayProjection.applyProjection(projItemRoot.mode)
        }
    }

    Component {
        id: nightLightComp

        ColumnLayout {
            id: nlCol
            Layout.fillWidth: true
            spacing: Tokens.spacing.normal

            readonly property int currentTemp: (typeof NightLight !== "undefined" && NightLight) ? NightLight.temperature : 4500
            readonly property real nlIntensity: Math.max(0.0, Math.min(1.0, (6500 - currentTemp) / 4000.0))

            StyledRect {
                Layout.fillWidth: true
                implicitHeight: nlCardCol.implicitHeight + Tokens.padding.normal * 2
                radius: Tokens.rounding.large
                color: Colours.palette.m3surfaceContainerHigh
                border.width: 0
                border.color: "transparent"

                ColumnLayout {
                    id: nlCardCol
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.normal
                    spacing: Tokens.spacing.normal

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        MaterialIcon {
                            text: "wb_twilight"
                            fill: NightLight.enabled ? 1 : 0
                            iconPointSize: Tokens.font.size.normal + 2
                            color: NightLight.enabled ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                        }

                        StyledText {
                            text: qsTr("Intensity")
                            font.weight: Font.Medium
                            textPointSize: Tokens.font.size.small
                            color: Colours.palette.m3onSurface
                        }

                        Item { Layout.fillWidth: true }

                        StyledText {
                            text: NightLight.enabled
                                ? `${Math.round(nlCol.nlIntensity * 100)}% • ${nlCol.currentTemp}K`
                                : qsTr("Off")
                            font.family: Tokens.font.family.mono
                            font.weight: Font.DemiBold
                            textPointSize: Tokens.font.size.small
                            color: nlIntensitySlider.pressed
                                ? Colours.palette.m3primary
                                : (NightLight.enabled ? Colours.palette.m3secondary : Colours.palette.m3onSurfaceVariant)
                        }
                    }

                    StyledSlider {
                        id: nlIntensitySlider
                        Layout.fillWidth: true
                        showValue: false
                        showValuePopup: false
                        enabled: true
                        from: 0.0
                        to: 1.0
                        stepSize: 0.0125
                        value: nlCol.nlIntensity
                        activeTrackColor: NightLight.enabled ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3outline, 0.55)
                        inactiveTrackColor: root.sliderInactiveTrackColor
                        thumbColor: NightLight.enabled ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                        onMoved: {
                            if (typeof NightLight === "undefined" || !NightLight)
                                return;
                            const nextTemp = Math.max(2500, Math.min(6500, Math.round((6500 - value * 4000) / 50) * 50));
                            if (!NightLight.enabled && nextTemp < 6500)
                                NightLight.setEnabled(true);
                            NightLight.setTemperature(nextTemp);
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        StyledText {
                            text: qsTr("Cool")
                            textPointSize: Tokens.font.size.smaller
                            color: Colours.palette.m3onSurfaceVariant
                        }

                        Item { Layout.fillWidth: true }

                        StyledText {
                            text: qsTr("Warm")
                            textPointSize: Tokens.font.size.smaller
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        Repeater {
                            model: [
                                { label: qsTr("Mild"), temp: 5000 },
                                { label: qsTr("Balanced"), temp: 4000 },
                                { label: qsTr("Deep"), temp: 3000 }
                            ]

                            delegate: StyledRect {
                                required property var modelData
                                readonly property bool isPresetActive: Boolean(NightLight.enabled) && Math.abs(nlCol.currentTemp - modelData.temp) <= 200

                                Layout.fillWidth: true
                                implicitHeight: 36
                                radius: Tokens.rounding.normal
                                border.width: 0
                                border.color: "transparent"
                                color: isPresetActive ? Colours.palette.m3secondaryContainer : Colours.palette.m3surfaceContainerHighest

                                Behavior on color { CAnim {} }

                                StateLayer {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: isPresetActive ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                                    onClicked: {
                                        NightLight.setEnabled(true);
                                        NightLight.setTemperature(modelData.temp);
                                    }
                                }

                                StyledText {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    textPointSize: Tokens.font.size.smaller
                                    font.weight: isPresetActive ? Font.DemiBold : Font.Medium
                                    color: isPresetActive ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Popouts.PopoutState { 
        id: dummyPopoutState
        onCurrentNameChanged: {
            if (currentName === "network") {
                root.passwordNetwork = null;
                Nmcli.connectionCheckTimer.stop();
                Nmcli.immediateCheckTimer.stop();
                Nmcli.pendingConnection = null;
            }
        }
    }

    component MarqueeText: Item {
        id: marqueeContainer
        required property string text
        property alias color: labelText.color
        property alias font: labelText.font
        property alias textPointSize: labelText.textPointSize
        property alias verticalAlignment: labelText.verticalAlignment
        
        Layout.fillWidth: true
        Layout.preferredHeight: labelText.implicitHeight
        clip: true

        readonly property bool needsMarquee: labelText.implicitWidth > width
        readonly property real speed: 30 // pixels per second

        layer.enabled: needsMarquee
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: ShaderEffectSource {
                sourceItem: Rectangle {
                    width: marqueeContainer.width
                    height: marqueeContainer.height
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.1; color: "black" }
                        GradientStop { position: 0.9; color: "black" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }
        }

        Row {
            id: marqueeRow
            spacing: 40
            property real marqueeX: 0
            height: parent.height

            StyledText {
                id: labelText
                text: marqueeContainer.text
                height: parent.height
            }

            StyledText {
                text: marqueeContainer.text
                textPointSize: labelText.textPointSize
                color: labelText.color
                visible: marqueeContainer.needsMarquee
                height: parent.height
            }

            SequentialAnimation {
                id: marqueeAnim
                running: marqueeContainer.needsMarquee && root.active
                loops: Animation.Infinite

                PauseAnimation { duration: 2500 }

                NumberAnimation {
                    target: marqueeRow
                    property: "marqueeX"
                    from: 0
                    to: -(labelText.implicitWidth + 40)
                    duration: Math.max(3000, (labelText.implicitWidth) * 1000 / marqueeContainer.speed)
                    easing.type: Easing.InOutQuad
                }

                PauseAnimation { duration: 1500 }

                PropertyAnimation { target: marqueeRow; property: "opacity"; to: 0; duration: 400 }
                PropertyAction { target: marqueeRow; property: "marqueeX"; value: 0 }
                PropertyAnimation { target: marqueeRow; property: "opacity"; to: 1; duration: 400 }
            }
        }

        states: [
            State {
                name: "static"
                when: !marqueeContainer.needsMarquee
                PropertyChanges { target: marqueeRow; marqueeX: 0; x: 0 }
            },
            State {
                name: "animating"
                when: marqueeContainer.needsMarquee
                PropertyChanges { target: marqueeRow; x: marqueeRow.marqueeX }
            }
        ]
    }
}