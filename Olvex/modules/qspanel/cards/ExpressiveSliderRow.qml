import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.components.controls
import qs.components.icons
import qs.services

// Material 3 Expressive Unified Split Slider Tile with Integrated Shape-Morphing Toggle
StyledRect {
    id: root

    property real value: 0.5
    property real from: 0.0
    property real to: 1.0
    property bool sliderEnabled: true

    // Leading icon mode: "brightness" | "volume" | "material"
    property string iconMode: "material"
    property string materialIconName: "brightness_6"

    // Right-side integrated shape-morphing button state
    property bool buttonVisible: true
    property bool buttonActive: false
    property string buttonIcon: "nightlight"
    property string buttonMode: "material" // "material" | "volume"
    property bool expandable: false
    property bool expanded: false
    property bool isExpanding: false
    property string tooltipText: ""
    property string expandTooltipText: ""
    property string buttonTooltipText: ""
    property bool suppressTooltips: false
    readonly property bool tooltipsAllowed: !root.suppressTooltips && !root.isExpanding && root.visible && root.opacity > 0.5
    readonly property alias trackPill: root

    onTooltipsAllowedChanged: {
        if (!tooltipsAllowed) {
            sliderRowTooltip.hide();
            chevronTooltip.hide();
            btnTooltip.hide();
        }
    }

    property bool _layoutReady: false
    Component.onCompleted: Qt.callLater(() => root._layoutReady = true)

    readonly property real tileAlpha: Colours.transparencyEnabled
        ? (Colours.light
            ? Math.max(0.62, Math.min(0.82, Colours.transparencyLayers + 0.38))
            : Math.max(0.52, Math.min(0.76, Colours.transparencyLayers + 0.28)))
        : 1.0

    readonly property color inactivePillColor: {
        const c = Colours.light
            ? Colours.tintContainer(Colours.containerAtLevel(2), 0.16)
            : Colours.opaqueDarkContainer(3);
        return Qt.rgba(c.r, c.g, c.b, root.tileAlpha);
    }

    // Volume threshold tier (0: muted/zero, 1: low <35%, 2: mid 35..70%, 3: high >70%)
    readonly property int _volTier: root.value <= 0.005 ? 0 : (root.value < 0.35 ? 1 : (root.value <= 0.70 ? 2 : 3))
    on_VolTierChanged: {
        if (root._layoutReady && root.iconMode === "volume")
            volBounceAnim.restart();
    }

    signal moved(real newValue)
    signal toggleClicked
    signal expandToggled

    Layout.fillWidth: true
    implicitHeight: 54
    radius: 20
    color: root.inactivePillColor
    opacity: root.isExpanding ? 0 : 1
    border.width: 0
    border.color: "transparent"

    Item {
        anchors.fill: parent
        z: 10

        HoverHandler {
            id: rowHover
        }
    }

    Item {
        id: rowTooltipTarget
        readonly property real pointerX: slider.pressed
            ? (slider.x + slider.visualPosition * slider.width)
            : rowHover.point.position.x
        x: Math.max(16, Math.min(root.width - 16, pointerX))
        y: 0
        width: 1
        height: root.height
        readonly property bool hovered: root.tooltipsAllowed && (rowHover.hovered || slider.pressed) && !chevronState.isHovered && !chevronState.pressed && !btnState.isHovered && !btnState.pressed && root.tooltipText !== ""
        onXChanged: {
            if (sliderRowTooltip.visible)
                sliderRowTooltip.updatePosition(true);
        }

        Behavior on x {
            enabled: sliderRowTooltip.visible
            SmoothedAnimation {
                velocity: 2400
            }
        }
    }

    Tooltip {
        id: sliderRowTooltip
        target: rowTooltipTarget
        side: Tooltip.Top
        delay: 450
        bgColor: Qt.rgba(Colours.tileSurface.r, Colours.tileSurface.g, Colours.tileSurface.b, 1.0)
        text: root.tooltipText
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.normal
        anchors.rightMargin: 5
        spacing: 6

        // Leading Micro-Animated Icon
        Item {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22
            Layout.alignment: Qt.AlignVCenter

            Loader {
                id: leadIconLoader
                anchors.centerIn: parent
                sourceComponent: {
                    if (root.iconMode === "brightness")
                        return brightnessIconComp;
                    if (root.iconMode === "volume")
                        return volumeIconComp;
                    return leadMaterialComp;
                }
            }

            SequentialAnimation {
                id: volBounceAnim
                NumberAnimation {
                    target: leadIconLoader
                    property: "scale"
                    to: 1.16
                    duration: 90
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: leadIconLoader
                    property: "scale"
                    to: 1.0
                    duration: 90
                    easing.type: Easing.OutBack
                }
            }

            Component {
                id: brightnessIconComp
                BrightnessLottieIcon {
                    size: 20
                    brightness: root.value
                    color: Colours.palette.m3onSurface
                    rotation: root.value * 180

                    Behavior on rotation {
                        NumberAnimation {
                            duration: 120
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            Component {
                id: volumeIconComp
                VolumeLottieIcon {
                    size: 20
                    volumeLevel: root.value
                    muted: !root.buttonActive
                    color: Colours.palette.m3onSurface
                    activeMutedColor: Colours.palette.m3error
                }
            }

            Component {
                id: leadMaterialComp
                MaterialIcon {
                    text: root.materialIconName
                    color: Colours.palette.m3onSurface
                    iconPointSize: Tokens.font.size.normal + 2
                }
            }
        }

        // Chunky Android 16 M3 Expressive Slider
        StyledSlider {
            id: slider
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            from: root.from
            to: root.to
            value: root.value
            enabled: root.sliderEnabled
            showValue: false
            showValuePopup: false
            trackHeight: 36
            activeTrackColor: root.sliderEnabled ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3outline, 0.45)
            inactiveTrackColor: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.10) : Qt.alpha(Colours.palette.m3onSurface, 0.14)
            thumbColor: root.sliderEnabled ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3outline, 0.45)

            onMoved: root.moved(value)
        }

        // Expand Chevron
        Item {
            visible: root.expandable
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            Layout.alignment: Qt.AlignVCenter
            scale: chevronState.pressed ? 0.92 : 1.0

            Behavior on scale {
                NumberAnimation {
                    duration: 140
                    easing.type: Easing.OutCubic
                }
            }

            StateLayer {
                id: chevronState
                anchors.fill: parent
                radius: 14
                color: Colours.palette.m3onSurface
                onClicked: {
                    sliderRowTooltip.hide();
                    chevronTooltip.hide();
                    btnTooltip.hide();
                    root.expandToggled();
                }
            }

            Item {
                id: chevronTooltipTarget
                anchors.fill: parent
                readonly property bool hovered: root.tooltipsAllowed && chevronState.isHovered && !chevronState.pressed && !btnState.pressed && root.expandTooltipText !== ""
            }

            Tooltip {
                id: chevronTooltip
                target: chevronTooltipTarget
                side: Tooltip.Top
                delay: 450
                bgColor: Qt.rgba(Colours.tileSurface.r, Colours.tileSurface.g, Colours.tileSurface.b, 1.0)
                text: root.expandTooltipText
            }

            MaterialIcon {
                anchors.centerIn: parent
                text: "expand_more"
                iconPointSize: Tokens.font.size.normal
                color: Colours.palette.m3onSurfaceVariant
                rotation: root.expanded ? 180 : 0

                Behavior on rotation {
                    Anim { type: Anim.FastSpatial }
                }
            }
        }

        // Integrated Right-Side Shape-Morphing Toggle Button (Split-Tile Pattern)
        StyledRect {
            id: actionBtn

            visible: root.buttonVisible
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            Layout.alignment: Qt.AlignVCenter

            radius: root.buttonActive ? 14 : (height / 2)
            scale: btnState.pressed ? 0.92 : 1.0
            color: root.buttonActive
                ? Qt.alpha(Colours.palette.m3primary, Colours.transparencyEnabled ? 0.92 : 1.0)
                : Qt.alpha(Colours.palette.m3surfaceContainerHighest, root.tileAlpha)
            border.width: 0
            border.color: "transparent"

            Behavior on radius {
                enabled: root._layoutReady
                NumberAnimation {
                    duration: 240
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.0
                }
            }
            Behavior on color {
                enabled: root._layoutReady
                ColorAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: 140
                    easing.type: Easing.OutCubic
                }
            }

            StateLayer {
                id: btnState
                anchors.fill: parent
                radius: actionBtn.radius
                color: root.buttonActive ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                onClicked: {
                    sliderRowTooltip.hide();
                    chevronTooltip.hide();
                    btnTooltip.hide();
                    root.toggleClicked();
                }
            }

            Item {
                id: btnTooltipTarget
                anchors.fill: parent
                readonly property bool hovered: root.tooltipsAllowed && btnState.isHovered && !btnState.pressed && !chevronState.pressed && root.buttonTooltipText !== ""
            }

            Tooltip {
                id: btnTooltip
                target: btnTooltipTarget
                side: Tooltip.Top
                delay: 450
                bgColor: Qt.rgba(Colours.tileSurface.r, Colours.tileSurface.g, Colours.tileSurface.b, 1.0)
                text: root.buttonTooltipText
            }

            Loader {
                anchors.centerIn: parent
                sourceComponent: root.buttonMode === "volume" ? btnVolumeComp : btnMaterialComp
            }

            Component {
                id: btnVolumeComp
                VolumeLottieIcon {
                    size: 20
                    volumeLevel: root.value
                    muted: !root.buttonActive
                    color: root.buttonActive ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                    activeMutedColor: root.buttonActive ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                }
            }

            Component {
                id: btnMaterialComp
                MaterialIcon {
                    text: root.buttonIcon
                    fill: root.buttonActive ? 1 : 0
                    color: root.buttonActive ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                    iconPointSize: Tokens.font.size.normal + 3
                }
            }
        }
    }
}
