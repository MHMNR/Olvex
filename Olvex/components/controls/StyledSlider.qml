pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import QtQuick.Effects
import Olvex.Config
import qs.components
import qs.services

// Material Design 3 (M3) Slider — Continuous & Discrete with Active/Inactive Track,
// Vertical Bar Handle, Stop Indicators, 5px Track Gap, Hover Halo, Floating Value Pin,
// and Keyboard / Scroll Wheel interaction.
T.Slider {
    id: root

    // ── Value readout (side number for precision) ──
    property bool isReady: false
    Component.onCompleted: isReady = true

    property bool previewOnly: false
    property bool showValue: true
    property bool showValuePopup: true // Floating M3 value pin popup above thumb
    property bool showTickMarks: true // Discrete stop dots when stepCount is sparse (<= 10)
    property int valueDecimals: -1
    property string valueSuffix: ""
    property var valueAsPercent: null // Force percent / decimal; auto when null
    property var formatValue: null    // function(real) → string
    property bool showResetButton: false
    property real defaultValue: NaN
    signal resetRequested()

    // Put value readout + reset button in a clean row above the track when reset is enabled,
    // keeping existing inline brightness/volume sliders unchanged.
    readonly property bool _hasDefault: !isNaN(root.defaultValue)
    readonly property bool _atDefault: _hasDefault && Math.abs(root.value - root.defaultValue) <= (root.stepSize > 0 ? root.stepSize * 0.25 : Math.max(0.0001, (root.to - root.from) * 0.002))
    readonly property bool _showReset: root.showResetButton && root._hasDefault
    readonly property bool _stackMetaRow: root._showReset
    readonly property real resetBtnSize: compact ? 20 : 22
    readonly property real metaRowHeight: _stackMetaRow ? (resetBtnSize + 2) : 0
    readonly property real metaRowGap: _stackMetaRow ? 4 : 0
    readonly property real resetGap: 6
    readonly property real resetColW: (!_stackMetaRow && _showReset) ? (resetBtnSize + resetGap) : 0

    // ── M3 Styling Tokens & Dimensions ──
    property bool compact: false
    property real trackHeight: compact ? 26 : 32
    property real thumbWidth: 4
    property real thumbHeight: trackHeight + 10
    property real gap: 6
    property real stopIndicatorSize: 4
    property color activeTrackColor: root.enabled ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3outline, 0.45)
    property color inactiveTrackColor: {
        if (!root.enabled)
            return Qt.alpha(Colours.palette.m3onSurface, 0.08);
        const base = Qt.rgba(
            Colours.palette.m3surfaceContainerLowest.r,
            Colours.palette.m3surfaceContainerLowest.g,
            Colours.palette.m3surfaceContainerLowest.b,
            1.0
        );
        const p = Colours.palette.m3primary;
        return Qt.tint(base, Qt.rgba(p.r, p.g, p.b, 0.08));
    }
    property color thumbColor: root.enabled ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3outline, 0.45)
    property color popupBgColor: Colours.palette.m3inverseSurface
    property color popupTextColor: Colours.palette.m3inverseOnSurface
    property color haloColor: Colours.palette.m3primary

    readonly property bool _usePercent: {
        if (formatValue)
            return false;
        if (valueAsPercent === true)
            return true;
        if (valueAsPercent === false)
            return false;
        return from >= 0 && to > 0 && to <= 2 && (stepSize <= 0 || stepSize < 1);
    }

    readonly property string valueText: {
        if (formatValue)
            return formatValue(value);
        if (_usePercent)
            return Math.round(value * 100) + (valueSuffix || "%");
        let dec = valueDecimals;
        if (dec < 0) {
            if (stepSize >= 1)
                dec = 0;
            else if (stepSize >= 0.1)
                dec = 1;
            else if (stepSize > 0)
                dec = 2;
            else
                dec = (to - from) <= 10 ? 1 : 0;
        }
        return Number(value).toFixed(dec) + valueSuffix;
    }

    readonly property real baseH: Math.max(32, Math.round((Tokens.font?.size?.normal ?? 13) * 2.2))
    readonly property real valueGap: Tokens.spacing.normal
    readonly property real valueColW: (showValue && !_stackMetaRow) ? Math.max(valueLabel.implicitWidth, 42) : 0

    implicitWidth: 260 + ((showValue && !_stackMetaRow) ? valueColW + valueGap : 0) + resetColW
    implicitHeight: Math.max(baseH, thumbHeight + 8) + metaRowHeight + metaRowGap
    padding: 0
    leftPadding: thumbWidth / 2 + gap
    rightPadding: ((showValue && !_stackMetaRow) ? valueColW + valueGap : 0) + resetColW + thumbWidth / 2 + gap
    topPadding: metaRowHeight + metaRowGap
    bottomPadding: 0
    live: true
    hoverEnabled: !root.previewOnly
    snapMode: T.Slider.SnapOnRelease
    focus: !root.previewOnly
    activeFocusOnTab: !root.previewOnly

    Layout.preferredHeight: implicitHeight
    Layout.minimumHeight: implicitHeight
    Layout.fillHeight: false

    // Keyboard support
    Keys.onLeftPressed: event => {
        const step = root.stepSize > 0 ? root.stepSize : (root.to - root.from) / 100;
        const prev = root.value;
        root.value = Math.max(root.from, root.value - step);
        if (root.value !== prev)
            root.moved();
        event.accepted = true;
    }
    Keys.onRightPressed: event => {
        const step = root.stepSize > 0 ? root.stepSize : (root.to - root.from) / 100;
        const prev = root.value;
        root.value = Math.min(root.to, root.value + step);
        if (root.value !== prev)
            root.moved();
        event.accepted = true;
    }

    // Scroll wheel support
    WheelHandler {
        enabled: root.enabled && !root.previewOnly
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const step = root.stepSize > 0 ? root.stepSize : (root.to - root.from) / 50;
            const prev = root.value;
            if (event.angleDelta.y > 0)
                root.value = Math.min(root.to, root.value + step);
            else if (event.angleDelta.y < 0)
                root.value = Math.max(root.from, root.value - step);
            if (root.value !== prev)
                root.moved();
        }
    }

    // Stacked metadata row above slider track (used when showResetButton is active)
    RowLayout {
        id: metaRow

        visible: root._stackMetaRow
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: root.thumbWidth / 2 + root.gap
        height: root.metaRowHeight
        spacing: 8

        StyledRect {
            id: stackedResetBtn

            visible: root._showReset
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: root.resetBtnSize
            implicitHeight: root.resetBtnSize
            radius: implicitHeight / 2
            border.width: 0
            border.color: "transparent"
            color: root._atDefault
                ? "transparent"
                : (stackedResetHover.containsMouse
                    ? Qt.alpha(Colours.palette.m3primary, 0.22)
                    : Qt.alpha(Colours.palette.m3onSurface, 0.10))
            opacity: (root.enabled && !root._atDefault) ? 1.0 : 0.35

            Behavior on opacity {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
            Behavior on color {
                CAnim { duration: Tokens.anim.durations.expressiveFastEffects }
            }

            MaterialIcon {
                anchors.centerIn: parent
                text: "restart_alt"
                iconPointSize: root.compact ? 13 : 14
                color: root._atDefault ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3primary
            }

            MouseArea {
                id: stackedResetHover
                anchors.fill: parent
                hoverEnabled: true
                enabled: root.enabled && root._showReset && !root._atDefault
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    if (!root._hasDefault)
                        return;
                    root.value = root.defaultValue;
                    root.moved();
                    root.resetRequested();
                }
            }
        }

        StyledText {
            visible: root.showValue
            Layout.alignment: Qt.AlignVCenter
            text: root.valueText
            color: root.enabled
                ? (root._atDefault ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3primary)
                : Qt.alpha(Colours.palette.m3onSurface, 0.38)
            font.family: Tokens.font.family.mono
            font.weight: root._atDefault ? Font.Medium : Font.DemiBold
            font.letterSpacing: 0.2
            textPointSize: Tokens.font.size.small
            horizontalAlignment: Text.AlignRight
        }
    }

    // Inline side number readout (legacy mode for brightness/volume sliders)
    StyledText {
        id: valueLabel

        anchors.right: parent.right
        anchors.rightMargin: root.resetColW
        anchors.verticalCenter: parent.verticalCenter
        visible: root.showValue && !root._stackMetaRow
        text: root.valueText
        color: root.enabled ? Colours.palette.m3onSurfaceVariant : Qt.alpha(Colours.palette.m3onSurface, 0.38)
        font.family: Tokens.font.family.mono
        font.weight: Font.Medium
        font.letterSpacing: 0.2
        textPointSize: Tokens.font.size.small
        horizontalAlignment: Text.AlignRight
        width: Math.max(implicitWidth, 42)
    }

    // ── Track Background ──
    background: Item {
        x: root.leftPadding
        y: root.topPadding + (root.availableHeight - height) / 2
        implicitWidth: 200
        implicitHeight: root.trackHeight
        width: root.availableWidth
        height: root.trackHeight

        HoverHandler {
            id: trackHover
            enabled: root.enabled && !root.previewOnly
            cursorShape: (root.enabled && !root.previewOnly) ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        // Inactive Track (from handle gap to right edge)
        Rectangle {
            id: inactiveTrack
            anchors.verticalCenter: parent.verticalCenter
            x: Math.min(parent.width, Math.max(0, root.visualPosition * parent.width + root.gap))
            width: Math.max(0, parent.width - x)
            height: parent.height
            topLeftRadius: 4
            bottomLeftRadius: 4
            topRightRadius: 12
            bottomRightRadius: 12
            color: root.inactiveTrackColor
            antialiasing: true

            Behavior on color {
                enabled: root.isReady && !root.previewOnly
                ColorAnimation { duration: Tokens.anim.durations.expressiveFastEffects }
            }
        }

        // Active Track (from left edge up to handle gap)
        Rectangle {
            id: activeTrack
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(parent.width, root.visualPosition * parent.width - root.gap))
            height: parent.height
            topLeftRadius: 12
            bottomLeftRadius: 12
            topRightRadius: 4
            bottomRightRadius: 4
            color: root.activeTrackColor
            antialiasing: true

            Behavior on color {
                enabled: root.isReady && !root.previewOnly
                ColorAnimation { duration: Tokens.anim.durations.expressiveFastEffects }
            }
        }

        // End Stop Indicator Dot (4x4, inset 10px from right end, hidden when value > 0.94)
        Rectangle {
            id: stopDot
            readonly property real normVal: root.to > root.from ? (root.value - root.from) / (root.to - root.from) : root.visualPosition
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: root.stopIndicatorSize
            height: root.stopIndicatorSize
            radius: width / 2
            color: Qt.alpha(root.thumbColor, root.enabled ? 0.65 : 0.25)
            opacity: normVal <= 0.94 ? 1.0 : 0.0
            visible: opacity > 0.01
            antialiasing: true

            Behavior on opacity {
                enabled: !root.previewOnly
                Anim { type: Anim.FastEffects }
            }
        }

        // Discrete Tick Marks (only when stepSize is active and step count is sparse)
        readonly property int stepCount: (root.stepSize > 0 && root.to > root.from) ? Math.round((root.to - root.from) / root.stepSize) : 0
        readonly property bool showTicks: root.showTickMarks && stepCount > 1 && stepCount <= 10

        Repeater {
            model: parent.showTicks ? (parent.stepCount + 1) : 0

            Rectangle {
                required property int index

                readonly property real tickPos: parent.stepCount > 0 ? (index / parent.stepCount) : 0
                readonly property bool isPassed: tickPos <= root.visualPosition

                x: Math.round(tickPos * parent.width - width / 2)
                anchors.verticalCenter: parent.verticalCenter
                width: root.stopIndicatorSize
                height: root.stopIndicatorSize
                radius: width / 2
                color: isPassed ? Colours.palette.m3onPrimary : Colours.palette.m3outlineVariant
                opacity: (tickPos === 0 || tickPos === 1) ? 0 : 0.7
                antialiasing: true
            }
        }
    }

    // ── Thumb Handle & Value Pin Popup ──
    handle: Item {
        id: handleItem
        x: root.leftPadding + root.visualPosition * root.availableWidth - width / 2
        y: root.topPadding + (root.availableHeight - height) / 2
        width: Math.max(24, root.thumbWidth + 12)
        height: root.thumbHeight + 8

        // M3 Expressive Vertical Pill Handle
        Rectangle {
            id: thumbVisual
            anchors.centerIn: parent
            width: root.pressed ? 2.5 : root.thumbWidth
            height: root.pressed ? (root.trackHeight + 14) : root.thumbHeight
            radius: width / 2
            color: root.thumbColor
            antialiasing: true

            Behavior on width {
                enabled: !root.previewOnly
                NumberAnimation {
                    duration: 150
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.1
                }
            }
            Behavior on height {
                enabled: !root.previewOnly
                NumberAnimation {
                    duration: 150
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.1
                }
            }
            Behavior on color {
                enabled: root.isReady && !root.previewOnly
                ColorAnimation { duration: Tokens.anim.durations.expressiveFastEffects }
            }
        }
    }
}
